#!/usr/bin/env bun
/**
 * Lists where the design board draws a component otherwise than the app: the
 * literal colours, the font sizes and the boolean variants of each component changed
 * since the last pass over the board, against the artboards that draw it. It reports
 * and never corrects nor fails a run: CSS and SwiftUI differ on purpose in places.
 *
 *   bun scripts/board-drawings.ts <folder> --since <commit>
 *
 * `<folder>` holds the board's HTML files, read through the Artifact tool, and
 * `<commit>` is the one the last pass read. Only what changed in `Shared/Components` and
 * in the `components/` of the features is compared. An artboard says what it draws on the
 * element that holds it: `data-component="PriceTag"`, with `data-variant="fullWidth"` for
 * the variants that are on. A shared component no artboard names is listed as not found;
 * those of the features are many, and only counted. Neither is ever taken for right.
 */
import { basename, join, resolve } from 'node:path'
import { parseArgs } from 'node:util'
import { Glob } from 'bun'

const app = 'Vinarium'
const root = join(import.meta.dir, '..')

const { positionals, values } = parseArgs({
  args: process.argv.slice(2),
  options: { since: { type: 'string' } },
  allowPositionals: true,
})
const [folder] = positionals
if (!folder || !values.since) {
  console.error('Usage: bun scripts/board-drawings.ts <folder> --since <commit>')
  process.exit(2)
}

const git = (...args: string[]) => {
  const { exitCode, stdout, stderr } = Bun.spawnSync(['git', ...args], { cwd: root })
  if (exitCode === 0) return stdout.toString()
  // An unknown commit is not "nothing changed".
  console.error(stderr.toString().trim())
  process.exit(2)
}
const since = git('rev-parse', '--verify', '--end-of-options', `${values.since}^{commit}`).trim()
const shared = `ios/${app}/Shared/Components/`
const changed = git(
  ...['diff', '--name-only', '--diff-filter=d', '-z', since, 'HEAD', '--'],
  shared,
  `:(glob)ios/${app}/Features/*/components/**`,
)
  .split('\0')
  .filter((path) => path.endsWith('.swift'))
if (changed.length === 0) {
  console.log(`No component changed since ${since.slice(0, 8)}`)
  process.exit(0)
}

type Drawing = { colours: Set<string>; sizes: Set<string>; variants: Set<string> }
const drawing = (): Drawing => ({ colours: new Set(), sizes: new Set(), variants: new Set() })
const all = (text: string, pattern: RegExp) =>
  [...text.matchAll(pattern)].map((match) => match[1] as string)

/** `#abc` and `AABBCC` as `#AABBCC`: an alpha says how much, not which colour. */
const colour = (hex: string) => {
  const digits = hex.length < 6 ? [...hex].map((digit) => digit + digit).join('') : hex
  return `#${digits.slice(0, 6).toUpperCase()}`
}

const inSwift = (source: string): Drawing => {
  // The previews draw on grounds of their own.
  const code = source.replace(/\/\/.*$/gm, '').replace(/^#Preview\b[\s\S]*/m, '')
  return {
    colours: new Set(all(code, /(?:\b0x|"#)([\da-f]{6})\b/gi).map(colour)),
    sizes: new Set(all(code, /\.(?:system|custom)\([^)\n]*?\bsize:\s*(\d+(?:\.\d+)?)\s*[,)]/g)),
    variants: new Set(
      all(code, /^ {4}(?:var|let) (\w+)(?::\s*Bool\b(?!\s*\{)|\s*=\s*(?:true|false)\b)/gm),
    ),
  }
}

const HEX = /#([\da-f]{8}|[\da-f]{6}|[\da-f]{3,4})\b/gi
const FONT_SIZE = /\bfont(?:-size)?:[^;"}]*?\b(\d+(?:\.\d+)?)px/gi
/** The component each marked element of an artboard draws, with what its styles say. */
const inArtboard = (html: string) => {
  const rules = all(html, /<style\b[^>]*>([\s\S]*?)<\/style>/gi).flatMap((sheet) =>
    [...sheet.matchAll(/([^{}]+)\{([^{}]*)\}/g)].map(([, selector = '', style = '']) => ({
      classes: all(selector, /\.([\w-]+)/g),
      style,
    })),
  )
  const drawn = new Map<string, Drawing>()
  const open: Drawing[] = []
  const add = (into: Drawing, style: string) => {
    for (const hex of all(style, HEX)) into.colours.add(colour(hex))
    for (const size of all(style, FONT_SIZE)) into.sizes.add(size)
  }
  new HTMLRewriter()
    .on('[data-component]', {
      element: (element) => {
        const name = element.getAttribute('data-component') as string
        const into = drawn.get(name) ?? drawing()
        drawn.set(name, into)
        for (const variant of (element.getAttribute('data-variant') ?? '').split(/\s+/))
          if (variant) into.variants.add(variant)
        open.push(into)
        if (element.canHaveContent) element.onEndTag(() => void open.pop())
      },
    })
    .on('*', {
      element: (element) => {
        const into = open.at(-1)
        if (!into) return
        for (const [name, value] of element.attributes)
          if (name === 'style') add(into, value)
          else if (name === 'fill' || name === 'stroke' || name === 'stop-color')
            for (const hex of all(value, HEX)) into.colours.add(colour(hex))
        const own = new Set((element.getAttribute('class') ?? '').split(/\s+/))
        for (const { classes, style } of rules)
          if (classes.length > 0 && classes.every((name) => own.has(name))) add(into, style)
        if (!element.canHaveContent && element.hasAttribute('data-component')) open.pop()
      },
    })
    .transform(html)
  return drawn
}

const files = [...new Glob('**/*.html').scanSync(resolve(folder))].sort()
if (files.length === 0) {
  console.error(`No HTML file under ${folder}`)
  process.exit(2)
}
const artboards = await Promise.all(
  files.map(async (file) => ({
    file,
    drawn: inArtboard(await Bun.file(join(folder, file)).text()),
  })),
)

const KINDS = [
  ['colour', 'colours'],
  ['font size', 'sizes'],
  ['variant', 'variants'],
] as const
let gaps = 0
let unfound = 0
let unnamed = 0
for (const path of changed) {
  const name = basename(path, '.swift')
  const code = inSwift(git('show', `HEAD:${path}`))
  const holders = artboards.filter(({ drawn }) => drawn.has(name))
  if (holders.length === 0) {
    if (!path.startsWith(shared)) {
      unnamed++
      continue
    }
    unfound++
    console.log(`${name}: artboards not found`)
    continue
  }
  for (const { file, drawn } of holders)
    for (const [label, kind] of KINDS) {
      const board = (drawn.get(name) as Drawing)[kind]
      const other = [...board].filter((value) => !code[kind].has(value))
      // Colours and sizes the code takes from the system have no literal to compare.
      if (other.length === 0 || (kind !== 'variants' && code[kind].size === 0)) continue
      gaps++
      const said = [...code[kind]].join(' ') || 'none'
      console.log(`${name}: ${label}, code ${said}, board ${other.join(' ')}, ${file}`)
    }
  const shown = new Set(holders.flatMap(({ drawn }) => [...(drawn.get(name) as Drawing).variants]))
  for (const variant of code.variants)
    if (!shown.has(variant)) {
      gaps++
      console.log(`${name}: variant, code ${variant}, board none, no artboard shows it`)
    }
}
console.log(
  `${gaps} gap(s), ${unfound} shared component(s) not found, ` +
    `${unnamed} of the features that no artboard names, ` +
    `of ${changed.length} changed since ${since.slice(0, 8)}`,
)
