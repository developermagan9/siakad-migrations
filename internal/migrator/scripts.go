package migrator

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io/fs"
	"path"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

var migrationFilePattern = regexp.MustCompile(`^V(\d+)__([a-z0-9_]+)\.sql$`)

// Script represents a single versioned SQL migration file.
type Script struct {
	Version     int
	Description string
	Filename    string
	Content     string
	Checksum    string
}

// LoadScripts reads, validates, and sorts migration scripts from fsys under dir.
// It enforces sequential V1, V2, ... numbering without gaps or duplicates.
func LoadScripts(fsys fs.FS, dir string) ([]Script, error) {
	entries, err := fs.ReadDir(fsys, dir)
	if err != nil {
		return nil, fmt.Errorf("read migration dir %q: %w", dir, err)
	}

	var scripts []Script
	seen := make(map[int]string)

	for _, entry := range entries {
		if entry.IsDir() {
			continue
		}
		name := entry.Name()
		matches := migrationFilePattern.FindStringSubmatch(name)
		if matches == nil {
			return nil, fmt.Errorf("invalid migration filename %q: must match V<version>__<snake_case>.sql", name)
		}

		version, err := strconv.Atoi(matches[1])
		if err != nil || version <= 0 {
			return nil, fmt.Errorf("invalid migration version in %q", name)
		}
		if prev, exists := seen[version]; exists {
			return nil, fmt.Errorf("duplicate migration version %d (%s and %s)", version, prev, name)
		}
		seen[version] = name

		raw, err := fs.ReadFile(fsys, path.Join(dir, name))
		if err != nil {
			return nil, fmt.Errorf("read migration %q: %w", name, err)
		}
		content := string(raw)
		sum := sha256.Sum256(raw)

		scripts = append(scripts, Script{
			Version:     version,
			Description: strings.ReplaceAll(matches[2], "_", " "),
			Filename:    name,
			Content:     content,
			Checksum:    hex.EncodeToString(sum[:]),
		})
	}

	if len(scripts) == 0 {
		return nil, fmt.Errorf("no migration scripts found in %q", dir)
	}

	sort.Slice(scripts, func(i, j int) bool {
		return scripts[i].Version < scripts[j].Version
	})

	for idx, s := range scripts {
		expected := idx + 1
		if s.Version != expected {
			return nil, fmt.Errorf("non-sequential migration version: expected V%d, got V%d (%s)", expected, s.Version, s.Filename)
		}
	}

	return scripts, nil
}
