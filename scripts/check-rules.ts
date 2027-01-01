#!/usr/bin/env bun
/**
 * The rules of the stack that a search can settle, checked on every preflight and in
 * the unit workflow. Each check names its rule; one that fails lists the lines.
 *
 *   bun scripts/check-rules.ts               # every check
 *   bun scripts/check-rules.ts warm-instance # the ones named
 *
 * `console.*` under server/ is refused by `bun lint` (`no-console`, in bunfig.toml), not here.
 */
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs'
import { join, relative } from 'node:path'

const root = join(import.meta.dir, '..')

type Check = {
  name: string
  rule: string
  /** Folders or files, from the project root; a missing one is skipped. */
  paths: string[]
  extensions: string[]
  /** Matched against the whole file, so a call chained over several lines is caught. */
  pattern: RegExp
  /** Whether a match is allowed after all, from the text around it. */
  allowed?: (text: string, match: RegExpExecArray, file: string) => boolean
}

/** What a call was given: the text up to the parenthesis that closes it. */
const argumentsOf = (text: string, open: number): string => {
  let depth = 0
  for (let index = open; index < text.length; index += 1) {
    if (text[index] === '(') depth += 1
    else if (text[index] === ')' && --depth === 0) return text.slice(open, index)
  }
  return text.slice(open)
}

/** A `// deadline: <why>` comment on the lines just above a call. */
const saysDeadline = (text: string, index: number) =>
  /\/\/ deadline: \S/.test(text.slice(0, index).split('\n').slice(-4).join('\n'))

const isComment = (text: string, index: number) =>
  /^\s*(?:\/\/|\/?\*)/.test(text.slice(text.lastIndexOf('\n', index - 1) + 1, index + 1))

/** `// ignored: <why>` inside a catch, or in the comment lines right above it. */
const saysIgnored = (text: string, match: RegExpExecArray) => {
  const above = text.slice(0, match.index).split('\n').slice(0, -1)
  const comments = above.slice(above.findLastIndex((line) => !/^\s*\/\//.test(line)) + 1)
  return /\/\/ ignored: \S/.test([...comments, match[0]].join('\n'))
}

const CHECKS: Check[] = [
  {
    name: 'flat-collections',
    rule: 'stack/rules/09-backend.md#storage: collections are flat, never a subcollection',
    paths: ['server'],
    extensions: ['.ts'],
    pattern:
      /\.doc\([^()]*\)\s*\.collection\(|collectionGroup\(|listCollections\(|\.collection\(\s*['"`][^'"`]*\//g,
  },
  {
    name: 'warm-instance',
    rule: 'stack/rules/11-ops.md#scale-to-zero: never a warm instance',
    paths: ['infra', 'nitro.config.ts'],
    extensions: ['.tf', '.ts'],
    pattern: /min_instance_count\s*=\s*[1-9]|minInstances\s*:\s*[1-9]/g,
  },
  {
    name: 'derived-data',
    rule: 'stack/rules/15-tooling.md#derived-data-and-disk: never a derived data path under /tmp',
    paths: ['scripts', 'package.json'],
    extensions: ['.ts', '.sh', '.json'],
    pattern: /derivedDataPath.{0,3}(\/private)?\/tmp/g,
  },
  {
    name: 'outbound-deadline',
    rule: 'stack/rules/09-backend.md#external-apis-and-shared-helpers: every outgoing call has a deadline (`signal`, `timeout`), or a `// deadline: <where it is set>` comment above',
    paths: ['server'],
    extensions: ['.ts'],
    pattern:
      /(?<![.\w$])(?:globalThis\.)?(?:\$?fetch(?:\.raw)?|fetchJson|fetchPublic|http2\.connect)(?:<[^()]*?>)?\(/g,
    allowed: (text, match) => {
      if (isComment(text, match.index) || saysDeadline(text, match.index)) return true
      if (match[0].includes('http2')) return /\.setTimeout\(/.test(text)
      return /\b(?:signal|timeout)\b/.test(argumentsOf(text, match.index + match[0].length - 1))
    },
  },
  {
    name: 'direct-fetch',
    rule: 'stack/rules/09-backend.md#external-apis-and-shared-helpers: an external API has one client under server/system, an address found elsewhere goes through fetchPublic',
    paths: ['server'],
    extensions: ['.ts'],
    pattern: /(?<![.\w$])(?:globalThis\.)?\$?fetch(?:\.raw)?(?:<[^()]*?>)?\(/g,
    allowed: (text, match, file) =>
      /^server\/(?:system|utils)\//.test(file) || isComment(text, match.index),
  },
  {
    name: 'swallowed-failure',
    rule: 'stack/rules/09-backend.md#observability: a caught failure is logged, or an `// ignored: <why>` comment says why it is not',
    paths: ['server'],
    extensions: ['.ts'],
    // An empty body, comments aside. `() => undefined` gives a value on purpose: not one.
    pattern:
      /\.catch\(\s*(?:async\s+)?(?:\([^()]*\)|[\w$]+)\s*=>\s*\{(?:\s|\/\/[^\n]*|\/\*[\s\S]*?\*\/)*\}\s*,?\s*\)/g,
    allowed: (text, match) => isComment(text, match.index) || saysIgnored(text, match),
  },
]

const SKIPPED = new Set(['node_modules', 'test', '.output', '.nitro'])
const SELF = relative(root, import.meta.path)

const filesUnder = (path: string, extensions: string[]): string[] => {
  const full = join(root, path)
  if (!existsSync(full)) return []
  if (statSync(full).isFile()) return [path]
  return readdirSync(full, { withFileTypes: true }).flatMap((entry) => {
    const child = join(path, entry.name)
    if (entry.isDirectory()) return SKIPPED.has(entry.name) ? [] : filesUnder(child, extensions)
    return extensions.some((ext) => entry.name.endsWith(ext)) &&
      !/\.(unit|int|feat)\.test\.ts$/.test(entry.name) &&
      child !== SELF
      ? [child]
      : []
  })
}

const lineOf = (text: string, index: number) => text.slice(0, index).split('\n').length

const asked = process.argv.slice(2)
const unknown = asked.filter((name) => !CHECKS.some((check) => check.name === name))
if (unknown.length > 0) {
  console.error(`unknown check: ${unknown.join(', ')}`)
  process.exit(2)
}

let failures = 0
for (const check of CHECKS) {
  if (asked.length > 0 && !asked.includes(check.name)) continue
  const found: string[] = []
  for (const file of check.paths.flatMap((path) => filesUnder(path, check.extensions))) {
    const text = readFileSync(join(root, file), 'utf8')
    for (const match of text.matchAll(check.pattern))
      if (!check.allowed?.(text, match, file))
        found.push(`  ${file}:${lineOf(text, match.index)}: ${match[0].replace(/\s+/g, ' ')}`)
  }
  if (found.length === 0) continue
  failures += found.length
  console.error(`${check.name} (${check.rule})\n${found.join('\n')}`)
}
console.log(failures === 0 ? 'rules hold' : `${failures} line(s) break a rule`)
process.exit(failures === 0 ? 0 : 1)
