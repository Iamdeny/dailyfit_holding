CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TABLE IF NOT EXISTS dark_stores (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    address TEXT NOT NULL DEFAULT '',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    delivery_radius_m INTEGER NOT NULL DEFAULT 5000
        CHECK (delivery_radius_m > 0),
    location GEOGRAPHY(POINT, 4326) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_dark_stores_location
    ON dark_stores USING GIST (location);

CREATE INDEX IF NOT EXISTS idx_dark_stores_active
    ON dark_stores(is_active);

CREATE TABLE IF NOT EXISTS inventory (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dark_store_id UUID NOT NULL REFERENCES dark_stores(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    quantity INTEGER NOT NULL DEFAULT 0 CHECK (quantity >= 0),
    reserved_quantity INTEGER NOT NULL DEFAULT 0 CHECK (
        reserved_quantity >= 0
        AND reserved_quantity <= quantity
    ),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_inventory_dark_store_product
        UNIQUE (dark_store_id, product_id)
);

CREATE INDEX IF NOT EXISTS idx_inventory_dark_store
    ON inventory(dark_store_id);

CREATE INDEX IF NOT EXISTS idx_inventory_product
    ON inventory(product_id);
