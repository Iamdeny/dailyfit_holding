package service

import (
	"context"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/domain"
)

type Repository interface {
	FindNearest(ctx context.Context, latitude, longitude float64) (*domain.DarkStore, error)
	FindNearestAny(ctx context.Context, latitude, longitude float64) (*domain.DarkStore, error)
	ListAll(ctx context.Context) ([]*domain.DarkStore, error)
	Create(ctx context.Context, req domain.CreateDarkStoreRequest) (*domain.DarkStore, error)
	Update(ctx context.Context, id string, req domain.UpdateDarkStoreRequest) (*domain.DarkStore, error)
	SetBusyMode(ctx context.Context, id string, req domain.SetBusyModeRequest) error
}


type DarkStoreService struct {
	repository Repository
}

func NewService(repository Repository) *DarkStoreService {
	return &DarkStoreService{repository: repository}
}

func (s *DarkStoreService) FindNearest(ctx context.Context, latitude, longitude float64) (*domain.DarkStore, error) {
	return s.repository.FindNearest(ctx, latitude, longitude)
}

func (s *DarkStoreService) FindNearestAny(ctx context.Context, latitude, longitude float64) (*domain.DarkStore, error) {
	return s.repository.FindNearestAny(ctx, latitude, longitude)
}

func (s *DarkStoreService) ListAll(ctx context.Context) ([]*domain.DarkStore, error) {
	return s.repository.ListAll(ctx)
}

func (s *DarkStoreService) Create(ctx context.Context, req domain.CreateDarkStoreRequest) (*domain.DarkStore, error) {
	return s.repository.Create(ctx, req)
}

func (s *DarkStoreService) Update(ctx context.Context, id string, req domain.UpdateDarkStoreRequest) (*domain.DarkStore, error) {
	return s.repository.Update(ctx, id, req)
}

func (s *DarkStoreService) SetBusyMode(ctx context.Context, id string, req domain.SetBusyModeRequest) error {
	return s.repository.SetBusyMode(ctx, id, req)
}
