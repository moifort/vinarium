import { createHash } from 'node:crypto'
import { retainedSubtype, SUBTYPES_BY_BEVERAGE } from '~/domain/beverage/business-rules'
import {
  BEVERAGE_SUBTYPE_VALUES,
  BOTTLE_CLOSURES,
  BOTTLE_SHAPES,
  LABEL_BAND_PLACES,
  LABEL_CUTS,
  LABEL_EMBLEMS,
  LABEL_SHAPES,
  LABEL_TYPEFACES,
  LabelTraits,
} from '~/domain/beverage/primitives'
import type { Beverage, WineColor } from '~/domain/beverage/types'
import { jpegRatio, MAX_BOTTLES_PER_PHOTO, modelUnavailable } from '~/domain/scan/business-rules'
import * as repository from '~/domain/scan/infrastructure/repository'
import {
  EnrichSchema,
  ImageHash,
  parseDetectionResponse,
  parseEnrichResponse,
  parseMarketPrice,
  parseScanResponse,
  ScanResultSchema,
} from '~/domain/scan/primitives'
import type {
  BottleDescription,
  CachedScanResult,
  DetectedBottle,
  EnrichBeverageInput,
  EnrichResult,
  ImageHash as ImageHashType,
  ScanLanguage,
  ScanResult,
} from '~/domain/scan/types'
import type { Eur as EurType } from '~/domain/shared/types'
import { config } from '~/system/config/index'
import { callGemini, type GeminiUsage, responseTextOf } from '~/system/gemini/index'
import { createLogger } from '~/system/logger'
import { sharedCalls } from '~/system/shared-call'

// Vision runs on Gemini 3.6 Flash (high media resolution, minimal thinking) for
// sharper reading of ornate wine typography, vintages and label traits. Web
// search enrichment and text-only lookup run on Gemini 3.5 Flash-Lite with
// low thinking to keep latency and grounding token cost low.
const VISION_API_URL =
  'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.6-flash:generateContent'
const SEARCH_API_URL =
  'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent'

const VISION_TIMEOUT_MS = 15_000
const SEARCH_TIMEOUT_MS = 8_000
const IDENTIFY_TIMEOUT_MS = 12_000
// A dozen labels read in one answer takes far longer than one.
const DETECTION_TIMEOUT_MS = 45_000

// Bottle web enrichment stays fresh for 30 days so repeat scans of popular
// bottles skip Google Search (0 ms, 0 EUR) while prices still refresh monthly.
const ENRICHMENT_CACHE_TTL_MS = 30 * 24 * 60 * 60 * 1000
// A lookup that found no price is asked again the next day: kept longer, one
// poor answer would leave every scan of that bottle without its price. The same
// day bounds the bottle cache and the labels kept whole in the scan cache.
const UNPRICED_CACHE_TTL_MS = 24 * 60 * 60 * 1000

const logger = createLogger('scan')

/** The scan is answered all the same, but the next one of this bottle pays again. */
const answerNotKept = (error: unknown) => logger.warn('paid answer not kept', { error })

// What Gemini says the call cost. Thinking tokens bill at the output rate, so
// they are kept apart: the free allowance and the price are sized on these
// numbers (docs/freemium-economics.md), which the logs carry for each call.
const logUsage = (step: 'vision' | 'enrichment', usage: GeminiUsage | undefined) => {
  if (!usage) return
  logger.info(
    `${step}: ${usage.promptTokenCount ?? 0} in, ${usage.candidatesTokenCount ?? 0} out, ${usage.thoughtsTokenCount ?? 0} thinking`,
  )
}

const normalizeSegment = (value?: string | number | null): string =>
  value === undefined || value === null
    ? ''
    : String(value)
        .normalize('NFKD')
        .replace(/[\u0300-\u036f]/g, '')
        .toLocaleLowerCase('fr')
        .replace(/\s+/g, ' ')
        .trim()

const hasEnrichFields = (enriched: EnrichResult): boolean =>
  Object.values(enriched).some((v) =>
    Array.isArray(v) ? v.length > 0 : v !== undefined && v !== null,
  )

type Reading<T> = { result: T; cacheHit: boolean; searched: boolean }

// The same photo, or the same bottle, asked again while it is being read or looked up
// waits for that answer, which no cache holds yet.
const sharedReadings = sharedCalls<Reading<ScanResult>>()
const sharedLookups = sharedCalls<Reading<EnrichResult>>()

// To the request that waited, the answer is a cached one: it reached no model and made
// no web lookup, so it spends nothing of the reader's allowance.
const paidOnce = <T>({ answer, joined }: { answer: Reading<T>; joined: boolean }): Reading<T> =>
  joined ? { ...answer, cacheHit: true, searched: false } : answer

export namespace Scan {
  // `cacheHit` is what the quota is metered on: a cached label costs nothing, so
  // it must not spend anyone's allowance. Only a scan that really reached Gemini
  // is billed to us, and only that one is billed to the caller. `searched` says
  // whether a web lookup reached Google, which counts its searches apart.
  //
  // When `enrich` is false, the scan returns right after reading the label so
  // the app can open the review screen immediately and call `enrichBeverage`
  // asynchronously. Defaults to true for backwards compatibility.
  export const scanWithCache = async (
    imageBuffer: Buffer,
    language: ScanLanguage,
    description?: BottleDescription,
    options: { enrich?: boolean; webSearch?: boolean } = {},
  ): Promise<Reading<ScanResult>> => {
    // End-to-end runs answer with a fixed label instead of calling Gemini: the
    // models cost money, take seconds and never answer twice the same, none of
    // which a release gate can rely on. Counted as a real scan (cacheHit false)
    // so the quota path stays the one production takes.
    //
    // `import.meta.dev` is compile-time, so this whole branch is tree-shaken out
    // of a built bundle: no environment variable can turn the stub on in
    // production. Same gate as the dev auth bypass in middleware/auth.ts.
    if (import.meta.dev && config().scanStub) return stubbed()
    const key = hashInput(description ? [imageBuffer, description] : [imageBuffer])
    const enrich = options.enrich ?? true
    const asked = `${key}~${language}~${enrich}~${options.webSearch !== false}`
    return paidOnce(
      await sharedReadings(asked, () =>
        readOrCached(key, imageBuffer, language, description, { ...options, enrich }),
      ),
    )
  }

  const readOrCached = async (
    key: ImageHashType,
    imageBuffer: Buffer,
    language: ScanLanguage,
    description: BottleDescription | undefined,
    { enrich, ...options }: { enrich: boolean; webSearch?: boolean },
  ): Promise<Reading<ScanResult>> => {
    const cached = await repository.findBy(key, language)
    if (cached)
      return enrich && options.webSearch !== false
        ? pricedAgain(cached, description)
        : { result: ScanResultSchema.parse(cached.result), cacheHit: true, searched: false }

    const scanResult = await scanLabel(imageBuffer, language, description)
    // Nothing recognized: skip enrichment and caching so a fresh attempt starts over.
    if (!scanResult.recognized) return { result: scanResult, cacheHit: false, searched: false }

    const { result, searched } = enrich
      ? await enrichedScan(scanResult, language, description, options)
      : { result: scanResult, searched: false }
    // Best-effort cache: a failed write only costs a re-scan on the next hit. The
    // apps read the label alone, so it is kept too: the same photo sent again after
    // a lost connection must not pay the model, nor the reader a scan, twice.
    const awaitsWeb = !enrich || options.webSearch === false
    repository
      .save({
        imageHash: key,
        language,
        result,
        cachedAt: new Date(),
        ...(awaitsWeb && { awaitsWeb }),
      })
      .catch(answerNotKept)
    return { result, cacheHit: false, searched }
  }

  const enrichedScan = async (
    label: ScanResult,
    language: ScanLanguage,
    description?: BottleDescription,
    options: { webSearch?: boolean } = {},
  ): Promise<{ result: ScanResult; searched: boolean }> => {
    const { result: enriched, searched } = await enrichBeverage(
      toEnrichInput(label, description),
      language,
      options,
    )
    return { result: mergeEnrichment(label, enriched), searched }
  }

  // A label kept without its price is looked up on the web again once a day: the
  // entry never expires, so one failed lookup would leave it unpriced for good. One
  // the web was never asked about is looked up at once, whatever its age. The label
  // itself is not read again, so it stays a hit that spends no scan.
  const pricedAgain = async (
    { imageHash, language, result, cachedAt, awaitsWeb }: CachedScanResult,
    description?: BottleDescription,
  ): Promise<Reading<ScanResult>> => {
    // Re-parse cached results: entries written before multi-beverage support
    // have no beverageType and get the wine default.
    const label = ScanResultSchema.parse(result)
    const lookedUpToday = Date.now() - cachedAt.getTime() < UNPRICED_CACHE_TTL_MS
    if (!awaitsWeb && (label.estimatedPrice || lookedUpToday))
      return { result: label, cacheHit: true, searched: false }
    const { result: merged, searched } = await enrichedScan(label, language, description)
    repository
      .save({ imageHash, language, result: merged, cachedAt: new Date() })
      .catch(answerNotKept)
    return { result: merged, cacheHit: true, searched }
  }

  // A text lookup, including old cached answers, has no photographic evidence.
  const withoutPhoto = ({ labelTraits: _traits, ...result }: ScanResult): ScanResult => result

  // A beverage named in words rather than photographed: one grounded Gemini
  // call identifies and enriches it in a single round-trip instead of two
  // sequential calls. Metered and cached like a photo scan.
  export const identifyWithCache = async (
    description: BottleDescription,
    language: ScanLanguage,
    { webSearch = true }: { webSearch?: boolean } = {},
  ): Promise<Reading<ScanResult>> => {
    if (import.meta.dev && config().scanStub) {
      const stub = stubbed()
      return { ...stub, result: withoutPhoto(stub.result) }
    }
    const normalized = description.toLocaleLowerCase('fr').replace(/\s+/g, ' ')
    const key = hashInput([TEXT_KEY_PREFIX, normalized])
    return paidOnce(
      await sharedReadings(`${key}~${language}~${webSearch}`, () =>
        identifyOrCached(key, description, language, webSearch),
      ),
    )
  }

  const identifyOrCached = async (
    key: ImageHashType,
    description: BottleDescription,
    language: ScanLanguage,
    webSearch: boolean,
  ): Promise<Reading<ScanResult>> => {
    const cached = await repository.findBy(key, language)
    if (cached) {
      const kept = webSearch
        ? await pricedAgain(cached)
        : { result: ScanResultSchema.parse(cached.result), cacheHit: true, searched: false }
      return { ...kept, result: withoutPhoto(kept.result) }
    }

    const result = await identifyFromText(description, language, webSearch)
    // Without the web it is a plain reading, never kept.
    if (!webSearch) return { result, cacheHit: false, searched: false }
    if (!result.recognized) return { result, cacheHit: false, searched: true }

    repository.save({ imageHash: key, language, result, cachedAt: new Date() }).catch(answerNotKept)
    return { result, cacheHit: false, searched: true }
  }

  // Web enrichment for an already-identified beverage. Backed by a shared
  // bottle-level cache (normalized identity + language, 30-day TTL) so popular
  // bottles skip Google Search across users and retakes. Without `webSearch`,
  // the cache alone answers: what it lacks stays blank.
  export const enrichBeverage = async (
    input: EnrichBeverageInput,
    language: ScanLanguage,
    { webSearch = true }: { webSearch?: boolean } = {},
  ): Promise<Reading<EnrichResult>> => {
    if (import.meta.dev && config().scanStub)
      return { result: STUBBED_ENRICHMENT, cacheHit: false, searched: false }

    const key = enrichmentCacheKey(input)
    const asked = `${key}~${language}~${webSearch}~${input.description ?? ''}`
    return paidOnce(
      await sharedLookups(asked, () => lookedUpOrCached(key, input, language, webSearch)),
    )
  }

  const lookedUpOrCached = async (
    key: ImageHashType,
    input: EnrichBeverageInput,
    language: ScanLanguage,
    webSearch: boolean,
  ): Promise<Reading<EnrichResult>> => {
    // A user note can narrow an ambiguous bottle (e.g. "cuvée vieilles vignes");
    // read/write the shared bottle cache only when no private note alters the query.
    if (!input.description) {
      const cached = await repository.findEnrichmentBy(key, language)
      if (cached) {
        const result = EnrichSchema.parse(cached.result)
        // With no lookup left, an unpriced answer is still better than none.
        const ttl =
          result.estimatedPrice || !webSearch ? ENRICHMENT_CACHE_TTL_MS : UNPRICED_CACHE_TTL_MS
        if (Date.now() - cached.cachedAt.getTime() < ttl)
          return { result, cacheHit: true, searched: false }
      }
    }

    if (!webSearch) return { result: {}, cacheHit: false, searched: false }
    const { result, searched } = await enrichWithSearch(input, language)
    if (!result.estimatedPrice)
      logger.info('enrichment found no price', { beverageType: input.beverageType })
    if (!input.description && hasEnrichFields(result)) {
      repository
        .saveEnrichment({ key, language, result, cachedAt: new Date() })
        .catch(answerNotKept)
    }
    return { result, cacheHit: false, searched }
  }

  // Keeps a typed description or enrichment key from ever colliding with image bytes.
  const TEXT_KEY_PREFIX = 'text:'
  const ENRICH_KEY_PREFIX = 'enrich:'

  const stubbed = (): { result: ScanResult; cacheHit: boolean; searched: boolean } => ({
    result: STUBBED_LABEL,
    cacheHit: false,
    searched: false,
  })

  // What a stubbed scan returns. A complete wine — the review form shows every
  // field, so a partial one would leave the end-to-end scenario blind to half
  // of it.
  const STUBBED_LABEL: ScanResult = {
    recognized: true,
    name: 'Château Vinarium',
    beverageType: 'wine',
    color: 'red',
    alcoholContent: 13.5,
    domain: 'Château Vinarium',
    vintage: 2020,
    appellation: 'Saint-Émilion Grand Cru',
    cuvee: 'Cuvée du Cellier',
    region: 'Bordeaux',
    country: 'France',
    grapeVarieties: ['Merlot', 'Cabernet Franc'],
    classification: 'Grand Cru',
    drinkFrom: 2025,
    drinkUntil: 2035,
    estimatedPrice: 42,
    labelTraits: LabelTraits({
      paper: '#18181a',
      ink: '#d4b25c',
      metallic: true,
      typeface: 'didone',
      capitals: true,
      frame: true,
      band: false,
      emblem: 'none',
      shape: 'portrait',
    }),
  }

  const STUBBED_ENRICHMENT: EnrichResult = {
    domain: 'Château Vinarium',
    cuvee: 'Cuvée du Cellier',
    alcoholContent: 13.5,
    appellation: 'Saint-Émilion Grand Cru',
    region: 'Bordeaux',
    country: 'France',
    grapeVarieties: ['Merlot', 'Cabernet Franc'],
    classification: 'Grand Cru',
    drinkFrom: 2025,
    drinkUntil: 2035,
    estimatedPrice: 42,
  }

  // The language name is written into the (French) prompt so Gemini emits every
  // free-text value in the caller's language. Prices stay in euros regardless
  // (canonical storage currency; the client converts for display).
  const LANGUAGE_NAMES: Record<ScanLanguage, string> = {
    fr: 'français',
    en: 'anglais',
    de: 'allemand',
    es: 'espagnol',
    it: 'italien',
    pt: 'portugais',
    ja: 'japonais',
  }

  const COLOR_LABELS: Record<WineColor, string> = {
    red: 'rouge',
    white: 'blanc',
    rosé: 'rosé',
  }

  const BEVERAGE_LABELS: Record<ScanResult['beverageType'], string> = {
    wine: 'vin',
    spirit: 'spiritueux',
    beer: 'bière',
    sake: 'saké',
    cider: 'cidre',
    other: 'boisson',
  }

  // Structured response schema for label vision reading (Gemini 3.6 Flash).
  const EXTRACTION_CONFIG = {
    mediaResolution: 'MEDIA_RESOLUTION_HIGH',
    thinkingConfig: { thinkingLevel: 'MINIMAL' },
    responseMimeType: 'application/json',
    responseSchema: {
      type: 'object',
      properties: {
        recognized: {
          type: 'boolean',
          description:
            "false si l'image n'est pas une étiquette de boisson identifiable, true sinon",
        },
        isCase: {
          type: 'boolean',
          description: "true si c'est une caisse d'un seul vin, false pour une bouteille",
        },
        caseSize: {
          type: 'integer',
          nullable: true,
          description:
            'Bouteilles dans la caisse, si le nombre est écrit dessus ou se compte en entier ; sinon null',
        },
        name: {
          type: 'string',
          description: "Nom de la boisson tel qu'indiqué sur l'étiquette",
        },
        beverageType: {
          type: 'string',
          enum: ['wine', 'spirit', 'beer', 'sake', 'cider', 'other'],
          description: "Type de boisson ; 'other' si indéterminable",
        },
        subtype: {
          type: 'string',
          enum: [...BEVERAGE_SUBTYPE_VALUES],
          nullable: true,
          description: 'Sous-type structuré, cohérent avec beverageType ; null si incertain',
        },
        alcoholContent: {
          type: 'number',
          nullable: true,
          description: "Degré d'alcool en % vol tel que lu sur l'étiquette ou la note",
        },
        domain: {
          type: 'string',
          nullable: true,
          description: 'Producteur : domaine, distillerie, brasserie ou kura',
        },
        vintage: { type: 'integer', nullable: true, description: 'Année du millésime' },
        appellation: {
          type: 'string',
          nullable: true,
          description: 'Appellation (ex : Bordeaux, Bourgogne)',
        },
        cuvee: {
          type: 'string',
          nullable: true,
          description:
            "Cuvée : nom propre de cet embouteillage, distinct du producteur et de l'appellation ; null pour une boisson non vinicole",
        },
        region: {
          type: 'string',
          nullable: true,
          description: 'Région viticole',
        },
        country: {
          type: 'string',
          nullable: true,
          description: "Pays d'origine (ex : France, Espagne, Italie)",
        },
        color: {
          type: 'string',
          enum: ['red', 'white', 'rosé'],
          nullable: true,
          description: 'Robe du vin — obligatoire pour un vin, null sinon',
        },
        grapeVarieties: {
          type: 'array',
          items: { type: 'string' },
          description: 'Cépages mentionnés sur l’étiquette',
        },
        classification: {
          type: 'string',
          nullable: true,
          description: 'Classification (ex : Grand Cru, Premier Cru, AOC, AOP, IGP)',
        },
        drinkFrom: {
          type: 'integer',
          nullable: true,
          description: 'null sauf si explicitement mentionné par la note utilisateur',
        },
        drinkUntil: {
          type: 'integer',
          nullable: true,
          description: 'null sauf si explicitement mentionné par la note utilisateur',
        },
        estimatedPrice: {
          type: 'number',
          nullable: true,
          description:
            "Prix en euros uniquement si mentionné sur l'étiquette ou dans la note utilisateur ; null sinon",
        },
        labelTraits: {
          type: 'object',
          nullable: true,
          description:
            "Allure de l'étiquette photographiée (couleurs, police, ornements) ; null sans photo d'étiquette",
          properties: {
            bottleShape: { type: 'string', nullable: true, enum: [...BOTTLE_SHAPES] },
            glassColor: { type: 'string', nullable: true },
            liquidColor: { type: 'string', nullable: true },
            closure: { type: 'string', nullable: true, enum: [...BOTTLE_CLOSURES] },
            closureColor: { type: 'string', nullable: true },
            ribbed: { type: 'boolean', nullable: true },
            thickBase: { type: 'boolean', nullable: true },
            neckBandColor: { type: 'string', nullable: true },
            bodyWidth: { type: 'integer', nullable: true },
            neckWidth: { type: 'integer', nullable: true },
            shoulderStart: { type: 'integer', nullable: true },
            shoulderEnd: { type: 'integer', nullable: true },
            capsuleHeight: { type: 'integer', nullable: true },
            labelTop: { type: 'integer', nullable: true },
            labelHeight: { type: 'integer', nullable: true },
            labelWidth: { type: 'integer', nullable: true },
            embossed: { type: 'boolean', nullable: true },
            directPrint: { type: 'boolean', nullable: true },
            neckLabel: { type: 'boolean', nullable: true },
            unreadableLabel: { type: 'boolean', nullable: true },
            paper: { type: 'string', description: 'Couleur du papier, #rrggbb' },
            ink: { type: 'string', description: 'Couleur du texte principal, #rrggbb' },
            accent: {
              type: 'string',
              nullable: true,
              description: 'Seconde couleur du texte ou des ornements, #rrggbb ; null si aucune',
            },
            metallic: { type: 'boolean', description: 'Impression dorée, argentée ou métallisée' },
            typeface: {
              type: 'string',
              enum: [...LABEL_TYPEFACES],
              description: 'Famille de la police du nom',
            },
            capitals: { type: 'boolean', description: 'Nom composé en capitales' },
            frame: { type: 'boolean', description: 'Cadre ou filet tracé autour du texte' },
            band: { type: 'boolean', description: "Bandeau de couleur en travers de l'étiquette" },
            emblem: { type: 'string', enum: [...LABEL_EMBLEMS], description: 'Image principale' },
            shape: {
              type: 'string',
              enum: [...LABEL_SHAPES],
              description: "Contour de l'étiquette",
            },
            cut: { type: 'string', nullable: true, enum: [...LABEL_CUTS] },
            bandColor: { type: 'string', nullable: true },
            bandPlace: { type: 'string', nullable: true, enum: [...LABEL_BAND_PLACES] },
            titleLine: { type: 'array', nullable: true, items: { type: 'integer' } },
            levelLine: { type: 'array', nullable: true, items: { type: 'integer' } },
            titleMetallic: { type: 'boolean', nullable: true },
          },
          propertyOrdering: [
            'paper',
            'ink',
            'accent',
            'metallic',
            'typeface',
            'capitals',
            'frame',
            'band',
            'emblem',
            'shape',
            'cut',
            'bandColor',
            'bandPlace',
            'titleLine',
            'levelLine',
            'titleMetallic',
            'bottleShape',
            'glassColor',
            'liquidColor',
            'closure',
            'closureColor',
            'ribbed',
            'thickBase',
            'neckBandColor',
            'bodyWidth',
            'neckWidth',
            'shoulderStart',
            'shoulderEnd',
            'capsuleHeight',
            'labelTop',
            'labelHeight',
            'labelWidth',
            'embossed',
            'directPrint',
            'neckLabel',
            'unreadableLabel',
          ],
        },
      },
      required: ['recognized', 'name', 'beverageType'],
      propertyOrdering: [
        'recognized',
        'isCase',
        'caseSize',
        'name',
        'beverageType',
        'subtype',
        'alcoholContent',
        'domain',
        'vintage',
        'appellation',
        'cuvee',
        'region',
        'country',
        'color',
        'grapeVarieties',
        'classification',
        'drinkFrom',
        'drinkUntil',
        'estimatedPrice',
        'labelTraits',
      ],
    },
  }

  // Steps 1 to 4 of extraction, shared between label reading and text identification.
  const extractionSteps = (language: ScanLanguage, estimateMarketFields: boolean) =>
    `ÉTAPE 1 — Détermine d'abord beverageType parmi : wine (vin), spirit (spiritueux/alcool fort distillé), beer (bière), sake (saké japonais), cider (cidre/poiré), other. Indices de classification :\n- wine : mention de cépages, d'appellation (AOC/AOP/DOC), millésime, ~11-15% vol, bouteille bordelaise/bourguignonne.\n- spirit : whisky, rhum, gin, vodka, cognac, armagnac, tequila, mezcal, liqueur — souvent 37,5-50%+ vol, mention d'âge (ex : 12 ans) ou de distillerie.\n- beer : brasserie, IPA/Lager/Stout/Pils/Triple, ~4-9% vol, canette ou bouteille capsulée.\n- sake : texte japonais, mention 純米/吟醸/大吟醸 (Junmai/Ginjo/Daiginjo), kura (brasserie de saké), ~14-17% vol.\n- cider : pomme/poire, cidrerie, Brut/Doux/Fermier, ~2-8% vol.\nSi le type est réellement indéterminable, mets 'other'.\n\nÉTAPE 2 — Selon le type :\n- Pour un vin : color est OBLIGATOIRE parmi red/white/rosé — c'est la robe. Un champagne, crémant ou autre effervescent garde sa robe en color (white ou rosé) et reçoit subtype 'sparkling'.${
      estimateMarketFields
        ? ' Estime drinkFrom/drinkUntil selon le type de vin, le millésime, la région et la classification.'
        : ' Laisse drinkFrom et drinkUntil à null (ils seront enrichis ensuite), sauf si une note utilisateur les mentionne.'
    }\n- Pour toute autre boisson : mets color à null et laisse les champs spécifiques au vin (grapeVarieties, appellation, cuvee, classification, drinkFrom, drinkUntil) à null.\n\nÉTAPE 3 — Renseigne subtype avec une valeur COHÉRENTE avec beverageType, ou null si incertain :\n- wine → sparkling (effervescent), sweet (moelleux/liquoreux), late-harvest (vendanges tardives), vin-jaune, porto, fortified (autre vin muté : Banyuls, Madère, Xérès…)\n- spirit → rum, whisky, gin, vodka, cognac, armagnac, tequila (ou mezcal), liqueur, eau-de-vie\n- beer → blonde, blanche, amber (ambrée), brune, ipa, stout, pils (ou lager), triple\n- sake → junmai, ginjo, daiginjo, honjozo, nigori, sparkling (saké pétillant)\n- cider → brut, doux, demi-sec, poire (poiré)\n- 'other' si aucune valeur ne convient.\n\nÉTAPE 4 — Sépare trois champs qui se confondent facilement, et renseigne-les indépendamment même quand ils se recoupent :\n- domain : le PRODUCTEUR seul, tel qu'il signe l'étiquette (domaine, château, maison, négociant, distillerie, brasserie, kura). Retire-en la cuvée, l'appellation, la classification et le millésime : « Domaine Leflaive » et non « Domaine Leflaive Puligny-Montrachet 1er Cru ». Quand le producteur et le vin portent le même nom (« Château Margaux »), reprends-le tel quel. Quand aucun producteur n'est lisible, mets null plutôt que de recopier le nom du vin.\n- cuvee : le nom PROPRE de cet embouteillage précis, quand l'étiquette en porte un distinct du producteur et de l'appellation — un lieu-dit, un climat ou un nom de fantaisie : « Les Pucelles », « La Grande Année », « Cuvée Alexandre ». Une appellation seule (« Puligny-Montrachet »), une classification (« Premier Cru ») ou une mention de cépage ne sont pas des cuvées : mets null. Uniquement pour un vin, null pour toute autre boisson.\n- name : le nom d'usage de la bouteille tel qu'il est lu sur l'étiquette. Il peut reprendre le producteur ou la cuvée, cela ne dispense pas de remplir domain et cuvee.\n\nPour alcoholContent, indique le degré d'alcool en % vol s'il est visible. ${
      estimateMarketFields
        ? 'Pour estimatedPrice, donne le prix moyen actuel du marché en euros d’après les données web récentes.'
        : "Pour estimatedPrice, mets null sauf si un prix figure sur l'étiquette ou dans la note utilisateur."
    } Toutes les valeurs textuelles (nom, producteur, cuvée, région, pays, cépages, appellation, classification) doivent être en ${LANGUAGE_NAMES[language]}. Si une information n'est pas visible ou connue, mets la valeur à null (ou un tableau vide pour grapeVarieties).`

  // Step 5, for a photo only: describe the label and each visible part of
  // the bottle separately. Colours are the printed ones, corrected for
  // the light of the photo: a white paper under a warm bulb is still white.
  const LABEL_STEP = `ÉTAPE 5 — Décris l'allure de l'étiquette principale dans labelTraits, sans tenir compte de la bouteille, de la capsule ni du fond de la photo :\n- paper : couleur dominante du papier, en #rrggbb, telle qu'imprimée (corrige la lumière de la photo : un papier blanc sous une lampe chaude reste blanc).\n- ink : couleur du texte principal (le nom), en #rrggbb. accent : seconde couleur nette du texte ou des ornements, sinon null. metallic : true si l'or, l'argent ou une dorure à chaud domine.\n- typeface : police du nom. didone (Didot, Bodoni, fort contraste), garalde (Garamond, Baskerville, empattements classiques, capitales romaines gravées comprises), script (anglaise, calligraphie liée), geometric-sans (Futura, Avenir), humanist-sans (Gill Sans, Optima), slab (empattements carrés), blackletter (gothique), hand (lettrage dessiné à la main). capitals : true si le nom est en capitales.\n- frame : true si un cadre ou un filet entoure le texte. band : true si un bandeau de couleur traverse l'étiquette.\n- emblem : castle (château, bâtiment), crest (blason, écusson, monogramme), keys (clés croisées), grapes (grappe, feuilles de vigne), mountains, sun, stars, illustration (tout autre dessin : animal, personnage), none (texte seul).\n- shape : portrait, landscape, square, oval, shield (écusson ou haut cintré), irregular (découpe libre).\n- cut : découpe du haut de l'étiquette. straight (droite), arched (cintrée), crenellated (créneaux d'un château), notched (coins échancrés), scalloped (festons), torn (bord déchiré). null si illisible.\n- bandColor : couleur de fond du bandeau, si band est vrai, sinon null. bandPlace : sa position. top (au bord haut), middle (entre deux zones de papier), bottom (au bord bas, rien d'autre dessous).\n- titleLine : ligne de base des plus grandes lettres du nom, [y, x, y, x] : le pied de leur première lettre à gauche puis le pied de leur dernière lettre à droite, normalisés de 0 à 1000 dans l'image. levelLine : même mesure sur la ligne de texte la plus basse de l'étiquette. titleMetallic : true si les lettres du nom sont dorées, argentées ou cuivrées.\nQuand le décor est lisible, renseigne tous ses champs, même les booléens faux. Si ni étiquette ni contenant reconnaissable, mets labelTraits à null. Si le contenant est net mais le décor illisible, mets unreadableLabel à true et laisse les champs graphiques inconnus absents, sinon false. Un marquage sur verre compte comme décor.
Dans le même objet labelTraits, relève séparément les détails du contenant. Pour chaque champ masqué, hors cadre ou incertain, mets null. Ne déduis rien de la marque, du type ni de la région.
- bottleShape : bordeaux (épaules hautes, flancs droits), burgundy (épaules tombantes), flute (haute et fine), provence (cintrée), champagne (large et épaisse), round (flacon cylindrique), square (carré), stubby (trapue), longneck (bière à long col). Si le contour est distinctif, préfère le profil précis :
  vins : clavelin (corps large, col court), alsace (flûte très haute), mosel (flûte à pente douce), taperedRose (ventre large rétréci au pied), rhone (col long et épaules obliques), prestige (champenoise large à épaules basses), port (épaulement marqué), antique (ventrue).
  spiritueux : decanter (carafe en éventail), bourbon (flasque plate à coins ronds), apothecary (cylindre trapu), malt (cylindre élancé), vodka (haute et droite), rum (large et basse), tequila (évasée anguleuse), faceted (pans coupés).
  bières : belgian (double épaulement), steinie (allemande courte), swingTop (col renforcé pour étrier), trappist (abbaye arrondie), largeBeer (grand format champenois).
- Uniquement si la bouteille entière est visible de face, donne pour chaque mesure fiable un pourcentage entier de la HAUTEUR TOTALE, sinon null. bodyWidth et neckWidth : diamètres du corps et du col. shoulderStart, shoulderEnd : distances depuis le sommet jusqu'au début puis à la fin de l'élargissement. capsuleHeight : hauteur de la fermeture visible. labelTop, labelHeight : distance du sommet au bord haut du décor principal et hauteur du décor. Seul labelWidth est en % de la largeur du verre à cet endroit.
- directPrint : texte imprimé sur verre (paper = couleur sous le texte). embossed : motifs moulés dans le verre. neckLabel : décor principal placé sur le col, pas une simple collerette secondaire.
- glassColor : teinte du verre seul (#ffffff si incolore), liquidColor : couleur du liquide uniquement s'il se distingue du verre. Couleurs en #rrggbb.
- closure : capsule, wax (cire), foil (coiffe longue), screw (vis), wood (bois), crown (couronne), cage (muselet), cork (liège apparent), swing (étrier mécanique), stopper (bouchon de carafe). closureColor : couleur de la fermeture. neckBandColor : couleur de la collerette si présente.
- ribbed : cannelures verticales du verre. thickBase : fond de verre épais.`

  // What tells a wine case from bottles, shared by the two photo readings. The
  // number is never guessed from the look of a case: a wrong one adds bottles
  // nobody owns, an absent one is asked.
  const CASE_RULE = `isCase et caseSize — Une caisse est un emballage de vente fermé ou ouvert (caisse en bois, carton, coffret) qui contient UN SEUL vin. Elle reste une caisse ouverte, sans couvercle, vue de près ou coupée par le bord de la photo : des bouteilles du même vin couchées ou debout entre les parois d'un emballage en bois ou en carton sont une caisse, pas des bouteilles seules. Un casier, une étagère, un frigo ou un panier n'en est pas une, ni un emballage qui mélange plusieurs vins. Pour une caisse, isCase=true et lis le vin imprimé ou gravé sur la caisse comme son étiquette, ou celui de ses bouteilles si elle est ouverte : recoupe alors leurs étiquettes, chacune en montrant une partie, pour en donner le nom entier, sans en oublier un mot (« Haut- », « Clos », « Vieux »). caseSize : le nombre de bouteilles qu'elle contient, seulement s'il est écrit sur la caisse (« 6 x 75 cl », « 12 bouteilles », « 6 btl »), ou si ses bouteilles sont debout et que toutes se comptent ; sinon null. Des bouteilles couchées en cachent d'autres dessous : null. Ne le déduis jamais de la taille ni de la forme de la caisse, ni de l'usage. Sur une caisse fermée, mets labelTraits à null. Pour une bouteille, isCase=false et caseSize=null.`

  const scanLabel = async (
    imageBuffer: Buffer,
    language: ScanLanguage,
    description?: BottleDescription,
  ): Promise<ScanResult> => {
    const prompt = `Analyse cette image d'étiquette de boisson alcoolisée et extrais fidèlement les informations visibles.\n\nÉTAPE 0 — Détermine recognized : mets recognized=false et name="" si l'image n'est PAS une étiquette ni une caisse de boisson identifiable (aucune étiquette lisible, objet quelconque, photo floue ou illisible). Sinon mets recognized=true et poursuis. Ne mets recognized=false que si tu ne peux vraiment rien identifier.\n\n${extractionSteps(language, false)}\n\n${CASE_RULE}\n\n${LABEL_STEP}`
    // What the photographer typed alongside goes last: the label comes first,
    // the text fills what it does not show and settles what it leaves unclear.
    const complement = description
      ? `\n\nLa personne qui a pris la photo a ajouté ce texte. Tiens-en compte : il complète l'étiquette et fait foi pour ce qu'elle ne montre pas ou montre mal (y compris un prix ou un degré d'alcool s'il est indiqué). « ${description} »`
      : ''

    const response = await callGemini(
      VISION_API_URL,
      {
        contents: [
          {
            parts: [
              { inline_data: { mime_type: 'image/jpeg', data: imageBuffer.toString('base64') } },
              { text: prompt + complement },
            ],
          },
        ],
        generationConfig: EXTRACTION_CONFIG,
      },
      VISION_TIMEOUT_MS,
    )

    logUsage('vision', response.usageMetadata)
    const text = responseTextOf(response)
    if (!text) throw new Error('Gemini did not return structured wine data')
    return parseScanResponse(text, jpegRatio(imageBuffer))
  }

  // One grounded call for a typed description: identifies the bottle and
  // enriches price, grape varieties and drinking window in a single round-trip.
  const identifyFromText = async (
    description: BottleDescription,
    language: ScanLanguage,
    webSearch: boolean,
  ): Promise<ScanResult> => {
    const prompt = `Identifie et enrichis la boisson alcoolisée désignée par ce texte, écrit par quelqu'un qui décrit une bouteille sans la photographier : « ${description} ».

${webSearch ? 'Utilise la recherche web' : 'Sers-toi de tes connaissances, sans rien inventer,'} pour vérifier le producteur, l'appellation, la région, le pays, les cépages, le degré d'alcool, la fenêtre de garde et le prix moyen actuel en euros. Si le texte donne déjà un prix ou un degré, conserve-le.

ÉTAPE 0 — Détermine recognized : mets recognized=false et name="" si le texte ne désigne aucune boisson identifiable (texte sans rapport, trop vague pour nommer une bouteille). Sinon mets recognized=true et poursuis.

${extractionSteps(language, true)}

Mets labelTraits à null : sans photo, l'allure de l'étiquette est inconnue.

Réponds UNIQUEMENT avec un objet JSON strict (sans markdown, sans commentaire) respectant exactement ces clés :
{
  "recognized": boolean,
  "name": string,
  "beverageType": "wine" | "spirit" | "beer" | "sake" | "cider" | "other",
  "subtype": string | null,
  "alcoholContent": number | null,
  "domain": string | null,
  "vintage": integer | null,
  "appellation": string | null,
  "cuvee": string | null,
  "region": string | null,
  "country": string | null,
  "color": "red" | "white" | "rosé" | null,
  "grapeVarieties": string[],
  "classification": string | null,
  "drinkFrom": integer | null,
  "drinkUntil": integer | null,
  "estimatedPrice": number | null,
  "labelTraits": null
}`

    for (let attempt = 0; attempt < 2; attempt++) {
      const response = await callGemini(
        SEARCH_API_URL,
        {
          contents: [{ parts: [{ text: prompt }] }],
          ...(webSearch ? { tools: [{ google_search: {} }] } : {}),
          generationConfig: { thinkingConfig: { thinkingLevel: 'LOW' } },
        },
        IDENTIFY_TIMEOUT_MS,
      )
      logUsage('enrichment', response.usageMetadata)
      const text = responseTextOf(response)
      if (!text) continue
      try {
        return withoutPhoto(parseScanResponse(text))
      } catch (error) {
        if (attempt === 0) {
          logger.info('identify response unparseable, retrying', { error })
          continue
        }
        throw error
      }
    }
    throw new Error('Gemini did not return structured wine data')
  }

  const enrichWithSearch = async (
    input: EnrichBeverageInput,
    language: ScanLanguage,
  ): Promise<{ result: EnrichResult; searched: boolean }> => {
    const details = [
      input.name,
      input.domain,
      input.cuvee,
      input.color ? COLOR_LABELS[input.color] : null,
      input.subtype,
      input.vintage ? `millésime ${input.vintage}` : null,
      input.appellation,
      input.classification,
      input.region,
      input.country,
      input.alcoholContent !== undefined ? `${input.alcoholContent}% vol` : null,
      input.grapeVarieties && input.grapeVarieties.length > 0
        ? `cépages : ${input.grapeVarieties.join(', ')}`
        : null,
    ]
      .filter(Boolean)
      .join(', ')

    const noteLine = input.description
      ? `\nNote complémentaire de l'utilisateur (à respecter pour identifier la bonne cuvée) : « ${input.description} »`
      : ''

    // The structured subtype the enrichment may fill: only the values valid for
    // this beverage type are offered to the model.
    const subtypeField = `  "subtype": string ou null (sous-type, uniquement parmi : ${SUBTYPES_BY_BEVERAGE[input.beverageType].join(', ')}),`

    const wineFields = `${subtypeField}
  "drinkFrom": integer ou null (année à partir de laquelle boire),
  "drinkUntil": integer ou null (année limite pour le boire),
  "grapeVarieties": string[] ou null (cépages principaux),
  "classification": string ou null (classification officielle),
  "appellation": string ou null (appellation),
  "cuvee": string ou null (nom propre de cet embouteillage, sans le producteur ni l'appellation),`

    const otherFields = subtypeField

    // The producer is asked of every beverage type: a label that only shows a
    // brand still has an estate, a distillery or a brewery behind it.
    const producerField = `  "domain": string ou null (producteur : domaine, distillerie, brasserie ou kura, sans la cuvée ni l'appellation),`

    const prompt = `Recherche des informations sur ce ${BEVERAGE_LABELS[input.beverageType]} : ${details}.${noteLine}

Donne-moi les informations suivantes au format JSON strict (sans markdown, sans commentaire, juste le JSON) :
{
  "estimatedPrice": number ou null (prix moyen actuel en euros),
  "alcoholContent": number ou null (degré d'alcool en % vol),
${producerField}
${input.beverageType === 'wine' ? wineFields : otherFields}
  "region": string ou null (région de production),
  "country": string ou null (pays)
}

Toutes les valeurs textuelles doivent être en ${LANGUAGE_NAMES[language]} (noms de pays, régions, cépages, etc.).
Utilise les données les plus récentes disponibles sur le web. Si tu ne trouves pas une information, mets null.`

    // True once Google answered, whatever the answer was worth: that is when it
    // counts the searches.
    let searched = false
    for (let attempt = 0; attempt < 2; attempt++) {
      try {
        const response = await callGemini(
          SEARCH_API_URL,
          {
            contents: [{ parts: [{ text: prompt }] }],
            tools: [{ google_search: {} }],
            generationConfig: { thinkingConfig: { thinkingLevel: 'LOW' } },
          },
          SEARCH_TIMEOUT_MS,
        )
        searched = true
        logUsage('enrichment', response.usageMetadata)
        const text = responseTextOf(response)
        if (!text) return { result: {}, searched }
        return { result: parseEnrichResponse(text), searched }
      } catch (error) {
        if (attempt === 0 && error instanceof SyntaxError) {
          logger.info('enrichment JSON unparseable, retrying', {
            error,
            typed: { name: input.name },
          })
          continue
        }
        const level = modelUnavailable(error) ? 'info' : 'warn'
        logger[level]('enrichment failed', { error, typed: { name: input.name } })
        return { result: {}, searched }
      }
    }
    return { result: {}, searched }
  }

  /** What one 75 cl bottle sells for today, looked up on the web. `reference` is the
   *  last price read: given, the answers stay on one bottling and one format, so the
   *  curve follows the market rather than which shops a search met. The model names
   *  each shop it read a price at and the median is taken here: asked for the median
   *  itself, it answered from 216 to 334 € for one same wine. A lookup that fails throws; one
   *  that finds nothing answers no price. */
  export const marketPriceOf = async (
    beverage: Beverage,
    reference?: EurType,
  ): Promise<EurType | undefined> => {
    const wine = beverage.beverageType === 'wine' ? beverage.wine : undefined
    const details = [
      beverage.name,
      beverage.producer,
      wine?.cuvee,
      wine?.color ? COLOR_LABELS[wine.color] : undefined,
      beverage.subtype,
      wine?.vintage ? `millésime ${wine.vintage}` : undefined,
      wine?.appellation,
      wine?.classification,
      beverage.region,
      beverage.country,
      beverage.alcoholContent !== undefined ? `${beverage.alcoholContent}% vol` : undefined,
    ]
      .filter(Boolean)
      .join(', ')
    const lastReading =
      reference === undefined
        ? ''
        : `\nLe dernier relevé donnait ${reference} €. Ne t'en écarte que si les prix trouvés le montrent.`
    const response = await callGemini(
      SEARCH_API_URL,
      {
        contents: [
          {
            parts: [
              {
                text: `Cherche le prix de vente actuel de ce ${BEVERAGE_LABELS[beverage.beverageType]} : ${details}.${lastReading}

Relève le prix d'UNE bouteille au format standard (75 cl pour un vin, 70 cl pour un spiritueux), toutes taxes comprises, chez trois à six cavistes ou marchands en ligne européens. C'est exactement cette cuvée : si aucune n'est précisée, la cuvée classique, jamais une cuvée de prestige du même domaine. Ignore les magnums, les lots, les caisses et les enchères. Si ce millésime n'est plus en vente, relève sa cote. N'écris que des prix lus dans les résultats de recherche.

Écris une ligne par marchand : son nom et son prix. Termine par une dernière ligne en JSON strict : { "prices": [number] }, vide si tu n'as rien trouvé.`,
              },
            ],
          },
        ],
        tools: [{ google_search: {} }],
        generationConfig: { thinkingConfig: { thinkingLevel: 'LOW' } },
      },
      SEARCH_TIMEOUT_MS,
    )
    logUsage('enrichment', response.usageMetadata)
    // The shops and the closing JSON may come in separate parts.
    const text = response.candidates?.[0]?.content?.parts?.map((part) => part.text ?? '').join('')
    try {
      return parseMarketPrice(text)
    } catch (error) {
      // The service answered, and billed the search: only the price is missing.
      logger.info('market price answer unreadable', { error })
      return undefined
    }
  }

  // A photo of several bottles: one vision call reads every front label it can
  // see and says where each bottle stands. Nothing is enriched here: the web
  // lookup waits until the reader has ticked the wines they keep. Never cached:
  // two photos of a rack are never the same bytes.
  export const detectBottles = async (
    imageBuffer: Buffer,
    language: ScanLanguage,
  ): Promise<DetectedBottle[]> => {
    if (import.meta.dev && config().scanStub) return STUBBED_BOTTLES
    const prompt = `Cette photo montre plusieurs bouteilles de boissons alcoolisées (une caisse, une étagère, un casier, une table). Repère chaque bouteille dont l'étiquette principale est tournée vers l'objectif, de gauche à droite puis de haut en bas, au plus ${MAX_BOTTLES_PER_PHOTO}. Ignore une bouteille vue de dos, couchée sans étiquette visible ou coupée par le bord au point de n'en rien voir.

Commence par les caisses de vin, fermées ou ouvertes : si des bouteilles sont couchées entre les parois d'un emballage en bois ou en carton, c'est lui l'entrée, même s'il occupe toute la photo. Une caisse est UNE entrée, dont box_2d englobe la caisse entière : ses bouteilles visibles n'ont pas d'entrée à elles. Un emballage ouvert qui mélange plusieurs vins n'est pas une caisse : liste ses bouteilles une à une.

Pour chaque bouteille, donne box_2d : son cadre [ymin, xmin, ymax, xmax] sur une grille de 0 à 1000, qui englobe la bouteille entière, goulot compris. Puis lis son étiquette comme si elle était seule.

Deux bouteilles identiques (même vin, même millésime) sont deux entrées distinctes, chacune avec son propre cadre, et la même lecture d'étiquette.

ÉTAPE 0 — recognized : true si l'étiquette se lit assez pour nommer la boisson, false sinon (floue, trop petite, masquée). Une bouteille illisible reste dans la liste avec recognized=false, name="" et son cadre.

${extractionSteps(language, false)}

${CASE_RULE}

${LABEL_STEP}`

    const response = await callGemini(
      VISION_API_URL,
      {
        contents: [
          {
            parts: [
              {
                inline_data: {
                  mime_type: 'image/jpeg',
                  data: imageBuffer.toString('base64'),
                },
              },
              { text: prompt },
            ],
          },
        ],
        generationConfig: DETECTION_CONFIG,
      },
      DETECTION_TIMEOUT_MS,
    )
    logUsage('vision', response.usageMetadata)
    const text = responseTextOf(response)
    if (!text) throw new Error('Gemini did not return the bottles of the photo')
    return parseDetectionResponse(text, jpegRatio(imageBuffer)).slice(0, MAX_BOTTLES_PER_PHOTO)
  }

  // The single-label schema, one per bottle, each with its box first so the
  // model commits to a bottle before reading it.
  const DETECTION_CONFIG = {
    ...EXTRACTION_CONFIG,
    responseSchema: {
      type: 'object',
      properties: {
        bottles: {
          type: 'array',
          items: {
            ...EXTRACTION_CONFIG.responseSchema,
            properties: {
              box_2d: {
                type: 'array',
                items: { type: 'integer' },
                description: 'Cadre de la bouteille [ymin, xmin, ymax, xmax], grille 0 à 1000',
              },
              ...EXTRACTION_CONFIG.responseSchema.properties,
            },
            required: ['box_2d', ...EXTRACTION_CONFIG.responseSchema.required],
            propertyOrdering: ['box_2d', ...EXTRACTION_CONFIG.responseSchema.propertyOrdering],
          },
        },
      },
      required: ['bottles'],
    },
  }

  // Two wines of the stubbed label and one unreadable bottle: enough for an
  // end-to-end run to see a gathered line and a line to name.
  const STUBBED_BOTTLES: DetectedBottle[] = [
    {
      label: STUBBED_LABEL,
      box: { x: 0.05, y: 0.2, width: 0.25, height: 0.7 },
    },
    {
      label: STUBBED_LABEL,
      box: { x: 0.35, y: 0.2, width: 0.25, height: 0.7 },
    },
    {
      label: { recognized: false, name: '', beverageType: 'wine' },
      box: { x: 0.68, y: 0.2, width: 0.25, height: 0.7 },
    },
  ]

  const toEnrichInput = (
    scanResult: ScanResult,
    description?: BottleDescription,
  ): EnrichBeverageInput => ({
    name: scanResult.name,
    beverageType: scanResult.beverageType,
    color: scanResult.color,
    subtype: scanResult.subtype,
    domain: scanResult.domain,
    cuvee: scanResult.cuvee,
    vintage: scanResult.vintage,
    appellation: scanResult.appellation,
    region: scanResult.region,
    country: scanResult.country,
    classification: scanResult.classification,
    alcoholContent: scanResult.alcoholContent,
    grapeVarieties: scanResult.grapeVarieties,
    description,
  })

  export const mergeEnrichment = (scanResult: ScanResult, enriched: EnrichResult): ScanResult => ({
    ...scanResult,
    // What was read directly off the bottle (or explicitly typed by the user,
    // such as a purchase price or ABV) wins; the web fills blanks and provides
    // market/cellar metadata (price, drinking window, grape varieties, region).
    domain: scanResult.domain ?? enriched.domain,
    cuvee: scanResult.cuvee ?? enriched.cuvee,
    alcoholContent: scanResult.alcoholContent ?? enriched.alcoholContent,
    // A price of zero is a lookup that found nothing, never a free bottle.
    estimatedPrice: scanResult.estimatedPrice || enriched.estimatedPrice,
    subtype: retainedSubtype(scanResult.beverageType, enriched.subtype ?? scanResult.subtype),
    drinkFrom: enriched.drinkFrom ?? scanResult.drinkFrom,
    drinkUntil: enriched.drinkUntil ?? scanResult.drinkUntil,
    grapeVarieties:
      enriched.grapeVarieties && enriched.grapeVarieties.length > 0
        ? enriched.grapeVarieties
        : scanResult.grapeVarieties,
    region: enriched.region ?? scanResult.region,
    country: enriched.country ?? scanResult.country,
    classification: enriched.classification ?? scanResult.classification,
    appellation: enriched.appellation ?? scanResult.appellation,
  })

  // Every detail the lookup is asked with, so an answer is only shared between
  // bottles described the same way.
  export const enrichmentCacheKey = (input: EnrichBeverageInput): ImageHashType =>
    hashInput([
      ENRICH_KEY_PREFIX,
      normalizeSegment(input.beverageType),
      normalizeSegment(input.name),
      normalizeSegment(input.domain),
      normalizeSegment(input.cuvee),
      normalizeSegment(input.color),
      normalizeSegment(input.vintage),
      normalizeSegment(input.appellation),
      normalizeSegment(input.subtype),
      normalizeSegment(input.classification),
      normalizeSegment(input.region),
      normalizeSegment(input.country),
      normalizeSegment(input.alcoholContent),
      normalizeSegment(input.grapeVarieties?.join(', ')),
    ])

  // An image alone hashes exactly as it always has, so the entries cached
  // before descriptions existed keep being hit. Each further piece is fed
  // after a NUL separator, so "ab" + "c" and "a" + "bc" stay two keys.
  const hashInput = ([first, ...rest]: [Buffer | string, ...string[]]): ImageHashType => {
    const hash = createHash('sha256').update(first)
    for (const piece of rest) hash.update('\u0000').update(piece)
    return ImageHash(hash.digest('hex'))
  }
}
