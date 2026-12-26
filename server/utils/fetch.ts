import { lookup } from 'node:dns/promises'
import { BlockList, isIP } from 'node:net'

/** Whether a fetch failed because its `AbortSignal.timeout` ran out, rather than
 *  because the host could not be reached or answered badly. The platform throws a
 *  `DOMException` named `TimeoutError`; `$fetch` wraps it in a `FetchError` whose
 *  own name says nothing, so the causes are read too. */
export const isTimeout = (error: unknown): boolean => {
  let current = error
  for (let depth = 0; depth < 5 && current instanceof Error; depth += 1) {
    if (current.name === 'TimeoutError') return true
    current = current.cause
  }
  return false
}

/** Who the server says it is to the free APIs it calls, which ask every client
 *  to name itself, and throttle or refuse those that don't. */
const APP_NAME = 'Vinarium'
const REPOSITORY = 'https://github.com/moifort/vinarium'
export const USER_AGENT = `${APP_NAME}/1.0 (${REPOSITORY})`

/** A JSON answer fetched under the server's name. Throws on an answer that is not a
 *  success, naming the host and the status; the caller decides what a failure
 *  means, and gives the timeout as `signal`. */
export const fetchJson = async <T>(
  url: string,
  { signal, headers }: { signal?: AbortSignal; headers?: Record<string, string> } = {},
): Promise<T> => {
  const response = await fetch(url, {
    headers: { 'user-agent': USER_AGENT, ...headers },
    signal,
  })
  if (!response.ok) throw new Error(`${new URL(url).host} answered ${response.status}`)
  return (await response.json()) as T
}

/** Every address that is not a public host: this machine, private networks, the
 *  cloud's metadata server, documentation, multicast and reserved ranges. */
const NOT_PUBLIC = new BlockList()
for (const [network, prefix] of [
  ['0.0.0.0', 8],
  ['10.0.0.0', 8],
  ['100.64.0.0', 10],
  ['127.0.0.0', 8],
  ['169.254.0.0', 16],
  ['172.16.0.0', 12],
  ['192.0.0.0', 24],
  ['192.0.2.0', 24],
  ['192.168.0.0', 16],
  ['198.18.0.0', 15],
  ['198.51.100.0', 24],
  ['203.0.113.0', 24],
  ['224.0.0.0', 3],
] as const)
  NOT_PUBLIC.addSubnet(network, prefix, 'ipv4')
// Public IPv6 is 2000::/3, less the ranges that tunnel to an IPv4 or document.
const PUBLIC_V6 = new BlockList()
PUBLIC_V6.addSubnet('2000::', 3, 'ipv6')
for (const [network, prefix] of [
  ['2001::', 23],
  ['2001:db8::', 32],
  ['2002::', 16],
] as const)
  NOT_PUBLIC.addSubnet(network, prefix, 'ipv6')

const isPublicAddress = (address: string): boolean =>
  isIP(address) === 4
    ? !NOT_PUBLIC.check(address, 'ipv4')
    : PUBLIC_V6.check(address, 'ipv6') && !NOT_PUBLIC.check(address, 'ipv6')

const requirePublicHost = async (url: URL): Promise<void> => {
  if (url.protocol !== 'https:' && url.protocol !== 'http:')
    throw new Error(`refused protocol ${url.protocol}`)
  const host = url.hostname.replace(/^\[|\]$/g, '')
  const addresses = isIP(host)
    ? [host]
    : (await lookup(host, { all: true })).map(({ address }) => address)
  if (addresses.length === 0 || !addresses.every(isPublicAddress))
    throw new Error(`${host} is not a public host`)
}

const REDIRECTS = 5

/** The bytes behind an address this code did not write: one a model answered, a
 *  third-party page linked, a person typed. Refuses a host that is not public, at
 *  the first address and at every redirect, and stops reading past `maxBytes`,
 *  whatever length the answer declared. `signal` bounds the whole of it. */
export const fetchPublic = async (
  address: string,
  { signal, maxBytes, headers }: { signal: AbortSignal; maxBytes: number; headers?: HeadersInit },
): Promise<{ url: string; contentType: string; body: Uint8Array }> => {
  let url = new URL(address)
  for (let hop = 0; hop <= REDIRECTS; hop += 1) {
    await requirePublicHost(url)
    const sent = new Headers(headers)
    sent.set('user-agent', USER_AGENT)
    const response = await fetch(url.href, { headers: sent, redirect: 'manual', signal })
    const location = response.headers.get('location')
    if (response.status >= 300 && response.status < 400 && location) {
      await response.body?.cancel()
      const next = new URL(location, url)
      // What the caller sent was meant for the first host alone.
      if (next.origin !== url.origin) headers = undefined
      url = next
      continue
    }
    if (!response.ok) {
      await response.body?.cancel()
      throw new Error(`${url.host} answered ${response.status}`)
    }
    return {
      url: url.href,
      contentType: response.headers.get('content-type') ?? '',
      body: await readAtMost(response, maxBytes, url.host),
    }
  }
  throw new Error(`${url.host} redirects too many times`)
}

const readAtMost = async (response: Response, maxBytes: number, host: string) => {
  const chunks: Uint8Array[] = []
  let size = 0
  const reader = response.body?.getReader()
  while (reader) {
    const { done, value } = await reader.read()
    if (done) break
    size += value.byteLength
    if (size > maxBytes) {
      await reader.cancel()
      throw new Error(`${host} answered more than ${maxBytes} bytes`)
    }
    chunks.push(value)
  }
  return new Uint8Array(Buffer.concat(chunks))
}
