package handlers

import (
	"encoding/json"
	"errors"
	"net/http"
	"strconv"
	"strings"

	authmiddleware "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/middleware"
	darkstoreservice "github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/service"
	"github.com/jackc/pgx/v5/pgconn"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/domain"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/service"
	"github.com/go-chi/chi/v5"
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

func (h *CatalogHandler) GetProducts(w http.ResponseWriter, r *http.Request) {
	latString := r.URL.Query().Get("lat")
	lonString := r.URL.Query().Get("lon")
	category := r.URL.Query().Get("category")

	if latString == "" || lonString == "" {
		http.Error(w, "lat and lon are required", http.StatusBadRequest)
		return
	}

	latitude, err := strconv.ParseFloat(latString, 64)
	if err != nil || latitude < -90 || latitude > 90 {
		http.Error(w, "invalid lat", http.StatusBadRequest)
		return
	}

	longitude, err := strconv.ParseFloat(lonString, 64)
	if err != nil || longitude < -180 || longitude > 180 {
		http.Error(w, "invalid lon", http.StatusBadRequest)
		return
	}

	darkStore, err := h.darkStoreService.FindNearest(r.Context(), latitude, longitude)
	if err != nil {
		http.Error(w, "failed to resolve dark store", http.StatusInternalServerError)
		return
	}
	if darkStore == nil {
		anyStore, _ := h.darkStoreService.FindNearestAny(r.Context(), latitude, longitude)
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

	products, err := h.catalogService.GetProducts(r.Context(), darkStore.ID, category)
	if err != nil {
		http.Error(w, "failed to load catalog", http.StatusInternalServerError)
		return
	}

	response := CatalogResponse{
		DarkStore: darkStore,
		Products:  products,
	}

	writeJSON(w, http.StatusOK, response)
}

func (h *CatalogHandler) requireAdmin(w http.ResponseWriter, r *http.Request) bool {
	role, ok := authmiddleware.Role(r.Context())
	if !ok || role.String() != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return false
	}
	return true
}

func (h *CatalogHandler) ListAdminProducts(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	darkStoreID := r.URL.Query().Get("dark_store_id")
	if darkStoreID == "" {
		writeError(w, http.StatusBadRequest, "dark_store_id is required")
		return
	}

	products, err := h.catalogService.GetAdminProducts(r.Context(), darkStoreID)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "failed to load products")
		return
	}
	writeJSON(w, http.StatusOK, products)
}

func (h *CatalogHandler) SetInventoryAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	darkStoreID := chi.URLParam(r, "id")
	var req domain.UpdateInventoryRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if darkStoreID == "" || req.ProductID == "" || req.Quantity < 0 {
		writeError(w, http.StatusBadRequest, "invalid inventory fields")
		return
	}

	if err := h.catalogService.SetInventory(r.Context(), darkStoreID, req.ProductID, req.Quantity); err != nil {
		writeError(w, http.StatusInternalServerError, "failed to update inventory")
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "updated"})
}

func writeCatalogError(w http.ResponseWriter, fallback string, err error) {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23505" {
		switch {
		case strings.Contains(pgErr.ConstraintName, "barcode"):
			writeError(w, http.StatusConflict, "Товар с таким штрихкодом уже существует в базе")
			return
		case strings.Contains(pgErr.ConstraintName, "external_id"):
			writeError(w, http.StatusConflict, "Товар с таким артикулом 1С уже существует в базе")
			return
		default:
			writeError(w, http.StatusConflict, "Обнаружен дубликат уникального поля")
			return
		}
	}
	writeError(w, http.StatusInternalServerError, fallback+": "+err.Error())
}

func (h *CatalogHandler) UpdateProductAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	productID := chi.URLParam(r, "id")
	var req domain.UpdateProductRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if productID == "" || strings.TrimSpace(req.Name) == "" || req.Price < 0 {
		writeError(w, http.StatusBadRequest, "invalid product fields")
		return
	}

	if err := h.catalogService.UpdateProduct(r.Context(), productID, req); err != nil {
		writeCatalogError(w, "failed to update product", err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "updated"})
}

func (h *CatalogHandler) BulkSyncAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	var req domain.BulkSyncRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if len(req.Items) == 0 {
		writeError(w, http.StatusBadRequest, "items are required")
		return
	}

	count, err := h.catalogService.BulkSync(r.Context(), req)
	if err != nil {
		writeCatalogError(w, "bulk sync failed", err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"synced": count})
}

func (h *CatalogHandler) SetProductSnoozeAdmin(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	darkStoreID := chi.URLParam(r, "id")
	var req domain.SnoozeProductRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if darkStoreID == "" || req.ProductID == "" {
		writeError(w, http.StatusBadRequest, "dark store id and product id are required")
		return
	}

	if err := h.catalogService.SetProductSnooze(r.Context(), darkStoreID, req); err != nil {
		writeCatalogError(w, "failed to snooze product", err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
}
