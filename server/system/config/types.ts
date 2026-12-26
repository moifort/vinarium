import type { Brand } from 'ts-brand'

export type ApiToken = Brand<string, 'ApiToken'>
export type AdminToken = Brand<string, 'AdminToken'>
/** The server's own Cloud Run URL: the audience every admin ID token is minted for. */
export type SelfUrl = Brand<string, 'SelfUrl'>
export type GoogleApiKey = Brand<string, 'GoogleApiKey'>
export type SentryDsn = Brand<string, 'SentryDsn'>
/** The deployed revision, as `vinarium-node@<git sha>` — ties errors to source maps. */
export type SentryRelease = Brand<string, 'SentryRelease'>
/** The private bucket holding beverage attachments, e.g. `vinarium-prod-attachments`. */
export type AttachmentsBucket = Brand<string, 'AttachmentsBucket'>
/** Development only: the origin this server is reachable at, used to address the
 *  local object store from the simulator. */
export type PublicBaseUrl = Brand<string, 'PublicBaseUrl'>
