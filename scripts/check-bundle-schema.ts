// Loads the GraphQL schema out of the built bundle and compares it with shared/schema.graphql.
//
//   bun run build && bun run bundle:check
//
// The tests run the sources, and the server builds its schema on the first request, which a deploy
// never sends: a dependency the bundle lost would otherwise be found by a reader. The bundle is
// loaded from a copy outside the project, as in the image: here, a package it lacks would be found
// in the project's own node_modules. It reads no secret and reaches nothing.
import { cp, mkdtemp, realpath, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { Glob } from 'bun'
import {
  buildClientSchema,
  buildSchema,
  getIntrospectionQuery,
  type GraphQLSchema,
  type IntrospectionQuery,
  lexicographicSortSchema,
  printSchema,
} from 'graphql'

/** What the bundle reads as it loads: made-up values, never a production one. A setting the
 *  project requires at start is added here. */
const PLACEHOLDERS = {
  NODE_ENV: 'production',
  NITRO_HOST: '127.0.0.1',
  NITRO_PORT: '0',
  NITRO_GOOGLE_API_KEY: 'made-up',
}

const EXPORTED = 'shared/schema.graphql'
const OPTIONS = {
  specifiedByUrl: true,
  directiveIsRepeatable: true,
  schemaDescription: true,
  inputValueDeprecation: true,
  oneOf: true,
}

type Apollo = {
  executeOperation: (
    request: { query: string },
    options: { contextValue: unknown },
  ) => Promise<{ body: { singleResult?: { data?: unknown; errors?: unknown } } }>
}
type Module = Record<string, unknown>

/** `createApolloServer`, wherever the bundler put it and under whatever name it exports it. */
const apolloIn = (module: Module): (() => Promise<Apollo>) | undefined => {
  for (const value of [module, ...Object.values(module)]) {
    if (value === null || typeof value !== 'object') continue
    const create = (value as Module).createApolloServer
    if (typeof create === 'function') return create as () => Promise<Apollo>
  }
  return undefined
}

const load = async (server: string): Promise<IntrospectionQuery> => {
  // The entry first, as in production: the chunks import from it.
  await import(join(server, 'index.mjs'))
  for (const file of [...new Glob('chunks/**/*.mjs').scanSync(server)].sort()) {
    const path = join(server, file)
    if (!(await Bun.file(path).text()).includes('createApolloServer')) continue
    const create = apolloIn((await import(path)) as Module)
    if (!create) continue
    const apollo = await create()
    const { body } = await apollo.executeOperation(
      { query: getIntrospectionQuery(OPTIONS) },
      { contextValue: { event: { context: {} } } },
    )
    const { data, errors } = body.singleResult ?? {}
    if (!data || errors)
      throw Error(`the schema answers no introspection: ${JSON.stringify(errors)}`)
    return data as IntrospectionQuery
  }
  throw Error('no chunk of the bundle exports createApolloServer')
}

const printed = (schema: GraphQLSchema) => printSchema(lexicographicSortSchema(schema))

const check = async () => {
  const copy = await realpath(await mkdtemp(join(tmpdir(), 'bundle-schema-')))
  try {
    await cp('.output/server', copy, { recursive: true, verbatimSymlinks: true })
    const answer = join(copy, 'introspection.json')
    const child = Bun.spawnSync(
      [process.execPath, '--no-install', import.meta.path, '--load', copy, answer],
      {
        env: { PATH: process.env.PATH ?? '', ...PLACEHOLDERS },
        stdout: 'ignore',
        stderr: 'pipe',
        timeout: 60_000,
      },
    )
    if (child.exitCode !== 0) {
      console.error(child.stderr.toString().trim())
      console.error('::error::The bundle cannot load its GraphQL schema')
      return 1
    }
    const bundled = printed(buildClientSchema(await Bun.file(answer).json()))
    if (bundled !== printed(buildSchema(await Bun.file(EXPORTED).text()))) {
      console.error(
        `::error::The schema of the bundle is not ${EXPORTED}: export it and build again`,
      )
      return 1
    }
    console.log(`The bundle loads its schema, the one of ${EXPORTED}`)
    return 0
  } finally {
    await rm(copy, { recursive: true, force: true })
  }
}

const [mode, server, answer] = process.argv.slice(2)
if (mode === '--load' && server && answer) {
  try {
    await Bun.write(answer, JSON.stringify(await load(server)))
    process.exit(0)
  } catch (error) {
    console.error(error)
    process.exit(1)
  }
}
process.exit(await check())
