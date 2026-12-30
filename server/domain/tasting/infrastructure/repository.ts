import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import type { TastingNote } from '~/domain/tasting/types'
import { db } from '~/system/firebase'
import { genericDataConverter, userBeverageRecordRepository } from '~/utils/firestore'

const base = userBeverageRecordRepository<TastingNote>('tasting')
export const {
  findAllByUser,
  findBy,
  findManyByBeverageIds,
  rememberKnown,
  revise,
  save,
  remove,
  removeAllByUser,
} = base

const tastings = () => db().collection('tasting').withConverter(genericDataConverter<TastingNote>())

// Only the favorited notes, queried as such — populates the per-request doc map
// so follow-up loaders (WineList favorites) never re-read them.
export const findFavoritesByUser = async (userId: UserId): Promise<TastingNote[]> => {
  const snap = await tastings().where('userId', '==', userId).where('favorite', '==', true).get()
  const notes = snap.docs.map((doc) => doc.data())
  base.remember(notes)
  return notes
}

// Server-side favorite count (1 aggregate read, 0 documents).
export const countFavoritesByUser = async (userId: UserId): Promise<number> => {
  const snap = await tastings()
    .where('userId', '==', userId)
    .where('favorite', '==', true)
    .count()
    .get()
  return snap.data().count
}

// The dashboard reuses the first page of favorites for its shelf, then continues
// only while looking for out-of-stock wines. Keep Firestore cursors in the repository.
export async function* dashboardPages(
  userId: UserId,
  kind: 'favorite' | 'rated',
  pageSize: number,
) {
  const personal = tastings().where('userId', '==', userId)
  const baseQuery =
    kind === 'favorite'
      ? personal.where('favorite', '==', true)
      : personal.where('rating', '>=', 4).orderBy('rating', 'desc')
  let size = pageSize
  let query = baseQuery.limit(size)
  while (true) {
    const { docs } = await query.get()
    const notes = docs.map((doc) => doc.data())
    base.remember(notes)
    yield notes
    const last = docs.at(-1)
    if (!last || docs.length < size) return
    // Grow after the cheap preview for accounts with many stocked favorites.
    size = 30
    query = baseQuery.startAfter(last).limit(size)
  }
}

// Only consumed tasting notes (Firestore's orderBy drops notes without
// consumedDate), backed by the (userId, consumedDate) composite index.
export const findConsumedByUser = async (
  userId: UserId,
  limit?: number,
): Promise<TastingNote[]> => {
  const query = tastings().where('userId', '==', userId).orderBy('consumedDate', 'desc')
  const snap = await (limit === undefined ? query : query.limit(limit)).get()
  const notes = snap.docs.map((doc) => doc.data())
  base.remember(notes)
  return notes
}

// Only the notes that name who the bottle was shared with, backed by the
// (userId, contacts) composite index. The app writes an empty list for a bottle
// tasted alone: it sorts before any other, and is neither read nor billed.
export const findSharedByUser = async (userId: UserId): Promise<TastingNote[]> => {
  const snap = await tastings()
    .where('userId', '==', userId)
    .where('contacts', '>', [])
    .orderBy('contacts')
    .get()
  const notes = snap.docs.map((doc) => doc.data())
  base.remember(notes)
  return notes
}

// Firestore caps an `in` filter at 30 values; a page of wines exceeds that.
const IN_CHUNK = 30

// Everyone's tasting of these bottles, whoever tasted them: the opinions a sheet
// shows. Whether the viewer may see those bottles was settled upstream.
export const findManyByBeverageIdsForAnyone = async (
  beverageIds: BeverageId[],
): Promise<TastingNote[]> => {
  if (beverageIds.length === 0) return []
  const chunks: BeverageId[][] = []
  for (let i = 0; i < beverageIds.length; i += IN_CHUNK)
    chunks.push(beverageIds.slice(i, i + IN_CHUNK))
  const snaps = await Promise.all(
    chunks.map((chunk) => tastings().where('beverageId', 'in', chunk).get()),
  )
  const notes = snaps.flatMap((snap) => snap.docs.map((doc) => doc.data()))
  base.remember(notes)
  return notes
}
