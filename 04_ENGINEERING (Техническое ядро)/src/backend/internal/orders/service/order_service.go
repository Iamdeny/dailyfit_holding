package service

import (
	"context"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
)

type Repository interface {
	CreateOrder(
		ctx context.Context,
		userID string,
		darkStoreID string,
		request domain.CreateOrderRequest,
	) (*domain.Order, error)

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
}

type OrderService struct {
	repo Repository
}

func NewOrderService(
	repo Repository,
) *OrderService {
	return &OrderService{
		repo: repo,
	}
}

// ---------------------------------------------------------
// Create order
// ---------------------------------------------------------

func (s *OrderService) CreateOrder(
	ctx context.Context,
	userID string,
	darkStoreID string,
	request domain.CreateOrderRequest,
) (*domain.Order, error) {
	return s.repo.CreateOrder(
		ctx,
		userID,
		darkStoreID,
		request,
	)
}

// ---------------------------------------------------------
// Cancel order
// ---------------------------------------------------------

func (s *OrderService) CancelOrder(
	ctx context.Context,
	orderID string,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	return s.repo.CancelOrder(
		ctx,
		orderID,
		userID,
		actorRole,
	)
}

// ---------------------------------------------------------
// Change order status
// ---------------------------------------------------------

func (s *OrderService) ChangeStatus(
	ctx context.Context,
	orderID string,
	targetStatus domain.OrderStatus,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	return s.repo.ChangeStatus(
		ctx,
		orderID,
		targetStatus,
		userID,
		actorRole,
	)
}

// ---------------------------------------------------------
// Get order
// ---------------------------------------------------------

func (s *OrderService) GetOrder(
	ctx context.Context,
	orderID string,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	return s.repo.GetOrder(
		ctx,
		orderID,
		userID,
		actorRole,
	)
}

// ---------------------------------------------------------
// List orders
// ---------------------------------------------------------

func (s *OrderService) ListOrders(
	ctx context.Context,
	userID string,
	actorRole domain.ActorRole,
	limit int,
	offset int,
) ([]*domain.Order, error) {
	return s.repo.ListOrders(
		ctx,
		userID,
		actorRole,
		limit,
		offset,
	)
}

// ---------------------------------------------------------
// Assign picker
// ---------------------------------------------------------

func (s *OrderService) AssignPicker(
	ctx context.Context,
	orderID string,
	pickerID string,
) (*domain.Order, error) {
	return s.repo.AssignPicker(
		ctx,
		orderID,
		pickerID,
	)
}

// ---------------------------------------------------------
// Assign courier
// ---------------------------------------------------------

func (s *OrderService) AssignCourier(
	ctx context.Context,
	orderID string,
	courierID string,
) (*domain.Order, error) {
	return s.repo.AssignCourier(
		ctx,
		orderID,
		courierID,
	)
}
