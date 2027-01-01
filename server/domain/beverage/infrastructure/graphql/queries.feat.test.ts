import { beforeEach, describe, expect, mock, spyOn, test } from 'bun:test'
import { graphql } from 'graphql'
import type { Beverage } from '~/domain/beverage/types'
import { searchIndexOf } from '~/domain/search/tokens'
import type { UserId } from '~/domain/shared/types'
import { withRequestCacheScope } from '~/system/request-cache'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')
const { BeverageCommand } = await import('~/domain/beverage/command')
const { BeverageQuery } = await import('~/domain/beverage/query')

const userId = 'user-1' as UserId

// The BeverageId scalar validates UUIDs — deterministic ones keep assertions readable.
const wid = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

// No resolver on the tested paths reads the H3 event — only userId matters.
// A fresh loader set per execution mirrors the per-request context of the route.
const execute = (source: string) =>
  graphql({
    schema,
    source,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })

const seedWine = (id: string, over: Record<string, unknown> = {}) =>
  fake.seed('beverages', id, {
    id,
    userId,
    name: `Beverage ${id}`,
    beverageType: 'wine',
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
    ...over,
  })

// Satellite collections key their single record per (user, wine) as `${userId}~${beverageId}`.
const seedSatellites = (beverageId: string) => {
  fake.seed('tasting', `${userId}~${beverageId}`, { userId, beverageId, rating: 4, favorite: true })
  fake.seed('gift', `${userId}~${beverageId}`, {
    userId,
    beverageId,
    given: { date: new Date('2026-02-01'), recipientName: 'Alice' },
  })
  fake.seed('recommendation', `${userId}~${beverageId}`, { userId, beverageId, comment: 'Superbe' })
  fake.seed('cellar', `${userId}~${beverageId}`, {
    userId,
    beverageId,
    row: 2,
    col: 3,
    createdAt: new Date('2026-01-15'),
    updatedAt: new Date('2026-01-15'),
  })
}

const detailQuery = (id: string) => `
  query {
    beverage(id: "${id}") {
      id
      name
      cellar { row col rowLabel colLabel }
      consumption { rating favorite }
      gift { given { recipientName } }
      recommendation { comment }
    }
  }
`

describe('wine(id) detail query', () => {
  test('resolves the wine with its satellites', async () => {
    seedWine(wid(1))
    seedSatellites(wid(1))

    const result = await execute(detailQuery(wid(1)))

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverage).toEqual({
      id: wid(1),
      name: `Beverage ${wid(1)}`,
      cellar: { row: 2, col: 3, rowLabel: 'C', colLabel: 4 },
      consumption: { rating: 4, favorite: true },
      gift: { given: { recipientName: 'Alice' } },
      recommendation: { comment: 'Superbe' },
    })
  })

  test('costs 5 keyed doc reads and no scan, however many gifts the user keeps', async () => {
    seedWine(wid(1))
    seedSatellites(wid(1))
    // A busy cellar: the doc-read budget must not grow with collection sizes.
    for (let i = 2; i <= 20; i++) {
      seedWine(wid(i))
      seedSatellites(wid(i))
    }

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const result = await execute(detailQuery(wid(1)))

    expect(result.errors).toBeUndefined()
    // 1 wine + cellar, consumption, gift and recommendation, each looked up on
    // the composed doc id (and its legacy one until migration 0011 has run: one
    // query each, billed like the keyed get it replaces). The viewer owns the
    // wine, so no household scope is resolved. One wine reads only its own.
    expect(fake.docReads - before.docReads).toBe(1)
    expect(fake.queryReads - before.queryReads).toBe(4)
  })

  test('resolves absent satellites to null, at the same read budget', async () => {
    seedWine(wid(1))

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const result = await execute(detailQuery(wid(1)))

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverage).toEqual({
      id: wid(1),
      name: `Beverage ${wid(1)}`,
      cellar: null,
      consumption: null,
      gift: null,
      recommendation: null,
    })
    // 1 wine + the four satellite probes, all by id on the viewer's own docs.
    expect(fake.docReads - before.docReads).toBe(1)
    expect(fake.queryReads - before.queryReads).toBe(4)
  })

  test('names the label family the bottle is drawn with, as the home screen does', async () => {
    seedWine(wid(1), {
      producer: 'Château Margaux',
      region: 'Bordeaux',
      wine: { color: 'red', appellation: 'Margaux' },
    })
    seedWine(wid(2), { name: 'Lagavulin 16', beverageType: 'spirit' })

    const result = await execute(`
      query {
        a: beverage(id: "${wid(1)}") { labelFamily }
        b: beverage(id: "${wid(2)}") { labelFamily }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(result.data).toEqual({ a: { labelFamily: 'CHATEAU' }, b: { labelFamily: 'SPIRIT' } })
  })

  test('returns null for a wine owned by another user', async () => {
    fake.seed('beverages', wid(1), {
      id: wid(1),
      userId: 'someone-else',
      name: `Beverage ${wid(1)}`,
      beverageType: 'wine',
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })

    const result = await execute(detailQuery(wid(1)))

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverage).toBeNull()
  })

  test('exposes a household member’s wine, flagged as not mine', async () => {
    // The viewer (user-1) shares a household with 'marie', who owns wid(1).
    fake.seed('household-members', userId, {
      userId,
      householdId: 'h1',
      displayName: 'Me',
      role: 'owner',
      joinedAt: new Date('2026-01-01'),
    })
    fake.seed('household-members', 'marie', {
      userId: 'marie',
      householdId: 'h1',
      displayName: 'Marie',
      role: 'member',
      joinedAt: new Date('2026-01-02'),
    })
    fake.seed('beverages', wid(1), {
      id: wid(1),
      userId: 'marie',
      name: `Beverage ${wid(1)}`,
      beverageType: 'wine',
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })
    // Marie's bottle lives under her own composed id — the loader must read her slot.
    fake.seed('cellar', `marie_${wid(1)}`, {
      userId: 'marie',
      beverageId: wid(1),
      row: 1,
      col: 2,
      createdAt: new Date('2026-01-15'),
      updatedAt: new Date('2026-01-15'),
    })

    const result = await execute(
      `query { beverage(id: "${wid(1)}") { id isMine cellar { row col } } }`,
    )

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverage).toEqual({ id: wid(1), isMine: false, cellar: { row: 1, col: 2 } })
  })

  test('a stranger’s wine stays hidden even with a household', async () => {
    fake.seed('household-members', userId, {
      userId,
      householdId: 'h1',
      displayName: 'Me',
      role: 'owner',
      joinedAt: new Date('2026-01-01'),
    })
    fake.seed('beverages', wid(1), {
      id: wid(1),
      userId: 'stranger',
      name: `Beverage ${wid(1)}`,
      beverageType: 'wine',
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })

    const result = await execute(`query { beverage(id: "${wid(1)}") { id isMine } }`)

    expect(result.errors).toBeUndefined()
    expect(result.data?.beverage).toBeNull()
  })
})

describe('the wine sheet, in one request', () => {
  test('reads the same whatever the size of the cellar and the number of gifts', async () => {
    fake.seed('cellar-configs', `usr_${userId}`, { rows: 4, cols: 6, zones: 1 })
    // A busy cellar: 30 placed bottles, every fifth one a gift with its advice.
    for (let i = 1; i <= 30; i++) {
      seedWine(wid(i))
      fake.seed('cellar', `${userId}~${wid(i)}`, {
        userId,
        beverageId: wid(i),
        row: Math.floor(i / 6) % 4,
        col: i % 6,
        createdAt: new Date('2026-01-15'),
        updatedAt: new Date('2026-01-15'),
      })
      if (i % 5 === 0) {
        fake.seed('gift', `${userId}~${wid(i)}`, {
          userId,
          beverageId: wid(i),
          received: { from: 'Julien' },
        })
        fake.seed('recommendation', `${userId}~${wid(i)}`, {
          userId,
          beverageId: wid(i),
          comment: 'x',
        })
      }
    }
    fake.seed('journal', 'entry-1', {
      userId,
      beverageId: wid(5),
      type: 'in',
      row: 0,
      col: 5,
      date: new Date('2026-03-01'),
    })

    const before = {
      docReads: fake.docReads,
      queryReads: fake.queryReads,
      queryDocs: fake.queryDocReads,
    }
    // What the app's WineDetail asks, but the attachments' signed URLs.
    const result = await execute(`
      query {
        beverage(id: "${wid(5)}") {
          id
          cellar { cellarId row col }
          consumption { rating }
          gift { received { from } }
          recommendation { comment }
          attachments { id }
          history { type position }
        }
        cellars { id name isPrimary rows cols }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(result.data).toEqual({
      beverage: {
        id: wid(5),
        cellar: { cellarId: `usr_${userId}`, row: 0, col: 5 },
        consumption: null,
        gift: { received: { from: 'Julien' } },
        recommendation: { comment: 'x' },
        attachments: [],
        history: [{ type: 'IN', position: 'A6' }],
      },
      cellars: [{ id: `usr_${userId}`, name: null, isPrimary: true, rows: 4, cols: 6 }],
    })
    // The wine, the membership probe, the primary cellar: never a read per
    // bottle of the cellar.
    expect(fake.docReads - before.docReads).toBe(3)
    // The four satellites by id (until migration 0011 has run), the other
    // cellars, the attachments and the journal of this wine.
    expect(fake.queryReads - before.queryReads).toBe(7)
    expect(fake.queryDocReads - before.queryDocs).toBe(7)
  })

  test('stays O(1) when cuveeSlots is selected alongside WineDetail fields', async () => {
    fake.seed('cellar-configs', `usr_${userId}`, { rows: 6, cols: 6, zones: 1 })
    for (let i = 1; i <= 30; i++) {
      const wine = {
        id: wid(i),
        userId,
        name: i === 5 || i === 12 ? 'Château Pétrus' : `Château Autre ${i}`,
        beverageType: 'wine' as const,
        wine: { color: 'red' as const, vintage: 2018 },
        createdAt: new Date('2026-01-01'),
        updatedAt: new Date('2026-01-01'),
      }
      fake.seed('beverages', wid(i), {
        ...wine,
        searchIndex: searchIndexOf(wine as unknown as Beverage),
      })
      fake.seed('cellar', `${userId}~${wid(i)}`, {
        userId,
        beverageId: wid(i),
        row: Math.floor((i - 1) / 6),
        col: (i - 1) % 6,
        createdAt: new Date('2026-01-15'),
        updatedAt: new Date('2026-01-15'),
      })
    }

    const before = {
      docReads: fake.docReads,
      queryReads: fake.queryReads,
      queryDocs: fake.queryDocReads,
    }
    const result = await execute(`
      query {
        beverage(id: "${wid(5)}") {
          id
          cellar { cellarId row col }
          cuveeSlots { beverageId cellarId row col }
          consumption { rating }
          gift { received { from } }
          recommendation { comment }
          attachments { id }
          history { type position }
        }
        cellars { id name isPrimary rows cols }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect((result.data?.beverage as { cuveeSlots: unknown[] }).cuveeSlots).toEqual([
      { beverageId: wid(5), cellarId: `usr_${userId}`, row: 0, col: 4 },
      { beverageId: wid(12), cellarId: `usr_${userId}`, row: 1, col: 5 },
    ])
    // 1 wine + membership + primary cellar: never 30 beverage doc reads.
    expect(fake.docReads - before.docReads).toBe(3)
    // 7 base queries + 1 searchIndex lookup for 'petru' + 1 placement probe for wid(12) (wid(5) already cached).
    expect(fake.queryReads - before.queryReads).toBe(9)
    expect(fake.queryDocReads - before.queryDocs).toBe(10)
  })
})

describe('wines list query', () => {
  test('serves satellites through the batched loaders, without per-wine fallbacks', async () => {
    // More wines than a sheet's keyed lookups take, so the page path is the one tested.
    for (let i = 1; i <= 6; i++) seedWine(wid(i))
    seedSatellites(wid(1))

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const result = await execute(`
      query {
        beverages(limit: 10) {
          items {
            id
            cellar { row col }
            consumption { rating }
            gift { given { recipientName } }
            recommendation { comment }
          }
        }
      }
    `)

    expect(result.errors).toBeUndefined()
    const items = (
      result.data as { beverages: { items: Array<{ id: string } & Record<string, unknown>> } }
    ).beverages.items
    expect(items).toHaveLength(6)
    const byId = new Map(items.map((item) => [item.id, item]))
    expect(byId.get(wid(1))).toEqual({
      id: wid(1),
      cellar: { row: 2, col: 3 },
      consumption: { rating: 4 },
      gift: { given: { recipientName: 'Alice' } },
      recommendation: { comment: 'Superbe' },
    })
    expect(byId.get(wid(2))).toEqual({
      id: wid(2),
      cellar: null,
      consumption: null,
      gift: null,
      recommendation: null,
    })
    // Budget guard: 1 page query returning the full wine docs (never re-read),
    // plus one batched `documentId() in` query per satellite collection
    // (cellar, consumption, gift, recommendation) — bills ONLY existing
    // satellite docs instead of 1 read per absent doc or full-collection scans.
    expect(fake.queryReads - before.queryReads).toBe(5)
    // Only the household-scope membership probe: zero getAll misses on the 5
    // wines that have no cellar/tasting/gift/recommendation doc.
    expect(fake.docReads - before.docReads).toBe(1)
  })

  test('history is batched: one journal query for the whole page, not one per wine', async () => {
    for (let i = 1; i <= 5; i++) {
      seedWine(wid(i))
      fake.seed('journal', `entry-${i}`, {
        userId,
        beverageId: wid(i),
        type: 'in',
        row: 0,
        col: i - 1,
        date: new Date('2026-03-01'),
      })
    }

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const result = await execute(`
      query {
        beverages(limit: 10) {
          items { id history { type position } }
        }
      }
    `)

    expect(result.errors).toBeUndefined()
    const items = (result.data as { beverages: { items: Array<{ history: unknown[] }> } }).beverages
      .items
    expect(items).toHaveLength(5)
    for (const item of items) expect(item.history).toHaveLength(1)
    // 1 page query + 1 batched `in` query over the 5 wine ids — never 5 queries.
    expect(fake.queryReads - before.queryReads).toBe(2)
    // Plus the household-scope membership probe (one bounded doc get).
    expect(fake.docReads - before.docReads).toBe(1)
  })

  test('a household member’s in-cellar wine appears in the list, tagged with its owner', async () => {
    // The viewer (user-1) shares a household with 'marie'; her wid(2) is placed
    // in the shared cellar, so it must surface in the viewer's list with her name.
    fake.seed('household-members', userId, {
      userId,
      householdId: 'h1',
      displayName: 'Me',
      role: 'owner',
      joinedAt: new Date('2026-01-01'),
    })
    fake.seed('household-members', 'marie', {
      userId: 'marie',
      householdId: 'h1',
      displayName: 'Marie',
      role: 'member',
      joinedAt: new Date('2026-01-02'),
    })
    seedWine(wid(1)) // the viewer's own wine
    fake.seed('beverages', wid(2), {
      id: wid(2),
      userId: 'marie',
      name: `Beverage ${wid(2)}`,
      beverageType: 'wine',
      createdAt: new Date('2026-01-02'),
      updatedAt: new Date('2026-01-02'),
    })
    fake.seed('cellar', `marie_${wid(2)}`, {
      userId: 'marie',
      beverageId: wid(2),
      row: 0,
      col: 0,
      createdAt: new Date('2026-01-15'),
      updatedAt: new Date('2026-01-15'),
    })

    const result = await execute(`query { beverages(limit: 10) { items { id isMine ownerName } } }`)

    expect(result.errors).toBeUndefined()
    const items = (
      result.data as {
        beverages: { items: Array<{ id: string; isMine: boolean; ownerName: string | null }> }
      }
    ).beverages.items
    const byId = new Map(items.map((item) => [item.id, item]))
    expect(byId.get(wid(1))).toEqual({ id: wid(1), isMine: true, ownerName: null })
    expect(byId.get(wid(2))).toEqual({ id: wid(2), isMine: false, ownerName: 'Marie' })
  })
})

describe('WineList subset read model (WinesScreen 5-view budget)', () => {
  const wineListQuery = `
    query WineList($mode: BeverageListMode, $status: BeverageStatusFilter) {
      beverages(mode: $mode, status: $status, sort: UPDATED_AT, order: DESC, limit: 15) {
        items {
          id
          name
          notes
          cellar { cellarId row col rowLabel colLabel hasSlot }
          consumption { rating favorite consumedDate contacts }
          gift { given { recipientName date } received { from } }
          recommendation { recommenderName comment }
        }
        hasMore
        totalCount
      }
    }
  `

  const executeWithVars = (variables: Record<string, unknown>) =>
    withRequestCacheScope(() =>
      graphql({
        schema,
        source: wineListQuery,
        variableValues: variables,
        contextValue: {
          userId,
          event: undefined as never,
          loaders: beverageSatelliteLoaders(userId),
        },
      }),
    )

  const seedProdLibrary = () => {
    fake.seed('cellar-configs', `usr_${userId}`, { rows: 8, cols: 6, zones: 1, layout: 'grid' })
    for (let i = 1; i <= 60; i++) {
      const id = wid(i)
      seedWine(id, {
        createdAt: new Date(Date.UTC(2026, 0, 1) + i * 86_400_000),
        updatedAt: new Date(Date.UTC(2026, 0, 1) + i * 86_400_000),
      })
      if (i <= 40) {
        fake.seed('cellar', `${userId}~${id}`, {
          userId,
          beverageId: id,
          cellarId: `usr_${userId}`,
          row: Math.floor((i - 1) / 6),
          col: (i - 1) % 6,
          createdAt: new Date('2026-01-15'),
          updatedAt: new Date('2026-01-15'),
        })
      }
      if (i > 25 && i <= 55) {
        fake.seed('tasting', `${userId}~${id}`, {
          userId,
          beverageId: id,
          favorite: i % 3 === 0,
          consumedDate: new Date('2026-04-01'),
          rating: 4,
          contacts: ['Alice'],
        })
      } else if (i % 5 === 0) {
        fake.seed('tasting', `${userId}~${id}`, { userId, beverageId: id, favorite: true })
      }
      if (i % 4 === 0) {
        fake.seed('gift', `${userId}~${id}`, {
          userId,
          beverageId: id,
          received: { from: 'Marc' },
        })
      }
      if (i <= 7) {
        fake.seed('recommendation', `${userId}~${id}`, {
          userId,
          beverageId: id,
          recommenderName: 'Bob',
          comment: 'Excellent',
        })
      }
      if (i <= 15) {
        fake.seed('comments', `${userId}~${id}`, {
          id: `${userId}~${id}`,
          userId,
          beverageId: id,
          text: `Note ${i}`,
          createdAt: new Date('2026-02-01'),
          updatedAt: new Date('2026-02-01'),
        })
      }
    }
  }

  test('each of the 5 WinesScreen WineList views costs 3 doc reads and 0 queries on a warm hit, and rebuilds on stamp', async () => {
    seedProdLibrary()
    const views = [
      { mode: 'ALL', status: 'IN_CELLAR' },
      { mode: 'ALL', status: 'CONSUMED' },
      { mode: 'FAVORITES', status: 'ALL' },
      { mode: 'GIFTED', status: 'ALL' },
      { mode: 'RECOMMENDED', status: 'ALL' },
    ]

    // First opening (5 parallel calls, mirroring WinesViewModel.fetch) coalesces into 1 rebuild.
    const coldResults = await Promise.all(views.map((vars) => executeWithVars(vars)))
    for (const res of coldResults) expect(res.errors).toBeUndefined()
    expect((coldResults[0]?.data?.beverages as { items: unknown[] }).items).toHaveLength(40)
    expect((coldResults[1]?.data?.beverages as { items: unknown[] }).items).toHaveLength(30)
    expect((coldResults[4]?.data?.beverages as { items: unknown[] }).items).toHaveLength(7)

    // Warm reopening: each of the 5 views costs 3 docReads (membership + projection + stamp) and 0 queries.
    for (const [index, vars] of views.entries()) {
      const before = {
        docReads: fake.docReads,
        queryReads: fake.queryReads,
        queryDocReads: fake.queryDocReads,
      }
      const warm = await executeWithVars(vars)
      expect(warm.errors).toBeUndefined()
      expect(warm.data).toEqual(coldResults[index]?.data)
      expect(fake.docReads - before.docReads).toBe(3)
      expect(fake.queryReads - before.queryReads).toBe(0)
      expect(fake.queryDocReads - before.queryDocReads).toBe(0)
    }

    // Stamping after a new recommendation invalidates the projection so the next read sees it.
    seedWine(wid(99))
    fake.seed('recommendation', `${userId}~${wid(99)}`, {
      userId,
      beverageId: wid(99),
      recommenderName: 'Claire',
      comment: 'New pick',
    })
    await BeverageCommand.stampScope(`usr_${userId}`, new Date(Date.now() + 1000))

    const refreshed = await executeWithVars({ mode: 'RECOMMENDED', status: 'ALL' })
    expect(refreshed.errors).toBeUndefined()
    expect((refreshed.data?.beverages as { items: unknown[] }).items).toHaveLength(8)
  })

  test('a list asked after a change never joins the rebuild started before it', async () => {
    const recommend = (n: number) => {
      seedWine(wid(n))
      fake.seed('recommendation', `${userId}~${wid(n)}`, { userId, beverageId: wid(n) })
    }
    const list = () => withRequestCacheScope(() => BeverageQuery.projectedLibrary(userId))
    recommend(1)

    // Keep the first rebuild in flight, its reads done, while the change lands.
    const held = Promise.withResolvers<void>()
    const reached = Promise.withResolvers<void>()
    const save = BeverageCommand.saveProjection
    const spy = spyOn(BeverageCommand, 'saveProjection').mockImplementation(async (projection) => {
      reached.resolve()
      await held.promise
      await save(projection)
    })
    const before = list()
    await reached.promise

    recommend(2)
    await Bun.sleep(5)
    await BeverageCommand.stampScope(`usr_${userId}`)
    await Bun.sleep(5)
    const after = list()
    await Bun.sleep(5)
    spy.mockRestore()
    held.resolve()

    expect((await before).recommendations).toHaveLength(1)
    expect((await after).recommendations).toHaveLength(2)
  })
})

describe('the wine list by kind, rating and price, from the library read model', () => {
  const page = async (args: string) => {
    const result = await withRequestCacheScope(() =>
      execute(`query { beverages(${args}) { items { id consumption { rating } } hasMore } }`),
    )
    expect(result.errors).toBeUndefined()
    const { items, hasMore } = result.data?.beverages as {
      items: { id: string }[]
      hasMore: boolean
    }
    return { ids: items.map(({ id }) => id), hasMore }
  }
  const on = (day: number) => ({ updatedAt: new Date(Date.UTC(2026, 0, day)) })
  const rate = (id: string, note: Record<string, unknown>) =>
    fake.seed('tasting', `${userId}~${id}`, { userId, beverageId: id, ...note })

  test('the rating sort puts the best first, then what waits for stars, page after page', async () => {
    for (let n = 1; n <= 6; n++) seedWine(wid(n), on(n))
    rate(wid(1), { rating: 5 })
    rate(wid(2), { rating: 3, consumedDate: new Date('2026-02-01') })
    rate(wid(3), { consumedDate: new Date('2026-02-02') })
    rate(wid(6), { rating: 5 })
    fake.seed('recommendation', `${userId}~${wid(5)}`, { userId, beverageId: wid(5) })

    const first = await page('sort: RATING, order: DESC, limit: 4')
    expect(first).toEqual({ ids: [wid(6), wid(1), wid(2), wid(3)], hasMore: true })
    // wid(4) has no satellite at all: scanned, never kept, tasted nor advised.
    expect(await page(`sort: RATING, order: DESC, limit: 4, after: "${wid(3)}"`)).toEqual({
      ids: [wid(4), wid(5)],
      hasMore: false,
    })
    expect((await page('sort: RATING, order: ASC, limit: 3')).ids).toEqual([wid(2), wid(6), wid(1)])
  })

  test('the unknown prices close the list in both orders when asked, and only then', async () => {
    const red = { wine: { color: 'red' } }
    seedWine(wid(1), { ...red, purchase: { price: 30 } })
    seedWine(wid(2), red)
    seedWine(wid(3), { ...red, purchase: { price: 12 } })

    const up = 'sort: PRICE, order: ASC'
    expect((await page(`${up}, unknownLast: true`)).ids).toEqual([wid(3), wid(1), wid(2)])
    expect((await page('sort: PRICE, order: DESC, unknownLast: true')).ids).toEqual([
      wid(1),
      wid(3),
      wid(2),
    ])
    expect((await page(`${up}, kind: RED`)).ids).toEqual([wid(2), wid(3), wid(1)])
  })

  test('a price the app never shows counts as unknown: a beer, a price of zero', async () => {
    seedWine(wid(1), { beverageType: 'beer', purchase: { price: 3 }, ...on(3) })
    seedWine(wid(2), { purchase: { price: 0 }, ...on(2) })
    seedWine(wid(3), { purchase: { price: 12 }, ...on(1) })

    const { ids } = await page('sort: PRICE, order: ASC, unknownLast: true')
    expect(ids).toEqual([wid(3), wid(1), wid(2)])
  })

  test('a kind leaves a champagne out of the whites, alone or within a view', async () => {
    seedWine(wid(1), { wine: { color: 'white' }, ...on(1) })
    seedWine(wid(2), { wine: { color: 'white' }, subtype: 'sparkling', ...on(2) })
    seedWine(wid(3), { beverageType: 'beer', ...on(3) })
    for (const n of [1, 2, 3]) rate(wid(n), { favorite: true })

    expect((await page('kind: WHITE')).ids).toEqual([wid(1)])
    expect((await page('kind: SPARKLING')).ids).toEqual([wid(2)])
    expect((await page('kind: BEER, mode: FAVORITES')).ids).toEqual([wid(3)])
  })

  test('shows a housemate’s wine only while it stands in the shared cellar', async () => {
    const mate = 'user-2' as UserId
    for (const [id, name] of [
      [userId, 'Paul'],
      [mate, 'Marie'],
    ]) {
      fake.seed('household-members', id, {
        userId: id,
        householdId: 'h1',
        name,
        joinedAt: new Date(),
      })
    }
    seedWine(wid(1), { userId: mate })
    seedWine(wid(2), { userId: mate })
    fake.seed('cellar', `${mate}~${wid(1)}`, { userId: mate, beverageId: wid(1), row: 0, col: 0 })

    expect((await page('sort: RATING')).ids).toEqual([wid(1)])
  })

  test('a warm page costs 3 doc reads and no query, whatever the library', async () => {
    for (let n = 1; n <= 60; n++) seedWine(wid(n), on(n % 28))
    await page('sort: RATING, limit: 15')
    const before = { docs: fake.docReads, queries: fake.queryReads }
    const warm = await page(`sort: RATING, limit: 15`)
    expect(warm.ids).toHaveLength(15)
    expect(fake.docReads - before.docs).toBe(3)
    expect(fake.queryReads - before.queries).toBe(0)
  })
})
