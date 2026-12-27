import { beforeEach, describe, expect, mock, test } from 'bun:test'
import type { RebuyWine } from '~/domain/dashboard/types'
import { fakeDb, resetFakeFirestore } from '~/test/fake-firestore'

mock.module('~/system/firebase', () => ({ db: fakeDb }))

const { createOfferLookup } = await import('~/domain/dashboard/infrastructure/merchant')
const { findMerchantCatalog, saveMerchantCatalog } =
  await import('~/domain/dashboard/infrastructure/repository')

const wine = {
  id: '11111111-1111-4111-8111-111111111111',
  producer: 'Domaine Tempier',
  name: 'Bandol',
  cuvee: 'Lulu et Lucien',
  appellation: 'Bandol',
  vintage: 2023,
  color: 'red',
} as RebuyWine

const product = {
  name: 'Vin Rouge &#8211; Domaine Tempier &#8211; Bandol Rouge &#8211; Lulu &amp; Lucien &#8211; 2023 &#8211; 75cl',
  permalink: 'https://lacompagniedesbonnesbouteilles.fr/produit/bandol-2023/',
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

const store = { find: findMerchantCatalog, save: saveMerchantCatalog }

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

describe('merchant catalog persistent Firestore cache', () => {
  test('serves stocked producers across cold instances with 1 docRead and 0 external calls for 6 hours', async () => {
    let now = Date.UTC(2026, 11, 26, 12, 0, 0)
    const search = mock(async (_estate: string) => [product])

    // First instance populates L2 Firestore cache.
    const cold1 = createOfferLookup(search, () => now, { store, emptyTtlMs: 6 * 60 * 60_000 })
    const first = await cold1(wine)
    expect(first).toMatchObject({ euroCents: 4399, url: product.permalink })
    expect(search).toHaveBeenCalledTimes(1)

    // Verify stored document carries only public catalog fields (no wine/user IDs).
    const stored = fake.snapshot('merchant-catalogs').get('domaine-tempier') as
      Record<string, unknown> | undefined
    expect(stored).toBeDefined()
    expect(JSON.stringify(stored)).not.toContain(wine.id)

    // Second cold instance (scale-to-zero) reads from Firestore: 1 docRead, 0 queries, 0 external calls.
    now += 2 * 60 * 60_000
    const before = { docReads: fake.docReads, queryReads: fake.queryReads }
    const cold2 = createOfferLookup(search, () => now, { store, emptyTtlMs: 6 * 60 * 60_000 })
    const second = await cold2(wine)
    expect(second).toEqual(first)
    expect(search).toHaveBeenCalledTimes(1)
    expect(fake.docReads - before.docReads).toBe(1)
    expect(fake.queryReads - before.queryReads).toBe(0)

    // Past 6 hours, a cold instance refreshes from the merchant.
    now += 4 * 60 * 60_000 + 1
    const cold3 = createOfferLookup(search, () => now, { store, emptyTtlMs: 6 * 60 * 60_000 })
    const refreshed = await cold3(wine)
    expect(refreshed?.checkedAt).toEqual(new Date(now))
    expect(search).toHaveBeenCalledTimes(2)
  })

  test('persists valid empty answers across cold instances, but never persists transient errors', async () => {
    let now = Date.UTC(2026, 11, 26, 12, 0, 0)
    let fail = true
    const search = mock(async () => {
      if (fail) throw new Error('timeout')
      return []
    })

    // Transient error is NOT persisted to Firestore.
    const cold1 = createOfferLookup(search, () => now, { store, emptyTtlMs: 6 * 60 * 60_000 })
    expect(await cold1(wine)).toBeUndefined()
    expect(fake.snapshot('merchant-catalogs').size).toBe(0)

    // Valid empty catalog IS persisted so a subsequent cold instance skips the external call.
    fail = false
    const cold2 = createOfferLookup(search, () => now, { store, emptyTtlMs: 6 * 60 * 60_000 })
    expect(await cold2(wine)).toBeUndefined()
    expect(search).toHaveBeenCalledTimes(2)
    expect(fake.snapshot('merchant-catalogs').has('domaine-tempier')).toBe(true)

    now += 60 * 60_000
    const cold3 = createOfferLookup(search, () => now, { store, emptyTtlMs: 6 * 60 * 60_000 })
    expect(await cold3(wine)).toBeUndefined()
    expect(search).toHaveBeenCalledTimes(2)
  })
})
