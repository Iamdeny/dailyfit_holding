package repository

import (
	"context"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/domain"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type PostgresRepository struct {
	db *pgxpool.Pool
}

func NewPostgresRepository(db *pgxpool.Pool) *PostgresRepository {
	return &PostgresRepository{db: db}
}

func (r *PostgresRepository) GetByPhone(ctx context.Context, phone string) (*domain.User, error) {
	var user domain.User
	err := r.db.QueryRow(
		ctx,
		`
		SELECT id::text, phone, COALESCE(name, ''), role, is_active, home_dark_store_id::text
		FROM users
		WHERE phone = $1
		LIMIT 1
		`,
		phone,
	).Scan(&user.ID, &user.Phone, &user.Name, &user.Role, &user.IsActive, &user.HomeDarkStoreID)

	if err == pgx.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &user, nil
}

func (r *PostgresRepository) CreateCustomer(ctx context.Context, phone string, name string) (*domain.User, error) {
	var user domain.User
	err := r.db.QueryRow(
		ctx,
		`
		INSERT INTO users (phone, name, role, is_active)
		VALUES ($1, $2, $3, true)
		RETURNING id::text, phone, COALESCE(name, ''), role, is_active, home_dark_store_id::text
		`,
		phone,
		name,
		domain.UserRoleCustomer,
	).Scan(&user.ID, &user.Phone, &user.Name, &user.Role, &user.IsActive, &user.HomeDarkStoreID)

	if err != nil {
		return nil, err
	}
	return &user, nil
}

func (r *PostgresRepository) ListUsers(ctx context.Context) ([]*domain.User, error) {
	rows, err := r.db.Query(
		ctx,
		`
		SELECT id::text, phone, COALESCE(name, ''), role, is_active, home_dark_store_id::text
		FROM users
		ORDER BY
			CASE role
				WHEN 'admin' THEN 1
				WHEN 'picker' THEN 2
				WHEN 'courier' THEN 3
				ELSE 4
			END,
			created_at DESC
		`,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	users := make([]*domain.User, 0)
	for rows.Next() {
		var u domain.User
		if err := rows.Scan(&u.ID, &u.Phone, &u.Name, &u.Role, &u.IsActive, &u.HomeDarkStoreID); err != nil {
			return nil, err
		}
		users = append(users, &u)
	}
	return users, rows.Err()
}

func (r *PostgresRepository) UpsertStaff(ctx context.Context, req domain.UpsertStaffRequest) (*domain.User, error) {
	var storeID any = nil
	if req.HomeDarkStoreID != nil && *req.HomeDarkStoreID != "" {
		storeID = *req.HomeDarkStoreID
	}

	var u domain.User
	err := r.db.QueryRow(
		ctx,
		`
		INSERT INTO users (phone, name, role, is_active, home_dark_store_id, updated_at)
		VALUES ($1, $2, $3, $4, $5::uuid, NOW())
		ON CONFLICT (phone) DO UPDATE SET
			name = CASE WHEN EXCLUDED.name <> '' THEN EXCLUDED.name ELSE users.name END,
			role = EXCLUDED.role,
			is_active = EXCLUDED.is_active,
			home_dark_store_id = EXCLUDED.home_dark_store_id,
			updated_at = NOW()
		RETURNING id::text, phone, COALESCE(name, ''), role, is_active, home_dark_store_id::text
		`,
		req.Phone,
		req.Name,
		req.Role,
		req.IsActive,
		storeID,
	).Scan(&u.ID, &u.Phone, &u.Name, &u.Role, &u.IsActive, &u.HomeDarkStoreID)

	if err != nil {
		return nil, err
	}
	return &u, nil
}
