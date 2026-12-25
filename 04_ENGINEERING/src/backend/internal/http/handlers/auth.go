package handlers

import (
	"encoding/json"
	"net/http"
	"strings"

	authdomain "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/domain"
	authmiddleware "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/middleware"
	authservice "github.com/Iamdeny/dailyfit_holding/backend/internal/auth/service"
)

type AuthHandler struct {
	service *authservice.AuthService
}

func NewAuthHandler(
	service *authservice.AuthService,
) *AuthHandler {
	return &AuthHandler{
		service: service,
	}
}

type DevLoginRequest struct {
	Phone       string `json:"phone"`
	Name        string `json:"name"`
	DesiredRole string `json:"desired_role"`
}

type DevLoginResponse struct {
	AccessToken string `json:"access_token"`
	User        any    `json:"user"`
}

func normalizePhone(raw string) string {
	var b strings.Builder
	for _, r := range raw {
		if r >= '0' && r <= '9' {
			b.WriteRune(r)
		}
	}
	digits := b.String()
	if digits == "" {
		return ""
	}
	if strings.HasPrefix(digits, "8") && len(digits) == 11 {
		digits = "7" + digits[1:]
	} else if !strings.HasPrefix(digits, "7") && len(digits) == 10 {
		digits = "7" + digits
	}
	return digits
}

func (h *AuthHandler) DevLogin(
	w http.ResponseWriter,
	r *http.Request,
) {
	var request DevLoginRequest

	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		http.Error(w, "invalid request body", http.StatusBadRequest)
		return
	}

	request.Phone = normalizePhone(request.Phone)

	if request.Phone == "" {
		http.Error(w, "phone is required", http.StatusBadRequest)
		return
	}

	token, user, err := h.service.DevLogin(
		r.Context(),
		request.Phone,
	)
	if err != nil {
		message := err.Error()

		if strings.Contains(message, "user not found") {
			http.Error(w, message, http.StatusNotFound)
			return
		}

		if strings.Contains(message, "user is inactive") {
			http.Error(w, message, http.StatusForbidden)
			return
		}

		http.Error(w, "dev login failed", http.StatusInternalServerError)
		return
	}

	writeJSON(
		w,
		http.StatusOK,
		DevLoginResponse{
			AccessToken: token,
			User:        user,
		},
	)
}

func (h *AuthHandler) DevRegister(
	w http.ResponseWriter,
	r *http.Request,
) {
	var request DevLoginRequest

	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		http.Error(w, "invalid request body", http.StatusBadRequest)
		return
	}

	request.Phone = normalizePhone(request.Phone)

	if request.Phone == "" {
		http.Error(w, "phone is required", http.StatusBadRequest)
		return
	}

	token, user, err := h.service.DevRegister(
		r.Context(),
		request.Phone,
		strings.TrimSpace(request.Name),
		strings.TrimSpace(request.DesiredRole),
	)
	if err != nil {
		if strings.Contains(err.Error(), "user already exists") {
			http.Error(
				w,
				"Пользователь с таким номером уже зарегистрирован",
				http.StatusConflict,
			)
			return
		}

		http.Error(w, "dev register failed", http.StatusInternalServerError)
		return
	}

	writeJSON(
		w,
		http.StatusCreated,
		DevLoginResponse{
			AccessToken: token,
			User:        user,
		},
	)
}
func (h *AuthHandler) ListAdminUsers(w http.ResponseWriter, r *http.Request) {
	role, ok := authmiddleware.Role(r.Context())
	if !ok || role.String() != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return
	}

	users, err := h.service.ListUsers(r.Context())
	if err != nil {
		writeError(w, http.StatusInternalServerError, "failed to load users")
		return
	}
	writeJSON(w, http.StatusOK, users)
}

func (h *AuthHandler) UpsertAdminUser(w http.ResponseWriter, r *http.Request) {
	role, ok := authmiddleware.Role(r.Context())
	if !ok || role.String() != "admin" {
		writeError(w, http.StatusForbidden, "admin role required")
		return
	}

	var req authdomain.UpsertStaffRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	req.Phone = normalizePhone(req.Phone)
	req.Name = strings.TrimSpace(req.Name)
	if req.Phone == "" || !req.Role.IsValid() {
		writeError(w, http.StatusBadRequest, "valid phone and role are required")
		return
	}

	user, err := h.service.UpsertStaff(r.Context(), req)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "failed to save user: "+err.Error())
		return
	}
	writeJSON(w, http.StatusOK, user)
}
