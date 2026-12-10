package config

import (
	"fmt"
	"net/url"
	"os"
	"strings"
)

// Config holds database connection settings for the migration runner.
type Config struct {
	Host     string
	Port     string
	DBName   string
	User     string
	Password string
	RawDSN   string
}

// LoadFromEnv reads migrator connection settings from environment variables.
// It accepts DB_URL in either jdbc:mysql://host:port/db or Go DSN format, as well as
// discrete DB_HOST/DB_PORT/DB_NAME variables.
func LoadFromEnv() (Config, error) {
	cfg := Config{
		Host:     envOr("DB_HOST", "localhost"),
		Port:     envOr("DB_PORT", "3316"),
		DBName:   envOr("DB_NAME", "siakad"),
		User:     envOr("MIGRATOR_DB_USER", "siakad_migrator"),
		Password: envOr("MIGRATOR_DB_PASSWORD", "migrator_dev"),
	}

	if dsn := strings.TrimSpace(os.Getenv("MIGRATOR_DSN")); dsn != "" {
		cfg.RawDSN = dsn
		return cfg, nil
	}

	if rawURL := strings.TrimSpace(os.Getenv("DB_URL")); rawURL != "" {
		if err := applyDBURL(&cfg, rawURL); err != nil {
			return Config{}, err
		}
	}

	return cfg, nil
}

// DSN builds a go-sql-driver/mysql DSN with UTC time handling and parseTime enabled.
func (c Config) DSN() string {
	if c.RawDSN != "" {
		return c.RawDSN
	}
	return fmt.Sprintf(
		"%s:%s@tcp(%s:%s)/%s?parseTime=true&loc=UTC&charset=utf8mb4&collation=utf8mb4_0900_ai_ci&time_zone=%%27%%2B00%%3A00%%27",
		c.User, c.Password, c.Host, c.Port, c.DBName,
	)
}

func applyDBURL(cfg *Config, raw string) error {
	trimmed := strings.TrimPrefix(raw, "jdbc:")
	if !strings.HasPrefix(trimmed, "mysql://") {
		cfg.RawDSN = raw
		return nil
	}
	u, err := url.Parse(trimmed)
	if err != nil {
		return fmt.Errorf("invalid DB_URL %q: %w", raw, err)
	}
	if host := u.Hostname(); host != "" {
		cfg.Host = host
	}
	if port := u.Port(); port != "" {
		cfg.Port = port
	}
	if dbName := strings.TrimPrefix(u.Path, "/"); dbName != "" {
		cfg.DBName = dbName
	}
	return nil
}

func envOr(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}
