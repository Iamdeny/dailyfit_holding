ALTER TABLE orders
    ADD COLUMN picker_id UUID NULL,
    ADD COLUMN courier_id UUID NULL;

ALTER TABLE orders
    ADD CONSTRAINT fk_orders_picker
    FOREIGN KEY (picker_id)
    REFERENCES users(id);

ALTER TABLE orders
    ADD CONSTRAINT fk_orders_courier
    FOREIGN KEY (courier_id)
    REFERENCES users(id);

CREATE INDEX idx_orders_picker_status
    ON orders (picker_id, status);

CREATE INDEX idx_orders_courier_status
    ON orders (courier_id, status);