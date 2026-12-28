package domain

import "time"

type OrderItem struct {
	ProductID   string `json:"product_id"`
	ProductName string `json:"product_name"`
	Quantity    int    `json:"quantity"`
}

type CreateOrderRequest struct {
	Latitude        float64     `json:"latitude"`
	Longitude       float64     `json:"longitude"`
	DeliveryAddress string      `json:"delivery_address"`
	DeliveryComment string      `json:"delivery_comment"`
	IdempotencyKey  string      `json:"idempotency_key"`
	Items           []OrderItem `json:"items"`
}

type Order struct {
	ID               string      `json:"id"`
	PickerID         *string     `json:"picker_id,omitempty"`
	CourierID        *string     `json:"courier_id,omitempty"`
	UserID           string      `json:"user_id"`
	CustomerPhone    string      `json:"customer_phone"`
	CustomerName     string      `json:"customer_name"`
	DarkStoreID      string      `json:"dark_store_id"`
	Status           string      `json:"status"`
	CancelReason     string      `json:"cancel_reason,omitempty"`
	DeliveryAddress  string      `json:"delivery_address"`
	DeliveryComment  string      `json:"delivery_comment"`
	Latitude         float64     `json:"latitude"`
	Longitude        float64     `json:"longitude"`
	TotalAmount      float64     `json:"total_amount"`
	CreatedAt        time.Time   `json:"created_at"`
	Items            []OrderItem `json:"items"`
	PaymentID        string      `json:"payment_id,omitempty"`
	PaymentStatus    string      `json:"payment_status"`
	PaymentURL       string      `json:"payment_url,omitempty"`
	AuthorizedAmount float64     `json:"authorized_amount"`
}

type ChangeOrderStatusRequest struct {
	Status string `json:"status"`
}

type AdminReassignRequest struct {
	PickerID  *string `json:"picker_id,omitempty"`
	CourierID *string `json:"courier_id,omitempty"`
}

type TopProductStat struct {
	ProductID string  `json:"product_id"`
	Name      string  `json:"name"`
	Quantity  int     `json:"quantity"`
	Revenue   float64 `json:"revenue"`
}

type InsightsResponse struct {
	DeliveredRevenue    float64          `json:"delivered_revenue"`
	ActiveRevenue       float64          `json:"active_revenue"`
	DeliveredCount      int              `json:"delivered_count"`
	ActiveCount         int              `json:"active_count"`
	CancelledCount      int              `json:"cancelled_count"`
	CancelledAmount     float64          `json:"cancelled_amount"`
	AverageCheck        float64          `json:"average_check"`
	CancelRatePct       float64          `json:"cancel_rate_pct"`
	ExcludedItemsCount  int              `json:"excluded_items_count"`
	ExcludedItemsAmount float64          `json:"excluded_items_amount"`
	TopProducts         []TopProductStat `json:"top_products"`
}

type OrderDetailItem struct {
	ID           string  `json:"id"`
	ProductID    string  `json:"product_id"`
	ProductName  string  `json:"product_name"`
	ExternalID   string  `json:"external_id"`
	ImageURL     string  `json:"image_url"`
	Quantity     int     `json:"quantity"`
	UnitPrice    float64 `json:"unit_price"`
	TotalPrice   float64 `json:"total_price"`
	Status       string  `json:"status"`
	CancelReason string  `json:"cancel_reason,omitempty"`
}

type CancelOrderItemRequest struct {
	Reason         string `json:"reason"`
	MarkOutOfStock bool   `json:"mark_out_of_stock"`
}

type OrderTimelineEvent struct {
	EventType string    `json:"event_type"`
	CreatedAt time.Time `json:"created_at"`
}

type OrderDetailsResponse struct {
	OrderID  string               `json:"order_id"`
	Items    []OrderDetailItem    `json:"items"`
	Timeline []OrderTimelineEvent `json:"timeline"`
}

type StaffRecentOrder struct {
	ID           string    `json:"id"`
	Status       string    `json:"status"`
	CancelReason string    `json:"cancel_reason,omitempty"`
	Address      string    `json:"address"`
	TotalAmount  float64   `json:"total_amount"`
	CreatedAt    time.Time `json:"created_at"`
}

type StaffStatsResponse struct {
	UserID         string             `json:"user_id"`
	PickedToday    int                `json:"picked_today"`
	PickedTotal    int                `json:"picked_total"`
	DeliveredToday int                `json:"delivered_today"`
	DeliveredTotal int                `json:"delivered_total"`
	DeliveredSum   float64            `json:"delivered_sum"`
	RecentOrders   []StaffRecentOrder `json:"recent_orders"`
}
