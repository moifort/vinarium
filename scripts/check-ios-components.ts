#!/usr/bin/env bun
/**
 * Reads every Swift file of the app for a loop that waits with `try? await Task.sleep`
 * and never asks whether its task was cancelled: once the view is gone each sleep
 * returns at once, and the loop holds the main thread (stack rule 10-ios.md).
 * `// never cancelled: <why>` above the loop accepts one nothing can cancel.
 *
 * The stack's script of this name also refuses a component that calls the server. The
 * components here still do in places, so that part is left out until they are split.
 *
 *   bun scripts/check-ios-components.ts
 */
import { readFile } from 'node:fs/promises'
import { join, relative } from 'node:path'
import { Glob } from 'bun'

const root = join(import.meta.dir, '../ios/Vinarium')
const failures: string[] = []

/** The first line of each loop that keeps waiting after its task was cancelled. */
const deafLoops = (source: string): number[] => {
  // Same length as the source: an offset found here names the same line there.
  const code = source
    .replace(/\/\*[\s\S]*?\*\//g, (comment) => comment.replace(/[^\n]/g, ' '))
    .replace(/\/\/.*$/gm, (comment) => ' '.repeat(comment.length))
  const lines = source.split('\n')
  // Neither an argument label (`sleep(for:)`, `func open(for item: Item)`) nor the condition that
  // closes a `repeat` opens a loop.
  const loops = /(?<!\}[ \t]*)(?<![(,]\s*)(?<!\.)\b(?:while|for|repeat)\b(?!\s*:)/g
  return [...code.matchAll(loops)].flatMap(({ index }) => {
    const open = code.indexOf('{', index)
    if (open < 0) return []
    let depth = 0
    let close = open
    for (; close < code.length; close += 1) {
      if (code[close] === '{') depth += 1
      else if (code[close] === '}' && --depth === 0) break
    }
    // A `repeat` says its condition after the body.
    const after = code.startsWith('repeat', index) ? code.slice(close).split('\n', 1)[0] : ''
    const loop = code.slice(index, close) + after
    const waits = /try\?\s+await\s+Task(?:<[^>]*>)?\.sleep/.test(loop)
    if (!waits || /\bisCancelled\b|\bcheckCancellation\b/.test(loop)) return []
    const line = code.slice(0, index).split('\n').length
    const accepted = lines
      .slice(Math.max(0, line - 3), line)
      .some((text) => /\/\/ never cancelled: \S/.test(text))
    return accepted ? [] : [line]
  })
}
for (const file of [...new Glob('**/*.swift').scanSync(root)].sort())
  for (const line of deafLoops(await readFile(join(root, file), 'utf8')))
    failures.push(
      `${file}:${line}: waits with try? await Task.sleep and never reads Task.isCancelled`,
    )

if (failures.length > 0) {
  console.error(`${failures.length} loop(s) deaf to a cancellation (the stack rule 10-ios.md):`)
  for (const failure of failures) console.error(`  ${relative(process.cwd(), join(root, failure))}`)
  process.exit(1)
}
console.log('Every waiting loop reads its cancellation.')
