#!/usr/bin/env bun
/**
 * Lists the texts of the design board the app no longer says: each visible text of
 * the production artboards, looked up in the app's string catalogue. It reports and
 * never corrects nor fails a run: a text may be a design validated and not built yet.
 *
 *   bun scripts/board-texts.ts <folder> [--skip <glob>]...
 *
 * `<folder>` holds the board's HTML files, read through the Artifact tool. `--skip`
 * leaves files out (the prototyping zone, the archived variants). Sample content (a
 * title, a name, a price of an example) is left out by a `data-sample` attribute on
 * the element that holds it. A string with a value (`%@`, `%lld`) matches whatever
 * the board shows in its place.
 */
import { join, resolve } from 'node:path'
import { parseArgs } from 'node:util'
import { Glob } from 'bun'

const app = 'Vinarium'

const { positionals, values } = parseArgs({
  args: process.argv.slice(2),
  options: {
    skip: { type: 'string', multiple: true, default: [] },
    catalogue: { type: 'string' },
  },
  allowPositionals: true,
})
const [folder] = positionals
if (!folder) {
  console.error('Usage: bun scripts/board-texts.ts <folder> [--skip <glob>]...')
  process.exit(2)
}

const normalized = (text: string) =>
  text
    .replace(/[’‘]/g, "'")
    .replace(/[\s  ]+/g, ' ')
    .trim()
    .toLowerCase()

/** Every value under a catalogue entry: each language, plural and device variation. */
const valuesIn = (node: unknown): string[] =>
  node && typeof node === 'object'
    ? Object.entries(node).flatMap(([key, inner]) =>
        key === 'value' && typeof inner === 'string' ? [inner] : valuesIn(inner),
      )
    : []

const cataloguePath =
  values.catalogue ?? join(import.meta.dir, `../ios/${app}/Resources/Localizable.xcstrings`)
const { strings } = (await Bun.file(cataloguePath).json()) as { strings: Record<string, object> }
const said = new Set<string>()
const patterns: RegExp[] = []
const VALUE = /%(?:\d+\$)?(?:l{0,2}[du]|@|\.?\d*l?f)/
for (const [key, entry] of Object.entries(strings))
  for (const text of [key, ...valuesIn(entry)]) {
    const parts = normalized(text)
      .split(VALUE)
      .map((part) => part.replaceAll('%%', '%'))
    if (parts.length === 1) said.add(parts[0] as string)
    // A string that is only a value would match everything.
    else if (/\p{L}/u.test(parts.join('')))
      patterns.push(
        new RegExp(
          `^${parts.map((part) => part.replace(/[\\^$.*+?()[\]{}|]/g, '\\$&')).join('.+')}$`,
        ),
      )
  }
const isSaid = (text: string) => said.has(text) || patterns.some((pattern) => pattern.test(text))

const ENTITIES: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', nbsp: ' ' }
const decoded = (text: string) =>
  text.replace(/&(?:#(\d+)|#x([\da-f]+)|(\w+));/gi, (whole, decimal, hex, name) => {
    if (decimal) return String.fromCodePoint(Number(decimal))
    if (hex) return String.fromCodePoint(Number.parseInt(hex, 16))
    return ENTITIES[name] ?? whole
  })

/** The texts a reader sees, one per block: bold or a line break does not cut a sentence. */
const textsOf = (html: string): string[] =>
  new HTMLRewriter()
    .on('head, script, style, template, svg, [data-sample], [hidden]', {
      element: (element) => void element.remove(),
    })
    .onDocument({ comments: (comment) => void comment.remove() })
    .transform(html)
    .replace(/<\/?(?:b|strong|em|i|u|a)\b[^>]*>/gi, '')
    .replace(/<br\b[^>]*>/gi, ' ')
    .split(/<[^>]+>/)
    .map((text) => decoded(text).replace(/\s+/g, ' ').trim())
    .filter((text) => /\p{L}{2}/u.test(text))

const skipped = values.skip.map((pattern) => new Glob(pattern))
const files = [...new Glob('**/*.html').scanSync(resolve(folder))]
  .filter((file) => !skipped.some((glob) => glob.match(file)))
  .sort()
if (files.length === 0) {
  console.error(`No HTML file under ${folder}`)
  process.exit(2)
}

let count = 0
for (const file of files) {
  const unknown = [...new Set(textsOf(await Bun.file(join(folder, file)).text()))].filter(
    (text) => !isSaid(normalized(text)),
  )
  if (unknown.length === 0) continue
  count += unknown.length
  console.log(`${file}\n${unknown.map((text) => `  ${text}`).join('\n')}`)
}
console.log(`${count} text(s) the app does not say, in ${files.length} artboard file(s)`)
