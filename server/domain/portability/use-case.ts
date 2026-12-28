import { z } from 'zod'
import { AttachmentCommand } from '~/domain/attachment/command'
import { BeverageCommand } from '~/domain/beverage/command'
import { BeverageId, randomBeverageId } from '~/domain/beverage/primitives'
import { BeverageQuery } from '~/domain/beverage/query'
import type { Beverage, BeverageId as BeverageIdType } from '~/domain/beverage/types'
import { CellarCommand } from '~/domain/cellar/command'
import { bottleView, CellarQuery } from '~/domain/cellar/query'
import type { CellarBottle } from '~/domain/cellar/types'
import * as CommentCommand from '~/domain/comment/command'
import { commentIdOf, optionalCommentText } from '~/domain/comment/primitives'
import * as CommentQuery from '~/domain/comment/query'
import type { Comment } from '~/domain/comment/types'
import { GiftCommand } from '~/domain/gift/command'
import { GiftQuery } from '~/domain/gift/query'
import type { Gift } from '~/domain/gift/types'
import { JournalCommand } from '~/domain/journal/command'
import { JournalQuery } from '~/domain/journal/query'
import type { JournalEntry } from '~/domain/journal/types'
import {
  EXPORT_SCHEMA_VERSION,
  type ExportEnvelope,
  type ImportResult,
} from '~/domain/portability/types'
import { RecommendationCommand } from '~/domain/recommendation/command'
import { RecommendationQuery } from '~/domain/recommendation/query'
import type { Recommendation } from '~/domain/recommendation/types'
import { type IndexableWine, searchIndexOf } from '~/domain/search/tokens'
import type { UserId } from '~/domain/shared/types'
import { TastingCommand } from '~/domain/tasting/command'
import { TastingQuery } from '~/domain/tasting/query'
import type { TastingNote } from '~/domain/tasting/types'

// Backup/restore orchestrator: it reads and replaces each domain's data through
// that domain's public Query/Command surface (raw records, no view enrichment) —
// never its repository. The domains own their storage; portability only moves it.
export namespace PortabilityUseCase {
  export const exportAll = async (userId: UserId): Promise<ExportEnvelope> => {
    const [wines, cellar, tasting, recommendation, gift, journal, comments] = await Promise.all([
      BeverageQuery.findAll(userId),
      CellarQuery.allRecords(userId),
      TastingQuery.all(userId),
      RecommendationQuery.all(userId),
      GiftQuery.all(userId),
      JournalQuery.allEntries(userId),
      CommentQuery.allByAuthor(userId),
    ])
    return {
      schemaVersion: EXPORT_SCHEMA_VERSION,
      exportedAt: new Date(),
      userId,
      wines,
      cellar,
      tasting,
      recommendation,
      gift,
      journal,
      comments,
    }
  }

  export const importAll = async (
    userId: UserId,
    rawJson: string,
  ): Promise<ImportResult | { error: string }> => {
    let parsed: unknown
    try {
      parsed = JSON.parse(rawJson, revivedDate)
    } catch {
      return { error: 'invalid-json' }
    }

    const validation = envelopeSchema.safeParse(parsed)
    if (!validation.success) return { error: 'invalid-schema' }
    const envelope = validation.data

    if (envelope.schemaVersion !== EXPORT_SCHEMA_VERSION) {
      return { error: `unsupported-schema-version:${envelope.schemaVersion}` }
    }

    // Stamp the importing user across every record so a user can restore
    // an export taken under a different account (account migration).
    const stamp = <T extends { userId: string }>(rows: T[]) =>
      rows.map((row) => ({ ...row, userId }))

    const { ownId, attached } = await bottleIdsFor(userId, envelope)

    const wines = stamp(envelope.wines).map((wine) => ({
      ...wine,
      id: ownId(wine.id),
      createdAt: dateOf(wine.createdAt),
      updatedAt: dateOf(wine.updatedAt),
    })) as unknown as Beverage[]
    const cellar = attached(stamp(envelope.cellar)).map((bottle) => ({
      ...bottle,
      createdAt: dateOf(bottle.createdAt),
      updatedAt: dateOf(bottle.updatedAt),
    })) as unknown as CellarBottle[]
    const tasting = attached(stamp(envelope.tasting)) as unknown as TastingNote[]
    const recommendation = attached(stamp(envelope.recommendation)) as unknown as Recommendation[]
    const gift = attached(stamp(envelope.gift)) as unknown as Gift[]
    const journal = attached(stamp(envelope.journal)).map((entry) => ({
      ...entry,
      date: dateOf(entry.date),
    })) as unknown as JournalEntry[]
    const comments = [
      ...restampedComments(
        userId,
        attached(stamp(envelope.comments ?? [])) as unknown as Comment[],
      ),
      ...legacyNotesOf(
        userId,
        wines as unknown as Record<string, unknown>[],
        tasting as unknown as Record<string, unknown>[],
      ),
    ]

    // The search terms are computed here rather than by reindexing each wine
    // afterwards: everything the index needs is already in hand, so a join in
    // memory replaces five reads and a write per imported bottle.
    const indexed = withSearchIndex(wines, { cellar, tasting, gift, recommendation })

    // Each domain wipes then restores its own collection (independent, so the
    // whole restore runs in parallel).
    await Promise.all([
      BeverageCommand.replaceAllForUser(userId, indexed),
      CellarCommand.replaceAllForUser(userId, cellar),
      TastingCommand.replaceAllForUser(userId, tasting),
      RecommendationCommand.replaceAllForUser(userId, recommendation),
      GiftCommand.replaceAllForUser(userId, gift),
      JournalCommand.replaceAllForUser(userId, journal),
      CommentCommand.replaceAllForUser(userId, comments),
      // An export carries no bytes, so a restore cannot bring the files back.
      // Leaving them would attach the previous cellar's photos to whatever wine
      // reuses an id, so the restore takes them with the wines they described.
      AttachmentCommand.deleteAllForUser(userId),
    ])

    return {
      wines: wines.length,
      cellar: cellar.length,
      tasting: tasting.length,
      recommendation: recommendation.length,
      gift: gift.length,
      journal: journal.length,
      comments: comments.length,
    }
  }
}

// Under which id each bottle of an export comes back. It keeps its own, so an export
// restored where it was taken finds everything in place, unless another account
// holds that id: the export was taken there, and the bottle becomes a new one here,
// with every record that names it. A record naming a bottle the export does not
// carry stays when it is a housemate's, and is left out when it is one the account
// does not see.
const bottleIdsFor = async (userId: UserId, envelope: z.infer<typeof envelopeSchema>) => {
  const { wines, cellar, tasting, recommendation, gift, journal, comments = [] } = envelope
  const named = [
    ...wines.map(({ id }) => id),
    ...[cellar, tasting, recommendation, gift, journal, comments].flatMap((rows) =>
      rows.map(({ beverageId }) => beverageId),
    ),
  ]
  const held = await BeverageQuery.heldByOthers(userId, named.filter(isBeverageId))
  const restored = new Map(
    wines.map(({ id }) => [id, isBeverageId(id) && !held.has(id) ? id : randomBeverageId()]),
  )
  const idOf = (beverageId: unknown) => {
    const own = restored.get(beverageId)
    if (own) return own
    if (!isBeverageId(beverageId)) return undefined
    return held.get(beverageId)?.visible === false ? undefined : beverageId
  }
  return {
    ownId: (id: unknown) => restored.get(id) ?? randomBeverageId(),
    attached: <T extends Record<string, unknown>>(rows: T[]) =>
      rows.flatMap((row) => {
        const beverageId = idOf(row.beverageId)
        return beverageId ? [{ ...row, beverageId }] : []
      }),
  }
}

const isBeverageId = (value: unknown): value is BeverageIdType => {
  try {
    BeverageId(value)
    return true
  } catch {
    return false
  }
}

// Dates travel as the strings JSON makes of them and are stored back as dates.
const ISO_DATE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z$/
const revivedDate = (_key: string, value: unknown) => {
  if (typeof value !== 'string' || !ISO_DATE.test(value)) return value
  const date = new Date(value)
  return Number.isNaN(date.getTime()) ? value : date
}

// A comment is keyed by its author: restored under another account, it takes
// that account's key, or the old one would orphan it.
// The dates travel as JSON strings and are stored back as dates, the thread's
// order rests on them.
const restampedComments = (userId: UserId, comments: Comment[]): Comment[] =>
  comments.map((comment) => ({
    ...comment,
    userId,
    id: commentIdOf(userId, comment.beverageId),
    createdAt: dateOf(comment.createdAt),
    updatedAt: dateOf(comment.updatedAt ?? comment.createdAt),
  }))

const dateOf = (value: unknown) => {
  const date = new Date(value as string)
  return Number.isNaN(date.getTime()) ? new Date() : date
}

// An export taken before comments still carries the notes on the wines and the
// tastings: they come back as the comments they became, and leave those records.
// Both of a bottle's map onto the one comment of its owner: the tasting note wins.
const legacyNotesOf = (
  userId: UserId,
  wines: Record<string, unknown>[],
  tasting: Record<string, unknown>[],
): Comment[] => {
  const comments: Comment[] = []
  const take = (row: Record<string, unknown>, field: string, comment: Omit<Comment, 'text'>) => {
    const value = row[field]
    delete row[field]
    const text = typeof value === 'string' ? optionalCommentText(value) : undefined
    if (text && !comments.some(({ id }) => id === comment.id)) comments.push({ ...comment, text })
  }
  for (const note of tasting) {
    const beverageId = note.beverageId as Comment['beverageId']
    const createdAt = dateOf(note.consumedDate)
    take(note, 'tastingNotes', {
      id: commentIdOf(userId, beverageId),
      beverageId,
      userId,
      createdAt,
      updatedAt: createdAt,
    })
  }
  for (const wine of wines) {
    const beverageId = wine.id as Comment['beverageId']
    const createdAt = dateOf(wine.createdAt)
    take(wine, 'notes', {
      id: commentIdOf(userId, beverageId),
      beverageId,
      userId,
      createdAt,
      updatedAt: createdAt,
    })
  }
  return comments
}

// Join each imported wine with its satellites and stamp the terms it can be
// found by, so a restored account is searchable without a second pass.
const withSearchIndex = (
  wines: Beverage[],
  satellites: {
    cellar: CellarBottle[]
    tasting: TastingNote[]
    gift: Gift[]
    recommendation: Recommendation[]
  },
): Beverage[] => {
  const byBeverage = <T extends { beverageId: string }>(rows: T[]) =>
    new Map(rows.map((row) => [String(row.beverageId), row]))
  const cellar = byBeverage(satellites.cellar)
  const tasting = byBeverage(satellites.tasting)
  const gift = byBeverage(satellites.gift)
  const recommendation = byBeverage(satellites.recommendation)
  return wines.map((wine) => {
    const note = tasting.get(String(wine.id))
    const given = gift.get(String(wine.id))
    const recommended = recommendation.get(String(wine.id))
    const bottle = cellar.get(String(wine.id))
    // An import restores one account, so each satellite holds at most one record.
    const indexable: IndexableWine = {
      ...wine,
      consumption: note ? [note] : [],
      gift: given ? [given] : [],
      recommendation: recommended ? [recommended] : [],
    }
    if (bottle) indexable.cellar = bottleView(bottle)
    return { ...wine, searchIndex: searchIndexOf(indexable) }
  })
}

const dateSchema = z
  .union([z.string(), z.number(), z.date()])
  .transform((value) => (value instanceof Date ? value : new Date(value)))

const looseRecord = z.looseObject({ userId: z.string() })

const envelopeSchema = z.object({
  // Any number parses; the explicit version guard in importAll returns a precise
  // `unsupported-schema-version:X` rather than a generic shape error.
  schemaVersion: z.number(),
  exportedAt: dateSchema,
  userId: z.string(),
  wines: z.array(looseRecord),
  cellar: z.array(looseRecord),
  tasting: z.array(looseRecord),
  recommendation: z.array(looseRecord),
  gift: z.array(looseRecord),
  journal: z.array(looseRecord),
  comments: z.array(looseRecord).optional(),
})
