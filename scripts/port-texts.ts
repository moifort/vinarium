#!/usr/bin/env bun
/**
 * Lists the texts the iOS app shows and the Android one never names: the keys of the
 * string catalogues found in the Swift code and in no Kotlin file, each with the Swift
 * files that show it. A port can be complete commit by commit and still lack one.
 *
 *   bun scripts/port-texts.ts
 *
 * Most differences are wanted (a sentence only iOS says, a screen Android does not have).
 * They are kept with their reason in `android/texts-not-ported.json`:
 *
 *   { "Sign in with Apple": "Google is the only sign-in on Android" }
 *
 * Previews, fixtures, tests and `#if DEBUG` blocks are left out on both sides. The script
 * reports and never fails a run; it stops only when it has nothing to compare.
 */
import { existsSync } from 'node:fs'
import { join } from 'node:path'
import { Glob } from 'bun'

const root = join(import.meta.dir, '..')
const ios = join(root, 'ios/Vinarium')
const android = join(root, 'android/app/src/main')
const EXCEPTIONS = 'android/texts-not-ported.json'

/** Not the app a reader sees. A `BookPreviewSheet.swift` is one of its screens. */
const ASIDE =
  /(?:^|\/)(?:Preview Content|Previews?|PreviewSupport|PreviewData|\w*Fixtures?|\w*Tests?)(?:\/|\.\w+$)/

const HOLE = '￼'
/** A key and a literal say the same text whatever they name their values: `%lld`, `\(count)`, `$count`. */
const plain = (text: string) =>
  text
    .replace(/%(?:\d+\$)?(?:@|l{0,2}[du]|(?:\.\d+)?l?f|s)/g, HOLE)
    .replaceAll('%%', '%')
    .replace(/\s+/g, ' ')
    .trim()

const ESCAPES: Record<string, string> = { n: '\n', t: '\t', r: '\r', '0': '\0' }

type Literal = { text: string; start: number; end: number }
/**
 * The string literals of a Swift or Kotlin source, comments apart, and those written
 * inside an interpolation too. `code` is the source with both blanked, place for place.
 */
const read = (source: string, swift: boolean) => {
  const literals: Literal[] = []
  const text = source.split('')
  const at = (index: number, wanted: string) => source.startsWith(wanted, index)
  const erase = (from: number, to: number) => {
    for (let i = from; i < to; i++) if (text[i] !== '\n') text[i] = ' '
  }

  /** Reads code until `close` at its own depth, or the end. */
  const readCode = (from: number, close?: string): number => {
    const open = close === ')' ? '(' : '{'
    let depth = 0
    let i = from
    while (i < source.length) {
      if (at(i, '//')) {
        const end = source.indexOf('\n', i)
        erase(i, end < 0 ? source.length : end)
        i = end < 0 ? source.length : end
      } else if (at(i, '/*')) {
        let nested = 1
        let j = i + 2
        while (j < source.length && nested > 0) {
          if (at(j, '/*')) nested++
          else if (at(j, '*/')) nested--
          else {
            j++
            continue
          }
          j += 2
        }
        erase(i, j)
        i = j
      } else if (source[i] === '"' || (swift && /^#+"/.test(source.slice(i, i + 8)))) {
        i = readLiteral(i)
      } else if (!swift && /^'(?:\\.[\da-fA-F]*|[^\\'])'/.test(source.slice(i, i + 9))) {
        // A character, which may be a quote.
        i = source.indexOf("'", i + (source[i + 1] === '\\' ? 3 : 2)) + 1
      } else {
        if (close && source[i] === open) depth++
        if (close && source[i] === close && depth-- === 0) return i
        i++
      }
    }
    return i
  }

  const readLiteral = (from: number): number => {
    let hashes = 0
    while (source[from + hashes] === '#') hashes++
    const quote = at(from + hashes, '"""') ? '"""' : '"'
    const end = quote + '#'.repeat(hashes)
    const escape = `\\${'#'.repeat(hashes)}`
    // A Kotlin raw string escapes nothing.
    const escapes = swift || quote === '"'
    let i = from + hashes + quote.length
    let said = ''
    while (i < source.length && !at(i, end)) {
      if (escapes && at(i, escape)) {
        i += escape.length
        const next = source[i] as string
        const unicode = source.slice(i).match(swift ? /^u\{([\da-fA-F]+)\}/ : /^u([\da-fA-F]{4})/)
        if (swift && next === '(') {
          i = readCode(i + 1, ')') + 1
          said += HOLE
        } else if (unicode) {
          said += String.fromCodePoint(Number.parseInt(unicode[1] as string, 16))
          i += unicode[0].length
        } else {
          // A backslash at the end of a line joins it with the next.
          said += next === '\n' ? '' : (ESCAPES[next] ?? next)
          i++
        }
      } else if (!swift && at(i, '${')) {
        i = readCode(i + 2, '}') + 1
        said += HOLE
      } else if (!swift && /^\$[A-Za-z_]/.test(source.slice(i, i + 2))) {
        i += (source.slice(i).match(/^\$\w+/) as RegExpMatchArray)[0].length
        said += HOLE
      } else if (quote === '"' && source[i] === '\n') {
        break
      } else said += source[i++]
    }
    const stop = Math.min(source.length, i + end.length)
    erase(from, stop)
    literals.push({ text: said, start: from, end: stop })
    return stop
  }

  readCode(0)
  literals.sort((a, b) => a.start - b.start)
  return { literals, code: text.join('') }
}

/** The part of the code no reader sees: previews, and what only a debug build holds. */
const unseen = (code: string, swift: boolean): [number, number][] => {
  const ranges: [number, number][] = []
  for (const { index } of code.matchAll(swift ? /#Preview\b/g : /@\w*Previews?\w*/g)) {
    // The block that follows, matched brace by brace. A preview may be a single call, without one.
    const [, next] = code.slice(index).matchAll(/\bfun\b/g)
    const limit = next ? index + next.index : code.length
    let i = code.indexOf('{', index)
    if (i < 0 || i > limit) {
      ranges.push([index, limit])
      continue
    }
    let depth = 0
    do {
      if (code[i] === '{') depth++
      if (code[i] === '}') depth--
      i++
    } while (i < code.length && depth > 0)
    ranges.push([index, i])
  }
  if (!swift) return ranges
  const open: { debug: boolean; from: number }[] = []
  for (const { 0: line, 1: word, 2: condition = '', index } of code.matchAll(
    /^[ \t]*#(if|elseif|else|endif)\b(.*)$/gm,
  )) {
    const block = open.at(-1)
    if (word === 'if') open.push({ debug: condition.trim() === 'DEBUG', from: index })
    else if (block) {
      if (block.debug) ranges.push([block.from, index + line.length])
      block.debug = false
      if (word === 'endif') open.pop()
    }
  }
  return ranges
}

const textsOf = (source: string, swift: boolean): Set<string> => {
  const { literals, code } = read(source, swift)
  const aside = unseen(code, swift)
  const seen = literals.filter(
    ({ start }) => !aside.some(([from, to]) => start >= from && start < to),
  )
  const texts = new Set(seen.map(({ text }) => plain(text)))
  // A sentence cut to fit the line: "one " + "two".
  let run = ''
  seen.forEach(({ text, start }, index) => {
    const before = seen[index - 1]
    const joined = before && /^\s*\+\s*$/.test(code.slice(before.end, start))
    run = joined ? run + text : text
    if (joined) texts.add(plain(run))
  })
  return texts
}

const stop = (why: string): never => {
  console.error(why)
  process.exit(2)
}
const scan = (folder: string, pattern: string) =>
  existsSync(folder)
    ? [...new Glob(pattern).scanSync(folder)].filter((path) => !ASIDE.test(path)).sort()
    : []
const catalogues = scan(ios, '**/*.xcstrings')
const swiftFiles = scan(ios, '**/*.swift')
const kotlinFiles = scan(android, '**/*.kt')
// Nothing to compare is not "nothing forgotten".
if (catalogues.length === 0) stop(`No string catalogue under ${ios}`)
if (kotlinFiles.length === 0) stop(`No Kotlin file under ${android}`)

const keys = new Set<string>()
for (const path of catalogues) {
  const { strings } = (await Bun.file(join(ios, path)).json()) as {
    strings: Record<string, unknown>
  }
  for (const key of Object.keys(strings)) if (/\p{L}/u.test(plain(key))) keys.add(key)
}
const shown = new Map<string, string[]>()
for (const path of swiftFiles)
  for (const text of textsOf(await Bun.file(join(ios, path)).text(), true))
    shown.set(text, [...(shown.get(text) ?? []), path])
const ported = new Set<string>()
for (const path of kotlinFiles)
  for (const text of textsOf(await Bun.file(join(android, path)).text(), false)) ported.add(text)

const file = Bun.file(join(root, EXCEPTIONS))
const exceptions: Record<string, string> = (await file.exists()) ? await file.json() : {}

const absent = [...keys].filter((key) => shown.has(plain(key)) && !ported.has(plain(key))).sort()
const forgotten = absent.filter((key) => !exceptions[key]?.trim())
for (const key of forgotten)
  console.log(`${JSON.stringify(key)}: ${(shown.get(plain(key)) as string[]).join(', ')}`)
for (const key of Object.keys(exceptions))
  if (!exceptions[key]?.trim()) console.log(`${EXCEPTIONS}: no reason for ${JSON.stringify(key)}`)
  else if (!absent.includes(key))
    // Kept, it would hide the day Android loses the text again.
    console.log(`${EXCEPTIONS}: no longer needed, ${JSON.stringify(key)}`)
console.log(
  `${forgotten.length} text(s) iOS shows and Android does not, ` +
    `${absent.length - forgotten.length} accepted with a reason, of ${keys.size} in the catalogue`,
)
