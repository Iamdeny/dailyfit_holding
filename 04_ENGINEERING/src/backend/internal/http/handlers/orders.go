package handlers

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"

	authmiddleware "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/middleware"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
	orderservice "github.com/Iamdeny/dailyfit_holding/backend/internal/orders/service"

	darkstoreservice "github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/service"
)

type OrderHandler struct {
	orderService     *orderservice.OrderService
	darkStoreService *darkstoreservice.DarkStoreService
}

func NewOrderHandler(
	orderService *orderservice.OrderService,
	darkStoreService *darkstoreservice.DarkStoreService,
) *OrderHandler {
	return &OrderHandler{
		orderService:     orderService,
		darkStoreService: darkStoreService,
	}
}

// ---------------------------------------------------------
// Create Order
// ---------------------------------------------------------

func (h *OrderHandler) CreateOrder(
	w http.ResponseWriter,
	r *http.Request,
) {
	userID, ok := authmiddleware.UserID(
		r.Context(),
	)
	if !ok || userID == "" {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	var request domain.CreateOrderRequest

	if err := json.NewDecoder(
		r.Body,
	).Decode(&request); err != nil {
		http.Error(
			w,
			"invalid request body",
			http.StatusBadRequest,
		)
		return
	}

	if request.IdempotencyKey == "" {
		http.Error(
			w,
			"idempotency_key is required",
			http.StatusBadRequest,
		)
		return
	}

	if len(request.Items) == 0 {
		http.Error(
			w,
			"items are required",
			http.StatusBadRequest,
		)
		return
	}

	if request.Latitude < -90 ||
		request.Latitude > 90 {
		http.Error(
			w,
			"invalid latitude",
			http.StatusBadRequest,
		)
		return
	}

	if request.Longitude < -180 ||
		request.Longitude > 180 {
		http.Error(
			w,
			"invalid longitude",
			http.StatusBadRequest,
		)
		return
	}

	darkStore, err := h.darkStoreService.FindNearest(
		r.Context(),
		request.Latitude,
		request.Longitude,
	)
	if err != nil {
		http.Error(
			w,
			"failed to resolve dark store",
			http.StatusInternalServerError,
		)
		return
	}

	if darkStore == nil {
		http.Error(
			w,
			"delivery unavailable",
			http.StatusNotFound,
		)
		return
	}

	order, err := h.orderService.CreateOrder(
		r.Context(),
		userID,
		darkStore.ID,
		request,
	)
	if err != nil {
		message := err.Error()

		switch {
		case strings.Contains(
			message,
			"insufficient stock",
		):
			http.Error(
				w,
				message,
				http.StatusConflict,
			)

		case strings.Contains(
			message,
			"product",
		):
			http.Error(
				w,
				message,
				http.StatusBadRequest,
			)

		case strings.Contains(
			message,
			"idempotency_key",
		):
			http.Error(
				w,
				message,
				http.StatusBadRequest,
			)

		default:
			http.Error(
				w,
				"failed to create order",
				http.StatusInternalServerError,
			)
		}

		return
	}

	writeJSON(
		w,
		http.StatusCreated,
		order,
	)
}

// ---------------------------------------------------------
// List Orders
// ---------------------------------------------------------

func (h *OrderHandler) ListOrders(
	w http.ResponseWriter,
	r *http.Request,
) {
	userID, ok := authmiddleware.UserID(
		r.Context(),
	)
	if !ok || userID == "" {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	userRole, ok := authmiddleware.Role(
		r.Context(),
	)
	if !ok {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	actorRole := domain.ActorRole(
		userRole.String(),
	)

	if !actorRole.IsValid() {
		http.Error(
			w,
			"invalid actor role",
			http.StatusUnauthorized,
		)
		return
	}

	limit := 20
	offset := 0

	if value := r.URL.Query().Get("limit"); value != "" {
		var parsed int

		if _, err := fmt.Sscanf(
			value,
			"%d",
			&parsed,
		); err != nil {
			http.Error(
				w,
				"invalid limit",
				http.StatusBadRequest,
			)
			return
		}

		limit = parsed
	}

	if value := r.URL.Query().Get("offset"); value != "" {
		var parsed int

		if _, err := fmt.Sscanf(
			value,
			"%d",
			&parsed,
		); err != nil {
			http.Error(
				w,
				"invalid offset",
				http.StatusBadRequest,
			)
			return
		}

		offset = parsed
	}

	if limit <= 0 ||
		limit > 100 {
		http.Error(
			w,
			"limit must be between 1 and 100",
			http.StatusBadRequest,
		)
		return
	}

	if offset < 0 {
		http.Error(
			w,
			"offset must be >= 0",
			http.StatusBadRequest,
		)
		return
	}

	orders, err := h.orderService.ListOrders(
		r.Context(),
		userID,
		actorRole,
		limit,
		offset,
	)
	if err != nil {
		http.Error(
			w,
			"failed to load orders",
			http.StatusInternalServerError,
		)
		return
	}

	writeJSON(
		w,
		http.StatusOK,
		orders,
	)
}

// ---------------------------------------------------------
// Get Order
// ---------------------------------------------------------

func (h *OrderHandler) GetOrder(
	w http.ResponseWriter,
	r *http.Request,
) {
	orderID := chi.URLParam(
		r,
		"id",
	)

	if orderID == "" {
		http.Error(
			w,
			"order id is required",
			http.StatusBadRequest,
		)
		return
	}

	userID, ok := authmiddleware.UserID(
		r.Context(),
	)
	if !ok || userID == "" {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	userRole, ok := authmiddleware.Role(
		r.Context(),
	)
	if !ok {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	actorRole := domain.ActorRole(
		userRole.String(),
	)

	if !actorRole.IsValid() {
		http.Error(
			w,
			"invalid actor role",
			http.StatusUnauthorized,
		)
		return
	}

	order, err := h.orderService.GetOrder(
		r.Context(),
		orderID,
		userID,
		actorRole,
	)
	if err != nil {
		if strings.Contains(
			err.Error(),
			"not found",
		) {
			http.Error(
				w,
				"order not found",
				http.StatusNotFound,
			)
			return
		}

		http.Error(
			w,
			"failed to load order",
			http.StatusInternalServerError,
		)
		return
	}

	writeJSON(
		w,
		http.StatusOK,
		order,
	)
}

// ---------------------------------------------------------
// Assign Picker
// ---------------------------------------------------------

func (h *OrderHandler) AssignPicker(
	w http.ResponseWriter,
	r *http.Request,
) {
	orderID := chi.URLParam(
		r,
		"id",
	)

	if orderID == "" {
		http.Error(
			w,
			"order id is required",
			http.StatusBadRequest,
		)
		return
	}

	userID, ok := authmiddleware.UserID(
		r.Context(),
	)
	if !ok || userID == "" {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	userRole, ok := authmiddleware.Role(
		r.Context(),
	)
	if !ok {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	if userRole.String() != "picker" {
		http.Error(
			w,
			"picker role required",
			http.StatusForbidden,
		)
		return
	}

	order, err := h.orderService.AssignPicker(
		r.Context(),
		orderID,
		userID,
	)
	if err != nil {
		message := err.Error()

		switch {
		case strings.Contains(
			message,
			"not found",
		):
			http.Error(
				w,
				message,
				http.StatusNotFound,
			)

		case strings.Contains(
			message,
			"not assigned",
		):
			http.Error(
				w,
				message,
				http.StatusForbidden,
			)

		case strings.Contains(
			message,
			"not available",
		):
			http.Error(
				w,
				message,
				http.StatusConflict,
			)

		default:
			http.Error(
				w,
				message,
				http.StatusInternalServerError,
			)
		}

		return
	}

	writeJSON(
		w,
		http.StatusOK,
		order,
	)
}

// ---------------------------------------------------------
// Assign Courier
// ---------------------------------------------------------

func (h *OrderHandler) AssignCourier(
	w http.ResponseWriter,
	r *http.Request,
) {
	orderID := chi.URLParam(
		r,
		"id",
	)

	if orderID == "" {
		http.Error(
			w,
			"order id is required",
			http.StatusBadRequest,
		)
		return
	}

	userID, ok := authmiddleware.UserID(
		r.Context(),
	)
	if !ok || userID == "" {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	userRole, ok := authmiddleware.Role(
		r.Context(),
	)
	if !ok {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	if userRole.String() != "courier" {
		http.Error(
			w,
			"courier role required",
			http.StatusForbidden,
		)
		return
	}

	order, err := h.orderService.AssignCourier(
		r.Context(),
		orderID,
		userID,
	)
	if err != nil {
		message := err.Error()

		switch {
		case strings.Contains(
			message,
			"not found",
		):
			http.Error(
				w,
				message,
				http.StatusNotFound,
			)

		case strings.Contains(
			message,
			"not assigned",
		):
			http.Error(
				w,
				message,
				http.StatusForbidden,
			)

		case strings.Contains(
			message,
			"not available",
		):
			http.Error(
				w,
				message,
				http.StatusConflict,
			)

		default:
			http.Error(
				w,
				message,
				http.StatusInternalServerError,
			)
		}

		return
	}

	writeJSON(
		w,
		http.StatusOK,
		order,
	)
}

// ---------------------------------------------------------
// Cancel Order
// ---------------------------------------------------------

func (h *OrderHandler) CancelOrder(
	w http.ResponseWriter,
	r *http.Request,
) {
	orderID := chi.URLParam(
		r,
		"id",
	)

	if orderID == "" {
		http.Error(
			w,
			"order id is required",
			http.StatusBadRequest,
		)
		return
	}

	userID, ok := authmiddleware.UserID(
		r.Context(),
	)
	if !ok || userID == "" {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	userRole, ok := authmiddleware.Role(
		r.Context(),
	)
	if !ok {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	actorRole := domain.ActorRole(
		userRole.String(),
	)

	if !actorRole.IsValid() {
		http.Error(
			w,
			"invalid actor role",
			http.StatusUnauthorized,
		)
		return
	}

	order, err := h.orderService.CancelOrder(
		r.Context(),
		orderID,
		userID,
		actorRole,
	)
	if err != nil {
		message := err.Error()

		switch {
		case strings.Contains(
			message,
			"not found",
		):
			http.Error(
				w,
				message,
				http.StatusNotFound,
			)

		case strings.Contains(
			message,
			"forbidden",
		):
			http.Error(
				w,
				message,
				http.StatusForbidden,
			)

		case strings.Contains(
			message,
			"cannot cancel",
		):
			http.Error(
				w,
				message,
				http.StatusForbidden,
			)

		case strings.Contains(
			message,
			"cannot be cancelled",
		):
			http.Error(
				w,
				message,
				http.StatusConflict,
			)

		case strings.Contains(
			message,
			"failed to release inventory",
		):
			http.Error(
				w,
				message,
				http.StatusConflict,
			)

		case strings.Contains(
			message,
			"invalid actor role",
		):
			http.Error(
				w,
				message,
				http.StatusUnauthorized,
			)

		default:
			http.Error(
				w,
				"failed to cancel order",
				http.StatusInternalServerError,
			)
		}

		return
	}

	writeJSON(
		w,
		http.StatusOK,
		order,
	)
}

// ---------------------------------------------------------
// Change Order Status
// ---------------------------------------------------------

func (h *OrderHandler) ChangeStatus(
	w http.ResponseWriter,
	r *http.Request,
) {
	orderID := chi.URLParam(
		r,
		"id",
	)

	if orderID == "" {
		http.Error(
			w,
			"order id is required",
			http.StatusBadRequest,
		)
		return
	}

	var request domain.ChangeOrderStatusRequest

	if err := json.NewDecoder(
		r.Body,
	).Decode(&request); err != nil {
		http.Error(
			w,
			"invalid request body",
			http.StatusBadRequest,
		)
		return
	}

	targetStatus := domain.OrderStatus(
		request.Status,
	)

	if !targetStatus.IsValid() {
		http.Error(
			w,
			"invalid order status",
			http.StatusBadRequest,
		)
		return
	}

	userID, ok := authmiddleware.UserID(
		r.Context(),
	)
	if !ok || userID == "" {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	userRole, ok := authmiddleware.Role(
		r.Context(),
	)
	if !ok {
		http.Error(
			w,
			"authentication required",
			http.StatusUnauthorized,
		)
		return
	}

	actorRole := domain.ActorRole(
		userRole.String(),
	)

	if !actorRole.IsValid() {
		http.Error(
			w,
			"invalid actor role",
			http.StatusUnauthorized,
		)
		return
	}

	order, err := h.orderService.ChangeStatus(
		r.Context(),
		orderID,
		targetStatus,
		userID,
		actorRole,
	)
	if err != nil {
		message := err.Error()

		switch {
		case strings.Contains(
			message,
			"not found",
		):
			http.Error(
				w,
				message,
				http.StatusNotFound,
			)

		case strings.Contains(
			message,
			"forbidden:",
		):
			http.Error(
				w,
				message,
				http.StatusForbidden,
			)

		case strings.Contains(
			message,
			"invalid actor role",
		):
			http.Error(
				w,
				message,
				http.StatusUnauthorized,
			)

		case strings.Contains(
			message,
			"invalid target order status",
		):
			http.Error(
				w,
				message,
				http.StatusBadRequest,
			)

		case strings.Contains(
			message,
			"invalid current order status",
		):
			http.Error(
				w,
				message,
				http.StatusInternalServerError,
			)

		case strings.Contains(
			message,
			"already in status",
		):
			http.Error(
				w,
				message,
				http.StatusConflict,
			)

		case strings.Contains(
			message,
			"invalid order transition",
		):
			http.Error(
				w,
				message,
				http.StatusConflict,
			)

		case strings.Contains(
			message,
			"cannot perform transition",
		):
			http.Error(
				w,
				message,
				http.StatusForbidden,
			)

		default:
			http.Error(
				w,
				message,
				http.StatusInternalServerError,
			)
		}

		return
	}

	writeJSON(
		w,
		http.StatusOK,
		order,
	)
}

// ---------------------------------------------------------
// JSON Helper
// ---------------------------------------------------------

func writeJSON(
	w http.ResponseWriter,
	status int,
	value any,
) {
	w.Header().Set(
		"Content-Type",
		"application/json",
	)

	w.WriteHeader(status)

	_ = json.NewEncoder(
		w,
	).Encode(value)
}
