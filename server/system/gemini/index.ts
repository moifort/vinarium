import { config } from '~/system/config/index'

const RETRY_DELAY_MS = 300
const TRANSIENT_STATUSES = new Set([429, 500, 502, 503, 504])

// What Gemini says the call cost. Thinking tokens bill at the output rate, so
// they are kept apart: the free allowance and the price are sized on these
// numbers (docs/freemium-economics.md), and the admin metrics recalibrate them
// against what is captured here.
export type GeminiUsage = {
  promptTokenCount?: number
  candidatesTokenCount?: number
  thoughtsTokenCount?: number
  totalTokenCount?: number
}

export type GeminiResponse = {
  candidates?: { content?: { parts?: { text?: string }[] } }[]
  usageMetadata?: GeminiUsage
}

const isTransientError = (error: unknown): boolean => {
  if (!error || typeof error !== 'object') return false
  const status =
    (error as { statusCode?: number; status?: number; response?: { status?: number } })
      .statusCode ??
    (error as { status?: number }).status ??
    (error as { response?: { status?: number } }).response?.status
  return status !== undefined && TRANSIENT_STATUSES.has(status)
}

/** One model asked, `timeoutMs` for each of its two attempts at most. A refused or
 *  overloaded call is sent again once. One that ran out of time is
 *  not: Google may have billed it, and twice the wait can pass the service's 60 s. */
export const callGemini = async (
  url: string,
  body: Record<string, unknown>,
  timeoutMs: number,
): Promise<GeminiResponse> => {
  const { googleApiKey } = config()
  let lastError: unknown
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      return await $fetch<GeminiResponse>(url, {
        method: 'POST',
        // The key travels in a header, never in the URL: a failed call's error
        // message quotes the URL, and that message gets logged and reported.
        headers: { 'content-type': 'application/json', 'x-goog-api-key': googleApiKey },
        timeout: timeoutMs,
        body,
      })
    } catch (error) {
      lastError = error
      if (attempt === 0 && isTransientError(error)) {
        await new Promise((resolve) => setTimeout(resolve, RETRY_DELAY_MS))
        continue
      }
      throw error
    }
  }
  throw lastError
}

export const responseTextOf = (response: GeminiResponse): string | undefined =>
  response.candidates?.[0]?.content?.parts?.find((p) => p.text)?.text
