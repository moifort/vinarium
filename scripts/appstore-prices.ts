#!/usr/bin/env bun
/**
 * Brings Vinarium Premium in App Store Connect to what `OFFERS` says: the French price, Apple's
 * equivalent in every other storefront, and the free month on the yearly plan in place of the
 * free week. Idempotent: a second run finishes what a first one left undone.
 *
 * Those already subscribed keep the price they pay (`preserveCurrentPrice: true`). For everyone
 * else the change reaches the store on its start date: run it only on the owner's explicit yes,
 * the day the version carrying the subscription wall goes on sale.
 *
 * Usage: bun scripts/appstore-prices.ts          what would change, nothing written
 *        bun scripts/appstore-prices.ts --apply  write it, in two days or `--from 2027-01-05`
 */
import { all, appId, post, remove } from '~~/scripts/appstore/connect'

/** Decided 2026-12-22, up from 24.99 and 2.99 (docs/freemium-economics.md). */
const OFFERS: Record<string, { price: string; freeMonth: boolean }> = {
  'com.polyforms.vinarium.app.premium.yearly': { price: '34.99', freeMonth: true },
  'com.polyforms.vinarium.app.premium.monthly': { price: '4.99', freeMonth: false },
}

const apply = process.argv.includes('--apply')
const from = process.argv.indexOf('--from')
/** In two days when absent: late in the evening (UTC), Apple already refuses the next day. */
const startDate =
  from > 0
    ? process.argv[from + 1]
    : new Date(Date.now() + 2 * 86_400_000).toISOString().slice(0, 10)
if (!/^\d{4}-\d{2}-\d{2}$/.test(startDate ?? '')) throw new Error('--from takes a YYYY-MM-DD date')

type PricePoint = { customerPrice: string }

/** The price point each territory is or will be sold at, a change already scheduled included. */
const latestPoints = async (subscriptionId: string) => {
  const prices = await all<{ startDate: string | null }>(
    `/v1/subscriptions/${subscriptionId}/prices?include=subscriptionPricePoint,territory`,
  )
  const points = new Map<string, string>()
  for (const price of prices.data.toSorted((a, b) =>
    (a.attributes.startDate ?? '').localeCompare(b.attributes.startDate ?? ''),
  )) {
    const territory = price.relationships?.territory?.data?.id
    const point = price.relationships?.subscriptionPricePoint?.data?.id
    if (territory && point) points.set(territory, point)
  }
  return points
}

const reprice = async (subscriptionId: string, name: string, wanted: string) => {
  const french = await all<PricePoint>(
    `/v1/subscriptions/${subscriptionId}/pricePoints?filter[territory]=FRA`,
  )
  const target = french.data.find(
    (point) => Number(point.attributes.customerPrice) === Number(wanted),
  )
  if (!target) throw new Error(`${name}: France sells no ${wanted} € price point`)
  const [equivalents, latest] = await Promise.all([
    all<PricePoint>(`/v1/subscriptionPricePoints/${target.id}/equalizations?include=territory`),
    latestPoints(subscriptionId),
  ])
  const points = [
    { id: target.id, territory: 'FRA', price: wanted },
    ...equivalents.data.map((point) => ({
      id: point.id,
      territory: point.relationships?.territory?.data?.id ?? '',
      price: point.attributes.customerPrice,
    })),
  ].filter(({ territory }) => territory)
  const changed = points.filter(({ id, territory }) => latest.get(territory) !== id)
  const current = french.data.find((point) => point.id === latest.get('FRA'))
  console.log(
    `${name}: ${current?.attributes.customerPrice ?? 'unpriced'} € → ${wanted} € in France, ` +
      `${points.find(({ territory }) => territory === 'USA')?.price} $ in the USA, ` +
      `${changed.length} of ${points.length} territories to change from ${startDate}`,
  )
  if (!apply) return
  for (const { id, territory } of changed)
    await post('/v1/subscriptionPrices', {
      type: 'subscriptionPrices',
      attributes: { preserveCurrentPrice: true, startDate },
      relationships: {
        subscription: { data: { type: 'subscriptions', id: subscriptionId } },
        subscriptionPricePoint: { data: { type: 'subscriptionPricePoints', id } },
        territory: { data: { type: 'territories', id: territory } },
      },
    })
}

/** A territory carries one introductory offer: the old one leaves right before the new one. */
const offerFreeMonth = async (subscriptionId: string, name: string) => {
  const [offers, territories] = await Promise.all([
    all<{ duration: string; offerMode: string }>(
      `/v1/subscriptions/${subscriptionId}/introductoryOffers?include=territory`,
    ),
    latestPoints(subscriptionId),
  ])
  const isFreeMonth = (offer: (typeof offers.data)[number]) =>
    offer.attributes.offerMode === 'FREE_TRIAL' && offer.attributes.duration === 'ONE_MONTH'
  const territoryOf = (offer: (typeof offers.data)[number]) =>
    offer.relationships?.territory?.data?.id
  const done = new Set(offers.data.filter(isFreeMonth).map(territoryOf))
  const missing = [...territories.keys()].filter((territory) => !done.has(territory))
  const durations = [...new Set(offers.data.map(({ attributes }) => attributes.duration))]
  console.log(
    `${name}: free month missing in ${missing.length} of ${territories.size} territories, ` +
      `offers today: ${durations.join(', ') || 'none'}`,
  )
  if (!apply) return
  for (const territory of missing) {
    for (const offer of offers.data.filter((offer) => territoryOf(offer) === territory))
      await remove(`/v1/subscriptionIntroductoryOffers/${offer.id}`)
    await post('/v1/subscriptionIntroductoryOffers', {
      type: 'subscriptionIntroductoryOffers',
      attributes: { duration: 'ONE_MONTH', offerMode: 'FREE_TRIAL', numberOfPeriods: 1 },
      relationships: {
        subscription: { data: { type: 'subscriptions', id: subscriptionId } },
        territory: { data: { type: 'territories', id: territory } },
      },
    })
  }
}

const groups = await all<unknown>(`/v1/apps/${await appId()}/subscriptionGroups`)
const subscriptions = (
  await Promise.all(
    groups.data.map(({ id }) =>
      all<{ productId: string; name: string }>(`/v1/subscriptionGroups/${id}/subscriptions`),
    ),
  )
).flatMap(({ data }) => data)

for (const { id, attributes } of subscriptions) {
  const offer = OFFERS[attributes.productId]
  if (!offer) {
    console.log(`${attributes.name}: no price decided for ${attributes.productId}, left alone`)
    continue
  }
  await reprice(id, attributes.name, offer.price)
  if (offer.freeMonth) await offerFreeMonth(id, attributes.name)
}
if (!apply) console.log('Dry run: nothing written. Pass --apply to change the store.')
