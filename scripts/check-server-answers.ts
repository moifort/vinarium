// Compiles the server as the Dockerfile does, starts it and sends it one request per door.
//
//   bun run build && bun run server:check
//
// The tests run the sources and `bundle:check` only loads the GraphQL schema: neither sends an HTTP
// request to what production runs. A new h3 passed both and answered 500 to everything once
// deployed. Everything asked here is answered before a sign-in: no secret, no data. The settings are
// made up, and Sentry's points at this machine: its handler wraps every request, so it must be on.
import { cp, mkdtemp, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { compileCommand } from './server-compile'

const STARTS_WITHIN_MS = 30_000
const ANSWERS_WITHIN_MS = 20_000

const SETTINGS = {
  NODE_ENV: 'production',
  HOST: '127.0.0.1',
  NITRO_GOOGLE_API_KEY: 'made-up',
  NITRO_SENTRY_DSN: 'http://made-up@127.0.0.1:9/1',
  NITRO_SELF_URL: 'https://made-up.invalid',
  NITRO_ADMIN_CALLERS: 'nobody@made-up.invalid',
  GOOGLE_CLOUD_PROJECT: 'made-up',
}

type Door = { method: string; path: string; headers?: Record<string, string>; status: number }

const json = { 'content-type': 'application/json' }
const DOORS: Door[] = [
  { method: 'GET', path: '/app-config', status: 200 },
  { method: 'POST', path: '/graphql', headers: json, status: 401 },
  // A token, even a wrong one, loads Firebase and the GraphQL server.
  {
    method: 'POST',
    path: '/graphql',
    headers: { ...json, authorization: 'Bearer made-up' },
    status: 401,
  },
  { method: 'POST', path: '/admin/migrate', headers: json, status: 401 },
  { method: 'POST', path: '/apple/notifications', headers: json, status: 400 },
]

const answerOf = async (origin: string, { method, path, headers }: Door) => {
  try {
    const response = await fetch(`${origin}${path}`, {
      method,
      headers,
      body: method === 'POST' ? '{}' : undefined,
      signal: AbortSignal.timeout(ANSWERS_WITHIN_MS),
    })
    await response.arrayBuffer()
    return response.status
  } catch (error) {
    return `no answer (${error instanceof Error ? error.message : error})`
  }
}

const portOpens = async (port: number, exited: () => boolean) => {
  const until = Date.now() + STARTS_WITHIN_MS
  while (Date.now() < until && !exited()) {
    try {
      const socket = await Bun.connect({ hostname: '127.0.0.1', port, socket: { data() {} } })
      socket.end()
      return true
    } catch {
      await Bun.sleep(100)
    }
  }
  return false
}

const freePort = () => {
  const probe = Bun.listen({ hostname: '127.0.0.1', port: 0, socket: { data() {} } })
  const { port } = probe
  probe.stop(true)
  return port
}

const check = async () => {
  const work = await mkdtemp(join(tmpdir(), 'server-answers-'))
  try {
    // Outside the project, as in the image: a package the bundle lacks is not found in ours.
    const sources = join(work, 'build')
    await cp('.output/server', sources, { recursive: true, verbatimSymlinks: true })
    const binary = join(work, 'server')
    const command = compileCommand(await Bun.file('Dockerfile').text(), binary)
    const compiled = Bun.spawnSync([process.execPath, ...command.slice(1)], {
      cwd: sources,
      stdout: 'ignore',
      stderr: 'pipe',
    })
    if (compiled.exitCode !== 0) {
      console.error(compiled.stderr.toString().trim())
      console.error('::error::The server does not compile as the Dockerfile asks')
      return 1
    }

    const port = freePort()
    const log = join(work, 'server.log')
    const server = Bun.spawn([binary], {
      cwd: work,
      env: { PATH: process.env.PATH ?? '', HOME: work, ...SETTINGS, PORT: String(port) },
      stdout: Bun.file(log),
      stderr: Bun.file(log),
    })
    try {
      const failures: string[] = []
      if (!(await portOpens(port, () => server.exitCode !== null)))
        failures.push('the server does not open its port')
      else
        for (const door of DOORS) {
          const answer = await answerOf(`http://127.0.0.1:${port}`, door)
          const line = `${door.method} ${door.path}: ${answer}`
          if (answer === door.status) console.log(line)
          else failures.push(`${line}, ${door.status} expected`)
        }
      if (failures.length === 0) return 0
      console.error((await Bun.file(log).text()).trim().slice(-6000))
      for (const failure of failures) console.error(`::error::${failure}`)
      return 1
    } finally {
      server.kill()
      await server.exited
    }
  } finally {
    await rm(work, { recursive: true, force: true })
  }
}

process.exit(await check())
