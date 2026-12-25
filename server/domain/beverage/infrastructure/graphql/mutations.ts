import { match, P } from 'ts-pattern'
import {
  AddBeverageInput,
  BeverageSheetInput,
  UpdateBeverageInput,
} from '~/domain/beverage/infrastructure/graphql/inputs'
import { BeverageType } from '~/domain/beverage/infrastructure/graphql/types'
import { LabelTraits } from '~/domain/beverage/primitives'
import type { BeverageData, ErasableField, WineDetails } from '~/domain/beverage/types'
import { BeverageUseCase } from '~/domain/beverage/use-case'
import { SearchIndexUseCase } from '~/domain/search/use-case'
import { builder } from '~/domain/shared/graphql/builder'
import { badUserInput, notFound } from '~/domain/shared/graphql/errors'
import { stripNulls } from '~/utils/input'

// Drop null/undefined entries; return undefined if nothing survives — so an
// all-empty sub-object never reaches Firestore (which rejects undefined values).
const compact = <T extends Record<string, unknown>>(obj: T): T | undefined => {
  const cleaned = Object.fromEntries(
    Object.entries(obj).filter(([, value]) => value !== undefined && value !== null),
  ) as T
  return Object.keys(cleaned).length > 0 ? cleaned : undefined
}

// The flat input carries wine/purchase/place fields at the top level; the write
// model nests them. A wine's details are only meaningful for a wine, but harmless
// to pass otherwise (the command drops them for non-wine types).
type BeverageFlatInput = {
  color?: unknown
  vintage?: unknown
  appellation?: unknown
  cuvee?: unknown
  classification?: unknown
  grapeVarieties?: unknown
  servingTemperature?: unknown
  drinkFrom?: unknown
  drinkUntil?: unknown
  purchasePrice?: unknown
  purchaseDate?: unknown
  latitude?: unknown
  longitude?: unknown
  placeName?: unknown
  alcoholContent?: unknown
  producer?: unknown
  region?: unknown
  country?: unknown
  notes?: unknown
  subtype?: unknown
  labelTraits?: unknown
}

const toData = (input: BeverageFlatInput): BeverageData => {
  const drinkWindow = compact({ from: input.drinkFrom, until: input.drinkUntil })
  const wine = compact({
    color: input.color,
    vintage: input.vintage,
    appellation: input.appellation,
    cuvee: input.cuvee,
    classification: input.classification,
    grapeVarieties: input.grapeVarieties,
    drinkWindow,
    servingTemperature: input.servingTemperature,
  }) as WineDetails | undefined
  const purchase = compact({ price: input.purchasePrice, date: input.purchaseDate })
  const place = compact({
    latitude: input.latitude,
    longitude: input.longitude,
    name: input.placeName,
  })
  const base = compact({
    alcoholContent: input.alcoholContent,
    producer: input.producer,
    region: input.region,
    country: input.country,
  })
  return {
    ...(base ?? {}),
    ...(input.subtype !== undefined ? { subtype: input.subtype } : {}),
    ...(purchase ? { purchase } : {}),
    ...(place ? { place } : {}),
    ...(wine ? { wine } : {}),
    ...(input.labelTraits ? { labelTraits: LabelTraits(input.labelTraits) } : {}),
  } as BeverageData
}

// A field the caller sent as an explicit null is one it wants emptied — the only
// way to tell that apart from a field it simply did not send.
const erasedBy = (input: Record<string, unknown>): ErasableField[] =>
  Object.keys(input).filter((key): key is ErasableField => input[key] === null && key in ERASABLE)

const ERASABLE: Record<ErasableField, true> = {
  alcoholContent: true,
  producer: true,
  region: true,
  country: true,
  subtype: true,
  purchasePrice: true,
  purchaseDate: true,
  latitude: true,
  longitude: true,
  placeName: true,
  color: true,
  vintage: true,
  appellation: true,
  cuvee: true,
  classification: true,
  grapeVarieties: true,
  servingTemperature: true,
  drinkFrom: true,
  drinkUntil: true,
}

const colorRequired = () => badUserInput('A wine requires a color')
const subtypeInvalid = () => badUserInput('This subtype does not fit the beverage type')

// Most bottles one case is added for: what a multi-bottle scan adds at once.
const MAX_CASE_BOTTLES = 60

const added = (input: typeof AddBeverageInput.$inferInput) => {
  const clean = stripNulls(input)
  return [
    clean.name,
    clean.beverageType ?? 'wine',
    toData(clean),
    {
      receivedFrom: clean.giftedBy,
      tasting: clean.tasting ? stripNulls(clean.tasting) : undefined,
      recommendation: clean.recommendation ? stripNulls(clean.recommendation) : undefined,
      notes: clean.notes,
    },
  ] as const
}

builder.mutationField('addBeverage', (t) =>
  t.field({
    type: BeverageType,
    description:
      'Add a new beverage to the collection and return it.\n\n' +
      'Fails with a bad-user-input error when a wine is missing its color, or when the ' +
      'subtype does not fit the beverage type.',
    args: {
      input: t.arg({
        type: AddBeverageInput,
        required: true,
        description: 'Fields of the new beverage',
      }),
    },
    resolve: async (_root, { input }, { userId }) => {
      const result = await BeverageUseCase.add(userId, ...added(input))
      return match(result)
        .with('color-required', colorRequired)
        .with('subtype-invalid', subtypeInvalid)
        .with(P.not(P.string), (beverage) => beverage)
        .exhaustive()
    },
  }),
)

builder.mutationField('addCase', (t) =>
  t.field({
    type: [BeverageType],
    description:
      'Add a wine case: one beverage per bottle it holds, all returned.\n\n' +
      'The tasting, the gift, the recommendation and the notes are saved once, with the first ' +
      'bottle. None is placed in a cellar. Fails like `addBeverage`, and with a bad-user-input ' +
      'error for a number of bottles below 1 or above 60.',
    args: {
      input: t.arg({ type: AddBeverageInput, required: true, description: 'The wine it holds' }),
      bottles: t.arg.int({ required: true, description: 'Bottles in the case, 1 to 60' }),
    },
    resolve: async (_root, { input, bottles }, { userId }) => {
      if (bottles < 1 || bottles > MAX_CASE_BOTTLES)
        return badUserInput(`A case holds 1 to ${MAX_CASE_BOTTLES} bottles`)
      const result = await BeverageUseCase.addCase(bottles, userId, ...added(input))
      return match(result)
        .with('color-required', colorRequired)
        .with('subtype-invalid', subtypeInvalid)
        .with(P.not(P.string), (beverages) => beverages)
        .exhaustive()
    },
  }),
)

builder.mutationField('updateBeverage', (t) =>
  t.field({
    type: BeverageType,
    description:
      'Update an existing beverage and return it.\n\n' +
      'Absent input fields keep their current value. Fails with not-found when the ' +
      'beverage does not exist, or with bad-user-input when a wine is missing its color ' +
      'or the subtype does not fit the beverage type.',
    args: {
      id: t.arg({
        type: 'BeverageId',
        required: true,
        description: 'Id of the beverage to update',
      }),
      input: t.arg({
        type: UpdateBeverageInput,
        required: true,
        description: 'Fields to overwrite',
      }),
    },
    resolve: async (_root, { id, input }, { userId }) => {
      const clean = stripNulls(input)
      const data = { ...toData(clean), name: clean.name, beverageType: clean.beverageType }
      const result = await BeverageUseCase.update(
        userId,
        id,
        data,
        clean.giftedBy,
        erasedBy(input),
        input.notes,
      )
      if (typeof result !== 'string') await SearchIndexUseCase.refresh(userId, id)
      return match(result)
        .with('not-found', () => notFound('Beverage not found'))
        .with('color-required', colorRequired)
        .with('subtype-invalid', subtypeInvalid)
        .with(P.not(P.string), (beverage) => beverage)
        .exhaustive()
    },
  }),
)

builder.mutationField('saveBeverageSheet', (t) =>
  t.field({
    type: BeverageType,
    description:
      'Save every edit made on the wine sheet at once, and return the beverage.\n\n' +
      "Without `beverage`, the sheet carries only the caller's own records (tasting, gift, " +
      "recommendation), and may be saved on any wine the caller can see, a housemate's " +
      'shared-cellar bottle included.\n\n' +
      'The sheet spans four records — the beverage, its tasting note, its gift and its ' +
      'recommendation — and this writes them in one batch: either the whole sheet lands ' +
      'or none of it does. Send only the parts the user touched; an absent part is left ' +
      'untouched, so a bottle that was never tasted grows no tasting note. Within ' +
      '`beverage`, absent fields keep their value and an explicit null erases; within ' +
      '`tasting`, an explicit null `rating` erases the score. Fails with ' +
      'not-found when the beverage does not exist or when `gift` is sent for a bottle ' +
      'that was never given away, and with bad-user-input on the beverage rules.',
    args: {
      id: t.arg({ type: 'BeverageId', required: true, description: 'Id of the beverage' }),
      input: t.arg({
        type: BeverageSheetInput,
        required: true,
        description: 'The parts of the sheet that changed',
      }),
    },
    resolve: async (_root, { id, input }, { userId }) => {
      const beverageInput = input.beverage ?? undefined
      const clean = beverageInput ? stripNulls(beverageInput) : undefined
      const tasting = input.tasting ? stripNulls(input.tasting) : undefined
      const gift = input.gift ? stripNulls(input.gift) : undefined
      const recommendation = input.recommendation ? stripNulls(input.recommendation) : undefined

      const result = await BeverageUseCase.saveSheet(userId, id, {
        beverage: clean && {
          ...toData(clean),
          name: clean.name,
          beverageType: clean.beverageType,
        },
        erase: beverageInput && erasedBy(beverageInput),
        notes: beverageInput?.notes,
        receivedFrom: clean?.giftedBy,
        eraseReceived: beverageInput?.giftedBy === null,
        tasting,
        eraseTasting: input.tasting?.rating === null ? ['rating'] : [],
        gift: gift && { recipientName: gift.recipientName, date: gift.giftedDate },
        recommendation,
      })
      if (typeof result !== 'string') await SearchIndexUseCase.refresh(userId, id)
      return match(result)
        .with('not-found', () => notFound('Beverage not found'))
        .with('gift-not-found', () => notFound('This bottle was not given away'))
        .with('color-required', colorRequired)
        .with('subtype-invalid', subtypeInvalid)
        .with(P.not(P.string), (beverage) => beverage)
        .exhaustive()
    },
  }),
)

builder.mutationField('deleteBeverage', (t) =>
  t.field({
    type: 'Boolean',
    description:
      'Delete a beverage and every related satellite record, then return true.\n\n' +
      'Cascades to the cellar slot, tasting note, gift, recommendation and journal. ' +
      'Fails with not-found when the beverage does not exist.',
    args: {
      id: t.arg({
        type: 'BeverageId',
        required: true,
        description: 'Id of the beverage to delete',
      }),
    },
    resolve: async (_root, { id }, { userId }) => {
      const result = await BeverageUseCase.removeCompletely(userId, id)
      return match(result)
        .with('not-found', () => notFound('Beverage not found'))
        .with(undefined, () => true)
        .exhaustive()
    },
  }),
)
