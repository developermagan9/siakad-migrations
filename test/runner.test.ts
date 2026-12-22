import assert from 'node:assert/strict'
import { mkdtempSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { test } from 'node:test'
import { loadConfig, parseGoDsn } from '../src/config.ts'
import { checkAppliedConsistency, computeStatuses, Runner, type Db } from '../src/runner.ts'
import type { Script } from '../src/scripts.ts'

interface Row {
    version: number
    description: string
    script: string
    checksum: string
    installed_by: string
    success: number
}

class FakeDb implements Db {
    history: Row[] | undefined
    executed: string[] = []
    failOn?: string

    async exec(sql: string, params?: unknown[]) {
        if (sql.includes('CREATE TABLE IF NOT EXISTS schema_migration')) {
            this.history ??= []
            return
        }
        if (sql.startsWith('INSERT INTO schema_migration')) {
            const [version, description, script, checksum, installed_by, , success] = params as [
                number,
                string,
                string,
                string,
                string,
                number,
                number,
            ]
            this.history!.push({ version, description, script, checksum, installed_by, success })
            return
        }
        if (this.failOn && sql.includes(this.failOn)) throw new Error('Error 1064: syntax error')
        this.executed.push(sql)
    }

    async query<T>(sql: string) {
        if (sql.includes('information_schema.tables')) return [{ n: this.history ? 1 : 0 }] as T[]
        return [...(this.history ?? [])].sort((a, b) => a.version - b.version) as T[]
    }
}

function migrations(files: Record<string, string>) {
    const dir = mkdtempSync(join(tmpdir(), 'siakad-migrations-'))
    for (const [name, content] of Object.entries(files)) writeFileSync(join(dir, name), content)
    return dir
}

const capture = () => {
    const lines: string[] = []
    return { lines, out: (l: string) => lines.push(l) }
}

test('migrate menerapkan yang tertunda lalu tidak mengulang', async () => {
    const dir = migrations({
        'V1__init.sql': 'CREATE TABLE a (id INT);',
        'V2__seed_data.sql': 'INSERT 1;\nINSERT 2;',
    })
    const db = new FakeDb()
    const log = capture()
    await new Runner(db, dir, 'siakad_migrator', log.out).migrate()
    assert.deepEqual(db.executed, ['CREATE TABLE a (id INT)', 'INSERT 1', 'INSERT 2'])
    assert.deepEqual(
        db.history!.map((h) => [h.version, h.description, h.script, h.installed_by, h.success]),
        [
            [1, 'init', 'V1__init.sql', 'siakad_migrator', 1],
            [2, 'seed data', 'V2__seed_data.sql', 'siakad_migrator', 1],
        ],
    )
    assert.match(log.lines[0]!, /^Applied V1: init \(\d+ms\)$/)
    assert.equal(log.lines.at(-1), '2 migrasi diterapkan, versi skema 2')

    const again = capture()
    await new Runner(db, dir, 'siakad_migrator', again.out).migrate()
    assert.deepEqual(again.lines, ['0 migrasi diterapkan, versi skema 2'])
    assert.equal(db.executed.length, 3)
})

test('statement gagal dicatat dan menghentikan migrasi berikutnya', async () => {
    const dir = migrations({
        'V1__ok.sql': 'SELECT 1;',
        'V2__bad.sql': 'SELECT 2;\nBROKEN;',
        'V3__later.sql': 'SELECT 3;',
    })
    const db = new FakeDb()
    db.failOn = 'BROKEN'
    await assert.rejects(
        new Runner(db, dir, 'u', () => {}).migrate(),
        /execute V2__bad.sql statement #2: Error 1064/,
    )
    assert.deepEqual(
        db.history!.map((h) => [h.version, h.success]),
        [
            [1, 1],
            [2, 0],
        ],
    )
    db.failOn = undefined
    await assert.rejects(
        new Runner(db, dir, 'u', () => {}).migrate(),
        /V2 \(V2__bad.sql\) berstatus gagal/,
    )
})

test('validate dan info', async () => {
    const dir = migrations({ 'V1__init.sql': 'SELECT 1;', 'V2__next.sql': 'SELECT 2;' })
    const db = new FakeDb()
    await assert.rejects(new Runner(db, dir).validate(), /tabel schema_migration belum ada/)
    const empty = capture()
    await new Runner(db, dir, 'u', empty.out).info()
    assert.deepEqual(empty.lines, [
        'V1\tPending \tinit\t(V1__init.sql)',
        'V2\tPending \tnext\t(V2__next.sql)',
        'Versi skema saat ini: -',
    ])

    await new Runner(db, migrations({ 'V1__init.sql': 'SELECT 1;' }), 'u', () => {}).migrate()
    await assert.rejects(
        new Runner(db, dir).validate(),
        /migrasi V2 \(V2__next.sql\) belum diterapkan/,
    )
    await new Runner(db, dir, 'u', () => {}).migrate()
    const ok = capture()
    await new Runner(db, dir, 'u', ok.out).validate()
    assert.deepEqual(ok.lines, ['Skema valid, versi 2'])
})

test('konsistensi riwayat: checksum berubah dan skrip hilang', () => {
    const scripts: Script[] = [
        { version: 1, description: 'init', filename: 'V1__init.sql', content: '', checksum: 'aaa' },
        {
            version: 2,
            description: 'users',
            filename: 'V2__users.sql',
            content: '',
            checksum: 'bbb',
        },
    ]
    const applied = [
        { version: 1, description: 'init', script: 'V1__init.sql', checksum: 'aaa', success: true },
    ]
    assert.doesNotThrow(() => checkAppliedConsistency(scripts, applied))
    assert.deepEqual(
        computeStatuses(scripts, applied).map((s) => s.state),
        ['Applied', 'Pending'],
    )
    const drift = [{ ...applied[0]!, checksum: 'changed' }]
    assert.throws(() => checkAppliedConsistency(scripts, drift), /checksum mismatch pada V1/)
    assert.equal(computeStatuses(scripts, drift)[0]!.state, 'Drift')
    const missing = [
        ...applied,
        { version: 3, description: 'gone', script: 'V3__gone.sql', checksum: 'c', success: true },
    ]
    assert.throws(
        () => checkAppliedConsistency(scripts, missing),
        /V3 \(V3__gone.sql\) hilang dari disk/,
    )
    assert.equal(computeStatuses(scripts, missing)[2]!.state, 'Missing')
    const failed = [{ ...applied[0]!, success: false }]
    assert.equal(computeStatuses(scripts, failed)[0]!.state, 'Failed')
})

test('konfigurasi dari env sama dengan runner Go', () => {
    assert.deepEqual(loadConfig({}), {
        host: 'localhost',
        port: 3316,
        database: 'siakad',
        user: 'siakad_migrator',
        password: 'migrator_dev',
        installedBy: 'siakad_migrator',
    })
    assert.deepEqual(
        loadConfig({
            DB_URL: 'jdbc:mysql://db.internal:3306/siakad_prod?useSSL=true',
            MIGRATOR_DB_USER: 'mig',
        }),
        {
            host: 'db.internal',
            port: 3306,
            database: 'siakad_prod',
            user: 'mig',
            password: 'migrator_dev',
            installedBy: 'mig',
        },
    )
    assert.deepEqual(parseGoDsn('u:p@ss@tcp(mysql:3307)/siakad?parseTime=true'), {
        host: 'mysql',
        port: 3307,
        database: 'siakad',
        user: 'u',
        password: 'p@ss',
    })
    const fromDsn = loadConfig({ MIGRATOR_DSN: 'root:x@tcp(127.0.0.1:3316)/siakad_test' })
    assert.deepEqual(
        [fromDsn.user, fromDsn.database, fromDsn.installedBy],
        ['root', 'siakad_test', 'siakad_migrator'],
    )
})
