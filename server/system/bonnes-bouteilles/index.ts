import { z } from 'zod'

export const origin = 'https://lacompagniedesbonnesbouteilles.fr'

/** What the merchant sells of one producer, as its public catalogue answers it. */
export const fetchCatalog = async (producer: string) => {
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
