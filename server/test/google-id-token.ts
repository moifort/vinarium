import { generateKeyPairSync, type KeyObject, sign } from 'node:crypto'
import { OAuth2Client } from 'google-auth-library'

/** A signing key standing in for one of Google's, with its public PEM. */
export const aGoogleKey = (kid = 'test-key') => {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 })
  return { kid, privateKey, pem: publicKey.export({ format: 'pem', type: 'spki' }).toString() }
}

/** An ID token as Google mints one for a service account, signed with `key`. */
export const anIdToken = (
  key: { kid: string; privateKey: KeyObject },
  claims: Record<string, unknown> = {},
) => {
  const now = Math.floor(Date.now() / 1000)
  const encode = (part: unknown) => Buffer.from(JSON.stringify(part)).toString('base64url')
  const head = encode({ alg: 'RS256', kid: key.kid, typ: 'JWT' })
  const body = encode({
    iss: 'https://accounts.google.com',
    aud: 'https://app-server-1.europe-west3.run.app',
    sub: '1234567890',
    email: 'app-scheduler@app-polyforms.iam.gserviceaccount.com',
    email_verified: true,
    iat: now,
    exp: now + 3600,
    ...claims,
  })
  const signature = sign('RSA-SHA256', Buffer.from(`${head}.${body}`), key.privateKey)
  return `${head}.${body}.${signature.toString('base64url')}`
}

/** Google's real verifying client, whose certificate endpoint answers with the
 *  given keys (or fails), counting how often it is asked. */
export const aGoogleClient = (keys: { kid: string; pem: string }[] | 'unreachable') => {
  const fetches = { count: 0 }
  const client = new OAuth2Client()
  // The certificate request alone is answered here; the verification is the library's.
  client.transporter.request = (async () => {
    fetches.count++
    if (keys === 'unreachable') throw new Error('connect ECONNREFUSED')
    return {
      data: Object.fromEntries(keys.map(({ kid, pem }) => [kid, pem])),
      headers: new Headers({ 'cache-control': 'public, max-age=21600' }),
    }
  }) as unknown as typeof client.transporter.request
  return { client, fetches }
}
