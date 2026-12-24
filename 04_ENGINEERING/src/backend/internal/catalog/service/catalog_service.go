package service

import (
	"context"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/catalog/domain"
)

type Repository interface {
	GetProducts(ctx context.Context, darkStoreID string, category string) ([]domain.Product, error)
	GetAdminProducts(ctx context.Context, darkStoreID string) ([]domain.Product, error)
	SetInventory(ctx context.Context, darkStoreID string, productID string, quantity int) error
	UpdateProduct(ctx context.Context, productID string, req domain.UpdateProductRequest) error
	BulkSync(ctx context.Context, req domain.BulkSyncRequest) (int, error)
	SetProductSnooze(ctx context.Context, darkStoreID string, req domain.SnoozeProductRequest) error
}

type CatalogService struct {
	repository Repository
}

func NewCatalogService(repository Repository) *CatalogService {
	return &CatalogService{repository: repository}
}

func (s *CatalogService) GetProducts(ctx context.Context, darkStoreID string, category string) ([]domain.Product, error) {
	return s.repository.GetProducts(ctx, darkStoreID, category)
}

func (s *CatalogService) GetAdminProducts(ctx context.Context, darkStoreID string) ([]domain.Product, error) {
	return s.repository.GetAdminProducts(ctx, darkStoreID)
}

func (s *CatalogService) SetInventory(ctx context.Context, darkStoreID string, productID string, quantity int) error {
	return s.repository.SetInventory(ctx, darkStoreID, productID, quantity)
}

func (s *CatalogService) UpdateProduct(ctx context.Context, productID string, req domain.UpdateProductRequest) error {
	return s.repository.UpdateProduct(ctx, productID, req)
}

func (s *CatalogService) BulkSync(ctx context.Context, req domain.BulkSyncRequest) (int, error) {
	return s.repository.BulkSync(ctx, req)
}

func (s *CatalogService) SetProductSnooze(ctx context.Context, darkStoreID string, req domain.SnoozeProductRequest) error {
	return s.repository.SetProductSnooze(ctx, darkStoreID, req)
}
