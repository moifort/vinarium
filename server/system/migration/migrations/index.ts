import type { Migration } from '~/system/migration/types'
import { migration0001 } from './0001-backfill-beverage-type'
import { migration0002 } from './0002-merge-favorite-shortlist'
import { migration0003 } from './0003-wine-subtypes'
import { migration0004 } from './0004-wine-sub-objects'
import { migration0005 } from './0005-gifted-by-to-gift'
import { migration0006 } from './0006-beverage-model'
import { migration0007 } from './0007-search-index'
import { migration0008 } from './0008-welcome-credits'
import { migration0009 } from './0009-firestore-index-fields'
import { migration0010 } from './0010-notes-to-comments'
import { migration0011 } from './0011-composite-ids'
import { migration0012 } from './0012-journal-grid-cellar'
import { migration0013 } from './0013-admin-metrics'
import { migration0014 } from './0014-wine-facts'
import { migration0015 } from './0015-wine-facts'
import { migration0016 } from './0016-wine-facts'

export const migrations: Migration[] = [
  migration0001,
  migration0002,
  migration0003,
  migration0004,
  migration0005,
  migration0006,
  migration0007,
  migration0008,
  migration0009,
  migration0010,
  migration0011,
  migration0012,
  migration0013,
  migration0014,
  migration0015,
  migration0016,
]
