import type { DecodedIdToken } from 'firebase-admin/auth'
import { createError, defineEventHandler, getHeader } from 'h3'
import { UserId } from '~/domain/shared/primitives'
import { type ReaderRefusal, readerRefusalOf } from '~/system/auth/firebase-id-token'
import { admitAdminCaller } from '~/system/auth/google-id-token'
import { isSignInAllowed } from '~/system/auth/password-sign-in'
import { config } from '~/system/config'
import * as firebase from '~/system/firebase'
import { createLogger } from '~/system/logger'
import { ensureDomainsInstrumented } from '~/system/sentry/runtime'
import { warmApollo } from '~/utils/apollo'

const logger = createLogger('auth')

/** One line per refusal, with its reason alone: never the token, the account nor the
 *  library's message, which may quote a claim. */
const refuseReader = (reason: ReaderRefusal | 'sign-in-not-allowed', statusMessage: string) => {
  logger.info('reader refused', { reason })
  return createError({ statusCode: 401, statusMessage })
}

export default defineEventHandler(async (event) => {
  const path = event.path ?? ''

  // Admin endpoints: a Google ID token minted for one of the allowed service
  // accounts (Cloud Scheduler, the Deploy workflow), never a Firebase user.
  if (path.startsWith('/admin/')) {
    const authorization = getHeader(event, 'authorization')
    const { adminCallers, selfUrl } = config()
    const verdict = await admitAdminCaller({
      authorization,
      audience: selfUrl,
      callers: adminCallers,
    })
    if (typeof verdict === 'string') {
      // Google's certificates unreachable is ours to see; a wrong token is the
      // internet knocking, logged without reaching Sentry.
      if (verdict === 'certificates-unavailable')
        logger.warn('admin caller not verifiable', { path, verdict })
      else logger.info('admin caller refused', { path, verdict })
      throw createError({ statusCode: 401, statusMessage: 'Unauthorized' })
    }
    // (`?.`: the tests mock ~/system/firebase with `db` alone.)
    await Promise.all([firebase.ensureFirebase?.(), ensureDomainsInstrumented()])
    return
  }

  // Public app configuration: read by the update gate, possibly signed out.
  if (path === '/app-config' || path.startsWith('/app-config?')) return

  // App Store Server Notifications. Apple calls this with no bearer token of
  // ours; its proof of origin is the JWS signature on the payload, which the
  // route verifies against Apple's root certificates before acting on anything.
  if (path.startsWith('/apple/notifications')) {
    await firebase.ensureFirebase?.()
    return
  }

  // Development object store: the signed URL is the credential, exactly as it is
  // on the real bucket, and the routes behind it only exist in a dev build.
  if (import.meta.dev && path.startsWith('/dev/storage/')) return

  // Everything else (incl. /graphql): require a valid Firebase ID token.
  const auth = getHeader(event, 'authorization')

  // Dev-only: let a browser reach Apollo Sandbox without a Firebase token.
  // import.meta.dev is compile-time, so this block is tree-shaken out of prod builds.
  if (import.meta.dev && !auth) {
    const devUserId = config().devUserId
    if (!devUserId)
      throw createError({
        statusCode: 401,
        statusMessage: 'Dev auth bypass needs NITRO_DEV_USER_ID in .env (a Firebase UID)',
      })
    await firebase.ensureFirebase?.()
    event.context.userId = UserId(devUserId)
    return
  }

  const token = auth?.startsWith('Bearer ') ? auth.slice(7) : null
  if (!token) throw refuseReader('missing-token', 'Missing bearer token')

  // Overlap the GraphQL schema and Apollo's startup with Firebase Auth's certificate fetch.
  if (path === '/graphql' || path.startsWith('/graphql?')) warmApollo()

  const [, { getAuth }] = await Promise.all([
    firebase.ensureFirebase?.(),
    import('firebase-admin/auth'),
  ])

  let decoded: DecodedIdToken
  try {
    decoded = await getAuth().verifyIdToken(token)
  } catch (error) {
    throw refuseReader(readerRefusalOf(error), 'Invalid token')
  }
  const allowed = isSignInAllowed({
    provider: decoded.firebase?.sign_in_provider,
    email: decoded.email,
    testUserEmails: config().testUserEmails,
  })
  if (!allowed) throw refuseReader('sign-in-not-allowed', 'Sign-in method not allowed')
  event.context.userId = UserId(decoded.uid)
})

declare module 'h3' {
  interface H3EventContext {
    userId?: ReturnType<typeof UserId>
  }
}
