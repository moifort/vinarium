import { describe, expect, mock, test } from 'bun:test'
import { createOfferLookup } from '~/domain/dashboard/infrastructure/merchant'
import type { RebuyWine } from '~/domain/dashboard/types'

const wine = {
  producer: 'Domaine Tempier',
  name: 'Bandol',
  cuvee: 'Lulu et Lucien',
  appellation: 'Bandol',
  vintage: 2023,
  color: 'red',
} as RebuyWine
const product = {
  name: 'Vin Rouge &#8211; Domaine Tempier &#8211; Bandol Rouge &#8211; Lulu &amp; Lucien &#8211; 2023 &#8211; 75cl',
  permalink: 'https://lacompagniedesbonnesbouteilles.fr/produit/bandol-2021/',
  type: 'simple',
  is_in_stock: true,
  is_purchasable: true,
  is_on_backorder: false,
  add_to_cart: { minimum: 1, multiple_of: 1 },
  prices: { currency_code: 'EUR', currency_minor_unit: 2, price: '4399' },
  attributes: Object.entries({
    pa_domaine: 'Domaine Tempier',
    pa_appellation: 'AOC Bandol',
    pa_couleur: 'Rouge',
    pa_bouteille: '75 cl',
  }).map(([taxonomy, name]) => ({ taxonomy, terms: [{ name }] })),
}

describe('merchant catalog', () => {
  test('uses the title vintage, one search per producer, and exact EUR cents for six hours', async () => {
    const search = mock(async (_estate: string) => [product])
    let now = 0
    const lookup = createOfferLookup(search, () => now)
    const [offer, other] = await Promise.all([lookup(wine), lookup({ ...wine, cuvee: undefined })])
    expect(offer).toMatchObject({ url: product.permalink, euroCents: 4399, checkedAt: new Date(0) })
    expect(other).toBeUndefined()
    expect(search.mock.calls).toEqual([['Domaine Tempier']])
    now = 6 * 60 * 60 * 1000 - 1
    expect(await lookup(wine)).toEqual(offer)
    now++
    expect((await lookup(wine))?.checkedAt).toEqual(new Date(now))
    expect(search).toHaveBeenCalledTimes(2)
  })
  test('rejects mismatched, ambiguous or incomplete wine identities', async () => {
    const lookup = createOfferLookup(async () => [product])
    for (const override of [
      { color: 'white' },
      { vintage: 2021 },
      { producer: 'Autre' },
      { appellation: 'Pauillac' },
      { cuvee: 'Tourtine' },
      { vintage: undefined },
      { color: undefined },
      { subtype: 'sparkling' },
    ]) {
      expect(await lookup({ ...wine, ...override } as RebuyWine)).toBeUndefined()
    }
    expect(await createOfferLookup(async () => [product, product])(wine)).toBeUndefined()
  })
  test('rejects unsafe URLs, unsupported pricing, mixed cases, other formats and preorders', async () => {
    for (const override of [
      { permalink: 'https://lacompagniedesbonnesbouteilles.fr.example.org/produit/bandol/' },
      { permalink: 'http://lacompagniedesbonnesbouteilles.fr/produit/bandol/' },
      { permalink: `${product.permalink}?redirect=https://example.com` },
      { prices: { ...product.prices, price: '0' } },
      { prices: { ...product.prices, currency_code: 'USD' } },
      { prices: { ...product.prices, currency_minor_unit: 0 } },
      { add_to_cart: { minimum: 6, multiple_of: 6 } },
      { name: product.name.replace('75cl', '150cl') },
      { attributes: product.attributes.slice(0, 3) },
      { is_in_stock: false },
      { is_purchasable: false },
      { is_on_backorder: true },
      { type: 'variable' },
    ]) {
      expect(
        await createOfferLookup(async () => [{ ...product, ...override }])(wine),
      ).toBeUndefined()
    }
  })
  test('fails closed, briefly caches failures and empty results, and retries', async () => {
    let now = 0
    const search = mock(async () => {
      if (now === 0) throw new Error('timeout')
      return now === 300000 ? [] : [product]
    })
    const lookup = createOfferLookup(search, () => now)
    for (now of [0, 1, 300000, 300001]) expect(await lookup(wine)).toBeUndefined()
    now = 600000
    expect((await lookup(wine))?.euroCents).toBe(4399)
    expect(search).toHaveBeenCalledTimes(3)
  })

  test('limits concurrent requests, coalesces in flight and evicts old producers', async () => {
    const search = mock(async (_estate: string) => [])
    const lookup = createOfferLookup(search)
    const byEstate = (index: number) =>
      lookup({ ...wine, producer: `Estate ${index}` } as RebuyWine)
    await Promise.all([byEstate(0), ...Array.from({ length: 10 }, (_, i) => byEstate(i))])
    expect(search).toHaveBeenCalledTimes(8)
    for (let i = 8; i <= 128; i++) await byEstate(i)
    await byEstate(0)
    expect(search).toHaveBeenCalledTimes(130)
  })

  test('recognizes typographic separators and apostrophes from the catalog', async () => {
    const name = product.name
      .replaceAll('&#8211;', '&ndash;')
      .replace('Lulu &amp; Lucien', 'L&#8217;Enclos')
    const lookup = createOfferLookup(async () => [{ ...product, name }])
    expect((await lookup({ ...wine, cuvee: 'L’Enclos' } as RebuyWine))?.euroCents).toBe(4399)
  })
})
