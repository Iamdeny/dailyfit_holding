package domain

import "time"

type OrderItem struct {
	ProductID string `json:"product_id"`
	Quantity  int    `json:"quantity"`
}

type CreateOrderRequest struct {
	Latitude        float64     `json:"latitude"`
	Longitude       float64     `json:"longitude"`
	DeliveryAddress string      `json:"delivery_address"`
	IdempotencyKey  string      `json:"idempotency_key"`
	Items           []OrderItem `json:"items"`
}

type Order struct {
	ID              string      `json:"id"`
	PickerID        *string     `json:"picker_id,omitempty"`
	CourierID       *string     `json:"courier_id,omitempty"`
	UserID          string      `json:"user_id"`
	DarkStoreID     string      `json:"dark_store_id"`
	Status          string      `json:"status"`
	DeliveryAddress string      `json:"delivery_address"`
	Latitude        float64     `json:"latitude"`
	Longitude       float64     `json:"longitude"`
	TotalAmount     float64     `json:"total_amount"`
	CreatedAt       time.Time   `json:"created_at"`
	Items           []OrderItem `json:"items"`
}


type ChangeOrderStatusRequest struct {
	Status string `json:"status"`
}

type AdminReassignRequest struct {
	PickerID  *string `json:"picker_id,omitempty"`
	CourierID *string `json:"courier_id,omitempty"`
}
