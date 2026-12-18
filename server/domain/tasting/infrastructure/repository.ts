import type { UserId } from '~/domain/shared/types'
import type { TastingNote } from '~/domain/tasting/types'
import { db } from '~/system/firebase'
import { genericDataConverter, userBeverageRecordRepository } from '~/utils/firestore'

const base = userBeverageRecordRepository<TastingNote>('tasting')
export const { findAllByUser, findBy, findManyByBeverageIds, save, remove, removeAllByUser } = base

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
export const findConsumedByUser = async (userId: UserId): Promise<TastingNote[]> => {
  const snap = await tastings().where('userId', '==', userId).orderBy('consumedDate', 'desc').get()
  const notes = snap.docs.map((doc) => doc.data())
  base.remember(notes)
  return notes
}
