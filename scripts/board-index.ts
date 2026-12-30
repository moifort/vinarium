#!/usr/bin/env bun
/**
 * Lists the artboards the design board's index forgot: each `.dc.html` file without a
 * place (`boards`) or a rank (`order`) in `canvas.json`, and the frames of one page that
 * cover each other. Such an artboard exists and nobody sees it on the canvas. It reports
 * and never places anything nor fails a run: a file may be a draft of another session.
 *
 *   bun scripts/board-index.ts <folder> [--skip <glob>]...
 *
 * `<folder>` holds `canvas.json` and every `.dc.html` file beside it, read through the
 * Artifact tool right after the board was written. A component other artboards import
 * (`<dc-import name="…">`) needs no place. `--skip` leaves files out (the prototyping
 * zone, the archived variants).
 */
import { join, resolve } from 'node:path'
import { parseArgs } from 'node:util'
import { Glob } from 'bun'

type Frame = { x: number; y: number; w: number; h: number; page?: string }

const { positionals, values } = parseArgs({
  args: process.argv.slice(2),
  options: { skip: { type: 'string', multiple: true, default: [] } },
  allowPositionals: true,
})
const [given] = positionals
if (!given) {
  console.error('Usage: bun scripts/board-index.ts <folder> [--skip <glob>]...')
  process.exit(2)
}
const folder = resolve(given)
const index = Bun.file(join(folder, 'canvas.json'))
const files = [...new Glob('*.dc.html').scanSync(folder)].sort()
if (!(await index.exists()) || files.length === 0) {
  console.error(`No canvas.json with .dc.html files beside it in ${given}`)
  process.exit(2)
}
const { boards = {}, order = [] } = (await index.json()) as {
  boards?: Record<string, Frame>
  order?: string[]
}

const skipped = values.skip.map((pattern) => new Glob(pattern))
const isKept = (file: string) => !skipped.some((glob) => glob.match(file))

const imported = new Set<string>()
for (const file of files)
  for (const [, name] of (await Bun.file(join(folder, file)).text()).matchAll(
    /<dc-import\b[^>]*?\sname=["']([^"']+)["']/g,
  ))
    imported.add(`${name}.dc.html`)

const ranked = new Set(order)
const forgotten = files
  .filter((file) => isKept(file) && !imported.has(file))
  .flatMap((file) => {
    const lacks = [...(boards[file] ? [] : ['no place']), ...(ranked.has(file) ? [] : ['no rank'])]
    return lacks.length > 0 ? [`${file}: ${lacks.join(', ')}`] : []
  })

const placed = Object.entries(boards).filter(([file]) => isKept(file))
// A board without a page sits on the first one, whose id the index names or not.
const FIRST_PAGE = 'page-1'
const covers = ([, a]: [string, Frame], [, b]: [string, Frame]) =>
  (a.page ?? FIRST_PAGE) === (b.page ?? FIRST_PAGE) &&
  a.x < b.x + b.w &&
  b.x < a.x + a.w &&
  a.y < b.y + b.h &&
  b.y < a.y + a.h
const overlaps = placed.flatMap((one, at) =>
  placed
    .slice(at + 1)
    .filter((other) => covers(one, other))
    .map((other) => `${one[0]} and ${other[0]}: one covers the other`),
)

for (const line of [...forgotten, ...overlaps]) console.log(line)
console.log(
  `${forgotten.length} artboard(s) the index forgot, ${overlaps.length} overlap(s), in ${files.length} file(s)`,
)
