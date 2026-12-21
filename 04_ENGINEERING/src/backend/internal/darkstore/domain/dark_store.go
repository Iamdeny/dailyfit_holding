package domain

type DarkStore struct {
	ID                    string  `json:"id"`
	Name                  string  `json:"name"`
	Address               string  `json:"address"`
	Latitude              float64 `json:"latitude"`
	Longitude             float64 `json:"longitude"`
	DistanceMeters        float64 `json:"distance_meters,omitempty"`
	DeliveryRadiusM       int     `json:"delivery_radius_m"`
	IsActive              bool    `json:"is_active"`
	OpenTime              string  `json:"open_time"`
	CloseTime             string  `json:"close_time"`
	FreeDeliveryThreshold float64 `json:"free_delivery_threshold" db:"free_delivery_threshold"`
}

type CreateDarkStoreRequest struct {
	Name                  string  `json:"name"`
	Address               string  `json:"address"`
	Latitude              float64 `json:"latitude"`
	Longitude             float64 `json:"longitude"`
	DeliveryRadiusM       int     `json:"delivery_radius_m"`
	IsActive              *bool   `json:"is_active,omitempty"`
	OpenTime              string  `json:"open_time"`
	CloseTime             string  `json:"close_time"`
	FreeDeliveryThreshold float64 `json:"free_delivery_threshold"`
}

type UpdateDarkStoreRequest struct {
	Name                  string  `json:"name"`
	Address               string  `json:"address"`
	Latitude              float64 `json:"latitude"`
	Longitude             float64 `json:"longitude"`
	DeliveryRadiusM       int     `json:"delivery_radius_m"`
	IsActive              bool    `json:"is_active"`
	OpenTime              string  `json:"open_time"`
	CloseTime             string  `json:"close_time"`
	FreeDeliveryThreshold float64 `json:"free_delivery_threshold"`
}
