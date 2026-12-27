import { writeFileSync } from 'node:fs'

// What xcresulttool says of a run, as the Markdown table of the report and as JUnit. A scenario
// green on a later try passes for xcodebuild: the table names it, so nobody takes it for settled.

type Node = {
  nodeType: string
  name: string
  result?: string
  durationInSeconds?: number
  children?: Node[]
}
export type Scenario = {
  name: string
  verdict: 'pass' | 'flaky' | 'FAIL'
  seconds: number
  message?: string
}

const children = (node: Node, type: string) =>
  (node.children ?? []).filter(({ nodeType }) => nodeType === type)
const under = (node: Node, type: string): Node[] => [
  ...(node.nodeType === type ? [node] : []),
  ...(node.children ?? []).flatMap((child) => under(child, type)),
]

export const scenarios = (results: { testNodes?: Node[] }): Scenario[] =>
  (results.testNodes ?? [])
    .flatMap((root) => under(root, 'Test Suite'))
    .flatMap((suite) =>
      children(suite, 'Test Case')
        // A scenario the run ended before reaching has no result: it is not a green one.
        .map((test) => {
          const tries = under(test, 'Repetition')
          const passed = test.result === 'Passed'
          return {
            name: suite.name,
            verdict: !passed
              ? ('FAIL' as const)
              : tries.some(({ result }) => result === 'Failed')
                ? ('flaky' as const)
                : ('pass' as const),
            seconds: tries.length
              ? tries.reduce((total, { durationInSeconds }) => total + (durationInSeconds ?? 0), 0)
              : (test.durationInSeconds ?? 0),
            message: under(test, 'Failure Message')[0]?.name,
          }
        }),
    )

const cell = (text: string) => text.split('\n')[0].replaceAll('|', '/').slice(0, 200)
const xml = (text: string) =>
  text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('"', '&quot;')

export const table = (played: Scenario[]) =>
  [
    '| Scenario | Result | Time |',
    '|---|---|---|',
    ...played.map(({ name, verdict, seconds, message }) => {
      const said = message ? `${verdict}: ${cell(message)}` : verdict
      return `| ${name} | ${said} | ${Math.round(seconds)} s |`
    }),
  ].join('\n')

export const junit = (played: Scenario[]) =>
  [
    '<?xml version="1.0" encoding="UTF-8"?>',
    `<testsuite name="ios" tests="${played.length}" failures="${played.filter(({ verdict }) => verdict === 'FAIL').length}">`,
    ...played.map(({ name, verdict, seconds, message }) => {
      const failure =
        verdict === 'FAIL' ? `<failure message="${xml(cell(message ?? 'failed'))}"/>` : ''
      return `  <testcase name="${xml(name)}" time="${seconds.toFixed(1)}">${failure}</testcase>`
    }),
    '</testsuite>',
    '',
  ].join('\n')

if (import.meta.main) {
  const [results, output] = process.argv.slice(2)
  const played = scenarios(await Bun.file(results).json())
  // Nothing on stdout says nothing was played.
  if (played.length > 0) {
    writeFileSync(output, junit(played))
    console.log(table(played))
  }
}
