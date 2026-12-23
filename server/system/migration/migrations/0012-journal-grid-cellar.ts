import type { DocumentData, DocumentReference } from 'firebase-admin/firestore'
import { chunk, groupBy, orderBy } from 'lodash-es'
import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'

// Movements in a grid only recorded a row and a column before `gridCellar`. This
// writes the cellar on the older ones, wherever the stored data settles it:
//
// - before the first other grid of the household was created, a slot can only be
//   the primary cellar's;
// - a bottle leaves the cellar it entered, so a known side of a stay gives the other;
// - a bottle still standing somewhere entered the cellar it is in.
//
// Everything else keeps its position alone: a movement made in a household the
// user has left since, one made before joining someone else's, and one made once
// there were several grids that no rule above reaches. A cellar deleted since
// leaves no trace, so a movement it held can be read as the primary's.
//
// The name is today's: the one of that day was never stored.
//
// Idempotent: an entry naming a cellar is never touched. Cost: one read per
// document of the six collections below, one write per entry completed.

type Movement = { ref: DocumentReference; data: DocumentData; at: number }
type Recorded = { id: string; name?: string }

const BATCH_LIMIT = 500

const millis = (value: unknown): number | undefined => {
  if (value instanceof Date) return value.getTime()
  const stamp = value as { toMillis?: () => number } | undefined | null
  return typeof stamp?.toMillis === 'function' ? stamp.toMillis() : undefined
}

const isLegacy = ({ data }: Movement) => !data.openCellar && !data.gridCellar

// A bottle's stays, each an entry and the exit that ends it. A move writes both at
// the same instant: the exit closes the previous stay before the next one opens.
const staysOf = (movements: Movement[]): Movement[][] => {
  const stays: Movement[][] = []
  for (const movement of orderBy(movements, ['at', ({ data }) => (data.type === 'out' ? 0 : 1)])) {
    const open = stays.at(-1)
    const entered = open?.length === 1 && open[0].data.type === 'in' ? open[0] : undefined
    const ends =
      movement.data.type === 'out' &&
      entered?.data.row === movement.data.row &&
      entered?.data.col === movement.data.col
    if (open && ends) open.push(movement)
    else stays.push([movement])
  }
  return stays
}

export const migration0012: Migration = {
  version: MigrationVersion(12),
  name: MigrationName('journal-grid-cellar'),
  migrate: async ({ db }) => {
    const [journal, bottles, configs, members, households, invitations] = await Promise.all(
      [
        'journal',
        'cellar',
        'cellar-configs',
        'household-members',
        'households',
        'household-invitations',
      ].map(async (name) => (await db.collection(name).get()).docs),
    )

    const configById = new Map(configs.map((doc) => [doc.id, doc.data()]))
    const otherGrids = configs
      .map((doc) => ({ id: doc.id, data: doc.data() }))
      .filter(({ data }) => data.scopeKey && data.layout !== 'open')
    const membershipOf = new Map(members.map((doc) => [doc.data().userId, doc.data()]))
    const founderOf = new Map(households.map((doc) => [doc.id, doc.data().createdBy]))
    const bottleOf = new Map(
      bottles.map((doc) => [`${doc.data().userId}~${doc.data().beverageId}`, doc.data()]),
    )
    const firstJoinOf = new Map<string, number>()
    for (const doc of invitations) {
      const { usedBy, usedAt } = doc.data()
      if (!usedBy) continue
      firstJoinOf.set(usedBy, Math.min(firstJoinOf.get(usedBy) ?? Infinity, millis(usedAt) ?? 0))
    }

    const recorded = (id: string, fallback?: Recorded): Recorded => {
      const name = configById.get(id)?.name ?? fallback?.name
      return name ? { id, name } : { id }
    }

    const writes: { ref: DocumentReference; gridCellar: Recorded }[] = []
    const movements = journal.flatMap((doc): Movement[] => {
      const data = doc.data()
      const at = millis(data.date)
      return at === undefined ? [] : [{ ref: doc.ref, data, at }]
    })

    for (const [userId, own] of Object.entries(groupBy(movements, ({ data }) => data.userId))) {
      const membership = membershipOf.get(userId)
      const soloKey = `usr_${userId}`
      const primaryId = membership ? `hh_${membership.householdId}` : soloKey
      const grids = otherGrids.filter(
        ({ data }) => data.scopeKey === primaryId || data.scopeKey === soloKey,
      )
      const firstOtherGrid = Math.min(...grids.map(({ data }) => millis(data.createdAt) ?? 0))
      const joinedAt = membership ? (millis(membership.joinedAt) ?? Infinity) : Infinity
      // Founding a household keeps the founder's cellar; joining one changes it.
      const keptCellar = !membership || founderOf.get(membership.householdId) === userId
      const firstJoin = firstJoinOf.get(userId) ?? Infinity
      const inThisHousehold = (at: number) => at >= joinedAt || (keptCellar && at < firstJoin)
      const current = new Set([primaryId, ...grids.map(({ id }) => id)])

      for (const [beverageId, moves] of Object.entries(
        groupBy(own, ({ data }) => data.beverageId),
      )) {
        const stays = staysOf(moves)
        for (const [index, stay] of stays.entries()) {
          const legacy = stay.filter((move) => isLegacy(move) && inThisHousehold(move.at))
          if (legacy.length === 0) continue
          const known: Recorded | undefined = stay.find(({ data }) => data.gridCellar)?.data
            .gridCellar
          const standing =
            index === stays.length - 1 && stay.length === 1 && stay[0].data.type === 'in'
              ? bottleOf.get(`${userId}~${beverageId}`)
              : undefined
          const [first] = stay
          const cellar = known
            ? recorded(known.id, known)
            : inThisHousehold(first.at) && first.at < firstOtherGrid
              ? recorded(primaryId)
              : standing && !standing.slotless && current.has(standing.cellarId)
                ? recorded(standing.cellarId)
                : undefined
          if (!cellar) continue
          for (const { ref } of legacy) writes.push({ ref, gridCellar: cellar })
        }
      }
    }

    for (const slice of chunk(writes, BATCH_LIMIT)) {
      const batch = db.batch()
      for (const { ref, gridCellar } of slice) batch.update(ref, { gridCellar })
      await batch.commit()
    }
    return { ok: true, transformed: writes.length }
  },
}
