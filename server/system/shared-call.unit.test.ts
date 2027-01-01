import { describe, expect, test } from 'bun:test'
import { sharedCalls } from '~/system/shared-call'

describe('sharedCalls', () => {
  test('the same thing asked while the call runs is called once', async () => {
    const shared = sharedCalls<string>()
    const { promise, resolve } = Promise.withResolvers<string>()
    let calls = 0
    const call = () => {
      calls++
      return promise
    }
    const answers = [shared('k', call), shared('k', call)]
    resolve('one')
    expect(await Promise.all(answers)).toEqual([
      { answer: 'one', joined: false },
      { answer: 'one', joined: true },
    ])
    expect(calls).toBe(1)
  })

  test('another thing, or the same one later, is called again', async () => {
    const shared = sharedCalls<string>()
    let calls = 0
    const call = async () => `${++calls}`
    await Promise.all([shared('a', call), shared('b', call)])
    expect(await shared('a', call)).toEqual({ answer: '3', joined: false })
  })

  test('a failure reaches everyone who waited, and is forgotten', async () => {
    const shared = sharedCalls<string>()
    const { promise, reject } = Promise.withResolvers<string>()
    const answers = Promise.allSettled([shared('k', () => promise), shared('k', () => promise)])
    reject(new Error('unavailable'))
    expect((await answers).map(({ status }) => status)).toEqual(['rejected', 'rejected'])
    expect(await shared('k', async () => 'ok')).toEqual({ answer: 'ok', joined: false })
  })
})
