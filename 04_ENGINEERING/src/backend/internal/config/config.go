package config

import (
	"log"
	"os"

	"github.com/joho/godotenv"
)

type Config struct {
	HTTPPort    string
	DatabaseURL string
	Environment string
	JWTSecret   string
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
