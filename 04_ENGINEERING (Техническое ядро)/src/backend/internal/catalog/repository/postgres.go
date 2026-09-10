package repository

import (
	"context"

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
			AND ($2 = '' OR c.name = $2)
		ORDER BY p.created_at;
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
