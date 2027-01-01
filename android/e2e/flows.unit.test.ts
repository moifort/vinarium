import { describe, expect, test } from 'bun:test'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'

// What the phone is not needed for: a flow that does not parse, calls a missing file, or looks for a
// text the app no longer says fails here, on the pull request, not at night on the Pixel.

const FLOWS = join(import.meta.dir, 'flows')
const ASSETS = join(import.meta.dir, '../app/src/main/assets')

// What the flows type, what the stubbed scan reads (`STUBBED_LABEL`) and the figures they expect: the
// values that fill the holes of the app's sentences.
const TYPED = ['Vin Test Nominal', 'Placard', 'Garage', 'Marie Dupont', 'Jean', 'Camille', 'Excellent', '2040']
// A wine's name is read alone, but on a card of the cave, before its year, place and price
// (CaveRailCard.kt), in a slot of the move sheet, after it (BottleMovePage.kt), in the home's
// activity, before its year (CellarActivityRow.kt). The place of a bottle is spoken on its page
// (CellarStockTile.kt).
const CARDS = [
  'Château Vinarium, 2020, 01, €42',
  'Château Vinarium, 2020, 02, €42',
  'Vin Test Nominal, 2020, 01, €42',
  'A01, Château Vinarium',
  'B02, Château Vinarium',
  'Château Vinarium 2020',
  'Vin Test Nominal 2020',
  'Cave, 1 bouteille, A1',
  'Cave, 1 bouteille, B2',
]
const SLOTS = ['A1', 'B1', 'A01', 'A02', 'B01', 'B02']
const FIGURES = ['0', '1', '2', '3', '4', '5', '46']
// Read beside the app's copy: the stubbed label, a model of the catalogue of coolers, a stepper's two
// ends, a line that joins two sentences, a version of the release notes, an invitation code, the
// exported file.
const READ = [
  'Château Vinarium',
  'Cuvée du Cellier',
  'Cuvée du Domaine',
  'Bordeaux',
  'Candy CCVB 15/1',
  ...['1', '2', '3', '4', '5'].map((rows) => `Rangées, ${rows}`),
  'Supprimer, Marie Dupont',
  '2025 à 2040',
  'Garde, 2025 – 2040',
  '1 en cave · 2 hors cave',
  '1.10',
  'K7M2QX',
  'vinarium-e2e.json',
  'Accepter et partager',
  '${PROD_ACCOUNT}',
]
const DATA = [...TYPED, ...CARDS, ...SLOTS, ...FIGURES, ...READ]

const files = readdirSync(FLOWS, { recursive: true, encoding: 'utf8' })
  .filter((file) => file.endsWith('.yaml'))
  .map((file) => join(FLOWS, file))

type Command = string | Record<string, unknown>
type Selector = string | Record<string, unknown>

const commandsOf = (file: string) => {
  const documents = Bun.YAML.parse(readFileSync(file, 'utf8')) as unknown
  if (!Array.isArray(documents) || !Array.isArray(documents[1]))
    throw new Error(`${relative(FLOWS, file)}: a header, then a list of commands`)
  return documents[1] as Command[]
}

const LOOKING = ['tapOn', 'assertVisible', 'assertNotVisible']
const WAITING = ['visible', 'notVisible', 'element']
const RELATIVE = ['above', 'below', 'leftOf', 'rightOf']

/** The texts a selector looks for: its own, and those of the elements it stands beside. */
const textsOf = (selector: Selector): string[] =>
  typeof selector === 'string'
    ? [selector]
    : [
        ...(typeof selector.text === 'string' ? [selector.text] : []),
        ...RELATIVE.flatMap((side) =>
          side in selector ? textsOf(selector[side] as Selector) : [],
        ),
      ]

const looked = (command: Command): string[] => {
  if (typeof command === 'string') return []
  const [name, value] = Object.entries(command)[0]
  if (LOOKING.includes(name)) return textsOf(value as Selector)
  if (typeof value !== 'object' || value === null) return []
  const options = value as Record<string, Selector>
  if (Array.isArray(options.commands)) return (options.commands as Command[]).flatMap(looked)
  return WAITING.flatMap((option) => (option in options ? textsOf(options[option]) : []))
}

/** The launches nothing waits for. The next gesture would then reach an app still opening, and a
 *  "back" uncover the owner's own Vinarium, on the same phone, where the journey would go on. */
const unwaitedLaunches = (commands: Command[]): Command[] =>
  commands.filter((command, index) => {
    const name = typeof command === 'string' ? command : Object.keys(command)[0]
    return name === 'launchApp' && !waitsForTheApp(commands[index + 1])
  })

const waitsForTheApp = (command: Command | undefined) => {
  if (command === undefined || typeof command === 'string') return false
  const [name, value] = Object.entries(command)[0]
  if (name === 'assertVisible') return true
  if (name === 'extendedWaitUntil') return 'visible' in (value as object)
  // A shared flow waits for its own first screen.
  const [file] = calledBy(command)
  return file !== undefined && WAITS_FIRST.includes(file)
}
const WAITS_FIRST = ['common/start.yaml']

const tabsOf = (command: Command): string[] => {
  const env = typeof command === 'string' ? undefined : (command.runFlow as { env?: object })?.env
  return env ? Object.values(env).map(String) : []
}

const calledBy = (command: Command): string[] => {
  if (typeof command === 'string' || !('runFlow' in command)) return []
  const called = command.runFlow as string | { file?: string; commands?: Command[] }
  if (typeof called === 'string') return [called]
  return [
    ...(called.file ? [called.file] : []),
    ...(Array.isArray(called.commands) ? called.commands.flatMap(calledBy) : []),
  ]
}

type Rendering = string | Record<string, string>
const read = (name: string) =>
  JSON.parse(readFileSync(join(ASSETS, name), 'utf8')) as Record<string, { fr?: Rendering }>
// The French table is keyed by the French text itself, unless a rendering says otherwise.
const copy = Object.entries({ ...read('strings.json'), ...read('strings.android.json') }).flatMap(
  ([key, { fr }]) => (typeof fr === 'object' ? Object.values(fr) : [fr ?? key]),
)

const HOLE = /%(\d+\$)?(@|ll?d)/
const filled = (sentence: string): string[] =>
  HOLE.test(sentence)
    ? DATA.flatMap((value) => filled(sentence.replace(HOLE, () => value)))
    : [sentence]
const said = new Set([...DATA, ...copy.flatMap(filled)])

/** Maestro's own reading of a text: a regular expression for the whole of it, whatever its case. */
const isSaid = (text: string) => {
  const pattern = new RegExp(`^(?:${text})$`, 'is')
  return [...said].some((sentence) => pattern.test(sentence))
}

describe('the Android flows', () => {
  test.each(files.map((file) => [relative(FLOWS, file), file]))(
    '%s looks for texts the app says and calls files that exist',
    (_, file) => {
      const commands = commandsOf(file)
      const texts = commands
        .flatMap((command) => [...looked(command), ...tabsOf(command)])
        .filter((text) => !text.includes('${'))
      expect(texts.filter((text) => !isSaid(text))).toEqual([])
      const called = commands.flatMap(calledBy).map((path) => join(dirname(file), path))
      expect(called.filter((path) => !existsSync(path))).toEqual([])
    },
  )

  test('every launch waits for a screen of the app', () => {
    for (const file of files) expect([file, unwaitedLaunches(commandsOf(file))]).toEqual([file, []])
    const [start] = commandsOf(join(FLOWS, 'common/start.yaml'))
    expect(waitsForTheApp(start)).toBe(true)
  })

  test('a launch nothing waits for is seen', () => {
    const launch = { launchApp: { appId: 'x' } }
    const seen = { extendedWaitUntil: { visible: 'Commencer' } }
    expect(unwaitedLaunches([launch, seen])).toEqual([])
    expect(unwaitedLaunches([seen, launch])).toEqual([launch])
    expect(unwaitedLaunches(['launchApp', { tapOn: 'Retour' }])).toEqual(['launchApp'])
    expect(unwaitedLaunches([launch, 'back', seen])).toEqual([launch])
  })

  test('a text the app does not say is seen', () => {
    expect(isSaid('Mes Vins')).toBe(true)
    expect(isSaid('Placer en A1 .*')).toBe(true)
    expect(isSaid('Mes Bouteilles')).toBe(false)
  })

  test('the build the flows drive is the one the runner installs', () => {
    const gradle = readFileSync(join(import.meta.dir, '../app/build.gradle.kts'), 'utf8')
    const application = /applicationId = "([^"]+)"/.exec(gradle)?.[1]
    const runner = readFileSync(join(import.meta.dir, 'run.sh'), 'utf8')
    expect(runner).toContain(`APP_ID=${application}.e2e\n`)
  })
})
