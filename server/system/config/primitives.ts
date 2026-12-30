import type { Environment } from '@apple/app-store-server-library'
import { make } from 'ts-brand'
import { z } from 'zod'
import { UserId } from '~/domain/shared/primitives'
import type { UserId as UserIdType } from '~/domain/shared/types'
import type {
  ApiToken as ApiTokenType,
  AttachmentsBucket as AttachmentsBucketType,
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

// The sign-in emails allowed to authenticate by password for the short production
// smoke test (`NITRO_TEST_USER_EMAILS`), comma-separated and compared lower case.
export const TestUserEmails = (value: unknown): string[] => AdminCallers(value)

export const AttachmentsBucket = (value: unknown) => {
  const v = z.string().min(1).parse(value)
  return make<AttachmentsBucketType>()(v)
}

export const PublicBaseUrl = (value: unknown) => {
  const v = z.string().url().parse(value)
  return make<PublicBaseUrlType>()(v)
}
