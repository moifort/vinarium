import type { PriceHistory, WineKey } from '~/domain/pricing/types'
import { db } from '~/system/firebase'
import { findDocuments, genericDataConverter, transactionally } from '~/utils/firestore'

// One document per wine, keyed by what identifies it: nobody's data, so an account
// deletion leaves it.
const histories = () =>
  db().collection('price-histories').withConverter(genericDataConverter<PriceHistory>())

export const findAllOf = (keys: WineKey[]): Promise<PriceHistory[]> =>
  findDocuments(histories(), keys)

export const findBy = async (key: WineKey): Promise<PriceHistory | undefined> =>
  (await histories().doc(key).get()).data()

// The history as it is stored now, changed in one transaction: the web took seconds
// to answer, and two passes may overlap.
export const revise = (
  key: WineKey,
  change: (stored: PriceHistory | undefined) => PriceHistory,
): Promise<PriceHistory> =>
  transactionally(async (tx) => {
    const ref = histories().doc(key)
    const changed = change((await tx.get(ref)).data())
    tx.set(ref, changed)
    return changed
  })
