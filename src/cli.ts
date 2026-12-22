import { createConnection, type Connection } from 'mysql2/promise'
import { fileURLToPath } from 'node:url'
import { loadConfig, type Config } from './config.ts'
import { Runner, type Db } from './runner.ts'

const EXIT_OK = 0
const EXIT_FAILED = 1
const EXIT_USAGE = 2
const COMMANDS = ['migrate', 'validate', 'info'] as const
const MIGRATION_DIR = fileURLToPath(new URL('../db/migration', import.meta.url))

function wrap(conn: Connection): Db {
    return {
        async exec(sql, params) {
            await conn.query(sql, params)
        },
        async query<T>(sql: string, params?: unknown[]) {
            const [rows] = await conn.query(sql, params)
            return rows as T[]
        },
    }
}

async function run(args: string[]): Promise<number> {
    if (args.length !== 1) {
        console.error('Pemakaian: siakad-migrations <migrate | validate | info>')
        return EXIT_USAGE
    }
    const cmd = args[0] as (typeof COMMANDS)[number]
    if (!COMMANDS.includes(cmd)) {
        console.error(`Perintah tidak dikenal "${cmd}". Pemakaian: migrate | validate | info`)
        return EXIT_USAGE
    }

    let cfg: Config
    try {
        cfg = loadConfig()
    } catch (err) {
        console.error(`Konfigurasi gagal: ${(err as Error).message}`)
        return EXIT_FAILED
    }

    let conn: Connection
    try {
        conn = await createConnection({
            host: cfg.host,
            port: cfg.port,
            user: cfg.user,
            password: cfg.password,
            database: cfg.database,
            charset: 'UTF8MB4_0900_AI_CI',
            timezone: 'Z',
            dateStrings: true,
            connectTimeout: 30_000,
            allowPublicKeyRetrieval: true,
            flags: ['-IGNORE_SPACE'],
        })
        await conn.query("SET time_zone = '+00:00'")
    } catch (err) {
        console.error(`Ping MySQL gagal: ${(err as Error).message}`)
        return EXIT_FAILED
    }

    const timer = setTimeout(() => {
        console.error(`Perintah ${cmd} gagal: batas waktu 5 menit terlampaui`)
        conn.destroy()
        process.exit(EXIT_FAILED)
    }, 5 * 60_000)
    timer.unref()

    try {
        await new Runner(wrap(conn), MIGRATION_DIR, cfg.installedBy)[cmd]()
        return EXIT_OK
    } catch (err) {
        console.error(`Perintah ${cmd} gagal: ${(err as Error).message}`)
        return EXIT_FAILED
    } finally {
        clearTimeout(timer)
        await conn.end().catch(() => conn.destroy())
    }
}

process.exitCode = await run(process.argv.slice(2))
