import type { Recommendation } from '~/domain/recommendation/types'
import { userBeverageRecordRepository } from '~/utils/firestore'

export const {
  findAllByUser,
  findBy,
  findManyByBeverageIds,
  rememberKnown,
  save,
  remove,
  removeAllByUser,
} = userBeverageRecordRepository<Recommendation>('recommendation')
