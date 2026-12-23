import type { Brand } from 'ts-brand'
import type {
  BeverageId,
  BeverageName,
  BeverageSubtype,
  BeverageType,
  LabelFamily,
  LabelTraits,
  Producer,
  WineColor,
} from '~/domain/beverage/types'
import type { CellarCol, CellarId, CellarName, CellarRow } from '~/domain/cellar/types'
import type { Eur, PersonName, UserId, Year } from '~/domain/shared/types'

// The storage id of a journal entry, handed to the client as a page cursor.
export type JournalEntryId = Brand<string, 'JournalEntryId'>

// A cellar as it was called on the day of the movement. An unnamed primary
// cellar still has an ID. Older grid entries only recorded a row and column.
type RecordedCellar = { id: CellarId; name?: CellarName }

type JournalMovement = {
  userId: UserId
  beverageId: BeverageId
  row: CellarRow
  col: CellarCol
  date: Date
  openCellar?: RecordedCellar
  gridCellar?: RecordedCellar
}

export type JournalEntryIn = JournalMovement & { type: 'in' }
export type JournalEntryOut = JournalMovement & { type: 'out' }
export type JournalEntry = JournalEntryIn | JournalEntryOut

// Who moved the bottle, as seen by the viewer: their own events carry no name
// (the UI omits the badge), a housemate's event carries theirs.
export type JournalEventActor = {
  userId: UserId
  displayName?: PersonName
  isMine: boolean
}

// `scan` is never stored: the dashboard's recent activity adds it for a wine the
// viewer scanned without placing a bottle, so it shows next to the moves.
export type JournalEventView = {
  type: 'in' | 'out' | 'scan'
  date: Date
  beverageId: BeverageId
  beverageName: BeverageName
  beverageProducer?: Producer
  wineBeverageType: BeverageType
  wineSubtype?: BeverageSubtype
  wineColor?: WineColor
  wineVintage?: Year
  wineLabelFamily: LabelFamily
  wineLabelTraits?: LabelTraits
  // What one bottle cost, when it was bought.
  winePrice?: Eur
  position: string
  // False for a scan and for a bottle of an open cellar, whose `position` is not shown.
  hasSlot: boolean
  cellarId?: CellarId
  cellarName?: CellarName
  actor: JournalEventActor
}
