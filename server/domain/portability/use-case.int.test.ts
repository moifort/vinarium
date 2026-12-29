import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'
import { mockObjectStore } from '~/test/fake-object-store'

mock.module('~/system/firebase', () => ({ db: fakeDb }))
// Deleting a beverage or an account reaches the attachment store.
const fakeStorage = mockObjectStore()

const { PortabilityUseCase } = await import('~/domain/portability/use-case')
const { EXPORT_SCHEMA_VERSION } = await import('~/domain/portability/types')

const userId = 'user-1' as UserId
const wid = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const seedWine = (id: string) =>
  fake.seed('beverages', id, {
    id,
    userId,
    name: `Beverage ${id}`,
    beverageType: 'wine',
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
  })

describe('PortabilityUseCase.exportAll', () => {
  test('reads raw records from every domain through their public queries', async () => {
    seedWine(wid(1))
    fake.seed('cellar', `${userId}~${wid(1)}`, {
      userId,
      beverageId: wid(1),
      row: 0,
      col: 0,
      createdAt: new Date('2026-01-02'),
      updatedAt: new Date('2026-01-02'),
    })
    fake.seed('tasting', `${userId}~${wid(1)}`, { userId, beverageId: wid(1), favorite: true })
    fake.seed('comments', 'c1', { id: 'c1', userId, beverageId: wid(1), text: 'Cassis' })
    // A housemate's comment on the same bottle is theirs to export, not ours.
    fake.seed('comments', 'c2', { id: 'c2', userId: 'marie', beverageId: wid(1), text: 'Noël' })

    const envelope = await PortabilityUseCase.exportAll(userId)

    expect(envelope.schemaVersion).toBe(EXPORT_SCHEMA_VERSION)
    expect(envelope.wines).toHaveLength(1)
    expect(envelope.cellar).toHaveLength(1)
    expect(envelope.tasting).toHaveLength(1)
    expect(envelope.comments.map(({ id }) => String(id))).toEqual(['c1'])
    // Cellar records are raw (no grid labels leak into a backup).
    expect(envelope.cellar[0]).not.toHaveProperty('rowLabel')
  })
})

describe('PortabilityUseCase.importAll', () => {
  test('replaces the collections and re-stamps the importing user', async () => {
    // Pre-existing data under this account must be wiped by the restore.
    seedWine(wid(99))
    fake.seed('attachments', 'a1', { id: 'a1', userId, beverageId: wid(99) })
    fakeStorage.put(`attachments/${userId}/${wid(99)}/a1`)

    const envelope = {
      schemaVersion: EXPORT_SCHEMA_VERSION,
      exportedAt: new Date('2026-02-01').toISOString(),
      userId: 'other-account',
      wines: [
        {
          id: wid(1),
          userId: 'other-account',
          name: 'Imported',
          beverageType: 'wine',
          notes: 'À carafer',
          createdAt: new Date('2026-01-01').toISOString(),
          updatedAt: new Date('2026-01-01').toISOString(),
        },
      ],
      cellar: [],
      tasting: [
        {
          userId: 'other-account',
          beverageId: wid(1),
          favorite: true,
          tastingNotes: 'Superbe',
          consumedDate: new Date('2026-01-20').toISOString(),
        },
      ],
      recommendation: [],
      gift: [],
      journal: [],
    }

    const result = await PortabilityUseCase.importAll(userId, JSON.stringify(envelope))

    // An export carries no bytes, so a restore cannot bring the files back: the
    // previous cellar's photos go rather than hang on whatever reuses an id.
    expect(fake.snapshot('attachments').size).toBe(0)
    expect(fakeStorage.objects.size).toBe(0)
    expect(result).toEqual({
      wines: 1,
      cellar: 0,
      tasting: 1,
      recommendation: 0,
      gift: 0,
      journal: 0,
      comments: 1,
    })
    // An export taken before comments: its notes come back as the owner's comment,
    // the tasting note winning over the bottle note.
    expect(fake.snapshot('beverages').get(wid(1))).not.toHaveProperty('notes')
    expect(fake.snapshot('tasting').get(`${userId}~${wid(1)}`)).not.toHaveProperty('tastingNotes')
    const tastingComment = fake.snapshot('comments').get(`${userId}~${wid(1)}`)
    expect(tastingComment?.text).toBe('Superbe')
    expect(tastingComment?.createdAt).toEqual(new Date('2026-01-20'))
    const wines = fake.snapshot('beverages')
    expect(wines.has(wid(99))).toBe(false) // old data wiped
    expect(wines.get(wid(1))?.userId).toBe(userId) // re-stamped to the importer
    expect(fake.snapshot('tasting').get(`${userId}~${wid(1)}`)?.userId).toBe(userId)
  })

  test('rejects invalid json and an unsupported schema version', async () => {
    expect(await PortabilityUseCase.importAll(userId, 'not json')).toEqual({
      error: 'invalid-json',
    })
    const wrongVersion = JSON.stringify({
      schemaVersion: EXPORT_SCHEMA_VERSION + 1,
      exportedAt: new Date('2026-02-01').toISOString(),
      userId,
      wines: [],
      cellar: [],
      tasting: [],
      recommendation: [],
      gift: [],
      journal: [],
    })
    expect(await PortabilityUseCase.importAll(userId, wrongVersion)).toEqual({
      error: `unsupported-schema-version:${EXPORT_SCHEMA_VERSION + 1}`,
    })
  })

  test('never touches a household member’s records', async () => {
    // A housemate's bottle and wine sit in the shared collections under their id.
    fake.seed('beverages', wid(50), {
      id: wid(50),
      userId: 'marie',
      name: 'Marie’s wine',
      beverageType: 'wine',
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })
    fake.seed('cellar', `marie_${wid(50)}`, {
      userId: 'marie',
      beverageId: wid(50),
      row: 5,
      col: 5,
      createdAt: new Date('2026-01-01'),
      updatedAt: new Date('2026-01-01'),
    })

    const envelope = {
      schemaVersion: EXPORT_SCHEMA_VERSION,
      exportedAt: new Date('2026-02-01').toISOString(),
      userId,
      wines: [],
      cellar: [],
      tasting: [],
      recommendation: [],
      gift: [],
      journal: [],
    }

    await PortabilityUseCase.importAll(userId, JSON.stringify(envelope))

    // The wipe is scoped to the importer, so marie's data survives intact.
    expect(fake.snapshot('beverages').has(wid(50))).toBe(true)
    expect(fake.snapshot('cellar').has(`marie_${wid(50)}`)).toBe(true)
  })
})

describe('PortabilityUseCase.importAll, for dates', () => {
  test('stores back the dates an export carried as strings', async () => {
    const at = new Date('2026-01-01')
    seedWine(wid(1))
    const of = { userId, beverageId: wid(1), row: 0, col: 0 }
    fake.seed('cellar', `${userId}~${wid(1)}`, { ...of, createdAt: at, updatedAt: at })
    fake.seed('journal', 'j1', { ...of, type: 'in', date: at })
    fake.seed('tasting', `${userId}~${wid(1)}`, { userId, beverageId: wid(1), consumedDate: at })

    const envelope = JSON.stringify(await PortabilityUseCase.exportAll(userId))
    await PortabilityUseCase.importAll(userId, envelope)

    const only = (collection: string) => [...fake.snapshot(collection).values()][0]
    expect(only('beverages')?.createdAt).toEqual(at)
    expect(only('beverages')?.updatedAt).toEqual(at)
    expect(only('cellar')?.createdAt).toEqual(at)
    expect(only('journal')?.date).toEqual(at)
    expect(only('tasting')?.consumedDate).toEqual(at)
  })

  test('gives a wine without a readable date the day of the restore', async () => {
    const envelope = {
      schemaVersion: EXPORT_SCHEMA_VERSION,
      exportedAt: new Date(),
      userId,
      wines: [{ id: wid(1), userId, name: 'Undated', beverageType: 'wine', createdAt: 'soon' }],
      cellar: [],
      tasting: [],
      recommendation: [],
      gift: [],
      journal: [],
    }

    await PortabilityUseCase.importAll(userId, JSON.stringify(envelope))

    const wine = fake.snapshot('beverages').get(wid(1))
    expect(wine?.createdAt).toBeInstanceOf(Date)
    expect(wine?.updatedAt).toBeInstanceOf(Date)
  })
})

describe('PortabilityUseCase.importAll, for bottles that already have an owner', () => {
  const at = new Date('2026-01-01')
  const wine = (id: string, owner: string, name: string) => ({
    id,
    userId: owner,
    name,
    beverageType: 'wine',
    createdAt: at,
    updatedAt: at,
  })
  const envelopeOf = (records: Record<string, unknown[]>) =>
    JSON.stringify({
      schemaVersion: EXPORT_SCHEMA_VERSION,
      exportedAt: at,
      userId: 'other-account',
      wines: [],
      cellar: [],
      tasting: [],
      recommendation: [],
      gift: [],
      journal: [],
      ...records,
    })

  test('restores the wine under a new id, its records with it, and leaves the original', async () => {
    fake.seed('beverages', wid(50), wine(wid(50), 'marie', 'Wine of Marie'))
    const of = { userId: 'other-account', beverageId: wid(50) }

    const result = await PortabilityUseCase.importAll(
      userId,
      envelopeOf({
        wines: [wine(wid(50), 'other-account', 'Restored'), wine(wid(1), 'other-account', 'Free')],
        cellar: [{ ...of, row: 0, col: 0, createdAt: at, updatedAt: at }],
        tasting: [{ ...of, rating: 4 }],
        recommendation: [{ ...of, recommenderName: 'Carla' }],
        gift: [{ ...of, received: { from: 'Bob' } }],
        journal: [{ ...of, type: 'in', row: 0, col: 0, date: at }],
        comments: [{ ...of, id: 'c', text: 'Cassis', createdAt: at, updatedAt: at }],
      }),
    )

    expect(result).toMatchObject({ wines: 2, cellar: 1, tasting: 1, journal: 1, comments: 1 })
    const wines = fake.snapshot('beverages')
    expect(wines.get(wid(50))).toMatchObject({ userId: 'marie', name: 'Wine of Marie' })
    expect(wines.get(wid(1))).toMatchObject({ userId, name: 'Free' })
    const restored = [...wines.values()].find(({ name }) => name === 'Restored')
    expect(restored?.userId).toBe(userId)
    expect(restored?.id).not.toBe(wid(50))
    for (const collection of ['cellar', 'tasting', 'recommendation', 'gift', 'journal', 'comments'])
      expect([...fake.snapshot(collection).values()].map((row) => row.beverageId)).toEqual([
        restored?.id,
      ])
  })

  test('leaves out the records of a wine the account does not see', async () => {
    fake.seed('beverages', wid(50), wine(wid(50), 'marie', 'Wine of Marie'))
    const of = { userId, beverageId: wid(50) }

    const result = await PortabilityUseCase.importAll(
      userId,
      envelopeOf({
        tasting: [{ ...of, rating: 1, tastingNotes: 'Bouchonné' }],
        comments: [{ ...of, id: 'c', text: 'Cassis', createdAt: at, updatedAt: at }],
      }),
    )

    expect(result).toMatchObject({ tasting: 0, comments: 0 })
    expect(fake.snapshot('tasting').size).toBe(0)
    expect(fake.snapshot('comments').size).toBe(0)
  })

  test('keeps what was said of a bottle of the shared cellar', async () => {
    const member = (id: string) => ({
      userId: id,
      householdId: 'h1',
      displayName: id,
      role: 'member',
      joinedAt: at,
    })
    fake.seed('household-members', userId, member(userId))
    fake.seed('household-members', 'marie', member('marie'))
    fake.seed('beverages', wid(50), wine(wid(50), 'marie', 'Wine of Marie'))

    await PortabilityUseCase.importAll(
      userId,
      envelopeOf({ tasting: [{ userId, beverageId: wid(50), favorite: true }] }),
    )

    expect(fake.snapshot('tasting').get(`${userId}~${wid(50)}`)).toMatchObject({ favorite: true })
    expect(fake.snapshot('beverages').get(wid(50))?.userId).toBe('marie')
  })
})

describe('the recorded cellar of a journal movement', () => {
  test('preserves a named grid and leaves an unknown legacy grid unknown', async () => {
    seedWine(wid(1))
    const entry = { userId, beverageId: wid(1), row: 0, col: 0, date: new Date('2026-01-02') }
    const gridCellar = { id: 'garage', name: 'Garage' }
    fake.seed('journal', 'old', { ...entry, type: 'in' })
    fake.seed('journal', 'new', { ...entry, type: 'out', gridCellar })
    const envelope = JSON.parse(JSON.stringify(await PortabilityUseCase.exportAll(userId)))
    await PortabilityUseCase.importAll(userId, envelope)
    const restored = [...fake.snapshot('journal').values()]
    expect(restored.find(({ type }) => type === 'out')?.gridCellar).toEqual(gridCellar)
    expect(restored.find(({ type }) => type === 'in')).not.toHaveProperty('gridCellar')
  })

  test('keeps its mark and its journal cellar through an export and an import', async () => {
    seedWine(wid(1))
    const at = new Date('2026-01-02')
    fake.seed('cellar', `${userId}~${wid(1)}`, {
      userId,
      beverageId: wid(1),
      cellarId: 'placard',
      row: 0,
      col: 3,
      slotless: true,
      createdAt: at,
      updatedAt: at,
    })
    fake.seed('journal', 'j1', {
      type: 'in',
      userId,
      beverageId: wid(1),
      row: 0,
      col: 3,
      openCellar: { id: 'placard', name: 'Placard' },
      date: at,
    })

    const envelope = JSON.parse(JSON.stringify(await PortabilityUseCase.exportAll(userId)))
    await PortabilityUseCase.importAll(userId, envelope)

    expect([...fake.snapshot('cellar').values()]).toMatchObject([{ slotless: true, col: 3 }])
    expect([...fake.snapshot('journal').values()]).toMatchObject([
      { openCellar: { id: 'placard', name: 'Placard' } },
    ])
  })
})
