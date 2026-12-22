import { splitSqlStatements } from './parser.ts'
import { loadScripts, type Script } from './scripts.ts'

const HISTORY_DDL = `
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

export interface Db {
    exec(sql: string, params?: unknown[]): Promise<void>
    query<T>(sql: string, params?: unknown[]): Promise<T[]>
}

export interface Applied {
    version: number
    description: string
    script: string
    checksum: string
    success: boolean
}

export interface Status {
    version: number
    state: 'Applied' | 'Pending' | 'Failed' | 'Missing' | 'Drift'
    description: string
    script: string
}

export class Runner {
    private readonly db: Db
    private readonly dir: string
    private readonly installedBy: string
    private readonly out: (line: string) => void

    constructor(
        db: Db,
        dir: string,
        installedBy = 'siakad_migrator',
        out: (line: string) => void = console.log,
    ) {
        this.db = db
        this.dir = dir
        this.installedBy = installedBy || 'siakad_migrator'
        this.out = out
    }

    async migrate() {
        const scripts = loadScripts(this.dir)
        await this.ensureHistoryTable()
        const applied = await this.loadApplied()
        checkAppliedConsistency(scripts, applied)
        const appliedByVersion = indexByVersion(applied)
        let executed = 0

        for (const script of scripts) {
            if (appliedByVersion.has(script.version)) continue
            let stmts: string[]
            try {
                stmts = splitSqlStatements(script.content)
            } catch (err) {
                throw new Error(`parse ${script.filename}: ${(err as Error).message}`)
            }
            const start = performance.now()
            for (const [idx, stmt] of stmts.entries()) {
                try {
                    await this.db.exec(stmt)
                } catch (err) {
                    await this.recordHistory(script, elapsedMs(start), false).catch(() => undefined)
                    throw new Error(
                        `execute ${script.filename} statement #${idx + 1}: ${(err as Error).message}`,
                    )
                }
            }
            const elapsed = elapsedMs(start)
            try {
                await this.recordHistory(script, elapsed, true)
            } catch (err) {
                throw new Error(
                    `record migration history for ${script.filename}: ${(err as Error).message}`,
                )
            }
            executed++
            this.out(`Applied V${script.version}: ${script.description} (${elapsed}ms)`)
        }

        this.out(
            `${executed} migrasi diterapkan, versi skema ${currentVersion(scripts, appliedByVersion, executed > 0)}`,
        )
    }

    async validate() {
        const scripts = loadScripts(this.dir)
        if (!(await this.historyTableExists())) {
            throw new Error('tabel schema_migration belum ada (migrasi belum pernah dijalankan)')
        }
        const applied = await this.loadApplied()
        checkAppliedConsistency(scripts, applied)
        const appliedByVersion = indexByVersion(applied)
        for (const s of scripts) {
            if (!appliedByVersion.has(s.version))
                throw new Error(`migrasi V${s.version} (${s.filename}) belum diterapkan`)
        }
        this.out(`Skema valid, versi ${scripts.at(-1)?.version ?? '-'}`)
    }

    async info() {
        const scripts = loadScripts(this.dir)
        const applied = (await this.historyTableExists()) ? await this.loadApplied() : []
        let current = '-'
        for (const st of computeStatuses(scripts, applied)) {
            this.out(`V${st.version}\t${st.state.padEnd(8)}\t${st.description}\t(${st.script})`)
            if (st.state === 'Applied') current = String(st.version)
        }
        this.out(`Versi skema saat ini: ${current}`)
    }

    private async ensureHistoryTable() {
        try {
            await this.db.exec(HISTORY_DDL)
        } catch (err) {
            throw new Error(`ensure schema_migration table: ${(err as Error).message}`)
        }
    }

    private async historyTableExists() {
        const rows = await this.db.query<{ n: number }>(`
      SELECT COUNT(*) AS n
        FROM information_schema.tables
       WHERE table_schema = DATABASE()
         AND table_name = 'schema_migration'`)
        return Number(rows[0]?.n ?? 0) > 0
    }

    private async loadApplied(): Promise<Applied[]> {
        const rows = await this.db.query<Omit<Applied, 'success'> & { success: number }>(`
      SELECT version, description, script, checksum, success
        FROM schema_migration
       ORDER BY version ASC`)
        return rows.map((r) => ({
            ...r,
            version: Number(r.version),
            success: Number(r.success) === 1,
        }))
    }

    private recordHistory(script: Script, executionMs: number, success: boolean) {
        return this.db.exec(
            `INSERT INTO schema_migration (version, description, script, checksum, installed_by, execution_ms, success)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
            [
                script.version,
                script.description,
                script.filename,
                script.checksum,
                this.installedBy,
                executionMs,
                success ? 1 : 0,
            ],
        )
    }
}

const elapsedMs = (start: number) => Math.trunc(performance.now() - start)

const indexByVersion = (applied: Applied[]) => new Map(applied.map((a) => [a.version, a]))

function currentVersion(
    scripts: Script[],
    appliedBefore: Map<number, Applied>,
    migratedAny: boolean,
) {
    if (migratedAny && scripts.length > 0) return String(scripts.at(-1)!.version)
    let max = 0
    for (const [v, a] of appliedBefore) if (a.success && v > max) max = v
    return max === 0 ? '-' : String(max)
}

export function checkAppliedConsistency(scripts: Script[], applied: Applied[]) {
    const byVersion = new Map(scripts.map((s) => [s.version, s]))
    for (const a of applied) {
        if (!a.success) {
            throw new Error(
                `migrasi V${a.version} (${a.script}) berstatus gagal di database; perbaiki manual sebelum lanjut`,
            )
        }
        const s = byVersion.get(a.version)
        if (!s)
            throw new Error(
                `skrip migrasi V${a.version} (${a.script}) hilang dari disk tetapi tercatat di database`,
            )
        if (s.checksum !== a.checksum) {
            throw new Error(
                `checksum mismatch pada V${a.version} (${a.script}): file diubah setelah diterapkan`,
            )
        }
    }
}

export function computeStatuses(scripts: Script[], applied: Applied[]): Status[] {
    const appliedByVersion = indexByVersion(applied)
    const scriptByVersion = new Map(scripts.map((s) => [s.version, s]))
    const versions = [...new Set([...scriptByVersion.keys(), ...appliedByVersion.keys()])].sort(
        (a, b) => a - b,
    )
    return versions.map((v): Status => {
        const s = scriptByVersion.get(v)
        const a = appliedByVersion.get(v)
        if (a && !a.success)
            return { version: v, state: 'Failed', description: a.description, script: a.script }
        if (a && !s)
            return { version: v, state: 'Missing', description: a.description, script: a.script }
        if (a && s && a.checksum !== s.checksum) {
            return { version: v, state: 'Drift', description: s.description, script: s.filename }
        }
        return {
            version: v,
            state: a ? 'Applied' : 'Pending',
            description: s!.description,
            script: s!.filename,
        }
    })
}
