/**
 * Architecture unit tests — validates project-wide conventions.
 * This file is intentionally at the server root and self-excluded from the co-location rule.
 */
import { describe, expect, test } from 'bun:test'
import { globSync, readdirSync, readFileSync, statSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'

const SERVER_DIR = join(import.meta.dir)
const DOMAIN_DIR = join(SERVER_DIR, 'domain')

const domains = readdirSync(DOMAIN_DIR).filter((d) => statSync(join(DOMAIN_DIR, d)).isDirectory())

const readFile = (path: string) => readFileSync(path, 'utf-8')

const glob = (pattern: string) => globSync(pattern, { cwd: join(SERVER_DIR, '..') })

describe('architecture', () => {
  describe('each domain has a types.ts', () => {
    for (const domain of domains) {
      test(domain, () => {
        const typesPath = join(DOMAIN_DIR, domain, 'types.ts')
        expect(statSync(typesPath).isFile()).toBe(true)
      })
    }
  })

  describe('primitives.ts imports ts-brand and zod', () => {
    const primitivesFiles = glob('server/domain/*/primitives.ts')

    // Skip pure re-export files (e.g. gift/primitives.ts re-exports from shared)
    const ownPrimitives = primitivesFiles.filter((f) => {
      const content = readFile(join(SERVER_DIR, '..', f))
      return !content.split('\n').every((l) => l.trim() === '' || l.startsWith('export '))
    })

    for (const file of ownPrimitives) {
      const fullPath = join(SERVER_DIR, '..', file)
      const domain = file.split('/')[2]

      test(domain, () => {
        const content = readFile(fullPath)
        expect(content).toContain('ts-brand')
        expect(content).toContain('zod')
      })
    }
  })

  describe('no console usage in server code (use createLogger from ~/system/logger)', () => {
    const serverFiles = glob('server/**/*.ts').filter(
      (f) => !f.includes('test/') && !f.endsWith('.test.ts'),
    )

    test('no console statements found', () => {
      const violations: string[] = []
      for (const file of serverFiles) {
        const content = readFile(join(SERVER_DIR, '..', file))
        const lines = content.split('\n')
        for (let i = 0; i < lines.length; i++) {
          if (/\bconsole\.\w+/.test(lines[i])) {
            violations.push(`${file}:${i + 1}: ${lines[i].trim()}`)
          }
        }
      }
      expect(violations).toEqual([])
    })
  })

  describe('no cross-domain repository imports', () => {
    const domainFiles = glob('server/domain/**/*.ts').filter((f) => !f.endsWith('.test.ts'))

    test('production code does not import repository from another domain', () => {
      const violations: string[] = []
      for (const file of domainFiles) {
        const parts = file.split('/')
        const currentDomain = parts[2]
        const content = readFile(join(SERVER_DIR, '..', file))
        const lines = content.split('\n')
        for (let i = 0; i < lines.length; i++) {
          const match = lines[i].match(
            /from\s+['"]~\/domain\/(\w+)\/infrastructure\/repository['"]/,
          )
          if (match && match[1] !== currentDomain) {
            violations.push(`${file}:${i + 1}: imports ${match[1]}/infrastructure/repository`)
          }
        }
      }
      expect(violations).toEqual([])
    })
  })

  describe('tests are co-located with source files', () => {
    const testFiles = glob('server/**/*.test.ts').filter(
      (f) => f !== 'server/architecture.unit.test.ts',
    )
    const validSuffixes = ['.unit.test.ts', '.int.test.ts', '.feat.test.ts']

    test('each test file uses a valid suffix', () => {
      const violations = testFiles.filter(
        (f) => !validSuffixes.some((suffix) => f.endsWith(suffix)),
      )
      expect(violations).toEqual([])
    })

    test('each test file is in the same directory as a source file', () => {
      const violations: string[] = []
      for (const testFile of testFiles) {
        const dir = dirname(join(SERVER_DIR, '..', testFile))
        const sourceFiles = readdirSync(dir).filter(
          (f) => f.endsWith('.ts') && !f.endsWith('.test.ts'),
        )
        if (sourceFiles.length === 0) {
          violations.push(testFile)
        }
      }
      expect(violations).toEqual([])
    })
  })

  describe('query.ts and command.ts name the business concept, not the technical pattern', () => {
    const targets = glob('server/domain/*/{query,command,business-rules}.ts')
    // Exported names must carry intent, never a getX/computeX/handleX scaffold.
    // Reads read as `all`, `byId`, `view`, `placements`; writes as the business
    // action (`placeBeverage`, `giveTo`). `findAll`/`findBy` stay (repository idiom).
    const bannedPrefixes = /export const (get|compute|handle|process|manage|perform|fetch)[A-Z]/

    for (const file of targets) {
      test(`${basename(dirname(file))}/${basename(file)}`, () => {
        const content = readFile(join(SERVER_DIR, '..', file))
        const lines = content.split('\n')
        const violations: string[] = []
        for (let i = 0; i < lines.length; i++) {
          if (bannedPrefixes.test(lines[i])) {
            violations.push(`${file}:${i + 1}: ${lines[i].trim()}`)
          }
        }
        expect(violations).toEqual([])
      })
    }
  })

  describe('business-rules.ts is pure (no IO)', () => {
    const businessRulesFiles = glob('server/domain/*/business-rules.ts')

    for (const file of businessRulesFiles) {
      test(basename(dirname(file)), () => {
        const content = readFile(join(SERVER_DIR, '..', file))
        const violations: string[] = []
        const lines = content.split('\n')
        for (let i = 0; i < lines.length; i++) {
          if (/~\/system\/firebase|firebase-admin|\bdb\(/.test(lines[i])) {
            violations.push(`${file}:${i + 1}: touches Firestore (must be pure)`)
          }
          if (/\basync\b/.test(lines[i])) {
            violations.push(`${file}:${i + 1}: uses async (must be pure/synchronous)`)
          }
        }
        expect(violations).toEqual([])
      })
    }
  })

  describe('use-case.ts does not bypass domain boundaries', () => {
    const useCaseFiles = glob('server/domain/*/use-case.ts')

    for (const file of useCaseFiles) {
      test(basename(dirname(file)), () => {
        const content = readFile(join(SERVER_DIR, '..', file))
        const violations: string[] = []
        const lines = content.split('\n')
        for (let i = 0; i < lines.length; i++) {
          if (/~\/system\/firebase|\bdb\(/.test(lines[i])) {
            violations.push(
              `${file}:${i + 1}: touches Firestore directly (must go through commands/queries)`,
            )
          }
          const repoMatch = lines[i].match(
            /from\s+['"]~\/domain\/(\w+)\/infrastructure\/repository['"]/,
          )
          if (repoMatch) {
            violations.push(
              `${file}:${i + 1}: imports ${repoMatch[1]}/infrastructure/repository (must go through commands/queries)`,
            )
          }
        }
        expect(violations).toEqual([])
      })
    }
  })

  describe('Firestore is reached only through the storage layer', () => {
    // db()/firebase-admin belong to a domain's infrastructure layer and to the
    // shared Firestore utils: repository.ts for documents, object-store.ts for the
    // bytes in Cloud Storage. Everything else must go through a domain's
    // command/query namespace. The exceptions never touch db(): they await
    // ensureFirebase() so firebase-admin is initialized before they use it — the
    // auth middleware before verifyIdToken, identity.ts before Firebase Auth.
    const allowedFirebaseImporters =
      /^server\/(domain\/\w+\/infrastructure\/(repository|object-store)\.ts|utils\/firestore\.ts|system\/migration\/runner\.ts|system\/identity\.ts|middleware\/auth\.ts)$/
    const serverFiles = glob('server/**/*.ts').filter((f) => !f.endsWith('.test.ts'))
    // Catches both `import { db } from …` and side-effect `import '…'`.
    const importsFirebase = /import\s+(?:[^'"]*\s+from\s+)?['"]~\/system\/firebase['"]/

    test('~/system/firebase is imported only from the storage layer', () => {
      const violations: string[] = []
      for (const file of serverFiles) {
        if (allowedFirebaseImporters.test(file)) continue
        if (importsFirebase.test(readFile(join(SERVER_DIR, '..', file)))) {
          violations.push(file)
        }
      }
      expect(violations).toEqual([])
    })
  })

  describe('test suffixes match what the test exercises', () => {
    test('every .int.test.ts drives the fake Firestore', () => {
      const violations = glob('server/**/*.int.test.ts').filter(
        (f) => !/test\/fake-firestore/.test(readFile(join(SERVER_DIR, '..', f))),
      )
      expect(violations).toEqual([])
    })

    test('every .feat.test.ts executes the GraphQL schema', () => {
      const violations = glob('server/**/*.feat.test.ts').filter(
        (f) => !/from\s+['"]graphql['"]/.test(readFile(join(SERVER_DIR, '..', f))),
      )
      expect(violations).toEqual([])
    })
  })

  describe('no throw in domain query.ts and command.ts', () => {
    const targets = glob('server/domain/*/{query,command}.ts')

    // Known exceptions: data integrity checks where referenced entity is missing
    const allowedThrowPatterns: Record<string, RegExp[]> = {
      'server/domain/cellar/query.ts': [/Beverage .+ not found for bottle at/],
      'server/domain/journal/query.ts': [/Beverage not found:/],
    }

    for (const file of targets) {
      test(`${basename(dirname(file))}/${basename(file)}`, () => {
        const content = readFile(join(SERVER_DIR, '..', file))
        const lines = content.split('\n')
        const patterns = allowedThrowPatterns[file] ?? []
        const violations: string[] = []
        for (let i = 0; i < lines.length; i++) {
          if (/throw\s+new\s+Error/.test(lines[i]) && !patterns.some((p) => p.test(lines[i]))) {
            violations.push(`${file}:${i + 1}: ${lines[i].trim()}`)
          }
        }
        expect(violations).toEqual([])
      })
    }
  })

  describe('deploy workflow avoids Artifact Registry BuildKit cache egress', () => {
    test('deploy.yml does not pull or push a BuildKit cache in docker.pkg.dev', () => {
      const content = readFile(join(SERVER_DIR, '..', '.github/workflows/deploy.yml'))
      expect(content).not.toMatch(/cache-(?:from|to):[^\n]*docker\.pkg\.dev/)
    })
  })

  describe('e2e sharding covers every scenario exactly once', () => {
    test('scripts/e2e.sh partitions all scenarios across shards with no gap or overlap', () => {
      const script = join(SERVER_DIR, '..', 'scripts/e2e.sh')
      const all = Bun.spawnSync(['bash', script, '--print-shard'], {
        env: { ...process.env, E2E_SHARD: '' },
      })
      expect(all.exitCode).toBe(0)
      const expected = all.stdout.toString().trim().split(/\s+/).filter(Boolean)
      expect(expected.length).toBeGreaterThanOrEqual(5)

      for (const total of [2, 3]) {
        const seen: string[] = []
        for (let shard = 1; shard <= total; shard++) {
          const out = Bun.spawnSync(['bash', script, '--print-shard'], {
            env: { ...process.env, E2E_SHARD: `${shard}/${total}` },
          })
          expect(out.exitCode).toBe(0)
          const picked = out.stdout.toString().trim().split(/\s+/).filter(Boolean)
          expect(picked.length).toBeGreaterThan(0)
          seen.push(...picked)
        }
        expect(seen.sort()).toEqual([...expected].sort())
      }
    })
  })
})
