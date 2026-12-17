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

func NewPostgresRepository(
	db *pgxpool.Pool,
) *PostgresRepository {
	return &PostgresRepository{
		db: db,
	}
}

func (r *PostgresRepository) GetByPhone(
	ctx context.Context,
	phone string,
) (*domain.User, error) {
	var user domain.User

	err := r.db.QueryRow(
		ctx,
		`
		SELECT id::text, phone, COALESCE(name, ''), role, is_active
		FROM users
		WHERE phone = $1
		LIMIT 1
		`,
		phone,
	).Scan(&user.ID, &user.Phone, &user.Name, &user.Role, &user.IsActive)

	if err == pgx.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &user, nil
}

func (r *PostgresRepository) CreateCustomer(
	ctx context.Context,
	phone string,
	name string,
) (*domain.User, error) {
	var user domain.User

	err := r.db.QueryRow(
		ctx,
		`
		INSERT INTO users (phone, name, role, is_active)
		VALUES ($1, $2, $3, true)
		RETURNING id::text, phone, COALESCE(name, ''), role, is_active
		`,
		phone,
		name,
		domain.UserRoleCustomer,
	).Scan(&user.ID, &user.Phone, &user.Name, &user.Role, &user.IsActive)

	if err != nil {
		return nil, err
	}
	return &user, nil
}

