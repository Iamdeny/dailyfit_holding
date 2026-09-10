package service

import (
	"context"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/domain"
)

type Repository interface {
	GetProducts(
		ctx context.Context,
		darkStoreID string,
		category string,
	) ([]domain.Product, error)
}

type CatalogService struct {
	repository Repository
}

func NewCatalogService(repository Repository) *CatalogService {
	return &CatalogService{
		repository: repository,
	}
}

func (s *CatalogService) GetProducts(
	ctx context.Context,
	darkStoreID string,
	category string,
) ([]domain.Product, error) {
	return s.repository.GetProducts(ctx, darkStoreID, category)
}
