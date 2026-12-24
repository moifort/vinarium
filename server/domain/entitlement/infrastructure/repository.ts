import type { AppAccountToken, Entitlement } from '~/domain/entitlement/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { evictFromRequestCache, memoizedPerRequest } from '~/system/request-cache'
import { genericDataConverter, transactionally, withoutAbsentFields } from '~/utils/firestore'

const entitlements = () =>
  db().collection('entitlements').withConverter(genericDataConverter<Entitlement>())

const cacheKey = (userId: UserId) => `entitlement:${userId}`

// Keyed by account: one entitlement each, a renewal overwriting it in place.
// Memoized because the plan is read by the scan gate and again by the `quota`
// query — one read per request, not two.
export const findBy = (userId: UserId): Promise<Entitlement | undefined> =>
  memoizedPerRequest(cacheKey(userId), async () => {
    const doc = await entitlements().doc(userId).get()
    return doc.data()
  })

// The webhook's way in: Apple's notification names the account only through the
// account token it carries, and that derivation is one-way. A single-field
// equality query, which Firestore indexes on its own.
export const findByAppAccountToken = async (
  token: AppAccountToken,
): Promise<Entitlement | undefined> => {
  const snap = await entitlements().where('appAccountToken', '==', token).limit(1).get()
  return snap.docs[0]?.data()
}

// Entitlements whose expiry is on or after `since`: covers every active
// subscriber plus any subscription or free trial started since `since` (since
// `expiresAt >= startedAt`), skipping historically churned accounts.
export const findRelevantSince = async (since: Date): Promise<Entitlement[]> => {
  const snap = await entitlements().where('expiresAt', '>=', since).get()
  return snap.docs.map((doc) => doc.data())
}

// Read and rewritten in one transaction: the app's sync and Apple's notification of
// one same renewal arrive together. A revision that answers the stored entitlement
// writes nothing.
export const revise = async (
  userId: UserId,
  revision: (stored: Entitlement | undefined) => Entitlement,
): Promise<Entitlement> => {
  const ref = entitlements().doc(userId)
  const entitlement = await transactionally(async (tx) => {
    const stored = (await tx.get(ref)).data()
    const revised = revision(stored)
    // Full `set`, never a merge: an omitted key erases the stored field, which is
    // what an absent `revokedAt` means (a refund reversed is Premium restored).
    if (revised !== stored) tx.set(ref, withoutAbsentFields(revised))
    return revised
  })
  evictFromRequestCache(cacheKey(userId))
  return entitlement
}

// Drop the account's stored entitlement (account deletion). This only forgets our
// record of the purchase; Apple still owns the subscription's lifecycle, so an
// active subscription keeps renewing until cancelled in the App Store. Idempotent.
export const remove = async (userId: UserId): Promise<void> => {
  await entitlements().doc(userId).delete()
  evictFromRequestCache(cacheKey(userId))
}
