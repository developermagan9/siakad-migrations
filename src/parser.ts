const isWhitespace = (c: string | undefined) => c === ' ' || c === '\t' || c === '\r' || c === '\n'

export function splitSqlStatements(sqlText: string): string[] {
    let delimiter = ';'
    const statements: string[] = []
    let buf = ''
    let inSingleQuote = false
    let inDoubleQuote = false
    let inBacktick = false
    let inLineComment = false
    let inBlockComment = false
    let i = 0
    const n = sqlText.length

    const flush = () => {
        const stmt = buf.trim()
        if (stmt) statements.push(stmt)
        buf = ''
    }

    while (i < n) {
        if (!inSingleQuote && !inDoubleQuote && !inBacktick && !inLineComment && !inBlockComment) {
            if (isAtLineStart(sqlText, i) && buf.trim() === '') {
                const directive = parseDelimiterDirective(sqlText, i)
                if (directive) {
                    delimiter = directive.delimiter
                    i = directive.next
                    continue
                }
            }
        }

        const ch = sqlText[i]!
        const next = sqlText[i + 1]

        if (inLineComment) {
            buf += ch
            if (ch === '\n') inLineComment = false
            i++
            continue
        }

        if (inBlockComment) {
            if (ch === '*' && next === '/') {
                buf += '*/'
                inBlockComment = false
                i += 2
                continue
            }
            buf += ch
            i++
            continue
        }

        if (inSingleQuote || inDoubleQuote) {
            const quote = inSingleQuote ? "'" : '"'
            buf += ch
            if (ch === '\\' && i + 1 < n) {
                buf += next
                i += 2
                continue
            }
            if (ch === quote) {
                if (next === quote) {
                    buf += next
                    i += 2
                    continue
                }
                inSingleQuote = false
                inDoubleQuote = false
            }
            i++
            continue
        }

        if (inBacktick) {
            buf += ch
            if (ch === '`') inBacktick = false
            i++
            continue
        }

        if (sqlText.startsWith(delimiter, i)) {
            flush()
            i += delimiter.length
            continue
        }

        if (ch === '-' && next === '-' && (i + 2 === n || isWhitespace(sqlText[i + 2]))) {
            buf += '--'
            inLineComment = true
            i += 2
            continue
        }
        if (ch === '#') {
            buf += ch
            inLineComment = true
            i++
            continue
        }
        if (ch === '/' && next === '*') {
            buf += '/*'
            inBlockComment = true
            i += 2
            continue
        }

        if (ch === "'") inSingleQuote = true
        else if (ch === '"') inDoubleQuote = true
        else if (ch === '`') inBacktick = true

        buf += ch
        i++
    }

    if (inSingleQuote || inDoubleQuote || inBacktick || inBlockComment) {
        throw new Error('unterminated quote or block comment in SQL script')
    }
    if (stripSqlComments(buf) !== '') statements.push(buf.trim())
    return statements
}

const isAtLineStart = (s: string, idx: number) => idx === 0 || s[idx - 1] === '\n'

const KEYWORD = 'DELIMITER'

function parseDelimiterDirective(
    s: string,
    idx: number,
): { delimiter: string; next: number } | undefined {
    const lineEnd = s.indexOf('\n', idx)
    const line = lineEnd === -1 ? s.slice(idx) : s.slice(idx, lineEnd)
    const next = lineEnd === -1 ? s.length : lineEnd + 1
    const trimmed = line.trim()
    if (trimmed.length < KEYWORD.length + 2) return undefined
    if (trimmed.slice(0, KEYWORD.length).toUpperCase() !== KEYWORD) return undefined
    const after = trimmed[KEYWORD.length]
    const rest = trimmed.slice(KEYWORD.length).trim()
    if (rest === '' || (after !== ' ' && after !== '\t')) return undefined
    const delimiter = rest.split(/\s+/)[0]
    return delimiter ? { delimiter, next } : undefined
}

function stripSqlComments(s: string): string {
    return s
        .split('\n')
        .map((line) => line.trim())
        .filter((t) => t !== '' && !t.startsWith('--') && !t.startsWith('#'))
        .join('')
        .trim()
}
