package handlers

import (
	"encoding/json"
	"net/http"
	"strconv"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/service"
)

type DarkStoreHandler struct {
	service *service.DarkStoreService
}

func NewDarkStoreHandler(
	service *service.DarkStoreService,
) *DarkStoreHandler {
	return &DarkStoreHandler{
		service: service,
	}
}

func (h *DarkStoreHandler) Resolve(
	w http.ResponseWriter,
	r *http.Request,
) {
	latString := r.URL.Query().Get("lat")
	lonString := r.URL.Query().Get("lon")

	if latString == "" || lonString == "" {
		http.Error(
			w,
			"lat and lon are required",
			http.StatusBadRequest,
		)
		return
	}

	latitude, err := strconv.ParseFloat(latString, 64)
	if err != nil {
		http.Error(
			w,
			"invalid lat",
			http.StatusBadRequest,
		)
		return
	}

	longitude, err := strconv.ParseFloat(lonString, 64)
	if err != nil {
		http.Error(
			w,
			"invalid lon",
			http.StatusBadRequest,
		)
		return
	}

	if latitude < -90 || latitude > 90 {
		http.Error(
			w,
			"lat must be between -90 and 90",
			http.StatusBadRequest,
		)
		return
	}

	if longitude < -180 || longitude > 180 {
		http.Error(
			w,
			"lon must be between -180 and 180",
			http.StatusBadRequest,
		)
		return
	}

	store, err := h.service.FindNearest(
		r.Context(),
		latitude,
		longitude,
	)
	if err != nil {
		http.Error(
			w,
			"failed to resolve dark store",
			http.StatusInternalServerError,
		)
		return
	}

	if store == nil {
		http.Error(
			w,
			"delivery unavailable",
			http.StatusNotFound,
		)
		return
	}

	w.Header().Set(
		"Content-Type",
		"application/json",
	)

	w.WriteHeader(http.StatusOK)

	if err := json.NewEncoder(w).Encode(store); err != nil {
		return
	}
}
