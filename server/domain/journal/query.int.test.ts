import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { CellarId } from '~/domain/cellar/types'
import type { HouseholdId, HouseholdMember } from '~/domain/household/types'
import type { PersonName, UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { JournalQuery } = await import('~/domain/journal/query')

const userId = 'user-1' as UserId

const member = (id: string, role: 'owner' | 'member'): HouseholdMember => ({
  userId: id as UserId,
  householdId: 'h1' as HouseholdId,
  displayName: `${id} name` as PersonName,
  role,
  joinedAt: new Date('2026-01-01'),
})

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const seed = () => {
  fake.seed('beverages', 'w1', { id: 'w1', userId, name: 'W1', beverageType: 'wine' })
  for (let i = 0; i < 5; i++) {
    fake.seed('journal', `e${i}`, {
      type: 'in',
      userId,
      beverageId: 'w1',
      row: 0,
      col: i,
      date: new Date(2026, 0, i + 1),
    })
  }
}

// The viewer (user-1) shares a cellar with marie. She owns 'm1', still placed, and
// 'm2', which she has already drunk — so it is out of cellar and out of the
// viewer's visible library, yet its exit belongs to the shared journal.
const seedHousehold = () => {
  fake.seed('household-members', userId, member(userId, 'owner'))
  fake.seed('household-members', 'marie', member('marie', 'member'))
  fake.seed('beverages', 'w1', { id: 'w1', userId, name: 'W1', beverageType: 'wine' })
  fake.seed('beverages', 'm1', { id: 'm1', userId: 'marie', name: 'M1', beverageType: 'wine' })
  fake.seed('beverages', 'm2', { id: 'm2', userId: 'marie', name: 'M2', beverageType: 'wine' })
  fake.seed('cellar', 'marie_m1', { userId: 'marie', beverageId: 'm1', row: 0, col: 1 })
  fake.seed('journal', 'j-mine', {
    type: 'in',
    userId,
    beverageId: 'w1',
    row: 0,
    col: 0,
    date: new Date('2026-01-01'),
  })
  fake.seed('journal', 'j-hers', {
    type: 'in',
    userId: 'marie',
    beverageId: 'm1',
    row: 0,
    col: 1,
    date: new Date('2026-01-02'),
  })
  fake.seed('journal', 'j-hers-out', {
    type: 'out',
    userId: 'marie',
    beverageId: 'm2',
    row: 1,
    col: 1,
    date: new Date('2026-01-03'),
  })
}

describe('JournalQuery.page', () => {
  test('returns a bounded page most-recent-first with hasMore', async () => {
    seed()
    const first = await JournalQuery.page(userId, { limit: 2, offset: 0 })
    expect(first.items.length).toBe(2)
    expect(first.hasMore).toBe(true)
    // date desc: e4 (Jan 5) then e3 (Jan 4)
    expect(first.items.map((i) => i.position)).toEqual(['A5', 'A4'])
  })

  test('offset advances the page and clears hasMore at the end', async () => {
    seed()
    const page = await JournalQuery.page(userId, { limit: 2, offset: 4 })
    expect(page.items.length).toBe(1)
    expect(page.hasMore).toBe(false)
  })

  test('resumes after the previous page’s cursor without re-reading it', async () => {
    seed()
    const first = await JournalQuery.page(userId, { limit: 2 })
    expect(first.endCursor).toBe('e3' as never)

    const second = await JournalQuery.page(userId, { limit: 2, after: first.endCursor })
    expect(second.items.map((i) => i.position)).toEqual(['A3', 'A2'])
    expect(second.hasMore).toBe(true)

    const last = await JournalQuery.page(userId, { limit: 2, after: second.endCursor })
    expect(last.items.map((i) => i.position)).toEqual(['A1'])
    expect(last.hasMore).toBe(false)
  })

  test('a cursor page is billed for its own entries, where an offset pays for every skipped one', async () => {
    seed()
    const first = await JournalQuery.page(userId, { limit: 2 })

    const beforeCursor = fake.queryDocReads
    await JournalQuery.page(userId, { limit: 2, after: first.endCursor })
    const cursorCost = fake.queryDocReads - beforeCursor

    const beforeOffset = fake.queryDocReads
    await JournalQuery.page(userId, { limit: 2, offset: 2 })
    const offsetCost = fake.queryDocReads - beforeOffset

    // The events after the cursor, limit + 1 (the scope is memoized by then).
    expect(cursorCost).toBe(3)
    expect(offsetCost).toBe(cursorCost + 2)
  })

  test('merges every member’s movements, each naming who moved the bottle', async () => {
    seedHousehold()

    const { items } = await JournalQuery.page(userId, { limit: 15, offset: 0 })

    expect(items.map(({ beverageId }) => String(beverageId))).toEqual(['m2', 'm1', 'w1'])
    const byBeverage = new Map(items.map((item) => [String(item.beverageId), item]))
    expect(byBeverage.get('w1')?.actor).toMatchObject({ userId, isMine: true })
    expect(byBeverage.get('w1')?.actor.displayName).toBeUndefined()
    expect(byBeverage.get('m1')?.actor).toMatchObject({
      userId: 'marie',
      displayName: 'marie name',
      isMine: false,
    })
  })

  test('keeps a housemate’s exit even though its wine left the shared cellar', async () => {
    seedHousehold()

    const { items } = await JournalQuery.page(userId, { limit: 15, offset: 0 })

    expect(items.find(({ beverageId }) => beverageId === 'm2')).toMatchObject({
      type: 'out',
      beverageName: 'M2',
    })
  })
})

describe('JournalQuery.page of one cellar', () => {
  // The kitchen was racked before it was turned into an open cellar, so its
  // movements are recorded under both fields. The oldest entry names no cellar.
  const seedCellars = () => {
    seedHousehold()
    const movements = [
      ['c1', userId, { gridCellar: { id: 'kitchen', name: 'Cuisine' } }],
      ['c2', 'marie', { gridCellar: { id: 'garage' } }],
      ['c3', 'marie', { openCellar: { id: 'kitchen', name: 'Cuisine' } }],
      ['c4', userId, { gridCellar: { id: 'kitchen', name: 'Cuisine' } }],
      ['c5', 'stranger', { gridCellar: { id: 'kitchen' } }],
    ] as const
    movements.forEach(([id, author, cellar], index) => {
      fake.seed('journal', id, {
        type: 'in',
        userId: author,
        beverageId: 'w1',
        row: 0,
        col: index,
        date: new Date(2026, 5, index + 1),
        ...cellar,
      })
    })
  }
  const kitchen = 'kitchen' as CellarId

  test('keeps every member’s movements of that cellar, racked or open', async () => {
    seedCellars()
    const { items, hasMore } = await JournalQuery.page(userId, { limit: 15, cellarId: kitchen })
    expect(items.map(({ position }) => position)).toEqual(['A4', 'A3', 'A1'])
    expect(items.every(({ cellarId }) => cellarId === kitchen)).toBe(true)
    expect(hasMore).toBe(false)
  })

  test('pages by cursor within the cellar, billed for its own entries', async () => {
    seedCellars()
    const first = await JournalQuery.page(userId, { limit: 2, cellarId: kitchen })
    expect(first.items.map(({ position }) => position)).toEqual(['A4', 'A3'])
    expect(first.hasMore).toBe(true)

    const before = fake.queryDocReads
    const second = await JournalQuery.page(userId, {
      limit: 2,
      cellarId: kitchen,
      after: first.endCursor,
    })
    expect(second.items.map(({ position }) => position)).toEqual(['A1'])
    expect(second.hasMore).toBe(false)
    expect(fake.queryDocReads - before).toBe(1)
  })

  test('leaves the movements without a recorded cellar to the whole journal', async () => {
    seedCellars()
    const { items } = await JournalQuery.page(userId, { limit: 15 })
    expect(items.filter(({ cellarId }) => !cellarId)).toHaveLength(3)
    expect(items).toHaveLength(7)
  })

  test('answers an empty page for a cellar nobody in the household used', async () => {
    seedCellars()
    const page = await JournalQuery.page(userId, { limit: 15, cellarId: 'other' as CellarId })
    expect(page).toEqual({ items: [], hasMore: false, endCursor: undefined })
  })
})

describe('JournalQuery producer', () => {
  test('carries the wine’s producer so the journal can show it above the name', async () => {
    fake.seed('beverages', 'w1', {
      id: 'w1',
      userId,
      name: 'Les Pucelles',
      producer: 'Domaine Leflaive',
      beverageType: 'wine',
    })
    fake.seed('beverages', 'w2', { id: 'w2', userId, name: 'W2', beverageType: 'wine' })
    fake.seed('journal', 'j1', {
      type: 'in',
      userId,
      beverageId: 'w1',
      row: 0,
      col: 0,
      date: new Date('2026-01-02'),
    })
    fake.seed('journal', 'j2', {
      type: 'in',
      userId,
      beverageId: 'w2',
      row: 0,
      col: 1,
      date: new Date('2026-01-01'),
    })

    const { items } = await JournalQuery.page(userId, { limit: 15, offset: 0 })

    expect(items.map(({ beverageProducer }) => beverageProducer as string | undefined)).toEqual([
      'Domaine Leflaive',
      undefined,
    ])
  })
})

describe('JournalQuery price', () => {
  test('carries what one bottle cost so a recent move can show it', async () => {
    fake.seed('beverages', 'w1', {
      id: 'w1',
      userId,
      name: 'Pavillon Rouge',
      beverageType: 'wine',
      purchase: { price: 250 },
    })
    fake.seed('beverages', 'w2', { id: 'w2', userId, name: 'W2', beverageType: 'wine' })
    fake.seed('journal', 'j1', {
      type: 'in',
      userId,
      beverageId: 'w1',
      row: 0,
      col: 0,
      date: new Date('2026-01-02'),
    })
    fake.seed('journal', 'j2', {
      type: 'in',
      userId,
      beverageId: 'w2',
      row: 0,
      col: 1,
      date: new Date('2026-01-01'),
    })

    const { items } = await JournalQuery.page(userId, { limit: 15, offset: 0 })

    expect(items.map(({ winePrice }) => winePrice as number | undefined)).toEqual([250, undefined])
  })
})

describe('JournalQuery.latestExit', () => {
  test('returns the household’s most recent exit, skipping newer entries', async () => {
    seedHousehold()
    // A later 'in' must not shadow the exit: only 'out' events qualify.
    fake.seed('journal', 'j-mine-in-later', {
      type: 'in',
      userId,
      beverageId: 'w1',
      row: 0,
      col: 2,
      date: new Date('2026-01-05'),
    })

    const exit = await JournalQuery.latestExit(userId)

    expect(exit).toMatchObject({ type: 'out', beverageName: 'M2' })
    expect(exit?.actor).toMatchObject({ userId: 'marie', isMine: false })
  })

  test('undefined when no bottle ever left the cellar', async () => {
    seed()

    expect(await JournalQuery.latestExit(userId)).toBeUndefined()
  })

  test('costs one bounded query plus the exit’s wine, never a journal scan', async () => {
    seedHousehold()

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    await JournalQuery.latestExit(userId)

    // The household members query and the limit(1) exit query.
    expect(fake.queryReads - before.queryReads).toBe(2)
    // The membership doc and the exit's wine (m2), read by id.
    expect(fake.docReads - before.docReads).toBe(2)
  })
})

describe('JournalQuery.historyOf', () => {
  test('names the member behind each movement of a shared wine', async () => {
    seedHousehold()
    const wine = { id: 'm1', userId: 'marie', name: 'M1', beverageType: 'wine' }
    const entries = await JournalQuery.entriesByBeverageIds(userId, ['m1'] as never)

    // A test fixture, not the full wine shape.
    const history = await JournalQuery.historyOf(userId, wine as never, entries)

    expect(history).toHaveLength(1)
    expect(history[0]?.actor).toMatchObject({
      userId: 'marie',
      displayName: 'marie name',
      isMine: false,
    })
  })

  test('entries stay scoped to the household, never another cellar', async () => {
    seedHousehold()
    fake.seed('journal', 'j-stranger', {
      type: 'in',
      userId: 'stranger',
      beverageId: 'm1',
      row: 2,
      col: 2,
      date: new Date('2026-01-04'),
    })

    const entries = await JournalQuery.entriesByBeverageIds(userId, ['m1'] as never)

    expect(entries.map(({ userId: actor }) => String(actor))).toEqual(['marie'])
  })
})
