import { beforeEach, describe, expect, mock, test } from 'bun:test'
import { graphql } from 'graphql'
import type { UserId } from '~/domain/shared/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { schema } = await import('~/domain/shared/graphql/schema')
const { beverageSatelliteLoaders } = await import('~/domain/shared/graphql/loaders')

const userId = 'user-1' as UserId
const wineId = '00000000-0000-4000-8000-000000000001'
const bottleNoteId = `${userId}~${wineId}`
const bottleNote = () => fake.snapshot('comments').get(bottleNoteId)

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
  fake.seed('beverages', wineId, {
    id: wineId,
    userId,
    name: 'Margaux',
    beverageType: 'wine',
    producer: 'Château Margaux',
    region: 'Bordeaux',
    purchase: { price: 350, date: new Date('2026-01-05') },
    wine: { color: 'red', vintage: 2015, appellation: 'Margaux' },
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
  })
  // The owner's note, as the comment it became in the bottle's thread.
  fake.seed('comments', bottleNoteId, {
    id: bottleNoteId,
    beverageId: wineId,
    userId,
    text: 'À boire sur un gibier',
    createdAt: new Date('2026-01-01'),
    updatedAt: new Date('2026-01-01'),
  })
})

const execute = (source: string) =>
  graphql({
    schema,
    source,
    contextValue: { userId, event: undefined as never, loaders: beverageSatelliteLoaders(userId) },
  })

const stored = () => fake.snapshot('beverages').get(wineId)

describe('updateBeverage', () => {
  test('erases the fields sent as an explicit null', async () => {
    const result = await execute(`
      mutation {
        updateBeverage(id: "${wineId}", input: { notes: null, purchasePrice: null }) { id }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(bottleNote()).toBeUndefined()
    expect(stored()?.purchase).toEqual({ date: new Date('2026-01-05') })
  })

  // The difference the erasure rests on: a field the client leaves out is a field
  // it says nothing about, and must survive the update untouched.
  test('leaves an omitted field alone', async () => {
    const result = await execute(`
      mutation {
        updateBeverage(id: "${wineId}", input: { region: "Médoc" }) { id }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(stored()?.region).toBe('Médoc')
    expect(bottleNote()?.text).toBe('À boire sur un gibier')
    expect(stored()?.producer).toBe('Château Margaux')
  })

  test('refuses to erase the colour of a wine', async () => {
    const result = await execute(`
      mutation {
        updateBeverage(id: "${wineId}", input: { color: null }) { id }
      }
    `)

    expect(result.errors?.[0]?.extensions?.code).toBe('BAD_USER_INPUT')
    expect((stored()?.wine as { color?: string } | undefined)?.color).toBe('red')
  })
})

describe('addBeverage', () => {
  test('saves the bottle, its tasting note and its recommendation in one batch', async () => {
    const result = await execute(`
      mutation {
        addBeverage(input: {
          name: "Pommard"
          color: RED
          tasting: { rating: 4, favorite: true }
          recommendation: { recommenderName: "Léa" }
        }) { id consumption { rating favorite } recommendation { recommenderName } }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(result.data?.addBeverage).toMatchObject({
      consumption: { rating: 4, favorite: true },
      recommendation: { recommenderName: 'Léa' },
    })
    expect(fake.batches).toHaveLength(1)
    expect(fake.directWrites.filter(({ type }) => type === 'set')).toHaveLength(0)
  })

  test('writes nothing when the bottle is refused', async () => {
    const result = await execute(`
      mutation {
        addBeverage(input: { name: "Sans couleur", tasting: { rating: 4 } }) { id }
      }
    `)

    expect(result.errors?.[0]?.extensions?.code).toBe('BAD_USER_INPUT')
    expect(fake.snapshot('tasting').size).toBe(0)
  })
})

describe('addCase', () => {
  const addCase = (bottles: number, color = 'color: RED') =>
    execute(`
      mutation {
        addCase(bottles: ${bottles}, input: {
          name: "Talbot"
          ${color}
          giftedBy: "Marc"
          tasting: { rating: 4 }
          recommendation: { recommenderName: "Léa" }
        }) { id name }
      }
    `)

  test('writes one beverage per bottle, and what was said of the wine once', async () => {
    const result = await addCase(6)

    expect(result.errors).toBeUndefined()
    const added = result.data?.addCase as { id: string; name: string }[]
    expect(new Set(added.map(({ id }) => id)).size).toBe(6)
    // The margaux seeded above, and the case.
    expect(fake.snapshot('beverages').size).toBe(7)
    for (const collection of ['tasting', 'gift', 'recommendation'])
      expect([collection, fake.snapshot(collection).size]).toEqual([collection, 1])
  })

  test('writes the whole case in one batch, so a failure never leaves part of it', async () => {
    await addCase(6)

    expect(fake.directWrites).toEqual([])
    expect(fake.batches.filter(({ commits }) => commits > 0)).toHaveLength(1)
  })

  test.each([0, 61])('refuses a case of %d bottles', async (bottles) => {
    expect((await addCase(bottles)).errors?.[0]?.extensions?.code).toBe('BAD_USER_INPUT')
    expect(fake.snapshot('beverages').size).toBe(1)
  })

  test('writes nothing when the wine is refused', async () => {
    expect((await addCase(6, '')).errors?.[0]?.extensions?.code).toBe('BAD_USER_INPUT')
    expect(fake.snapshot('beverages').size).toBe(1)
  })
})

describe('saveBeverageSheet', () => {
  const tastingDoc = () => fake.snapshot('tasting').get(`${userId}~${wineId}`)

  test('writes the beverage and its satellites in one go', async () => {
    fake.seed('tasting', `${userId}~${wineId}`, { userId, beverageId: wineId, favorite: true })

    const result = await execute(`
      mutation {
        saveBeverageSheet(id: "${wineId}", input: {
          beverage: { region: "Médoc", notes: null }
          tasting: { rating: 5, tastingNotes: "Superbe" }
          recommendation: { recommenderName: "Marie" }
        }) { id }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(stored()?.region).toBe('Médoc')
    expect(tastingDoc()?.rating).toBe(5)
    // Both notes are the owner's one comment: the tasting note, written last, wins.
    expect(bottleNote()?.text).toBe('Superbe')
    // The merge still protects what the sheet did not carry.
    expect(tastingDoc()?.favorite).toBe(true)
    expect(fake.snapshot('recommendation').get(`${userId}~${wineId}`)?.recommenderName).toBe(
      'Marie',
    )
  })

  test('erases the score when the tasting sends a null rating', async () => {
    fake.seed('tasting', `${userId}~${wineId}`, {
      userId,
      beverageId: wineId,
      rating: 4,
      favorite: true,
    })

    const result = await execute(`
      mutation {
        saveBeverageSheet(id: "${wineId}", input: { tasting: { rating: null } }) { id }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(tastingDoc()).not.toHaveProperty('rating')
    expect(tastingDoc()?.favorite).toBe(true)
  })

  test('keeps the score when the tasting leaves the rating out', async () => {
    fake.seed('tasting', `${userId}~${wineId}`, { userId, beverageId: wineId, rating: 4 })

    await execute(`
      mutation {
        saveBeverageSheet(id: "${wineId}", input: { tasting: { tastingNotes: "Fruité" } }) { id }
      }
    `)

    expect(tastingDoc()?.rating).toBe(4)
  })

  test('takes the giver away on a null name, and only then', async () => {
    const giver = () => fake.snapshot('gift').get(`${userId}~${wineId}`)?.received
    const received = { from: 'Marie' }
    fake.seed('gift', `${userId}~${wineId}`, { userId, beverageId: wineId, received })
    const save = (beverage: string) =>
      execute(
        `mutation { saveBeverageSheet(id: "${wineId}", input: { beverage: ${beverage} }) { id } }`,
      )

    expect((await save('{ region: "Médoc" }')).errors).toBeUndefined()
    expect(giver()).toEqual(received)
    expect((await save('{ giftedBy: null }')).errors).toBeUndefined()
    expect(giver()).toBeUndefined()
  })

  test('leaves untouched parts alone rather than creating them', async () => {
    await execute(`
      mutation {
        saveBeverageSheet(id: "${wineId}", input: { beverage: { region: "Médoc" } }) { id }
      }
    `)

    expect(tastingDoc()).toBeUndefined()
    expect(fake.snapshot('recommendation').get(`${userId}~${wineId}`)).toBeUndefined()
  })

  // The point of the single mutation: a refused beverage must not leave a tasting
  // note behind, the way four separate calls did.
  test('writes nothing at all when one part is refused', async () => {
    const result = await execute(`
      mutation {
        saveBeverageSheet(id: "${wineId}", input: {
          beverage: { color: null }
          tasting: { rating: 5 }
        }) { id }
      }
    `)

    expect(result.errors?.[0]?.extensions?.code).toBe('BAD_USER_INPUT')
    expect(tastingDoc()).toBeUndefined()
    expect((stored()?.wine as { color?: string } | undefined)?.color).toBe('red')
  })

  describe('without the bottle part', () => {
    const housemateWine = '00000000-0000-4000-8000-000000000002'
    const member = (id: string, role: 'owner' | 'member') => ({
      userId: id,
      householdId: 'h1',
      displayName: id,
      role,
      joinedAt: new Date('2026-01-01'),
    })
    const seedHousemateWine = (owner: string) =>
      fake.seed('beverages', housemateWine, {
        id: housemateWine,
        userId: owner,
        name: 'Chez Marie',
        beverageType: 'wine',
        wine: { color: 'white' },
        createdAt: new Date('2026-01-01'),
        updatedAt: new Date('2026-01-01'),
      })
    const heart = () =>
      execute(`
        mutation {
          saveBeverageSheet(id: "${housemateWine}", input: { tasting: { favorite: true } }) {
            id
            consumption { favorite }
          }
        }
      `)

    test('saves the viewer’s own note on a housemate’s wine and returns it', async () => {
      fake.seed('household-members', userId, member(userId, 'owner'))
      fake.seed('household-members', 'marie', member('marie', 'member'))
      seedHousemateWine('marie')

      const result = await heart()

      expect(result.errors).toBeUndefined()
      expect(result.data?.saveBeverageSheet).toEqual({
        id: housemateWine,
        consumption: { favorite: true },
      })
      expect(fake.snapshot('tasting').get(`${userId}~${housemateWine}`)?.favorite).toBe(true)
      // The housemate's bottle itself is left as it was.
      expect(fake.snapshot('beverages').get(housemateWine)?.name).toBe('Chez Marie')
    })

    test('refuses a stranger’s wine and writes nothing', async () => {
      seedHousemateWine('stranger')

      const result = await heart()

      expect(result.errors?.[0]?.extensions?.code).toBe('NOT_FOUND')
      expect(fake.snapshot('tasting').get(`${userId}~${housemateWine}`)).toBeUndefined()
    })
  })

  test('refuses a gift correction on a bottle never given away', async () => {
    const result = await execute(`
      mutation {
        saveBeverageSheet(id: "${wineId}", input: {
          beverage: { region: "Médoc" }
          gift: { recipientName: "Paul" }
        }) { id }
      }
    `)

    expect(result.errors?.[0]?.extensions?.code).toBe('NOT_FOUND')
    expect(stored()?.region).toBe('Bordeaux')
  })
})

// The cuvee is the wine's own name for this bottling, told apart from the estate
// that makes it. Both travel on the same sheet, so both have to survive the round
// trip and be erasable on their own.
describe('the cuvee of a wine', () => {
  const wineOf = () => stored()?.wine as { cuvee?: string; appellation?: string } | undefined

  test('is stored alongside the producer and read back with it', async () => {
    const written = await execute(`
      mutation {
        updateBeverage(id: "${wineId}", input: {
          producer: "Domaine Leflaive", cuvee: "Les Pucelles"
        }) { id }
      }
    `)

    expect(written.errors).toBeUndefined()
    expect(stored()?.producer).toBe('Domaine Leflaive')
    expect(wineOf()?.cuvee).toBe('Les Pucelles')

    const read = await execute(`
      query { beverage(id: "${wineId}") { producer details { ... on WineDetails { cuvee } } } }
    `)

    expect(read.data?.beverage).toMatchObject({
      producer: 'Domaine Leflaive',
      details: { cuvee: 'Les Pucelles' },
    })
  })

  test('is erased on its own, leaving the appellation in place', async () => {
    await execute(`
      mutation { updateBeverage(id: "${wineId}", input: { cuvee: "Les Pucelles" }) { id } }
    `)

    const result = await execute(`
      mutation { updateBeverage(id: "${wineId}", input: { cuvee: null }) { id } }
    `)

    expect(result.errors).toBeUndefined()
    expect(wineOf()).not.toHaveProperty('cuvee')
    expect(wineOf()?.appellation).toBe('Margaux')
  })
})

// The scan reads what the label looks like and the app passes it on as it came:
// it is kept on the wine, so the home screen draws the bottle with its closest
// label, and is read back in lower case whatever case the scan answered in.
describe('the label traits of a scanned wine', () => {
  const traits = `{
    paper: "#18181A", ink: "#d4b25c", metallic: true, typeface: DIDONE, capitals: true,
    frame: true, band: false, emblem: NONE, shape: PORTRAIT
    bottleShape: BORDEAUX, glassColor: "#111A14", closure: WAX, closureColor: "#BA2A20", ribbed: false
  }`

  test('stores the drawn bottle proportions and independent printing details', async () => {
    const result = await execute(`
      mutation {
        addBeverage(input: { name: "Pils", beverageType: BEER, labelTraits: {
          paper: "#ffffff", ink: "#154612", metallic: false, typeface: SCRIPT, capitals: false,
          frame: false, band: false, emblem: CREST, shape: OVAL, bottleShape: SWINGTOP, closure: SWING,
          neckWidth: 12, bodyWidth: 31, shoulderStart: 39, shoulderEnd: 55, capsuleHeight: 6,
          labelTop: 24, labelWidth: 97, labelHeight: 16, embossed: true, neckLabel: true, directPrint: false,
          cut: CRENELLATED, bandColor: "#1D2325", bandPlace: BOTTOM, titleSlant: 22, titleMetallic: true
        } }) {
          labelTraits { bottleShape closure neckWidth bodyWidth shoulderStart shoulderEnd capsuleHeight
            labelTop labelWidth labelHeight embossed neckLabel directPrint unreadableLabel
            cut bandColor bandPlace titleSlant titleMetallic }
        }
      }
    `)
    expect(result.errors).toBeUndefined()
    expect(result.data?.addBeverage).toEqual({
      labelTraits: {
        bottleShape: 'SWINGTOP',
        closure: 'SWING',
        neckWidth: 12,
        bodyWidth: 31,
        shoulderStart: 39,
        shoulderEnd: 55,
        capsuleHeight: 6,
        labelTop: 24,
        labelWidth: 97,
        labelHeight: 16,
        embossed: true,
        neckLabel: true,
        directPrint: false,
        unreadableLabel: null,
        cut: 'CRENELLATED',
        bandColor: '#1d2325',
        bandPlace: 'BOTTOM',
        titleSlant: 22,
        titleMetallic: true,
      },
    })
  })

  test('are stored with the wine and read back', async () => {
    const result = await execute(`
      mutation {
        addBeverage(input: { name: "Château Varenne", color: RED, labelTraits: ${traits} }) {
          labelTraits { paper ink accent metallic typeface capitals frame band emblem shape
            bottleShape glassColor liquidColor closure closureColor ribbed neckBandColor thickBase }
        }
      }
    `)

    expect(result.errors).toBeUndefined()
    expect(result.data?.addBeverage).toEqual({
      labelTraits: {
        paper: '#18181a',
        ink: '#d4b25c',
        accent: null,
        metallic: true,
        typeface: 'DIDONE',
        capitals: true,
        frame: true,
        band: false,
        emblem: 'NONE',
        shape: 'PORTRAIT',
        bottleShape: 'BORDEAUX',
        glassColor: '#111a14',
        liquidColor: null,
        closure: 'WAX',
        closureColor: '#ba2a20',
        ribbed: false,
        neckBandColor: null,
        thickBase: null,
      },
    })
  })

  test('refuse a colour that is not six hexadecimal digits', async () => {
    const result = await execute(`
      mutation {
        addBeverage(input: {
          name: "Château Varenne", color: RED,
          labelTraits: { paper: "black", ink: "#d4b25c", metallic: true, typeface: DIDONE,
            capitals: true, frame: true, band: false, emblem: NONE, shape: PORTRAIT }
        }) { id }
      }
    `)

    expect(result.errors?.[0]?.extensions?.code).toBe('BAD_USER_INPUT')
  })

  test('stay absent on a wine added by hand', async () => {
    const result = await execute(`
      mutation { addBeverage(input: { name: "Sans scan", color: WHITE }) { labelTraits { paper } } }
    `)

    expect(result.data?.addBeverage).toEqual({ labelTraits: null })
  })
})
