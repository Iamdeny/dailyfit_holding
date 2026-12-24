package handlers

import (
	"encoding/json"
	"errors"
	"net/http"
	"strconv"
	"strings"

	authmiddleware "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/middleware"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/realtime"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/domain"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/repository"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/service"
	"github.com/go-chi/chi/v5"
)

type DarkStoreHandler struct {
	service *service.DarkStoreService
	broker  *realtime.Broker
}

func NewDarkStoreHandler(service *service.DarkStoreService, broker *realtime.Broker) *DarkStoreHandler {
	return &DarkStoreHandler{service: service, broker: broker}
}

func (h *DarkStoreHandler) requireAdmin(w http.ResponseWriter, r *http.Request) bool {
	role, ok := authmiddleware.Role(r.Context())
	if !ok || role.String() != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return false
	}
	return true
}

func (h *DarkStoreHandler) Resolve(w http.ResponseWriter, r *http.Request) {
	latString := r.URL.Query().Get("lat")
	lonString := r.URL.Query().Get("lon")

	if latString == "" || lonString == "" {
		writeError(w, http.StatusBadRequest, "lat and lon are required")
		return
	}

	latitude, err := strconv.ParseFloat(latString, 64)
	if err != nil || latitude < -90 || latitude > 90 {
		writeError(w, http.StatusBadRequest, "invalid lat")
		return
	}

	longitude, err := strconv.ParseFloat(lonString, 64)
	if err != nil || longitude < -180 || longitude > 180 {
		writeError(w, http.StatusBadRequest, "invalid lon")
		return
	}

	store, err := h.service.FindNearest(r.Context(), latitude, longitude)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "failed to resolve dark store")
		return
	}
	if store == nil {
		anyStore, _ := h.service.FindNearestAny(r.Context(), latitude, longitude)
		if anyStore == nil {
			writeJSON(w, http.StatusNotFound, map[string]any{
				"error":  "delivery unavailable",
				"reason": "out_of_zone",
			})
			return
		}
		if !anyStore.IsActive {
			writeJSON(w, http.StatusNotFound, map[string]any{
				"error":      "delivery unavailable",
				"reason":     "paused",
				"store_name": anyStore.Name,
			})
			return
		}
		writeJSON(w, http.StatusNotFound, map[string]any{
			"error":      "delivery unavailable",
			"reason":     "closed",
			"store_name": anyStore.Name,
			"open_time":  anyStore.OpenTime,
			"close_time": anyStore.CloseTime,
		})
		return
	}

	writeJSON(w, http.StatusOK, store)
}

func (h *DarkStoreHandler) ListAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	stores, err := h.service.ListAll(r.Context())
	if err != nil {
		writeError(w, http.StatusInternalServerError, "failed to load dark stores")
		return
	}

	writeJSON(w, http.StatusOK, stores)
}

func (h *DarkStoreHandler) CreateAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	var req domain.CreateDarkStoreRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	req.Name = strings.TrimSpace(req.Name)
	req.Address = strings.TrimSpace(req.Address)
	if req.Name == "" || req.Address == "" {
		writeError(w, http.StatusBadRequest, "name and address are required")
		return
	}
	if req.DeliveryRadiusM <= 0 {
		req.DeliveryRadiusM = 5000
	}

	store, err := h.service.Create(r.Context(), req)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "failed to create dark store")
		return
	}

	writeJSON(w, http.StatusCreated, store)
}

func (h *DarkStoreHandler) UpdateAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	id := chi.URLParam(r, "id")
	if id == "" {
		writeError(w, http.StatusBadRequest, "dark store id is required")
		return
	}

	var req domain.UpdateDarkStoreRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	req.Name = strings.TrimSpace(req.Name)
	req.Address = strings.TrimSpace(req.Address)
	if req.Name == "" || req.Address == "" || req.DeliveryRadiusM <= 0 {
		writeError(w, http.StatusBadRequest, "invalid dark store fields")
		return
	}

			store, err := h.service.Update(r.Context(), id, req)
	if err != nil {
		if errors.Is(err, repository.ErrDarkStoreNotFound) {
			writeError(w, http.StatusNotFound, err.Error())
			return
		}
		writeError(w, http.StatusInternalServerError, "failed to update dark store")
		return
	}

	if h.broker != nil {
		h.broker.Publish("dark_store.updated", "", id)
	}

	writeJSON(w, http.StatusOK, store)
}



func (h *DarkStoreHandler) SetBusyModeAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	id := chi.URLParam(r, "id")
	if id == "" {
		writeError(w, http.StatusBadRequest, "dark store id is required")
		return
	}

	var req domain.SetBusyModeRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

		if err := h.service.SetBusyMode(r.Context(), id, req); err != nil {
		if errors.Is(err, repository.ErrDarkStoreNotFound) {
			writeError(w, http.StatusNotFound, err.Error())
			return
		}
		writeError(w, http.StatusInternalServerError, "failed to set busy mode")
		return
	}

	if h.broker != nil {
		h.broker.Publish("dark_store.updated", "", id)
	}

	writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
}


