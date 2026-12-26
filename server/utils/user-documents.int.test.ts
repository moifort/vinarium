import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { oneDocumentPerUser } = await import('~/utils/user-documents')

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

    expect(fake.snapshot('settings').get('r')).toEqual({ userId: 'r', daily: false, syncedAt: 1 })
    expect(await settings.findByUser('r')).toEqual({ userId: 'r', daily: false, syncedAt: 1 })
    expect(fake.transactions).toHaveLength(1)
  })

  test('writes nothing back over a document removed since', async () => {
    fake.seed('settings', 'r', { userId: 'r', daily: true })
    await settings.findByUser('r')
    await fakeDb().collection('settings').doc('r').delete()

    await settings.revise('r', (stored) => stored && { ...stored, syncedAt: 1 })

    expect(fake.snapshot('settings').has('r')).toBe(false)
  })

  test('creates the first document, without its absent fields', async () => {
    const created = await settings.revise('r', () => ({ userId: 'r', daily: undefined }))
    expect(created?.userId).toBe('r')
    expect(fake.snapshot('settings').get('r')).toEqual({ userId: 'r' })
  })
})
