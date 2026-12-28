package service

import (
	"context"
	"reflect"
	"testing"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
)

type fakePaymentGateway struct {
	initCalled     bool
	captureCalled  bool
	capturedAmount float64
	cancelCalled   bool
	canceledAmount float64
}

func (f *fakePaymentGateway) InitHold(orderID string, amountRub float64, desc string, customerPhone string, items []PaymentReceiptItem) (string, string, string, error) {
	f.initCalled = true
	return "pay_123", "https://tbank.ru", "pending", nil
}

func (f *fakePaymentGateway) ConfirmCapture(paymentID string, finalAmountRub float64, customerPhone string, items []PaymentReceiptItem) error {
	f.captureCalled = true
	f.capturedAmount = finalAmountRub
	return nil
}

func (f *fakePaymentGateway) CancelHold(paymentID string, amountRub float64) error {
	f.cancelCalled = true
	f.canceledAmount = amountRub
	return nil
}

type fakeRepo struct {
	order *domain.Order
}

func (r *fakeRepo) CreateOrder(ctx context.Context, userID, darkStoreID string, req domain.CreateOrderRequest) (*domain.Order, error) {
	r.order = &domain.Order{
		ID:          "11111111-1111-1111-1111-111111111111",
		UserID:      userID,
		DarkStoreID: darkStoreID,
		Status:      "created",
		TotalAmount: 500,
	}
	return r.order, nil
}

func (r *fakeRepo) SaveOrderPaymentInit(ctx context.Context, orderID, payID, payURL, payStatus string, authAmount float64) (*domain.Order, error) {
	r.order.PaymentID = payID
	r.order.PaymentURL = payURL
	r.order.PaymentStatus = payStatus
	r.order.AuthorizedAmount = authAmount
	r.order.Status = "awaiting_payment"
	return r.order, nil
}

func (r *fakeRepo) UpdateOrderPaymentStatus(ctx context.Context, orderID, payStatus string) (*domain.Order, error) {
	r.order.PaymentStatus = payStatus
	if payStatus == "authorized" {
		r.order.AuthorizedAmount = r.order.TotalAmount
		r.order.Status = "confirmed"
	}
	return r.order, nil
}

func (f *fakeRepo) CancelExpiredUnpaidOrders(ctx context.Context, olderThanMinutes int) (int, error) {
	return 0, nil
}


func (r *fakeRepo) ChangeStatus(ctx context.Context, orderID string, target domain.OrderStatus, actorID string, role domain.ActorRole) (*domain.Order, error) {
	r.order.Status = string(target)
	return r.order, nil
}

func (r *fakeRepo) CancelOrder(ctx context.Context, orderID, actorID string, role domain.ActorRole) (*domain.Order, error) {
	r.order.Status = "cancelled"
	return r.order, nil
}

func (r *fakeRepo) GetOrder(ctx context.Context, orderID, actorID string, role domain.ActorRole) (*domain.Order, error) {
	return r.order, nil
}

func (r *fakeRepo) ListOrders(ctx context.Context, userID string, role domain.ActorRole, limit, offset int) ([]*domain.Order, error) {
	return nil, nil
}
func (r *fakeRepo) AssignPicker(ctx context.Context, orderID, pickerID string) (*domain.Order, error) {
	return r.order, nil
}
func (r *fakeRepo) AssignCourier(ctx context.Context, orderID, courierID string) (*domain.Order, error) {
	return r.order, nil
}
func (r *fakeRepo) AdminReassignStaff(ctx context.Context, orderID string, pickerID, courierID *string) (*domain.Order, error) {
	return r.order, nil
}
func (r *fakeRepo) GetAdminInsights(ctx context.Context, darkStoreID string, days int) (*domain.InsightsResponse, error) {
	return nil, nil
}
func (r *fakeRepo) GetOrderDetails(ctx context.Context, orderID, actorID string, role domain.ActorRole) (*domain.OrderDetailsResponse, error) {
	return nil, nil
}
func (r *fakeRepo) GetStaffStats(ctx context.Context, staffID string) (*domain.StaffStatsResponse, error) {
	return nil, nil
}
func (r *fakeRepo) CancelOrderItem(ctx context.Context, orderID, itemID, actorID, reason string, markOutOfStock bool) (*domain.Order, error) {
	return r.order, nil
}

func TestTwoStagePaymentFlow(t *testing.T) {
	ctx := context.Background()
	repo := &fakeRepo{}
	pay := &fakePaymentGateway{}
	svc := NewOrderService(repo, pay)

	// 1. Создание заказа инициирует холд на 500 руб.
	req := domain.CreateOrderRequest{IdempotencyKey: "key-1"}
	itemsField := reflect.ValueOf(&req).Elem().FieldByName("Items")
	itemsField.Set(reflect.MakeSlice(itemsField.Type(), 1, 1))

	order, err := svc.CreateOrder(ctx, "user-1", "store-1", req)
	if err != nil {
		t.Fatalf("CreateOrder failed: %v", err)
	}
	if !pay.initCalled || order.PaymentID != "pay_123" || order.Status != "awaiting_payment" {
		t.Fatalf("expected awaiting_payment with pay_123, got status=%s payID=%s", order.Status, order.PaymentID)
	}

	// 2. Вебхук AUTHORIZED подтверждает холд и переводит заказ в confirmed для сборщика
	order, err = svc.HandlePaymentWebhook(ctx, order.ID, "AUTHORIZED")
	if err != nil || order.Status != "confirmed" || order.PaymentStatus != "authorized" {
		t.Fatalf("expected confirmed+authorized after webhook, got %s+%s (err=%v)", order.Status, order.PaymentStatus, err)
	}

	// 3. Имитируем исключение товара на 125 руб. при сборке (итоговая сумма стала 375 руб.)
	repo.order.TotalAmount = 375

	// 4. Завершение сборки (ready) списывает только 375 руб. вместо 500 руб.
	order, err = svc.ChangeStatus(ctx, order.ID, domain.OrderStatusReady, "picker-1", domain.ActorRole("picker"))
	if err != nil {
		t.Fatalf("ChangeStatus ready failed: %v", err)
	}
	if !pay.captureCalled || pay.capturedAmount != 375 || order.PaymentStatus != "captured" {
		t.Fatalf("expected capture of 375, got called=%v amount=%v status=%s", pay.captureCalled, pay.capturedAmount, order.PaymentStatus)
	}

	// 5. Полная отмена заказа инициирует возврат/разморозку холда
	_, err = svc.CancelOrder(ctx, order.ID, "admin-1", domain.ActorRole("admin"))
	if err != nil || !pay.cancelCalled || pay.canceledAmount != 500 {
		t.Fatalf("expected cancel hold of 500, got called=%v amount=%v err=%v", pay.cancelCalled, pay.canceledAmount, err)
	}
}
