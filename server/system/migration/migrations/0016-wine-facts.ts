import { BeverageName, Celsius, Producer } from '~/domain/beverage/primitives'
import { Percentage, Year } from '~/domain/shared/primitives'
import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'
import { fillWineFacts, type WineFacts } from '~/system/migration/wine-facts'

// Facts looked up on public pages by the nightly data catch-up
// (docs/ops/data-catch-up.md). Built when the migration runs, never at boot.
const facts = (): WineFacts[] => [
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Château Filhot'),
      producer: Producer('Château Filhot'),
      vintage: Year(2020),
      color: 'white',
    },
    sources: ['https://filhot.com/conseils-degustation/'],
    facts: {},
    wineFacts: { servingTemperature: Celsius(10) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Maury Blanc'),
      producer: Producer('Les Vignerons de Maury'),
      vintage: Year(2025),
      color: 'white',
    },
    sources: ['https://www.vigneronsdemaury.com/boutique/maury-blanc/'],
    facts: { alcoholContent: Percentage(15.5) },
  },
]

export const migration0016: Migration = {
  version: MigrationVersion(16),
  name: MigrationName('wine-facts'),
  migrate: ({ db }) => fillWineFacts(db, facts()),
}
