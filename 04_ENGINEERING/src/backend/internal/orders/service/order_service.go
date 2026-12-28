package service

import (
	"context"
	"errors"
	"fmt"
	"strings"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
	"github.com/jackc/pgx/v5"
)

// PaymentGateway описывает контракт двухстадийного эквайринга (Auth -> Confirm / Cancel)
type PaymentGateway interface {
	InitHold(orderID string, amountRub float64, description string) (paymentID, paymentURL, status string, err error)
	ConfirmCapture(paymentID string, finalAmountRub float64) error
	CancelHold(paymentID string, amountRub float64) error
}

type Repository interface {
	CreateOrder(
		ctx context.Context,
		userID string,
		darkStoreID string,
		req domain.CreateOrderRequest,
	) (*domain.Order, error)

	ListOrders(
		ctx context.Context,
		userID string,
		actorRole domain.ActorRole,
		limit int,
		offset int,
	) ([]*domain.Order, error)

	GetOrder(
		ctx context.Context,
		orderID string,
		actorUserID string,
		actorRole domain.ActorRole,
	) (*domain.Order, error)

	AssignPicker(
		ctx context.Context,
		orderID string,
		pickerUserID string,
	) (*domain.Order, error)

	AssignCourier(
		ctx context.Context,
		orderID string,
		courierUserID string,
	) (*domain.Order, error)

	CancelOrder(
		ctx context.Context,
		orderID string,
		actorUserID string,
		actorRole domain.ActorRole,
	) (*domain.Order, error)

	ChangeStatus(
		ctx context.Context,
		orderID string,
		targetStatus domain.OrderStatus,
		actorUserID string,
		actorRole domain.ActorRole,
	) (*domain.Order, error)

	AdminReassignStaff(
		ctx context.Context,
		orderID string,
		pickerID *string,
		courierID *string,
	) (*domain.Order, error)

	GetAdminInsights(
		ctx context.Context,
		darkStoreID string,
		days int,
	) (*domain.InsightsResponse, error)

	GetOrderDetails(
		ctx context.Context,
		orderID string,
		actorUserID string,
		actorRole domain.ActorRole,
	) (*domain.OrderDetailsResponse, error)

	GetStaffStats(
		ctx context.Context,
		staffID string,
	) (*domain.StaffStatsResponse, error)

	CancelOrderItem(
		ctx context.Context,
		orderID string,
		itemID string,
		actorUserID string,
		reason string,
		markOutOfStock bool,
	) (*domain.Order, error)

	SaveOrderPaymentInit(
		ctx context.Context,
		orderID string,
		paymentID string,
		paymentURL string,
		paymentStatus string,
		authorizedAmount float64,
	) (*domain.Order, error)

	UpdateOrderPaymentStatus(
		ctx context.Context,
		orderID string,
		paymentStatus string,
	) (*domain.Order, error)
}

type OrderService struct {
	repo     Repository
	payments PaymentGateway
}

func NewOrderService(repo Repository, payments PaymentGateway) *OrderService {
	return &OrderService{
		repo:     repo,
		payments: payments,
	}
}

func (s *OrderService) CreateOrder(
	ctx context.Context,
	userID string,
	darkStoreID string,
	req domain.CreateOrderRequest,
) (*domain.Order, error) {
	if req.IdempotencyKey == "" {
		return nil, fmt.Errorf("%w: idempotency_key is required", domain.ErrInvalidInput)
	}
	if len(req.Items) == 0 {
		return nil, fmt.Errorf("%w: items are required", domain.ErrInvalidInput)
	}

	// 1. Создаём заказ и резервируем товары на складе в транзакции БД
	order, err := s.repo.CreateOrder(ctx, userID, darkStoreID, req)
	if err != nil {
		return nil, s.wrapRepoError(err)
	}

	// 2. Инициируем двухстадийный платёж (холд) в Т-Банке, если шлюз подключён
	if s.payments != nil && order.PaymentID == "" {
		desc := fmt.Sprintf("Заказ DailyFood #%s", order.ID[:8])
		payID, payURL, payStatus, payErr := s.payments.InitHold(order.ID, order.TotalAmount, desc)
		if payErr != nil {
			// Если эквайринг недоступен, откатываем заказ и возвращаем резерв товаров на полку
			_, _ = s.repo.CancelOrder(ctx, order.ID, "system", domain.ActorRole("admin"))
			return nil, fmt.Errorf("payment init failed: %w", payErr)
		}

		updated, saveErr := s.repo.SaveOrderPaymentInit(
			ctx,
			order.ID,
			payID,
			payURL,
			payStatus,
			order.TotalAmount,
		)
		if saveErr != nil {
			return nil, s.wrapRepoError(saveErr)
		}
		return updated, nil
	}

	return order, nil
}

func (s *OrderService) ListOrders(
	ctx context.Context,
	userID string,
	actorRole domain.ActorRole,
	limit int,
	offset int,
) ([]*domain.Order, error) {
	orders, err := s.repo.ListOrders(ctx, userID, actorRole, limit, offset)
	return orders, s.wrapRepoError(err)
}

func (s *OrderService) GetOrder(
	ctx context.Context,
	orderID string,
	actorUserID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	order, err := s.repo.GetOrder(ctx, orderID, actorUserID, actorRole)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) AssignPicker(
	ctx context.Context,
	orderID string,
	pickerUserID string,
) (*domain.Order, error) {
	order, err := s.repo.AssignPicker(ctx, orderID, pickerUserID)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) AssignCourier(
	ctx context.Context,
	orderID string,
	courierUserID string,
) (*domain.Order, error) {
	order, err := s.repo.AssignCourier(ctx, orderID, courierUserID)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) CancelOrder(
	ctx context.Context,
	orderID string,
	actorUserID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	order, err := s.repo.CancelOrder(ctx, orderID, actorUserID, actorRole)
	if err != nil {
		return nil, s.wrapRepoError(err)
	}

	// Размораживаем холд или оформляем полный возврат при отмене заказа
	if s.payments != nil && order.PaymentID != "" &&
		(order.PaymentStatus == "authorized" || order.PaymentStatus == "captured") {
		refundAmount := order.AuthorizedAmount
		if refundAmount <= 0 {
			refundAmount = order.TotalAmount
		}
		if cancelErr := s.payments.CancelHold(order.PaymentID, refundAmount); cancelErr == nil {
			if updated, upErr := s.repo.UpdateOrderPaymentStatus(ctx, orderID, "cancelled"); upErr == nil {
				return updated, nil
			}
		}
	}

	return order, nil
}

func (s *OrderService) ChangeStatus(
	ctx context.Context,
	orderID string,
	targetStatus domain.OrderStatus,
	actorUserID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	order, err := s.repo.ChangeStatus(ctx, orderID, targetStatus, actorUserID, actorRole)
	if err != nil {
		return nil, s.wrapRepoError(err)
	}

	// Когда сборка завершена (ready), подтверждаем списание (Capture) на актуальную сумму чека.
	// Если сборщик исключил брак, order.TotalAmount уже меньше холда, и разница вернётся клиенту.
	if s.payments != nil &&
		targetStatus == domain.OrderStatusReady &&
		order.PaymentID != "" &&
		order.PaymentStatus == "authorized" {
		if capErr := s.payments.ConfirmCapture(order.PaymentID, order.TotalAmount); capErr != nil {
			return nil, fmt.Errorf("payment capture failed: %w", capErr)
		}
		if updated, upErr := s.repo.UpdateOrderPaymentStatus(ctx, orderID, "captured"); upErr == nil {
			return updated, nil
		}
	}

	return order, nil
}

// HandlePaymentWebhook обрабатывает уведомления от Т-Банка (AUTHORIZED, CONFIRMED, REJECTED, CANCELED)
func (s *OrderService) HandlePaymentWebhook(
	ctx context.Context,
	orderID string,
	bankStatus string,
) (*domain.Order, error) {
	switch strings.ToUpper(strings.TrimSpace(bankStatus)) {
	case "AUTHORIZED":
		order, err := s.repo.UpdateOrderPaymentStatus(ctx, orderID, "authorized")
		return order, s.wrapRepoError(err)

	case "CONFIRMED":
		order, err := s.repo.UpdateOrderPaymentStatus(ctx, orderID, "captured")
		return order, s.wrapRepoError(err)

	case "REJECTED", "CANCELED", "DEADLINE_EXPIRED":
		_, _ = s.repo.UpdateOrderPaymentStatus(ctx, orderID, "cancelled")
		order, err := s.repo.CancelOrder(ctx, orderID, "system", domain.ActorRole("admin"))
		return order, s.wrapRepoError(err)

	default:
		return s.repo.GetOrder(ctx, orderID, "system", domain.ActorRole("admin"))
	}
}

func (s *OrderService) AdminReassignStaff(
	ctx context.Context,
	orderID string,
	pickerID *string,
	courierID *string,
) (*domain.Order, error) {
	order, err := s.repo.AdminReassignStaff(ctx, orderID, pickerID, courierID)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) GetAdminInsights(
	ctx context.Context,
	darkStoreID string,
	days int,
) (*domain.InsightsResponse, error) {
	insights, err := s.repo.GetAdminInsights(ctx, darkStoreID, days)
	return insights, s.wrapRepoError(err)
}

func (s *OrderService) GetOrderDetails(
	ctx context.Context,
	orderID string,
	actorUserID string,
	actorRole domain.ActorRole,
) (*domain.OrderDetailsResponse, error) {
	details, err := s.repo.GetOrderDetails(ctx, orderID, actorUserID, actorRole)
	return details, s.wrapRepoError(err)
}

func (s *OrderService) GetStaffStats(
	ctx context.Context,
	staffID string,
) (*domain.StaffStatsResponse, error) {
	stats, err := s.repo.GetStaffStats(ctx, staffID)
	return stats, s.wrapRepoError(err)
}

func (s *OrderService) CancelOrderItem(
	ctx context.Context,
	orderID string,
	itemID string,
	actorUserID string,
	reason string,
	markOutOfStock bool,
) (*domain.Order, error) {
	order, err := s.repo.CancelOrderItem(ctx, orderID, itemID, actorUserID, reason, markOutOfStock)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) wrapRepoError(err error) error {
	if err == nil {
		return nil
	}
	if errors.Is(err, pgx.ErrNoRows) {
		return fmt.Errorf("%w: %v", domain.ErrNotFound, err)
	}
	msg := strings.ToLower(err.Error())
	switch {
	case strings.Contains(msg, "not found"):
		return fmt.Errorf("%w: %v", domain.ErrNotFound, err)
	case strings.Contains(msg, "forbidden"), strings.Contains(msg, "not assigned"):
		return fmt.Errorf("%w: %v", domain.ErrForbidden, err)
	case strings.Contains(msg, "insufficient stock"):
		return fmt.Errorf("%w: %v", domain.ErrInsufficientStock, err)
	case strings.Contains(msg, "cannot"), strings.Contains(msg, "already"), strings.Contains(msg, "conflict"):
		return fmt.Errorf("%w: %v", domain.ErrConflict, err)
	case strings.Contains(msg, "required"), strings.Contains(msg, "invalid"), strings.Contains(msg, "must be"):
		return fmt.Errorf("%w: %v", domain.ErrInvalidInput, err)
	default:
		return err
	}
}
