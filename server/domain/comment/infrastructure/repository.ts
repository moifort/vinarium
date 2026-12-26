import type { QueryDocumentSnapshot, WriteBatch } from 'firebase-admin/firestore'
import type { BeverageId } from '~/domain/beverage/types'
import { commentIdOf } from '~/domain/comment/primitives'
import type { Comment } from '~/domain/comment/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { evictFromRequestCache, memoizedPerRequest } from '~/system/request-cache'
import {
  deleteAllOwnedBy,
  deleteInBatches,
  findUnderIdOrLegacy,
  genericDataConverter,
} from '~/utils/firestore'

const BY_BEVERAGE_CACHE_KEY = 'comments:byBeverage'
const byBeverageMap = () =>
  memoizedPerRequest(BY_BEVERAGE_CACHE_KEY, () => new Map<BeverageId, Comment[]>())

export const rememberKnownByBeverageIds = (
  beverageIds: readonly BeverageId[],
  items: readonly Comment[],
) => {
  const map = byBeverageMap()
  const grouped = new Map<BeverageId, Comment[]>(beverageIds.map((id) => [id, []]))
  for (const item of items) grouped.get(item.beverageId)?.push(item)
  for (const [id, list] of grouped) map.set(id, list)
}

// One document per person and per bottle, keyed by its id, `commentIdOf`.
const comments = () => db().collection('comments').withConverter(genericDataConverter<Comment>())

// Read where the current id holds nothing, and removed with it, until the
// migration that moves the comments has run in production.
const legacyCommentDocId = (userId: UserId, beverageId: BeverageId) => `${userId}_${beverageId}`

// A comment rewritten before the migration moved it answers once, as written
// last: under its current id.
const latestPerAuthor = (docs: QueryDocumentSnapshot<Comment>[]): Comment[] => {
  const byKey = new Map<string, Comment>()
  for (const doc of docs) {
    const comment = doc.data()
    const key = commentIdOf(comment.userId, comment.beverageId)
    if (!byKey.has(key) || doc.id === key) byKey.set(key, comment)
  }
  return [...byKey.values()]
}

// Firestore caps an `in` filter at 30 values; a page of wines exceeds that.
const IN_CHUNK = 30

export const findOwn = async (
  userId: UserId,
  beverageId: BeverageId,
): Promise<Comment | undefined> => {
  const id = commentIdOf(userId, beverageId)
  const found = await findUnderIdOrLegacy(comments(), [
    { id, legacyId: legacyCommentDocId(userId, beverageId) },
  ])
  return found.get(id)?.data()
}

// Keyed on the bottle alone, never on the viewer: a housemate's bottle in the
// shared cellar shows everyone's comment, and whether the viewer may see that
// bottle at all was settled upstream.
export const findManyByBeverageIds = async (beverageIds: BeverageId[]): Promise<Comment[]> => {
  if (beverageIds.length === 0) return []
  const map = byBeverageMap()
  const missing = [...new Set(beverageIds)].filter((id) => !map.has(id))
  if (missing.length > 0) {
    const chunks: BeverageId[][] = []
    for (let i = 0; i < missing.length; i += IN_CHUNK) chunks.push(missing.slice(i, i + IN_CHUNK))
    const snaps = await Promise.all(
      chunks.map((chunk) => comments().where('beverageId', 'in', chunk).get()),
    )
    const fetched = latestPerAuthor(snaps.flatMap((snap) => snap.docs))
    rememberKnownByBeverageIds(missing, fetched)
  }
  return [...new Set(beverageIds)].flatMap((id) => map.get(id) ?? [])
}

export const findAllByUser = async (userId: UserId): Promise<Comment[]> => {
  const snap = await comments().where('userId', '==', userId).get()
  return latestPerAuthor(snap.docs)
}

export const save = async (comment: Comment, batch?: WriteBatch): Promise<Comment> => {
  const ref = comments().doc(comment.id)
  if (batch) batch.set(ref, comment)
  else await ref.set(comment)
  byBeverageMap().delete(comment.beverageId)
  return comment
}

// Under the legacy id too, or a comment the migration had not moved yet would
// come back.
export const remove = async (
  userId: UserId,
  beverageId: BeverageId,
  batch?: WriteBatch,
): Promise<void> => {
  const refs = [commentIdOf(userId, beverageId), legacyCommentDocId(userId, beverageId)].map((id) =>
    comments().doc(id),
  )
  for (const ref of refs) {
    if (batch) batch.delete(ref)
    else await ref.delete()
  }
  byBeverageMap().delete(beverageId)
}

export const removeAllByBeverage = async (
  beverageId: BeverageId,
  batch?: WriteBatch,
): Promise<void> => {
  const snap = await comments().where('beverageId', '==', beverageId).select().get()
  if (batch) for (const doc of snap.docs) batch.delete(doc.ref)
  else await deleteInBatches(snap.docs.map((doc) => doc.ref))
  byBeverageMap().delete(beverageId)
}

export const removeAllByUser = async (userId: UserId): Promise<void> => {
  await deleteAllOwnedBy(comments(), userId)
  evictFromRequestCache(BY_BEVERAGE_CACHE_KEY)
}
