import { make } from 'ts-brand'
import { z } from 'zod'
import type {
  CellarCol as CellarColType,
  CellarColLabel as CellarColLabelType,
  CellarCols as CellarColsType,
  CellarId as CellarIdType,
  CellarName as CellarNameType,
  CellarRow as CellarRowType,
  CellarRowLabel as CellarRowLabelType,
  CellarRows as CellarRowsType,
  CellarZones as CellarZonesType,
} from '~/domain/cellar/types'

export const CellarRows = (value: unknown) => {
  const v = z
    .preprocess((v) => (typeof v === 'string' ? Number(v) : v), z.number().int().min(1).max(100))
    .parse(value)
  return make<CellarRowsType>()(v)
}

export const CellarCols = (value: unknown) => {
  const v = z
    .preprocess((v) => (typeof v === 'string' ? Number(v) : v), z.number().int().min(1).max(100))
    .parse(value)
  return make<CellarColsType>()(v)
}

export const CellarZones = (value: unknown) => {
  const v = z
    .preprocess((v) => (typeof v === 'string' ? Number(v) : v), z.number().int().min(1).max(3))
    .parse(value)
  return make<CellarZonesType>()(v)
}

const cellarRow = (value: unknown) => {
  const v = z
    .preprocess((v) => (typeof v === 'string' ? Number(v) : v), z.number().int().min(0))
    .parse(value)
  return make<CellarRowType>()(v)
}

export const CellarRow = Object.assign(cellarRow, {
  toLabel: (row: CellarRowType) => make<CellarRowLabelType>()(String.fromCharCode(65 + row)),
})

const cellarCol = (value: unknown) => {
  const v = z
    .preprocess((v) => (typeof v === 'string' ? Number(v) : v), z.number().int().min(0))
    .parse(value)
  return make<CellarColType>()(v)
}

export const CellarCol = Object.assign(cellarCol, {
  toLabel: (col: CellarColType) => make<CellarColLabelType>()(col + 1),
})

// A primary cellar's id is its scope key (`hh_<uuid>` or `usr_<uid>`), any other
// cellar's a UUID: both are opaque, non-empty strings to the caller.
export const CellarId = (value: unknown) => {
  const v = z.string().min(1).max(200).parse(value)
  return make<CellarIdType>()(v)
}

export const randomCellarId = () => CellarId(crypto.randomUUID())

export const CellarName = (value: unknown) => {
  const v = z.string().trim().min(1).max(40).parse(value)
  return make<CellarNameType>()(v)
}

// What an open cellar carries as dimensions: never read as a size, it is what an app
// that only knows grids can draw without failing.
export const OPEN_CELLAR_SIZE = {
  rows: CellarRows(1),
  cols: CellarCols(1),
  zones: CellarZones(1),
}
