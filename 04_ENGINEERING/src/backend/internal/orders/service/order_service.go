package service

import (
	"context"
	"fmt"
	"strings"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
)

type Repository interface {
	CreateOrder(
		ctx context.Context,
		userID string,
		darkStoreID string,
		request domain.CreateOrderRequest,
	) (*domain.Order, error)

		CancelOrderItem(
		ctx context.Context,
		orderID string,
		itemID string,
		actorUserID string,
		reason string,
		markOutOfStock bool,
	) (*domain.Order, error)


	GetOrderDetails(
		ctx context.Context, 
		orderID string, 
		actorUserID string, 
		actorRole domain.ActorRole,
		) (*domain.OrderDetailsResponse, error)


	GetAdminInsights(
		ctx context.Context, 
		darkStoreID string, 
		days int,
		) (*domain.InsightsResponse, error)

	CancelOrder(
		ctx context.Context,
		orderID string,
		userID string,
		actorRole domain.ActorRole,
	) (*domain.Order, error)

	ChangeStatus(
		ctx context.Context,
		orderID string,
		targetStatus domain.OrderStatus,
		userID string,
		actorRole domain.ActorRole,
	) (*domain.Order, error)

	GetOrder(
		ctx context.Context,
		orderID string,
		userID string,
		actorRole domain.ActorRole,
	) (*domain.Order, error)

	ListOrders(
		ctx context.Context,
		userID string,
		actorRole domain.ActorRole,
		limit int,
		offset int,
	) ([]*domain.Order, error)

	AssignPicker(
		ctx context.Context,
		orderID string,
		pickerID string,
	) (*domain.Order, error)

	AssignCourier(
		ctx context.Context,
		orderID string,
		courierID string,
	) (*domain.Order, error)
	
	AdminReassignStaff(
		ctx context.Context,
		orderID string,
		pickerID *string,
		courierID *string,
		) (*domain.Order, error)
		
	GetStaffStats(
		ctx context.Context, 
		staffID string,
		) (*domain.StaffStatsResponse, error)
		
	}
		
type OrderService struct {
	repo Repository
}

func NewOrderService(repo Repository) *OrderService {
	return &OrderService{repo: repo}
}

func (s *OrderService) wrapRepoError(err error) error {
	if err == nil {
		return nil
	}

	msg := strings.ToLower(err.Error())

	switch {
	case strings.Contains(msg, "not found"):
		return fmt.Errorf("%w: %v", domain.ErrNotFound, err)

	case strings.Contains(msg, "forbidden"),
		strings.Contains(msg, "not assigned"),
		strings.Contains(msg, "cannot cancel"),
		strings.Contains(msg, "cannot perform transition"):
		return fmt.Errorf("%w: %v", domain.ErrForbidden, err)

	case strings.Contains(msg, "insufficient stock"),
		strings.Contains(msg, "failed to release inventory"):
		return fmt.Errorf("%w: %v", domain.ErrInsufficientStock, err)

	case strings.Contains(msg, "invalid order transition"):
		return fmt.Errorf("%w: %v", domain.ErrInvalidTransition, err)

	case strings.Contains(msg, "not available"),
		strings.Contains(msg, "already in status"),
		strings.Contains(msg, "cannot be cancelled"):
		return fmt.Errorf("%w: %v", domain.ErrConflict, err)

	case strings.Contains(msg, "product"),
		strings.Contains(msg, "idempotency_key"),
		strings.Contains(msg, "invalid target order status"),
		strings.Contains(msg, "invalid actor role"):
		return fmt.Errorf("%w: %v", domain.ErrInvalidInput, err)

	default:
		return err
	}
}

func (s *OrderService) CreateOrder(
	ctx context.Context,
	userID string,
	darkStoreID string,
	request domain.CreateOrderRequest,
) (*domain.Order, error) {
	order, err := s.repo.CreateOrder(ctx, userID, darkStoreID, request)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) CancelOrder(
	ctx context.Context,
	orderID string,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	order, err := s.repo.CancelOrder(ctx, orderID, userID, actorRole)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) ChangeStatus(
	ctx context.Context,
	orderID string,
	targetStatus domain.OrderStatus,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	order, err := s.repo.ChangeStatus(ctx, orderID, targetStatus, userID, actorRole)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) GetOrder(
	ctx context.Context,
	orderID string,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	order, err := s.repo.GetOrder(ctx, orderID, userID, actorRole)
	return order, s.wrapRepoError(err)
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

func (s *OrderService) AssignPicker(
	ctx context.Context,
	orderID string,
	pickerID string,
) (*domain.Order, error) {
	order, err := s.repo.AssignPicker(ctx, orderID, pickerID)
	return order, s.wrapRepoError(err)
}

func (s *OrderService) AssignCourier(
	ctx context.Context,
	orderID string,
	courierID string,
) (*domain.Order, error) {
	order, err := s.repo.AssignCourier(ctx, orderID, courierID)
	return order, s.wrapRepoError(err)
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
