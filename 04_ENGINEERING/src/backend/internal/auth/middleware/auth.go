package middleware

import (
	"context"
	"net/http"
	"strings"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/domain"
	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/jwt"
)

type contextKey string

const (
	userIDKey contextKey = "auth.user_id"
	roleKey   contextKey = "auth.role"
)

func RequireAuth(
	jwtManager *jwt.Manager,
) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(
			func(
				w http.ResponseWriter,
				r *http.Request,
			) {
				header :=
					r.Header.Get("Authorization")

				if header == "" {
					http.Error(
						w,
						"authorization required",
						http.StatusUnauthorized,
					)
					return
				}

				parts := strings.SplitN(
					header,
					" ",
					2,
				)

				if len(parts) != 2 ||
					parts[0] != "Bearer" {
					http.Error(
						w,
						"invalid authorization header",
						http.StatusUnauthorized,
					)
					return
				}

				claims, err :=
					jwtManager.ParseAccessToken(
						parts[1],
					)
				if err != nil {
					http.Error(
						w,
						"invalid or expired token",
						http.StatusUnauthorized,
					)
					return
				}

				ctx := context.WithValue(
					r.Context(),
					userIDKey,
					claims.UserID,
				)

				ctx = context.WithValue(
					ctx,
					roleKey,
					claims.Role,
				)

				next.ServeHTTP(
					w,
					r.WithContext(ctx),
				)
			},
		)
	}
}

func UserID(
	ctx context.Context,
) (string, bool) {
	value := ctx.Value(userIDKey)

	userID, ok := value.(string)

	return userID, ok
}

func Role(
	ctx context.Context,
) (domain.UserRole, bool) {
	value := ctx.Value(roleKey)

	role, ok := value.(domain.UserRole)

	return role, ok
}
