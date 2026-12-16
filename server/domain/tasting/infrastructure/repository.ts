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

// Bounded slice of favorites for the dashboard preview — never reads beyond the cap.
export const findTopFavoritesByUser = async (
  userId: UserId,
  limit: number,
): Promise<TastingNote[]> => {
  const snap = await tastings()
    .where('userId', '==', userId)
    .where('favorite', '==', true)
    .limit(limit)
    .get()
  const notes = snap.docs.map((doc) => doc.data())
  base.remember(notes)
  return notes
}

// Only consumed tasting notes (Firestore's orderBy drops notes without
// consumedDate), backed by the (userId, consumedDate) composite index.
export const findConsumedByUser = async (userId: UserId): Promise<TastingNote[]> => {
  const snap = await tastings().where('userId', '==', userId).orderBy('consumedDate', 'desc').get()
  const notes = snap.docs.map((doc) => doc.data())
  base.remember(notes)
  return notes
}
