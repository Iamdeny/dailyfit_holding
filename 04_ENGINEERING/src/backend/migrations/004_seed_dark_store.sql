INSERT INTO dark_stores (
    name,
    address,
    delivery_radius_m,
    location
)
SELECT
    'DailyFood Dark Store #1',
    'Адрес первого даркстора',
    5000,
    ST_SetSRID(
        ST_MakePoint(
            113.000000,
            62.000000
        ),
        4326
    )::geography
WHERE NOT EXISTS (
    SELECT 1
    FROM dark_stores
    WHERE name = 'DailyFood Dark Store #1'
);