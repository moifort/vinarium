# API Evolution

> The portable rules live in [stack/rules/11-ops.md](../stack/rules/11-ops.md). This guide keeps the project-specific detail.

The GraphQL schema is **not** versioned: installed builds keep asking for what they were built
against. Two mechanisms protect them:

- **The schema check.** A field or an argument leaves the schema only after it was deprecated.
  `bun run schema:check` compares `shared/schema.graphql` with `origin/main` and fails on any
  other breaking change. [`schema.yml`](../.github/workflows/schema.yml) runs it on a pull request
  and on a push that touch the schema, `scripts/pre-push.sh` before a push.
- **The force-update gate.** The backend publishes a minimum supported build; an older one is
  blocked at launch, and on return to foreground, by an "update required" screen pointing to the
  store.

The check reads the exported file: `bun run generate:graphql` comes first after a change of the
schema. It does not know which build is on sale, so it lets a deprecated element go at any time:
the wait before a removal is checked by hand, below.

## Moving parts

| Piece                                   | File                                                                                  |
| --------------------------------------- | ------------------------------------------------------------------------------------- |
| Schema check                            | `schema:check` in `package.json`, `scripts/deprecations/inspector-rule.ts`            |
| Build floor + App Store URL             | `server/system/app-support.ts`                                                        |
| Public config route (`GET /app-config`) | `server/routes/app-config.get.ts` (whitelisted in `server/middleware/auth.ts`)        |
| Android floor + Play Store URL          | `server/system/app-support.ts`, compared with the Android app's `versionCode`         |
| Launch/foreground check, fail-open      | `ios/Vinarium/Shared/Services/AppSupportGate.swift`                                   |
| Blocking screen                         | `ios/Vinarium/Shared/Components/UpdateRequiredView.swift` (wired in `AuthRoot.swift`) |

The comparison key is the integer build number (`CFBundleVersion`, set by CI to
`git rev-list --count HEAD` at tag time), never the marketing version.

## Non-breaking change (the common case)

Adding a field, a query, a mutation, an optional input, a new enum handled leniently:
**do nothing**. Do not touch the floor. Old builds keep working.

## Breaking change (removal, rename, type change, stricter input)

1. **Deprecate**, in the commit where the apps stop asking: a `deprecationReason` that names the
   version, the date and what replaces the element. The resolver keeps working. A rename or a type
   change is a new element next to the deprecated one.
2. **Remove**, in a later push, once a build that no longer asks for the element has been on sale
   for fourteen days on each store the app is on. The same commit raises
   `MINIMUM_SUPPORTED_IOS_BUILD` (and the Android floor when its app asked for the element) to the
   first build that no longer asks, `git rev-list --count <commit>`. Never above the build on
   sale: readers would be blocked with no update to install.

## Fail-open

If `/app-config` is unreachable or undecodable, the app stays usable. A stale build that
slips through the gate simply gets GraphQL errors — never lock users out because the
check itself failed.
