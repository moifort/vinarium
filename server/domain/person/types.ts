import type { Count, PersonName } from '~/domain/shared/types'

/** Someone the user already named on a bottle, with how many bottles name them in
 *  each part they can play. Never stored: read from the gifts, the
 *  recommendations and the tastings that carry the name. */
export type KnownPerson = {
  name: PersonName
  /** Bottles they gave to the user. */
  gave: Count
  /** Bottles the user gave to them. */
  received: Count
  /** Bottles they recommended. */
  recommended: Count
  /** Bottles tasted with them. */
  tasted: Count
}

export type PersonPart = Exclude<keyof KnownPerson, 'name'>
