import { describe, expect, it } from 'bun:test'
import { pageSizeOf } from '~/domain/shared/graphql/pagination'

describe('pageSizeOf', () => {
  it('falls back to the default when the client asks nothing', () => {
    expect(pageSizeOf(undefined, { fallback: 15, ceiling: 100 })).toBe(15)
    expect(pageSizeOf(null, { fallback: 15, ceiling: 100 })).toBe(15)
  })

  it('keeps a size within bounds', () => {
    expect(pageSizeOf(40, { fallback: 15, ceiling: 100 })).toBe(40)
  })

  it('clamps an oversized or non-positive size instead of rejecting it', () => {
    expect(pageSizeOf(100_000, { fallback: 15, ceiling: 100 })).toBe(100)
    expect(pageSizeOf(0, { fallback: 15, ceiling: 100 })).toBe(1)
  })
})
