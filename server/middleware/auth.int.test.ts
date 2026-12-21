import { afterAll, beforeEach, describe, expect, mock, test } from 'bun:test'
import { OAuth2Client } from 'google-auth-library'
import { createApp, toWebHandler } from 'h3'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'
import { aGoogleKey, anIdToken } from '~/test/google-id-token'

const audience = 'https://app-server-1.europe-west3.run.app'
const scheduler = 'app-scheduler@app-polyforms.iam.gserviceaccount.com'
const deploy = 'app-deploy@app-polyforms.iam.gserviceaccount.com'

let settings: { adminCallers: string[]; selfUrl?: string; adminToken?: string } = {
  adminCallers: [],
}
mock.module('~/system/firebase', () => ({ db: fakeDb }))
mock.module('~/system/config/index', () => ({ config: () => settings }))

// Google's certificates are the test's key; the verification itself is the
// library's, on the client the middleware holds.
const google = aGoogleKey('google-1')
const realCerts = OAuth2Client.prototype.getFederatedSignonCertsAsync
OAuth2Client.prototype.getFederatedSignonCertsAsync = async () =>
  ({ certs: { [google.kid]: google.pem }, format: 'PEM' }) as Awaited<ReturnType<typeof realCerts>>
afterAll(() => {
  OAuth2Client.prototype.getFederatedSignonCertsAsync = realCerts
})

const { default: auth } = await import('~/middleware/auth')

const call = (path: string, authorization?: string) =>
  toWebHandler(
    createApp()
      .use(auth)
      .use(path, () => 'ran'),
  )(
    new Request(`http://localhost${path}`, {
      method: 'POST',
      headers: authorization ? { authorization } : {},
    }),
  )

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
  settings = { adminCallers: [scheduler, deploy], selfUrl: audience }
})

describe('the /admin/* gate', () => {
  test('lets the scheduler and the deploy account in with a Google ID token', async () => {
    const asScheduler = await call('/admin/example', `Bearer ${anIdToken(google)}`)
    expect(asScheduler.status).toBe(200)
    expect(await asScheduler.text()).toBe('ran')
    const asDeploy = await call('/admin/migrate', `Bearer ${anIdToken(google, { email: deploy })}`)
    expect(asDeploy.status).toBe(200)
  })

  test('reads no Firestore document', async () => {
    for (let run = 0; run < 3; run++)
      expect((await call('/admin/example', `Bearer ${anIdToken(google)}`)).status).toBe(200)
    expect(fake.docReads).toBe(0)
    expect(fake.queryReads).toBe(0)
  })

  test('refuses a token for another audience, another account, forged, or none', async () => {
    const otherAudience = anIdToken(google, { aud: 'https://elsewhere.run.app' })
    const someone = anIdToken(google, { email: 'someone@gmail.com' })
    const unverified = anIdToken(google, { email_verified: false })
    const forged = anIdToken(aGoogleKey('google-1'))
    for (const authorization of [
      undefined,
      `Bearer ${otherAudience}`,
      `Bearer ${someone}`,
      `Bearer ${unverified}`,
      `Bearer ${forged}`,
    ])
      expect((await call('/admin/migrate', authorization)).status).toBe(401)
  })

  test('refuses everybody on a server that knows no caller', async () => {
    settings = { adminCallers: [], selfUrl: audience }
    expect((await call('/admin/migrate', `Bearer ${anIdToken(google)}`)).status).toBe(401)
  })

  // Removed with the static token, once every caller mints ID tokens.
  test('still takes the static admin token while it is configured', async () => {
    settings = { ...settings, adminToken: 'static-admin-token' }
    expect((await call('/admin/migrate', 'Bearer static-admin-token')).status).toBe(200)
    expect((await call('/admin/migrate', 'Bearer another-token')).status).toBe(401)
  })

  test('refuses what was the static admin token', async () => {
    expect((await call('/admin/migrate', 'Bearer static-admin-token')).status).toBe(401)
  })
})
