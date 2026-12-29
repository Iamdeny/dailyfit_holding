ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_status_check;

ALTER TABLE orders ADD CONSTRAINT orders_status_check CHECK (
  status IN (
    'created',
    'awaiting_payment',
    'new',
    'confirmed',
    'assembling',
    'picking',
    'ready',
    'courier_assigned',
    'delivering',
    'delivered',
    'cancelled'
  )
);
