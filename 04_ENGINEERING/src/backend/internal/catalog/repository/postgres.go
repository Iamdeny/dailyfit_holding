package repository

import (
	"context"
	"strings"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/domain"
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

func (r *PostgresRepository) GetProducts(
	ctx context.Context,
	darkStoreID string,
	category string,
) ([]domain.Product, error) {
	const query = `
		SELECT
			p.id,
			p.name,
			p.description,
			p.price,
			p.image_url,
			COALESCE(c.name, ''),
			COALESCE(i.quantity - i.reserved_quantity, 0) AS available_quantity
		FROM products p
		LEFT JOIN categories c
			ON c.id = p.category_id
		LEFT JOIN inventory i
			ON i.product_id = p.id
			AND i.dark_store_id = $1
		WHERE p.is_active = TRUE
			AND (i.snoozed_until IS NULL OR i.snoozed_until <= NOW())
			AND ($2 = '' OR c.name = $2)
		ORDER BY COALESCE(c.sort_order, 100) ASC, p.name ASC;
	`

	rows, err := r.db.Query(ctx, query, darkStoreID, category)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	products := make([]domain.Product, 0)

	for rows.Next() {
		var product domain.Product

		err := rows.Scan(
			&product.ID,
			&product.Name,
			&product.Description,
			&product.Price,
			&product.ImageURL,
			&product.Category,
			&product.AvailableQuantity,
		)
		if err != nil {
			return nil, err
		}

		product.IsAvailable = product.AvailableQuantity > 0

		products = append(products, product)
	}

	if err := rows.Err(); err != nil {
		return nil, err
	}

	return products, nil
}
func (r *PostgresRepository) GetAdminProducts(ctx context.Context, darkStoreID string) ([]domain.Product, error) {
	const query = `
		SELECT
			p.id,
			COALESCE(p.external_id, ''),
			p.barcode,
			p.name,
			p.description,
			p.price,
			p.image_url,
			COALESCE(c.name, ''),
			COALESCE(i.quantity, 0) AS total_quantity,
			COALESCE(i.reserved_quantity, 0) AS reserved_quantity,
			p.is_active,
			CASE WHEN i.snoozed_until > NOW() THEN to_char(i.snoozed_until AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') ELSE NULL END
		FROM products p
		LEFT JOIN categories c ON c.id = p.category_id
		LEFT JOIN inventory i ON i.product_id = p.id AND i.dark_store_id = $1
		ORDER BY p.created_at DESC;
	`

	rows, err := r.db.Query(ctx, query, darkStoreID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	products := make([]domain.Product, 0)

	for rows.Next() {
		var p domain.Product
		if err := rows.Scan(
			&p.ID,
			&p.ExternalID,
			&p.Barcode,
			&p.Name,
			&p.Description,
			&p.Price,
			&p.ImageURL,
			&p.Category,
			&p.AvailableQuantity,
			&p.ReservedQuantity,
			&p.IsActive,
			&p.SnoozedUntil,
		); err != nil {
			return nil, err
		}

		p.IsAvailable = (p.AvailableQuantity-p.ReservedQuantity) > 0 && p.IsActive && p.SnoozedUntil == nil
		products = append(products, p)
	}

	return products, rows.Err()
}

func (r *PostgresRepository) UpdateProduct(ctx context.Context, productID string, req domain.UpdateProductRequest) error {
	var categoryID *string
	catName := strings.TrimSpace(req.Category)
	if catName != "" {
		var cid string
		err := r.db.QueryRow(ctx, `
			INSERT INTO categories (name) VALUES ($1)
			ON CONFLICT (name) DO UPDATE SET name = EXCLUDED.name
			RETURNING id;
		`, catName).Scan(&cid)
		if err != nil {
			return err
		}
		categoryID = &cid
	}

	var extID *string
	if trimmed := strings.TrimSpace(req.ExternalID); trimmed != "" {
		extID = &trimmed
	}

	const query = `
		UPDATE products
		SET
			external_id = $2,
			barcode = $3,
			name = $4,
			description = $5,
			price = $6,
			image_url = $7,
			category_id = $8,
			is_active = $9,
			updated_at = NOW()
		WHERE id = $1;
	`

	_, err := r.db.Exec(
		ctx,
		query,
		productID,
		extID,
		strings.TrimSpace(req.Barcode),
		strings.TrimSpace(req.Name),
		strings.TrimSpace(req.Description),
		req.Price,
		strings.TrimSpace(req.ImageURL),
		categoryID,
		req.IsActive,
	)
	return err
}

func (r *PostgresRepository) SetInventory(ctx context.Context, darkStoreID, productID string, quantity int) error {
	const query = `
		INSERT INTO inventory (dark_store_id, product_id, quantity, reserved_quantity, updated_at)
		VALUES ($1, $2, $3, 0, NOW())
		ON CONFLICT (dark_store_id, product_id)
		DO UPDATE SET
			quantity = GREATEST(EXCLUDED.quantity, inventory.reserved_quantity),
			updated_at = NOW();
	`
	_, err := r.db.Exec(ctx, query, darkStoreID, productID, quantity)
	return err
}

func (r *PostgresRepository) BulkSync(ctx context.Context, req domain.BulkSyncRequest) (int, error) {
	tx, err := r.db.Begin(ctx)
	if err != nil {
		return 0, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	processed := 0
	for _, item := range req.Items {
		name := strings.TrimSpace(item.Name)
		if name == "" {
			continue
		}

		var categoryID *string
		catName := strings.TrimSpace(item.Category)
		if catName != "" {
			var cid string
			err := tx.QueryRow(ctx, `
				INSERT INTO categories (name) VALUES ($1)
				ON CONFLICT (name) DO UPDATE SET name = EXCLUDED.name
				RETURNING id;
			`, catName).Scan(&cid)
			if err != nil {
				return 0, err
			}
			categoryID = &cid
		}

		extID := strings.TrimSpace(item.ExternalID)
		var productID string

		if extID != "" {
			err = tx.QueryRow(ctx, `
				INSERT INTO products (external_id, barcode, name, description, price, image_url, category_id, is_active)
				VALUES ($1, $2, $3, $4, $5, $6, $7, TRUE)
				ON CONFLICT (external_id) WHERE external_id IS NOT NULL AND external_id <> ''
				DO UPDATE SET
					barcode = CASE WHEN EXCLUDED.barcode <> '' THEN EXCLUDED.barcode ELSE products.barcode END,
					name = EXCLUDED.name,
					description = CASE WHEN EXCLUDED.description <> '' THEN EXCLUDED.description ELSE products.description END,
					price = EXCLUDED.price,
					image_url = CASE WHEN EXCLUDED.image_url <> '' THEN EXCLUDED.image_url ELSE products.image_url END,
					category_id = COALESCE(EXCLUDED.category_id, products.category_id),
					updated_at = NOW()
				RETURNING id;
			`, extID, item.Barcode, name, item.Description, item.Price, item.ImageURL, categoryID).Scan(&productID)
		} else {
			err = tx.QueryRow(ctx, `
				INSERT INTO products (barcode, name, description, price, image_url, category_id, is_active)
				VALUES ($1, $2, $3, $4, $5, $6, TRUE)
				RETURNING id;
			`, item.Barcode, name, item.Description, item.Price, item.ImageURL, categoryID).Scan(&productID)
		}
		if err != nil {
			return 0, err
		}

		if req.DarkStoreID != "" && item.Quantity != nil {
			qty := *item.Quantity
			if qty < 0 {
				qty = 0
			}
			_, err = tx.Exec(ctx, `
				INSERT INTO inventory (dark_store_id, product_id, quantity, reserved_quantity, updated_at)
				VALUES ($1, $2, $3, 0, NOW())
				ON CONFLICT (dark_store_id, product_id)
				DO UPDATE SET
					quantity = GREATEST(EXCLUDED.quantity, inventory.reserved_quantity),
					updated_at = NOW();
			`, req.DarkStoreID, productID, qty)
			if err != nil {
				return 0, err
			}
		}
		processed++
	}

	if err := tx.Commit(ctx); err != nil {
		return 0, err
	}
	return processed, nil
}

func (r *PostgresRepository) SetProductSnooze(ctx context.Context, darkStoreID string, req domain.SnoozeProductRequest) error {
	if req.UntilEndOfDay {
		const qEndOfDay = `
			INSERT INTO inventory (dark_store_id, product_id, quantity, reserved_quantity, snoozed_until, updated_at)
			VALUES ($1, $2, 10, 0, (date_trunc('day', NOW() AT TIME ZONE 'Asia/Yakutsk') + INTERVAL '23 hours') AT TIME ZONE 'Asia/Yakutsk', NOW())
			ON CONFLICT (dark_store_id, product_id)
			DO UPDATE SET
				snoozed_until = (date_trunc('day', NOW() AT TIME ZONE 'Asia/Yakutsk') + INTERVAL '23 hours') AT TIME ZONE 'Asia/Yakutsk',
				updated_at = NOW();
		`
		_, err := r.db.Exec(ctx, qEndOfDay, darkStoreID, req.ProductID)
		return err
	}

	if req.DurationHours <= 0 {
		const qClear = `
			UPDATE inventory
			SET snoozed_until = NULL, updated_at = NOW()
			WHERE dark_store_id = $1 AND product_id = $2;
		`
		_, err := r.db.Exec(ctx, qClear, darkStoreID, req.ProductID)
		return err
	}

	const qHours = `
		INSERT INTO inventory (dark_store_id, product_id, quantity, reserved_quantity, snoozed_until, updated_at)
		VALUES ($1, $2, 10, 0, NOW() + ($3 * INTERVAL '1 hour'), NOW())
		ON CONFLICT (dark_store_id, product_id)
		DO UPDATE SET
			snoozed_until = NOW() + ($3 * INTERVAL '1 hour'),
			updated_at = NOW();
	`
	_, err := r.db.Exec(ctx, qHours, darkStoreID, req.ProductID, req.DurationHours)
	return err
}
