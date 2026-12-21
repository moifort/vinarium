import { beforeEach, describe, expect, test } from 'bun:test'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'
import { migration0011 } from './0011-composite-ids'

let fake: FakeFirestore

beforeEach(() => {
  fake = createFakeFirestore()
})

const migrate = () => migration0011.migrate({ db: fake.db })

describe('migration 0011 composite-ids', () => {
  test('moves each document from its underscore id to its tilde id', async () => {
    fake.seed('cellar', 'u1_w1', { userId: 'u1', beverageId: 'w1', row: 0, col: 1 })
    fake.seed('tasting', 'u1_w1', { userId: 'u1', beverageId: 'w1', rating: 4 })
    fake.seed('scan-cache', 'abc_fr', { imageHash: 'abc', language: 'fr', name: 'Margaux' })
    fake.seed('dashboard-projections', 'usr_u1_u1', { scopeKey: 'usr_u1', userId: 'u1' })

    expect(await migrate()).toEqual({ ok: true, transformed: 4 })

    expect([...fake.snapshot('cellar').keys()]).toEqual(['u1~w1'])
    expect(fake.snapshot('cellar').get('u1~w1')).toEqual({
      userId: 'u1',
      beverageId: 'w1',
      row: 0,
      col: 1,
    })
    expect([...fake.snapshot('tasting').keys()]).toEqual(['u1~w1'])
    expect([...fake.snapshot('scan-cache').keys()]).toEqual(['abc~fr'])
    expect([...fake.snapshot('dashboard-projections').keys()]).toEqual(['usr_u1~u1'])
  })

  test('rewrites the id a comment carries along with its document', async () => {
    fake.seed('comments', 'u1_w1', { id: 'u1_w1', userId: 'u1', beverageId: 'w1', text: 'Ouvert' })

    await migrate()

    expect(fake.snapshot('comments').get('u1~w1')).toEqual({
      id: 'u1~w1',
      userId: 'u1',
      beverageId: 'w1',
      text: 'Ouvert',
    })
    expect(fake.snapshot('comments').has('u1_w1')).toBe(false)
  })

  test('keeps the document written under the new id since the deploy', async () => {
    fake.seed('gift', 'u1_w1', { userId: 'u1', beverageId: 'w1', recipientName: 'Léa' })
    fake.seed('gift', 'u1~w1', { userId: 'u1', beverageId: 'w1', recipientName: 'Paul' })

    await migrate()

    expect([...fake.snapshot('gift').keys()]).toEqual(['u1~w1'])
    expect(fake.snapshot('gift').get('u1~w1')?.recipientName).toBe('Paul')
  })

  test('keeps the higher count when a counter stands under both ids', async () => {
    fake.seed('ai-quotas', 'u1_2026-12', { userId: 'u1', month: '2026-12', scans: 7 })
    fake.seed('ai-quotas', 'u1~2026-12', { userId: 'u1', month: '2026-12', scans: 2 })
    fake.seed('scan-detections', 'u1_2026-12-20', {
      userId: 'u1',
      day: '2026-12-20',
      detections: 1,
    })
    fake.seed('scan-detections', 'u1~2026-12-20', {
      userId: 'u1',
      day: '2026-12-20',
      detections: 3,
    })

    await migrate()

    expect([...fake.snapshot('ai-quotas').keys()]).toEqual(['u1~2026-12'])
    expect(fake.snapshot('ai-quotas').get('u1~2026-12')?.scans).toBe(7)
    expect(fake.snapshot('scan-detections').get('u1~2026-12-20')?.detections).toBe(3)
  })

  test('leaves alone a document whose id is not the old form of its fields', async () => {
    fake.seed('scan-cache', 'abc', { imageHash: 'abc', name: 'Margaux' })
    fake.seed('scan-cache', 'def', { imageHash: 'def', language: 'fr', name: 'Pauillac' })

    expect(await migrate()).toEqual({ ok: true, transformed: 0 })

    expect([...fake.snapshot('scan-cache').keys()].sort()).toEqual(['abc', 'def'])
  })

  test('finds nothing left to move on a second run', async () => {
    fake.seed('recommendation', 'u1_w1', { userId: 'u1', beverageId: 'w1' })

    await migrate()

    expect(await migrate()).toEqual({ ok: true, transformed: 0 })
    expect([...fake.snapshot('recommendation').keys()]).toEqual(['u1~w1'])
  })
})
