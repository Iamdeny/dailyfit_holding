ALTER TABLE outbox_events
ADD COLUMN lock_token UUID NULL;

CREATE INDEX idx_outbox_events_lock_token
ON outbox_events(lock_token)
WHERE lock_token IS NOT NULL;
