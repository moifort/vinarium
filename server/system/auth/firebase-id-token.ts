/** Why a reader's request was refused, for our own log: the app is always told 401. */
export type ReaderRefusal =
  'missing-token' | 'expired' | 'invalid' | 'certificates-unavailable' | 'unrecognised'

/** The reason behind an error of firebase-admin's `verifyIdToken`. The library gives one code,
 *  `auth/argument-error`, to a forged token and to Google's keys it could not download: only the
 *  message tells them apart. Its wording is no contract, so a message known to neither side is
 *  `unrecognised`, never taken for a bad token. */
export const readerRefusalOf = (error: unknown): ReaderRefusal => {
  const { code, message } = (error ?? {}) as { code?: unknown; message?: unknown }
  if (code === 'auth/id-token-expired') return 'expired'
  if (typeof message !== 'string') return 'unrecognised'
  if (/^Error (?:fetching public keys|while making request)/.test(message))
    return 'certificates-unavailable'
  return /^(?:Firebase ID token|Decoding Firebase ID token|verifyIdToken\(\))/.test(message)
    ? 'invalid'
    : 'unrecognised'
}
