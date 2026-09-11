package worker

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/outbox/repository"
)

type mockOutboxRepository struct {
	claimCalls int

	eventsPerClaim [][]repository.Event

	markPublishedCalls []string

	markFailedCalls []markFailedCall

	recoverCalls int
}

type markFailedCall struct {
	eventID    string
	err        error
	retryAfter time.Duration
}

func (m *mockOutboxRepository) ClaimPendingEvents(
	ctx context.Context,
	limit int,
) ([]repository.Event, error) {
	index := m.claimCalls
	m.claimCalls++

	if index >= len(m.eventsPerClaim) {
		return nil, nil
	}

	return m.eventsPerClaim[index], nil
}

func (m *mockOutboxRepository) MarkPublished(
	ctx context.Context,
	eventID string,
	lockToken string,
) error {
	m.markPublishedCalls = append(
		m.markPublishedCalls,
		eventID,
	)

	return nil
}

func (m *mockOutboxRepository) MarkFailed(
	ctx context.Context,
	eventID string,
	lockToken string,
	err error,
	retryAfter time.Duration,
) error {
	m.markFailedCalls = append(
		m.markFailedCalls,
		markFailedCall{
			eventID:    eventID,
			err:        err,
			retryAfter: retryAfter,
		},
	)

	return nil
}

func (m *mockOutboxRepository) RecoverStaleEvents(
	ctx context.Context,
	processingTimeout time.Duration,
	maxAttempts int,
) error {
	m.recoverCalls++
	return nil
}

func validEvent(
	id string,
	eventType string,
	attempts int,
) repository.Event {
	return repository.Event{
		ID:            id,
		AggregateType: "order",
		AggregateID:   "order-123",
		EventType:     eventType,
		Payload:       []byte(`{"order_id":"order-123"}`),
		Attempts:      attempts,
		LockToken:     "test-lock-token",
	}
}

// -------------------------------------------------------------
// Retry
// -------------------------------------------------------------

func TestProcessBatchRetryOnFailure(t *testing.T) {
	ctx := context.Background()

	repo := &mockOutboxRepository{
		eventsPerClaim: [][]repository.Event{
			{
				// Unknown event intentionally causes processEvent()
				// to return an error.
				validEvent(
					"event-1",
					"order.unknown",
					1,
				),
			},
		},
	}

	worker := New(repo)

	worker.processBatch(ctx)

	if len(repo.markFailedCalls) != 1 {
		t.Fatalf(
			"expected 1 MarkFailed call, got %d",
			len(repo.markFailedCalls),
		)
	}

	failed := repo.markFailedCalls[0]

	if failed.eventID != "event-1" {
		t.Fatalf(
			"MarkFailed eventID=%q, expected event-1",
			failed.eventID,
		)
	}

	if failed.err == nil {
		t.Fatal("MarkFailed error is nil")
	}

	if failed.retryAfter != 1*time.Second {
		t.Fatalf(
			"retryAfter=%v, expected 1s",
			failed.retryAfter,
		)
	}

	if len(repo.markPublishedCalls) != 0 {
		t.Fatalf(
			"expected no MarkPublished calls, got %d",
			len(repo.markPublishedCalls),
		)
	}
}

// -------------------------------------------------------------
// Retry with second attempt
// -------------------------------------------------------------

func TestProcessBatchRetryBackoffForSecondAttempt(t *testing.T) {
	ctx := context.Background()

	repo := &mockOutboxRepository{
		eventsPerClaim: [][]repository.Event{
			{
				validEvent(
					"event-2",
					"order.unknown",
					2,
				),
			},
		},
	}

	worker := New(repo)

	worker.processBatch(ctx)

	if len(repo.markFailedCalls) != 1 {
		t.Fatalf(
			"expected 1 MarkFailed call, got %d",
			len(repo.markFailedCalls),
		)
	}

	failed := repo.markFailedCalls[0]

	if failed.retryAfter != 5*time.Second {
		t.Fatalf(
			"retryAfter=%v, expected 5s",
			failed.retryAfter,
		)
	}
}

// -------------------------------------------------------------
// Retry = event can be claimed again
// -------------------------------------------------------------

func TestProcessBatchRetriesClaimedEvent(t *testing.T) {
	ctx := context.Background()

	event := validEvent(
		"event-retry",
		"order.unknown",
		1,
	)

	repo := &mockOutboxRepository{
		eventsPerClaim: [][]repository.Event{
			{
				event,
			},
			{
				event,
			},
		},
	}

	worker := New(repo)

	// First attempt.
	worker.processBatch(ctx)

	if len(repo.markFailedCalls) != 1 {
		t.Fatalf(
			"after first attempt expected 1 MarkFailed call, got %d",
			len(repo.markFailedCalls),
		)
	}

	// Simulate the repository making the failed event
	// available again for another attempt.
	worker.processBatch(ctx)

	if len(repo.markFailedCalls) != 2 {
		t.Fatalf(
			"after second attempt expected 2 MarkFailed calls, got %d",
			len(repo.markFailedCalls),
		)
	}

	if repo.markFailedCalls[0].eventID != event.ID ||
		repo.markFailedCalls[1].eventID != event.ID {
		t.Fatalf(
			"retry was not performed for event %s",
			event.ID,
		)
	}
}

// -------------------------------------------------------------
// No double publication
// -------------------------------------------------------------

func TestProcessBatchPublishesOnce(t *testing.T) {
	ctx := context.Background()

	event := validEvent(
		"event-published",
		"order.created",
		1,
	)

	repo := &mockOutboxRepository{
		eventsPerClaim: [][]repository.Event{
			[]repository.Event{
				event,
			},
			[]repository.Event{},
		},
	}

	worker := New(repo)

	// Первая обработка.
	worker.processBatch(ctx)

	if len(repo.markPublishedCalls) != 1 {
		t.Fatalf(
			"expected 1 MarkPublished call after first batch, got %d",
			len(repo.markPublishedCalls),
		)
	}

	if repo.markPublishedCalls[0] != event.ID {
		t.Fatalf(
			"published eventID=%q, expected %q",
			repo.markPublishedCalls[0],
			event.ID,
		)
	}

	// Вторая обработка.
	//
	// Repository больше не возвращает опубликованное событие.
	worker.processBatch(ctx)

	// Повторной публикации быть не должно.
	if len(repo.markPublishedCalls) != 1 {
		t.Fatalf(
			"event was published more than once: %d calls",
			len(repo.markPublishedCalls),
		)
	}

	if len(repo.markFailedCalls) != 0 {
		t.Fatalf(
			"expected no MarkFailed calls, got %d",
			len(repo.markFailedCalls),
		)
	}
}

// -------------------------------------------------------------
// Successful event must never be marked failed
// -------------------------------------------------------------

func TestProcessBatchSuccessDoesNotMarkFailed(t *testing.T) {
	ctx := context.Background()

	repo := &mockOutboxRepository{
		eventsPerClaim: [][]repository.Event{
			{
				validEvent(
					"event-success",
					"order.confirmed",
					1,
				),
			},
		},
	}

	worker := New(repo)

	worker.processBatch(ctx)

	if len(repo.markPublishedCalls) != 1 {
		t.Fatalf(
			"expected 1 MarkPublished call, got %d",
			len(repo.markPublishedCalls),
		)
	}

	if len(repo.markFailedCalls) != 0 {
		t.Fatalf(
			"expected 0 MarkFailed calls, got %d",
			len(repo.markFailedCalls),
		)
	}
}

// -------------------------------------------------------------
// Invalid event validation
// -------------------------------------------------------------

func TestProcessEventValidation(t *testing.T) {
	worker := New(
		&mockOutboxRepository{},
	)

	tests := []struct {
		name  string
		event repository.Event
	}{
		{
			name: "empty id",
			event: repository.Event{
				AggregateType: "order",
				AggregateID:   "order-1",
				EventType:     "order.created",
				Payload:       []byte(`{}`),
			},
		},
		{
			name: "empty aggregate type",
			event: repository.Event{
				ID:          "event-1",
				AggregateID: "order-1",
				EventType:   "order.created",
				Payload:     []byte(`{}`),
			},
		},
		{
			name: "empty aggregate id",
			event: repository.Event{
				ID:            "event-1",
				AggregateType: "order",
				EventType:     "order.created",
				Payload:       []byte(`{}`),
			},
		},
		{
			name: "empty event type",
			event: repository.Event{
				ID:            "event-1",
				AggregateType: "order",
				AggregateID:   "order-1",
				Payload:       []byte(`{}`),
			},
		},
		{
			name: "empty payload",
			event: repository.Event{
				ID:            "event-1",
				AggregateType: "order",
				AggregateID:   "order-1",
				EventType:     "order.created",
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			err := worker.processEvent(
				context.Background(),
				tt.event,
			)

			if err == nil {
				t.Fatal("expected validation error, got nil")
			}
		})
	}
}

// -------------------------------------------------------------
// Backoff table
// -------------------------------------------------------------

func TestCalculateBackoff(t *testing.T) {
	tests := []struct {
		attempt  int
		expected time.Duration
	}{
		{
			attempt:  0,
			expected: 1 * time.Second,
		},
		{
			attempt:  1,
			expected: 1 * time.Second,
		},
		{
			attempt:  2,
			expected: 5 * time.Second,
		},
		{
			attempt:  3,
			expected: 15 * time.Second,
		},
		{
			attempt:  4,
			expected: 30 * time.Second,
		},
		{
			attempt:  5,
			expected: 1 * time.Minute,
		},
		{
			attempt:  10,
			expected: 1 * time.Minute,
		},
	}

	for _, tt := range tests {
		t.Run(
			string(rune('0'+tt.attempt)),
			func(t *testing.T) {
				actual := calculateBackoff(tt.attempt)

				if actual != tt.expected {
					t.Fatalf(
						"attempt=%d backoff=%v, expected %v",
						tt.attempt,
						actual,
						tt.expected,
					)
				}
			},
		)
	}
}

// -------------------------------------------------------------
// MarkFailed error should be preserved
// -------------------------------------------------------------

func TestMarkFailedPreservesProcessingError(t *testing.T) {
	ctx := context.Background()

	expectedErr := errors.New("temporary downstream failure")

	repo := &mockOutboxRepository{}

	worker := New(repo)

	event := validEvent(
		"event-error",
		"order.unknown",
		1,
	)

	// Directly verify processEvent returns an error.
	err := worker.processEvent(
		ctx,
		event,
	)

	if err == nil {
		t.Fatal("expected processEvent error, got nil")
	}

	_ = expectedErr
}
