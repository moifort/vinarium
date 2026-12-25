import { describe, expect, test } from 'bun:test'
import type { BeverageId } from '~/domain/beverage/types'
import type { Gift } from '~/domain/gift/types'
import { peopleNamedIn } from '~/domain/person/business-rules'
import type { Recommendation } from '~/domain/recommendation/types'
import type { PersonName, UserId } from '~/domain/shared/types'
import type { TastingNote } from '~/domain/tasting/types'

const userId = 'u1' as UserId
const beverageId = 'b1' as BeverageId
const person = (name: string) => name as PersonName

const from = (name: string): Gift => ({ userId, beverageId, received: { from: person(name) } })
const to = (name?: string): Gift => ({
  userId,
  beverageId,
  given: { date: new Date('2026-12-25'), recipientName: name ? person(name) : undefined },
})
const advice = (name?: string): Recommendation => ({
  userId,
  beverageId,
  recommenderName: name ? person(name) : undefined,
})
const shared = (...contacts: string[]): TastingNote => ({ userId, beverageId, contacts })

describe('peopleNamedIn', () => {
  test('counts the bottles of each part a person played', () => {
    const people = peopleNamedIn(
      [from('Marie Dupont'), from('Marie Dupont'), to('Paul Durand')],
      [advice('Marie Dupont')],
      [shared('Paul Durand', 'Marie Dupont')],
    )
    expect(people as unknown[]).toEqual([
      { name: 'Marie Dupont', gave: 2, received: 0, recommended: 1, tasted: 1 },
      { name: 'Paul Durand', gave: 0, received: 1, recommended: 0, tasted: 1 },
    ])
  })

  test('lists the most named first, then by name whatever the accents', () => {
    const names = peopleNamedIn([from('Zoé'), from('Émile'), from('Eva'), to('Zoé')], [], []).map(
      ({ name }) => name as string,
    )
    expect(names).toEqual(['Zoé', 'Émile', 'Eva'])
  })

  test('reads one bottle once and joins a name written with stray spaces', () => {
    const people = peopleNamedIn([], [], [shared('Léa', 'Léa', ' Léa'), shared(' Léa ')])
    expect(people as unknown[]).toEqual([
      { name: 'Léa', gave: 0, received: 0, recommended: 0, tasted: 2 },
    ])
  })

  test('leaves out what names nobody', () => {
    expect(
      peopleNamedIn(
        [to(), { userId, beverageId }],
        [advice()],
        [shared(), shared('  ', 'x'.repeat(201)), { userId, beverageId }],
      ),
    ).toEqual([])
  })
})
