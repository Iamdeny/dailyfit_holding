package handlers

import (
	"encoding/json"
	"net/http"
	"strings"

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
	Phone string `json:"phone"`
}

type DevLoginResponse struct {
	AccessToken string `json:"access_token"`
	User        any    `json:"user"`
}

func (h *AuthHandler) DevLogin(
	w http.ResponseWriter,
	r *http.Request,
) {
	var request DevLoginRequest

	if err := json.NewDecoder(
		r.Body,
	).Decode(&request); err != nil {
		http.Error(
			w,
			"invalid request body",
			http.StatusBadRequest,
		)
		return
	}

	request.Phone = strings.TrimSpace(
		request.Phone,
	)

	if request.Phone == "" {
		http.Error(
			w,
			"phone is required",
			http.StatusBadRequest,
		)
		return
	}

	token, user, err := h.service.DevLogin(
		r.Context(),
		request.Phone,
	)
	if err != nil {
		message := err.Error()

		if strings.Contains(
			message,
			"user not found",
		) {
			http.Error(
				w,
				message,
				http.StatusNotFound,
			)
			return
		}

		if strings.Contains(
			message,
			"user is inactive",
		) {
			http.Error(
				w,
				message,
				http.StatusForbidden,
			)
			return
		}

		http.Error(
			w,
			"dev login failed",
			http.StatusInternalServerError,
		)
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
