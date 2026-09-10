package jwt

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"strings"
	"time"

	"github.com/Iamdeny/dailyfit_holding/backend/internal/auth/domain"
)

type Claims struct {
	UserID string          `json:"sub"`
	Role   domain.UserRole `json:"role"`
	Exp    int64           `json:"exp"`
	Iat    int64           `json:"iat"`
}

type Manager struct {
	secret []byte
}

func NewManager(secret string) (*Manager, error) {
	if len(secret) < 32 {
		return nil, fmt.Errorf(
			"jwt secret must contain at least 32 characters",
		)
	}

	return &Manager{
		secret: []byte(secret),
	}, nil
}

func (m *Manager) GenerateAccessToken(
	userID string,
	role domain.UserRole,
	ttl time.Duration,
) (string, error) {
	now := time.Now()

	header := map[string]string{
		"alg": "HS256",
		"typ": "JWT",
	}

	claims := Claims{
		UserID: userID,
		Role:   role,
		Iat:    now.Unix(),
		Exp:    now.Add(ttl).Unix(),
	}

	headerJSON, err := json.Marshal(header)
	if err != nil {
		return "", err
	}

	claimsJSON, err := json.Marshal(claims)
	if err != nil {
		return "", err
	}

	headerEncoded := base64.RawURLEncoding.EncodeToString(
		headerJSON,
	)

	claimsEncoded := base64.RawURLEncoding.EncodeToString(
		claimsJSON,
	)

	message :=
		headerEncoded + "." + claimsEncoded

	signature := sign(
		[]byte(message),
		m.secret,
	)

	return message + "." + signature, nil
}

func (m *Manager) ParseAccessToken(
	token string,
) (*Claims, error) {
	parts := strings.Split(
		token,
		".",
	)

	if len(parts) != 3 {
		return nil, fmt.Errorf(
			"invalid jwt",
		)
	}

	message := parts[0] + "." + parts[1]

	expectedSignature := sign(
		[]byte(message),
		m.secret,
	)

	if !hmac.Equal(
		[]byte(expectedSignature),
		[]byte(parts[2]),
	) {
		return nil, fmt.Errorf(
			"invalid jwt signature",
		)
	}

	payload, err := base64.RawURLEncoding.DecodeString(
		parts[1],
	)
	if err != nil {
		return nil, fmt.Errorf(
			"invalid jwt payload",
		)
	}

	var claims Claims

	if err := json.Unmarshal(
		payload,
		&claims,
	); err != nil {
		return nil, fmt.Errorf(
			"invalid jwt claims",
		)
	}

	if claims.UserID == "" {
		return nil, fmt.Errorf(
			"jwt subject is empty",
		)
	}

	if !claims.Role.IsValid() {
		return nil, fmt.Errorf(
			"invalid jwt role",
		)
	}

	if time.Now().Unix() >= claims.Exp {
		return nil, fmt.Errorf(
			"jwt expired",
		)
	}

	return &claims, nil
}

func sign(
	message []byte,
	secret []byte,
) string {
	mac := hmac.New(
		sha256.New,
		secret,
	)

	_, _ = mac.Write(message)

	return base64.RawURLEncoding.EncodeToString(
		mac.Sum(nil),
	)
}
