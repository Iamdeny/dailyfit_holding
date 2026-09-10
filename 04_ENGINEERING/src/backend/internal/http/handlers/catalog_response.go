package handlers

import (
	catalogdomain "github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/domain"
	darkstoredomain "github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/domain"
)

type CatalogResponse struct {
	DarkStore *darkstoredomain.DarkStore `json:"dark_store"`
	Products  []catalogdomain.Product    `json:"products"`
}
