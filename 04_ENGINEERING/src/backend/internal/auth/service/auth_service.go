package service

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"math/big"
	"net/http"
	"net/url"
	"os"
	"strings"
	"time"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/domain"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/jwt"
)

type Repository interface {
	GetByPhone(ctx context.Context, phone string) (*domain.User, error)
	CreateCustomer(ctx context.Context, phone string, name string) (*domain.User, error)
	ListUsers(ctx context.Context) ([]*domain.User, error)
	UpsertStaff(ctx context.Context, req domain.UpsertStaffRequest) (*domain.User, error)
	SaveOTP(ctx context.Context, phone string, codeHash string, ttl time.Duration) error
	VerifyAndConsumeOTP(ctx context.Context, phone string, codeHash string) (bool, error)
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

func hashOTP(phone, code string) string {
	sum := sha256.Sum256([]byte(phone + ":" + code))
	return hex.EncodeToString(sum[:])
}

func generate4DigitCode() (string, error) {
	n, err := rand.Int(rand.Reader, big.NewInt(9000))
	if err != nil {
		return "", err
	}
	return fmt.Sprintf("%04d", 1000+n.Int64()), nil
}

// RequestOTP генерирует 4-значный код и отправляет его через SMS.RU (звонок-сброс / SMS) или логирует в dev-режиме.
func (s *AuthService) RequestOTP(ctx context.Context, phone string) (devCode string, channel string, err error) {
	if phone == "" {
		return "", "", fmt.Errorf("phone is required")
	}

	provider := strings.ToLower(strings.TrimSpace(os.Getenv("OTP_PROVIDER")))
	if provider == "" {
		provider = "dev"
	}

	code, err := generate4DigitCode()
	if err != nil {
		return "", "", err
	}

	switch provider {
	case "smsru_call":
		apiID := strings.TrimSpace(os.Getenv("SMSRU_API_ID"))
		if apiID == "" {
			return "", "", fmt.Errorf("SMSRU_API_ID is not configured")
		}
		resp, err := http.Get("https://sms.ru" + url.QueryEscape(phone) + "&ip=-1&api_id=" + url.QueryEscape(apiID))
		if err != nil {
			return "", "", fmt.Errorf("sms.ru call error: %w", err)
		}
		defer resp.Body.Close()
		body, _ := io.ReadAll(resp.Body)
		var parsed struct {
			Status     string `json:"status"`
			Code       string `json:"code"`
			StatusText string `json:"status_text"`
		}
		if err := json.Unmarshal(body, &parsed); err != nil || parsed.Status != "OK" || parsed.Code == "" {
			return "", "", fmt.Errorf("sms.ru call failed: %s", parsed.StatusText)
		}
		code = parsed.Code
		channel = "call"

	case "smsru":
		apiID := strings.TrimSpace(os.Getenv("SMSRU_API_ID"))
		if apiID == "" {
			return "", "", fmt.Errorf("SMSRU_API_ID is not configured")
		}
		msg := fmt.Sprintf("Код входа в Северокат: %s", code)
		resp, err := http.Get("https://sms.ru" + url.QueryEscape(apiID) + "&to=" + url.QueryEscape(phone) + "&msg=" + url.QueryEscape(msg) + "&json=1")
		if err != nil {
			return "", "", fmt.Errorf("sms.ru send error: %w", err)
		}
		defer resp.Body.Close()
		channel = "sms"

	default:
		// Режим разработки или временного тестирования
		fmt.Printf("[OTP DEV] phone=%s code=%s\n", phone, code)
		channel = "dev"
		devCode = code
	}

	if err := s.repository.SaveOTP(ctx, phone, hashOTP(phone, code), 5*time.Minute); err != nil {
		return "", "", err
	}

	return devCode, channel, nil
}

// VerifyOTP проверяет код и выполняет вход (или авторегистрацию покупателя / заявку сотрудника).
func (s *AuthService) VerifyOTP(
	ctx context.Context,
	phone string,
	code string,
	name string,
	desiredRole string,
) (string, *domain.User, bool, error) {
	if phone == "" || strings.TrimSpace(code) == "" {
		return "", nil, false, fmt.Errorf("phone and code are required")
	}

	ok, err := s.repository.VerifyAndConsumeOTP(ctx, phone, hashOTP(phone, strings.TrimSpace(code)))
	if err != nil {
		return "", nil, false, err
	}
	if !ok {
		return "", nil, false, fmt.Errorf("invalid code")
	}

	user, err := s.repository.GetByPhone(ctx, phone)
	if err != nil {
		return "", nil, false, err
	}

	// Заявка на регистрацию курьера или сборщика
	if desiredRole == "courier" || desiredRole == "picker" {
		if user != nil && user.Role != domain.UserRoleCustomer {
			if !user.IsActive {
				return "", user, false, fmt.Errorf("user is inactive")
			}
			token, err := s.jwtManager.GenerateAccessToken(user.ID, user.Role, 24*time.Hour)
			return token, user, false, err
		}
		finalName := name
		if finalName == "" && user != nil {
			finalName = user.Name
		}
		staff, err := s.repository.UpsertStaff(ctx, domain.UpsertStaffRequest{
			Phone:    phone,
			Name:     finalName,
			Role:     domain.UserRole(desiredRole),
			IsActive: false,
		})
		return "", staff, true, err
	}

	isNew := false
	if user == nil {
		user, err = s.repository.CreateCustomer(ctx, phone, name)
		if err != nil {
			return "", nil, false, err
		}
		isNew = true
	}

	if !user.IsActive {
		return "", user, false, fmt.Errorf("user is inactive")
	}

	token, err := s.jwtManager.GenerateAccessToken(user.ID, user.Role, 24*time.Hour)
	if err != nil {
		return "", nil, false, err
	}
	return token, user, isNew, nil
}
