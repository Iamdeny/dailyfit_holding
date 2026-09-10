package domain

type OrderEvent struct {
	ID        string         `json:"id"`
	OrderID   string         `json:"order_id"`
	EventType string         `json:"event_type"`
	Payload   map[string]any `json:"payload"`
}
