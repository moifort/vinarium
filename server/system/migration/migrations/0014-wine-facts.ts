import {
  BeverageName,
  Celsius,
  Classification,
  Cuvee,
  GrapeVariety,
  Producer,
} from '~/domain/beverage/primitives'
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
      name: BeverageName('Château La Tour Blanche'),
      producer: Producer('Château La Tour Blanche'),
      vintage: Year(2022),
      color: 'white',
    },
    sources: [
      'https://www.tour-blanche.com/wp-content/uploads/2026/04/FT-CHATEAU-LA-TOUR-BLANCHE-2022.pdf',
    ],
    facts: { alcoholContent: Percentage(14) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('PINTIA'),
      producer: Producer('Bodegas Pintia (Tempos Vega Sicilia)'),
      vintage: Year(2018),
      color: 'red',
    },
    sources: ['https://www.temposvegasicilia.com/f/es/vino/pintia-es-1695.pdf'],
    facts: { alcoholContent: Percentage(15) },
    wineFacts: { servingTemperature: Celsius(18) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Conde de San Cristóbal Pago Valdestremero'),
      producer: Producer('Conde de San Cristóbal'),
      cuvee: Cuvee('Pago Valdestremero'),
      vintage: Year(2023),
      color: 'red',
    },
    sources: [
      'https://www.vinetur.com/es/20261027109798/amos-lanza-en-madrid-un-menu-de-maridaje-por-la-llegada-de-pago-valdestremero.html',
    ],
    facts: { alcoholContent: Percentage(14.5) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Colheita Single Harvest Tawny Port 2005'),
      producer: Producer('Quinta do Noval'),
      vintage: Year(2005),
      color: 'white',
    },
    sources: [
      'https://www.decanter.com/wine-reviews/portugal/cima-corgo/quinta-do-noval-colheita-port-cima-corgo-2005-42729',
    ],
    facts: { alcoholContent: Percentage(21) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Espérandieu'),
      producer: Producer('Domaine Cailhol Gautran'),
      vintage: Year(2024),
      color: 'white',
    },
    sources: [
      'https://www.decanter.com/wine-reviews/france/languedoc-roussillon/domaine-cailhol-gautran-esperandieu-minervois-2024-105999/',
    ],
    facts: { alcoholContent: Percentage(12.5) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Château Jean Faure'),
      producer: Producer('Château Jean Faure'),
      vintage: Year(2019),
      color: 'red',
    },
    sources: [
      'https://www.falstaff.com/en/wines/chateau-jean-faure-2019-chateau-jean-faure',
      'https://www.viniou.co.uk/wines/countries/france/90_bordeaux/177_saint-emilion/258937_jean-faure-2019',
    ],
    facts: { alcoholContent: Percentage(13.5) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Château Branda'),
      producer: Producer('Château Branda'),
      vintage: Year(2019),
      color: 'red',
    },
    sources: ['https://vins-saint-emilion.com/fr/chateau-pdf/3188'],
    facts: {},
    wineFacts: {
      grapeVarieties: [
        GrapeVariety('Merlot'),
        GrapeVariety('Cabernet Franc'),
        GrapeVariety('Cabernet Sauvignon'),
      ],
    },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Croix des Augustins Montagne Saint-Émilion Grande Cuvée 2016'),
      producer: Producer('Croix des Augustins'),
      cuvee: Cuvee('Grande Cuvée'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: ['https://www.inao.gouv.fr/node/5372/printable/pdf'],
    facts: {},
    wineFacts: { classification: Classification('AOC') },
  },
]

export const migration0014: Migration = {
  version: MigrationVersion(14),
  name: MigrationName('wine-facts'),
  migrate: ({ db }) => fillWineFacts(db, facts()),
}
