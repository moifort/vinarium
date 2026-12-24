import type { PriceHistory, WineKey } from '~/domain/pricing/types'
import { db } from '~/system/firebase'
import { findDocuments, genericDataConverter } from '~/utils/firestore'

// One document per wine, keyed by what identifies it: nobody's data, so an account
// deletion leaves it.
const histories = () =>
  db().collection('price-histories').withConverter(genericDataConverter<PriceHistory>())

export const findAllOf = (keys: WineKey[]): Promise<PriceHistory[]> =>
  findDocuments(histories(), keys)

export const findBy = async (key: WineKey): Promise<PriceHistory | undefined> =>
  (await histories().doc(key).get()).data()

export const save = async (history: PriceHistory): Promise<PriceHistory> => {
  await histories().doc(history.key).set(history)
  return history
}
