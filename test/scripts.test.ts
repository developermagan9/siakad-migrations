import assert from 'node:assert/strict'
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { test } from 'node:test'
import { splitSqlStatements } from '../src/parser.ts'
import { loadScripts } from '../src/scripts.ts'

const MIGRATIONS = join(import.meta.dirname, '..', 'db', 'migration')

interface Golden {
    version: number
    description: string
    filename: string
    checksum: string
    statements: string[]
}

const golden: Golden[] = JSON.parse(
    readFileSync(join(import.meta.dirname, 'fixtures', 'go-golden.json'), 'utf8'),
)

function dirWith(files: Record<string, string>) {
    const dir = mkdtempSync(join(tmpdir(), 'siakad-migrations-'))
    for (const [name, content] of Object.entries(files)) writeFileSync(join(dir, name), content)
    return dir
}

test('nama, versi, dan checksum sama dengan runner Go', () => {
    const scripts = loadScripts(MIGRATIONS)
    for (const g of golden) {
        const s = scripts.find((x) => x.version === g.version)
        assert.ok(s, `V${g.version} hilang`)
        assert.deepEqual(
            { description: s.description, filename: s.filename, checksum: s.checksum },
            { description: g.description, filename: g.filename, checksum: g.checksum },
        )
    }
})

test('pemecahan statement sama dengan runner Go', () => {
    for (const s of loadScripts(MIGRATIONS)) {
        const g = golden.find((x) => x.version === s.version)
        const stmts = splitSqlStatements(s.content)
        assert.ok(stmts.length > 0, `${s.filename} tanpa statement`)
        if (g) assert.deepEqual(stmts, g.statements, s.filename)
    }
})

test('DELIMITER untuk trigger V3', () => {
    const stmts = splitSqlStatements(readFileSync(join(MIGRATIONS, 'V3__audit_log.sql'), 'utf8'))
    assert.equal(stmts.length, 3)
    assert.match(stmts[1]!, /trg_audit_log_no_update[\s\S]*END$/)
    assert.match(stmts[2]!, /trg_audit_log_no_delete[\s\S]*END$/)
})

test('kutipan, komentar, dan sisa tanpa titik koma', () => {
    const sql = [
        "INSERT INTO t VALUES ('a;b', 'it''s', \"x;y\", `c;d`); -- komentar; tetap",
        '/* blok; */ SELECT 1;',
        '# komentar hash',
        'SELECT 2',
        '-- akhir',
    ].join('\n')
    assert.deepEqual(splitSqlStatements(sql), [
        "INSERT INTO t VALUES ('a;b', 'it''s', \"x;y\", `c;d`)",
        '-- komentar; tetap\n/* blok; */ SELECT 1',
        '# komentar hash\nSELECT 2\n-- akhir',
    ])
    assert.deepEqual(splitSqlStatements('SELECT 1;\n-- hanya komentar\n'), ['SELECT 1'])
    assert.throws(() => splitSqlStatements("SELECT 'tidak ditutup"), /unterminated/)
    assert.deepEqual(splitSqlStatements('SELECT a--b;'), ['SELECT a--b'])
})

test('menolak nama salah, celah versi, duplikat, dan folder kosong', () => {
    assert.throws(
        () => loadScripts(dirWith({ '01_init.sql': 'SELECT 1;' })),
        /invalid migration filename/,
    )
    assert.throws(
        () => loadScripts(dirWith({ 'V1__first.sql': 'SELECT 1;', 'V3__third.sql': 'SELECT 1;' })),
        /expected V2, got V3/,
    )
    assert.throws(
        () => loadScripts(dirWith({ 'V1__a.sql': 'SELECT 1;', 'V01__b.sql': 'SELECT 1;' })),
        /duplicate migration version 1/,
    )
    assert.throws(() => loadScripts(dirWith({})), /no migration scripts/)
})
