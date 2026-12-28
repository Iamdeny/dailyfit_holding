package config

import (
	"log"
	"os"

	"github.com/joho/godotenv"
)

type Config struct {
	HTTPPort         string
	DatabaseURL      string
	Environment      string
	JWTSecret        string
	PaymentMode      string // "mock" или "tbank"
	TBankTerminalKey string
	TBankPassword    string
	PublicBaseURL    string // Например: https://dailyfood-mirny.ru
	TBankTaxation 	 string
}

func Load() Config {
	_ = godotenv.Load()

	cfg := Config{
		HTTPPort: getEnv("HTTP_PORT", "8080"),
		DatabaseURL: getEnv(
			"DATABASE_URL",
			"postgres://dailyfood:dailyfood@localhost:5432/dailyfood",
		),
		Environment: getEnv(
			"APP_ENV",
			"development",
		),
		JWTSecret: getEnv(
			"JWT_SECRET",
			"",
		),
		PaymentMode:      getEnv("PAYMENT_MODE", "mock"),
		TBankTerminalKey: getEnv("TBANK_TERMINAL_KEY", ""),
		TBankPassword:    getEnv("TBANK_PASSWORD", ""),
		PublicBaseURL:    getEnv("PUBLIC_BASE_URL", "http://localhost:8080"),
		TBankTaxation:	  getEnv("TBANK_TAXATION", "usn_income"),
	}

	if cfg.JWTSecret == "" {
		log.Fatal("JWT_SECRET is required")
	}

	return cfg
}

func getEnv(
	key string,
	fallback string,
) string {
	value := os.Getenv(key)

	if value == "" {
		return fallback
	}

	return value
}
