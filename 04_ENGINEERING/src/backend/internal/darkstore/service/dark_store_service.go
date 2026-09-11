package service

import (
	"context"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/darkstore/domain"
)

type Repository interface {
	FindNearest(
		ctx context.Context,
		latitude float64,
		longitude float64,
	) (*domain.DarkStore, error)
}

type DarkStoreService struct {
	repository Repository
}

func NewService(repository Repository) *DarkStoreService {
	return &DarkStoreService{
		repository: repository,
	}
}

func (s *DarkStoreService) FindNearest(
	ctx context.Context,
	latitude float64,
	longitude float64,
) (*domain.DarkStore, error) {
	return s.repository.FindNearest(
		ctx,
		latitude,
		longitude,
	)
}
