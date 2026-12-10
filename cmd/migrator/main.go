package main

import (
	"context"
	"database/sql"
	"fmt"
	"os"
	"time"

	_ "github.com/go-sql-driver/mysql"

	embeddeddb "github.com/example/siakad-migrations/db"
	"github.com/example/siakad-migrations/internal/config"
	"github.com/example/siakad-migrations/internal/migrator"
)

const (
	exitOK     = 0
	exitFailed = 1
	exitUsage  = 2
)

func main() {
	os.Exit(run(os.Args[1:]))
}

func run(args []string) int {
	if len(args) != 1 {
		fmt.Fprintln(os.Stderr, "Pemakaian: siakad-migrations <migrate | validate | info>")
		return exitUsage
	}

	cmd := args[0]
	switch cmd {
	case "migrate", "validate", "info":
	default:
		fmt.Fprintf(os.Stderr, "Perintah tidak dikenal %q. Pemakaian: migrate | validate | info\n", cmd)
		return exitUsage
	}

	cfg, err := config.LoadFromEnv()
	if err != nil {
		fmt.Fprintf(os.Stderr, "Konfigurasi gagal: %v\n", err)
		return exitFailed
	}

	db, err := sql.Open("mysql", cfg.DSN())
	if err != nil {
		fmt.Fprintf(os.Stderr, "Koneksi DB gagal: %v\n", err)
		return exitFailed
	}
	defer db.Close()

	db.SetMaxOpenConns(2)
	db.SetMaxIdleConns(2)
	db.SetConnMaxLifetime(5 * time.Minute)

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
	defer cancel()

	if err := db.PingContext(ctx); err != nil {
		fmt.Fprintf(os.Stderr, "Ping MySQL gagal: %v\n", err)
		return exitFailed
	}

	runner := migrator.NewRunner(db, embeddeddb.MigrationFS, "migration", cfg.User, os.Stdout)

	switch cmd {
	case "migrate":
		err = runner.Migrate(ctx)
	case "validate":
		err = runner.Validate(ctx)
	case "info":
		err = runner.Info(ctx)
	}

	if err != nil {
		fmt.Fprintf(os.Stderr, "Perintah %s gagal: %v\n", cmd, err)
		return exitFailed
	}
	return exitOK
}
