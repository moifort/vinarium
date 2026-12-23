import { afterEach, mock } from 'bun:test'
import http from 'node:http'
import https from 'node:https'

/** Preloaded by every `bun test` (`[test] preload` in bunfig.toml): a test never reaches the
 *  network. A call to anything but this machine is refused at once instead of waiting on a
 *  third party, and the test that made it fails even when the code under test recovers from
 *  the refusal, so a lookup left unmocked is found on the machine and not from a slow CI.
 *  Local servers and emulators (loopback) pass. A test that needs an answer mocks the module
 *  that asks, or replaces `globalThis.fetch` for its own duration. */
const LOOPBACK = new Set(['localhost', '127.0.0.1', '::1', '[::1]', '0.0.0.0'])
const isLocal = (hostname: string) => LOOPBACK.has(hostname) || hostname.endsWith('.localhost')

const refused: string[] = []
const refuse = (method: string, url: URL) => {
  // Never the query string: it may carry a key.
  const call = `${method.toUpperCase()} ${url.origin}${url.pathname}`
  refused.push(call)
  return Error(`network call in a test: ${call}. Mock the module that makes it.`)
}

const urlOfFetch = (input: Parameters<typeof fetch>[0]) =>
  new URL(typeof input === 'string' ? input : input instanceof URL ? input.href : input.url)

const realFetch = globalThis.fetch
const offlineFetch = (input: Parameters<typeof fetch>[0], init?: RequestInit) => {
  const url = urlOfFetch(input)
  if (isLocal(url.hostname)) return realFetch(input, init)
  const method = init?.method ?? (input instanceof Request ? input.method : 'GET')
  return Promise.reject(refuse(method, url))
}
globalThis.fetch = Object.assign(offlineFetch, { preconnect: realFetch.preconnect })

type RequestTarget = string | URL | http.RequestOptions
const urlOfRequest = (protocol: string, target: RequestTarget) => {
  if (typeof target === 'string' || target instanceof URL) return new URL(target)
  const host = target.hostname ?? target.host ?? 'localhost'
  return new URL(`${target.protocol ?? protocol}//${host}${target.path ?? '/'}`)
}
const methodOfRequest = (args: unknown[]) =>
  args
    .map((arg) =>
      typeof arg === 'object' && arg && 'method' in arg ? String(arg.method) : undefined,
    )
    .find(Boolean) ?? 'GET'

for (const [module, protocol] of [
  [http, 'http:'],
  [https, 'https:'],
] as const)
  for (const name of ['request', 'get'] as const) {
    const real = module[name] as (...args: unknown[]) => http.ClientRequest
    module[name] = ((target: RequestTarget, ...rest: unknown[]) => {
      const url = urlOfRequest(protocol, target)
      if (isLocal(url.hostname)) return real(target, ...rest)
      throw refuse(methodOfRequest([target, ...rest]), url)
    }) as typeof http.request
  }
// A named import (`import { request } from 'node:https'`) is bound to the module, not to its
// default export: the patched module is handed out for both.
mock.module('node:http', () => ({ ...http, default: http }))
mock.module('node:https', () => ({ ...https, default: https }))

afterEach(() => {
  const calls = refused.splice(0)
  if (calls.length) throw Error(`network call in a test: ${[...new Set(calls)].join(', ')}`)
})
