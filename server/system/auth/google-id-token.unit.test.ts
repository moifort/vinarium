import { describe, expect, test } from 'bun:test'
import { admitAdminCaller } from '~/system/auth/google-id-token'
import { aGoogleClient, aGoogleKey, anIdToken } from '~/test/google-id-token'

// Google's own verifying client runs for real; only its certificate endpoint
// answers with a key the test signs with.
const audience = 'https://app-server-1.europe-west3.run.app'
const scheduler = 'app-scheduler@app-polyforms.iam.gserviceaccount.com'
const deploy = 'app-deploy@app-polyforms.iam.gserviceaccount.com'
const callers = [scheduler, deploy]

const google = aGoogleKey('google-1')

const admit = (authorization: string | undefined, options: { callers?: string[] } = {}) =>
  admitAdminCaller({
    authorization,
    audience,
    callers: options.callers ?? callers,
    client: aGoogleClient([google]).client,
  })
const bearer = (token: string) => `Bearer ${token}`

describe('admitAdminCaller', () => {
  test('admits a token Google signed for an allowed account and this audience', async () => {
    expect(await admit(bearer(anIdToken(google)))).toEqual({ email: scheduler })
    expect(await admit(bearer(anIdToken(google, { email: deploy })))).toEqual({ email: deploy })
    expect(await admit(bearer(anIdToken(google, { email: deploy.toUpperCase() })))).toEqual({
      email: deploy,
    })
  })

  test('accepts the issuer written without its scheme', async () => {
    expect(await admit(bearer(anIdToken(google, { iss: 'accounts.google.com' })))).toEqual({
      email: scheduler,
    })
  })

  test('refuses a token signed by any other key, even under a known key id', async () => {
    expect(await admit(bearer(anIdToken(aGoogleKey('google-1'))))).toBe('invalid-token')
    expect(await admit(bearer(anIdToken(aGoogleKey('unknown'))))).toBe('invalid-token')
  })

  test('refuses a token whose payload was changed after signing', async () => {
    const [head, , signature] = anIdToken(google, { email: 'someone@gmail.com' }).split('.')
    const [, body] = anIdToken(google).split('.')
    expect(await admit(bearer(`${head}.${body}.${signature}`))).toBe('invalid-token')
  })

  test('refuses what is not a token', async () => {
    expect(await admit(bearer('a.b'))).toBe('invalid-token')
    expect(await admit(bearer('not.json.at-all'))).toBe('invalid-token')
  })

  test('refuses another issuer, another audience, an expired or future token', async () => {
    const now = Math.floor(Date.now() / 1000)
    for (const claims of [
      { iss: 'https://evil.example' },
      { aud: 'https://elsewhere.run.app' },
      { iat: now - 7200, exp: now - 3600 },
      { iat: now + 3600, exp: now + 7200 },
    ])
      expect(await admit(bearer(anIdToken(google, claims)))).toBe('invalid-token')
  })

  test('refuses an unverified email, an unknown account, a token without email', async () => {
    expect(await admit(bearer(anIdToken(google, { email_verified: false })))).toBe(
      'unverified-email',
    )
    expect(await admit(bearer(anIdToken(google, { email: 'someone@gmail.com' })))).toBe(
      'caller-not-allowed',
    )
    expect(await admit(bearer(anIdToken(google, { email: undefined })))).toBe('caller-not-allowed')
  })

  test('asks for a bearer', async () => {
    expect(await admit(undefined)).toBe('missing-token')
    expect(await admit('Basic eDp5')).toBe('missing-token')
  })

  test('lets nobody in on a server that knows no audience or no caller', async () => {
    const token = bearer(anIdToken(google))
    const { client } = aGoogleClient([google])
    expect(
      await admitAdminCaller({ authorization: token, audience: undefined, callers, client }),
    ).toBe('not-configured')
    expect(await admit(token, { callers: [] })).toBe('not-configured')
  })

  test('tells unreachable certificates apart from a wrong token', async () => {
    const { client } = aGoogleClient('unreachable')
    expect(
      await admitAdminCaller({
        authorization: bearer(anIdToken(google)),
        audience,
        callers,
        client,
      }),
    ).toBe('certificates-unavailable')
  })

  test('reads Google’s certificates once for many tokens', async () => {
    const { client, fetches } = aGoogleClient([google])
    for (let run = 0; run < 3; run++)
      expect(
        await admitAdminCaller({
          authorization: bearer(anIdToken(google)),
          audience,
          callers,
          client,
        }),
      ).toEqual({ email: scheduler })
    expect(fetches.count).toBe(1)
  })
})
