import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { FieldValue, GeoPoint, Timestamp } from 'firebase-admin/firestore'
import type { BeverageId } from '~/domain/beverage/types'
import type { UserId } from '~/domain/shared/types'
import {
  createFakeFirestore,
  fakeDb,
  resetFakeFirestore,
  startFakeRequest,
} from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const {
  compositeId,
  deleteAllOwnedBy,
  findDocuments,
  findDocumentsPerRequest,
  findUnderIdOrLegacy,
  readDocuments,
  setInBatches,
  userBeverageRecordRepository,
  withoutAbsentFields,
} = await import('~/utils/firestore')

const userId = 'user-1' as UserId
type Record = { userId: UserId; beverageId: BeverageId; note: string }
const repo = userBeverageRecordRepository<Record>('records')

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

describe('userBeverageRecordRepository.findManyByBeverageIds', () => {
  const seed = () => {
    fake.seed('records', `${userId}_w1`, { userId, beverageId: 'w1', note: 'a' })
    fake.seed('records', `${userId}_w2`, { userId, beverageId: 'w2', note: 'b' })
    fake.seed('records', `${userId}_w3`, { userId, beverageId: 'w3', note: 'c' })
  }

  test('loads only the requested ids in one documentId-in query (no full scan, misses free)', async () => {
    seed()
    const before = { reads: fake.reads, queryDocReads: fake.queryDocReads }
    const result = await repo.findManyByBeverageIds(userId, ['w1', 'w3'] as BeverageId[])
    expect(result.map((r) => String(r.beverageId)).sort()).toEqual(['w1', 'w3'])
    // One batched `documentId() in` query returning only the 2 matching docs.
    expect(fake.reads - before.reads).toBe(1)
    expect(fake.queryDocReads - before.queryDocReads).toBe(2)
  })

  test('returns [] with zero reads for an empty id list', async () => {
    seed()
    const before = fake.reads
    expect(await repo.findManyByBeverageIds(userId, [])).toEqual([])
    expect(fake.reads - before).toBe(0)
  })

  test('filters out ids that have no record', async () => {
    seed()
    const result = await repo.findManyByBeverageIds(userId, ['w1', 'missing'] as BeverageId[])
    expect(result.map((r) => String(r.beverageId))).toEqual(['w1'])
  })
})

describe('fake Firestore array operators', () => {
  test('array-contains matches a document holding the value', async () => {
    const local = createFakeFirestore()
    local.seed('beverages', 'w1', { userId: 'u1', searchIndex: ['margaux', 'chateau'] })
    local.seed('beverages', 'w2', { userId: 'u1', searchIndex: ['petrus'] })

    const snap = await local.db
      .collection('beverages')
      .where('searchIndex', 'array-contains', 'margaux')
      .get()

    expect(snap.docs.map((doc) => doc.ref.id)).toEqual(['w1'])
  })

  test('array-contains-any matches on any of the values', async () => {
    const local = createFakeFirestore()
    local.seed('beverages', 'w1', { userId: 'u1', searchIndex: ['margaux'] })
    local.seed('beverages', 'w2', { userId: 'u1', searchIndex: ['p:u1:alice'] })
    local.seed('beverages', 'w3', { userId: 'u1', searchIndex: ['petrus'] })

    const snap = await local.db
      .collection('beverages')
      .where('searchIndex', 'array-contains-any', ['margaux', 'p:u1:alice'])
      .get()

    expect(snap.docs.map((doc) => doc.ref.id)).toEqual(['w1', 'w2'])
  })

  test('a missing array never matches', async () => {
    const local = createFakeFirestore()
    local.seed('beverages', 'w1', { userId: 'u1' })

    const snap = await local.db
      .collection('beverages')
      .where('searchIndex', 'array-contains', 'margaux')
      .get()

    expect(snap.docs).toEqual([])
  })
})

type Note = { userId: string; text?: string }

const notes = () =>
  fakeDb().collection('notes') as unknown as FirebaseFirestore.CollectionReference<Note>

describe('compositeId', () => {
  test('joins the parts with a tilde, in their order', () => {
    expect(compositeId('user-1', '2026-11')).toBe('user-1~2026-11')
    expect(compositeId('user-1', 'dune--frank-herbert')).toBe('user-1~dune--frank-herbert')
  })
})

describe('readDocuments', () => {
  test('answers each id in its order, undefined where nothing is stored', async () => {
    fake.seed('notes', 'b', { userId: 'r', text: 'B' })

    expect(await readDocuments(notes(), ['a', 'b'])).toEqual([
      undefined,
      { userId: 'r', text: 'B' },
    ])
    expect(fake.docReads).toBe(2)
  })

  test('reads nothing for no id', async () => {
    expect(await readDocuments(notes(), [])).toEqual([])
    expect(fake.docReads).toBe(0)
  })
})

describe('findDocuments', () => {
  test('asks each id once and leaves the absent out', async () => {
    fake.seed('notes', 'a', { userId: 'r', text: 'A' })
    fake.seed('notes', 'c', { userId: 'r', text: 'C' })

    const found = await findDocuments(notes(), ['c', 'a', 'c', 'missing'])

    expect(found.map((note) => note.text)).toEqual(['C', 'A'])
    expect(fake.docReads).toBe(3)
  })
})

describe('findDocumentsPerRequest', () => {
  test('reads a document once per request, whoever asks it', async () => {
    startFakeRequest()
    fake.seed('notes', 'a', { userId: 'r', text: 'A' })

    await findDocumentsPerRequest(notes(), ['a', 'b'], (id) => `notes:${id}`)
    const again = await findDocumentsPerRequest(notes(), ['b', 'a'], (id) => `notes:${id}`)

    expect(again.map((note) => note.text)).toEqual(['A'])
    expect(fake.docReads).toBe(2)
  })
})

describe('withoutAbsentFields', () => {
  test('drops the absent fields of maps and of the maps inside lists', () => {
    const stored = { title: 'A', year: undefined, volumes: [{ name: 'B', number: undefined }] }
    expect(withoutAbsentFields(stored)).toStrictEqual({
      title: 'A',
      volumes: [{ name: 'B' }],
    } as unknown as typeof stored)
  })

  test('leaves the values Firestore gives a meaning to as they are', () => {
    const values = {
      date: new Date(0),
      count: FieldValue.increment(1),
      writtenAt: FieldValue.serverTimestamp(),
      moment: Timestamp.fromMillis(5),
      place: new GeoPoint(1, 2),
      bytes: Buffer.from('ab'),
    }
    const kept = withoutAbsentFields({ inside: values }).inside
    for (const key of Object.keys(values) as (keyof typeof values)[])
      expect(kept[key]).toBe(values[key])
  })
})

describe('setInBatches', () => {
  test('writes every document, a few hundred to a batch, without its absent fields', async () => {
    const writes = Array.from({ length: 450 }, (_, index) => ({
      ref: notes().doc(`n${index}`),
      data: { userId: 'r', text: undefined },
    }))

    await setInBatches(writes)

    expect(fake.snapshot('notes').size).toBe(450)
    expect(fake.snapshot('notes').get('n449')).toEqual({ userId: 'r' })
    expect(fake.batches.map((batch) => batch.ops.length)).toEqual([400, 50])
  })
})

describe('deleteAllOwnedBy', () => {
  test('deletes the user’s documents and the ones named beside, never the neighbour’s', async () => {
    fake.seed('notes', 'mine', { userId: 'r' })
    fake.seed('notes', 'theirs', { userId: 'other' })
    fake.seed('balances', 'r', { userId: 'r' })

    await deleteAllOwnedBy(notes(), 'r', [fakeDb().collection('balances').doc('r')])

    expect([...fake.snapshot('notes').keys()]).toEqual(['theirs'])
    expect(fake.snapshot('balances').size).toBe(0)
  })
})

describe('findUnderIdOrLegacy', () => {
  test('finds a document under its id, or under its legacy id until it moved', async () => {
    fake.seed('notes', 'r~a', { userId: 'r', text: 'A' })
    fake.seed('notes', 'r_b', { userId: 'r', text: 'B' })

    const found = await findUnderIdOrLegacy(notes(), [
      { id: 'r~a', legacyId: 'r_a' },
      { id: 'r~b', legacyId: 'r_b' },
      { id: 'r~c', legacyId: 'r_c' },
    ])

    expect([...found.keys()].sort()).toEqual(['r~a', 'r~b'])
    expect(found.get('r~b')?.data().text).toBe('B')
    expect(fake.queryReads).toBe(1)
  })

  test('prefers the current id when both hold a document', async () => {
    fake.seed('notes', 'r_a', { userId: 'r', text: 'old' })
    fake.seed('notes', 'r~a', { userId: 'r', text: 'new' })

    const found = await findUnderIdOrLegacy(notes(), [{ id: 'r~a', legacyId: 'r_a' }])

    expect(found.get('r~a')?.data().text).toBe('new')
  })
})
