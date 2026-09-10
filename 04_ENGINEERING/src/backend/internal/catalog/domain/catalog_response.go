package domain

type CatalogResponse struct {
	DarkStore DarkStoreInfo `json:"dark_store"`
	Products  []Product     `json:"products"`
}

type DarkStoreInfo struct {
	ID              string  `json:"id"`
	Name            string  `json:"name"`
	Address         string  `json:"address"`
	Latitude        float64 `json:"latitude"`
	Longitude       float64 `json:"longitude"`
	DistanceMeters  float64 `json:"distance_meters"`
	DeliveryRadiusM int     `json:"delivery_radius_m"`
}
