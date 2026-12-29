import {
  BeverageName,
  Celsius,
  Classification,
  Cuvee,
  Producer,
} from '~/domain/beverage/primitives'
import { Year } from '~/domain/shared/primitives'
import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'
import { fillWineFacts, type WineFacts } from '~/system/migration/wine-facts'

// Facts looked up on public pages by the nightly data catch-up
// (docs/ops/data-catch-up.md). Built when the migration runs, never at boot.
const facts = (): WineFacts[] => [
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Saint Felicien Malbec'),
      producer: Producer('Saint Felicien'),
      cuvee: Cuvee('Saint Felicien Malbec'),
      vintage: Year(2025),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Nicasia Vineyards Red Blend'),
      producer: Producer('Nicasia Vineyards'),
      cuvee: Cuvee('Red Blend'),
      vintage: Year(2024),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Nicasia Vineyards Red Blend Malbec'),
      producer: Producer('Nicasia Vineyards'),
      cuvee: Cuvee('Red Blend'),
      vintage: Year(2024),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Pintia Toro 2016'),
      producer: Producer('Bodegas y Viñedos Pintia'),
      cuvee: Cuvee('Pintia'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: ['https://www.temposvegasicilia.com/f/en/wine/pintia-en-1668.pdf'],
    facts: {},
    wineFacts: { servingTemperature: Celsius(18) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Gran Enemigo 2016'),
      producer: Producer('Alejandro Vigil'),
      cuvee: Cuvee('Gran Enemigo'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Concha y Toro Gran Reserva Cabernet Sauvignon'),
      producer: Producer('Concha y Toro'),
      cuvee: Cuvee('Gran Reserva'),
      vintage: Year(2020),
      color: 'red',
    },
    sources: ['https://www.wipo.int/wipolex/es/text/489551'],
    facts: {},
    wineFacts: { classification: Classification('Denominación de Origen') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Gran Enemigo 2016'),
      producer: Producer('Alejandro Vigil & El Enemigo'),
      cuvee: Cuvee('Gran Enemigo'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Trapiche Vineyards Chardonnay'),
      producer: Producer('Trapiche'),
      cuvee: Cuvee('Vineyards'),
      vintage: Year(2026),
      color: 'white',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('La Linda Malbec 2025'),
      producer: Producer('Luigi Bosca Wines'),
      cuvee: Cuvee('La Linda Malbec'),
      vintage: Year(2025),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Alma Negra M Blend'),
      producer: Producer('Alma Negra'),
      cuvee: Cuvee('M Blend'),
      vintage: Year(2023),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Vega Sicilia Valbuena 5 2016'),
      producer: Producer('Vega Sicilia'),
      cuvee: Cuvee('Valbuena 5'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: ['https://www.temposvegasicilia.com/f/en/wine/valbuena-5-en-1670.pdf'],
    facts: {},
    wineFacts: { servingTemperature: Celsius(18) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Tapanappa Tiers Vineyard 1.5m Chardonnay'),
      producer: Producer('Tapanappa'),
      cuvee: Cuvee('Tiers Vineyard 1.5m'),
      vintage: Year(2022),
      color: 'white',
    },
    sources: [
      'https://www.wineaustralia.com/labelling/register-of-protected-gis-and-other-terms/australian-wine-geographical-indications',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Latitud 33° Malbec'),
      producer: Producer('Latitud 33°'),
      cuvee: Cuvee('Paralelo'),
      vintage: Year(2025),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName("Harkham Wines Aziza's Shiraz Preservative Free 2016"),
      producer: Producer('Harkham Wines'),
      cuvee: Cuvee("Aziza's Shiraz"),
      vintage: Year(2016),
      color: 'red',
    },
    sources: [
      'https://www.wineaustralia.com/labelling/register-of-protected-gis-and-other-terms/australian-wine-geographical-indications',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Cheval des Andes'),
      producer: Producer('Cheval des Andes'),
      cuvee: Cuvee('Cheval des Andes'),
      vintage: Year(2011),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Alma Negra'),
      producer: Producer('Alma Negra'),
      cuvee: Cuvee('Alma Negra M Blend'),
      vintage: Year(2019),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Excellence de Seignouret'),
      producer: Producer('Seignouret Frères'),
      cuvee: Cuvee('Excellence de Seignouret'),
      vintage: Year(2024),
      color: 'red',
    },
    sources: ['https://www.inao.gouv.fr/node/39364/printable/pdf'],
    facts: {},
    wineFacts: { classification: Classification('AOC') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Rutini Cabernet-Malbec 2020'),
      producer: Producer('Rutini Wines'),
      cuvee: Cuvee('Rutini Cabernet-Malbec'),
      vintage: Year(2020),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Torbreck Descendant Barossa Valley 2010'),
      producer: Producer('Torbreck Vintners'),
      cuvee: Cuvee('Descendant'),
      vintage: Year(2010),
      color: 'red',
    },
    sources: [
      'https://www.wineaustralia.com/labelling/register-of-protected-gis-and-other-terms/australian-wine-geographical-indications',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('G-11 Cabernet Sauvignon'),
      producer: Producer('Bodegas Los Frailes'),
      cuvee: Cuvee('G-11 Cabernet Sauvignon'),
      vintage: Year(2020),
      color: 'red',
    },
    sources: [
      'https://www.mapa.gob.es/es/alimentacion/temas/calidad-diferenciada/valencia_2023_04_03_tcm30-210545.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Denominación de Origen') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Seresin Leah Pinot Noir 2016'),
      producer: Producer('Seresin'),
      cuvee: Cuvee('Leah'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: ['https://www.iponz.govt.nz/get-ip/geographical-indications/register/marlborough'],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Anubis Reserve Malbec'),
      producer: Producer('Susana Balbo'),
      cuvee: Cuvee('Reserve'),
      vintage: Year(2025),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Oremus Tokaji Aszú 3 Puttonyos 2014'),
      producer: Producer('Oremus'),
      cuvee: Cuvee('Tokaji Aszú 3 Puttonyos'),
      vintage: Year(2014),
      color: 'white',
    },
    sources: ['https://www.temposvegasicilia.com/f/en/wine/oremus-aszu-3-en-1679.pdf'],
    facts: {},
    wineFacts: { servingTemperature: Celsius(10) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Château Le Puy Emilien'),
      producer: Producer('Château Le Puy'),
      cuvee: Cuvee('Emilien'),
      vintage: Year(2021),
      color: 'red',
    },
    sources: ['https://vincod.com/DR2G1E/get/tech-sheet/3731PY2VNB'],
    facts: {},
    wineFacts: { classification: Classification('Vin de France') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Vega-Sicilia Valbuena 5° 2016 Ribera del Duero'),
      producer: Producer('Bodegas Vega-Sicilia'),
      cuvee: Cuvee('Valbuena 5°'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: ['https://www.temposvegasicilia.com/f/en/wine/valbuena-5-en-1670.pdf'],
    facts: {},
    wineFacts: { servingTemperature: Celsius(18) },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Catena Cabernet Sauvignon'),
      producer: Producer('Bodega y Viñedos Catena'),
      vintage: Year(2020),
      color: 'red',
    },
    sources: [
      'https://www.argentina.gob.ar/sites/default/files/i.g._y_d.o.c._de_la_republica_argentina18_de_abril_2024.pdf',
    ],
    facts: {},
    wineFacts: { classification: Classification('Indication Géographique') },
  },
  {
    wine: {
      beverageType: 'wine',
      name: BeverageName('Macán Clásico Rioja 2016'),
      producer: Producer('Bodegas Benjamin de Rothschild & Vega Sicilia S.A.'),
      cuvee: Cuvee('Macán Clásico'),
      vintage: Year(2016),
      color: 'red',
    },
    sources: ['https://www.temposvegasicilia.com/f/en/wine/macan-clasico-en-1657.pdf'],
    facts: {},
    wineFacts: { servingTemperature: Celsius(18) },
  },
]

export const migration0015: Migration = {
  version: MigrationVersion(15),
  name: MigrationName('wine-facts'),
  migrate: ({ db }) => fillWineFacts(db, facts()),
}
