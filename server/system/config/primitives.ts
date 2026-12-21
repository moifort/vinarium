import type { Environment } from '@apple/app-store-server-library'
import { make } from 'ts-brand'
import { z } from 'zod'
import { UserId } from '~/domain/shared/primitives'
import type { UserId as UserIdType } from '~/domain/shared/types'
import type {
  AdminToken as AdminTokenType,
  ApiToken as ApiTokenType,
  AscIssuerId as AscIssuerIdType,
  AscKeyId as AscKeyIdType,
  AscPrivateKey as AscPrivateKeyType,
  AscVendorNumber as AscVendorNumberType,
  AttachmentsBucket as AttachmentsBucketType,
  Ga4PropertyId as Ga4PropertyIdType,
  GcpBillingTable as GcpBillingTableType,
  GoogleApiKey as GoogleApiKeyType,
  PublicBaseUrl as PublicBaseUrlType,
  SelfUrl as SelfUrlType,
  SentryDsn as SentryDsnType,
  SentryRelease as SentryReleaseType,
} from '~/system/config/types'

export const ApiToken = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<ApiTokenType>()(v)
}

export const AdminToken = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<AdminTokenType>()(v)
}

// The service accounts whose Google ID tokens open `/admin/*`, comma-separated and
// compared lower case: the scheduler's invoker account and the deploy account,
// both named by Terraform (infra/admin-callers.tf). Blank: nobody gets in.
export const AdminCallers = (value: unknown): string[] =>
  z
    .string()
    .catch('')
    .parse(value)
    .split(',')
    .map((email) => email.trim().toLowerCase())
    .filter((email) => email.length > 0)

// The server's own Cloud Run URL: the audience every admin ID token is minted for.
export const SelfUrl = (value: unknown) => make<SelfUrlType>()(z.string().url().parse(value))

export const GoogleApiKey = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<GoogleApiKeyType>()(v)
}

export const SentryDsn = (value: unknown) => {
  // Any non-empty string, like the other config secrets: Sentry.init validates
  // the DSN format itself (warns and disables on a bad one) rather than throwing,
  // so a malformed value can't take down config() — which auth and scan also call.
  const v = z.string().min(1).parse(value)
  return make<SentryDsnType>()(v)
}

export const SentryRelease = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<SentryReleaseType>()(v)
}

// Pins signature verification to one App Store environment. Blank means both
// Production and Sandbox are tried, which is what a shipped app needs (TestFlight
// and review sign in Sandbox); `Xcode` is for the local StoreKit configuration file.
// Values match `@apple/app-store-server-library`'s `Environment` enum without
// importing the library at boot.
const APPLE_ENVIRONMENTS = ['Sandbox', 'Production', 'Xcode', 'LocalTesting'] as const

export const AppleEnvironment = (value: unknown) =>
  z.enum(APPLE_ENVIRONMENTS).parse(value) as Environment

// App Store Connect API key pieces, for the sales reports the admin metrics
// read. All-or-nothing at the call site: any of them missing simply means no
// revenue figure, never a crash.
export const AscIssuerId = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<AscIssuerIdType>()(v)
}

export const AscKeyId = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<AscKeyIdType>()(v)
}

export const AscPrivateKey = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<AscPrivateKeyType>()(v)
}

export const AscVendorNumber = (value: unknown) => {
  // The vendor number is all digits, so Nitro's runtime config coerces the
  // NITRO_ASC_VENDOR_NUMBER env var to a number before it ever reaches here.
  // Accept that and stringify it — a bare z.string() would throw at boot, which
  // is exactly what took the function down once the value was set.
  const v = z.coerce.string().min(1).parse(value)
  return make<AscVendorNumberType>()(v)
}

// The BigQuery billing export table, `project.dataset.table` — where actual GCP
// spend lives. Unset means the infra cost simply is not measured.
export const GcpBillingTable = (value: unknown) => {
  const v = z
    .string()
    .regex(/^[^.]+\.[^.]+\.[^.]+$/)
    .parse(value)
  return make<GcpBillingTableType>()(v)
}

// The GA4 property the sessions are read from — digits only, as GA4 Admin shows
// it (not the `G-…` measurement id). Unset means the sessions are not shown. A
// number in the environment reaches here as one, hence the coercion.
export const Ga4PropertyId = (value: unknown) => {
  const v = z.coerce.string().regex(/^\d+$/).parse(value)
  return make<Ga4PropertyIdType>()(v)
}

// The accounts granted Premium outright (the maker's own, a reviewer's), as one
// comma-separated list of Firebase uids. An override on top of a real entitlement,
// never the source of one.
export const PremiumUserIds = (value: unknown): UserIdType[] =>
  z
    .string()
    .parse(value ?? '')
    .split(',')
    .map((id) => id.trim())
    .filter((id) => id.length > 0)
    .map((id) => UserId(id))

export const AttachmentsBucket = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<AttachmentsBucketType>()(v)
}

export const PublicBaseUrl = (value: unknown) => {
  const v = z.string().url().parse(value)
  return make<PublicBaseUrlType>()(v)
}
