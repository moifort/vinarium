import { FieldValue } from 'firebase-admin/firestore'
import { freshQuota, noCredit } from '~/domain/quota/business-rules'
import type { MonthLookups, Quota, QuotaMonth, ScanCredit } from '~/domain/quota/types'
import { Count } from '~/domain/shared/primitives'
import type { Count as CountType, UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { evictFromRequestCache, memoizedPerRequest } from '~/system/request-cache'
import {
  compositeId,
  deleteAllOwnedBy,
  findUnderIdOrLegacy,
  genericDataConverter,
  transactionally,
} from '~/utils/firestore'

const quotas = () => db().collection('ai-quotas').withConverter(genericDataConverter<Quota>())

const credits = () =>
  db().collection('ai-credits').withConverter(genericDataConverter<ScanCredit>())

const lookups = () =>
  db().collection('ai-usage').withConverter(genericDataConverter<MonthLookups>())

// One document per account and per month, keyed deterministically: the month's
// quota is read by key, never by query, and last month's document is simply never
// read again — no purge, no scheduled job.
const quotaDocId = (userId: UserId, month: QuotaMonth) => compositeId(userId, month)
// Read where the current id holds nothing, and removed with it, until the
// migration that moves the quotas has run in production: a month read as fresh
// would hand out its scans again.
const legacyQuotaDocId = (userId: UserId, month: QuotaMonth) => `${userId}_${month}`

const cacheKey = (userId: UserId, month: QuotaMonth) => `quota:${userId}:${month}`

// One document per account, whose id IS the userId: a balance has no period, so
// there is nothing else to key it on.
const creditCacheKey = (userId: UserId) => `quota:credit:${userId}`

// Memoized for the request: the scan checks the quota before calling Gemini and
// records it after, and both must share the same single read.
export const findBy = (userId: UserId, month: QuotaMonth): Promise<Quota> =>
  memoizedPerRequest(cacheKey(userId, month), async () => {
    const id = quotaDocId(userId, month)
    const found = await findUnderIdOrLegacy(quotas(), [
      { id, legacyId: legacyQuotaDocId(userId, month) },
    ])
    // An absent document is a month nobody has spent anything in — the storage
    // boundary defaults it rather than making every caller handle absence.
    return found.get(id)?.data() ?? freshQuota(userId, month)
  })

// Spend against the month's counter, atomically. The read has to happen inside
// the transaction — the memoized one is the pre-call value the caller already
// checked the limit against, and reusing it is exactly how two scans landing
// together would both write "one spent" and record only one.
export const consume = async (
  userId: UserId,
  month: QuotaMonth,
  spend: (quota: Quota) => Quota,
): Promise<Quota> => {
  const ref = quotas().doc(quotaDocId(userId, month))
  const legacyRef = quotas().doc(legacyQuotaDocId(userId, month))
  const spent = await transactionally(async (tx) => {
    const doc = await tx.get(ref)
    const legacy = doc.exists ? undefined : await tx.get(legacyRef)
    // Same storage boundary as `findBy`: an absent document is a fresh month.
    const spent = spend(doc.data() ?? legacy?.data() ?? freshQuota(userId, month))
    tx.set(ref, spent)
    if (legacy?.exists) tx.delete(legacyRef)
    return spent
  })
  // Drop the memoized pre-write value so anything reading the quota later in the
  // same request (the `me` query alongside a scan) sees what was just spent.
  evictFromRequestCache(cacheKey(userId, month))
  return spent
}

// The scans the account was granted. Memoized for the same reason as the month's
// quota: the scan gate reads the balance before calling Gemini and the resolver
// reads it again to display it, on one read.
export const findCredit = (userId: UserId): Promise<ScanCredit> =>
  memoizedPerRequest(creditCacheKey(userId), async () => {
    const doc = await credits().doc(userId).get()
    return doc.data() ?? noCredit(userId)
  })

// Change the balance, atomically and for the same reason as `consume`: two
// scans landing together must spend two granted scans, not one.
export const reviseCredit = async (
  userId: UserId,
  spend: (credit: ScanCredit) => ScanCredit,
): Promise<ScanCredit> => {
  const ref = credits().doc(userId)
  const spent = await transactionally(async (tx) => {
    const doc = await tx.get(ref)
    const spent = spend(doc.data() ?? noCredit(userId))
    tx.set(ref, spent)
    return spent
  })
  evictFromRequestCache(creditCacheKey(userId))
  return spent
}

// An absent document is a month nobody has looked anything up in.
export const findLookups = async (month: QuotaMonth): Promise<CountType> => {
  const doc = await lookups().doc(month).get()
  return doc.data()?.webLookups ?? Count(0)
}

// Counted atomically and without a read: a merge of an increment is one write
// whatever lands concurrently, and it creates the month's document on its first
// lookup. Written through a raw reference, the increment sentinel is not a count.
export const countLookups = async (month: QuotaMonth, made: number): Promise<void> => {
  await db()
    .collection('ai-usage')
    .doc(month)
    .set({ month, webLookups: FieldValue.increment(made) }, { merge: true })
}

// Delete every monthly quota document the account has accrued, and its granted
// balance (account deletion). One doc per month, so the quotas are queried by
// userId rather than reconstructing keys; the balance is a single known key.
export const removeAllByUser = async (userId: UserId): Promise<void> => {
  await deleteAllOwnedBy(quotas(), userId, [credits().doc(userId)])
  evictFromRequestCache(creditCacheKey(userId))
}
