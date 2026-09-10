package repository

import (
	"context"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/domain"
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

func (r *PostgresRepository) FindNearest(
	ctx context.Context,
	latitude float64,
	longitude float64,
) (*domain.DarkStore, error) {
	const query = `
		WITH user_point AS (
			SELECT ST_SetSRID(
				ST_MakePoint($2, $1),
				4326
			)::geography AS point
		)
		SELECT
			ds.id,
			ds.name,
			ds.address,
			ST_Y(ds.location::geometry) AS latitude,
			ST_X(ds.location::geometry) AS longitude,
			ST_Distance(ds.location, up.point) AS distance_meters,
			ds.delivery_radius_m
		FROM dark_stores ds
		CROSS JOIN user_point up
		WHERE ds.is_active = TRUE
			AND ST_DWithin(
				ds.location,
				up.point,
				ds.delivery_radius_m
			)
		ORDER BY ds.location <-> up.point
		LIMIT 1;
	`

	var store domain.DarkStore

	err := r.db.QueryRow(
		ctx,
		query,
		latitude,
		longitude,
	).Scan(
		&store.ID,
		&store.Name,
		&store.Address,
		&store.Latitude,
		&store.Longitude,
		&store.DistanceMeters,
		&store.DeliveryRadiusM,
	)

	if err == pgx.ErrNoRows {
		return nil, nil
	}

	if err != nil {
		return nil, err
	}

	return &store, nil
}
