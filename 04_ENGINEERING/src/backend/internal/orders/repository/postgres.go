package repository

import (
	"context"
	"encoding/json"
	"fmt"
	"sort"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/orders/domain"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type PostgresRepository struct {
	db *pgxpool.Pool
}

func NewPostgresRepository(db *pgxpool.Pool) *PostgresRepository {
	return &PostgresRepository{
		db: db,
	}
}

type productSnapshot struct {
	ID    string
	Name  string
	Price float64
}

// -------------------------------------------------------------
// Create order
// -------------------------------------------------------------

// CreateOrder creates an order and reserves inventory atomically.
func (r *PostgresRepository) CreateOrder(
	ctx context.Context,
	userID string,
	darkStoreID string,
	request domain.CreateOrderRequest,
) (*domain.Order, error) {
	if userID == "" {
		return nil, fmt.Errorf("user id is required")
	}

	if darkStoreID == "" {
		return nil, fmt.Errorf("dark store id is required")
	}

	if len(request.Items) == 0 {
		return nil, fmt.Errorf(
			"order must contain at least one item",
		)
	}

	if request.IdempotencyKey == "" {
		return nil, fmt.Errorf(
			"idempotency_key is required",
		)
	}

	items := append(
		[]domain.OrderItem(nil),
		request.Items...,
	)

	sort.Slice(
		items,
		func(i, j int) bool {
			return items[i].ProductID < items[j].ProductID
		},
	)

	tx, err := r.db.BeginTx(
		ctx,
		pgx.TxOptions{},
	)
	if err != nil {
		return nil, err
	}

	defer func() {
		_ = tx.Rollback(ctx)
	}()

	// ---------------------------------------------------------
	// Race-safe idempotency
	// ---------------------------------------------------------

	var orderID string

	err = tx.QueryRow(
		ctx,
		`
		  INSERT INTO orders (
  		user_id,
  		dark_store_id,
  		status,
  		delivery_address,
  		delivery_comment,
  		delivery_latitude,
  		delivery_longitude,
  		total_amount,
  		idempotency_key
  	)
  	VALUES (
  		$1,
  		$2,
  		'created',
  		$3,
  		$4,
  		$5,
  		$6,
  		0,
  		$7
  	)

		ON CONFLICT (idempotency_key)
		DO NOTHING
		RETURNING id::text
		`,
		userID,
		darkStoreID,
		request.DeliveryAddress,
		request.DeliveryComment,
		request.Latitude,
		request.Longitude,
		request.IdempotencyKey,
	).Scan(&orderID)

	// ---------------------------------------------------------
	// Existing idempotent order
	// ---------------------------------------------------------

	if err == pgx.ErrNoRows {
		var (
			existingID     string
			existingUserID string
		)

		err = tx.QueryRow(
			ctx,
			`
			SELECT
				id::text,
				COALESCE(user_id::text, '')
			FROM orders
			WHERE idempotency_key = $1
			`,
			request.IdempotencyKey,
		).Scan(
			&existingID,
			&existingUserID,
		)

		if err == pgx.ErrNoRows {
			return nil, fmt.Errorf(
				"idempotency conflict could not be resolved",
			)
		}

		if err != nil {
			return nil, err
		}

		if existingUserID != userID {
			return nil, fmt.Errorf(
				"idempotency key already belongs to another user",
			)
		}

		if err := tx.Rollback(ctx); err != nil &&
			err != pgx.ErrTxClosed {
			return nil, err
		}

		return r.getOrderByID(
			ctx,
			existingID,
		)
	}

	if err != nil {
		return nil, err
	}

	// ---------------------------------------------------------
	// order.created
	// ---------------------------------------------------------

	createdPayload, err := json.Marshal(
		map[string]any{
			"order_id":      orderID,
			"user_id":       userID,
			"dark_store_id": darkStoreID,
			"status":        "created",
		},
	)
	if err != nil {
		return nil, err
	}

	if err := appendEvent(
		ctx,
		tx,
		orderID,
		"order.created",
		createdPayload,
	); err != nil {
		return nil, err
	}

	if err := appendOutboxEvent(
		ctx,
		tx,
		orderID,
		"order.created",
		createdPayload,
	); err != nil {
		return nil, err
	}

	// ---------------------------------------------------------
	// Validate products and reserve inventory
	// ---------------------------------------------------------

	var totalAmount float64

	for _, item := range items {
		if item.ProductID == "" {
			return nil, fmt.Errorf(
				"product_id is required",
			)
		}

		if item.Quantity <= 0 {
			return nil, fmt.Errorf(
				"invalid quantity for product %s",
				item.ProductID,
			)
		}

		var product productSnapshot

		err = tx.QueryRow(
			ctx,
			`
			SELECT
				id::text,
				name,
				price::float8
			FROM products
			WHERE id = $1
			  AND is_active = TRUE
			`,
			item.ProductID,
		).Scan(
			&product.ID,
			&product.Name,
			&product.Price,
		)

		if err == pgx.ErrNoRows {
			return nil, fmt.Errorf(
				"product %s not found",
				item.ProductID,
			)
		}

		if err != nil {
			return nil, err
		}

		commandTag, err := tx.Exec(
			ctx,
			`
			UPDATE inventory
			SET
				reserved_quantity =
					reserved_quantity + $3,
				updated_at = NOW()
			WHERE dark_store_id = $1
			  AND product_id = $2
			  AND quantity - reserved_quantity >= $3
			`,
			darkStoreID,
			item.ProductID,
			item.Quantity,
		)

		if err != nil {
			return nil, err
		}

		if commandTag.RowsAffected() != 1 {
			return nil, fmt.Errorf(
				"insufficient stock for product %s",
				item.ProductID,
			)
		}

		itemTotal := product.Price * float64(item.Quantity)
		totalAmount += itemTotal

		_, err = tx.Exec(
			ctx,
			`
			INSERT INTO order_items (
				order_id,
				product_id,
				product_name,
				quantity,
				unit_price,
				total_price
			)
			VALUES (
				$1,
				$2,
				$3,
				$4,
				$5,
				$6
			)
			`,
			orderID,
			product.ID,
			product.Name,
			item.Quantity,
			product.Price,
			itemTotal,
		)

		if err != nil {
			return nil, err
		}
	}

	// ---------------------------------------------------------
	// Confirm order
	// ---------------------------------------------------------

	_, err = tx.Exec(
		ctx,
		`
		UPDATE orders
		SET
			status = 'confirmed',
			total_amount = $2,
			updated_at = NOW()
		WHERE id = $1
		`,
		orderID,
		totalAmount,
	)

	if err != nil {
		return nil, err
	}

	// ---------------------------------------------------------
	// order.confirmed
	// ---------------------------------------------------------

	confirmedPayload, err := json.Marshal(
		map[string]any{
			"order_id":      orderID,
			"user_id":       userID,
			"dark_store_id": darkStoreID,
			"status":        "confirmed",
			"total_amount":  totalAmount,
			"delivery_lat":  request.Latitude,
			"delivery_lon":  request.Longitude,
		},
	)
	if err != nil {
		return nil, err
	}

	if err := appendEvent(
		ctx,
		tx,
		orderID,
		"order.confirmed",
		confirmedPayload,
	); err != nil {
		return nil, err
	}

	if err := appendOutboxEvent(
		ctx,
		tx,
		orderID,
		"order.confirmed",
		confirmedPayload,
	); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}

	return r.getOrderByID(
		ctx,
		orderID,
	)
}

// -------------------------------------------------------------
// Cancel order
// -------------------------------------------------------------

func (r *PostgresRepository) CancelOrder(
	ctx context.Context,
	orderID string,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	if orderID == "" {
		return nil, fmt.Errorf(
			"order id is required",
		)
	}

	if userID == "" {
		return nil, fmt.Errorf(
			"user id is required",
		)
	}

	if !actorRole.IsValid() {
		return nil, fmt.Errorf(
			"invalid actor role: %s",
			actorRole,
		)
	}

	if actorRole != domain.ActorRoleCustomer &&
		actorRole != domain.ActorRoleAdmin {
		return nil, fmt.Errorf(
			"role %s cannot cancel orders through this endpoint",
			actorRole,
		)
	}

	tx, err := r.db.BeginTx(
		ctx,
		pgx.TxOptions{},
	)
	if err != nil {
		return nil, err
	}

	defer func() {
		_ = tx.Rollback(ctx)
	}()

	var (
		orderUserID string
		status      string
		darkStoreID string
	)

	err = tx.QueryRow(
		ctx,
		`
		SELECT
			COALESCE(user_id::text, ''),
			status,
			dark_store_id::text
		FROM orders
		WHERE id = $1
		FOR UPDATE
		`,
		orderID,
	).Scan(
		&orderUserID,
		&status,
		&darkStoreID,
	)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"order %s not found",
			orderID,
		)
	}

	if err != nil {
		return nil, err
	}

	if actorRole == domain.ActorRoleCustomer &&
		orderUserID != userID {
		return nil, fmt.Errorf(
			"forbidden: order %s does not belong to user",
			orderID,
		)
	}

	if status == "cancelled" {
		if err := tx.Commit(ctx); err != nil {
			return nil, err
		}

		return r.getOrderByID(
			ctx,
			orderID,
		)
	}

	switch status {
	case "created",
		"awaiting_payment",
		"confirmed",
		"assembling",
		"ready":
		// Allowed for customer and admin.

	case "courier_assigned",
		"delivering":
		if actorRole != domain.ActorRoleAdmin {
			return nil, fmt.Errorf(
				"order %s cannot be cancelled by customer from status %s",
				orderID,
				status,
			)
		}
	default:
		return nil, fmt.Errorf(
			"order %s cannot be cancelled from status %s",
			orderID,
			status,
		)
	}

	var itemCount int
	err = tx.QueryRow(
		ctx,
		`
		SELECT COUNT(*)
		FROM order_items
		WHERE order_id = $1 AND status = 'active'
		`,
		orderID,
	).Scan(&itemCount)

	if err != nil {
		return nil, err
	}

	if itemCount == 0 {
		return nil, fmt.Errorf(
			"order %s has no items",
			orderID,
		)
	}

	commandTag, err := tx.Exec(
		ctx,
		`
		UPDATE inventory i
		SET
			reserved_quantity = i.reserved_quantity - oi.quantity,
			updated_at = NOW()
		FROM order_items oi
		WHERE oi.order_id = $1
		  AND oi.status = 'active'
		  AND i.product_id = oi.product_id
		  AND i.dark_store_id = $2
		  AND i.reserved_quantity >= oi.quantity
		`,
		orderID,
		darkStoreID,
	)

	if err != nil {
		return nil, err
	}

	if int(commandTag.RowsAffected()) != itemCount {
		return nil, fmt.Errorf(
			"failed to release inventory for order %s",
			orderID,
		)
	}

	_, err = tx.Exec(
		ctx,
		`
		UPDATE orders
		SET
			status = 'cancelled',
			updated_at = NOW()
		WHERE id = $1
		`,
		orderID,
	)

	if err != nil {
		return nil, err
	}

	cancelPayload, err := json.Marshal(
		map[string]any{
			"order_id":      orderID,
			"user_id":       orderUserID,
			"actor_user_id": userID,
			"actor_role":    actorRole.String(),
			"dark_store_id": darkStoreID,
			"status":        "cancelled",
		},
	)
	if err != nil {
		return nil, err
	}

	if err := appendEvent(
		ctx,
		tx,
		orderID,
		"order.cancelled",
		cancelPayload,
	); err != nil {
		return nil, err
	}

	if err := appendOutboxEvent(
		ctx,
		tx,
		orderID,
		"order.cancelled",
		cancelPayload,
	); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}

	return r.getOrderByID(
		ctx,
		orderID,
	)
}

// -------------------------------------------------------------
// Assign picker
// -------------------------------------------------------------

func (r *PostgresRepository) AssignPicker(
	ctx context.Context,
	orderID string,
	pickerID string,
) (*domain.Order, error) {
	if orderID == "" {
		return nil, fmt.Errorf(
			"order id is required",
		)
	}

	if pickerID == "" {
		return nil, fmt.Errorf(
			"picker id is required",
		)
	}

	tx, err := r.db.BeginTx(
		ctx,
		pgx.TxOptions{},
	)
	if err != nil {
		return nil, err
	}

	defer func() {
		_ = tx.Rollback(ctx)
	}()

	var (
		userRole    string
		darkStoreID string
	)

	err = tx.QueryRow(
		ctx,
		`
		SELECT
			role,
			COALESCE(home_dark_store_id::text, '')
		FROM users
		WHERE id = $1
		  AND is_active = TRUE
		`,
		pickerID,
	).Scan(
		&userRole,
		&darkStoreID,
	)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"picker not found",
		)
	}

	if err != nil {
		return nil, err
	}

	if userRole != "picker" {
		return nil, fmt.Errorf(
			"user %s is not a picker",
			pickerID,
		)
	}

	var orderDarkStoreID string

	err = tx.QueryRow(
		ctx,
		`
		SELECT
			dark_store_id::text
		FROM orders
		WHERE id = $1
		FOR UPDATE
		`,
		orderID,
	).Scan(&orderDarkStoreID)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"order %s not found",
			orderID,
		)
	}

	if err != nil {
		return nil, err
	}

	if darkStoreID == "" {
		return nil, fmt.Errorf(
			"picker %s is not assigned to a dark store",
			pickerID,
		)
	}

	if darkStoreID != orderDarkStoreID {
		return nil, fmt.Errorf(
			"picker is not assigned to dark store %s",
			orderDarkStoreID,
		)
	}

	var assignedID string

	err = tx.QueryRow(
		ctx,
		`
		UPDATE orders
		SET
			picker_id = $2,
			updated_at = NOW()
		WHERE id = $1
		  AND status = 'confirmed'
		  AND picker_id IS NULL
		RETURNING id::text
		`,
		orderID,
		pickerID,
	).Scan(&assignedID)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"order %s is not available for picker assignment",
			orderID,
		)
	}

	if err != nil {
		return nil, err
	}

	payload, err := json.Marshal(
		map[string]any{
			"order_id":      orderID,
			"dark_store_id": orderDarkStoreID,
			"picker_id":     pickerID,
		},
	)
	if err != nil {
		return nil, err
	}

	if err := appendEvent(
		ctx,
		tx,
		orderID,
		"order.picker_assigned",
		payload,
	); err != nil {
		return nil, err
	}

	if err := appendOutboxEvent(
		ctx,
		tx,
		orderID,
		"order.picker_assigned",
		payload,
	); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}

	return r.getOrderByID(
		ctx,
		assignedID,
	)
}

// -------------------------------------------------------------
// Assign courier
// -------------------------------------------------------------

func (r *PostgresRepository) AssignCourier(
	ctx context.Context,
	orderID string,
	courierID string,
) (*domain.Order, error) {
	if orderID == "" {
		return nil, fmt.Errorf(
			"order id is required",
		)
	}

	if courierID == "" {
		return nil, fmt.Errorf(
			"courier id is required",
		)
	}

	tx, err := r.db.BeginTx(
		ctx,
		pgx.TxOptions{},
	)
	if err != nil {
		return nil, err
	}

	defer func() {
		_ = tx.Rollback(ctx)
	}()

	var (
		userRole    string
		darkStoreID string
	)

	err = tx.QueryRow(
		ctx,
		`
		SELECT
			role,
			COALESCE(home_dark_store_id::text, '')
		FROM users
		WHERE id = $1
		  AND is_active = TRUE
		`,
		courierID,
	).Scan(
		&userRole,
		&darkStoreID,
	)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"courier not found",
		)
	}

	if err != nil {
		return nil, err
	}

	if userRole != "courier" {
		return nil, fmt.Errorf(
			"user %s is not a courier",
			courierID,
		)
	}

	var orderDarkStoreID string

	err = tx.QueryRow(
		ctx,
		`
		SELECT
			dark_store_id::text
		FROM orders
		WHERE id = $1
		FOR UPDATE
		`,
		orderID,
	).Scan(&orderDarkStoreID)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"order %s not found",
			orderID,
		)
	}

	if err != nil {
		return nil, err
	}

	if darkStoreID == "" {
		return nil, fmt.Errorf(
			"courier %s is not assigned to a dark store",
			courierID,
		)
	}

	if darkStoreID != orderDarkStoreID {
		return nil, fmt.Errorf(
			"courier is not assigned to dark store %s",
			orderDarkStoreID,
		)
	}

	var assignedID string

	err = tx.QueryRow(
		ctx,
		`
		UPDATE orders
		SET
			courier_id = $2,
			updated_at = NOW()
		WHERE id = $1
		  AND status = 'ready'
		  AND courier_id IS NULL
		RETURNING id::text
		`,
		orderID,
		courierID,
	).Scan(&assignedID)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"order %s is not available for courier assignment",
			orderID,
		)
	}

	if err != nil {
		return nil, err
	}

	payload, err := json.Marshal(
		map[string]any{
			"order_id":      orderID,
			"dark_store_id": orderDarkStoreID,
			"courier_id":    courierID,
		},
	)
	if err != nil {
		return nil, err
	}

	if err := appendEvent(
		ctx,
		tx,
		orderID,
		"order.courier_assigned",
		payload,
	); err != nil {
		return nil, err
	}

	if err := appendOutboxEvent(
		ctx,
		tx,
		orderID,
		"order.courier_assigned",
		payload,
	); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}

	return r.getOrderByID(
		ctx,
		assignedID,
	)
}

// -------------------------------------------------------------
// Events
// -------------------------------------------------------------

func appendEvent(
	ctx context.Context,
	tx pgx.Tx,
	orderID string,
	eventType string,
	payload []byte,
) error {
	_, err := tx.Exec(
		ctx,
		`
		INSERT INTO order_events (
			order_id,
			event_type,
			payload
		)
		VALUES (
			$1,
			$2,
			$3::jsonb
		)
		`,
		orderID,
		eventType,
		payload,
	)

	return err
}

func appendOutboxEvent(
	ctx context.Context,
	tx pgx.Tx,
	orderID string,
	eventType string,
	payload []byte,
) error {
	_, err := tx.Exec(
		ctx,
		`
		INSERT INTO outbox_events (
			aggregate_type,
			aggregate_id,
			event_type,
			payload
		)
		VALUES (
			'order',
			$1,
			$2,
			$3::jsonb
		)
		`,
		orderID,
		eventType,
		payload,
	)

	return err
}

// -------------------------------------------------------------
// Get order - internal
// -------------------------------------------------------------

func (r *PostgresRepository) getOrderByID(
	ctx context.Context,
	orderID string,
) (*domain.Order, error) {
	const orderQuery = `
		SELECT
			o.id::text,
			COALESCE(o.user_id::text, ''),
			o.dark_store_id::text,
			o.status,
			o.delivery_address,
			COALESCE(o.delivery_comment, ''),
			o.delivery_latitude,
			o.delivery_longitude,
			o.total_amount::float8,
			o.picker_id,
			o.courier_id,
			o.created_at,
			COALESCE(cust.phone, ''),
			COALESCE(cust.name, ''),
			COALESCE(o.payment_id, ''),
			COALESCE(o.payment_status, 'pending'),
			COALESCE(o.payment_url, ''),
			COALESCE(o.authorized_amount, 0)::float8
		FROM orders o
		LEFT JOIN users cust ON cust.id = o.user_id
		WHERE o.id = $1
	`

	var order domain.Order

	err := r.db.QueryRow(
		ctx,
		orderQuery,
		orderID,
	).Scan(
		&order.ID,
		&order.UserID,
		&order.DarkStoreID,
		&order.Status,
		&order.DeliveryAddress,
		&order.DeliveryComment,
		&order.Latitude,
		&order.Longitude,
		&order.TotalAmount,
		&order.PickerID,
		&order.CourierID,
		&order.CreatedAt,
		&order.CustomerPhone,
		&order.CustomerName,
		&order.PaymentID,
		&order.PaymentStatus,
		&order.PaymentURL,
		&order.AuthorizedAmount,
	)

	if err != nil {
		return nil, err
	}

	if err := r.loadOrderItems(
		ctx,
		&order,
	); err != nil {
		return nil, err
	}

	return &order, nil
}

// -------------------------------------------------------------
// Get order
// -------------------------------------------------------------

func (r *PostgresRepository) GetOrder(
	ctx context.Context,
	orderID string,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	if orderID == "" {
		return nil, fmt.Errorf(
			"order id is required",
		)
	}

	if userID == "" {
		return nil, fmt.Errorf(
			"user id is required",
		)
	}

	if !actorRole.IsValid() {
		return nil, fmt.Errorf(
			"invalid actor role: %s",
			actorRole,
		)
	}

	const query = `
		SELECT
			o.id::text,
			COALESCE(o.user_id::text, ''),
			o.dark_store_id::text,
			o.status,
			o.delivery_address,
			o.delivery_latitude,
			o.delivery_longitude,
			o.total_amount::float8,
			o.picker_id,
			o.courier_id,
			o.created_at
		FROM orders o
		WHERE o.id = $1
		  AND (
				$3 = 'admin'

				OR (
					$3 = 'customer'
					AND o.user_id = $2
				)

				OR (
					$3 = 'picker'
					AND o.status IN (
						'confirmed',
						'assembling',
						'ready'
					)
					AND (
						o.picker_id = $2
						OR o.picker_id IS NULL
					)
					AND EXISTS (
						SELECT 1
						FROM users u
						WHERE u.id = $2
						  AND u.role = 'picker'
						  AND u.is_active = TRUE
						  AND u.home_dark_store_id IS NOT NULL
						  AND u.home_dark_store_id = o.dark_store_id
					)
				)

				OR (
					$3 = 'courier'
					AND o.status IN (
						'ready',
						'courier_assigned',
						'delivering'
					)
					AND (
						o.courier_id = $2
						OR o.courier_id IS NULL
					)
					AND EXISTS (
						SELECT 1
						FROM users u
						WHERE u.id = $2
						  AND u.role = 'courier'
						  AND u.is_active = TRUE
						  AND u.home_dark_store_id IS NOT NULL
						  AND u.home_dark_store_id = o.dark_store_id
					)
				)
		  )
	`

	var order domain.Order

	err := r.db.QueryRow(
		ctx,
		query,
		orderID,
		userID,
		actorRole.String(),
	).Scan(
		&order.ID,
		&order.UserID,
		&order.DarkStoreID,
		&order.Status,
		&order.DeliveryAddress,
		&order.Latitude,
		&order.Longitude,
		&order.TotalAmount,
		&order.PickerID,
		&order.CourierID,
		&order.CreatedAt,
	)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"order %s not found",
			orderID,
		)
	}

	if err != nil {
		return nil, err
	}

	if err := r.loadOrderItems(
		ctx,
		&order,
	); err != nil {
		return nil, err
	}

	return &order, nil
}

// -------------------------------------------------------------
// List orders
// -------------------------------------------------------------

func (r *PostgresRepository) ListOrders(
	ctx context.Context,
	userID string,
	actorRole domain.ActorRole,
	limit int,
	offset int,
) ([]*domain.Order, error) {
	if userID == "" {
		return nil, fmt.Errorf(
			"user id is required",
		)
	}

	if !actorRole.IsValid() {
		return nil, fmt.Errorf(
			"invalid actor role: %s",
			actorRole,
		)
	}

	if limit <= 0 {
		limit = 20
	}

	if limit > 100 {
		limit = 100
	}

	if offset < 0 {
		offset = 0
	}

	const query = `
		SELECT
			o.id::text,
			COALESCE(o.user_id::text, ''),
			o.dark_store_id::text,
			o.status,
			o.delivery_address,
			COALESCE(o.delivery_comment, ''),
			o.delivery_latitude,
			o.delivery_longitude,
			o.total_amount::float8,
			o.picker_id,
			o.courier_id,
			o.created_at,
			COALESCE(cust.phone, ''),
  		COALESCE(cust.name, '')
		FROM orders o
		LEFT JOIN users cust ON cust.id = o.user_id
		WHERE
			$1 = 'admin'

			OR (
				$1 = 'customer'
				AND o.user_id = $2
			)

			OR (
				$1 = 'picker'
				AND o.status IN (
					'confirmed',
					'assembling',
					'ready'
				)
				AND (
					o.picker_id = $2
					OR o.picker_id IS NULL
				)
				AND EXISTS (
					SELECT 1
					FROM users u
					WHERE u.id = $2
					  AND u.role = 'picker'
					  AND u.is_active = TRUE
					  AND u.home_dark_store_id IS NOT NULL
					  AND u.home_dark_store_id = o.dark_store_id
				)
			)

						OR (
				$1 = 'courier'
				AND (
					(
						o.status IN (
							'ready',
							'courier_assigned',
							'delivering'
						)
						AND (
							o.courier_id = $2
							OR o.courier_id IS NULL
						)
					)
					OR (
						o.status = 'delivered'
						AND o.courier_id = $2
						AND o.created_at >= NOW() - INTERVAL '24 hours'
					)
				)
				AND EXISTS (
					SELECT 1
					FROM users u
					WHERE u.id = $2
					  AND u.role = 'courier'
					  AND u.is_active = TRUE
					  AND u.home_dark_store_id IS NOT NULL
					  AND u.home_dark_store_id = o.dark_store_id
				)
			)


		ORDER BY o.created_at DESC
		LIMIT $3
		OFFSET $4
	`

	rows, err := r.db.Query(
		ctx,
		query,
		actorRole.String(),
		userID,
		limit,
		offset,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	orders := make(
		[]*domain.Order,
		0,
	)

	for rows.Next() {
		var order domain.Order

		if err := rows.Scan(
			&order.ID,
			&order.UserID,
			&order.DarkStoreID,
			&order.Status,
			&order.DeliveryAddress,
			&order.DeliveryComment,
			&order.Latitude,
			&order.Longitude,
			&order.TotalAmount,
			&order.PickerID,
			&order.CourierID,
			&order.CreatedAt,
			&order.CustomerPhone,
			&order.CustomerName,
		); err != nil {
			return nil, err
		}

		if err := r.loadOrderItems(
			ctx,
			&order,
		); err != nil {
			return nil, err
		}

		orders = append(
			orders,
			&order,
		)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}

	return orders, nil
}

// -------------------------------------------------------------
// Load order items
// -------------------------------------------------------------

func (r *PostgresRepository) loadOrderItems(
	ctx context.Context,
	order *domain.Order,
) error {
	rows, err := r.db.Query(
		ctx,
		`
		SELECT
			product_id::text,
			COALESCE(product_name, ''),
			quantity
		FROM order_items
		WHERE order_id = $1
			AND COALESCE(status, 'active') != 'cancelled'
		ORDER BY created_at
		`,
		order.ID,
	)

	if err != nil {
		return err
	}
	defer rows.Close()

	order.Items = make(
		[]domain.OrderItem,
		0,
	)

	for rows.Next() {
		var item domain.OrderItem

		if err := rows.Scan(
			&item.ProductID,
			&item.ProductName,
			&item.Quantity,
		); err != nil {
			return err
		}

		order.Items = append(
			order.Items,
			item,
		)
	}

	return rows.Err()
}

// -------------------------------------------------------------
// Change order status
// -------------------------------------------------------------

func (r *PostgresRepository) ChangeStatus(
	ctx context.Context,
	orderID string,
	targetStatus domain.OrderStatus,
	userID string,
	actorRole domain.ActorRole,
) (*domain.Order, error) {
	if orderID == "" {
		return nil, fmt.Errorf(
			"order id is required",
		)
	}

	if userID == "" {
		return nil, fmt.Errorf(
			"user id is required",
		)
	}

	if !actorRole.IsValid() {
		return nil, fmt.Errorf(
			"invalid actor role: %s",
			actorRole,
		)
	}

	tx, err := r.db.BeginTx(
		ctx,
		pgx.TxOptions{},
	)
	if err != nil {
		return nil, err
	}

	defer func() {
		_ = tx.Rollback(ctx)
	}()

	var (
		currentStatus string
		darkStoreID   string
		pickerID      string
		courierID     string
	)

	err = tx.QueryRow(
		ctx,
		`
		SELECT
			status,
			dark_store_id::text,
			COALESCE(picker_id::text, ''),
			COALESCE(courier_id::text, '')
		FROM orders
		WHERE id = $1
		FOR UPDATE
		`,
		orderID,
	).Scan(
		&currentStatus,
		&darkStoreID,
		&pickerID,
		&courierID,
	)

	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf(
			"order %s not found",
			orderID,
		)
	}

	if err != nil {
		return nil, err
	}

	// ---------------------------------------------------------
	// Assignment ownership
	// ---------------------------------------------------------

	if actorRole == domain.ActorRolePicker &&
		pickerID != "" &&
		pickerID != userID {
		return nil, fmt.Errorf(
			"forbidden: order %s is assigned to another picker",
			orderID,
		)
	}

	if actorRole == domain.ActorRoleCourier &&
		courierID != "" &&
		courierID != userID {
		return nil, fmt.Errorf(
			"forbidden: order %s is assigned to another courier",
			orderID,
		)
	}

	// ---------------------------------------------------------
	// Dark store ownership
	// ---------------------------------------------------------

	if actorRole == domain.ActorRolePicker ||
		actorRole == domain.ActorRoleCourier {
		var homeDarkStoreID string

		err = tx.QueryRow(
			ctx,
			`
			SELECT COALESCE(home_dark_store_id::text, '')
			FROM users
			WHERE id = $1
			  AND is_active = TRUE
			`,
			userID,
		).Scan(&homeDarkStoreID)

		if err == pgx.ErrNoRows {
			return nil, fmt.Errorf(
				"forbidden: user %s not found or inactive",
				userID,
			)
		}

		if err != nil {
			return nil, err
		}

		if homeDarkStoreID == "" {
			return nil, fmt.Errorf(
				"forbidden: user %s is not assigned to a dark store",
				userID,
			)
		}

		if homeDarkStoreID != darkStoreID {
			return nil, fmt.Errorf(
				"forbidden: user %s is not assigned to dark store %s",
				userID,
				darkStoreID,
			)
		}
	}

	current := domain.OrderStatus(currentStatus)

	if err := domain.ValidateRoleTransition(
		actorRole,
		current,
		targetStatus,
	); err != nil {
		return nil, err
	}

	// ---------------------------------------------------------
	// Update status
	// ---------------------------------------------------------

	_, err = tx.Exec(
		ctx,
		`
		UPDATE orders
		SET
			status = $2,
			updated_at = NOW()
		WHERE id = $1
		`,
		orderID,
		targetStatus.String(),
	)

	if err != nil {
		return nil, err
	}

	if targetStatus == domain.OrderStatusDelivered && current != domain.OrderStatusDelivered {
		_, err = tx.Exec(
			ctx,
			`
			UPDATE inventory i
			SET
				quantity = GREATEST(0, i.quantity - oi.quantity),
				reserved_quantity = GREATEST(0, i.reserved_quantity - oi.quantity),
				updated_at = NOW()
			FROM order_items oi
					WHERE oi.order_id = $1
		  AND oi.status = 'active'
		  AND i.product_id = oi.product_id
		  AND i.dark_store_id = $2
		  AND i.reserved_quantity >= oi.quantity

			`,
			orderID,
			darkStoreID,
		)
		if err != nil {
			return nil, err
		}
	}

	// ---------------------------------------------------------
	// Event
	// ---------------------------------------------------------

	payload, err := json.Marshal(
		map[string]any{
			"order_id":      orderID,
			"dark_store_id": darkStoreID,
			"from_status":   current.String(),
			"to_status":     targetStatus.String(),
			"actor_user_id": userID,
			"actor_role":    actorRole.String(),
			"picker_id":     pickerID,
			"courier_id":    courierID,
		},
	)
	if err != nil {
		return nil, err
	}

	eventType := "order." + targetStatus.String()

	if err := appendEvent(
		ctx,
		tx,
		orderID,
		eventType,
		payload,
	); err != nil {
		return nil, err
	}

	if err := appendOutboxEvent(
		ctx,
		tx,
		orderID,
		eventType,
		payload,
	); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}

	return r.getOrderByID(
		ctx,
		orderID,
	)
}
func (r *PostgresRepository) AdminReassignStaff(
	ctx context.Context,
	orderID string,
	pickerID *string,
	courierID *string,
) (*domain.Order, error) {
	if orderID == "" {
		return nil, fmt.Errorf("order id is required")
	}

	tx, err := r.db.BeginTx(ctx, pgx.TxOptions{})
	if err != nil {
		return nil, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	var (
		orderDarkStoreID string
		currentStatus    string
	)
	err = tx.QueryRow(
		ctx,
		`SELECT dark_store_id::text, status FROM orders WHERE id = $1 FOR UPDATE`,
		orderID,
	).Scan(&orderDarkStoreID, &currentStatus)
	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf("order %s not found", orderID)
	}
	if err != nil {
		return nil, err
	}

	if pickerID != nil {
		if *pickerID == "" {
			newSt := currentStatus
			if currentStatus == "assembling" {
				newSt = "confirmed"
			}
			if _, err := tx.Exec(
				ctx,
				`UPDATE orders SET picker_id = NULL, status = $2, updated_at = NOW() WHERE id = $1`,
				orderID,
				newSt,
			); err != nil {
				return nil, err
			}
		} else {
			var role, storeID string
			err = tx.QueryRow(
				ctx,
				`SELECT role, COALESCE(home_dark_store_id::text, '') FROM users WHERE id = $1 AND is_active = TRUE`,
				*pickerID,
			).Scan(&role, &storeID)
			if err == pgx.ErrNoRows {
				return nil, fmt.Errorf("picker not found")
			}
			if err != nil {
				return nil, err
			}
			if role != "picker" || storeID != orderDarkStoreID {
				return nil, fmt.Errorf("forbidden: picker is not assigned to this dark store")
			}
			if _, err := tx.Exec(
				ctx,
				`UPDATE orders SET picker_id = $2::uuid, updated_at = NOW() WHERE id = $1`,
				orderID,
				*pickerID,
			); err != nil {
				return nil, err
			}
		}
	}

	if courierID != nil {
		if *courierID == "" {
			newSt := currentStatus
			if currentStatus == "courier_assigned" || currentStatus == "delivering" {
				newSt = "ready"
			}
			if _, err := tx.Exec(
				ctx,
				`UPDATE orders SET courier_id = NULL, status = $2, updated_at = NOW() WHERE id = $1`,
				orderID,
				newSt,
			); err != nil {
				return nil, err
			}
		} else {
			var role, storeID string
			err = tx.QueryRow(
				ctx,
				`SELECT role, COALESCE(home_dark_store_id::text, '') FROM users WHERE id = $1 AND is_active = TRUE`,
				*courierID,
			).Scan(&role, &storeID)
			if err == pgx.ErrNoRows {
				return nil, fmt.Errorf("courier not found")
			}
			if err != nil {
				return nil, err
			}
			if role != "courier" || storeID != orderDarkStoreID {
				return nil, fmt.Errorf("forbidden: courier is not assigned to this dark store")
			}
			if _, err := tx.Exec(
				ctx,
				`UPDATE orders SET courier_id = $2::uuid, updated_at = NOW() WHERE id = $1`,
				orderID,
				*courierID,
			); err != nil {
				return nil, err
			}
		}
	}

	payload, _ := json.Marshal(map[string]any{
		"order_id":   orderID,
		"picker_id":  pickerID,
		"courier_id": courierID,
	})
	if err := appendEvent(ctx, tx, orderID, "order.staff_reassigned", payload); err != nil {
		return nil, err
	}
	if err := appendOutboxEvent(ctx, tx, orderID, "order.staff_reassigned", payload); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}
	return r.getOrderByID(ctx, orderID)
}

func (r *PostgresRepository) GetAdminInsights(
	ctx context.Context,
	darkStoreID string,
	days int,
) (*domain.InsightsResponse, error) {
	var res domain.InsightsResponse

	err := r.db.QueryRow(
		ctx,
		`
		SELECT
			COALESCE(SUM(total_amount) FILTER (WHERE status = 'delivered'), 0)::float8,
			COALESCE(SUM(total_amount) FILTER (WHERE status NOT IN ('delivered', 'cancelled')), 0)::float8,
			COUNT(*) FILTER (WHERE status = 'delivered')::int,
			COUNT(*) FILTER (WHERE status NOT IN ('delivered', 'cancelled'))::int,
			COUNT(*) FILTER (WHERE status = 'cancelled')::int,
			COALESCE(SUM(total_amount) FILTER (WHERE status = 'cancelled'), 0)::float8
		FROM orders
		WHERE ($1 = '' OR dark_store_id::text = $1)
		  AND ($2 <= 0 OR created_at >= NOW() - ($2 * INTERVAL '1 day'))
		`,
		darkStoreID,
		days,
	).Scan(
		&res.DeliveredRevenue,
		&res.ActiveRevenue,
		&res.DeliveredCount,
		&res.ActiveCount,
		&res.CancelledCount,
		&res.CancelledAmount,
	)
	if err != nil {
		return nil, err
	}

	if res.DeliveredCount > 0 {
		res.AverageCheck = res.DeliveredRevenue / float64(res.DeliveredCount)
	}
	totalOrders := res.DeliveredCount + res.ActiveCount + res.CancelledCount
	if totalOrders > 0 {
		res.CancelRatePct = (float64(res.CancelledCount) / float64(totalOrders)) * 100
	}

	// Считаем исключенные позиции (упущенная выручка при сборке)
	err = r.db.QueryRow(
		ctx,
		`
		SELECT
			COALESCE(SUM(oi.quantity), 0)::int,
			COALESCE(SUM(oi.total_price), 0)::float8
		FROM order_items oi
		JOIN orders o ON o.id = oi.order_id
		WHERE COALESCE(oi.status, 'active') = 'cancelled'
		  AND ($1 = '' OR o.dark_store_id::text = $1)
		  AND ($2 <= 0 OR o.created_at >= NOW() - ($2 * INTERVAL '1 day'))
		`,
		darkStoreID,
		days,
	).Scan(&res.ExcludedItemsCount, &res.ExcludedItemsAmount)
	if err != nil {
		return nil, err
	}

	rows, err := r.db.Query(
		ctx,
		`
		SELECT
			oi.product_id::text,
			MAX(oi.product_name),
			COALESCE(SUM(oi.quantity), 0)::int AS qty,
			COALESCE(SUM(oi.total_price), 0)::float8 AS rev
		FROM order_items oi
		JOIN orders o ON o.id = oi.order_id
		WHERE o.status <> 'cancelled'
		  AND COALESCE(oi.status, 'active') = 'active'
		  AND ($1 = '' OR o.dark_store_id::text = $1)
		  AND ($2 <= 0 OR o.created_at >= NOW() - ($2 * INTERVAL '1 day'))
		GROUP BY oi.product_id
		ORDER BY qty DESC, rev DESC
		LIMIT 5
		`,
		darkStoreID,
		days,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	res.TopProducts = make([]domain.TopProductStat, 0)
	for rows.Next() {
		var item domain.TopProductStat
		if err := rows.Scan(&item.ProductID, &item.Name, &item.Quantity, &item.Revenue); err != nil {
			return nil, err
		}
		res.TopProducts = append(res.TopProducts, item)
	}
	return &res, rows.Err()
}

func (r *PostgresRepository) GetOrderDetails(
	ctx context.Context,
	orderID string,
	actorUserID string,
	actorRole domain.ActorRole,
) (*domain.OrderDetailsResponse, error) {
	if orderID == "" {
		return nil, fmt.Errorf("order id is required")
	}

	var allowed bool
	err := r.db.QueryRow(
		ctx,
		`
		SELECT EXISTS (
			SELECT 1
			FROM orders o
			WHERE o.id = $1
			  AND (
					$3 = 'admin'
					OR ($3 = 'picker' AND o.picker_id = $2)
					OR ($3 = 'courier' AND o.courier_id = $2)
					OR ($3 = 'customer' AND o.user_id = $2)
			  )
		)
		`,
		orderID,
		actorUserID,
		actorRole.String(),
	).Scan(&allowed)
	if err != nil {
		return nil, err
	}
	if !allowed {
		return nil, fmt.Errorf("order %s not found", orderID)
	}

	res := &domain.OrderDetailsResponse{
		OrderID:  orderID,
		Items:    make([]domain.OrderDetailItem, 0),
		Timeline: make([]domain.OrderTimelineEvent, 0),
	}

	itemRows, err := r.db.Query(
		ctx,
		`
		SELECT
			oi.id::text,
			oi.product_id::text,
			COALESCE(oi.product_name, COALESCE(p.name, 'Товар')),
			COALESCE(p.external_id, ''),
			COALESCE(p.image_url, ''),
			oi.quantity,
			COALESCE(oi.unit_price, 0)::float8,
			COALESCE(oi.total_price, 0)::float8,
			COALESCE(oi.status, 'active'),
			COALESCE(oi.cancel_reason, '')
		FROM order_items oi
		LEFT JOIN products p ON p.id = oi.product_id
		WHERE oi.order_id = $1
		ORDER BY oi.created_at
		`,
		orderID,
	)
	if err != nil {
		return nil, err
	}
	defer itemRows.Close()

	for itemRows.Next() {
		var item domain.OrderDetailItem
		if err := itemRows.Scan(
			&item.ID,
			&item.ProductID,
			&item.ProductName,
			&item.ExternalID,
			&item.ImageURL,
			&item.Quantity,
			&item.UnitPrice,
			&item.TotalPrice,
			&item.Status,
			&item.CancelReason,
		); err != nil {
			return nil, err
		}

		res.Items = append(res.Items, item)
	}
	if err := itemRows.Err(); err != nil {
		return nil, err
	}

	eventRows, err := r.db.Query(
		ctx,
		`
		SELECT
			event_type,
			created_at
		FROM order_events
		WHERE order_id = $1
		ORDER BY created_at ASC
		`,
		orderID,
	)
	if err != nil {
		return nil, err
	}
	defer eventRows.Close()

	for eventRows.Next() {
		var ev domain.OrderTimelineEvent
		if err := eventRows.Scan(&ev.EventType, &ev.CreatedAt); err != nil {
			return nil, err
		}
		res.Timeline = append(res.Timeline, ev)
	}
	if err := eventRows.Err(); err != nil {
		return nil, err
	}

	return res, nil
}

func (r *PostgresRepository) GetStaffStats(
	ctx context.Context,
	staffID string,
) (*domain.StaffStatsResponse, error) {
	if staffID == "" {
		return nil, fmt.Errorf("staff id is required")
	}

	res := &domain.StaffStatsResponse{
		UserID:       staffID,
		RecentOrders: make([]domain.StaffRecentOrder, 0),
	}

	err := r.db.QueryRow(
		ctx,
		`
		SELECT
			COUNT(*) FILTER (WHERE picker_id::text = $1 AND status IN ('ready', 'courier_assigned', 'delivering', 'delivered') AND created_at >= NOW() - INTERVAL '24 hours')::int,
			COUNT(*) FILTER (WHERE picker_id::text = $1 AND status IN ('ready', 'courier_assigned', 'delivering', 'delivered'))::int,
			COUNT(*) FILTER (WHERE courier_id::text = $1 AND status = 'delivered' AND created_at >= NOW() - INTERVAL '24 hours')::int,
			COUNT(*) FILTER (WHERE courier_id::text = $1 AND status = 'delivered')::int,
			COALESCE(SUM(total_amount) FILTER (WHERE courier_id::text = $1 AND status = 'delivered'), 0)::float8
		FROM orders
		WHERE picker_id::text = $1 OR courier_id::text = $1
		`,
		staffID,
	).Scan(
		&res.PickedToday,
		&res.PickedTotal,
		&res.DeliveredToday,
		&res.DeliveredTotal,
		&res.DeliveredSum,
	)
	if err != nil {
		return nil, err
	}

	rows, err := r.db.Query(
		ctx,
		`
		SELECT
			id::text,
			status,
			delivery_address,
			total_amount::float8,
			created_at
		FROM orders
		WHERE picker_id::text = $1 OR courier_id::text = $1
		ORDER BY created_at DESC
		LIMIT 10
		`,
		staffID,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	for rows.Next() {
		var item domain.StaffRecentOrder
		if err := rows.Scan(&item.ID, &item.Status, &item.Address, &item.TotalAmount, &item.CreatedAt); err != nil {
			return nil, err
		}
		res.RecentOrders = append(res.RecentOrders, item)
	}
	return res, rows.Err()
}

func (r *PostgresRepository) CancelOrderItem(
	ctx context.Context,
	orderID string,
	itemID string,
	actorUserID string,
	reason string,
	markOutOfStock bool,
) (*domain.Order, error) {
	if orderID == "" || itemID == "" {
		return nil, fmt.Errorf("order_id and item_id are required")
	}
	if reason == "" {
		reason = "Товар отсутствует на полке"
	}

	tx, err := r.db.BeginTx(ctx, pgx.TxOptions{})
	if err != nil {
		return nil, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	var (
		status      string
		darkStoreID string
	)
	err = tx.QueryRow(
		ctx,
		`SELECT status, dark_store_id::text FROM orders WHERE id = $1 FOR UPDATE`,
		orderID,
	).Scan(&status, &darkStoreID)
	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf("order %s not found", orderID)
	}
	if err != nil {
		return nil, err
	}

	if status == "delivered" || status == "cancelled" {
		return nil, fmt.Errorf("order %s cannot be modified in status %s", orderID, status)
	}

	var (
		productID   string
		productName string
		quantity    int
		itemStatus  string
	)
	err = tx.QueryRow(
		ctx,
		`
		SELECT product_id::text, COALESCE(product_name, ''), quantity, COALESCE(status, 'active')
		FROM order_items
		WHERE id = $1 AND order_id = $2
		FOR UPDATE
		`,
		itemID,
		orderID,
	).Scan(&productID, &productName, &quantity, &itemStatus)
	if err == pgx.ErrNoRows {
		return nil, fmt.Errorf("order item %s not found", itemID)
	}
	if err != nil {
		return nil, err
	}
	if itemStatus == "cancelled" {
		return r.getOrderByID(ctx, orderID)
	}

	// Проверяем, остались ли ещё активные позиции в заказе
	var activeCount int
	err = tx.QueryRow(
		ctx,
		`SELECT COUNT(*) FROM order_items WHERE order_id = $1 AND status = 'active'`,
		orderID,
	).Scan(&activeCount)
	if err != nil {
		return nil, err
	}
	if activeCount <= 1 {
		return nil, fmt.Errorf("cannot remove the last active item; cancel the entire order instead")
	}

	// Помечаем позицию отмененной
	_, err = tx.Exec(
		ctx,
		`UPDATE order_items SET status = 'cancelled', cancel_reason = $2 WHERE id = $1`,
		itemID,
		reason,
	)
	if err != nil {
		return nil, err
	}

	// Возвращаем резерв на склад (если markOutOfStock = true, обнуляем доступный остаток на полке)
	if markOutOfStock {
		_, err = tx.Exec(
			ctx,
			`
			UPDATE inventory
			SET
				reserved_quantity = GREATEST(0, reserved_quantity - $3),
				quantity = GREATEST(0, reserved_quantity - $3),
				updated_at = NOW()
			WHERE dark_store_id = $1 AND product_id = $2
			`,
			darkStoreID,
			productID,
			quantity,
		)
	} else {
		_, err = tx.Exec(
			ctx,
			`
			UPDATE inventory
			SET
				reserved_quantity = GREATEST(0, reserved_quantity - $3),
				quantity = GREATEST(0, quantity - $3),
				updated_at = NOW()
			WHERE dark_store_id = $1 AND product_id = $2
			`,
			darkStoreID,
			productID,
			quantity,
		)
	}
	if err != nil {
		return nil, err
	}

	// Пересчитываем итоговую сумму заказа только по активным позициям
	var newTotal float64
	err = tx.QueryRow(
		ctx,
		`
		UPDATE orders
		SET
			total_amount = COALESCE((
				SELECT SUM(total_price)
				FROM order_items
				WHERE order_id = $1 AND status = 'active'
			), 0),
			updated_at = NOW()
		WHERE id = $1
		RETURNING total_amount::float8
		`,
		orderID,
	).Scan(&newTotal)
	if err != nil {
		return nil, err
	}

	payload, _ := json.Marshal(map[string]any{
		"order_id":          orderID,
		"item_id":           itemID,
		"product_id":        productID,
		"product_name":      productName,
		"reason":            reason,
		"mark_out_of_stock": markOutOfStock,
		"new_total_amount":  newTotal,
		"actor_user_id":     actorUserID,
	})
	if err := appendEvent(ctx, tx, orderID, "order.item_cancelled", payload); err != nil {
		return nil, err
	}
	if err := appendOutboxEvent(ctx, tx, orderID, "order.item_cancelled", payload); err != nil {
		return nil, err
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}
	return r.getOrderByID(ctx, orderID)
}

func (r *PostgresRepository) SaveOrderPaymentInit(
	ctx context.Context,
	orderID string,
	paymentID string,
	paymentURL string,
	paymentStatus string,
	authorizedAmount float64,
) (*domain.Order, error) {
	newOrderStatus := "awaiting_payment"
	if paymentStatus == "authorized" {
		newOrderStatus = "confirmed"
	}
	_, err := r.db.Exec(
		ctx,
		`
		UPDATE orders
		SET
			payment_id = $2,
			payment_url = $3,
			payment_status = $4,
			authorized_amount = $5,
			status = CASE WHEN status IN ('created', 'confirmed', 'awaiting_payment') THEN $6 ELSE status END,
			updated_at = NOW()
		WHERE id = $1
		`,
		orderID,
		paymentID,
		paymentURL,
		paymentStatus,
		authorizedAmount,
		newOrderStatus,
	)
	if err != nil {
		return nil, err
	}
	return r.getOrderByID(ctx, orderID)
}

func (r *PostgresRepository) UpdateOrderPaymentStatus(
	ctx context.Context,
	orderID string,
	paymentStatus string,
) (*domain.Order, error) {
	_, err := r.db.Exec(
		ctx,
		`
		UPDATE orders
		SET
			payment_status = $2,
			authorized_amount = CASE WHEN $2 = 'authorized' THEN total_amount ELSE authorized_amount END,
			status = CASE
				WHEN $2 = 'authorized' AND status IN ('created', 'awaiting_payment') THEN 'confirmed'
				ELSE status
			END,
			updated_at = NOW()
		WHERE id = $1
		`,
		orderID,
		paymentStatus,
	)
	if err != nil {
		return nil, err
	}
	return r.getOrderByID(ctx, orderID)
}

// CancelExpiredUnpaidOrders находит заказы в статусе awaiting_payment старше olderThanMinutes минут и отменяет их с возвратом остатков.
func (r *PostgresRepository) CancelExpiredUnpaidOrders(ctx context.Context, olderThanMinutes int) (int, error) {
	rows, err := r.db.Query(ctx, `
		SELECT id::text
		FROM orders
		WHERE status = 'awaiting_payment'
		  AND created_at < NOW() - ($1 * INTERVAL '1 minute')
		LIMIT 50
	`, olderThanMinutes)
	if err != nil {
		return 0, err
	}
	defer rows.Close()

	var ids []string
	for rows.Next() {
		var id string
		if err := rows.Scan(&id); err == nil && id != "" {
			ids = append(ids, id)
		}
	}
	if err := rows.Err(); err != nil {
		return 0, err
	}

	cancelledCount := 0
	for _, id := range ids {
		if _, err := r.UpdateOrderPaymentStatus(ctx, id, "failed"); err != nil {
			continue
		}
		if _, err := r.CancelOrder(ctx, id, "system_payment_timeout", domain.ActorRoleSystem); err == nil {
			cancelledCount++
		}
	}
	return cancelledCount, nil
}
