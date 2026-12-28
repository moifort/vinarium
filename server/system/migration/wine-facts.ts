import type { DocumentReference, Firestore } from 'firebase-admin/firestore'
import { chunk } from 'lodash-es'
import type {
  Appellation,
  BeverageName,
  BeverageType,
  Celsius,
  Classification,
  Cuvee,
  DrinkWindow,
  GrapeVariety,
  Producer,
  WineColor,
} from '~/domain/beverage/types'
import { normalizedForSearch, wordTokens } from '~/domain/search/tokens'
import type { Country, Percentage, Region, Year } from '~/domain/shared/types'
import { createLogger } from '~/system/logger'
import type { MigrationResult } from '~/system/migration/types'

const log = createLogger('migration')

// The published facts of one wine, written by the nightly data catch-up
// (docs/ops/data-catch-up.md). Keyed by the wine, never by a record or its owner:
// this repository is public.
export type WineFacts = {
  // A part left out here must be missing from the record too: a bottle without a
  // vintage never takes the facts of a dated one.
  wine: {
    beverageType: BeverageType
    name: BeverageName
    producer?: Producer
    cuvee?: Cuvee
    vintage?: Year
    color?: WineColor
  }
  /** The public pages the values were read on. */
  sources: [string, ...string[]]
  facts: {
    region?: Region
    country?: Country
    alcoholContent?: Percentage
  }
  /** Written on a wine only: no other beverage carries these. */
  wineFacts?: {
    appellation?: Appellation
    classification?: Classification
    grapeVarieties?: GrapeVariety[]
    drinkWindow?: DrinkWindow
    servingTemperature?: Celsius
  }
}

type Raw = Record<string, unknown>

// The read models of a cellar, rebuilt when their stamp is newer than they are.
const STAMPS = ['library-stamps', 'dashboard-stamps', 'cellar-stamps'] as const

const isMissing = (value: unknown) =>
  value === undefined || value === null || (Array.isArray(value) && value.length === 0)

// Firestore refuses an undefined value, even deep: a drink window open on one side
// is written with that side alone, and an empty one is not written.
const written = (value: unknown): unknown => {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) return value
  const parts = Object.entries(value).filter(([, part]) => !isMissing(part))
  return parts.length === 0 ? undefined : Object.fromEntries(parts)
}

const missingFrom = (record: Raw, facts: Raw = {}): Raw =>
  Object.fromEntries(
    Object.entries(facts)
      .map(([field, value]) => [field, written(value)] as const)
      .filter(([field, value]) => !isMissing(value) && isMissing(record[field])),
  )

const millis = (value: unknown) =>
  value instanceof Date
    ? value.getTime()
    : (value as { toMillis?: () => number } | undefined)?.toMillis?.()

// A field emptied by hand looks like one never filled. A record edited since it was
// added is therefore left alone, whatever it lacks.
const untouched = (record: Raw) => {
  const createdAt = millis(record.createdAt)
  return createdAt !== undefined && createdAt === millis(record.updatedAt)
}

const words = (value: unknown) =>
  typeof value === 'string' ? normalizedForSearch(value).replace(/\s+/g, ' ') : ''

const identityOf = (
  wine: { [part in keyof WineFacts['wine']]?: unknown },
  // An array, so no separator inside a name can make two wines read as one.
) =>
  JSON.stringify([
    wine.beverageType,
    words(wine.name),
    words(wine.producer),
    words(wine.cuvee),
    wine.vintage ?? null,
    wine.color ?? null,
  ])

const recordIdentity = (record: Raw) => {
  const wine = (record.wine ?? {}) as Raw
  return identityOf({
    beverageType: record.beverageType,
    name: record.name,
    producer: record.producer,
    cuvee: wine.cuvee,
    vintage: wine.vintage,
    color: wine.color,
  })
}

type Filled = { next: Raw; fields: string[] }

const filled = (record: Raw, { facts, wineFacts }: WineFacts): Filled | undefined => {
  if (!untouched(record)) return undefined
  const base = missingFrom(record, facts)
  const isWine = record.beverageType === 'wine'
  const wine = (record.wine ?? {}) as Raw
  const details = isWine ? missingFrom(wine, wineFacts) : {}
  const fields = [...Object.keys(base), ...Object.keys(details).map((field) => `wine.${field}`)]
  if (fields.length === 0) return undefined
  const { searchIndex } = record
  const next = {
    ...record,
    ...base,
    ...(isWine ? { wine: { ...wine, ...details } } : {}),
    // Of the fields sorted on, only the region is ever filled here.
    ...(base.region
      ? {
          _sort: {
            vintage: wine.vintage ?? null,
            color: wine.color ?? null,
            price: (record.purchase as Raw | undefined)?.price ?? null,
            ...(record._sort as Raw | undefined),
            region: base.region,
          },
        }
      : {}),
    // Added to the terms rather than recomputed: the others come from the cellar,
    // the tastings and the gifts, which this write does not touch.
    ...(Array.isArray(searchIndex)
      ? {
          searchIndex: [
            ...new Set([
              ...searchIndex,
              ...wordTokens(base.region as string | undefined),
              ...wordTokens(details.appellation as string | undefined),
            ]),
          ],
        }
      : {}),
  }
  return { next, fields }
}

// Cloud Run cuts a migration at sixty seconds: the wines are written several at a time.
const AT_ONCE = 10

/**
 * Fills the empty fields of every record of the given wines and replaces nothing.
 * `updatedAt` stays as it was: nobody edited the wine, and the list sorts on it.
 *
 * Idempotent. Cost: one read of `beverages` and of `household-members`, then one
 * transaction per matching record and three stamps per cellar.
 */
export const fillWineFacts = async (
  db: Firestore,
  entries: readonly WineFacts[],
): Promise<MigrationResult> => {
  const factsByWine = new Map(entries.map((entry) => [identityOf(entry.wine), entry]))
  if (factsByWine.size !== entries.length)
    return { ok: false, error: 'The same wine is listed twice' }

  const [records, members] = await Promise.all([
    db.collection('beverages').get(),
    db.collection('household-members').get(),
  ])
  const matching = records.docs.flatMap((doc) => {
    const record = doc.data()
    const entry = factsByWine.get(recordIdentity(record))
    if (!entry || !untouched(record) || typeof record.userId !== 'string') return []
    return [{ ref: doc.ref, userId: record.userId, entry, record }]
  })

  const toFill = matching.filter(({ record, entry }) => filled(record, entry))
  const outcomes: boolean[] = []
  for (const some of chunk(toFill, AT_ONCE))
    outcomes.push(...(await Promise.all(some.map(({ ref, entry }) => fill(db, ref, entry)))))

  // Every matching owner, not only those written to: a run cut before its stamps
  // finds nothing left to fill the second time, and must still refresh the screens.
  const households = new Map(
    members.docs.flatMap((doc) => {
      const { userId, householdId } = doc.data()
      return typeof householdId === 'string' ? [[String(userId), householdId] as const] : []
    }),
  )
  const scopes = new Set(
    matching.flatMap(({ userId }) => {
      const householdId = households.get(userId)
      return householdId ? [`usr_${userId}`, `hh_${householdId}`] : [`usr_${userId}`]
    }),
  )
  const changedAt = new Date()
  const stamps = [...scopes].flatMap((scopeKey) => STAMPS.map((name) => ({ name, scopeKey })))
  for (const some of chunk(stamps, AT_ONCE))
    await Promise.all(
      some.map(({ name, scopeKey }) =>
        db.collection(name).doc(scopeKey).set({ scopeKey, changedAt }),
      ),
    )

  return { ok: true, transformed: outcomes.filter(Boolean).length }
}

// Read again inside the transaction: the owner may be editing the wine right now.
const fill = async (db: Firestore, ref: DocumentReference, entry: WineFacts) => {
  const fields = await db.runTransaction(async (transaction) => {
    const record = (await transaction.get(ref)).data()
    if (!record || recordIdentity(record) !== identityOf(entry.wine)) return undefined
    const result = filled(record, entry)
    if (result) transaction.set(ref, result.next)
    return result?.fields
  })
  // What a later migration needs to find a wrong value again and undo it.
  if (fields) log.info('wine facts filled', { beverageId: ref.id, fields })
  return fields !== undefined
}
