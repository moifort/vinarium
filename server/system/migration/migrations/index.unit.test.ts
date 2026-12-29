import { describe, expect, test } from 'bun:test'
import { migrations } from '~/system/migration/migrations'

// The runner keeps the last version applied and only plays the ones above it: a
// migration deployed after a higher number is skipped without a word. The list is
// therefore refused while a number is missing, which another branch still holds, or
// taken twice.
const problems = (versions: readonly number[]): string[] => {
  const sorted = [...versions].sort((a, b) => a - b)
  return sorted.slice(1).flatMap((version, index) => {
    const before = sorted[index] as number
    if (version === before) return [`${version} is taken twice`]
    return Array.from({ length: version - before - 1 }, (_, i) => `${before + 1 + i} is missing`)
  })
}

test('every migration has its own number, and none is missing', () => {
  expect(problems(migrations.map(({ version }) => version))).toEqual([])
})

describe('the numbers of a list of migrations', () => {
  test('name what is missing and what is taken twice', () => {
    expect(problems([100, 103])).toEqual(['101 is missing', '102 is missing'])
    expect(problems([1, 2, 2, 3])).toEqual(['2 is taken twice'])
  })
  test('are right in any order, from any first number', () => {
    for (const versions of [[], [1], [3, 1, 2], [41, 42]]) expect(problems(versions)).toEqual([])
  })
})
