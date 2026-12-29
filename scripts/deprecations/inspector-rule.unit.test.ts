import { describe, expect, it } from 'bun:test'
import { buildSchema } from 'graphql'
import spareDeprecatedArguments from './inspector-rule'

const oldSchema = buildSchema(`
  type Query {
    events(limit: Int, offset: Int @deprecated(reason: "since 1.11: use after")): Int
  }
`)
const removed = (path: string, type = 'FIELD_ARGUMENT_REMOVED') => ({
  type,
  path,
  message: 'removed',
  criticality: { level: 'BREAKING' },
})
const levelOf = (change: ReturnType<typeof removed>) =>
  spareDeprecatedArguments({ changes: [change], oldSchema })[0]?.criticality.level

describe('the removal of an argument', () => {
  it('passes once the argument was deprecated', () => {
    expect(levelOf(removed('Query.events.offset'))).toBe('DANGEROUS')
  })

  it('stays breaking when the argument was not deprecated', () => {
    expect(levelOf(removed('Query.events.limit'))).toBe('BREAKING')
  })

  it('leaves every other change as it was found', () => {
    expect(levelOf(removed('Query.events', 'FIELD_REMOVED'))).toBe('BREAKING')
  })
})
