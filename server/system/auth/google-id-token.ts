// Who may call `/admin/*`: a Google-signed OIDC ID token minted for one of the
// accounts named in `NITRO_ADMIN_CALLERS` (the scheduler's invoker account, the
// deploy account), for this function's own URL. Cloud Scheduler, Cloud Tasks and
// the Deploy workflow mint one per call, so no secret sits in their configuration.
//
// The token itself is checked by Google's own library, `OAuth2Client.verifyIdToken`:
// signature against Google's certificates (cached for as long as Google's
// Cache-Control says), issuer, audience, issue and expiry times. This layer adds
// what makes the caller one of ours: a verified email, on the allowed list. No
// Firestore read, no network call per request beyond the certificates' refresh.
import type { OAuth2Client, TokenPayload } from 'google-auth-library'

/** One client per instance, loaded on the first `/admin/*` call so regular user
 *  traffic pays nothing for `google-auth-library`, while its certificate cache
 *  still outlives a request. */
let googleClient: OAuth2Client | undefined

const defaultGoogleClient = async (): Promise<OAuth2Client> => {
  if (!googleClient) {
    const { OAuth2Client: Client } = await import('google-auth-library')
    googleClient = new Client()
  }
  return googleClient
}

/** Prefix of the library's error when Google's certificates cannot be fetched. */
const CERTIFICATES_UNAVAILABLE = 'Failed to retrieve verification certificates'

export type AdminCallerRejection =
  | 'not-configured'
  | 'missing-token'
  | 'invalid-token'
  | 'certificates-unavailable'
  | 'unverified-email'
  | 'caller-not-allowed'

/** Whether a request to `/admin/*` comes from an allowed caller. `not-configured`
 *  when this server knows no audience or no caller (a dev server): nobody gets
 *  in. `certificates-unavailable` when Google's certificates could not be read,
 *  apart from a token that is simply wrong. */
export const admitAdminCaller = async ({
  authorization,
  audience,
  callers,
  client,
}: {
  authorization: string | undefined
  audience: string | undefined
  callers: string[]
  client?: Pick<OAuth2Client, 'verifyIdToken'>
}): Promise<{ email: string } | AdminCallerRejection> => {
  if (!audience || callers.length === 0) return 'not-configured'
  const idToken = authorization?.startsWith('Bearer ') ? authorization.slice(7) : undefined
  if (!idToken) return 'missing-token'

  const verifier = client ?? (await defaultGoogleClient())
  let payload: TokenPayload | undefined
  try {
    payload = (await verifier.verifyIdToken({ idToken, audience })).getPayload()
  } catch (error) {
    return error instanceof Error && error.message.startsWith(CERTIFICATES_UNAVAILABLE)
      ? 'certificates-unavailable'
      : 'invalid-token'
  }
  if (!payload) return 'invalid-token'
  if (payload.email_verified !== true) return 'unverified-email'
  const email = payload.email?.trim().toLowerCase()
  if (!email || !callers.includes(email)) return 'caller-not-allowed'
  return { email }
}
