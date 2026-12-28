package handlers

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strconv"

	"github.com/go-chi/chi/v5"

	authmiddleware "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/middleware"
	darkstoreservice "github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/service"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
	orderservice "github.com/Iamdeny/dailyfit_holding/backend/internal/orders/service"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/payments/tbank"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/realtime"
)

type OrderHandler struct {
	orderService     *orderservice.OrderService
	darkStoreService *darkstoreservice.DarkStoreService
	broker           *realtime.Broker
	tbankClient      *tbank.Client
}

func NewOrderHandler(
	orderService *orderservice.OrderService,
	darkStoreService *darkstoreservice.DarkStoreService,
	broker *realtime.Broker,
	tbankClient *tbank.Client,
) *OrderHandler {
	return &OrderHandler{
		orderService:     orderService,
		darkStoreService: darkStoreService,
		broker:           broker,
		tbankClient:      tbankClient,
	}
}

func (h *OrderHandler) extractActor(r *http.Request) (string, domain.ActorRole, bool) {
	userID, ok := authmiddleware.UserID(r.Context())
	if !ok || userID == "" {
		return "", "", false
	}
	userRole, ok := authmiddleware.Role(r.Context())
	if !ok {
		return "", "", false
	}
	actorRole := domain.ActorRole(userRole.String())
	if !actorRole.IsValid() {
		return "", "", false
	}
	return userID, actorRole, true
}

func (h *OrderHandler) handleServiceError(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, domain.ErrNotFound):
		writeError(w, http.StatusNotFound, err.Error())
	case errors.Is(err, domain.ErrForbidden):
		writeError(w, http.StatusForbidden, err.Error())
	case errors.Is(err, domain.ErrInsufficientStock),
		errors.Is(err, domain.ErrConflict),
		errors.Is(err, domain.ErrInvalidTransition):
		writeError(w, http.StatusConflict, err.Error())
	case errors.Is(err, domain.ErrInvalidInput):
		writeError(w, http.StatusBadRequest, err.Error())
	default:
		writeError(w, http.StatusInternalServerError, err.Error())

	}
}

func (h *OrderHandler) CreateOrder(w http.ResponseWriter, r *http.Request) {
	userID, _, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}

	var request domain.CreateOrderRequest
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	if err := dec.Decode(&request); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	if request.IdempotencyKey == "" {
		writeError(w, http.StatusBadRequest, "idempotency_key is required")
		return
	}
	if len(request.Items) == 0 {
		writeError(w, http.StatusBadRequest, "items are required")
		return
	}
	if request.Latitude < -90 || request.Latitude > 90 ||
		request.Longitude < -180 || request.Longitude > 180 ||
		(request.Latitude == 0 && request.Longitude == 0) {
		writeError(w, http.StatusBadRequest, "invalid coordinates")
		return
	}

	darkStore, err := h.darkStoreService.FindNearest(r.Context(), request.Latitude, request.Longitude)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "failed to resolve dark store")
		return
	}
	if darkStore == nil {
		writeError(w, http.StatusNotFound, "delivery unavailable")
		return
	}

	order, err := h.orderService.CreateOrder(r.Context(), userID, darkStore.ID, request)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	h.broker.Publish("order.created", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusCreated, order)
}

func (h *OrderHandler) ListOrders(w http.ResponseWriter, r *http.Request) {
	userID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}

	limit := 20
	offset := 0

	if val := r.URL.Query().Get("limit"); val != "" {
		parsed, err := strconv.Atoi(val)
		if err != nil || parsed <= 0 || parsed > 100 {
			writeError(w, http.StatusBadRequest, "limit must be between 1 and 100")
			return
		}
		limit = parsed
	}

	if val := r.URL.Query().Get("offset"); val != "" {
		parsed, err := strconv.Atoi(val)
		if err != nil || parsed < 0 {
			writeError(w, http.StatusBadRequest, "offset must be >= 0")
			return
		}
		offset = parsed
	}

	orders, err := h.orderService.ListOrders(r.Context(), userID, actorRole, limit, offset)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	writeJSON(w, http.StatusOK, orders)
}

func (h *OrderHandler) GetOrder(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	if orderID == "" {
		writeError(w, http.StatusBadRequest, "order id is required")
		return
	}

	userID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}

	order, err := h.orderService.GetOrder(r.Context(), orderID, userID, actorRole)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	writeJSON(w, http.StatusOK, order)
}

func (h *OrderHandler) AssignPicker(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	if orderID == "" {
		writeError(w, http.StatusBadRequest, "order id is required")
		return
	}

	userID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}
	if actorRole != "picker" {
		writeError(w, http.StatusForbidden, "picker role required")
		return
	}

	order, err := h.orderService.AssignPicker(r.Context(), orderID, userID)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	h.broker.Publish("order.updated", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusOK, order)
}

func (h *OrderHandler) AssignCourier(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	if orderID == "" {
		writeError(w, http.StatusBadRequest, "order id is required")
		return
	}

	userID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}
	if actorRole != "courier" {
		writeError(w, http.StatusForbidden, "courier role required")
		return
	}

	order, err := h.orderService.AssignCourier(r.Context(), orderID, userID)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}
	h.broker.Publish("order.updated", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusOK, order)
}

func (h *OrderHandler) CancelOrder(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	if orderID == "" {
		writeError(w, http.StatusBadRequest, "order id is required")
		return
	}

	userID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}

	order, err := h.orderService.CancelOrder(r.Context(), orderID, userID, actorRole)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	h.broker.Publish("order.cancelled", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusOK, order)
}

func (h *OrderHandler) ChangeStatus(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	if orderID == "" {
		writeError(w, http.StatusBadRequest, "order id is required")
		return
	}

	var request domain.ChangeOrderStatusRequest
	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	targetStatus := domain.OrderStatus(request.Status)
	if !targetStatus.IsValid() {
		writeError(w, http.StatusBadRequest, "invalid order status")
		return
	}

	userID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}

	order, err := h.orderService.ChangeStatus(r.Context(), orderID, targetStatus, userID, actorRole)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	h.broker.Publish("order.status_changed", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusOK, order)
}

func writeJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(value)
}

func writeError(w http.ResponseWriter, status int, message string) {
	writeJSON(w, status, map[string]string{"error": message})
}

func (h *OrderHandler) AdminReassignStaff(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	if orderID == "" {
		writeError(w, http.StatusBadRequest, "order id is required")
		return
	}

	_, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}
	if actorRole != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return
	}

	var req domain.AdminReassignRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	order, err := h.orderService.AdminReassignStaff(r.Context(), orderID, req.PickerID, req.CourierID)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	h.broker.Publish("order.updated", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusOK, order)
}

func (h *OrderHandler) GetAdminInsights(w http.ResponseWriter, r *http.Request) {
	_, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}
	if actorRole != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return
	}

	darkStoreID := r.URL.Query().Get("dark_store_id")
	days := 0
	if val := r.URL.Query().Get("days"); val != "" {
		if parsed, err := strconv.Atoi(val); err == nil && parsed >= 0 {
			days = parsed
		}
	}

	insights, err := h.orderService.GetAdminInsights(r.Context(), darkStoreID, days)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	writeJSON(w, http.StatusOK, insights)
}

func (h *OrderHandler) GetOrderDetails(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	if orderID == "" {
		writeError(w, http.StatusBadRequest, "order id is required")
		return
	}

	actorUserID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}

	details, err := h.orderService.GetOrderDetails(r.Context(), orderID, actorUserID, actorRole)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	writeJSON(w, http.StatusOK, details)
}

func (h *OrderHandler) GetStaffStats(w http.ResponseWriter, r *http.Request) {
	role, ok := authmiddleware.Role(r.Context())
	if !ok || role.String() != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return
	}

	staffID := chi.URLParam(r, "id")
	stats, err := h.orderService.GetStaffStats(r.Context(), staffID)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	writeJSON(w, http.StatusOK, stats)
}

func (h *OrderHandler) AdminCancelOrderItem(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	itemID := chi.URLParam(r, "itemId")
	if orderID == "" || itemID == "" {
		writeError(w, http.StatusBadRequest, "order id and item id are required")
		return
	}

	actorUserID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}
	if actorRole != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return
	}

	var req domain.CancelOrderItemRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	order, err := h.orderService.CancelOrderItem(
		r.Context(),
		orderID,
		itemID,
		actorUserID,
		req.Reason,
		req.MarkOutOfStock,
	)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	h.broker.Publish("order.item_excluded", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusOK, order)
}

func (h *OrderHandler) PickerExcludeOrderItem(w http.ResponseWriter, r *http.Request) {
	orderID := chi.URLParam(r, "id")
	itemID := chi.URLParam(r, "itemId")
	if orderID == "" || itemID == "" {
		writeError(w, http.StatusBadRequest, "order id and item id are required")
		return
	}

	actorUserID, actorRole, ok := h.extractActor(r)
	if !ok {
		writeError(w, http.StatusUnauthorized, "authentication required")
		return
	}
	if actorRole != "picker" {
		writeError(w, http.StatusForbidden, "picker role required")
		return
	}

	existing, err := h.orderService.GetOrder(r.Context(), orderID, actorUserID, domain.ActorRole(actorRole))

	if err != nil {
		h.handleServiceError(w, err)
		return
	}
	if existing.PickerID == nil || *existing.PickerID != actorUserID {
		writeError(w, http.StatusForbidden, "this order is not assigned to you")
		return
	}
	if existing.Status != "assembling" {
		writeError(w, http.StatusConflict, "items can only be excluded while order is assembling")
		return
	}

	var req domain.CancelOrderItemRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if req.Reason == "" {
		req.Reason = "Товар отсутствует на складе"
	}

	order, err := h.orderService.CancelOrderItem(
		r.Context(),
		orderID,
		itemID,
		actorUserID,
		req.Reason,
		req.MarkOutOfStock,
	)
	if err != nil {
		h.handleServiceError(w, err)
		return
	}

	h.broker.Publish("order.item_excluded", order.ID, order.DarkStoreID)
	writeJSON(w, http.StatusOK, order)
}

func (h *OrderHandler) TBankWebhook(w http.ResponseWriter, r *http.Request) {
	var payload map[string]any
	if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
		http.Error(w, "invalid json", http.StatusBadRequest)
		return
	}
	fmt.Printf("[TBANK WEBHOOK]: %+v\n", payload)

	if h.tbankClient != nil && !h.tbankClient.VerifyWebhookToken(payload) {
		fmt.Println("[TBANK WEBHOOK]: invalid token")
		http.Error(w, "invalid token", http.StatusForbidden)
		return
	}

	orderID, _ := payload["OrderId"].(string)
	status, _ := payload["Status"].(string)
	paymentID := fmt.Sprintf("%v", payload["PaymentId"])

	if orderID != "" && status != "" {
		if err := h.orderService.HandleTBankWebhook(r.Context(), orderID, paymentID, status); err != nil {
			fmt.Printf("[TBANK WEBHOOK ERR]: %v\n", err)
		}
	}

	w.Header().Set("Content-Type", "text/plain; charset=utf-8")
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write([]byte("OK"))
}
