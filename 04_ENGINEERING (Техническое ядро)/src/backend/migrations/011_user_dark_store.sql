ALTER TABLE users
    ADD COLUMN home_dark_store_id UUID NULL;

ALTER TABLE users
    ADD CONSTRAINT fk_users_home_dark_store
    FOREIGN KEY (home_dark_store_id)
    REFERENCES dark_stores(id);

CREATE INDEX idx_users_home_dark_store
    ON users (home_dark_store_id);