import type { DashboardProjection, DashboardStamp } from '~/domain/dashboard/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { deleteInBatches, genericDataConverter } from '~/utils/firestore'

const projections = () =>
  db()
    .collection('dashboard-projections')
    .withConverter(genericDataConverter<DashboardProjection>())
const stamps = () =>
  db().collection('dashboard-stamps').withConverter(genericDataConverter<DashboardStamp>())

export const projectionId = (scopeKey: string, userId: UserId) => `${scopeKey}_${userId}`

// Read the viewer's cached dashboard and its scope's change stamp in one
// round trip (two keyed doc reads).
export const findProjectionAndStamp = async (
  scopeKey: string,
  userId: UserId,
): Promise<{ projection: DashboardProjection | null; stamp: DashboardStamp | null }> => {
  const [projSnap, stampSnap] = await db().getAll(
    projections().doc(projectionId(scopeKey, userId)),
    stamps().doc(scopeKey),
  )
  return {
    projection: (projSnap.data() as DashboardProjection | undefined) ?? null,
    stamp: (stampSnap.data() as DashboardStamp | undefined) ?? null,
  }
}

export const saveProjection = async (projection: DashboardProjection): Promise<void> => {
  await projections().doc(projectionId(projection.scopeKey, projection.userId)).set(projection)
}

export const saveStamp = async (stamp: DashboardStamp): Promise<void> => {
  await stamps().doc(stamp.scopeKey).set(stamp)
}

export const removeAllForUser = async (userId: UserId, soloScopeKey: string): Promise<void> => {
  const snap = await projections().where('userId', '==', userId).select().get()
  await Promise.all([
    deleteInBatches(snap.docs.map((doc) => doc.ref)),
    stamps().doc(soloScopeKey).delete(),
  ])
}
