package repository

import (
	"context"
	"errors"
	"os"
	"sync"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/joho/godotenv"
)

func integrationDB(t *testing.T) *pgxpool.Pool {
	t.Helper()

	if os.Getenv("RUN_INTEGRATION_TESTS") != "1" {
		t.Skip(
			"integration tests disabled; set RUN_INTEGRATION_TESTS=1",
		)
	}

	_ = godotenv.Load(
		".env",
		"../../.env",
		"../../../.env",
		"../../../../.env",
	)

	databaseURL := os.Getenv("DATABASE_URL")

	if databaseURL == "" {
		databaseURL =
			"postgres://dailyfood:dailyfood@localhost:5432/dailyfood"
	}

	ctx, cancel := context.WithTimeout(
		context.Background(),
		10*time.Second,
	)
	defer cancel()

	cfg, err := pgxpool.ParseConfig(databaseURL)
	if err != nil {
		t.Fatalf(
			"parse database URL: %v",
			err,
		)
	}

	pool, err := pgxpool.NewWithConfig(
		ctx,
		cfg,
	)
	if err != nil {
		t.Fatalf(
			"create postgres pool: %v",
			err,
		)
	}

	if err := pool.Ping(ctx); err != nil {
		pool.Close()

		t.Fatalf(
			"postgres ping failed: %v",
			err,
		)
	}

	t.Cleanup(pool.Close)

	return pool
}

func newIntegrationUUID(
	t *testing.T,
	ctx context.Context,
	pool *pgxpool.Pool,
) string {
	t.Helper()

	var id string

	err := pool.QueryRow(
		ctx,
		`SELECT gen_random_uuid()::text`,
	).Scan(&id)
	if err != nil {
		t.Fatalf(
			"generate integration uuid: %v",
			err,
		)
	}

	return id
}

func insertPendingEvent(
	t *testing.T,
	ctx context.Context,
	pool *pgxpool.Pool,
) string {
	t.Helper()

	eventID := newIntegrationUUID(
		t,
		ctx,
		pool,
	)

	aggregateID := newIntegrationUUID(
		t,
		ctx,
		pool,
	)

	_, err := pool.Exec(
		ctx,
		`
		INSERT INTO outbox_events (
			id,
			aggregate_type,
			aggregate_id,
			event_type,
			payload,
			status,
			attempts,
			available_at,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			'order',
			$2,
			'order.created',
			'{"integration_test":true}'::jsonb,
			'pending',
			0,
			NOW(),
			NOW(),
			NOW()
		)
		`,
		eventID,
		aggregateID,
	)
	if err != nil {
		t.Fatalf(
			"insert pending outbox event: %v",
			err,
		)
	}

	return eventID
}

func cleanupIntegrationEvent(
	t *testing.T,
	ctx context.Context,
	pool *pgxpool.Pool,
	eventID string,
) {
	t.Helper()

	_, err := pool.Exec(
		ctx,
		`
		DELETE FROM outbox_events
		WHERE id = $1
		`,
		eventID,
	)
	if err != nil {
		t.Logf(
			"cleanup outbox event %s failed: %v",
			eventID,
			err,
		)
	}
}

// -------------------------------------------------------------
// Concurrent claim
// -------------------------------------------------------------

func TestIntegrationClaimPendingEventsNoDoubleClaim(
	t *testing.T,
) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		15*time.Second,
	)
	defer cancel()

	eventID := insertPendingEvent(
		t,
		ctx,
		pool,
	)

	t.Cleanup(func() {
		cleanupIntegrationEvent(
			t,
			context.Background(),
			pool,
			eventID,
		)
	})

	repo1 := NewPostgresRepository(pool)
	repo2 := NewPostgresRepository(pool)

	start := make(chan struct{})

	type result struct {
		events []Event
		err    error
	}

	results := make(chan result, 2)

	var wg sync.WaitGroup
	wg.Add(2)

	go func() {
		defer wg.Done()

		<-start

		events, err := repo1.ClaimPendingEvents(
			ctx,
			1,
		)

		results <- result{
			events: events,
			err:    err,
		}
	}()

	go func() {
		defer wg.Done()

		<-start

		events, err := repo2.ClaimPendingEvents(
			ctx,
			1,
		)

		results <- result{
			events: events,
			err:    err,
		}
	}()

	close(start)

	wg.Wait()
	close(results)

	totalClaimed := 0
	claimsByEvent := 0

	for result := range results {
		if result.err != nil {
			t.Fatalf(
				"ClaimPendingEvents failed: %v",
				result.err,
			)
		}

		totalClaimed += len(result.events)

		for _, event := range result.events {
			if event.ID == eventID {
				claimsByEvent++
			}
		}
	}

	// Критическая гарантия:
	// один event не должен попасть сразу двум worker-ам.
	if totalClaimed != 1 {
		t.Fatalf(
			"expected exactly 1 total claimed event, got %d",
			totalClaimed,
		)
	}

	if claimsByEvent != 1 {
		t.Fatalf(
			"expected event %s to be claimed exactly once, got %d",
			eventID,
			claimsByEvent,
		)
	}

	var (
		status   string
		attempts int
	)

	err := pool.QueryRow(
		ctx,
		`
		SELECT
			status,
			attempts
		FROM outbox_events
		WHERE id = $1
		`,
		eventID,
	).Scan(
		&status,
		&attempts,
	)
	if err != nil {
		t.Fatalf(
			"read claimed event: %v",
			err,
		)
	}

	if status != "processing" {
		t.Fatalf(
			"event status=%q, expected processing",
			status,
		)
	}

	if attempts != 1 {
		t.Fatalf(
			"event attempts=%d, expected 1",
			attempts,
		)
	}

	t.Log(
		"PASS: concurrent workers claimed the event exactly once",
	)
}

// -------------------------------------------------------------
// Retry after failure
// -------------------------------------------------------------

func TestIntegrationOutboxRetry(
	t *testing.T,
) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		15*time.Second,
	)
	defer cancel()

	eventID := insertPendingEvent(
		t,
		ctx,
		pool,
	)

	t.Cleanup(func() {
		cleanupIntegrationEvent(
			t,
			context.Background(),
			pool,
			eventID,
		)
	})

	repo := NewPostgresRepository(pool)

	// ---------------------------------------------------------
	// Attempt #1
	// ---------------------------------------------------------

	events, err := repo.ClaimPendingEvents(
		ctx,
		1,
	)
	if err != nil {
		t.Fatalf(
			"first ClaimPendingEvents failed: %v",
			err,
		)
	}

	if len(events) != 1 {
		t.Fatalf(
			"expected 1 event on first claim, got %d",
			len(events),
		)
	}

	if events[0].ID != eventID {
		t.Fatalf(
			"claimed event=%q, expected %q",
			events[0].ID,
			eventID,
		)
	}

	if events[0].Attempts != 1 {
		t.Fatalf(
			"first claim attempts=%d, expected 1",
			events[0].Attempts,
		)
	}

	processingError := errors.New(
		"integration temporary downstream failure",
	)

	err = repo.MarkFailed(
		ctx,
		eventID,
		events[0].LockToken,
		processingError,
		1*time.Minute,
	)
	if err != nil {
		t.Fatalf(
			"MarkFailed failed: %v",
			err,
		)
	}

	var (
		status      string
		attempts    int
		lastError   string
		lockedAt    *time.Time
		availableAt time.Time
	)

	err = pool.QueryRow(
		ctx,
		`
		SELECT
			status,
			attempts,
			COALESCE(last_error, ''),
			locked_at,
			available_at
		FROM outbox_events
		WHERE id = $1
		`,
		eventID,
	).Scan(
		&status,
		&attempts,
		&lastError,
		&lockedAt,
		&availableAt,
	)
	if err != nil {
		t.Fatalf(
			"read failed event: %v",
			err,
		)
	}

	if status != "pending" {
		t.Fatalf(
			"after MarkFailed status=%q, expected pending",
			status,
		)
	}

	if attempts != 1 {
		t.Fatalf(
			"after MarkFailed attempts=%d, expected 1",
			attempts,
		)
	}

	if lastError != processingError.Error() {
		t.Fatalf(
			"last_error=%q, expected %q",
			lastError,
			processingError.Error(),
		)
	}

	if lockedAt != nil {
		t.Fatalf(
			"locked_at should be NULL after MarkFailed",
		)
	}

	if !availableAt.After(time.Now()) {
		t.Fatalf(
			"available_at=%v, expected future time",
			availableAt,
		)
	}

	// ---------------------------------------------------------
	// Make retry immediately available.
	// ---------------------------------------------------------

	_, err = pool.Exec(
		ctx,
		`
		UPDATE outbox_events
		SET available_at = NOW()
		WHERE id = $1
		`,
		eventID,
	)
	if err != nil {
		t.Fatalf(
			"make retry available: %v",
			err,
		)
	}

	// ---------------------------------------------------------
	// Attempt #2
	// ---------------------------------------------------------

	events, err = repo.ClaimPendingEvents(
		ctx,
		1,
	)
	if err != nil {
		t.Fatalf(
			"second ClaimPendingEvents failed: %v",
			err,
		)
	}

	if len(events) != 1 {
		t.Fatalf(
			"expected 1 event on retry, got %d",
			len(events),
		)
	}

	if events[0].ID != eventID {
		t.Fatalf(
			"retry event=%q, expected %q",
			events[0].ID,
			eventID,
		)
	}

	if events[0].Attempts != 2 {
		t.Fatalf(
			"retry attempts=%d, expected 2",
			events[0].Attempts,
		)
	}

	t.Log(
		"PASS: failed event returned to pending and was retried",
	)
}

// -------------------------------------------------------------
// Published event is not claimed again
// -------------------------------------------------------------

func TestIntegrationOutboxPublishedNotClaimedAgain(
	t *testing.T,
) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		15*time.Second,
	)
	defer cancel()

	eventID := insertPendingEvent(
		t,
		ctx,
		pool,
	)

	t.Cleanup(func() {
		cleanupIntegrationEvent(
			t,
			context.Background(),
			pool,
			eventID,
		)
	})

	repo := NewPostgresRepository(pool)

	// Claim.
	events, err := repo.ClaimPendingEvents(
		ctx,
		1,
	)
	if err != nil {
		t.Fatalf(
			"ClaimPendingEvents failed: %v",
			err,
		)
	}

	if len(events) != 1 {
		t.Fatalf(
			"expected 1 claimed event, got %d",
			len(events),
		)
	}

	// Successfully publish.
	err = repo.MarkPublished(
		ctx,
		eventID,
		events[0].LockToken,
	)
	if err != nil {
		t.Fatalf(
			"MarkPublished failed: %v",
			err,
		)
	}

	// Проверяем состояние в БД.
	var status string

	err = pool.QueryRow(
		ctx,
		`
		SELECT status
		FROM outbox_events
		WHERE id = $1
		`,
		eventID,
	).Scan(&status)
	if err != nil {
		t.Fatalf(
			"read published status: %v",
			err,
		)
	}

	if status != "published" {
		t.Fatalf(
			"status=%q, expected published",
			status,
		)
	}

	// Второй worker не должен получить опубликованное событие.
	events, err = repo.ClaimPendingEvents(
		ctx,
		1,
	)
	if err != nil {
		t.Fatalf(
			"second ClaimPendingEvents failed: %v",
			err,
		)
	}

	if len(events) != 0 {
		t.Fatalf(
			"published event was claimed again; got %d events",
			len(events),
		)
	}

	t.Log(
		"PASS: published event was not claimed again",
	)
}

// -------------------------------------------------------------
// Stale processing -> pending
// -------------------------------------------------------------

func TestIntegrationRecoverStaleEvent(
	t *testing.T,
) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		15*time.Second,
	)
	defer cancel()

	eventID := newIntegrationUUID(
		t,
		ctx,
		pool,
	)

	aggregateID := newIntegrationUUID(
		t,
		ctx,
		pool,
	)

	t.Cleanup(func() {
		cleanupIntegrationEvent(
			t,
			context.Background(),
			pool,
			eventID,
		)
	})

	_, err := pool.Exec(
		ctx,
		`
		INSERT INTO outbox_events (
			id,
			aggregate_type,
			aggregate_id,
			event_type,
			payload,
			status,
			attempts,
			available_at,
			locked_at,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			'order',
			$2,
			'order.created',
			'{"integration_test":true}'::jsonb,
			'processing',
			1,
			NOW(),
			NOW() - INTERVAL '10 minutes',
			NOW(),
			NOW()
		)
		`,
		eventID,
		aggregateID,
	)
	if err != nil {
		t.Fatalf(
			"insert stale event: %v",
			err,
		)
	}

	repo := NewPostgresRepository(pool)

	err = repo.RecoverStaleEvents(
		ctx,
		1*time.Minute,
		10,
	)
	if err != nil {
		t.Fatalf(
			"RecoverStaleEvents failed: %v",
			err,
		)
	}

	var (
		status   string
		lockedAt *time.Time
	)

	err = pool.QueryRow(
		ctx,
		`
		SELECT
			status,
			locked_at
		FROM outbox_events
		WHERE id = $1
		`,
		eventID,
	).Scan(
		&status,
		&lockedAt,
	)
	if err != nil {
		t.Fatalf(
			"read recovered event: %v",
			err,
		)
	}

	if status != "pending" {
		t.Fatalf(
			"recovered event status=%q, expected pending",
			status,
		)
	}

	if lockedAt != nil {
		t.Fatalf(
			"recovered event locked_at should be NULL",
		)
	}

	t.Log(
		"PASS: stale processing event returned to pending",
	)
}

// -------------------------------------------------------------
// Stale event exceeds retry limit
// -------------------------------------------------------------

func TestIntegrationRecoverStaleEventMaxAttempts(
	t *testing.T,
) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		15*time.Second,
	)
	defer cancel()

	eventID := newIntegrationUUID(
		t,
		ctx,
		pool,
	)

	aggregateID := newIntegrationUUID(
		t,
		ctx,
		pool,
	)

	t.Cleanup(func() {
		cleanupIntegrationEvent(
			t,
			context.Background(),
			pool,
			eventID,
		)
	})

	_, err := pool.Exec(
		ctx,
		`
		INSERT INTO outbox_events (
			id,
			aggregate_type,
			aggregate_id,
			event_type,
			payload,
			status,
			attempts,
			available_at,
			locked_at,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			'order',
			$2,
			'order.created',
			'{"integration_test":true}'::jsonb,
			'processing',
			10,
			NOW(),
			NOW() - INTERVAL '10 minutes',
			NOW(),
			NOW()
		)
		`,
		eventID,
		aggregateID,
	)
	if err != nil {
		t.Fatalf(
			"insert max-attempt event: %v",
			err,
		)
	}

	repo := NewPostgresRepository(pool)

	err = repo.RecoverStaleEvents(
		ctx,
		1*time.Minute,
		10,
	)
	if err != nil {
		t.Fatalf(
			"RecoverStaleEvents failed: %v",
			err,
		)
	}

	var (
		status    string
		lastError string
		lockedAt  *time.Time
	)

	err = pool.QueryRow(
		ctx,
		`
		SELECT
			status,
			COALESCE(last_error, ''),
			locked_at
		FROM outbox_events
		WHERE id = $1
		`,
		eventID,
	).Scan(
		&status,
		&lastError,
		&lockedAt,
	)
	if err != nil {
		t.Fatalf(
			"read max-attempt event: %v",
			err,
		)
	}

	if status != "failed" {
		t.Fatalf(
			"max-attempt event status=%q, expected failed",
			status,
		)
	}

	if lastError != "maximum retry attempts exceeded" {
		t.Fatalf(
			"last_error=%q, expected maximum retry attempts exceeded",
			lastError,
		)
	}

	if lockedAt != nil {
		t.Fatalf(
			"failed event locked_at should be NULL",
		)
	}

	t.Log(
		"PASS: stale event exceeding max attempts became failed",
	)
}

// -------------------------------------------------------------
// Old worker cannot publish after recovery
// -------------------------------------------------------------

func TestIntegrationOldWorkerCannotPublishAfterRecovery(t *testing.T) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		20*time.Second,
	)
	defer cancel()

	eventID := insertPendingEvent(t, ctx, pool)

	t.Cleanup(func() {
		cleanupIntegrationEvent(
			t,
			context.Background(),
			pool,
			eventID,
		)
	})

	repo := NewPostgresRepository(pool)

	eventsA, err := repo.ClaimPendingEvents(ctx, 1)
	if err != nil {
		t.Fatalf("worker A claim failed: %v", err)
	}

	if len(eventsA) != 1 {
		t.Fatalf("worker A expected 1 event, got %d", len(eventsA))
	}

	tokenA := eventsA[0].LockToken

	if tokenA == "" {
		t.Fatal("worker A received empty lock_token")
	}

	_, err = pool.Exec(
		ctx,
		`
UPDATE outbox_events
SET locked_at = NOW() - INTERVAL '10 minutes'
WHERE id = $1
`,
		eventID,
	)
	if err != nil {
		t.Fatalf("make event stale: %v", err)
	}

	err = repo.RecoverStaleEvents(
		ctx,
		1*time.Minute,
		10,
	)
	if err != nil {
		t.Fatalf("recover stale event failed: %v", err)
	}

	var status string

	err = pool.QueryRow(
		ctx,
		`
SELECT status
FROM outbox_events
WHERE id = $1
`,
		eventID,
	).Scan(&status)
	if err != nil {
		t.Fatalf("read recovered status: %v", err)
	}

	if status != "pending" {
		t.Fatalf(
			"after recovery status=%q, expected pending",
			status,
		)
	}

	eventsB, err := repo.ClaimPendingEvents(ctx, 1)
	if err != nil {
		t.Fatalf("worker B claim failed: %v", err)
	}

	if len(eventsB) != 1 {
		t.Fatalf("worker B expected 1 event, got %d", len(eventsB))
	}

	tokenB := eventsB[0].LockToken

	if tokenB == "" {
		t.Fatal("worker B received empty lock_token")
	}

	if tokenA == tokenB {
		t.Fatal("worker B reused worker A lock_token")
	}

	err = repo.MarkPublished(
		ctx,
		eventID,
		tokenA,
	)
	if err == nil {
		t.Fatal(
			"old worker was able to publish recovered event",
		)
	}

	var (
		actualStatus string
		actualToken  string
	)

	err = pool.QueryRow(
		ctx,
		`
SELECT
status,
COALESCE(lock_token::text, '')
FROM outbox_events
WHERE id = $1
`,
		eventID,
	).Scan(
		&actualStatus,
		&actualToken,
	)
	if err != nil {
		t.Fatalf(
			"read event after old worker publish attempt: %v",
			err,
		)
	}

	if actualStatus != "processing" {
		t.Fatalf(
			"status after old worker attempt=%q, expected processing",
			actualStatus,
		)
	}

	if actualToken != tokenB {
		t.Fatalf(
			"lock_token after old worker attempt=%q, expected %q",
			actualToken,
			tokenB,
		)
	}

	err = repo.MarkPublished(
		ctx,
		eventID,
		tokenB,
	)
	if err != nil {
		t.Fatalf(
			"current worker failed to publish: %v",
			err,
		)
	}

	err = pool.QueryRow(
		ctx,
		`
SELECT status
FROM outbox_events
WHERE id = $1
`,
		eventID,
	).Scan(&actualStatus)
	if err != nil {
		t.Fatalf("read final event status: %v", err)
	}

	if actualStatus != "published" {
		t.Fatalf(
			"final status=%q, expected published",
			actualStatus,
		)
	}
}

// -------------------------------------------------------------
// Old worker cannot mark recovered event failed
// -------------------------------------------------------------

func TestIntegrationOldWorkerCannotMarkFailedAfterRecovery(t *testing.T) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		20*time.Second,
	)
	defer cancel()

	eventID := insertPendingEvent(t, ctx, pool)

	t.Cleanup(func() {
		cleanupIntegrationEvent(
			t,
			context.Background(),
			pool,
			eventID,
		)
	})

	repo := NewPostgresRepository(pool)

	eventsA, err := repo.ClaimPendingEvents(ctx, 1)
	if err != nil {
		t.Fatalf("worker A claim failed: %v", err)
	}

	if len(eventsA) != 1 {
		t.Fatalf("worker A expected 1 event, got %d", len(eventsA))
	}

	tokenA := eventsA[0].LockToken

	if tokenA == "" {
		t.Fatal("worker A received empty lock_token")
	}

	_, err = pool.Exec(
		ctx,
		`
UPDATE outbox_events
SET locked_at = NOW() - INTERVAL '10 minutes'
WHERE id = $1
`,
		eventID,
	)
	if err != nil {
		t.Fatalf("make event stale: %v", err)
	}

	err = repo.RecoverStaleEvents(
		ctx,
		1*time.Minute,
		10,
	)
	if err != nil {
		t.Fatalf("recover stale event failed: %v", err)
	}

	eventsB, err := repo.ClaimPendingEvents(ctx, 1)
	if err != nil {
		t.Fatalf("worker B claim failed: %v", err)
	}

	if len(eventsB) != 1 {
		t.Fatalf("worker B expected 1 event, got %d", len(eventsB))
	}

	tokenB := eventsB[0].LockToken

	if tokenB == "" {
		t.Fatal("worker B received empty lock_token")
	}

	if tokenA == tokenB {
		t.Fatal("worker B reused worker A lock_token")
	}

	err = repo.MarkFailed(
		ctx,
		eventID,
		tokenA,
		errors.New("old worker failure"),
		1*time.Second,
	)
	if err == nil {
		t.Fatal(
			"old worker was able to mark recovered event failed",
		)
	}

	var (
		actualStatus string
		actualToken  string
	)

	err = pool.QueryRow(
		ctx,
		`
SELECT
status,
COALESCE(lock_token::text, '')
FROM outbox_events
WHERE id = $1
`,
		eventID,
	).Scan(
		&actualStatus,
		&actualToken,
	)
	if err != nil {
		t.Fatalf(
			"read event after old worker MarkFailed attempt: %v",
			err,
		)
	}

	if actualStatus != "processing" {
		t.Fatalf(
			"status after old worker MarkFailed=%q, expected processing",
			actualStatus,
		)
	}

	if actualToken != tokenB {
		t.Fatalf(
			"lock_token after old worker MarkFailed=%q, expected %q",
			actualToken,
			tokenB,
		)
	}

	err = repo.MarkPublished(
		ctx,
		eventID,
		tokenB,
	)
	if err != nil {
		t.Fatalf(
			"worker B MarkPublished failed: %v",
			err,
		)
	}

	err = pool.QueryRow(
		ctx,
		`
SELECT status
FROM outbox_events
WHERE id = $1
`,
		eventID,
	).Scan(&actualStatus)
	if err != nil {
		t.Fatalf("read final status: %v", err)
	}

	if actualStatus != "published" {
		t.Fatalf(
			"final status=%q, expected published",
			actualStatus,
		)
	}
}
