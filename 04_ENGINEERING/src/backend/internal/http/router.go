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
		w.Header().Set("Access-Control-Allow-Headers", "Accept, Authorization, Content-Type")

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
) http.Handler {
	r := chi.NewRouter()

	r.Use(corsMiddleware)

	// ---------------------------------------------------------
	// Health
	// ---------------------------------------------------------

	r.Get(
		"/health",
		func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusOK)

			_, _ = w.Write(
				[]byte("ok"),
			)
		},
	)

	// ---------------------------------------------------------
	// Auth
	// ---------------------------------------------------------

	r.Post("/api/v1/auth/dev/login", authHandler.DevLogin)
	r.Post("/api/v1/auth/dev/register", authHandler.DevRegister)

	// ---------------------------------------------------------
	// Public catalog
	// ---------------------------------------------------------

	r.Get("/api/v1/catalog", catalogHandler.GetProducts)
	r.Get("/api/v1/dark-stores/resolve", darkStoreHandler.Resolve)

	// ---------------------------------------------------------
	// Protected order routes
	// ---------------------------------------------------------

	r.Group(func(r chi.Router) {
		r.Use(
			authmiddleware.RequireAuth(jwtManager),
		)

		// -----------------------------------------------------
		// Read orders
		// -----------------------------------------------------

		r.Get(
			"/api/v1/orders",
			orderHandler.ListOrders,
		)

		r.Get(
			"/api/v1/orders/{id}",
			orderHandler.GetOrder,
		)

		// -----------------------------------------------------
		// Create order
		// -----------------------------------------------------

		r.Post(
			"/api/v1/orders",
			orderHandler.CreateOrder,
		)

		// -----------------------------------------------------
		// Assign picker
		// -----------------------------------------------------

		r.Post(
			"/api/v1/orders/{id}/assign-picker",
			orderHandler.AssignPicker,
		)

		// -----------------------------------------------------
		// Assign courier
		// -----------------------------------------------------

		r.Post(
			"/api/v1/orders/{id}/assign-courier",
			orderHandler.AssignCourier,
		)

		// -----------------------------------------------------
		// Cancel order
		// -----------------------------------------------------

		r.Post(
			"/api/v1/orders/{id}/cancel",
			orderHandler.CancelOrder,
		)

		// -----------------------------------------------------
		// Change order status
		// -----------------------------------------------------

		r.Post(
			"/api/v1/orders/{id}/status",
			orderHandler.ChangeStatus,
		)
	})

	return r
}
