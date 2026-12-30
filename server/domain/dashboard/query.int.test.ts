import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { BeverageId } from '~/domain/beverage/types'
import { CellarId } from '~/domain/cellar/primitives'
import type { CellarCol, CellarRow } from '~/domain/cellar/types'
import type { HouseholdId, HouseholdMember } from '~/domain/household/types'
import { Year } from '~/domain/shared/primitives'
import type { PersonName, UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { DashboardQuery } = await import('~/domain/dashboard/query')
const { DashboardCommand } = await import('~/domain/dashboard/command')
const { CellarCommand } = await import('~/domain/cellar/command')
const { CellarUseCase } = await import('~/domain/cellar/use-case')

const userId = 'user-1' as UserId
const currentYear = new Date().getFullYear()

let fake = resetFakeFirestore()

beforeEach(() => {
  fake = resetFakeFirestore()
})

const seedDashboardData = () => {
  // The owner's note, as the comment it became.
  fake.seed('comments', `${userId}~w1`, {
    id: `${userId}~w1`,
    beverageId: 'w1',
    userId,
    text: 'À carafer une heure.',
    createdAt: new Date('2026-01-10'),
    updatedAt: new Date('2026-01-10'),
  })
  fake.seed('beverages', 'w1', {
    id: 'w1',
    userId,
    name: 'Château Cave',
    beverageType: 'wine',
    producer: 'Domaine Cave',
    purchase: { price: 30 },
    wine: {
      color: 'red',
      vintage: 2018,
      drinkWindow: { from: currentYear - 1, until: currentYear + 5 },
    },
    createdAt: new Date('2026-01-10'),
  })
  fake.seed('beverages', 'w2', {
    id: 'w2',
    userId,
    name: 'Domaine Favori',
    beverageType: 'wine',
    wine: { color: 'white', vintage: 2019 },
    createdAt: new Date('2026-01-05'),
  })
  fake.seed('cellar', `${userId}~w1`, {
    userId,
    beverageId: 'w1',
    row: 0,
    col: 0,
    createdAt: new Date('2026-01-10'),
    updatedAt: new Date('2026-01-10'),
  })
  fake.seed('tasting', `${userId}~w2`, {
    userId,
    beverageId: 'w2',
    favorite: true,
    rating: 5,
    consumedDate: new Date('2026-02-01'),
  })
  fake.seed('journal', 'j1', {
    userId,
    beverageId: 'w1',
    type: 'in',
    row: 0,
    col: 0,
    date: new Date('2026-01-10'),
  })
  fake.seed('journal', 'j2', {
    userId,
    beverageId: 'w2',
    type: 'out',
    row: 1,
    col: 1,
    date: new Date('2026-02-01'),
  })
}

const member = (id: string, role: 'owner' | 'member'): HouseholdMember => ({
  userId: id as UserId,
  householdId: 'h1' as HouseholdId,
  displayName: `${id} name` as PersonName,
  role,
  joinedAt: new Date('2026-01-01'),
})

// A member who joined an existing cellar: they own nothing yet, everything on
// screen is the owner's. This is the shape the invited user sees on first launch.
const seedInvitedMember = () => {
  fake.seed('household-members', 'owner', member('owner', 'owner'))
  fake.seed('household-members', 'guest', member('guest', 'member'))
  fake.seed('beverages', 'o1', {
    id: 'o1',
    userId: 'owner',
    name: 'Château Partagé',
    beverageType: 'wine',
    purchase: { price: 42 },
    wine: { color: 'red', drinkWindow: { from: currentYear - 1, until: currentYear + 5 } },
    createdAt: new Date('2026-01-10'),
  })
  fake.seed('cellar', 'owner_o1', {
    userId: 'owner',
    beverageId: 'o1',
    row: 0,
    col: 0,
    createdAt: new Date('2026-01-10'),
    updatedAt: new Date('2026-01-10'),
  })
  fake.seed('journal', 'j-owner', {
    userId: 'owner',
    beverageId: 'o1',
    type: 'in',
    row: 0,
    col: 0,
    date: new Date('2026-01-10'),
  })
  fake.seed('tasting', 'owner_o1', {
    userId: 'owner',
    beverageId: 'o1',
    favorite: true,
    rating: 5,
    consumedDate: new Date('2026-02-01'),
  })
}

describe('DashboardQuery.view (household)', () => {
  test('an invited member sees the cellar they were shared', async () => {
    seedInvitedMember()

    const view = await DashboardQuery.view('guest' as UserId)

    expect(view.bottleCount).toBe(1)
    expect(view.cellarStatistics).toMatchObject([{ occupied: 1, red: 1, vintages: [] }])
    expect(view.totalValue).toBe(42)
    expect(view.readyToDrink).toMatchObject([{ id: 'o1', position: 'A1' }])
    expect(view.lastBottle).toMatchObject({ wine: { id: 'o1' }, position: 'A1' })
    expect(view.history).toHaveLength(1)
    expect(view.history[0]?.actor).toMatchObject({ displayName: 'owner name', isMine: false })
  })

  test('favorites stay personal: a housemate’s tasting note is not the viewer’s', async () => {
    seedInvitedMember()

    const view = await DashboardQuery.view('guest' as UserId)

    expect(view.favorites).toEqual([])
  })

  test('a member’s own favorite counts even on a bottle the household shares', async () => {
    seedInvitedMember()
    fake.seed('tasting', 'guest_o1', {
      userId: 'guest',
      beverageId: 'o1',
      favorite: true,
      rating: 4,
      consumedDate: new Date('2026-03-01'),
    })

    const view = await DashboardQuery.view('guest' as UserId)

    expect(view.favorites).toMatchObject([{ id: 'o1', name: 'Château Partagé', rating: 4 }])
  })
})

describe('DashboardQuery.view', () => {
  test('counts each placed bottle once, by kind, and leaves unknown years out of the histogram', async () => {
    seedDashboardData()
    const drinks = [
      { beverageType: 'wine', subtype: 'sparkling', wine: { color: 'white', vintage: 2018 } },
      { beverageType: 'wine', wine: { color: 'rosé' } },
      { beverageType: 'wine', wine: { vintage: 2020 } },
      { beverageType: 'sake', subtype: 'sparkling' },
      { beverageType: 'beer', subtype: 'ipa' },
      { beverageType: 'spirit', subtype: 'whisky' },
      { beverageType: 'spirit', subtype: 'gin' },
      { beverageType: 'spirit', subtype: 'whisky' },
      { beverageType: 'spirit', subtype: 'other' },
      { beverageType: 'spirit' },
      { beverageType: 'cider' },
      { beverageType: 'other' },
    ]
    for (const [col, drink] of drinks.entries()) {
      const id = `drink${col}`
      fake.seed('beverages', id, { id, userId, name: id, ...drink, createdAt: new Date() })
      fake.seed('cellar', `${userId}~${id}`, {
        userId,
        beverageId: id,
        row: 1,
        col,
        createdAt: new Date(),
        updatedAt: new Date(),
      })
    }

    const view = await DashboardQuery.view(userId)

    expect(view.cellarStatistics).toEqual([
      {
        cellarId: CellarId('usr_user-1'),
        occupied: 13,
        besideSlots: 0,
        red: 1,
        white: 0,
        rose: 1,
        sparkling: 1,
        unclassified: 1,
        spirits: 5,
        beers: 1,
        others: 3,
        spiritTypes: [
          { subtype: 'whisky', count: 2 },
          { subtype: 'gin', count: 1 },
        ],
        beerTypes: [{ subtype: 'ipa', count: 1 }],
        vintages: [
          { year: Year(2018), count: 2 },
          { year: Year(2020), count: 1 },
        ],
        lastAddedAt: expect.any(Date),
      },
    ])
  })

  test('dates each cellar by its newest bottle, a move keeping the date', async () => {
    seedDashboardData()
    fake.seed('beverages', 'whisky', {
      id: 'whisky',
      userId,
      name: 'Nikka',
      beverageType: 'spirit',
    })
    const added = new Date('2026-02-14')
    fake.seed('cellar', `${userId}~whisky`, {
      userId,
      beverageId: 'whisky',
      row: 1,
      col: 1,
      createdAt: added,
      updatedAt: added,
    })
    await CellarCommand.moveBottle(userId, 'whisky' as BeverageId, 2 as CellarRow, 2 as CellarCol)

    const [statistics] = (await DashboardQuery.view(userId)).cellarStatistics

    expect(statistics?.lastAddedAt).toEqual(added)
  })

  test('assembles the dashboard view', async () => {
    seedDashboardData()

    const view = await DashboardQuery.view(userId)

    expect(view.bottleCount).toBe(1)
    expect(view.capacity).toBe(48)
    expect(view.totalValue).toBe(30)
    expect(view.readyToDrink).toMatchObject([{ id: 'w1', position: 'A1', urgent: false }])
    expect(view.favorites).toMatchObject([{ id: 'w2', name: 'Domaine Favori', rating: 5 }])
    expect(view.lastBottle).toMatchObject({ wine: { id: 'w1' }, position: 'A1' })
    expect(view.lastExit).toMatchObject({ beverageId: 'w2', type: 'out' })
    expect(view.history).toHaveLength(2)
  })

  test('a wine scanned without a bottle placed joins the recent activity by date', async () => {
    seedDashboardData()
    fake.seed('beverages', 'w3', {
      id: 'w3',
      userId,
      name: 'Bandol Rosé',
      beverageType: 'wine',
      wine: { color: 'rose', vintage: 2023 },
      createdAt: new Date('2026-03-01'),
    })

    const view = await DashboardQuery.view(userId)

    expect(view.history.map(({ beverageId, type }) => `${type}-${beverageId}`)).toEqual([
      'scan-w3',
      'out-w2',
      'in-w1',
    ])
    expect(view.history[0]).toMatchObject({ position: '', wineVintage: 2023 })
    expect(view.history[0]?.date).toEqual(new Date('2026-03-01'))
  })

  test('a scanned wine already told by a move or a placed bottle is not a scan', async () => {
    seedDashboardData()
    // w1 is placed and moved in, w2 moved out: both are among the latest wines.
    const view = await DashboardQuery.view(userId)

    expect(view.history.filter(({ type }) => type === 'scan')).toEqual([])
  })

  test('the ready wine and the movements carry what the home screen draws', async () => {
    seedDashboardData()
    fake.seed('tasting', `${userId}~w1`, { userId, beverageId: 'w1', favorite: true })

    const view = await DashboardQuery.view(userId)

    expect(view.readyToDrink).toMatchObject([
      {
        id: 'w1',
        producer: 'Domaine Cave',
        vintage: 2018,
        notes: 'À carafer une heure.',
        isFavorite: true,
        labelFamily: 'burgundy',
        drinkFrom: currentYear - 1,
        drinkUntil: currentYear + 5,
      },
    ])
    expect(view.history.find(({ beverageId }) => beverageId === 'w2')).toMatchObject({
      wineVintage: 2019,
      wineLabelFamily: 'burgundy',
    })
  })

  test('each shelf carries the slot, keeping window, stock and price its vignettes show', async () => {
    seedDashboardData()
    // A second bottle of the ready wine, and one of the favorite, in the cellar.
    fake.seed('beverages', 'w1b', {
      id: 'w1b',
      userId,
      name: 'château cave',
      beverageType: 'wine',
      producer: 'Domaine Cave',
      purchase: { price: 30 },
      wine: { color: 'red', vintage: 2018, drinkWindow: { until: currentYear + 5 } },
      createdAt: new Date('2026-01-11'),
    })
    fake.seed('cellar', `${userId}~w1b`, {
      userId,
      beverageId: 'w1b',
      row: 0,
      col: 1,
      createdAt: new Date('2026-01-11'),
      updatedAt: new Date('2026-01-11'),
    })
    fake.seed('beverages', 'w2b', {
      id: 'w2b',
      userId,
      name: 'Domaine Favori',
      beverageType: 'wine',
      wine: { color: 'white', vintage: 2019, drinkWindow: { until: currentYear + 9 } },
      createdAt: new Date('2026-01-12'),
    })
    fake.seed('cellar', `${userId}~w2b`, {
      userId,
      beverageId: 'w2b',
      row: 1,
      col: 2,
      createdAt: new Date('2026-01-12'),
      updatedAt: new Date('2026-01-12'),
    })

    const view = await DashboardQuery.view(userId)

    expect(view.readyToDrink.find(({ id }) => id === 'w1')).toMatchObject({
      position: 'A1',
      drinkUntil: currentYear + 5,
      estimatedPrice: 30,
      stock: 2,
    })
    // The favorite itself was drunk: its slot is the identical bottle's.
    expect(view.favorites).toMatchObject([{ id: 'w2', position: 'B3', stock: 1 }])
  })

  test('the ready wine and the favorite carry their region and country', async () => {
    seedDashboardData()
    fake.seed('beverages', 'w1', {
      ...fake.snapshot('beverages').get('w1'),
      region: 'Bordeaux',
      country: 'France',
    })
    fake.seed('beverages', 'w2', {
      ...fake.snapshot('beverages').get('w2'),
      region: 'Mosel',
      country: 'Allemagne',
    })

    const view = await DashboardQuery.view(userId)

    expect(view.readyToDrink[0]).toMatchObject({ region: 'Bordeaux', country: 'France' })
    expect(view.favorites[0]).toMatchObject({ region: 'Mosel', country: 'Allemagne' })
  })

  test('a favorite with no bottle left has no slot and a stock of zero', async () => {
    seedDashboardData()

    const view = await DashboardQuery.view(userId)

    expect(view.favorites[0]?.position).toBeUndefined()
    expect(view.favorites[0]?.stock).toBe(0)
  })

  test('the counts span every ready bottle and favorite, beyond the capped lists', async () => {
    seedDashboardData()
    for (let i = 0; i < 7; i++) {
      fake.seed('beverages', `r${i}`, {
        id: `r${i}`,
        userId,
        name: `Prêt ${i}`,
        beverageType: 'wine',
        wine: { color: 'white', drinkWindow: { from: currentYear - 1 } },
        createdAt: new Date('2026-01-01'),
      })
      fake.seed('cellar', `${userId}~r${i}`, {
        userId,
        beverageId: `r${i}`,
        row: 2,
        col: i,
        createdAt: new Date('2026-01-01'),
        updatedAt: new Date('2026-01-01'),
      })
      fake.seed('tasting', `${userId}~r${i}`, { userId, beverageId: `r${i}`, favorite: true })
    }

    const view = await DashboardQuery.view(userId)

    expect(view.readyToDrink).toHaveLength(5)
    expect(view.readyToDrinkCount).toBe(8)
    expect(view.cellarStatistics).toMatchObject([{ occupied: 8, red: 1, white: 7 }])
    expect(view.favorites).toHaveLength(5)
    expect(view.favoriteCount).toBe(8)
  })

  test('the total value counts the bottles in the cellar, not the whole library', async () => {
    seedDashboardData()
    // A priced wine that never made it to a slot: owned, listed, but not stock.
    fake.seed('beverages', 'w3', {
      id: 'w3',
      userId,
      name: 'Château Jamais Rangé',
      beverageType: 'wine',
      purchase: { price: 80 },
      wine: { color: 'red' },
      createdAt: new Date('2026-01-12'),
    })

    const view = await DashboardQuery.view(userId)

    expect(view.totalValue).toBe(30)
    expect(view.bottleCount).toBe(1)
  })

  test('taking a bottle out drops its price from the total value', async () => {
    seedDashboardData()

    await CellarUseCase.removeBottle(userId, 'w1' as BeverageId)
    const view = await DashboardQuery.view(userId)

    // The wine stays in the library, its price leaves the cellar with the bottle.
    expect(view.totalValue).toBe(0)
    expect(view.bottleCount).toBe(0)
  })

  test('only the viewer’s latest dated tastings appear, even without stars or a heart', async () => {
    seedDashboardData()
    for (let day = 1; day <= 7; day++) {
      const id = 'tasted-' + day
      fake.seed('beverages', id, {
        id,
        userId,
        name: id,
        beverageType: 'wine',
        createdAt: new Date('2025-01-01'),
      })
      fake.seed('tasting', userId + '~' + id, {
        userId,
        beverageId: id,
        consumedDate: new Date(2026, 2, day),
      })
    }
    fake.seed('tasting', userId + '~w1', { userId, beverageId: 'w1', rating: 5 })
    fake.seed('tasting', 'other~w1', {
      userId: 'other',
      beverageId: 'w1',
      consumedDate: new Date(2026, 3, 10),
    })
    const view = await DashboardQuery.view(userId)
    expect(view.recentTastings.map(({ id }) => String(id))).toEqual([
      'tasted-7',
      'tasted-6',
      'tasted-5',
      'tasted-4',
      'tasted-3',
    ])
    expect(view.recentTastings[0]?.rating).toBeUndefined()
    expect(view.favorites.map(({ id }) => String(id))).toEqual(['w2'])
  })

  test('every read is bounded: no library or journal scan', async () => {
    seedDashboardData()

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    await DashboardQuery.view(userId)

    // The cellar scan, the household's extra cellars, the journal page, the
    // limit(1) latest exit, the favorite count aggregation and the limit(5)
    // top favorites and recent tasting queries plus an empty 4–5 star tasting page, and the comments
    // of the ready shelf, and the limit(5) latest wines for the scans — no scan
    // of the library, journal, or all favorites.
    expect(fake.queryReads - before.queryReads).toBe(10)
    // Keyed doc reads: the scope membership doc, the cellar-config doc, plus
    // each unique wine once (w1, w2) — overlapping sections share the per-request
    // beverage cache instead of re-reading the same document. The latest-wines
    // query may already hold them, which saves those two.
    expect(fake.docReads - before.docReads).toBeLessThanOrEqual(4)
  })

  test('the read budget stays flat as the journal and library grow', async () => {
    seedDashboardData()
    // A mature account: hundreds of wines and journal entries beyond the caps.
    for (let i = 0; i < 200; i++) {
      fake.seed('beverages', `extra-${i}`, {
        id: `extra-${i}`,
        userId,
        name: `Extra ${i}`,
        beverageType: 'wine',
        createdAt: new Date('2025-01-01'),
      })
      fake.seed('journal', `extra-j-${i}`, {
        userId,
        beverageId: 'w1',
        type: 'in',
        row: 0,
        col: 0,
        date: new Date('2025-01-01'),
      })
    }

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const view = await DashboardQuery.view(userId)

    expect(view.bottleCount).toBe(1)
    expect(view.lastExit).toMatchObject({ beverageId: 'w2', type: 'out' })
    // Identical to the small-account budget: growth costs nothing.
    expect(fake.queryReads - before.queryReads).toBe(10)
    expect(fake.docReads - before.docReads).toBeLessThanOrEqual(4)
  })

  test('bounds favorite reads to the section limit even with dozens of favorites', async () => {
    seedDashboardData()
    for (let i = 0; i < 30; i++) {
      fake.seed('beverages', `fav-${i}`, {
        id: `fav-${i}`,
        userId,
        name: `Fav ${i}`,
        beverageType: 'wine',
        createdAt: new Date('2025-01-01'),
      })
      fake.seed('tasting', `${userId}~fav-${i}`, {
        userId,
        beverageId: `fav-${i}`,
        favorite: true,
      })
    }

    const before = fake.queryDocReads
    const view = await DashboardQuery.view(userId)

    expect(view.favoriteCount).toBe(31)
    expect(view.favorites).toHaveLength(5)
    // Cellar (1) + extra cellars empty (1) + journal (2) + lastExit (1) + topFavorites (5)
    // + latest wines (5) + recent tasting (1) = 16, never 31 favorite documents. A record looked up by
    // id is a query until migration 0011 has run, hence the margin.
    expect(fake.queryDocReads - before).toBeLessThanOrEqual(18)
  })
})

describe('DashboardQuery.projected (read model)', () => {
  test('reopening reads back the exact view with Dates revived in 2 doc reads and 0 queries', async () => {
    seedDashboardData()
    const t0 = new Date(`${currentYear}-06-15T10:00:00.000Z`)
    const computed = await DashboardQuery.projected(userId, t0)

    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const cached = await DashboardQuery.projected(
      userId,
      new Date(`${currentYear}-06-15T10:05:00.000Z`),
    )

    expect(cached).toEqual(computed)
    expect(cached.cellarStatistics[0]?.lastAddedAt).toEqual(new Date('2026-01-10'))
    expect(cached.lastBottle?.date).toEqual(computed.lastBottle?.date)
    expect(cached.lastExit?.date).toEqual(computed.lastExit?.date)
    expect(cached.favorites[0]?.tastingDate).toEqual(computed.favorites[0]?.tastingDate)
    expect(cached.recentTastings[0]?.tastingDate).toEqual(new Date('2026-02-01'))
    expect(cached.history[0]?.date).toEqual(computed.history[0]?.date)
    // Projection + stamp in one getAll (membership doc is already memoized in
    // this request; in a fresh request it is 1 membership + 2 getAll = 3 docReads,
    // 0 queries).
    expect(fake.queryReads - before.queryReads).toBe(0)
    expect(fake.docReads - before.docReads).toBe(2)
  })

  test('rebuilds once the scope is stamped after builtAt', async () => {
    seedDashboardData()
    fake.seed('tasting', `${userId}~w1`, { userId, beverageId: 'w1', favorite: true })
    const t0 = new Date(`${currentYear}-06-15T10:00:00.000Z`)
    const first = await DashboardQuery.projected(userId, t0)
    expect(first.bottleCount).toBe(1)
    expect(first.rebuy).toMatchObject([{ id: 'w2' }])

    await CellarUseCase.removeBottle(userId, 'w1' as BeverageId)
    await DashboardCommand.stamp(userId, new Date(`${currentYear}-06-15T10:01:00.000Z`))

    const rebuilt = await DashboardQuery.projected(
      userId,
      new Date(`${currentYear}-06-15T10:02:00.000Z`),
    )
    expect(rebuilt.bottleCount).toBe(0)
    expect(rebuilt.totalValue).toBe(0)
    expect(rebuilt.rebuy.map(({ id }) => String(id)).sort()).toEqual(['w1', 'w2'])
  })

  test('rebuilds a projection packed before the view gained a field', async () => {
    seedDashboardData()
    const t0 = new Date(`${currentYear}-06-15T10:00:00.000Z`)
    await DashboardQuery.projected(userId, t0)
    const [[id, packed]] = [...fake.snapshot('dashboard-projections')] as [
      [string, Record<string, unknown>],
    ]
    fake.seed('dashboard-projections', id, { ...packed, shape: 4 })

    const before = { queryReads: fake.queryReads }
    await DashboardQuery.projected(userId, new Date(`${currentYear}-06-15T10:05:00.000Z`))
    expect(fake.queryReads - before.queryReads).toBeGreaterThan(0)
  })

  test('rebuilds in a new calendar year so drinking windows stay accurate', async () => {
    seedDashboardData()
    const thisYear = new Date(`${currentYear}-12-31T23:59:00.000Z`)
    await DashboardQuery.projected(userId, thisYear)

    const nextYear = new Date(`${currentYear + 1}-01-01T00:01:00.000Z`)
    const before = { queryReads: fake.queryReads }
    await DashboardQuery.projected(userId, nextYear)
    expect(fake.queryReads - before.queryReads).toBeGreaterThan(0)
  })
})

describe('DashboardQuery rebuy', () => {
  const seed = (
    id: string,
    name: string,
    note: Record<string, unknown>,
    details: Record<string, unknown> = {},
    owner: UserId = userId,
  ) => {
    fake.seed('beverages', id, {
      id,
      userId: owner,
      name,
      beverageType: 'wine',
      producer: 'Domaine Tempier',
      wine: { color: 'red', vintage: 2023, ...details },
      createdAt: new Date(),
    })
    fake.seed('tasting', `${owner}~${id}`, { userId: owner, beverageId: id, ...note })
  }
  const tasted = { rating: 4, consumedDate: new Date('2026-01-05') }

  test('scans past five favorites in batches and does not reload placed bottles', async () => {
    for (let i = 0; i < 100; i++) {
      const id = `a${String(i).padStart(3, '0')}`
      seed(id, id, { favorite: true })
      fake.seed('cellar', `${userId}~${id}`, {
        userId,
        beverageId: id,
        row: Math.floor(i / 10),
        col: i % 10,
        createdAt: new Date(),
        updatedAt: new Date(),
      })
    }
    seed('b', 'Lulu et Lucien', { favorite: true })
    seed('c', 'Bandol Rosé', tasted, { color: 'rosé' })
    const view = await DashboardQuery.view(userId)
    expect(view.favorites).toHaveLength(5)
    expect(view.rebuy).toMatchObject([
      { id: 'b', isFavorite: true },
      { id: 'c', isFavorite: false, rating: 4 },
    ])
    expect(view.rebuy[1]?.estimatedPrice).toBeUndefined()
    expect(fake.queryReads).toBeLessThanOrEqual(13)
    expect(fake.docReads).toBeLessThanOrEqual(105)
  })

  test('keeps favorites ahead of tasted wines and caps the shortlist at three', async () => {
    seed('a', 'Favorite', { favorite: true, rating: 2 })
    seed('b', 'Five', { ...tasted, rating: 5 })
    seed('c', 'Four', tasted)
    seed('d', 'Another four', tasted)
    const { rebuy } = await DashboardQuery.projected(userId)
    expect(rebuy).toHaveLength(3)
    expect(rebuy[0]).toMatchObject({ id: 'a', isFavorite: true, rating: 2 })
    expect(rebuy.slice(1)).toMatchObject([
      { isFavorite: false, rating: 5 },
      { isFavorite: false, rating: 4 },
    ])
  })

  test('deduplicates repeated cuvées and honors vintages, ratings, wine family and consumption', async () => {
    seed('a', 'Cuvée Réserve', { favorite: true }, { cuvee: 'Cuvee reserve' })
    seed('b', 'CUVEE RESERVE', tasted)
    seed('c', 'Cuvée Réserve', tasted, { vintage: 2021 })
    seed('d', 'Under four', { ...tasted, rating: 3 })
    seed('e', 'No tasting', { rating: 5 })
    fake.seed('beverages', 'f', {
      id: 'f',
      userId,
      beverageType: 'beer',
      name: 'Beer',
      createdAt: new Date(),
    })
    fake.seed('tasting', `${userId}~f`, { userId, beverageId: 'f', favorite: true })
    expect((await DashboardQuery.view(userId)).rebuy).toMatchObject([
      { id: 'a' },
      { id: 'c', vintage: 2021 },
    ])
  })

  test('excludes identical bottles in another cellar and hidden household records', async () => {
    seedInvitedMember()
    const guest = 'guest' as UserId
    const owner = 'owner' as UserId
    seed('a', 'Bandol', { favorite: true }, { cuvee: 'Tourtine' }, guest)
    seed('b', 'Bandol', { favorite: true }, { cuvee: 'Migoua' }, guest)
    seed('c', 'Bandol', {}, { cuvee: 'Tourtine' }, owner)
    fake.seed('cellar', 'owner_c', {
      userId: owner,
      beverageId: 'c',
      cellarId: 'garage',
      row: 0,
      col: 0,
      createdAt: new Date(),
      updatedAt: new Date(),
    })
    seed('d', 'Private', tasted, {}, owner)
    fake.seed('tasting', 'guest_d', { userId: guest, beverageId: 'd', favorite: true })
    seed('e', 'Housemate', tasted, {}, owner)
    expect((await DashboardQuery.view(guest)).rebuy).toMatchObject([{ id: 'b', cuvee: 'Migoua' }])
  })
})
