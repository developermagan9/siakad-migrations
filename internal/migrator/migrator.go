package migrator

import (
	"context"
	"database/sql"
	"fmt"
	"io"
	"io/fs"
	"sort"
	"strconv"
	"time"
)

const historyTableDDL = `
CREATE TABLE IF NOT EXISTS schema_migration (
  installed_rank INT          NOT NULL AUTO_INCREMENT,
  version        INT          NOT NULL,
  description    VARCHAR(200) NOT NULL,
  script         VARCHAR(255) NOT NULL,
  checksum       CHAR(64)     NOT NULL,
  installed_by   VARCHAR(100) NOT NULL,
  installed_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  execution_ms   INT          NOT NULL,
  success        TINYINT(1)   NOT NULL,
  PRIMARY KEY (installed_rank),
  UNIQUE KEY uk_schema_migration_version (version)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;`

// AppliedMigration is a recorded entry in schema_migration.
type AppliedMigration struct {
	Version     int
	Description string
	Script      string
	Checksum    string
	InstalledBy string
	InstalledAt time.Time
	ExecutionMs int
	Success     bool
}

// MigrationStatus describes a migration entry for `info`.
type MigrationStatus struct {
	Version     int
	State       string
	Description string
	Script      string
}

// Runner executes migrate, validate, and info against MySQL.
type Runner struct {
	db          *sql.DB
	fsys        fs.FS
	dir         string
	installedBy string
	out         io.Writer
}

// NewRunner creates a Runner for the given DB and migration filesystem.
func NewRunner(db *sql.DB, fsys fs.FS, dir, installedBy string, out io.Writer) *Runner {
	if installedBy == "" {
		installedBy = "siakad_migrator"
	}
	return &Runner{
		db:          db,
		fsys:        fsys,
		dir:         dir,
		installedBy: installedBy,
		out:         out,
	}
}

// Migrate applies all pending migrations in sequential version order.
func (r *Runner) Migrate(ctx context.Context) error {
	scripts, err := LoadScripts(r.fsys, r.dir)
	if err != nil {
		return err
	}
	if err := r.ensureHistoryTable(ctx); err != nil {
		return err
	}

	applied, err := r.loadApplied(ctx)
	if err != nil {
		return err
	}

	if err := checkAppliedConsistency(scripts, applied); err != nil {
		return err
	}

	appliedByVersion := indexByVersion(applied)
	executed := 0

	for _, script := range scripts {
		if _, exists := appliedByVersion[script.Version]; exists {
			continue
		}

		stmts, err := SplitSQLStatements(script.Content)
		if err != nil {
			return fmt.Errorf("parse %s: %w", script.Filename, err)
		}

		start := time.Now()
		for idx, stmt := range stmts {
			if _, execErr := r.db.ExecContext(ctx, stmt); execErr != nil {
				elapsed := int(time.Since(start).Milliseconds())
				_ = r.recordHistory(ctx, script, elapsed, false)
				return fmt.Errorf("execute %s statement #%d: %w", script.Filename, idx+1, execErr)
			}
		}

		elapsed := int(time.Since(start).Milliseconds())
		if err := r.recordHistory(ctx, script, elapsed, true); err != nil {
			return fmt.Errorf("record migration history for %s: %w", script.Filename, err)
		}
		executed++
		fmt.Fprintf(r.out, "Applied V%d: %s (%dms)\n", script.Version, script.Description, elapsed)
	}

	current := r.currentVersion(scripts, appliedByVersion, executed > 0)
	fmt.Fprintf(r.out, "%d migrasi diterapkan, versi skema %s\n", executed, current)
	return nil
}

// Validate checks script naming/order and verifies applied history matches scripts on disk.
func (r *Runner) Validate(ctx context.Context) error {
	scripts, err := LoadScripts(r.fsys, r.dir)
	if err != nil {
		return err
	}

	exists, err := r.historyTableExists(ctx)
	if err != nil {
		return err
	}
	if !exists {
		return fmt.Errorf("tabel schema_migration belum ada (migrasi belum pernah dijalankan)")
	}

	applied, err := r.loadApplied(ctx)
	if err != nil {
		return err
	}
	if err := checkAppliedConsistency(scripts, applied); err != nil {
		return err
	}

	appliedByVersion := indexByVersion(applied)
	for _, s := range scripts {
		if _, ok := appliedByVersion[s.Version]; !ok {
			return fmt.Errorf("migrasi V%d (%s) belum diterapkan", s.Version, s.Filename)
		}
	}

	current := "-"
	if len(scripts) > 0 {
		current = strconv.Itoa(scripts[len(scripts)-1].Version)
	}
	fmt.Fprintf(r.out, "Skema valid, versi %s\n", current)
	return nil
}

// Info reports the status of every known migration script and applied database record.
func (r *Runner) Info(ctx context.Context) error {
	scripts, err := LoadScripts(r.fsys, r.dir)
	if err != nil {
		return err
	}

	var applied []AppliedMigration
	exists, err := r.historyTableExists(ctx)
	if err != nil {
		return err
	}
	if exists {
		applied, err = r.loadApplied(ctx)
		if err != nil {
			return err
		}
	}

	statuses := computeStatuses(scripts, applied)
	current := "-"
	for _, st := range statuses {
		fmt.Fprintf(r.out, "V%d\t%-8s\t%s\t(%s)\n", st.Version, st.State, st.Description, st.Script)
		if st.State == "Applied" {
			current = strconv.Itoa(st.Version)
		}
	}
	fmt.Fprintf(r.out, "Versi skema saat ini: %s\n", current)
	return nil
}

func (r *Runner) ensureHistoryTable(ctx context.Context) error {
	if _, err := r.db.ExecContext(ctx, historyTableDDL); err != nil {
		return fmt.Errorf("ensure schema_migration table: %w", err)
	}
	return nil
}

func (r *Runner) historyTableExists(ctx context.Context) (bool, error) {
	var count int
	err := r.db.QueryRowContext(ctx, `
		SELECT COUNT(*)
		  FROM information_schema.tables
		 WHERE table_schema = DATABASE()
		   AND table_name = 'schema_migration'`).Scan(&count)
	if err != nil {
		return false, fmt.Errorf("check schema_migration table: %w", err)
	}
	return count > 0, nil
}

func (r *Runner) loadApplied(ctx context.Context) ([]AppliedMigration, error) {
	rows, err := r.db.QueryContext(ctx, `
		SELECT version, description, script, checksum, installed_by, installed_at, execution_ms, success
		  FROM schema_migration
		 ORDER BY version ASC`)
	if err != nil {
		return nil, fmt.Errorf("query schema_migration: %w", err)
	}
	defer rows.Close()

	var result []AppliedMigration
	for rows.Next() {
		var m AppliedMigration
		if err := rows.Scan(&m.Version, &m.Description, &m.Script, &m.Checksum, &m.InstalledBy, &m.InstalledAt, &m.ExecutionMs, &m.Success); err != nil {
			return nil, fmt.Errorf("scan schema_migration: %w", err)
		}
		result = append(result, m)
	}
	return result, rows.Err()
}

func (r *Runner) recordHistory(ctx context.Context, script Script, executionMs int, success bool) error {
	successInt := 0
	if success {
		successInt = 1
	}
	_, err := r.db.ExecContext(ctx, `
		INSERT INTO schema_migration (version, description, script, checksum, installed_by, execution_ms, success)
		VALUES (?, ?, ?, ?, ?, ?, ?)`,
		script.Version, script.Description, script.Filename, script.Checksum, r.installedBy, executionMs, successInt)
	return err
}

func (r *Runner) currentVersion(scripts []Script, appliedBefore map[int]AppliedMigration, migratedAny bool) string {
	if migratedAny && len(scripts) > 0 {
		return strconv.Itoa(scripts[len(scripts)-1].Version)
	}
	maxVersion := 0
	for v, a := range appliedBefore {
		if a.Success && v > maxVersion {
			maxVersion = v
		}
	}
	if maxVersion == 0 {
		return "-"
	}
	return strconv.Itoa(maxVersion)
}

func indexByVersion(applied []AppliedMigration) map[int]AppliedMigration {
	m := make(map[int]AppliedMigration, len(applied))
	for _, a := range applied {
		m[a.Version] = a
	}
	return m
}

func checkAppliedConsistency(scripts []Script, applied []AppliedMigration) error {
	scriptByVersion := make(map[int]Script, len(scripts))
	for _, s := range scripts {
		scriptByVersion[s.Version] = s
	}

	for _, a := range applied {
		if !a.Success {
			return fmt.Errorf("migrasi V%d (%s) berstatus gagal di database; perbaiki manual sebelum lanjut", a.Version, a.Script)
		}
		s, ok := scriptByVersion[a.Version]
		if !ok {
			return fmt.Errorf("skrip migrasi V%d (%s) hilang dari disk tetapi tercatat di database", a.Version, a.Script)
		}
		if s.Checksum != a.Checksum {
			return fmt.Errorf("checksum mismatch pada V%d (%s): file diubah setelah diterapkan", a.Version, a.Script)
		}
	}
	return nil
}

func computeStatuses(scripts []Script, applied []AppliedMigration) []MigrationStatus {
	appliedByVersion := indexByVersion(applied)
	scriptByVersion := make(map[int]Script, len(scripts))
	versionsSet := make(map[int]struct{})

	for _, s := range scripts {
		scriptByVersion[s.Version] = s
		versionsSet[s.Version] = struct{}{}
	}
	for _, a := range applied {
		versionsSet[a.Version] = struct{}{}
	}

	versions := make([]int, 0, len(versionsSet))
	for v := range versionsSet {
		versions = append(versions, v)
	}
	sort.Ints(versions)

	out := make([]MigrationStatus, 0, len(versions))
	for _, v := range versions {
		s, hasScript := scriptByVersion[v]
		a, hasApplied := appliedByVersion[v]
		switch {
		case hasApplied && !a.Success:
			out = append(out, MigrationStatus{Version: v, State: "Failed", Description: a.Description, Script: a.Script})
		case hasApplied && !hasScript:
			out = append(out, MigrationStatus{Version: v, State: "Missing", Description: a.Description, Script: a.Script})
		case hasApplied && hasScript && a.Checksum != s.Checksum:
			out = append(out, MigrationStatus{Version: v, State: "Drift", Description: s.Description, Script: s.Filename})
		case hasApplied:
			out = append(out, MigrationStatus{Version: v, State: "Applied", Description: s.Description, Script: s.Filename})
		default:
			out = append(out, MigrationStatus{Version: v, State: "Pending", Description: s.Description, Script: s.Filename})
		}
	}
	return out
}
