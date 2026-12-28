#!/usr/bin/env bun
/**
 * Turns the iOS string catalogue into the table the Android app reads. The catalogue is the single
 * source of the copy: Android looks a sentence up by the very same French key (`L("Alcools")`), so
 * a translation added for iOS reaches Android at the next run.
 *
 *   bun scripts/android-strings.ts           # writes android/app/src/main/assets/strings.json
 *   bun scripts/android-strings.ts --check   # fails when an Android screen's string is missing
 */
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { Glob } from 'bun'

type Form = { stringUnit: { value: string } }
type Localization = {
  stringUnit?: { value: string }
  variations?: { plural?: Record<string, Form> }
}
type Catalogue = { strings: Record<string, { localizations?: Record<string, Localization> }> }

const root = join(import.meta.dir, '..')
const assets = join(root, 'android/app/src/main/assets')
const languages = ['fr', 'en', 'de', 'es', 'it', 'ja', 'pt']
const read = (path: string) => JSON.parse(readFileSync(path, 'utf8'))

const renderingOf = ({ stringUnit, variations }: Localization) =>
  variations?.plural
    ? Object.fromEntries(
        Object.entries(variations.plural).map(([category, form]) => [
          category,
          form.stringUnit.value,
        ]),
      )
    : stringUnit?.value

if (process.argv.includes('--check')) {
  const known = {
    ...read(join(assets, 'strings.json')),
    ...read(join(assets, 'strings.android.json')),
  }
  const untranslated = Object.entries<Record<string, unknown>>(
    read(join(assets, 'strings.android.json')),
  ).flatMap(([key, forms]) =>
    languages
      .filter((language) => language !== 'fr' && !forms[language])
      .map((l) => `${l}: ${key}`),
  )
  if (untranslated.length > 0) {
    console.error(`Android sentences without a translation:\n  ${untranslated.join('\n  ')}`)
    process.exit(1)
  }
  const sources = join(root, 'android/app/src/main/java')
  const missing = [...new Glob('**/*.kt').scanSync(sources)].flatMap((file) =>
    [...readFileSync(join(sources, file), 'utf8').matchAll(/\bL\(\s*("(?:[^"\\]|\\.)*")/g)]
      // `\\$` and `\\'` are Kotlin's own escapes: JSON has none.
      .map((match) => JSON.parse((match[1] ?? '""').replace(/\\([$'])/g, '$1')) as string)
      .filter((key) => !(key in known))
      .map((key) => `${file}: ${key}`),
  )
  if (missing.length > 0) {
    console.error(`Strings no table holds:\n  ${missing.join('\n  ')}`)
    process.exit(1)
  }
  console.log('Every Android string is in a table.')
} else {
  const catalogue: Catalogue = read(join(root, 'ios/Vinarium/Resources/Localizable.xcstrings'))
  const table = Object.fromEntries(
    Object.entries(catalogue.strings)
      .sort(([a], [b]) => (a < b ? -1 : 1))
      .map(([key, { localizations = {} }]) => [
        key,
        Object.fromEntries(
          languages.flatMap((language) => {
            const localization = localizations[language]
            const rendering = localization && renderingOf(localization)
            // The key is its own French.
            return rendering === undefined || (language === 'fr' && rendering === key)
              ? []
              : [[language, rendering]]
          }),
        ),
      ]),
  )
  writeFileSync(join(assets, 'strings.json'), `${JSON.stringify(table, null, 1)}\n`)
  console.log(`${Object.keys(table).length} strings written.`)
}
