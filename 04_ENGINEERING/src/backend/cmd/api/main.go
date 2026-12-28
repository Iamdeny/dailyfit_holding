package main

import (
	"context"
	"log"
	"net/http"
	"os"
	"os/signal"
	"time"

	authjwt "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/jwt"
	authrepository "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/repository"
	authservice "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/service"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/payments/tbank"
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

type tbankOrderGateway struct {
	c *tbank.Client
}

func (g *tbankOrderGateway) InitHold(orderID string, amountRub float64, description string, customerPhone string, items []ordersservice.PaymentReceiptItem) (string, string, string, error) {
	lines := make([]tbank.OrderReceiptLine, 0, len(items))
	for _, it := range items {
		lines = append(lines, tbank.OrderReceiptLine{
			Name:        it.Name,
			UnitPrice:   it.UnitPrice,
			Quantity:    it.Quantity,
			TotalAmount: it.TotalAmount,
		})
	}
	return g.c.InitHoldWithReceipt(orderID, amountRub, description, customerPhone, lines)
}

func (g *tbankOrderGateway) ConfirmCapture(paymentID string, finalAmountRub float64, customerPhone string, items []ordersservice.PaymentReceiptItem) error {
	lines := make([]tbank.OrderReceiptLine, 0, len(items))
	for _, it := range items {
		lines = append(lines, tbank.OrderReceiptLine{
			Name:        it.Name,
			UnitPrice:   it.UnitPrice,
			Quantity:    it.Quantity,
			TotalAmount: it.TotalAmount,
		})
	}
	return g.c.ConfirmCaptureWithReceipt(paymentID, finalAmountRub, customerPhone, lines)
}

func (g *tbankOrderGateway) CancelHold(paymentID string, amountRub float64) error {
	return g.c.CancelHold(paymentID, amountRub)
}


func main() {
	cfg := config.Load()

	ctx, cancel := signal.NotifyContext(
		context.Background(),
		os.Interrupt,
	)
	defer cancel()

	// ---------------------------------------------------------
	// Infrastructure (Database, JWT, Realtime Broker)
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

	jwtManager, err := authjwt.NewManager(
		cfg.JWTSecret,
	)
	if err != nil {
		log.Fatalf(
			"jwt initialization failed: %v",
			err,
		)
	}

	eventBroker := realtime.NewBroker()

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

	darkStoreRepository := darkstorerepository.NewPostgresRepository(
		db,
	)

	darkStoreService := darkstoreservice.NewService(
		darkStoreRepository,
	)

	darkStoreHandler := handlers.NewDarkStoreHandler(
		darkStoreService,
		eventBroker,
	)

	// ---------------------------------------------------------
	// Catalog
	// ---------------------------------------------------------

	catalogRepository := catalogrepository.NewPostgresRepository(
		db,
	)

	catalogService := catalogservice.NewCatalogService(
		catalogRepository,
	)

	catalogHandler := handlers.NewCatalogHandler(
		catalogService,
		darkStoreService,
	)

	// ---------------------------------------------------------
	// Orders
	// ---------------------------------------------------------

	orderRepository := ordersrepository.NewPostgresRepository(
		db,
	)

	tbankClient := tbank.NewClient(
		cfg.PaymentMode,
		cfg.TBankTerminalKey,
		cfg.TBankPassword,
		cfg.TBankTaxation,
		cfg.PublicBaseURL,
	)
	
	orderService :=
		ordersservice.NewOrderService(
			orderRepository,
			&tbankOrderGateway{c: tbankClient},
		)

	orderHandler := handlers.NewOrderHandler(
		orderService,
		darkStoreService,
		eventBroker,
		tbankClient,
	)

	// ---------------------------------------------------------
	// Outbox Worker
	// ---------------------------------------------------------

	outboxRepository := outboxrepository.NewPostgresRepository(
		db,
	)

	outboxWorker := outboxworker.New(
		outboxRepository,
	)

	go outboxWorker.Run(ctx)

		go func() {
		ticker := time.NewTicker(1 * time.Minute)
		defer ticker.Stop()
		for {
			select {
			case <-ctx.Done():
				return
			case <-ticker.C:
				if cancelled, err := orderService.CleanupExpiredUnpaidOrders(ctx, 15); err != nil {
					log.Printf("unpaid orders cleanup error: %v", err)
				} else if cancelled > 0 {
					log.Printf("auto-cancelled %d expired unpaid orders", cancelled)
				}
			}
		}
	}()


	// ---------------------------------------------------------
	// HTTP Router & Server
	// ---------------------------------------------------------

	router := httpapi.NewRouter(
		authHandler,
		catalogHandler,
		darkStoreHandler,
		orderHandler,
		jwtManager,
		eventBroker,
	)

	server := &http.Server{
		Addr:    ":" + cfg.HTTPPort,
		Handler: router,
	}

	log.Printf(
		"Severokat API started on :%s",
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
