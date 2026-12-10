package db

import "embed"

// MigrationFS embeds all versioned SQL migration scripts for standalone runner binaries.
//
//go:embed migration/*.sql
var MigrationFS embed.FS
