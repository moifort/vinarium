import { describe, expect, test } from 'bun:test'
import { createLogger, type LogContext, reportToSentry, structuredLine } from '~/system/logger'

const recorded = () => {
  const reports: { level: string; tag: string; message: string; context: LogContext }[] = []
  const logger = createLogger(
    'scan',
    (level, tag, message, context) => reports.push({ level, tag, message, context }),
    () => {},
  )
  return { logger, reports }
}

describe('the logger', () => {
  // A problem the code recovers from is still one somebody has to hear about.
  test('reports every warning and error, with its error and context', () => {
    const { logger, reports } = recorded()
    const cause = new Error('Gemini returned no content')

    logger.warn('catalogue failed', { error: cause, series: 'Dune' })
    logger.error('scan failed')

    expect(reports).toEqual([
      {
        level: 'warning',
        tag: 'scan',
        message: 'catalogue failed',
        context: { error: cause, series: 'Dune' },
      },
      { level: 'error', tag: 'scan', message: 'scan failed', context: {} },
    ])
  })

  test('reports nothing for information', () => {
    const { logger, reports } = recorded()

    logger.info('usage recorded', { tokens: 12 })

    expect(reports).toEqual([])
  })
})

describe('what leaves for Sentry', () => {
  const sent = (context: LogContext, message = 'enrichment failed') => {
    const extras: Record<string, unknown> = {}
    const captured: unknown[] = []
    const fingerprints: unknown[] = []
    const scope = {
      setLevel: () => {},
      setTag: () => {},
      setFingerprint: (fingerprint: unknown) => fingerprints.push(fingerprint),
      setExtra: (key: string, value: unknown) => Object.assign(extras, { [key]: value }),
      setExtras: (values: Record<string, unknown>) => Object.assign(extras, values),
    }
    const sentry = {
      withScope: (run: (current: typeof scope) => void) => run(scope),
      captureException: (error: unknown) => captured.push(error),
      captureMessage: (message: string) => captured.push(message),
    }
    reportToSentry(
      sentry as unknown as Parameters<typeof reportToSentry>[0],
      'warning',
      'scan',
      message,
      context,
    )
    return { extras, captured, fingerprints }
  }

  test('sends the error once, with the context that identifies the case', () => {
    const cause = new Error('no content')
    expect(sent({ error: cause, status: 400 })).toEqual({
      extras: { status: 400, message: 'enrichment failed' },
      captured: [cause],
      // Grouped by its own stack.
      fingerprints: [],
    })
  })

  test('groups a line without an error by its logger and its message', () => {
    const [cover] = sent({ status: 502 }, 'cover lookup failed').fingerprints
    expect(cover).toEqual(['scan', 'cover lookup failed'])
    expect(sent({ status: 404 }, 'cover lookup failed').fingerprints).toEqual([cover])
    expect(sent({ error: 'refused' }, 'cover lookup failed').fingerprints).toEqual([cover])
    expect(sent({}, 'ranking not read').fingerprints).not.toEqual([cover])
  })

  test('keeps the fingerprint an error names', () => {
    const error = Object.assign(new Error('quota spent'), { fingerprint: ['quota'] })
    expect(sent({ error }).fingerprints).toEqual([['quota']])
  })

  // The wine's name is the reader's: our logs keep it, Sentry never sees it.
  test('keeps what a person typed in our own logs', () => {
    const context = { typed: { name: 'Cuvée de mamie' } }
    expect(JSON.stringify(sent(context))).not.toContain('mamie')
    expect(structuredLine('WARNING', 'scan', 'enrichment failed', context)).toContain('mamie')
  })
})

describe('a structured log line', () => {
  // Cloud Logging reads one JSON object per line: severity drives `severity>=WARNING`,
  // and every context key becomes a `jsonPayload` field.
  test('carries the severity, the tagged message and the context as fields', () => {
    const line = structuredLine('INFO', 'scan', 'gemini usage', { step: 'cover', searches: 4 })

    expect(line).not.toContain('\n')
    expect(JSON.parse(line)).toEqual({
      step: 'cover',
      searches: 4,
      severity: 'INFO',
      message: '[scan] gemini usage',
      tag: 'scan',
    })
  })

  test('keeps the error and its stack in the one entry', () => {
    const cause = new TypeError('fetch failed')

    const entry = JSON.parse(structuredLine('ERROR', 'scan', 'scan failed', { error: cause }))

    expect(entry.severity).toBe('ERROR')
    expect(entry.error).toEqual({ name: 'TypeError', message: 'fetch failed', stack: cause.stack })
  })

  test('writes an error that is not an Error as text', () => {
    const entry = JSON.parse(structuredLine('WARNING', 'scan', 'odd', { error: 404 }))

    expect(entry.error).toBe('404')
  })

  test('never lets the context overwrite the severity or the message', () => {
    const entry = JSON.parse(
      structuredLine('WARNING', 'scan', 'odd', { severity: 'DEBUG', message: 'other' }),
    )

    expect(entry).toMatchObject({ severity: 'WARNING', message: '[scan] odd' })
  })

  test('still logs the message when the context cannot be serialized', () => {
    const cycle: Record<string, unknown> = {}
    cycle.self = cycle

    expect(JSON.parse(structuredLine('INFO', 'scan', 'loop', { cycle }))).toEqual({
      severity: 'INFO',
      message: '[scan] loop',
      tag: 'scan',
    })
  })
})

describe('the logger writing', () => {
  test('writes every level with its severity', () => {
    const written: string[] = []
    const logger = createLogger(
      'scan',
      () => {},
      (severity, tag, message) => written.push(`${severity} ${tag} ${message}`),
    )

    logger.info('a')
    logger.warn('b')
    logger.error('c')

    expect(written).toEqual(['INFO scan a', 'WARNING scan b', 'ERROR scan c'])
  })
})
