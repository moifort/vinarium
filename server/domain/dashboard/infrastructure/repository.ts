import type {
  DashboardProjection,
  DashboardStamp,
  MerchantCatalogRecord,
} from '~/domain/dashboard/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { compositeId, deleteAllOwnedBy, genericDataConverter } from '~/utils/firestore'

const projections = () =>
  db()
    .collection('dashboard-projections')
    .withConverter(genericDataConverter<DashboardProjection>())
const stamps = () =>
  db().collection('dashboard-stamps').withConverter(genericDataConverter<DashboardStamp>())
const merchantCatalogs = () =>
  db().collection('merchant-catalogs').withConverter(genericDataConverter<MerchantCatalogRecord>())

const merchantCatalogDocId = (key: string) => key.replace(/ /g, '-')

export const findMerchantCatalog = async (
  key: string,
): Promise<MerchantCatalogRecord | undefined> => {
  const snap = await merchantCatalogs().doc(merchantCatalogDocId(key)).get()
  return snap.data()
}

export const saveMerchantCatalog = async (record: MerchantCatalogRecord): Promise<void> => {
  await merchantCatalogs().doc(merchantCatalogDocId(record.key)).set(record)
}

// No legacy read: a projection is a read model, and one the 0011 migration has
// not moved yet is worked out again on its next opening.
export const projectionId = (scopeKey: string, userId: UserId) => compositeId(scopeKey, userId)

// Read the viewer's cached dashboard and its scope's change stamp in one
// round trip (two keyed doc reads).
export const findProjectionAndStamp = async (
  scopeKey: string,
  userId: UserId,
): Promise<{ projection?: DashboardProjection; stamp?: DashboardStamp }> => {
  const [projSnap, stampSnap] = await db().getAll(
    projections().doc(projectionId(scopeKey, userId)),
    stamps().doc(scopeKey),
  )
  return {
    projection: projSnap.data() as DashboardProjection | undefined,
    stamp: stampSnap.data() as DashboardStamp | undefined,
  }
}

export const saveProjection = async (projection: DashboardProjection): Promise<void> => {
  await projections().doc(projectionId(projection.scopeKey, projection.userId)).set(projection)
}

export const saveStamp = async (stamp: DashboardStamp): Promise<void> => {
  await stamps().doc(stamp.scopeKey).set(stamp)
}

export const removeAllByUser = async (userId: UserId, soloScopeKey: string): Promise<void> => {
  await deleteAllOwnedBy(projections(), userId, [stamps().doc(soloScopeKey)])
}
