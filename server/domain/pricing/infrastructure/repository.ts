import type { PriceHistory, WineKey } from '~/domain/pricing/types'
import { db } from '~/system/firebase'
import { findDocuments, genericDataConverter } from '~/utils/firestore'

// One document per wine, keyed by what identifies it: nobody's data, so an account
// deletion leaves it.
const histories = () =>
  db().collection('price-histories').withConverter(genericDataConverter<PriceHistory>())

// Under each wine's key or, where it holds nothing yet, under its legacy one,
// which several wines may share: each answers as its own, and is saved so.
export const findAllOf = async (
  wines: { key: WineKey; legacyKey: WineKey }[],
): Promise<PriceHistory[]> => {
  const read = async (keys: WineKey[]) =>
    new Map((await findDocuments(histories(), keys)).map((history) => [history.key, history]))
  const current = await read(wines.map(({ key }) => key))
  const missing = wines.filter(({ key }) => !current.has(key))
  const legacy = await read(missing.map(({ legacyKey }) => legacyKey))
  return wines.flatMap(({ key, legacyKey }) => {
    const history = current.get(key) ?? legacy.get(legacyKey)
    return history ? [{ ...history, key }] : []
  })
}

export const save = async (history: PriceHistory): Promise<PriceHistory> => {
  await histories().doc(history.key).set(history)
  return history
}
