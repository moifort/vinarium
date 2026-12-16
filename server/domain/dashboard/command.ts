import { CellarQuery } from '~/domain/cellar/query'
import * as repository from '~/domain/dashboard/infrastructure/repository'
import type { DashboardProjection } from '~/domain/dashboard/types'
import type { UserId } from '~/domain/shared/types'

export namespace DashboardCommand {
  // Stamp the viewer's cellar scope so any cached dashboard built before this
  // moment rebuilds on the next opening. One write, never races with a rebuild
  // in flight.
  export const stamp = async (userId: UserId, at: Date = new Date()): Promise<void> => {
    const scopeKey = await CellarQuery.configKey(userId)
    await repository.saveStamp({ scopeKey, changedAt: at })
  }

  export const stampScope = async (scopeKey: string, at: Date = new Date()): Promise<void> => {
    await repository.saveStamp({ scopeKey, changedAt: at })
  }

  export const saveProjection = async (projection: DashboardProjection): Promise<void> => {
    await repository.saveProjection(projection)
  }

  export const deleteForUser = async (userId: UserId): Promise<void> => {
    await repository.removeAllForUser(userId, CellarQuery.soloConfigKey(userId))
  }
}
