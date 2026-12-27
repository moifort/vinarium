import { describe, expect, test } from 'bun:test'
import { junit, scenarios, table } from './report'

const failure = (name: string) => ({ nodeType: 'Failure Message', name })
const suite = (name: string, test: object) => ({
  nodeType: 'Test Suite',
  name,
  children: [{ nodeType: 'Test Case', name: 'testFlow()', ...test }],
})
const results = {
  testNodes: [
    {
      nodeType: 'Test Plan',
      name: 'Vinarium',
      children: [
        suite('CellarFlowTest', { result: 'Passed', durationInSeconds: 160.4 }),
        suite('FavoriteFlowTest', {
          result: 'Passed',
          durationInSeconds: 50,
          children: [
            {
              nodeType: 'Repetition',
              name: 'First Run',
              result: 'Failed',
              durationInSeconds: 100,
              children: [failure('a tap was lost')],
            },
            {
              nodeType: 'Repetition',
              name: 'Retry 1',
              result: 'Passed',
              durationInSeconds: 50,
            },
          ],
        }),
        suite('GiveAsGiftFlowTest', {
          result: 'Failed',
          durationInSeconds: 30,
          children: [failure('Element "Give" | "Offrir" not found\nsecond line')],
        }),
        suite('ScanIntoCellarFlowTest', { durationInSeconds: 0 }),
      ],
    },
  ],
}

describe('the iOS report', () => {
  const played = scenarios(results)

  test('a scenario green on a second try is named, one that never ended is not green', () => {
    expect(played.map(({ name, verdict }) => [name, verdict])).toEqual([
      ['CellarFlowTest', 'pass'],
      ['FavoriteFlowTest', 'flaky'],
      ['GiveAsGiftFlowTest', 'FAIL'],
      ['ScanIntoCellarFlowTest', 'FAIL'],
    ])
  })

  test('a suite inside another is counted once', () => {
    const nested = { nodeType: 'Test Suite', name: 'Outer', children: results.testNodes }
    expect(scenarios({ testNodes: [nested] })).toEqual(played)
  })

  test('a run that played nothing says nothing, which the runner takes for no run', async () => {
    const report = Bun.spawn(['bun', `${import.meta.dir}/report.ts`, '/dev/stdin', '/dev/null'], {
      stdin: new Blob(['{"testNodes":[]}']),
      stdout: 'pipe',
    })
    expect(await new Response(report.stdout).text()).toBe('')
    expect(await report.exited).toBe(0)
  })

  test('the table holds one line per scenario, with every try in its time', () => {
    const lines = table(played).split('\n')
    expect(lines).toHaveLength(6)
    expect(lines[3]).toBe('| FavoriteFlowTest | flaky: a tap was lost | 150 s |')
    expect(lines[4]).toBe(
      '| GiveAsGiftFlowTest | FAIL: Element "Give" / "Offrir" not found | 30 s |',
    )
  })

  test('JUnit counts the failures and escapes their message', () => {
    const report = junit(played)
    expect(report).toContain('tests="4" failures="2"')
    expect(report).toContain('Element &quot;Give&quot;')
  })

  test('a run without a test has no scenario', () => {
    expect(scenarios({})).toEqual([])
  })
})
