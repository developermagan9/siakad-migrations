package migrator

import (
	"fmt"
	"strings"
)

// SplitSQLStatements splits a SQL migration script into executable statements.
// It supports Flyway/MySQL client DELIMITER directives (such as DELIMITER // for triggers),
// line comments (-- and #), block comments (/* ... */), and quoted string literals.
func SplitSQLStatements(sqlText string) ([]string, error) {
	delimiter := ";"
	var statements []string
	var buf strings.Builder

	inSingleQuote := false
	inDoubleQuote := false
	inBacktick := false
	inLineComment := false
	inBlockComment := false

	i := 0
	n := len(sqlText)

	flush := func() {
		stmt := strings.TrimSpace(buf.String())
		if stmt != "" {
			statements = append(statements, stmt)
		}
		buf.Reset()
	}

	for i < n {
		// Handle line-start DELIMITER directives when outside quotes/comments and buffer is whitespace-only.
		if !inSingleQuote && !inDoubleQuote && !inBacktick && !inLineComment && !inBlockComment {
			if isAtLineStart(sqlText, i) && strings.TrimSpace(buf.String()) == "" {
				if nextDelim, nextIdx, ok := parseDelimiterDirective(sqlText, i); ok {
					delimiter = nextDelim
					i = nextIdx
					continue
				}
			}
		}

		ch := sqlText[i]

		if inLineComment {
			buf.WriteByte(ch)
			if ch == '\n' {
				inLineComment = false
			}
			i++
			continue
		}

		if inBlockComment {
			if ch == '*' && i+1 < n && sqlText[i+1] == '/' {
				buf.WriteString("*/")
				inBlockComment = false
				i += 2
				continue
			}
			buf.WriteByte(ch)
			i++
			continue
		}

		if inSingleQuote {
			buf.WriteByte(ch)
			if ch == '\\' && i+1 < n {
				buf.WriteByte(sqlText[i+1])
				i += 2
				continue
			}
			if ch == '\'' {
				if i+1 < n && sqlText[i+1] == '\'' {
					buf.WriteByte(sqlText[i+1])
					i += 2
					continue
				}
				inSingleQuote = false
			}
			i++
			continue
		}

		if inDoubleQuote {
			buf.WriteByte(ch)
			if ch == '\\' && i+1 < n {
				buf.WriteByte(sqlText[i+1])
				i += 2
				continue
			}
			if ch == '"' {
				if i+1 < n && sqlText[i+1] == '"' {
					buf.WriteByte(sqlText[i+1])
					i += 2
					continue
				}
				inDoubleQuote = false
			}
			i++
			continue
		}

		if inBacktick {
			buf.WriteByte(ch)
			if ch == '`' {
				inBacktick = false
			}
			i++
			continue
		}

		// Outside quotes and comments: detect delimiter first (handles multi-char delimiters like //).
		if strings.HasPrefix(sqlText[i:], delimiter) {
			flush()
			i += len(delimiter)
			continue
		}

		// Comment starts.
		if ch == '-' && i+1 < n && sqlText[i+1] == '-' && (i+2 == n || sqlText[i+2] == ' ' || sqlText[i+2] == '\t' || sqlText[i+2] == '\r' || sqlText[i+2] == '\n') {
			buf.WriteString("--")
			inLineComment = true
			i += 2
			continue
		}
		if ch == '#' {
			buf.WriteByte(ch)
			inLineComment = true
			i++
			continue
		}
		if ch == '/' && i+1 < n && sqlText[i+1] == '*' {
			buf.WriteString("/*")
			inBlockComment = true
			i += 2
			continue
		}

		// Quote starts.
		switch ch {
		case '\'':
			inSingleQuote = true
		case '"':
			inDoubleQuote = true
		case '`':
			inBacktick = true
		}

		buf.WriteByte(ch)
		i++
	}

	if inSingleQuote || inDoubleQuote || inBacktick || inBlockComment {
		return nil, fmt.Errorf("unterminated quote or block comment in SQL script")
	}

	// Trailing statement without final delimiter (ignore comment-only remnants).
	if rem := stripSQLComments(buf.String()); rem != "" {
		statements = append(statements, strings.TrimSpace(buf.String()))
	}

	return statements, nil
}

func isAtLineStart(s string, idx int) bool {
	if idx == 0 {
		return true
	}
	return s[idx-1] == '\n'
}

func parseDelimiterDirective(s string, idx int) (string, int, bool) {
	lineEnd := strings.IndexByte(s[idx:], '\n')
	var line string
	var nextIdx int
	if lineEnd == -1 {
		line = s[idx:]
		nextIdx = len(s)
	} else {
		line = s[idx : idx+lineEnd]
		nextIdx = idx + lineEnd + 1
	}

	trimmed := strings.TrimSpace(line)
	if len(trimmed) < len("DELIMITER")+2 {
		return "", 0, false
	}
	if !strings.EqualFold(trimmed[:len("DELIMITER")], "DELIMITER") {
		return "", 0, false
	}
	rest := strings.TrimSpace(trimmed[len("DELIMITER"):])
	if rest == "" || (trimmed[len("DELIMITER")] != ' ' && trimmed[len("DELIMITER")] != '\t') {
		return "", 0, false
	}
	fields := strings.Fields(rest)
	if len(fields) == 0 {
		return "", 0, false
	}
	return fields[0], nextIdx, true
}

func stripSQLComments(s string) string {
	var out strings.Builder
	lines := strings.Split(s, "\n")
	for _, line := range lines {
		t := strings.TrimSpace(line)
		if t == "" || strings.HasPrefix(t, "--") || strings.HasPrefix(t, "#") {
			continue
		}
		out.WriteString(t)
	}
	return strings.TrimSpace(out.String())
}
