import { afterEach, beforeEach, expect, mock, test } from 'bun:test'
import { $fetch as ofetch } from 'ofetch'
import { isTimeout } from '~/utils/fetch'

mock.module('~/system/config/index', () => ({ config: () => ({ googleApiKey: 'test-key' }) }))
const { callGemini } = await import('~/system/gemini/index')

const realFetch = globalThis.$fetch
let asked = 0
let answer: () => Response | Promise<Response>
let server: ReturnType<typeof Bun.serve>

beforeEach(() => {
  asked = 0
  globalThis.$fetch = ofetch as unknown as typeof $fetch
  server = Bun.serve({
    port: 0,
    fetch: () => {
      asked += 1
      return answer()
    },
  })
})
afterEach(async () => {
  globalThis.$fetch = realFetch
  await server.stop(true)
})

test('gives up on a model that never answers, without paying a second call', async () => {
  answer = () => new Promise<Response>(() => {})
  const error = await callGemini(server.url.href, {}, 50).catch((caught: unknown) => caught)
  expect(isTimeout(error)).toBe(true)
  expect(asked).toBe(1)
})

test('asks an overloaded model once more', async () => {
  answer = () => (asked === 1 ? new Response('busy', { status: 503 }) : Response.json({}))
  expect(await callGemini(server.url.href, {}, 1_000)).toEqual({})
  expect(asked).toBe(2)
})
