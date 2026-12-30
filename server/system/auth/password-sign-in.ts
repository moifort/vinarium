// Whether a Firebase sign-in may reach the API. Vinarium's readers sign in with Apple or
// Google; the email/password provider exists only so the iOS production smoke test on the
// Mac's simulator can sign its throwaway test reader in (Apple's sheet cannot be driven by a
// test). A password token is accepted for those emails alone (and on the local Auth emulator
// in dev builds, where every E2E scenario creates its own throwaway emulator account).
export const isSignInAllowed = ({
  provider,
  email,
  testUserEmails,
}: {
  provider: string | undefined
  email: string | undefined
  testUserEmails: string[]
}): boolean => {
  if (provider !== 'password') return true
  if (import.meta.dev && process.env.FIREBASE_AUTH_EMULATOR_HOST) return true
  return isTestReader(email, testUserEmails)
}

/** Whether this sign-in email is one of the end-to-end runs' test readers
 *  (`NITRO_TEST_USER_EMAILS`), compared trimmed and lower-cased. */
export const isTestReader = (email: string | undefined, testUserEmails: string[]): boolean =>
  email !== undefined && testUserEmails.includes(email.trim().toLowerCase())
