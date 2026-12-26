import { z } from 'zod'
import * as repository from '~/domain/dashboard/infrastructure/repository'
import type {
  MerchantCatalogListing,
  MerchantCatalogRecord,
  RebuyOffer,
  RebuyWine,
} from '~/domain/dashboard/types'
import { withoutAccents } from '~/utils/slug'

const origin = 'https://lacompagniedesbonnesbouteilles.fr'
const merchant = 'La Compagnie des Bonnes Bouteilles'
const HIT_TTL_MS = 6 * 60 * 60_000
const RETRY_TTL_MS = 5 * 60_000

// Require a single, actually purchasable bottle and a price in EUR cents.
// Variable products, preorders and case pricing are intentionally left to web search.
const product = z.object({
  name: z.string(),
  permalink: z.url(),
  type: z.literal('simple'),
  is_in_stock: z.literal(true),
  is_purchasable: z.literal(true),
  is_on_backorder: z.literal(false),
  add_to_cart: z.object({ minimum: z.literal(1), multiple_of: z.literal(1) }),
  prices: z.object({
    currency_code: z.literal('EUR'),
    currency_minor_unit: z.literal(2),
    price: z
      .string()
      .regex(/^[1-9]\d{0,8}$/)
      .transform(Number),
  }),
  attributes: z.array(
    z.object({
      taxonomy: z.string(),
      terms: z.array(z.object({ name: z.string() })),
    }),
  ),
})

const normalize = (text: string) =>
  withoutAccents(text)
    .toLowerCase()
    .replace(/&(?:rsquo|lsquo|apos|#0*(?:39|8216|8217)|#x(?:27|2018|2019));/g, ' ')
    .replace(/&(?:amp|#0*38|#x26);/g, ' et ')
    .replace(/&/g, ' et ')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim()

const appellation = (name: string) => normalize(name).replace(/^(aoc|aop|igp) /, '')

const listing = (raw: unknown): MerchantCatalogListing | undefined => {
  const result = product.safeParse(raw)
  if (!result.success) return
  const p = result.data
  // The permalink can refer to an older vintage. Match the current title instead.
  if (
    !p.permalink.startsWith(`${origin}/produit/`) ||
    !/^\/produit\/[a-z0-9-]+\/$/.test(p.permalink.slice(origin.length))
  )
    return
  const attribute = (key: string) => {
    const terms = p.attributes.find((a) => a.taxonomy === key)?.terms
    return terms?.length === 1 ? terms[0]?.name : undefined
  }
  const estate = attribute('pa_domaine')
  if (!estate || normalize(attribute('pa_bouteille') ?? '') !== '75 cl') return
  const parts = p.name.split(/\s+(?:&(?:#821[12]|#x201[34]|[nm]dash);|[–—-])\s+/i).map(normalize)
  if (parts.pop() !== '75cl' || parts.length < 4) return
  const vintage = parts.pop()
  const kind = parts.shift()
  if (parts.shift() !== normalize(estate) || !vintage || !/^\d{4}$/.test(vintage)) return
  const shade = normalize(attribute('pa_couleur') ?? '').split(' ')[0]
  if (!shade || kind !== `vin ${shade}`) return
  const region = appellation(attribute('pa_appellation') ?? '')
  // A named cuvée after an appellation is significant. A general "Bandol"
  // must never match "Bandol Rouge – Migoua", even if the price looks good.
  if (parts.length === 2 && (parts[0] === region || parts[0] === `${region} ${shade}`))
    parts.shift()
  if (parts.length !== 1 || !parts[0]) return
  return {
    producer: normalize(estate),
    vintage,
    color: shade,
    region,
    cuvee: parts[0],
    euroCents: p.prices.price,
    url: p.permalink,
  }
}

type Catalog = {
  products: MerchantCatalogListing[]
  checkedAt: Date
  expiresAt: number
}

export type MerchantCatalogStore = {
  find: (key: string) => Promise<MerchantCatalogRecord | undefined>
  save: (record: MerchantCatalogRecord) => Promise<void>
}

export type OfferLookupOptions = {
  store?: MerchantCatalogStore
  emptyTtlMs?: number
}

const colors = { red: 'rouge', white: 'blanc', rosé: 'rose' }

const fetchCatalog = async (producer: string) => {
  const url = new URL('/wp-json/wc/store/v1/products', origin)
  url.searchParams.set('search', producer)
  url.searchParams.set('stock_status[]', 'instock')
  url.searchParams.set('per_page', '25')
  url.searchParams.set(
    '_fields',
    'name,permalink,prices,attributes,is_purchasable,is_in_stock,is_on_backorder,type,add_to_cart',
  )
  const response = await fetch(url, { signal: AbortSignal.timeout(3000), redirect: 'error' })
  if (!response.ok) throw new Error('Unavailable merchant catalog')
  return z
    .array(z.unknown())
    .max(25)
    .parse(await response.json())
}

const firestoreCatalogStore: MerchantCatalogStore = {
  find: repository.findMerchantCatalog,
  save: repository.saveMerchantCatalog,
}

// One request per estate, shared even while in flight, backed by a persistent
// Firestore L2 cache so lookups survive Cloud Run scale-to-zero. Only public
// listings are retained, never account IDs, tasting notes, or a user's shortlist.
export const createOfferLookup = (
  search = fetchCatalog,
  now = Date.now,
  options: OfferLookupOptions = {},
) => {
  const { store, emptyTtlMs = RETRY_TTL_MS } = options
  const cache = new Map<string, { expires: number; catalog: Promise<Catalog> }>()
  let running = 0
  return async (wine: RebuyWine): Promise<RebuyOffer | undefined> => {
    const producer = wine.producer?.trim()
    if (
      !producer ||
      producer.length > 100 ||
      !wine.vintage ||
      !wine.color ||
      wine.subtype === 'sparkling'
    )
      return
    const color = colors[wine.color]
    const key = normalize(producer)
    if (!key || /[@/:]/.test(producer)) return
    let entry = cache.get(key)
    if (!entry || entry.expires <= now()) {
      if (running >= 8) return
      running++
      const checkedAt = new Date(now())
      const catalog = (async (): Promise<Catalog> => {
        if (store) {
          try {
            const stored = await store.find(key)
            if (stored && stored.expiresAt.getTime() > now()) {
              return {
                products: stored.products,
                checkedAt: stored.checkedAt,
                expiresAt: stored.expiresAt.getTime(),
              }
            }
          } catch {
            // Fall through to live lookup when the L2 cache cannot be read.
          }
        }
        try {
          const raw = await search(producer)
          const products = raw
            .map(listing)
            .filter((p): p is MerchantCatalogListing => p !== undefined)
          const ttlMs = products.length > 0 ? HIT_TTL_MS : emptyTtlMs
          const expiresAt = checkedAt.getTime() + ttlMs
          if (store) {
            store.save({ key, products, checkedAt, expiresAt: new Date(expiresAt) }).catch(() => {})
          }
          return { products, checkedAt, expiresAt }
        } catch {
          // Transient failures stay in-memory briefly and are never persisted.
          return { products: [], checkedAt, expiresAt: checkedAt.getTime() + RETRY_TTL_MS }
        }
      })().finally(() => {
        running--
      })
      entry = { expires: now() + RETRY_TTL_MS, catalog }
      cache.delete(key)
      if (cache.size >= 128) cache.delete(cache.keys().next().value ?? '')
      cache.set(key, entry)
    }
    const { products, checkedAt, expiresAt } = await entry.catalog
    entry.expires = expiresAt
    const cuvee = normalize(wine.cuvee || wine.name)
    const region = appellation(wine.appellation ?? '')
    const matches = products.filter(
      (p) =>
        p.producer === key &&
        p.vintage === String(wine.vintage) &&
        p.color === color &&
        (!region || p.region === region) &&
        (p.cuvee === cuvee || p.cuvee === `${cuvee} ${p.color}`),
    )
    const [match] = matches
    if (matches.length !== 1 || !match) return
    return { merchant, url: match.url, euroCents: match.euroCents, checkedAt }
  }
}

export const merchantOffer = createOfferLookup(fetchCatalog, Date.now, {
  store: firestoreCatalogStore,
  emptyTtlMs: HIT_TTL_MS,
})
