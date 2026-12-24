package repository

import (
	"context"
	"errors"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/domain"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

var ErrDarkStoreNotFound = errors.New("dark store not found")

type PostgresRepository struct {
	db *pgxpool.Pool
}

func NewPostgresRepository(db *pgxpool.Pool) *PostgresRepository {
	_, _ = db.Exec(context.Background(), `
		ALTER TABLE dark_stores
		ADD COLUMN IF NOT EXISTS free_delivery_threshold NUMERIC(10,2) NOT NULL DEFAULT 1000,
		ADD COLUMN IF NOT EXISTS busy_extra_minutes INT NOT NULL DEFAULT 0,
		ADD COLUMN IF NOT EXISTS busy_until TIMESTAMPTZ;
	`)
	return &PostgresRepository{db: db}
}


func (r *PostgresRepository) FindNearest(ctx context.Context, latitude, longitude float64) (*domain.DarkStore, error) {
	const query = `
		WITH user_point AS (
			SELECT ST_SetSRID(ST_MakePoint($2, $1), 4326)::geography AS point
		)
		SELECT
			ds.id,
			ds.name,
			ds.address,
			ST_Y(ds.location::geometry) AS latitude,
			ST_X(ds.location::geometry) AS longitude,
			ST_Distance(ds.location, up.point) AS distance_meters,
			ds.delivery_radius_m,
			ds.is_active,
						ds.open_time,
			ds.close_time,
			ds.free_delivery_threshold,
			(ds.busy_until IS NOT NULL AND ds.busy_until > NOW() AND ds.busy_extra_minutes > 0) AS is_busy,
			CASE WHEN ds.busy_until IS NOT NULL AND ds.busy_until > NOW() THEN ds.busy_extra_minutes ELSE 0 END AS busy_extra_minutes,
			CASE WHEN ds.busy_until IS NOT NULL AND ds.busy_until > NOW() THEN to_char(ds.busy_until AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') ELSE NULL END AS busy_until
		FROM dark_stores ds

		CROSS JOIN user_point up
		WHERE ds.is_active = TRUE
			AND ST_DWithin(ds.location, up.point, ds.delivery_radius_m)
			AND (
				CASE
					WHEN ds.open_time <= ds.close_time THEN
						TO_CHAR(NOW() AT TIME ZONE 'Asia/Yakutsk', 'HH24:MI') >= ds.open_time
						AND TO_CHAR(NOW() AT TIME ZONE 'Asia/Yakutsk', 'HH24:MI') < ds.close_time
					ELSE
						TO_CHAR(NOW() AT TIME ZONE 'Asia/Yakutsk', 'HH24:MI') >= ds.open_time
						OR TO_CHAR(NOW() AT TIME ZONE 'Asia/Yakutsk', 'HH24:MI') < ds.close_time
				END
			)
		ORDER BY ds.location <-> up.point
		LIMIT 1;
	`

	var store domain.DarkStore
	err := r.db.QueryRow(ctx, query, latitude, longitude).Scan(
		&store.ID,
		&store.Name,
		&store.Address,
		&store.Latitude,
		&store.Longitude,
		&store.DistanceMeters,
		&store.DeliveryRadiusM,
		&store.IsActive,
		&store.OpenTime,
		&store.CloseTime,
		&store.FreeDeliveryThreshold,
		&store.IsBusy,
		&store.BusyExtraMinutes,
		&store.BusyUntil,
	)
	if err == pgx.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &store, nil
}

func (r *PostgresRepository) FindNearestAny(ctx context.Context, latitude, longitude float64) (*domain.DarkStore, error) {
	const query = `
		WITH user_point AS (
			SELECT ST_SetSRID(ST_MakePoint($2, $1), 4326)::geography AS point
		)
		SELECT
			ds.id,
			ds.name,
			ds.address,
			ST_Y(ds.location::geometry) AS latitude,
			ST_X(ds.location::geometry) AS longitude,
			ST_Distance(ds.location, up.point) AS distance_meters,
			ds.delivery_radius_m,
			ds.is_active,
			ds.open_time,
			ds.close_time,
			ds.free_delivery_threshold
		FROM dark_stores ds
		CROSS JOIN user_point up
		WHERE ds.is_active = TRUE
			AND ST_DWithin(ds.location, up.point, ds.delivery_radius_m)
		ORDER BY ds.location <-> up.point
		LIMIT 1;
	`

	var store domain.DarkStore
	err := r.db.QueryRow(ctx, query, latitude, longitude).Scan(
		&store.ID,
		&store.Name,
		&store.Address,
		&store.Latitude,
		&store.Longitude,
		&store.DistanceMeters,
		&store.DeliveryRadiusM,
		&store.IsActive,
		&store.OpenTime,
		&store.CloseTime,
		&store.FreeDeliveryThreshold,
	)
	if err == pgx.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &store, nil
}



func (r *PostgresRepository) ListAll(ctx context.Context) ([]*domain.DarkStore, error) {
	const query = `
		SELECT
			id,
			name,
			address,
			ST_Y(location::geometry) AS latitude,
			ST_X(location::geometry) AS longitude,
			delivery_radius_m,
			is_active,
			open_time,
			close_time,
			free_delivery_threshold,
			(busy_until IS NOT NULL AND busy_until > NOW() AND busy_extra_minutes > 0) AS is_busy,
			CASE WHEN busy_until IS NOT NULL AND busy_until > NOW() THEN busy_extra_minutes ELSE 0 END AS busy_extra_minutes,
			CASE WHEN busy_until IS NOT NULL AND busy_until > NOW() THEN to_char(busy_until AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') ELSE NULL END AS busy_until
		FROM dark_stores
		ORDER BY created_at DESC;
	`

	rows, err := r.db.Query(ctx, query)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	stores := make([]*domain.DarkStore, 0)
	for rows.Next() {
		var s domain.DarkStore
		if err := rows.Scan(
			&s.ID,
			&s.Name,
			&s.Address,
			&s.Latitude,
			&s.Longitude,
			&s.DeliveryRadiusM,
			&s.IsActive,
			&s.OpenTime,
			&s.CloseTime,
			&s.FreeDeliveryThreshold,
			&s.IsBusy,
						&s.BusyExtraMinutes,
			&s.BusyUntil,
		); err != nil {
			return nil, err
		}
		stores = append(stores, &s)
	}
	return stores, rows.Err()
}

func (r *PostgresRepository) Create(ctx context.Context, req domain.CreateDarkStoreRequest) (*domain.DarkStore, error) {
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	openTime := req.OpenTime
	if openTime == "" {
		openTime = "08:00"
	}
	closeTime := req.CloseTime
	if closeTime == "" {
		closeTime = "23:00"
	}
	threshold := req.FreeDeliveryThreshold
	if threshold <= 0 {
		threshold = 1000
	}

	const query = `
		INSERT INTO dark_stores (name, address, location, delivery_radius_m, is_active, open_time, close_time, free_delivery_threshold)
		VALUES ($1, $2, ST_SetSRID(ST_MakePoint($4, $3), 4326)::geography, $5, $6, $7, $8, $9)
		RETURNING
			id,
			name,
			address,
			ST_Y(location::geometry) AS latitude,
			ST_X(location::geometry) AS longitude,
			delivery_radius_m,
			is_active,
			open_time,
			close_time,
			free_delivery_threshold;
	`

	var s domain.DarkStore
	err := r.db.QueryRow(
		ctx,
		query,
		req.Name,
		req.Address,
		req.Latitude,
		req.Longitude,
		req.DeliveryRadiusM,
		isActive,
		openTime,
		closeTime,
		threshold,
	).Scan(
		&s.ID,
		&s.Name,
		&s.Address,
		&s.Latitude,
		&s.Longitude,
		&s.DeliveryRadiusM,
		&s.IsActive,
		&s.OpenTime,
		&s.CloseTime,
		&s.FreeDeliveryThreshold,
	)
	if err != nil {
		return nil, err
	}
	return &s, nil
}

func (r *PostgresRepository) Update(ctx context.Context, id string, req domain.UpdateDarkStoreRequest) (*domain.DarkStore, error) {
	threshold := req.FreeDeliveryThreshold
	if threshold <= 0 {
		threshold = 1000
	}

	const query = `
		UPDATE dark_stores
		SET
			name = $2,
			address = $3,
			location = ST_SetSRID(ST_MakePoint($5, $4), 4326)::geography,
			delivery_radius_m = $6,
			is_active = $7,
			open_time = COALESCE(NULLIF($8, ''), open_time),
			close_time = COALESCE(NULLIF($9, ''), close_time),
			free_delivery_threshold = $10,
			updated_at = NOW()
		WHERE id = $1
		RETURNING
			id,
			name,
			address,
			ST_Y(location::geometry) AS latitude,
			ST_X(location::geometry) AS longitude,
			delivery_radius_m,
			is_active,
			open_time,
			close_time,
			free_delivery_threshold;
	`

	var s domain.DarkStore
	err := r.db.QueryRow(
		ctx,
		query,
		id,
		req.Name,
		req.Address,
		req.Latitude,
		req.Longitude,
		req.DeliveryRadiusM,
		req.IsActive,
		req.OpenTime,
		req.CloseTime,
		threshold,
	).Scan(
		&s.ID,
		&s.Name,
		&s.Address,
		&s.Latitude,
		&s.Longitude,
		&s.DeliveryRadiusM,
		&s.IsActive,
		&s.OpenTime,
		&s.CloseTime,
		&s.FreeDeliveryThreshold,
	)
	if err == pgx.ErrNoRows {
		return nil, ErrDarkStoreNotFound
	}
		if err != nil {
		return nil, err
	}
	return &s, nil
}

func (r *PostgresRepository) SetBusyMode(ctx context.Context, id string, req domain.SetBusyModeRequest) error {
	if req.ExtraMinutes <= 0 || req.DurationHours <= 0 {
		const qOff = `
			UPDATE dark_stores
			SET busy_extra_minutes = 0, busy_until = NULL, updated_at = NOW()
			WHERE id = $1;
		`
		cmd, err := r.db.Exec(ctx, qOff, id)
		if err != nil {
			return err
		}
		if cmd.RowsAffected() == 0 {
			return ErrDarkStoreNotFound
		}
		return nil
	}

	const qOn = `
		UPDATE dark_stores
		SET
			busy_extra_minutes = $2,
			busy_until = NOW() + ($3 * INTERVAL '1 hour'),
			updated_at = NOW()
		WHERE id = $1;
	`
	cmd, err := r.db.Exec(ctx, qOn, id, req.ExtraMinutes, req.DurationHours)
	if err != nil {
		return err
	}
	if cmd.RowsAffected() == 0 {
		return ErrDarkStoreNotFound
	}
	return nil
}

