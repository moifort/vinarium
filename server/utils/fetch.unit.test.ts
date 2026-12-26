import { afterEach, beforeEach, describe, expect, mock, test } from 'bun:test'

const HOSTS: Record<string, string[]> = {
  'covers.example': ['93.184.216.34'],
  'inside.example': ['10.0.0.8'],
  'mixed.example': ['93.184.216.34', '127.0.0.1'],
}
mock.module('node:dns/promises', () => ({
  lookup: async (host: string) => (HOSTS[host] ?? []).map((address) => ({ address })),
}))

const { fetchPublic, isTimeout } = await import('~/utils/fetch')

const realFetch = globalThis.fetch
const answers = new Map<string, () => Response>()
let asked: { url: string; key: string | null }[] = []

// Follows a redirect by itself unless told not to, as the platform's does: a fake
// that never follows would pass whatever the code asked for.
const fakeFetch = async (input: string, init?: RequestInit): Promise<Response> => {
  asked.push({ url: input, key: new Headers(init?.headers).get('x-key') })
  const response = answers.get(input)?.() ?? new Response('missing', { status: 404 })
  const location = response.headers.get('location')
  return location && init?.redirect !== 'manual' ? fakeFetch(location, init) : response
}
beforeEach(() => {
  asked = []
  answers.clear()
  globalThis.fetch = fakeFetch as unknown as typeof fetch
})
afterEach(() => {
  globalThis.fetch = realFetch
})

const bounded = () => ({ signal: AbortSignal.timeout(1000), maxBytes: 8 })
const redirectTo = (location: string) => () =>
  new Response(null, { status: 302, headers: { location } })

describe('fetchPublic', () => {
  test('answers the bytes and their type', async () => {
    answers.set(
      'https://covers.example/a.png',
      () => new Response('image', { headers: { 'content-type': 'image/png' } }),
    )
    const found = await fetchPublic('https://covers.example/a.png', bounded())
    expect(found.contentType).toBe('image/png')
    expect(new TextDecoder().decode(found.body)).toBe('image')
  })

  test.each([
    'http://127.0.0.1/',
    'http://2130706433/',
    'http://169.254.169.254/computeMetadata/v1/',
    'http://[::1]/',
    'http://[::ffff:10.0.0.1]/',
    'http://[fd00::1]/',
    'http://[2002:7f00:1::]/',
    'https://inside.example/',
    'https://mixed.example/',
    'https://unknown.example/',
    'file:///etc/passwd',
  ])('refuses %s without asking it', async (address) => {
    await expect(fetchPublic(address, bounded())).rejects.toThrow(
      /not a public host|refused protocol/,
    )
    expect(asked).toEqual([])
  })

  test('refuses a redirect to a private address', async () => {
    answers.set('https://covers.example/a', redirectTo('http://10.0.0.8/secret'))
    answers.set('http://10.0.0.8/secret', () => new Response('secret'))
    await expect(fetchPublic('https://covers.example/a', bounded())).rejects.toThrow(
      '10.0.0.8 is not a public host',
    )
    expect(asked.map(({ url }) => url)).toEqual(['https://covers.example/a'])
  })

  test('keeps the headers of the caller on the first host alone', async () => {
    HOSTS['other.example'] = ['93.184.216.35']
    answers.set('https://covers.example/a', redirectTo('https://other.example/b'))
    answers.set('https://other.example/b', () => new Response('ok'))
    await fetchPublic('https://covers.example/a', { ...bounded(), headers: { 'x-key': 'k' } })
    expect(asked.map(({ key }) => key)).toEqual(['k', null])
  })

  test('stops a redirection loop', async () => {
    answers.set('https://covers.example/a', redirectTo('/a'))
    await expect(fetchPublic('https://covers.example/a', bounded())).rejects.toThrow('too many')
  })

  test('cuts a body larger than the cap', async () => {
    answers.set('https://covers.example/a', () => new Response('123456789'))
    await expect(fetchPublic('https://covers.example/a', bounded())).rejects.toThrow('more than 8')
  })
})

describe('isTimeout', () => {
  test('sees the deadline through the error a fetch client wraps it in', () => {
    const timeout = new DOMException('The operation timed out.', 'TimeoutError')
    expect(isTimeout(timeout)).toBe(true)
    expect(isTimeout(new Error('no response', { cause: timeout }))).toBe(true)
  })
  test('is not a refused connection', () => {
    const refused = Object.assign(new Error('refused'), { code: 'ECONNREFUSED' })
    expect(isTimeout(new Error('no response', { cause: refused }))).toBe(false)
    expect(isTimeout('TimeoutError')).toBe(false)
  })
})
