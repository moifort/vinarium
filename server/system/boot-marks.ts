import { createLogger } from '~/system/logger'

const logger = createLogger('boot')

const uptimeMs = () => Math.round(process.uptime() * 1000)

// Evaluated with the first line of our bundle, so this first figure is what ran
// before it: the runtime starting and every external package imported.
const steps: Record<string, number> = { externalsMs: uptimeMs() }
let previous = steps.externalsMs ?? 0

/** Resets the step clock before a lazy phase so idle time is not charged to it. */
export const resetBootClock = () => {
  previous = uptimeMs()
}

/** Closes a step of the cold start: `name` gets the time since the previous one. */
export const markBootStep = (name: string) => {
  const now = uptimeMs()
  steps[name] = now - previous
  previous = now
}

/** Records a measured duration for a step that ran concurrently or lazily. */
export const recordBootStep = (name: string, durationMs: number) => {
  if (steps[name] === undefined) steps[name] = Math.round(durationMs)
}

/** One line per instance saying where its cold start went, to choose what to
 *  load later. `server ready` gives the total; this gives the split. Logged once
 *  the lazy GraphQL startup finishes. */
export const logBootSteps = () => logger.info('boot steps', { ...steps })
