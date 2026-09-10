package domain

type Product struct {
	ID                string  `json:"id"`
	Name              string  `json:"name"`
	Description       string  `json:"description"`
	Price             float64 `json:"price"`
	ImageURL          string  `json:"image_url"`
	Category          string  `json:"category"`
	AvailableQuantity int     `json:"available_quantity"`
	IsAvailable       bool    `json:"is_available"`
}
