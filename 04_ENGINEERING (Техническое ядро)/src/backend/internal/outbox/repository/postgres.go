package repository

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

type PostgresRepository struct {
	db *pgxpool.Pool
}

func NewPostgresRepository(
	db *pgxpool.Pool,
) *PostgresRepository {
	return &PostgresRepository{
		db: db,
	}
}

type Event struct {
	ID            string
	AggregateType string
	AggregateID   string
	EventType     string
	Payload       []byte
	Attempts      int
	LockToken     string
}

// ClaimPendingEvents atomically claims a batch of pending events.
//
// Multiple workers can safely call this concurrently because
// PostgreSQL uses FOR UPDATE SKIP LOCKED.
//
// Every claimed event receives its own lock_token.
// The token represents ownership of the processing lease.
func (r *PostgresRepository) ClaimPendingEvents(
	ctx context.Context,
	limit int,
) ([]Event, error) {
	if limit <= 0 {
		return nil, fmt.Errorf(
			"limit must be greater than zero",
		)
	}

	tx, err := r.db.Begin(ctx)
	if err != nil {
		return nil, err
	}

	defer func() {
		_ = tx.Rollback(ctx)
	}()

	rows, err := tx.Query(
		ctx,
		`
		WITH claimed AS (
			SELECT id
			FROM outbox_events
			WHERE status = 'pending'
			  AND available_at <= NOW()
			ORDER BY created_at
			LIMIT $1
			FOR UPDATE SKIP LOCKED
		)
		UPDATE outbox_events e
		SET
			status = 'processing',
			attempts = e.attempts + 1,
			locked_at = NOW(),
			lock_token = gen_random_uuid(),
			updated_at = NOW()
		FROM claimed c
		WHERE e.id = c.id
		RETURNING
			e.id::text,
			e.aggregate_type,
			e.aggregate_id::text,
			e.event_type,
			e.payload,
			e.attempts,
			e.lock_token::text
		`,
		limit,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	events := make(
		[]Event,
		0,
		limit,
	)

	for rows.Next() {
		var event Event

		if err := rows.Scan(
			&event.ID,
			&event.AggregateType,
			&event.AggregateID,
			&event.EventType,
			&event.Payload,
			&event.Attempts,
			&event.LockToken,
		); err != nil {
			return nil, err
		}

		events = append(
			events,
			event,
		)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}

	return events, nil
}

// MarkPublished marks an event as successfully processed.
//
// The lock_token must match the current processing lease.
// This prevents an old worker from publishing an event after
// another worker has already recovered and claimed it.
func (r *PostgresRepository) MarkPublished(
	ctx context.Context,
	eventID string,
	lockToken string,
) error {
	commandTag, err := r.db.Exec(
		ctx,
		`
		UPDATE outbox_events
		SET
			status = 'published',
			published_at = NOW(),
			locked_at = NULL,
			lock_token = NULL,
			last_error = NULL,
			updated_at = NOW()
		WHERE id = $1
		  AND status = 'processing'
		  AND lock_token = $2
		`,
		eventID,
		lockToken,
	)
	if err != nil {
		return err
	}

	if commandTag.RowsAffected() != 1 {
		return fmt.Errorf(
			"outbox event %s is no longer owned by this worker",
			eventID,
		)
	}

	return nil
}

// MarkFailed returns the event to pending only when the
// supplied lock_token still belongs to the current worker.
func (r *PostgresRepository) MarkFailed(
	ctx context.Context,
	eventID string,
	lockToken string,
	err error,
	retryAfter time.Duration,
) error {
	if retryAfter < 0 {
		retryAfter = 0
	}

	commandTag, dbErr := r.db.Exec(
		ctx,
		`
		UPDATE outbox_events
		SET
			status = 'pending',
			available_at = NOW() + $3::interval,
			locked_at = NULL,
			lock_token = NULL,
			last_error = $4,
			updated_at = NOW()
		WHERE id = $1
		  AND status = 'processing'
		  AND lock_token = $2
		`,
		eventID,
		lockToken,
		retryAfter.String(),
		err.Error(),
	)
	if dbErr != nil {
		return dbErr
	}

	if commandTag.RowsAffected() != 1 {
		return fmt.Errorf(
			"outbox event %s is no longer owned by this worker",
			eventID,
		)
	}

	return nil
}

// RecoverStaleEvents returns events which were claimed by a
// worker that disappeared before finishing processing.
//
// Events which exceeded maxAttempts become permanently failed.
func (r *PostgresRepository) RecoverStaleEvents(
	ctx context.Context,
	processingTimeout time.Duration,
	maxAttempts int,
) error {
	if processingTimeout <= 0 {
		return fmt.Errorf(
			"processing timeout must be greater than zero",
		)
	}

	if maxAttempts <= 0 {
		return fmt.Errorf(
			"max attempts must be greater than zero",
		)
	}

	_, err := r.db.Exec(
		ctx,
		`
		UPDATE outbox_events
		SET
			status = CASE
				WHEN attempts >= $2 THEN 'failed'
				ELSE 'pending'
			END,

			available_at = CASE
				WHEN attempts >= $2
					THEN available_at
				ELSE NOW()
			END,

			locked_at = NULL,
			lock_token = NULL,

			last_error = CASE
				WHEN attempts >= $2
					THEN 'maximum retry attempts exceeded'
				ELSE last_error
			END,

			updated_at = NOW()

		WHERE status = 'processing'
		  AND locked_at IS NOT NULL
		  AND locked_at < NOW() - $1::interval
		`,
		processingTimeout.String(),
		maxAttempts,
	)

	return err
}
