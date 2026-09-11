package handlers

import (
	"encoding/json"
	"net/http"
	"strconv"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/service"
	darkstoreservice "github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/service"
)

type CatalogHandler struct {
	catalogService   *service.CatalogService
	darkStoreService *darkstoreservice.DarkStoreService
}

func NewCatalogHandler(
	catalogService *service.CatalogService,
	darkStoreService *darkstoreservice.DarkStoreService,
) *CatalogHandler {
	return &CatalogHandler{
		catalogService:   catalogService,
		darkStoreService: darkStoreService,
	}
}

func (h *CatalogHandler) GetProducts(
	w http.ResponseWriter,
	r *http.Request,
) {
	latString := r.URL.Query().Get("lat")
	lonString := r.URL.Query().Get("lon")
	category := r.URL.Query().Get("category")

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

	darkStore, err := h.darkStoreService.FindNearest(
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

	if darkStore == nil {
		http.Error(
			w,
			"delivery unavailable",
			http.StatusNotFound,
		)
		return
	}

	products, err := h.catalogService.GetProducts(
		r.Context(),
		darkStore.ID,
		category,
	)
	if err != nil {
		http.Error(
			w,
			"failed to load catalog",
			http.StatusInternalServerError,
		)
		return
	}

	response := CatalogResponse{
		DarkStore: darkStore,
		Products:  products,
	}

	w.Header().Set(
		"Content-Type",
		"application/json",
	)

	w.WriteHeader(http.StatusOK)

	if err := json.NewEncoder(w).Encode(response); err != nil {
		return
	}
}
