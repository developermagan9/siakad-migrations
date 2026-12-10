package migrator

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"testing/fstest"
)

func TestScriptsAreNamedAndVersionedSequentially(t *testing.T) {
	scriptsDir := filepath.Join("..", "..", "db", "migration")
	scripts, err := LoadScripts(os.DirFS(scriptsDir), ".")
	if err != nil {
		t.Fatalf("expected valid sequential scripts in db/migration, got error: %v", err)
	}
	if len(scripts) < 4 {
		t.Fatalf("expected at least 4 migration scripts, got %d", len(scripts))
	}
	for _, s := range scripts {
		stmts, parseErr := SplitSQLStatements(s.Content)
		if parseErr != nil {
			t.Fatalf("failed to parse %s: %v", s.Filename, parseErr)
		}
		if len(stmts) == 0 {
			t.Fatalf("expected at least 1 SQL statement in %s", s.Filename)
		}
	}
}

func TestLoadScriptsRejectsGapsAndBadNames(t *testing.T) {
	badNameFS := fstest.MapFS{
		"migration/01_init.sql": {Data: []byte("SELECT 1;")},
	}
	if _, err := LoadScripts(badNameFS, "migration"); err == nil {
		t.Fatal("expected error for invalid filename")
	}

	gapFS := fstest.MapFS{
		"migration/V1__first.sql": {Data: []byte("SELECT 1;")},
		"migration/V3__third.sql": {Data: []byte("SELECT 1;")},
	}
	if _, err := LoadScripts(gapFS, "migration"); err == nil {
		t.Fatal("expected error for version gap V1 -> V3")
	}
}

func TestSplitSQLStatementsHandlesDelimiterForV3Triggers(t *testing.T) {
	raw, err := os.ReadFile(filepath.Join("..", "..", "db", "migration", "V3__audit_log.sql"))
	if err != nil {
		t.Fatalf("read V3__audit_log.sql: %v", err)
	}

	stmts, err := SplitSQLStatements(string(raw))
	if err != nil {
		t.Fatalf("SplitSQLStatements error: %v", err)
	}
	if len(stmts) != 3 {
		t.Fatalf("expected 3 statements (CREATE TABLE + 2 triggers), got %d: %#v", len(stmts), stmts)
	}
	if !strings.Contains(stmts[1], "trg_audit_log_no_update") || !strings.Contains(stmts[1], "END") {
		t.Fatalf("unexpected trigger #1 statement: %s", stmts[1])
	}
	if !strings.Contains(stmts[2], "trg_audit_log_no_delete") || !strings.Contains(stmts[2], "END") {
		t.Fatalf("unexpected trigger #2 statement: %s", stmts[2])
	}
}

func TestCheckAppliedConsistencyAndComputeStatuses(t *testing.T) {
	scripts := []Script{
		{Version: 1, Description: "init", Filename: "V1__init.sql", Checksum: "aaa"},
		{Version: 2, Description: "users", Filename: "V2__users.sql", Checksum: "bbb"},
	}
	applied := []AppliedMigration{
		{Version: 1, Description: "init", Script: "V1__init.sql", Checksum: "aaa", Success: true},
	}

	if err := checkAppliedConsistency(scripts, applied); err != nil {
		t.Fatalf("unexpected consistency error: %v", err)
	}

	statuses := computeStatuses(scripts, applied)
	if len(statuses) != 2 || statuses[0].State != "Applied" || statuses[1].State != "Pending" {
		t.Fatalf("unexpected statuses: %+v", statuses)
	}

	drifted := []AppliedMigration{
		{Version: 1, Description: "init", Script: "V1__init.sql", Checksum: "changed", Success: true},
	}
	if err := checkAppliedConsistency(scripts, drifted); err == nil {
		t.Fatal("expected checksum mismatch error")
	}
}
