package repository

import (
	"context"
	"os"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/joho/godotenv"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
)

const integrationDarkStoreID = "0cea0446-64f4-4dec-be68-c3dd0c0dec1b"

func integrationDB(t *testing.T) *pgxpool.Pool {
	t.Helper()

	if os.Getenv("RUN_INTEGRATION_TESTS") != "1" {
		t.Skip("integration tests disabled; set RUN_INTEGRATION_TESTS=1")
	}

	_ = godotenv.Load(
		".env",
		"../../.env",
		"../../../.env",
		"../../../../.env",
	)

	databaseURL := os.Getenv("DATABASE_URL")

	if databaseURL == "" {
		databaseURL = "postgres://dailyfood:dailyfood@localhost:5432/dailyfood"
	}

	ctx, cancel := context.WithTimeout(
		context.Background(),
		10*time.Second,
	)
	defer cancel()

	cfg, err := pgxpool.ParseConfig(databaseURL)
	if err != nil {
		t.Fatalf("parse database URL: %v", err)
	}

	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		t.Fatalf("create postgres pool: %v", err)
	}

	if err := pool.Ping(ctx); err != nil {
		pool.Close()

		t.Fatalf(
			"postgres ping failed: %v\nurl=%s",
			err,
			databaseURL,
		)
	}

	t.Cleanup(pool.Close)

	return pool
}

func TestIntegrationAssignCourierRace(t *testing.T) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		15*time.Second,
	)
	defer cancel()

	repo := NewPostgresRepository(pool)

	darkStoreID := integrationDarkStoreID

	courier1ID := newTestUUID(t, ctx, pool)
	courier2ID := newTestUUID(t, ctx, pool)
	orderID := newTestUUID(t, ctx, pool)

	phone1 := newTestPhone(t, ctx, pool)
	phone2 := newTestPhone(t, ctx, pool)

	t.Cleanup(func() {
		cleanupCtx, cleanupCancel := context.WithTimeout(
			context.Background(),
			10*time.Second,
		)
		defer cleanupCancel()

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM outbox_events WHERE aggregate_id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM order_events WHERE order_id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM order_items WHERE order_id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM orders WHERE id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`
DELETE FROM users
WHERE id IN ($1, $2)
`,
			courier1ID,
			courier2ID,
		)
	})

	_, err := pool.Exec(
		ctx,
		`
INSERT INTO users (
id,
phone,
role,
is_active,
home_dark_store_id,
created_at,
updated_at
)
VALUES
($1, $3, 'courier', true, $5, NOW(), NOW()),
($2, $4, 'courier', true, $5, NOW(), NOW())
`,
		courier1ID,
		courier2ID,
		phone1,
		phone2,
		darkStoreID,
	)
	if err != nil {
		t.Fatalf("insert test couriers: %v", err)
	}

	customerID, err := findAnyCustomer(ctx, pool)
	if err != nil {
		t.Fatalf("find customer for test order: %v", err)
	}

	_, err = pool.Exec(
		ctx,
		`
INSERT INTO orders (
id,
user_id,
dark_store_id,
status,
delivery_address,
delivery_latitude,
delivery_longitude,
total_amount,
idempotency_key,
created_at,
updated_at
)
VALUES (
$1,
$2,
$3,
'ready',
'INTEGRATION TEST',
62.000000,
113.000000,
0,
$4,
NOW(),
NOW()
)
`,
		orderID,
		customerID,
		darkStoreID,
		"integration-"+orderID,
	)
	if err != nil {
		t.Fatalf("insert test order: %v", err)
	}

	start := make(chan struct{})

	type result struct {
		courierID string
		order     *domain.Order
		err       error
	}

	results := make(chan result, 2)

	var wg sync.WaitGroup
	wg.Add(2)

	go func() {
		defer wg.Done()

		<-start

		order, err := repo.AssignCourier(
			ctx,
			orderID,
			courier1ID,
		)

		results <- result{
			courierID: courier1ID,
			order:     order,
			err:       err,
		}
	}()

	go func() {
		defer wg.Done()

		<-start

		order, err := repo.AssignCourier(
			ctx,
			orderID,
			courier2ID,
		)

		results <- result{
			courierID: courier2ID,
			order:     order,
			err:       err,
		}
	}()

	close(start)

	wg.Wait()
	close(results)

	var (
		successes        int
		failures         int
		successCourierID string
	)

	for result := range results {
		if result.err == nil {
			successes++
			successCourierID = result.courierID

			if result.order == nil {
				t.Fatalf(
					"successful AssignCourier returned nil order for courier %s",
					result.courierID,
				)
			}

			if result.order.CourierID == nil {
				t.Fatalf(
					"successful AssignCourier returned nil courier_id for courier %s",
					result.courierID,
				)
			}

			if *result.order.CourierID != result.courierID {
				t.Fatalf(
					"returned order has courier_id=%q, expected %q",
					*result.order.CourierID,
					result.courierID,
				)
			}

			continue
		}

		failures++

		errText := strings.ToLower(result.err.Error())

		if !strings.Contains(errText, "not available") {
			t.Errorf(
				"unexpected error for losing courier %s: %v",
				result.courierID,
				result.err,
			)
		}
	}

	if successes != 1 {
		t.Fatalf(
			"expected exactly 1 successful courier assignment, got %d",
			successes,
		)
	}

	if failures != 1 {
		t.Fatalf(
			"expected exactly 1 failed courier assignment, got %d",
			failures,
		)
	}

	if successCourierID != courier1ID &&
		successCourierID != courier2ID {
		t.Fatalf(
			"unexpected winning courier: %s",
			successCourierID,
		)
	}

	var actualCourierID string

	err = pool.QueryRow(
		ctx,
		`
SELECT COALESCE(courier_id::text, '')
FROM orders
WHERE id = $1
`,
		orderID,
	).Scan(&actualCourierID)
	if err != nil {
		t.Fatalf("read final courier_id: %v", err)
	}

	if actualCourierID != successCourierID {
		t.Fatalf(
			"final DB courier_id=%q, expected %q",
			actualCourierID,
			successCourierID,
		)
	}

	var actualStatus string

	err = pool.QueryRow(
		ctx,
		`
SELECT status
FROM orders
WHERE id = $1
`,
		orderID,
	).Scan(&actualStatus)
	if err != nil {
		t.Fatalf("read final order status: %v", err)
	}

	if actualStatus != "ready" {
		t.Fatalf(
			"final order status=%q, expected ready",
			actualStatus,
		)
	}

	t.Logf(
		"PASS: exactly one courier won the race: %s",
		successCourierID,
	)
}

func findAnyCustomer(
	ctx context.Context,
	pool *pgxpool.Pool,
) (string, error) {
	var userID string

	err := pool.QueryRow(
		ctx,
		`
SELECT id::text
FROM users
WHERE role = 'customer'
  AND is_active = true
ORDER BY created_at
LIMIT 1
`,
	).Scan(&userID)

	if err != nil {
		return "", err
	}

	return userID, nil
}

func newTestUUID(
	t *testing.T,
	ctx context.Context,
	pool *pgxpool.Pool,
) string {
	t.Helper()

	var id string

	err := pool.QueryRow(
		ctx,
		`SELECT gen_random_uuid()::text`,
	).Scan(&id)
	if err != nil {
		t.Fatalf("generate test uuid: %v", err)
	}

	return id
}

func newTestPhone(
	t *testing.T,
	ctx context.Context,
	pool *pgxpool.Pool,
) string {
	t.Helper()

	var phone string

	err := pool.QueryRow(
		ctx,
		`
SELECT
'7' ||
LPAD(
(
ABS(
HASHTEXT(
clock_timestamp()::text || random()::text
)
)::bigint % 10000000000
)::text,
10,
'0'
)
`,
	).Scan(&phone)

	if err != nil {
		t.Fatalf("generate test phone: %v", err)
	}

	return phone
}

func TestIntegrationAssignPickerRace(t *testing.T) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		15*time.Second,
	)
	defer cancel()

	repo := NewPostgresRepository(pool)

	darkStoreID := integrationDarkStoreID

	picker1ID := newTestUUID(t, ctx, pool)
	picker2ID := newTestUUID(t, ctx, pool)
	orderID := newTestUUID(t, ctx, pool)

	phone1 := newTestPhone(t, ctx, pool)
	phone2 := newTestPhone(t, ctx, pool)

	t.Cleanup(func() {
		cleanupCtx, cleanupCancel := context.WithTimeout(
			context.Background(),
			10*time.Second,
		)
		defer cleanupCancel()

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM outbox_events WHERE aggregate_id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM order_events WHERE order_id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM order_items WHERE order_id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`DELETE FROM orders WHERE id = $1`,
			orderID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`
			DELETE FROM users
			WHERE id IN ($1, $2)
			`,
			picker1ID,
			picker2ID,
		)
	})

	_, err := pool.Exec(
		ctx,
		`
		INSERT INTO users (
			id,
			phone,
			role,
			is_active,
			home_dark_store_id,
			created_at,
			updated_at
		)
		VALUES
			($1, $3, 'picker', true, $5, NOW(), NOW()),
			($2, $4, 'picker', true, $5, NOW(), NOW())
		`,
		picker1ID,
		picker2ID,
		phone1,
		phone2,
		darkStoreID,
	)
	if err != nil {
		t.Fatalf("insert test pickers: %v", err)
	}

	customerID, err := findAnyCustomer(ctx, pool)
	if err != nil {
		t.Fatalf("find customer for test order: %v", err)
	}

	// Для AssignPicker нужен confirmed-заказ.
	_, err = pool.Exec(
		ctx,
		`
		INSERT INTO orders (
			id,
			user_id,
			dark_store_id,
			status,
			delivery_address,
			delivery_latitude,
			delivery_longitude,
			total_amount,
			idempotency_key,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			$2,
			$3,
			'confirmed',
			'INTEGRATION TEST',
			62.000000,
			113.000000,
			0,
			$4,
			NOW(),
			NOW()
		)
		`,
		orderID,
		customerID,
		darkStoreID,
		"integration-picker-"+orderID,
	)
	if err != nil {
		t.Fatalf("insert test order: %v", err)
	}

	// Одновременный старт двух picker.
	start := make(chan struct{})

	type result struct {
		pickerID string
		order    *domain.Order
		err      error
	}

	results := make(chan result, 2)

	var wg sync.WaitGroup
	wg.Add(2)

	go func() {
		defer wg.Done()

		<-start

		order, err := repo.AssignPicker(
			ctx,
			orderID,
			picker1ID,
		)

		results <- result{
			pickerID: picker1ID,
			order:    order,
			err:      err,
		}
	}()

	go func() {
		defer wg.Done()

		<-start

		order, err := repo.AssignPicker(
			ctx,
			orderID,
			picker2ID,
		)

		results <- result{
			pickerID: picker2ID,
			order:    order,
			err:      err,
		}
	}()

	close(start)

	wg.Wait()
	close(results)

	var (
		successes       int
		failures        int
		successPickerID string
	)

	for result := range results {
		if result.err == nil {
			successes++
			successPickerID = result.pickerID

			if result.order == nil {
				t.Fatalf(
					"successful AssignPicker returned nil order for picker %s",
					result.pickerID,
				)
			}

			if result.order.PickerID == nil {
				t.Fatalf(
					"successful AssignPicker returned nil picker_id for picker %s",
					result.pickerID,
				)
			}

			if *result.order.PickerID != result.pickerID {
				t.Fatalf(
					"returned order has picker_id=%q, expected %q",
					*result.order.PickerID,
					result.pickerID,
				)
			}

			continue
		}

		failures++

		errText := strings.ToLower(result.err.Error())

		if !strings.Contains(errText, "not available") {
			t.Errorf(
				"unexpected error for losing picker %s: %v",
				result.pickerID,
				result.err,
			)
		}
	}

	if successes != 1 {
		t.Fatalf(
			"expected exactly 1 successful picker assignment, got %d",
			successes,
		)
	}

	if failures != 1 {
		t.Fatalf(
			"expected exactly 1 failed picker assignment, got %d",
			failures,
		)
	}

	if successPickerID != picker1ID &&
		successPickerID != picker2ID {
		t.Fatalf(
			"unexpected winning picker: %s",
			successPickerID,
		)
	}

	var actualPickerID string

	err = pool.QueryRow(
		ctx,
		`
		SELECT COALESCE(picker_id::text, '')
		FROM orders
		WHERE id = $1
		`,
		orderID,
	).Scan(&actualPickerID)
	if err != nil {
		t.Fatalf("read final picker_id: %v", err)
	}

	if actualPickerID != successPickerID {
		t.Fatalf(
			"final DB picker_id=%q, expected %q",
			actualPickerID,
			successPickerID,
		)
	}

	// AssignPicker не должен автоматически менять confirmed.
	var actualStatus string

	err = pool.QueryRow(
		ctx,
		`
		SELECT status
		FROM orders
		WHERE id = $1
		`,
		orderID,
	).Scan(&actualStatus)
	if err != nil {
		t.Fatalf("read final order status: %v", err)
	}

	if actualStatus != "confirmed" {
		t.Fatalf(
			"final order status=%q, expected confirmed",
			actualStatus,
		)
	}

	t.Logf(
		"PASS: exactly one picker won the race: %s",
		successPickerID,
	)
}

func TestIntegrationCrossDarkStoreIsolation(t *testing.T) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		20*time.Second,
	)
	defer cancel()

	repo := NewPostgresRepository(pool)

	store1ID := integrationDarkStoreID
	store2ID := newTestUUID(t, ctx, pool)

	customerID, err := findAnyCustomer(ctx, pool)
	if err != nil {
		t.Fatalf(
			"find customer for test order: %v",
			err,
		)
	}

	picker1ID := newTestUUID(t, ctx, pool)
	picker2ID := newTestUUID(t, ctx, pool)

	courier1ID := newTestUUID(t, ctx, pool)
	courier2ID := newTestUUID(t, ctx, pool)

	picker1Phone := newTestPhone(t, ctx, pool)
	picker2Phone := newTestPhone(t, ctx, pool)

	courier1Phone := newTestPhone(t, ctx, pool)
	courier2Phone := newTestPhone(t, ctx, pool)

	order1ID := newTestUUID(t, ctx, pool)
	order2ID := newTestUUID(t, ctx, pool)

	t.Cleanup(func() {
		cleanupCtx, cleanupCancel := context.WithTimeout(
			context.Background(),
			15*time.Second,
		)
		defer cleanupCancel()

		orderIDs := []string{
			order1ID,
			order2ID,
		}

		for _, orderID := range orderIDs {
			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM outbox_events WHERE aggregate_id = $1`,
				orderID,
			)

			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM order_events WHERE order_id = $1`,
				orderID,
			)

			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM order_items WHERE order_id = $1`,
				orderID,
			)

			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM orders WHERE id = $1`,
				orderID,
			)
		}

		_, _ = pool.Exec(
			cleanupCtx,
			`
			DELETE FROM users
			WHERE id IN ($1, $2, $3, $4)
			`,
			picker1ID,
			picker2ID,
			courier1ID,
			courier2ID,
		)

		_, _ = pool.Exec(
			cleanupCtx,
			`
			DELETE FROM dark_stores
			WHERE id = $1
			`,
			store2ID,
		)
	})

	// ---------------------------------------------------------
	// Создаём второй dark store.
	// ---------------------------------------------------------
	//
	// Копируем существующий dark store целиком и меняем только id.
	// Это позволяет тесту не зависеть от конкретных названий
	// PostGIS-полей в таблице dark_stores.
	_, err = pool.Exec(
		ctx,
		`
	INSERT INTO dark_stores
	SELECT (
		jsonb_populate_record(
			NULL::dark_stores,
			(to_jsonb(ds) - 'id')
			|| jsonb_build_object(
				'id',
				$1::uuid
			)
		)
	).*
	FROM dark_stores ds
	WHERE ds.id = $2::uuid
	`,
		store2ID,
		store1ID,
	)
	if err != nil {
		t.Fatalf(
			"insert second dark store: %v",
			err,
		)
	}

	// ---------------------------------------------------------
	// Создаём сотрудников Store #1 и Store #2.
	// ---------------------------------------------------------

	_, err = pool.Exec(
		ctx,
		`
		INSERT INTO users (
			id,
			phone,
			role,
			is_active,
			home_dark_store_id,
			created_at,
			updated_at
		)
		VALUES
			($1, $5, 'picker', TRUE, $2, NOW(), NOW()),
			($3, $6, 'picker', TRUE, $4, NOW(), NOW()),
			($7, $8, 'courier', TRUE, $2, NOW(), NOW()),
			($9, $10, 'courier', TRUE, $4, NOW(), NOW())
		`,
		picker1ID,
		store1ID,
		picker2ID,
		store2ID,
		picker1Phone,
		picker2Phone,
		courier1ID,
		courier1Phone,
		courier2ID,
		courier2Phone,
	)
	if err != nil {
		t.Fatalf(
			"insert test staff: %v",
			err,
		)
	}

	// ---------------------------------------------------------
	// Создаём заказ Store #1.
	// ---------------------------------------------------------

	_, err = pool.Exec(
		ctx,
		`
		INSERT INTO orders (
			id,
			user_id,
			dark_store_id,
			status,
			delivery_address,
			delivery_latitude,
			delivery_longitude,
			total_amount,
			idempotency_key,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			$2,
			$3,
			'confirmed',
			'INTEGRATION STORE 1',
			62.000000,
			113.000000,
			0,
			$4,
			NOW(),
			NOW()
		)
		`,
		order1ID,
		customerID,
		store1ID,
		"integration-store-1-"+order1ID,
	)
	if err != nil {
		t.Fatalf(
			"insert store #1 order: %v",
			err,
		)
	}

	// ---------------------------------------------------------
	// Создаём заказ Store #2.
	// ---------------------------------------------------------

	_, err = pool.Exec(
		ctx,
		`
		INSERT INTO orders (
			id,
			user_id,
			dark_store_id,
			status,
			delivery_address,
			delivery_latitude,
			delivery_longitude,
			total_amount,
			idempotency_key,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			$2,
			$3,
			'confirmed',
			'INTEGRATION STORE 2',
			62.100000,
			113.100000,
			0,
			$4,
			NOW(),
			NOW()
		)
		`,
		order2ID,
		customerID,
		store2ID,
		"integration-store-2-"+order2ID,
	)
	if err != nil {
		t.Fatalf(
			"insert store #2 order: %v",
			err,
		)
	}

	// =========================================================
	// PICKER
	// =========================================================

	// Store #1 picker должен видеть только свой заказ.
	orders, err := repo.ListOrders(
		ctx,
		picker1ID,
		domain.ActorRolePicker,
		100,
		0,
	)
	if err != nil {
		t.Fatalf(
			"ListOrders store #1 picker: %v",
			err,
		)
	}

	foundOrder1 := false
	foundOrder2 := false

	for _, order := range orders {
		switch order.ID {
		case order1ID:
			foundOrder1 = true
		case order2ID:
			foundOrder2 = true
		}
	}

	if !foundOrder1 {
		t.Fatalf(
			"store #1 picker cannot see its own order %s",
			order1ID,
		)
	}

	if foundOrder2 {
		t.Fatalf(
			"store #1 picker can see store #2 order %s",
			order2ID,
		)
	}

	// Store #2 picker должен видеть только свой заказ.
	orders, err = repo.ListOrders(
		ctx,
		picker2ID,
		domain.ActorRolePicker,
		100,
		0,
	)
	if err != nil {
		t.Fatalf(
			"ListOrders store #2 picker: %v",
			err,
		)
	}

	foundOrder1 = false
	foundOrder2 = false

	for _, order := range orders {
		switch order.ID {
		case order1ID:
			foundOrder1 = true
		case order2ID:
			foundOrder2 = true
		}
	}

	if foundOrder1 {
		t.Fatalf(
			"store #2 picker can see store #1 order %s",
			order1ID,
		)
	}

	if !foundOrder2 {
		t.Fatalf(
			"store #2 picker cannot see its own order %s",
			order2ID,
		)
	}

	// Store #2 picker не должен получить Store #1 order.
	_, err = repo.GetOrder(
		ctx,
		order1ID,
		picker2ID,
		domain.ActorRolePicker,
	)
	if err == nil {
		t.Fatalf(
			"store #2 picker can get store #1 order %s",
			order1ID,
		)
	}

	// Store #2 picker не должен назначить Store #1 order.
	_, err = repo.AssignPicker(
		ctx,
		order1ID,
		picker2ID,
	)
	if err == nil {
		t.Fatalf(
			"store #2 picker can assign itself to store #1 order %s",
			order1ID,
		)
	}

	if !strings.Contains(
		strings.ToLower(err.Error()),
		"dark store",
	) {
		t.Fatalf(
			"unexpected cross-store picker assignment error: %v",
			err,
		)
	}

	// Store #1 picker должен иметь возможность назначиться.
	order, err := repo.AssignPicker(
		ctx,
		order1ID,
		picker1ID,
	)
	if err != nil {
		t.Fatalf(
			"store #1 picker cannot assign to own order: %v",
			err,
		)
	}

	if order.PickerID == nil {
		t.Fatalf(
			"store #1 order has nil picker_id after assignment",
		)
	}

	if *order.PickerID != picker1ID {
		t.Fatalf(
			"store #1 order picker_id=%q, expected %q",
			*order.PickerID,
			picker1ID,
		)
	}

	// =========================================================
	// COURIER
	// =========================================================

	// Для courier тестируем ready-заказы.
	_, err = pool.Exec(
		ctx,
		`
		UPDATE orders
		SET status = 'ready',
		    updated_at = NOW()
		WHERE id IN ($1, $2)
		`,
		order1ID,
		order2ID,
	)
	if err != nil {
		t.Fatalf(
			"set orders ready: %v",
			err,
		)
	}

	// Store #1 courier должен видеть только Store #1.
	orders, err = repo.ListOrders(
		ctx,
		courier1ID,
		domain.ActorRoleCourier,
		100,
		0,
	)
	if err != nil {
		t.Fatalf(
			"ListOrders store #1 courier: %v",
			err,
		)
	}

	foundOrder1 = false
	foundOrder2 = false

	for _, order := range orders {
		switch order.ID {
		case order1ID:
			foundOrder1 = true
		case order2ID:
			foundOrder2 = true
		}
	}

	if !foundOrder1 {
		t.Fatalf(
			"store #1 courier cannot see its own order %s",
			order1ID,
		)
	}

	if foundOrder2 {
		t.Fatalf(
			"store #1 courier can see store #2 order %s",
			order2ID,
		)
	}

	// Store #2 courier должен видеть только Store #2.
	orders, err = repo.ListOrders(
		ctx,
		courier2ID,
		domain.ActorRoleCourier,
		100,
		0,
	)
	if err != nil {
		t.Fatalf(
			"ListOrders store #2 courier: %v",
			err,
		)
	}

	foundOrder1 = false
	foundOrder2 = false

	for _, order := range orders {
		switch order.ID {
		case order1ID:
			foundOrder1 = true
		case order2ID:
			foundOrder2 = true
		}
	}

	if foundOrder1 {
		t.Fatalf(
			"store #2 courier can see store #1 order %s",
			order1ID,
		)
	}

	if !foundOrder2 {
		t.Fatalf(
			"store #2 courier cannot see its own order %s",
			order2ID,
		)
	}

	// Store #2 courier не должен получить Store #1 order.
	_, err = repo.GetOrder(
		ctx,
		order1ID,
		courier2ID,
		domain.ActorRoleCourier,
	)
	if err == nil {
		t.Fatalf(
			"store #2 courier can get store #1 order %s",
			order1ID,
		)
	}

	// Store #2 courier не должен назначить Store #1 order.
	_, err = repo.AssignCourier(
		ctx,
		order1ID,
		courier2ID,
	)
	if err == nil {
		t.Fatalf(
			"store #2 courier can assign itself to store #1 order %s",
			order1ID,
		)
	}

	if !strings.Contains(
		strings.ToLower(err.Error()),
		"dark store",
	) {
		t.Fatalf(
			"unexpected cross-store courier assignment error: %v",
			err,
		)
	}

	// Store #1 courier должен иметь возможность назначиться.
	order, err = repo.AssignCourier(
		ctx,
		order1ID,
		courier1ID,
	)
	if err != nil {
		t.Fatalf(
			"store #1 courier cannot assign to own order: %v",
			err,
		)
	}

	if order.CourierID == nil {
		t.Fatalf(
			"store #1 order has nil courier_id after assignment",
		)
	}

	if *order.CourierID != courier1ID {
		t.Fatalf(
			"store #1 order courier_id=%q, expected %q",
			*order.CourierID,
			courier1ID,
		)
	}

	t.Log(
		"PASS: picker and courier are isolated between dark stores",
	)
}

func TestIntegrationStaffDarkStoreIsolation(t *testing.T) {
	pool := integrationDB(t)

	ctx, cancel := context.WithTimeout(
		context.Background(),
		20*time.Second,
	)
	defer cancel()

	repo := NewPostgresRepository(pool)

	darkStoreID := integrationDarkStoreID

	pickerID := newTestUUID(t, ctx, pool)
	courierID := newTestUUID(t, ctx, pool)

	pickerPhone := newTestPhone(t, ctx, pool)
	courierPhone := newTestPhone(t, ctx, pool)

	pickerOrderID := newTestUUID(t, ctx, pool)
	courierOrderID := newTestUUID(t, ctx, pool)

	t.Cleanup(func() {
		cleanupCtx, cleanupCancel := context.WithTimeout(
			context.Background(),
			15*time.Second,
		)
		defer cleanupCancel()

		orderIDs := []string{
			pickerOrderID,
			courierOrderID,
		}

		for _, orderID := range orderIDs {
			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM outbox_events WHERE aggregate_id = $1`,
				orderID,
			)

			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM order_events WHERE order_id = $1`,
				orderID,
			)

			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM order_items WHERE order_id = $1`,
				orderID,
			)

			_, _ = pool.Exec(
				cleanupCtx,
				`DELETE FROM orders WHERE id = $1`,
				orderID,
			)
		}

		_, _ = pool.Exec(
			cleanupCtx,
			`
			DELETE FROM users
			WHERE id IN ($1, $2)
			`,
			pickerID,
			courierID,
		)
	})

	_, err := pool.Exec(
		ctx,
		`
		INSERT INTO users (
			id,
			phone,
			role,
			is_active,
			home_dark_store_id,
			created_at,
			updated_at
		)
		VALUES
			($1, $3, 'picker', TRUE, NULL, NOW(), NOW()),
			($2, $4, 'courier', TRUE, NULL, NOW(), NOW())
		`,
		pickerID,
		courierID,
		pickerPhone,
		courierPhone,
	)
	if err != nil {
		t.Fatalf(
			"insert staff without home dark store: %v",
			err,
		)
	}

	customerID, err := findAnyCustomer(ctx, pool)
	if err != nil {
		t.Fatalf(
			"find customer for staff isolation test: %v",
			err,
		)
	}

	// Заказ для picker.
	_, err = pool.Exec(
		ctx,
		`
		INSERT INTO orders (
			id,
			user_id,
			dark_store_id,
			status,
			delivery_address,
			delivery_latitude,
			delivery_longitude,
			total_amount,
			idempotency_key,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			$2,
			$3,
			'confirmed',
			'INTEGRATION STAFF ISOLATION PICKER',
			62.000000,
			113.000000,
			0,
			$4,
			NOW(),
			NOW()
		)
		`,
		pickerOrderID,
		customerID,
		darkStoreID,
		"integration-staff-picker-"+pickerOrderID,
	)
	if err != nil {
		t.Fatalf(
			"insert picker isolation order: %v",
			err,
		)
	}

	// Заказ для courier.
	_, err = pool.Exec(
		ctx,
		`
		INSERT INTO orders (
			id,
			user_id,
			dark_store_id,
			status,
			delivery_address,
			delivery_latitude,
			delivery_longitude,
			total_amount,
			idempotency_key,
			created_at,
			updated_at
		)
		VALUES (
			$1,
			$2,
			$3,
			'ready',
			'INTEGRATION STAFF ISOLATION COURIER',
			62.000000,
			113.000000,
			0,
			$4,
			NOW(),
			NOW()
		)
		`,
		courierOrderID,
		customerID,
		darkStoreID,
		"integration-staff-courier-"+courierOrderID,
	)
	if err != nil {
		t.Fatalf(
			"insert courier isolation order: %v",
			err,
		)
	}

	// ---------------------------------------------------------
	// Picker без home_dark_store_id
	// ---------------------------------------------------------

	pickerOrders, pickerErr := repo.ListOrders(
		ctx,
		pickerID,
		domain.ActorRolePicker,
		100,
		0,
	)

	if pickerErr == nil {
		for _, order := range pickerOrders {
			if order.ID == pickerOrderID ||
				order.ID == courierOrderID {
				t.Fatalf(
					"picker without home dark store can see order %s",
					order.ID,
				)
			}
		}
	}

	_, err = repo.GetOrder(
		ctx,
		pickerOrderID,
		pickerID,
		domain.ActorRolePicker,
	)
	if err == nil {
		t.Fatalf(
			"picker without home dark store can get order %s",
			pickerOrderID,
		)
	}

	_, err = repo.AssignPicker(
		ctx,
		pickerOrderID,
		pickerID,
	)
	if err == nil {
		t.Fatalf(
			"picker without home dark store can assign order %s",
			pickerOrderID,
		)
	}

	_, err = repo.ChangeStatus(
		ctx,
		pickerOrderID,
		domain.OrderStatusAssembling,
		pickerID,
		domain.ActorRolePicker,
	)
	if err == nil {
		t.Fatalf(
			"picker without home dark store can change order %s status",
			pickerOrderID,
		)
	}

	// ---------------------------------------------------------
	// Courier без home_dark_store_id
	// ---------------------------------------------------------

	courierOrders, courierErr := repo.ListOrders(
		ctx,
		courierID,
		domain.ActorRoleCourier,
		100,
		0,
	)

	if courierErr == nil {
		for _, order := range courierOrders {
			if order.ID == pickerOrderID ||
				order.ID == courierOrderID {
				t.Fatalf(
					"courier without home dark store can see order %s",
					order.ID,
				)
			}
		}
	}

	_, err = repo.GetOrder(
		ctx,
		courierOrderID,
		courierID,
		domain.ActorRoleCourier,
	)
	if err == nil {
		t.Fatalf(
			"courier without home dark store can get order %s",
			courierOrderID,
		)
	}

	_, err = repo.AssignCourier(
		ctx,
		courierOrderID,
		courierID,
	)
	if err == nil {
		t.Fatalf(
			"courier without home dark store can assign order %s",
			courierOrderID,
		)
	}

	_, err = repo.ChangeStatus(
		ctx,
		courierOrderID,
		domain.OrderStatusCourierAssigned,
		courierID,
		domain.ActorRoleCourier,
	)
	if err == nil {
		t.Fatalf(
			"courier without home dark store can change order %s status",
			courierOrderID,
		)
	}

	t.Log(
		"PASS: staff without home_dark_store_id cannot access or mutate orders",
	)
}
