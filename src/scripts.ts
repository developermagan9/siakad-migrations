import { createHash } from 'node:crypto'
import { readdirSync, readFileSync, statSync } from 'node:fs'
import { join } from 'node:path'

export interface Script {
    version: number
    description: string
    filename: string
    content: string
    checksum: string
}

const FILE_PATTERN = /^V(\d+)__([a-z0-9_]+)\.sql$/

export function loadScripts(dir: string): Script[] {
    let entries: string[]
    try {
        entries = readdirSync(dir)
    } catch (err) {
        throw new Error(`read migration dir "${dir}": ${(err as Error).message}`)
    }

    const scripts: Script[] = []
    const seen = new Map<number, string>()
    for (const name of entries.sort()) {
        if (statSync(join(dir, name)).isDirectory()) continue
        const m = FILE_PATTERN.exec(name)
        if (!m) {
            throw new Error(
                `invalid migration filename "${name}": must match V<version>__<snake_case>.sql`,
            )
        }
        const version = Number(m[1])
        if (!Number.isSafeInteger(version) || version <= 0)
            throw new Error(`invalid migration version in "${name}"`)
        const prev = seen.get(version)
        if (prev) throw new Error(`duplicate migration version ${version} (${prev} and ${name})`)
        seen.set(version, name)

        const raw = readFileSync(join(dir, name))
        scripts.push({
            version,
            description: m[2]!.replaceAll('_', ' '),
            filename: name,
            content: raw.toString('utf8'),
            checksum: createHash('sha256').update(raw).digest('hex'),
        })
    }

    if (scripts.length === 0) throw new Error(`no migration scripts found in "${dir}"`)
    scripts.sort((a, b) => a.version - b.version)
    scripts.forEach((s, idx) => {
        if (s.version !== idx + 1) {
            throw new Error(
                `non-sequential migration version: expected V${idx + 1}, got V${s.version} (${s.filename})`,
            )
        }
    })
    return scripts
}
