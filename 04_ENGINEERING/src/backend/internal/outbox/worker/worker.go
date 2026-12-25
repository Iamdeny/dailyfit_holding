package worker

import (
	"context"
	"fmt"
	"log"
	"time"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/outbox/repository"
)

type Repository interface {
	ClaimPendingEvents(
		ctx context.Context,
		limit int,
	) ([]repository.Event, error)

	MarkPublished(
		ctx context.Context,
		eventID string,
		lockToken string,
	) error

	MarkFailed(
		ctx context.Context,
		eventID string,
		lockToken string,
		err error,
		retryAfter time.Duration,
	) error

	RecoverStaleEvents(
		ctx context.Context,
		processingTimeout time.Duration,
		maxAttempts int,
	) error
}

type Worker struct {
	repository Repository

	batchSize int
	interval  time.Duration

	processingTimeout time.Duration
	maxAttempts       int
}

func New(
	repository Repository,
) *Worker {
	return &Worker{
		repository: repository,

		batchSize: 50,
		interval:  1 * time.Second,

		processingTimeout: 2 * time.Minute,
		maxAttempts:       10,
	}
}

func (w *Worker) Run(
	ctx context.Context,
) {
	log.Println("outbox worker started")

	ticker := time.NewTicker(
		w.interval,
	)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			log.Println("outbox worker stopped")
			return

		case <-ticker.C:
			w.recoverStale(ctx)
			w.processBatch(ctx)
		}
	}
}

func (w *Worker) recoverStale(
	ctx context.Context,
) {
	err := w.repository.RecoverStaleEvents(
		ctx,
		w.processingTimeout,
		w.maxAttempts,
	)

	if err != nil {
		log.Printf(
			"outbox recovery failed: %v",
			err,
		)
	}
}

func (w *Worker) processBatch(
	ctx context.Context,
) {
	events, err := w.repository.ClaimPendingEvents(
		ctx,
		w.batchSize,
	)
	if err != nil {
		log.Printf(
			"outbox claim failed: %v",
			err,
		)
		return
	}

	if len(events) == 0 {
		return
	}

	for _, event := range events {
		err := w.processEvent(
			ctx,
			event,
		)

		if err != nil {
			log.Printf(
				"outbox event failed id=%s type=%s attempt=%d error=%v",
				event.ID,
				event.EventType,
				event.Attempts,
				err,
			)

			retryAfter := calculateBackoff(
				event.Attempts,
			)

			if dbErr := w.repository.MarkFailed(
				ctx,
				event.ID,
				event.LockToken,
				err,
				retryAfter,
			); dbErr != nil {
				log.Printf(
					"outbox mark failed error id=%s error=%v",
					event.ID,
					dbErr,
				)
			}

			continue
		}

		if err := w.repository.MarkPublished(
			ctx,
			event.ID,
			event.LockToken,
		); err != nil {
			log.Printf(
				"outbox mark published failed id=%s error=%v",
				event.ID,
				err,
			)
		}
	}
}

func (w *Worker) processEvent(
	ctx context.Context,
	event repository.Event,
) error {
	if event.ID == "" {
		return fmt.Errorf(
			"event id is empty",
		)
	}

	if event.AggregateType == "" {
		return fmt.Errorf(
			"aggregate type is empty",
		)
	}

	if event.AggregateID == "" {
		return fmt.Errorf(
			"aggregate id is empty",
		)
	}

	if event.EventType == "" {
		return fmt.Errorf(
			"event type is empty",
		)
	}

	if len(event.Payload) == 0 {
		return fmt.Errorf(
			"event payload is empty",
		)
	}

	if event.LockToken == "" {
		return fmt.Errorf(
			"event lock token is empty",
		)
	}

	switch event.EventType {
	case "order.item_cancelled":
		return w.handleOrderItemCancelled(
			ctx,
			event)

	case "order.created":
		return w.handleOrderCreated(
			ctx,
			event,
		)

	case "order.confirmed":
		return w.handleOrderConfirmed(
			ctx,
			event,
		)

	case "order.assembling":
		return w.handleOrderAssembling(
			ctx,
			event,
		)

	case "order.ready":
		return w.handleOrderReady(
			ctx,
			event,
		)

	case "order.picker_assigned":
		return w.handleOrderPickerAssigned(
			ctx,
			event,
		)

	case "order.courier_assigned":
		return w.handleOrderCourierAssigned(
			ctx,
			event,
		)

	case "order.staff_reassigned":
		return w.handleOrderStaffReassigned(
			ctx,
			event,
		)

	case "order.delivering":
		return w.handleOrderDelivering(
			ctx,
			event,
		)

	case "order.delivered":
		return w.handleOrderDelivered(
			ctx,
			event,
		)

	case "order.cancelled":
		return w.handleOrderCancelled(
			ctx,
			event,
		)

	default:
		return fmt.Errorf(
			"unknown event type: %s",
			event.EventType,
		)
	}
}

func (w *Worker) handleOrderCreated(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.created order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderConfirmed(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.confirmed order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderAssembling(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.assembling order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderReady(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.ready order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderPickerAssigned(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.picker_assigned order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderCourierAssigned(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.courier_assigned order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderStaffReassigned(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.staff_reassigned order_id=%s",
		event.AggregateID,
	)
	return nil
}

func (w *Worker) handleOrderDelivering(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.delivering order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderDelivered(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.delivered order_id=%s",
		event.AggregateID,
	)

	return nil
}

func (w *Worker) handleOrderCancelled(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.cancelled order_id=%s",
		event.AggregateID,
	)

	return nil
}

func calculateBackoff(
	attempt int,
) time.Duration {
	switch {
	case attempt <= 1:
		return 1 * time.Second

	case attempt == 2:
		return 5 * time.Second

	case attempt == 3:
		return 15 * time.Second

	case attempt == 4:
		return 30 * time.Second

	default:
		return 1 * time.Minute
	}
}

func (w *Worker) handleOrderItemCancelled(
	ctx context.Context,
	event repository.Event,
) error {
	log.Printf(
		"processing order.item_cancelled order_id=%s",
		event.AggregateID,
	)

	return nil
}
