package domain

type Product struct {
	ID                string  `json:"id"`
	ExternalID        string  `json:"external_id,omitempty"`
	Barcode           string  `json:"barcode,omitempty"`
	Name              string  `json:"name"`
	Description       string  `json:"description"`
	Price             float64 `json:"price"`
	ImageURL          string  `json:"image_url"`
	Category          string  `json:"category"`
	AvailableQuantity int     `json:"available_quantity"`
	ReservedQuantity  int     `json:"reserved_quantity"`
	IsAvailable       bool    `json:"is_available"`
	IsActive          bool    `json:"is_active"`
	SnoozedUntil      *string `json:"snoozed_until,omitempty"`
}

type UpdateProductRequest struct {
	ExternalID  string  `json:"external_id"`
	Barcode     string  `json:"barcode"`
	Name        string  `json:"name"`
	Description string  `json:"description"`
	Category    string  `json:"category"`
	Price       float64 `json:"price"`
	ImageURL    string  `json:"image_url"`
	IsActive    bool    `json:"is_active"`
}

type BulkSyncItem struct {
	ExternalID  string  `json:"external_id"`
	Barcode     string  `json:"barcode"`
	Name        string  `json:"name"`
	Description string  `json:"description"`
	Category    string  `json:"category"`
	Price       float64 `json:"price"`
	ImageURL    string  `json:"image_url"`
	Quantity    *int    `json:"quantity,omitempty"`
}

type BulkSyncRequest struct {
	DarkStoreID string         `json:"dark_store_id"`
	Items       []BulkSyncItem `json:"items"`
}

type UpdateInventoryRequest struct {
	ProductID string `json:"product_id"`
	Quantity  int    `json:"quantity"`
}

type SnoozeProductRequest struct {
	ProductID     string `json:"product_id"`
	DurationHours int    `json:"duration_hours"` // 1, 2, 12 (до утра), 0 — снять с паузы
	UntilEndOfDay bool   `json:"until_end_of_day"`
}
