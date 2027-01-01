#!/usr/bin/env bun
/**
 * Keeps the Android components pure and previewed, as the iOS ones are
 * (docs/android-guide.md, stack/rules/19-android.md): everything under a
 * `components/` folder, and under `shared/components`, draws what it is given
 * and asks nothing of the server.
 *
 * A component fails the run when it
 * - calls the GraphQL client or a client's `live`;
 * - holds a ViewModel;
 * - listens to or posts change notices (`DataChanges`);
 * - reads the application context or the push registrar;
 * - fades with a changing `Modifier.alpha` rather than `graphicsLayer { alpha = … }`;
 * - declares a composable and no `@Preview`.
 *
 * Connected code — Screens, ViewModels, clients — lives beside the
 * `components/` folder and is not checked.
 *
 * Then, in the whole app, every SF Symbol it names has its icon: a name missing from the
 * tables of the `*Symbols.kt` files falls to their default case, an empty circle or a crash,
 * that nothing says before the screen is seen. Skipped without a table. A dotted name that is
 * no symbol says so on its line: `// not a symbol`.
 *
 *   bun scripts/check-android-components.ts
 */
import { readFile } from 'node:fs/promises'
import { join, relative } from 'node:path'
import { Glob } from 'bun'

const root = join(import.meta.dir, '../android/app/src/main/java')

const RULES: { pattern: RegExp; says: string }[] = [
  { pattern: /\bGraphQLClient\.\w/, says: 'calls the API: hand it the value or an action instead' },
  { pattern: /\b[A-Z]\w*Client\.live\b/, says: 'reaches a live client: the Screen owns it' },
  { pattern: /\b[A-Z]\w*ViewModel\b/, says: 'holds a ViewModel: take its values and actions' },
  { pattern: /\bDataChanges\b/, says: 'listens to change notices: only Screens do' },
  {
    pattern: /\b(AppContext|PushRegistrar)\.\w/,
    says: 'reads a singleton: pass the value down, or provide it through a CompositionLocal',
  },
  {
    // `Modifier.alpha` drops its layer at 1: a value that changes reshapes the chain, and in a
    // sheet the node stopped drawing.
    pattern: /\.alpha\((?!\s*[0-9.]+f\s*\))/,
    says: 'fades with a changing Modifier.alpha: use graphicsLayer { alpha = … }, which keeps its layer',
  },
]

/** The code alone, line for line: comments say what it once did. */
const codeOf = (source: string) =>
  source
    .replace(/\/\*[\s\S]*?\*\//g, (comment) => comment.replace(/[^\n]/g, ''))
    .split('\n')
    .map((line) => line.replace(/\/\/.*$/, ''))
    .join('\n')

const files = [
  ...new Glob('**/features/*/components/**/*.kt').scanSync(root),
  ...new Glob('**/shared/components/**/*.kt').scanSync(root),
].sort()

const failures: string[] = []
for (const file of files) {
  const source = await readFile(join(root, file), 'utf8')
  const code = codeOf(source)
  code.split('\n').forEach((line, index) => {
    for (const rule of RULES) {
      if (rule.pattern.test(line)) failures.push(`${file}:${index + 1}: ${rule.says}`)
    }
  })
  // A composable the rest of the app can call: not private, named like a view
  // (a `Modifier.` extension is a style, not a view).
  const declaresComposable =
    /@Composable\s+(?:internal\s+)?fun\s+(?:<[^>]*>\s*)?[A-Z]\w*\s*\(/.test(code)
  if (declaresComposable && !code.includes('@Preview')) {
    failures.push(`${file}: declares a composable and no @Preview`)
  }
}

/** The names on the left of an entry: `"moon", "moon.fill" -> …`, or `"moon" to …`. */
const ENTRY = /((?:"[^"\n]+"\s*,\s*)*"[^"\n]+")\s*(?:->|to\b)/g
/** Where a name can only be a symbol's, one word included. */
const ASKED =
  /(?:\w*Symbol\(\s*(?:\w+\s*=\s*)?|\b(?:symbol|systemImage|systemName)\s*=\s*)"([^"$\n]+)"/g
/** A name of several words, as most symbols have: `text.alignleft`. */
const DOTTED = /"((?=[a-z0-9.]*[a-z])[a-z0-9]+(?:\.[a-z0-9]+)+)"/g
/** A package, a domain or a file, written the same way. */
const ELSEWHERE =
  /^(?:androidx?|com|dev|fr|io|javax?|kotlinx?|net|org|www)\.|\.(?:app|co|com|de|dev|es|eu|fr|io|it|net|org|uk|avif|bin|css|csv|db|epub|gif|html|jpe?g|js|json|kt|lock|m4a|mp[34]|otf|pdf|png|properties|proto|svg|toml|ttf|txt|wav|webp|xml|ya?ml|zip)$/

const kotlin = [...new Glob('**/*.kt').scanSync(root)].sort()
const known = new Set<string>()
const tables: string[] = []
for (const file of kotlin.filter((path) => path.endsWith('Symbols.kt'))) {
  const entries = [...codeOf(await readFile(join(root, file), 'utf8')).matchAll(ENTRY)]
  if (entries.length === 0) continue
  tables.push(file)
  for (const [, names = ''] of entries)
    for (const [, name = ''] of names.matchAll(/"([^"]+)"/g)) known.add(name)
}
if (tables.length > 0) {
  for (const file of kotlin.filter((path) => !tables.includes(path))) {
    const source = await readFile(join(root, file), 'utf8')
    const code = codeOf(source)
    const said = source.split('\n')
    const missing = new Map<string, string>()
    const look = (pattern: RegExp, isSymbol: (name: string) => boolean) => {
      for (const { 0: found, 1: name = '', index } of code.matchAll(pattern)) {
        const line = code.slice(0, index + found.lastIndexOf('"')).split('\n').length
        if (known.has(name) || !isSymbol(name) || said[line - 1]?.includes('// not a symbol'))
          continue
        missing.set(`${line}:${name}`, `${file}:${line}: the symbol "${name}" has no Android icon`)
      }
    }
    look(ASKED, () => true)
    look(DOTTED, (name) => !ELSEWHERE.test(name))
    failures.push(...missing.values())
  }
}

if (failures.length > 0) {
  console.error(`${failures.length} rule(s) broken (stack/rules/19-android.md):`)
  for (const failure of failures) console.error(`  ${relative(process.cwd(), join(root, failure))}`)
  process.exit(1)
}
console.log(`${files.length} components, all pure and previewed.`)
console.log(
  tables.length > 0
    ? `${known.size} symbols in ${tables.length} table(s), none missing. A name built at run time is not seen.`
    : 'No symbol table (*Symbols.kt): the symbols are not checked.',
)
