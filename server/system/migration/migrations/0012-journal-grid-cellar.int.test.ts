import { beforeEach, describe, expect, test } from 'bun:test'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'
import { migration0012 } from './0012-journal-grid-cellar'

let fake: FakeFirestore

beforeEach(() => {
  fake = createFakeFirestore()
})

const migrate = () => migration0012.migrate({ db: fake.db })
const day = (value: number) => new Date(Date.UTC(2026, 9, value))
const SLOT = { row: 0, col: 0 }

const move = (id: string, type: 'in' | 'out', at: Date, extra: Record<string, unknown> = {}) =>
  fake.seed('journal', id, { userId: 'u1', beverageId: 'w1', type, date: at, ...SLOT, ...extra })
const cellarOf = (id: string) => fake.snapshot('journal').get(id)?.gridCellar
const primary = (name?: string) =>
  fake.seed('cellar-configs', 'usr_u1', { rows: 5, cols: 6, ...(name ? { name } : {}) })
const secondGrid = (at: Date, scopeKey = 'usr_u1') =>
  fake.seed('cellar-configs', 'garage', { scopeKey, name: 'Garage', createdAt: at })
const household = (createdBy: string, joinedAt: Date) => {
  fake.seed('households', 'h1', { id: 'h1', createdBy })
  fake.seed('household-members', 'u1', { userId: 'u1', householdId: 'h1', joinedAt })
  fake.seed('cellar-configs', 'hh_h1', { rows: 5, cols: 6, name: 'Commune' })
}

describe('migration 0012 journal-grid-cellar', () => {
  test('names the only grid there ever was, and keeps the rest of the entry', async () => {
    primary('Cave du bas')
    move('in', 'in', day(1))
    move('out', 'out', day(2))

    expect(await migrate()).toEqual({ ok: true, transformed: 2 })

    expect(fake.snapshot('journal').get('in')).toEqual({
      userId: 'u1',
      beverageId: 'w1',
      type: 'in',
      date: day(1),
      ...SLOT,
      gridCellar: { id: 'usr_u1', name: 'Cave du bas' },
    })
    expect(cellarOf('out')).toEqual({ id: 'usr_u1', name: 'Cave du bas' })
  })

  test('records an unnamed or never sized primary cellar by its id alone', async () => {
    move('in', 'in', day(1))
    await migrate()
    expect(cellarOf('in')).toEqual({ id: 'usr_u1' })
  })

  test('ignores an open cellar, whose movements already name it', async () => {
    fake.seed('cellar-configs', 'open', { scopeKey: 'usr_u1', layout: 'open', createdAt: day(1) })
    move('open', 'in', day(2), { openCellar: { id: 'open', name: 'Placard' } })
    move('grid', 'in', day(3), { beverageId: 'w2' })

    expect(await migrate()).toEqual({ ok: true, transformed: 1 })
    expect(cellarOf('open')).toBeUndefined()
    expect(cellarOf('grid')).toEqual({ id: 'usr_u1' })
  })

  test('leaves a movement no rule settles once there were two grids', async () => {
    secondGrid(day(5))
    move('in', 'in', day(6))
    move('out', 'out', day(7))

    expect(await migrate()).toEqual({ ok: true, transformed: 0 })
  })

  test('follows a bottle from the cellar it entered to its exit', async () => {
    secondGrid(day(5))
    move('in', 'in', day(4))
    move('out', 'out', day(7))

    await migrate()
    expect(cellarOf('out')).toEqual({ id: 'usr_u1' })
  })

  test('reads the entry from the exit that recorded its cellar', async () => {
    secondGrid(day(5))
    move('in', 'in', day(6))
    move('out', 'out', day(7), { gridCellar: { id: 'garage', name: 'Garage' } })

    await migrate()
    expect(cellarOf('in')).toEqual({ id: 'garage', name: 'Garage' })
  })

  test('splits a move at one instant into the stay it ends and the one it opens', async () => {
    secondGrid(day(5))
    move('first', 'in', day(4))
    move('moved-in', 'in', day(6), { row: 2 })
    move('moved-out', 'out', day(6))
    fake.seed('cellar', 'u1~w1', { userId: 'u1', beverageId: 'w1', cellarId: 'garage', row: 2 })

    await migrate()
    expect(cellarOf('moved-out')).toEqual({ id: 'usr_u1' })
    expect(cellarOf('moved-in')).toEqual({ id: 'garage', name: 'Garage' })
  })

  test("keeps the founder's cellar through the creation of the household", async () => {
    household('u1', day(5))
    move('in', 'in', day(1))
    await migrate()
    expect(cellarOf('in')).toEqual({ id: 'hh_h1', name: 'Commune' })
  })

  test('leaves what a member moved before joining', async () => {
    household('u2', day(5))
    move('before', 'in', day(1))
    move('after', 'in', day(6), { beverageId: 'w2' })
    await migrate()
    expect(cellarOf('before')).toBeUndefined()
    expect(cellarOf('after')).toEqual({ id: 'hh_h1', name: 'Commune' })
  })

  test('leaves what was moved since joining a household left later', async () => {
    fake.seed('household-invitations', 'c1', { usedBy: 'u1', usedAt: day(5) })
    move('before', 'in', day(1))
    move('since', 'in', day(6), { beverageId: 'w2' })
    await migrate()
    expect(cellarOf('before')).toEqual({ id: 'usr_u1' })
    expect(cellarOf('since')).toBeUndefined()
  })

  test('changes nothing on a second run', async () => {
    move('in', 'in', day(1))
    await migrate()
    expect(await migrate()).toEqual({ ok: true, transformed: 0 })
  })
})
