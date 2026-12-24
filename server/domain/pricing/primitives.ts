import { make } from 'ts-brand'
import { z } from 'zod'
import type { WineKey as WineKeyType } from '~/domain/pricing/types'

export const WineKey = (value: unknown) => {
  const v = z
    .string()
    .regex(/^[a-f0-9]{64}$/)
    .parse(value)
  return make<WineKeyType>()(v)
}
