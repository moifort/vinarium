// One paid call shared by the requests that ask for the same thing while it runs: an
// app that sends a photo twice within a second finds no kept answer either time, and
// both would be paid. `joined` tells the request that waited from the one that asked.
//
// Held in memory: requests served by two instances each make their own.
export const sharedCalls = <T>() => {
  const running = new Map<string, Promise<T>>()
  return async (key: string, call: () => Promise<T>): Promise<{ answer: T; joined: boolean }> => {
    const current = running.get(key)
    if (current) return { answer: await current, joined: true }
    const started = call()
    running.set(key, started)
    try {
      return { answer: await started, joined: false }
    } finally {
      running.delete(key)
    }
  }
}
