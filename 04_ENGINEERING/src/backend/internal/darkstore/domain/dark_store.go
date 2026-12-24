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
	IsBusy                bool    `json:"is_busy"`
	BusyExtraMinutes      int     `json:"busy_extra_minutes"`
	BusyUntil             *string `json:"busy_until,omitempty"`
}

type SetBusyModeRequest struct {
	ExtraMinutes  int `json:"extra_minutes"`  // 0 — выключить, 15 / 25 / 35 — добавить минут
	DurationHours int `json:"duration_hours"` // на сколько часов включить (1, 2, 4)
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
