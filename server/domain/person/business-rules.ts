import type { Gift } from '~/domain/gift/types'
import type { KnownPerson, PersonPart } from '~/domain/person/types'
import type { Recommendation } from '~/domain/recommendation/types'
import { Count, PersonName } from '~/domain/shared/primitives'
import type { TastingNote } from '~/domain/tasting/types'

type Mention = { name: string | undefined; part: PersonPart }

const mentionsOf = (
  gifts: Gift[],
  recommendations: Recommendation[],
  tastings: TastingNote[],
): Mention[] => [
  ...gifts.flatMap(({ received, given }): Mention[] => [
    { name: received?.from, part: 'gave' },
    { name: given?.recipientName, part: 'received' },
  ]),
  ...recommendations.map(({ recommenderName }): Mention => ({
    name: recommenderName,
    part: 'recommended',
  })),
  ...tastings.flatMap(({ contacts = [] }) =>
    // The same name twice on one bottle is still one bottle.
    [...new Set(contacts.map((name) => name.trim()))].map((name): Mention => ({
      name,
      part: 'tasted',
    })),
  ),
]

const total = ({ gave, received, recommended, tasted }: KnownPerson) =>
  gave + received + recommended + tasted

// One entry per name as it was written, the most named first. Two spellings stay
// two people: nothing says they are the same one. A tasting contact is stored
// unchecked, so a blank or oversized one is left out rather than refused.
export const peopleNamedIn = (
  gifts: Gift[],
  recommendations: Recommendation[],
  tastings: TastingNote[],
): KnownPerson[] => {
  const people = new Map<string, KnownPerson>()
  for (const { name: written, part } of mentionsOf(gifts, recommendations, tastings)) {
    const name = written?.trim()
    if (!name || name.length > 200) continue
    const person = people.get(name) ?? {
      name: PersonName(name),
      gave: Count(0),
      received: Count(0),
      recommended: Count(0),
      tasted: Count(0),
    }
    people.set(name, { ...person, [part]: Count(person[part] + 1) })
  }
  return [...people.values()].sort(
    (a, b) => total(b) - total(a) || a.name.localeCompare(b.name, 'fr'),
  )
}
