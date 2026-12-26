import { describe, expect, test } from 'bun:test'
import { sharedRebuilds } from '~/system/shared-rebuild'

const at = (second: number) => new Date(Date.UTC(2026, 0, 1, 0, 0, second))

// A rebuild that answers when told, and counts how often it was started.
const heldBuild = () => {
  const { promise, resolve, reject } = Promise.withResolvers<string>()
  const build = () => {
    held.started++
    return promise
  }
  const held = { started: 0, build, resolve, reject }
  return held
}

describe('sharedRebuilds', () => {
  test('requests that find the same read model stale share one rebuild', async () => {
    const shared = sharedRebuilds<string>()
    const first = heldBuild()
    const second = heldBuild()
    const answers = [
      shared('k', { builtAt: at(2), changedAt: at(1) }, first.build),
      shared('k', { builtAt: at(3), changedAt: at(1) }, second.build),
      shared('k', { builtAt: at(3) }, second.build),
    ]
    first.resolve('one')
    expect(await Promise.all(answers)).toEqual(['one', 'one', 'one'])
    expect([first.started, second.started]).toEqual([1, 0])
  })

  test('a change since, even at the same instant, starts a rebuild that later requests join', async () => {
    const shared = sharedRebuilds<string>()
    const older = heldBuild()
    const newer = heldBuild()
    const unused = heldBuild()
    const before = shared('k', { builtAt: at(2), changedAt: at(1) }, older.build)
    const after = shared('k', { builtAt: at(3), changedAt: at(2) }, newer.build)
    // The older one ending leaves the newer one to be joined.
    older.resolve('older')
    expect(await before).toBe('older')
    const joined = shared('k', { builtAt: at(4), changedAt: at(2) }, unused.build)
    newer.resolve('newer')
    expect(await Promise.all([after, joined])).toEqual(['newer', 'newer'])
    expect(unused.started).toBe(0)
  })

  test('a failed rebuild is forgotten', async () => {
    const shared = sharedRebuilds<string>()
    const failing = heldBuild()
    const answer = shared('k', { builtAt: at(1) }, failing.build)
    failing.reject(new Error('unavailable'))
    await expect(answer).rejects.toThrow('unavailable')
    expect(await shared('k', { builtAt: at(2) }, async () => 'ok')).toBe('ok')
  })
})
