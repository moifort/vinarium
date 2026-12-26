import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'

// The admin screen's daily projection, which nothing writes any more: whoever still
// read it would take its last figures for today's.
//
// Idempotent: a missing document is left missing. Cost: one read, one delete.

export const migration0013: Migration = {
  version: MigrationVersion(13),
  name: MigrationName('admin-metrics'),
  migrate: async ({ db }) => {
    const projection = db.collection('admin-metrics').doc('current')
    if (!(await projection.get()).exists) return { ok: true, transformed: 0 }
    await projection.delete()
    return { ok: true, transformed: 1 }
  },
}
