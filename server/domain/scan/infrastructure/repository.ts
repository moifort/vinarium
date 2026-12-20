import type {
  CachedEnrichment,
  CachedScanResult,
  DetectionDay,
  ImageHash,
  ScanLanguage,
} from '~/domain/scan/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import { deleteInBatches, genericDataConverter, transactionally } from '~/utils/firestore'

const cache = () =>
  db().collection('scan-cache').withConverter(genericDataConverter<CachedScanResult>())

const enrichmentCache = () =>
  db().collection('scan-enrichment-cache').withConverter(genericDataConverter<CachedEnrichment>())

// One cache entry per (image, language): the document id folds the language in so
// the same label scanned in two languages stays two separate entries. Entries
// written before multi-language support carry the bare hash (French) and are
// simply never hit again once callers send a language suffix.
const cacheId = (imageHash: ImageHash, language: ScanLanguage) => `${imageHash}_${language}`

export const findBy = async (
  imageHash: ImageHash,
  language: ScanLanguage,
): Promise<CachedScanResult | null> => {
  const doc = await cache().doc(cacheId(imageHash, language)).get()
  return doc.data() ?? null
}

export const save = async (entry: CachedScanResult): Promise<CachedScanResult> => {
  await cache().doc(cacheId(entry.imageHash, entry.language)).set(entry)
  return entry
}

export const findEnrichmentBy = async (
  key: ImageHash,
  language: ScanLanguage,
): Promise<CachedEnrichment | null> => {
  const doc = await enrichmentCache().doc(cacheId(key, language)).get()
  return doc.data() ?? null
}

export const saveEnrichment = async (entry: CachedEnrichment): Promise<CachedEnrichment> => {
  await enrichmentCache().doc(cacheId(entry.key, entry.language)).set(entry)
  return entry
}

const detections = () =>
  db().collection('scan-detections').withConverter(genericDataConverter<DetectionDay>())

// One document per account and per day, keyed deterministically like the
// monthly quota: yesterday's document is never read again.
const detectionDocId = (userId: UserId, day: string) => `${userId}_${day}`

// Counts one more multi-bottle photo on the day, inside a transaction so two
// photos sent together count two, and returns the day's total.
export const countDetection = async (userId: UserId, day: string): Promise<number> => {
  const ref = detections().doc(detectionDocId(userId, day))
  return transactionally(async (tx) => {
    const doc = await tx.get(ref)
    const detections = (doc.data()?.detections ?? 0) + 1
    tx.set(ref, { userId, day, detections })
    return detections
  })
}

export const removeDetectionsOf = async (userId: UserId): Promise<void> => {
  const snap = await detections().where('userId', '==', userId).select().get()
  await deleteInBatches(snap.docs.map((doc) => doc.ref))
}
