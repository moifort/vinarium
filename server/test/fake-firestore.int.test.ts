import { beforeEach, describe, expect, test } from 'bun:test'
import { FieldValue, Timestamp } from 'firebase-admin/firestore'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const note = (id: string) => fakeDb().collection('notes').doc(id)
type Write = (id: string, data: Record<string, unknown>, options?: { merge: true }) => void

// The three ways to write, which must all store the same thing.
const ways: [string, (write: (set: Write) => void) => Promise<unknown>][] = [
  [
    'a batch',
    async (write) => {
      const batch = fakeDb().batch()
      write((id, data, options) => batch.set(note(id), data, options ?? {}))
      await batch.commit()
    },
  ],
  [
    'a transaction',
    (write) =>
      fakeDb().runTransaction(async (tx) =>
        write((id, data, options) => tx.set(note(id), data, options ?? {})),
      ),
  ],
]

describe.each(ways)('%s', (_, together) => {
  test('refuses an undefined field, at any depth, and writes nothing', async () => {
    for (const refused of [{ text: undefined }, { volumes: [{ year: undefined }] }])
      await expect(
        together((set) => {
          set('a', { text: 'A' })
          set('b', refused)
        }),
      ).rejects.toThrow('Cannot use "undefined"')
    expect(fake.snapshot('notes').size).toBe(0)
  })

  test('stores what a direct write stores', async () => {
    const at = new Date('2026-01-01T00:00:00Z')
    const data = { at: Timestamp.fromDate(at), nested: { at: Timestamp.fromDate(at) }, count: 1 }
    await note('direct').set(data)
    await together((set) => set('together', data))
    expect(fake.data('notes', 'direct')).toEqual({ at, nested: { at }, count: 1 })
    expect(fake.data('notes', 'together')).toEqual(fake.data('notes', 'direct'))
  })

  test('merges and increments on what the write before it leaves', async () => {
    fake.seed('notes', 'a', { text: 'A', count: 1 })
    await together((set) => {
      set('a', { count: FieldValue.increment(2) }, { merge: true })
      set('a', { count: FieldValue.increment(3) }, { merge: true })
    })
    expect(fake.data('notes', 'a')).toEqual({ text: 'A', count: 6 })
  })
})

test('a batch that updates an absent document writes nothing of the rest', async () => {
  const batch = fakeDb().batch()
  batch.set(note('a'), { text: 'A' })
  batch.update(note('missing'), { text: 'B' })
  await expect(batch.commit()).rejects.toThrow('NOT_FOUND')
  expect(fake.snapshot('notes').size).toBe(0)
})

test('an update refuses an undefined field, alone or in a batch, and changes nothing', async () => {
  fake.seed('notes', 'a', { text: 'A', count: 1 })
  for (const refused of [{ text: undefined }, { volumes: [{ year: undefined }] }]) {
    await expect(note('a').update(refused)).rejects.toThrow('Cannot use "undefined"')
    const batch = fakeDb().batch()
    batch.update(note('a'), { count: 2 })
    expect(() => batch.update(note('a'), refused)).toThrow('Cannot use "undefined"')
  }
  expect(fake.data('notes', 'a')).toEqual({ text: 'A', count: 1 })
  expect(fake.directWrites).toEqual([])
  // Its neighbours: a null, and a field removed on purpose.
  await note('a').update({ text: null })
  expect(fake.data('notes', 'a')).toEqual({ text: null, count: 1 })
})
