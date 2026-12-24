package main

import (
	"context"
	"log"
	"net/http"
	"os"
	"os/signal"

	authjwt "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/jwt"
	authrepository "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/repository"
	authservice "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/service"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/realtime"

	catalogrepository "github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/repository"
	catalogservice "github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/service"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/config"

	darkstorerepository "github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/repository"
	darkstoreservice "github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/service"

	httpapi "github.com/Iamdeny/dailyfit_holding/backend/internal/http"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/http/handlers"

	ordersrepository "github.com/Iamdeny/dailyfit_holding/backend/internal/orders/repository"
	ordersservice "github.com/Iamdeny/dailyfit_holding/backend/internal/orders/service"

	outboxrepository "github.com/Iamdeny/dailyfit_holding/backend/internal/outbox/repository"
	outboxworker "github.com/Iamdeny/dailyfit_holding/backend/internal/outbox/worker"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/storage"
)

func main() {
	cfg := config.Load()

	ctx, cancel := signal.NotifyContext(
		context.Background(),
		os.Interrupt,
	)
	defer cancel()

	// ---------------------------------------------------------
	// JWT
	// ---------------------------------------------------------

	jwtManager, err := authjwt.NewManager(
		cfg.JWTSecret,
	)
	if err != nil {
		log.Fatalf(
			"jwt initialization failed: %v",
			err,
		)
	}

	// ---------------------------------------------------------
	// Database
	// ---------------------------------------------------------

	db, err := storage.NewPostgres(
		ctx,
		cfg.DatabaseURL,
	)
	if err != nil {
		log.Fatalf(
			"database connection failed: %v",
			err,
		)
	}
	defer db.Close()

	// ---------------------------------------------------------
	// Auth
	// ---------------------------------------------------------

	authRepository := authrepository.NewPostgresRepository(
		db,
	)

	authService := authservice.NewAuthService(
		authRepository,
		jwtManager,
	)

	authHandler := handlers.NewAuthHandler(
		authService,
	)

	// ---------------------------------------------------------
	// Dark Store
	// ---------------------------------------------------------

	darkStoreRepository :=
		darkstorerepository.NewPostgresRepository(
			db,
		)

	darkStoreService :=
		darkstoreservice.NewService(
			darkStoreRepository,
		)

	darkStoreHandler :=
		handlers.NewDarkStoreHandler(
			darkStoreService,
		)

	// ---------------------------------------------------------
	// Catalog
	// ---------------------------------------------------------

	catalogRepository :=
		catalogrepository.NewPostgresRepository(
			db,
		)

	catalogService :=
		catalogservice.NewCatalogService(
			catalogRepository,
		)

	catalogHandler :=
		handlers.NewCatalogHandler(
			catalogService,
			darkStoreService,
		)

	// ---------------------------------------------------------
	// Orders
	// ---------------------------------------------------------

	orderRepository :=
		ordersrepository.NewPostgresRepository(
			db,
		)

	orderService :=
		ordersservice.NewOrderService(
			orderRepository,
		)

	eventBroker := realtime.NewBroker()

	orderHandler :=
		handlers.NewOrderHandler(
			orderService,
			darkStoreService,
			eventBroker,
		)

	// ---------------------------------------------------------
	// Outbox
	// ---------------------------------------------------------

	outboxRepository :=
		outboxrepository.NewPostgresRepository(
			db,
		)

	outboxWorker :=
		outboxworker.New(
			outboxRepository,
		)

	go outboxWorker.Run(ctx)

	// ---------------------------------------------------------
	// HTTP Router
	// ---------------------------------------------------------

	router := httpapi.NewRouter(
		authHandler,
		catalogHandler,
		darkStoreHandler,
		orderHandler,
		jwtManager,
		eventBroker,
	)

	// ---------------------------------------------------------
	// HTTP Server
	// ---------------------------------------------------------

	server := &http.Server{
		Addr:    ":" + cfg.HTTPPort,
		Handler: router,
	}

	log.Printf(
		"DailyFood API started on :%s",
		cfg.HTTPPort,
	)

	if err := server.ListenAndServe(); err != nil &&
		err != http.ErrServerClosed {
		log.Fatalf(
			"server stopped: %v",
			err,
		)
	}
}
