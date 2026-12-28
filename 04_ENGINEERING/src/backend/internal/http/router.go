package httpapi

import (
	"net/http"

	"github.com/go-chi/chi/v5"

	authjwt "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/jwt"
	authmiddleware "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/middleware"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/http/handlers"
)

func corsMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")

		if reqHeaders := r.Header.Get("Access-Control-Request-Headers"); reqHeaders != "" {
			w.Header().Set("Access-Control-Allow-Headers", reqHeaders)
		} else {
			w.Header().Set("Access-Control-Allow-Headers", "Accept, Authorization, Content-Type, Cache-Control, X-Darkstore-Id, Idempotency-Key")
		}

		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}

		next.ServeHTTP(w, r)
	})
}

func NewRouter(
	authHandler *handlers.AuthHandler,
	catalogHandler *handlers.CatalogHandler,
	darkStoreHandler *handlers.DarkStoreHandler,
	orderHandler *handlers.OrderHandler,
	jwtManager *authjwt.Manager,
	eventBroker http.Handler,
) http.Handler {
	r := chi.NewRouter()

	r.Use(corsMiddleware)

	// ---------------------------------------------------------
	// Health & Realtime SSE
	// ---------------------------------------------------------

	r.Get("/health", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("ok"))
	})
	if eventBroker != nil {
		r.Get("/api/v1/events/stream", eventBroker.ServeHTTP)
	}

	// ---------------------------------------------------------
	// Auth
	// ---------------------------------------------------------

	r.Post("/api/v1/auth/dev/login", authHandler.DevLogin)
	r.Post("/api/v1/auth/dev/register", authHandler.DevRegister)
	r.Post("/api/v1/auth/otp/request", authHandler.RequestOTP)
	r.Post("/api/v1/auth/otp/verify", authHandler.VerifyOTP)


	// ---------------------------------------------------------
	// Public catalog & Payment Webhooks
	// ---------------------------------------------------------

	r.Get("/api/v1/catalog", catalogHandler.GetProducts)
	r.Get("/api/v1/dark-stores/resolve", darkStoreHandler.Resolve)
	r.Post("/api/v1/payments/tbank/webhook", orderHandler.TBankWebhook)

	// ---------------------------------------------------------
	// Protected routes (JWT required)
	// ---------------------------------------------------------

	r.Group(func(r chi.Router) {
		r.Use(authmiddleware.RequireAuth(jwtManager))

		// Orders
		r.Get("/api/v1/orders", orderHandler.ListOrders)
		r.Get("/api/v1/orders/{id}", orderHandler.GetOrder)
		r.Get("/api/v1/orders/{id}/details", orderHandler.GetOrderDetails)
		r.Post("/api/v1/orders", orderHandler.CreateOrder)
		r.Post("/api/v1/orders/{id}/assign-picker", orderHandler.AssignPicker)
		r.Post("/api/v1/orders/{id}/assign-courier", orderHandler.AssignCourier)
		r.Post("/api/v1/orders/{id}/cancel", orderHandler.CancelOrder)
		r.Post("/api/v1/orders/{id}/status", orderHandler.ChangeStatus)
		r.Post("/api/v1/picker/orders/{id}/items/{itemId}/exclude", orderHandler.PickerExcludeOrderItem)

		// Admin Dark Stores
		r.Get("/api/v1/admin/dark-stores", darkStoreHandler.ListAdmin)
		r.Post("/api/v1/admin/dark-stores", darkStoreHandler.CreateAdmin)
		r.Put("/api/v1/admin/dark-stores/{id}", darkStoreHandler.UpdateAdmin)
		r.Put("/api/v1/admin/dark-stores/{id}/busy-mode", darkStoreHandler.SetBusyModeAdmin)
		r.Put("/api/v1/admin/products/{id}", catalogHandler.UpdateProductAdmin)

		// Admin Catalog & 1C/CSV Sync
		r.Get("/api/v1/admin/products", catalogHandler.ListAdminProducts)
		r.Put("/api/v1/admin/dark-stores/{id}/inventory", catalogHandler.SetInventoryAdmin)
		r.Put("/api/v1/admin/dark-stores/{id}/snooze", catalogHandler.SetProductSnoozeAdmin)
		r.Post("/api/v1/admin/sync/bulk", catalogHandler.BulkSyncAdmin)

		// Admin Team & Staff
		r.Get("/api/v1/admin/users", authHandler.ListAdminUsers)
		r.Post("/api/v1/admin/users", authHandler.UpsertAdminUser)
		r.Post("/api/v1/admin/orders/{id}/reassign", orderHandler.AdminReassignStaff)
		r.Get("/api/v1/admin/insights", orderHandler.GetAdminInsights)
		r.Get("/api/v1/admin/orders/{id}/details", orderHandler.GetOrderDetails)
		r.Get("/api/v1/admin/users/{id}/stats", orderHandler.GetStaffStats)
		r.Post("/api/v1/admin/orders/{id}/items/{itemId}/cancel", orderHandler.AdminCancelOrderItem)

	})

	return r
}
