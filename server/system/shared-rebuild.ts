// One rebuild of a read model shared by the requests that find it stale together:
// a screen opens on several requests at once, and each would otherwise read the
// whole cellar again.
//
// Sharing must not cost a reader their own writes. A rebuild started before a
// change may have read what stood before it, so a request joins one only when it
// started after the latest change it knows of, the same test that tells whether a
// kept read model is fresh. Otherwise it starts its own, which later requests join.
export const sharedRebuilds = <T>() => {
  const running = new Map<string, { builtAt: Date; rebuild: Promise<T> }>()
  return async (
    key: string,
    { builtAt, changedAt }: { builtAt: Date; changedAt?: Date },
    build: () => Promise<T>,
  ): Promise<T> => {
    const current = running.get(key)
    if (current && (!changedAt || current.builtAt.getTime() > changedAt.getTime()))
      return current.rebuild
    const rebuild = build()
    running.set(key, { builtAt, rebuild })
    try {
      return await rebuild
    } finally {
      if (running.get(key)?.rebuild === rebuild) running.delete(key)
    }
  }
}
