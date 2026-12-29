import type {
  CachedEnrichment,
  CachedScanResult,
  DetectionDay,
  ImageHash,
  ScanLanguage,
} from '~/domain/scan/types'
import type { UserId } from '~/domain/shared/types'
import { db } from '~/system/firebase'
import {
  compositeId,
  deleteAllOwnedBy,
  findUnderIdOrLegacy,
  genericDataConverter,
  transactionally,
  withoutAbsentFields,
} from '~/utils/firestore'

const cache = () =>
  db().collection('scan-cache').withConverter(genericDataConverter<CachedScanResult>())

const enrichmentCache = () =>
  db().collection('scan-enrichment-cache').withConverter(genericDataConverter<CachedEnrichment>())

// One cache entry per (image, language): the document id folds the language in so
// the same label scanned in two languages stays two separate entries. Entries
// written before multi-language support carry the bare hash (French) and are
// simply never hit again once callers send a language suffix.
const cacheId = (imageHash: ImageHash, language: ScanLanguage) => compositeId(imageHash, language)
// Read where the current id holds nothing until the migration that moves the
// entries has run in production: a miss pays the model again.
const legacyCacheId = (imageHash: ImageHash, language: ScanLanguage) => `${imageHash}_${language}`
const cachePair = (imageHash: ImageHash, language: ScanLanguage) => ({
  id: cacheId(imageHash, language),
  legacyId: legacyCacheId(imageHash, language),
})

export const findBy = async (
  imageHash: ImageHash,
  language: ScanLanguage,
): Promise<CachedScanResult | undefined> => {
  const found = await findUnderIdOrLegacy(cache(), [cachePair(imageHash, language)])
  return found.get(cacheId(imageHash, language))?.data()
}

// A label leaves out most fields, and Firestore refuses a document holding an
// `undefined`: unpruned, the entry was never kept and the same photo paid again.
export const save = async (entry: CachedScanResult): Promise<CachedScanResult> => {
  await cache().doc(cacheId(entry.imageHash, entry.language)).set(withoutAbsentFields(entry))
  return entry
}

export const findEnrichmentBy = async (
  key: ImageHash,
  language: ScanLanguage,
): Promise<CachedEnrichment | undefined> => {
  const found = await findUnderIdOrLegacy(enrichmentCache(), [cachePair(key, language)])
  return found.get(cacheId(key, language))?.data()
}

export const saveEnrichment = async (entry: CachedEnrichment): Promise<CachedEnrichment> => {
  await enrichmentCache().doc(cacheId(entry.key, entry.language)).set(withoutAbsentFields(entry))
  return entry
}

const detections = () =>
  db().collection('scan-detections').withConverter(genericDataConverter<DetectionDay>())

// One document per account and per day, keyed deterministically like the
// monthly quota: yesterday's document is never read again.
const detectionDocId = (userId: UserId, day: string) => compositeId(userId, day)
// Read where the current id holds nothing, and removed with it, until the
// migration that moves the days has run in production.
const legacyDetectionDocId = (userId: UserId, day: string) => `${userId}_${day}`

// Counts one more multi-bottle photo on the day, inside a transaction so two
// photos sent together count two, and returns the day's total.
export const countDetection = async (userId: UserId, day: string): Promise<number> => {
  const ref = detections().doc(detectionDocId(userId, day))
  const legacyRef = detections().doc(legacyDetectionDocId(userId, day))
  return transactionally(async (tx) => {
    const doc = await tx.get(ref)
    const legacy = doc.exists ? undefined : await tx.get(legacyRef)
    const detections = ((doc.data() ?? legacy?.data())?.detections ?? 0) + 1
    tx.set(ref, { userId, day, detections })
    if (legacy?.exists) tx.delete(legacyRef)
    return detections
  })
}

export const removeDetectionsOf = async (userId: UserId): Promise<void> => {
  await deleteAllOwnedBy(detections(), userId)
}
