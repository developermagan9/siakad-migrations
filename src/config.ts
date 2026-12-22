export interface Config {
    host: string
    port: number
    database: string
    user: string
    password: string
    installedBy: string
}

type Env = Record<string, string | undefined>

const envOr = (env: Env, key: string, fallback: string) => env[key]?.trim() || fallback

export function parseGoDsn(dsn: string): Omit<Config, 'installedBy'> {
    const slash = dsn.lastIndexOf('/')
    if (slash < 0) throw new Error(`invalid DSN: missing the slash separating the database name`)
    const database = dsn.slice(slash + 1).split('?')[0]!
    const prefix = dsn.slice(0, slash)
    const at = prefix.lastIndexOf('@')
    const cred = at < 0 ? '' : prefix.slice(0, at)
    const address = at < 0 ? prefix : prefix.slice(at + 1)
    const colon = cred.indexOf(':')
    const user = colon < 0 ? cred : cred.slice(0, colon)
    const password = colon < 0 ? '' : cred.slice(colon + 1)
    const addr = /^(?:\w+\((.*)\))?$/.exec(address)?.[1] || '127.0.0.1:3306'
    const portSep = addr.lastIndexOf(':')
    const host = portSep < 0 ? addr : addr.slice(0, portSep)
    const port = portSep < 0 ? 3306 : Number(addr.slice(portSep + 1))
    return { host: host.replace(/^\[|\]$/g, ''), port, database, user, password }
}

export function loadConfig(env: Env = process.env): Config {
    const cfg: Config = {
        host: envOr(env, 'DB_HOST', 'localhost'),
        port: Number(envOr(env, 'DB_PORT', '3316')),
        database: envOr(env, 'DB_NAME', 'siakad'),
        user: envOr(env, 'MIGRATOR_DB_USER', 'siakad_migrator'),
        password: envOr(env, 'MIGRATOR_DB_PASSWORD', 'migrator_dev'),
        installedBy: '',
    }
    cfg.installedBy = cfg.user

    const dsn = env.MIGRATOR_DSN?.trim()
    if (dsn) return { ...cfg, ...parseGoDsn(dsn) }

    const raw = env.DB_URL?.trim()
    if (raw) {
        const trimmed = raw.replace(/^jdbc:/, '')
        if (!trimmed.startsWith('mysql://')) return { ...cfg, ...parseGoDsn(raw) }
        let url: URL
        try {
            url = new URL(trimmed)
        } catch (err) {
            throw new Error(`invalid DB_URL "${raw}": ${(err as Error).message}`)
        }
        if (url.hostname) cfg.host = url.hostname.replace(/^\[|\]$/g, '')
        if (url.port) cfg.port = Number(url.port)
        const name = decodeURIComponent(url.pathname.replace(/^\//, ''))
        if (name) cfg.database = name
    }
    return cfg
}
