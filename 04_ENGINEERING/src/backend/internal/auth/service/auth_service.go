package service

import (
	"context"
	"fmt"
	"time"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/domain"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/jwt"
)

type Repository interface {
	GetByPhone(ctx context.Context, phone string) (*domain.User, error)
	CreateCustomer(ctx context.Context, phone string, name string) (*domain.User, error)
	ListUsers(ctx context.Context) ([]*domain.User, error)
	UpsertStaff(ctx context.Context, req domain.UpsertStaffRequest) (*domain.User, error)
}

type AuthService struct {
	repository Repository
	jwtManager *jwt.Manager
}

type DevRegisterRequest struct {
	Phone       string `json:"phone"`
	Name        string `json:"name"`
	DesiredRole string `json:"desired_role"`
}

func NewAuthService(
	repository Repository,
	jwtManager *jwt.Manager,
) *AuthService {
	return &AuthService{
		repository: repository,
		jwtManager: jwtManager,
	}
}

func (s *AuthService) DevLogin(
	ctx context.Context,
	phone string,
) (string, *domain.User, error) {
	if phone == "" {
		return "", nil, fmt.Errorf("phone is required")
	}

	user, err := s.repository.GetByPhone(ctx, phone)
	if err != nil {
		return "", nil, err
	}

	if user == nil {
		return "", nil, fmt.Errorf("user not found")
	}

	if !user.IsActive {
		return "", nil, fmt.Errorf("user is inactive")
	}

	token, err := s.jwtManager.GenerateAccessToken(
		user.ID,
		user.Role,
		24*time.Hour,
	)
	if err != nil {
		return "", nil, err
	}

	return token, user, nil
}

func (s *AuthService) DevRegister(
	ctx context.Context,
	phone string,
	name string,
	desiredRole string,
) (string, *domain.User, error) {
	if phone == "" {
		return "", nil, fmt.Errorf("phone is required")
	}

	existing, err := s.repository.GetByPhone(ctx, phone)
	if err != nil {
		return "", nil, err
	}

	if desiredRole == "courier" || desiredRole == "picker" {
		if existing != nil && existing.Role != domain.UserRoleCustomer {
			return "", nil, fmt.Errorf("user already exists")
		}
		finalName := name
		if finalName == "" && existing != nil {
			finalName = existing.Name
		}
		user, err := s.repository.UpsertStaff(ctx, domain.UpsertStaffRequest{
			Phone:    phone,
			Name:     finalName,
			Role:     domain.UserRole(desiredRole),
			IsActive: false,
		})
		if err != nil {
			return "", nil, err
		}
		return "", user, nil
	}

	if existing != nil {
		return "", nil, fmt.Errorf("user already exists")
	}

	user, err := s.repository.CreateCustomer(ctx, phone, name)
	if err != nil {
		return "", nil, err
	}

	token, err := s.jwtManager.GenerateAccessToken(
		user.ID,
		user.Role,
		24*time.Hour,
	)
	if err != nil {
		return "", nil, err
	}

	return token, user, nil
}

func (s *AuthService) ListUsers(ctx context.Context) ([]*domain.User, error) {
	return s.repository.ListUsers(ctx)
}

func (s *AuthService) UpsertStaff(ctx context.Context, req domain.UpsertStaffRequest) (*domain.User, error) {
	if req.Phone == "" {
		return nil, fmt.Errorf("phone is required")
	}
	if !req.Role.IsValid() {
		return nil, fmt.Errorf("invalid role")
	}
	return s.repository.UpsertStaff(ctx, req)
}
