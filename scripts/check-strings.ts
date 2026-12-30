#!/usr/bin/env bun
/**
 * Keeps the iOS string catalogue whole: every string the app shows has its six translations.
 *
 * The strings are written in French in the Swift code, which is both the catalogue's source
 * language and the app's development region: a key is its own French and needs no entry of its
 * own. A string missing from the catalogue shows in French to everyone, and nothing else says so.
 *
 * Reads what the compiler extracted from the last build (`.stringsdata`, under the derived data
 * given), so a string added to the code and absent from the catalogue is caught too. A name or a
 * format that reads the same everywhere ("Cognac", "%lld / %lld") carries
 * `"shouldTranslate": false`.
 *
 *   bun scripts/check-strings.ts <derived-data>           # check, as CI does
 *   bun scripts/check-strings.ts <derived-data> --write   # sync the catalogue in place
 */
import { copyFile, mkdtemp, readFile, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { basename, join } from 'node:path'
import { $, Glob } from 'bun'

const product = 'Vinarium.build'
const path = join(import.meta.dir, '../ios/Vinarium/Resources/Localizable.xcstrings')
const languages = ['en', 'de', 'es', 'it', 'ja', 'pt']

/** The Swift files whose strings no reader sees, each with why. */
const LEFT_OUT: Record<string, string> = {
  'DebugGallery.swift': 'debug builds only',
  'DebugLabelMatch.swift': 'debug builds only',
}

type Entry = {
  extractionState?: string
  shouldTranslate?: boolean
  localizations?: Record<string, unknown>
}
type Catalogue = { sourceLanguage: string; strings: Record<string, Entry>; version: string }

const [derivedData, ...flags] = process.argv.slice(2)
if (!derivedData) throw new Error('Usage: bun scripts/check-strings.ts <derived-data> [--write]')

const extracted = (
  await Array.fromAsync(
    new Glob(`**/*-iphone*/${product}/**/*.stringsdata`).scan({ cwd: derivedData, absolute: true }),
  )
).filter((file) => !LEFT_OUT[`${basename(file, '.stringsdata')}.swift`])
if (extracted.length === 0)
  throw new Error(`No ${product} strings under ${derivedData}: build the app first`)

// The sync runs on a copy: a check must not touch the working tree. The copy keeps the
// catalogue's name, which is the table its strings are filed under.
const synced = join(await mkdtemp(join(tmpdir(), 'vinarium-strings-')), basename(path))
await copyFile(path, synced)
await $`xcrun xcstringstool sync ${synced} --stringsdata ${extracted}`.quiet()

const before: Catalogue = JSON.parse(await readFile(path, 'utf8'))
const after: Catalogue = JSON.parse(await readFile(synced, 'utf8'))
const said = Object.entries(after.strings).filter(([, entry]) => entry.extractionState !== 'stale')
const keys = new Set(said.map(([key]) => key))

const untranslated = said.flatMap(([key, { shouldTranslate, localizations = {} }]) => {
  const absent = languages.filter((language) => !localizations[language])
  return shouldTranslate === false || absent.length === 0
    ? []
    : [`${JSON.stringify(key)}: ${absent.join(', ')}`]
})
const unknown = [...keys].filter((key) => !before.strings[key]).map((key) => JSON.stringify(key))
const unused = Object.keys(before.strings)
  .filter((key) => !keys.has(key))
  .map((key) => JSON.stringify(key))

if (flags.includes('--write')) {
  const synchronised = { ...after, strings: Object.fromEntries(said) }
  await writeFile(path, JSON.stringify(synchronised, null, 2))
  console.log(`Catalogue synced: ${unknown.length} added, ${unused.length} dropped.`)
}

const report = (title: string, lines: string[]) =>
  lines.length > 0 && console.error(`${title}:\n${lines.map((line) => `  ${line}`).join('\n')}`)

report('Strings without a translation', untranslated)
if (!flags.includes('--write')) {
  report('Strings the catalogue does not hold, --write adds them', unknown)
  report('Strings the code no longer says, --write drops them', unused)
}
if (untranslated.length > 0 || (!flags.includes('--write') && unknown.length + unused.length > 0))
  process.exit(1)
console.log(`Every string has its translations (${keys.size}).`)
