package domain

type DarkStore struct {
	ID              string  `json:"id"`
	Name            string  `json:"name"`
	Address         string  `json:"address"`
	Latitude        float64 `json:"latitude"`
	Longitude       float64 `json:"longitude"`
	DistanceMeters  float64 `json:"distance_meters"`
	DeliveryRadiusM int     `json:"delivery_radius_m"`
}
