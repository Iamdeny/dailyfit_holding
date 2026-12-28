ALTER TABLE orders
ADD COLUMN IF NOT EXISTS payment_id TEXT NOT NULL DEFAULT '',
ADD COLUMN IF NOT EXISTS payment_status TEXT NOT NULL DEFAULT 'pending',
ADD COLUMN IF NOT EXISTS payment_url TEXT NOT NULL DEFAULT '',
ADD COLUMN IF NOT EXISTS authorized_amount NUMERIC(10, 2) NOT NULL DEFAULT 0;
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_status_check;
ALTER TABLE orders ADD CONSTRAINT orders_status_check
CHECK (status IN ('created', 'awaiting_payment', 'confirmed', 'assembling', 'ready', 'delivering', 'delivered', 'cancelled'));
