---
name: cold-start
description: Use when a backend cold start is slow, or before changing what the server loads at boot (dependencies, Sentry, Firestore, concurrency, memory) in a Polyforms Nitro project on Cloud Run. The long form of the Scale to zero part of stack rule 11-ops.
---

# The cold start

Never a warm instance (stack rule 11-ops, Scale to zero). What is worked on instead is the cold
start itself, measured before it is changed:

- `server/plugins/03-boot-time.ts` logs `server ready` (the process's uptime once the port
  can bind) and `server/system/boot-marks.ts` one `boot steps` line per instance (time before
  the bundle, the rest of the bundle, then the lazy phases on the first request: Firebase,
  Sentry, the schema, Apollo): read them from production logs to choose what to load later.
- Nothing external loads before the port binds (stack rule 11-ops): `ensureFirebase()` in
  `server/system/firebase.ts`, awaited by the auth middleware before any route reads
  Firestore (`db()` throws before it); `ensureSentry()` in `server/system/sentry/runtime.ts`,
  awaited by the request handler of `00-sentry`; `getApollo()` in `server/utils/apollo.ts`,
  which imports `~/system/graphql-server` and the schema on the first `/graphql` call, warmed by
  the auth middleware while Firebase Auth checks the token. An SDK enum needed at boot (the App
  Store `Environment`) is restated as literals, the library imported where it is used. Check
  after a build: `grep -oE "^import [^;]*from '[^']+'" .output/server/index.mjs` lists
  `node:` modules only.
- The `Dockerfile` compiles `.output/server` into one executable (`bun build --compile
  --bytecode --minify --sourcemap=external`) on `distroless/cc`: no `node_modules` file is
  opened at boot, and the embedded source map keeps stack traces on `index.mjs`, which the
  maps uploaded to Sentry decode.
- The production bundle inlines its dependencies, except the Firebase, gRPC and Sentry packages
  (`externals` in `nitro.config.ts`): thousands of files in `node_modules` were most of a cold
  start.
- Firestore talks REST (`preferRest`), so the first read does not load gRPC; Sentry runs with
  `enableRuntimeChannelInjection: false` and without its performance and server integrations,
  which instrumented packages at load and produced no span.
- Concurrency per instance is sized on memory, not CPU (`max_instance_request_concurrency` in
  `infra/function.tf`): sixteen on 1 GiB, since requests mostly
  wait on Firestore and the models.
- Measure locally without deploying: `bun run build`, compile as the `Dockerfile` does and run
  the executable (the first run on a Mac pays Gatekeeper's check, ignore it), read the `server
  ready` and `boot steps` lines, alternate the two
  builds a dozen times and compare medians. A Mac is about six times faster than Cloud Run on
  the dependency load: scale the gain, and say it is an estimate.
