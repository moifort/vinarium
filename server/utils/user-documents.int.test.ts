import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { atomically } = await import('~/utils/firestore')
const { oneDocumentPerUser, oneDocumentPerUserAndKey } = await import('~/utils/user-documents')

type Settings = { userId: string; daily?: boolean; syncedAt?: number }

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const settings = oneDocumentPerUser<Settings>({
  collection: () =>
    fakeDb().collection('settings') as unknown as FirebaseFirestore.CollectionReference<Settings>,
  cacheKeyOf: (userId) => `settings:${userId}`,
})
// Another request of the same person, landing between a read and a write.
const meanwhile = (data: Settings) => fake.seed('settings', data.userId, data)

describe('revise', () => {
  test('keeps a change made since the document was read', async () => {
    fake.seed('settings', 'r', { userId: 'r', daily: true })
    await settings.findByUser('r')
    meanwhile({ userId: 'r', daily: false })

    await settings.revise('r', (stored) => stored && { ...stored, syncedAt: 1 })

    expect(fake.data('settings', 'r')).toEqual({ userId: 'r', daily: false, syncedAt: 1 })
    expect(await settings.findByUser('r')).toEqual({ userId: 'r', daily: false, syncedAt: 1 })
    expect(fake.transactions).toHaveLength(1)
  })

  test('writes nothing back over a document removed since', async () => {
    fake.seed('settings', 'r', { userId: 'r', daily: true })
    await settings.findByUser('r')
    await fakeDb().collection('settings').doc('r').delete()

    await settings.revise('r', (stored) => stored && { ...stored, syncedAt: 1 })

    expect(fake.data('settings', 'r')).toBeNull()
  })

  test('creates the first document, without its absent fields', async () => {
    const created = await settings.revise('r', () => ({ userId: 'r', daily: undefined }))
    expect(created?.userId).toBe('r')
    expect(fake.data('settings', 'r')).toEqual({ userId: 'r' })
  })
})

type Rating = { userId: string; item: string; stars: number }

const ratings = () =>
  fakeDb().collection('ratings') as unknown as FirebaseFirestore.CollectionReference<Rating>
const keyOf = ({ item }: Rating) => item
const rating = oneDocumentPerUserAndKey<Rating>({ collection: ratings, keyOf, cacheTag: 'rating' })
const rated = (item: string, stars = 1): Rating => ({ userId: 'r', item, stars })
const seeded = (...items: string[]) => {
  for (const item of items) fake.seed('ratings', `r~${item}`, rated(item))
}
const starsOf = async (...items: string[]) =>
  (await Promise.all(items.map((item) => rating.findOne('r', item)))).map((found) => found?.stars)

describe('findOne', () => {
  test('a list asks each document once, absent ones included, in one round trip', async () => {
    seeded('a', 'b')
    const db = fakeDb()
    let trips = 0
    const { getAll } = db
    db.getAll = ((...refs: Parameters<typeof getAll>) => {
      trips++
      return getAll(...refs)
    }) as typeof getAll

    expect(await starsOf('a', 'b', 'a', 'missing')).toEqual([1, 1, 1, undefined])
    expect(await starsOf('missing', 'b')).toEqual([undefined, 1])
    expect([trips, fake.docReads, fake.queryReads]).toEqual([1, 3, 0])
  })

  test('takes the document from the whole read when the request holds it', async () => {
    seeded('a', 'b')
    await rating.findAllByUser('r')
    expect(await starsOf('a', 'b')).toEqual([1, 1])
    expect([fake.docReads, fake.queryReads]).toEqual([0, 1])
  })

  test('sees every write of its own request', async () => {
    seeded('a', 'b')
    await starsOf('a', 'b', 'c')
    await rating.save(rated('a', 5))
    await rating.save(rated('c', 4))
    expect(await starsOf('a', 'b', 'c')).toEqual([5, 1, 4])
    await rating.remove('r', 'a')
    expect(await starsOf('a', 'b')).toEqual([undefined, 1])
    await rating.removeAllByUser('r')
    expect(await starsOf('a', 'b', 'c')).toEqual([undefined, undefined, undefined])
  })

  test('sees a batch once it commits, even read while it was being filled', async () => {
    seeded('a', 'b')
    await starsOf('a', 'b')
    await atomically(async (batch) => {
      await rating.save(rated('a', 5), batch)
      await rating.remove('r', 'b', batch)
      expect(await starsOf('a', 'b')).toEqual([1, 1])
    })
    expect(await starsOf('a', 'b')).toEqual([5, undefined])
  })

  test('sees a batch once it commits, even when the whole collection was read meanwhile', async () => {
    seeded('a', 'b')
    const all = async () =>
      (await rating.findAllByUser('r')).map(({ item, stars }) => [item, stars])
    await atomically(async (batch) => {
      await rating.save(rated('a', 5), batch)
      await rating.remove('r', 'b', batch)
      expect(await all()).toEqual([
        ['a', 1],
        ['b', 1],
      ])
    })
    expect(await starsOf('a', 'b')).toEqual([5, undefined])
    expect(await all()).toEqual([['a', 5]])
  })

  test('a batch of one reader leaves the reads of another shared', async () => {
    seeded('a')
    fake.seed('ratings', 's~a', { userId: 's', item: 'a', stars: 2 })
    await atomically(async (batch) => {
      await rating.save(rated('a', 5), batch)
    })
    await rating.findAllByUser('s')
    await rating.findAllByUser('s')
    expect(fake.queryReads).toBe(1)
  })

  test('sees a write made beside the helper once it is told to forget', async () => {
    seeded('a')
    await starsOf('a')
    await ratings().doc('r~a').update({ stars: 5 })
    expect(await starsOf('a')).toEqual([1])
    rating.forget('r', 'a')
    expect(await starsOf('a')).toEqual([5])
  })

  test('a lookup asked after a write never joins the read sent before it', async () => {
    seeded('a')
    const before = rating.findOne('r', 'a')
    await rating.save(rated('a', 5))
    expect(await starsOf('a')).toEqual([5])
    await before
    expect(await starsOf('a')).toEqual([5])
  })

  test('reads the id a document had before where the current one holds nothing', async () => {
    const moved = oneDocumentPerUserAndKey<Rating>({
      collection: ratings,
      keyOf,
      cacheTag: 'moved',
      legacyIdOf: (userId, key) => `${userId}_${key}`,
    })
    seeded('a')
    fake.seed('ratings', 'r_a', rated('a', 9))
    fake.seed('ratings', 'r_old', rated('old', 3))
    const found = await Promise.all(['a', 'old', 'none'].map((item) => moved.findOne('r', item)))
    expect(found.map((one) => one?.stars)).toEqual([1, 3, undefined])
    expect(fake.docReads).toBe(5)
    await moved.remove('r', 'old')
    expect(await moved.findOne('r', 'old')).toBeUndefined()
  })

  test('reads each time without a cache tag', async () => {
    const plain = oneDocumentPerUserAndKey<Rating>({ collection: ratings, keyOf })
    seeded('a')
    await plain.findOne('r', 'a')
    await plain.findOne('r', 'a')
    expect(fake.docReads).toBe(2)
  })
})
