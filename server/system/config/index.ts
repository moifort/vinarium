import {
  AdminCallers,
  AdminToken,
  ApiToken,
  AppleEnvironment,
  AscIssuerId,
  AscKeyId,
  AscPrivateKey,
  AscVendorNumber,
  AttachmentsBucket,
  Ga4PropertyId,
  GcpBillingTable,
  GoogleApiKey,
  PremiumUserIds,
  PublicBaseUrl,
  SelfUrl,
  SentryDsn,
  SentryRelease,
} from '~/system/config/primitives'

export const config = () => {
  const runtimeConfig = useRuntimeConfig()
  return {
    apiToken: runtimeConfig.apiToken ? ApiToken(runtimeConfig.apiToken) : undefined,
    adminToken: runtimeConfig.adminToken ? AdminToken(runtimeConfig.adminToken) : undefined,
    adminCallers: AdminCallers(runtimeConfig.adminCallers),
    selfUrl: runtimeConfig.selfUrl ? SelfUrl(runtimeConfig.selfUrl) : undefined,
    googleApiKey: GoogleApiKey(runtimeConfig.googleApiKey),
    sentryDsn: runtimeConfig.sentryDsn ? SentryDsn(runtimeConfig.sentryDsn) : undefined,
    sentryRelease: runtimeConfig.sentryRelease
      ? SentryRelease(runtimeConfig.sentryRelease)
      : undefined,
    devUserId: runtimeConfig.devUserId || undefined,
    scanStub: Boolean(runtimeConfig.scanStub),
    appleEnvironment: runtimeConfig.appleEnvironment
      ? AppleEnvironment(runtimeConfig.appleEnvironment)
      : undefined,
    premiumUserIds: PremiumUserIds(runtimeConfig.premiumUserIds),
    ascIssuerId: runtimeConfig.ascIssuerId ? AscIssuerId(runtimeConfig.ascIssuerId) : undefined,
    ascKeyId: runtimeConfig.ascKeyId ? AscKeyId(runtimeConfig.ascKeyId) : undefined,
    ascPrivateKey: runtimeConfig.ascPrivateKey
      ? AscPrivateKey(runtimeConfig.ascPrivateKey)
      : undefined,
    ascVendorNumber: runtimeConfig.ascVendorNumber
      ? AscVendorNumber(runtimeConfig.ascVendorNumber)
      : undefined,
    gcpBillingTable: runtimeConfig.gcpBillingTable
      ? GcpBillingTable(runtimeConfig.gcpBillingTable)
      : undefined,
    gcpProjectId: runtimeConfig.firebaseProjectId || undefined,
    ga4PropertyId: runtimeConfig.ga4PropertyId
      ? Ga4PropertyId(runtimeConfig.ga4PropertyId)
      : undefined,
    attachmentsBucket: runtimeConfig.attachmentsBucket
      ? AttachmentsBucket(runtimeConfig.attachmentsBucket)
      : undefined,
    publicBaseUrl: PublicBaseUrl(runtimeConfig.publicBaseUrl),
  }
}
