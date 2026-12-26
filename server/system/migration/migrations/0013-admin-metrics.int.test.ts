import { beforeEach, describe, expect, test } from 'bun:test'
import { createFakeFirestore, type FakeFirestore } from '~/test/fake-firestore'
import { migration0013 } from './0013-admin-metrics'

let fake: FakeFirestore

beforeEach(() => {
  fake = createFakeFirestore()
})

const migrate = () => migration0013.migrate({ db: fake.db })

describe('migration 0013 admin-metrics', () => {
  test('deletes the projection and nothing else', async () => {
    fake.seed('admin-metrics', 'current', { totalUsers: 10 })
    fake.seed('ai-usage', '2026-12', { webLookups: 4 })
    fake.seed('user-profiles', 'u1', { userId: 'u1' })

    expect(await migrate()).toEqual({ ok: true, transformed: 1 })

    expect(fake.snapshot('admin-metrics').size).toBe(0)
    expect(fake.snapshot('ai-usage').get('2026-12')).toEqual({ webLookups: 4 })
    expect(fake.snapshot('user-profiles').size).toBe(1)
  })

  test('does nothing when it runs again', async () => {
    fake.seed('admin-metrics', 'current', { totalUsers: 10 })
    await migrate()
    expect(await migrate()).toEqual({ ok: true, transformed: 0 })
  })
})
