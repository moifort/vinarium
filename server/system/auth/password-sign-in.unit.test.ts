import { describe, expect, test } from 'bun:test'
import { isSignInAllowed, isTestReader } from '~/system/auth/password-sign-in'

describe('password sign-in guard', () => {
  test('allows Apple and Google sign-ins for any reader', () => {
    expect(
      isSignInAllowed({
        provider: 'apple.com',
        email: 'reader@example.com',
        testUserEmails: [],
      }),
    ).toBe(true)
    expect(
      isSignInAllowed({
        provider: 'google.com',
        email: 'reader@example.com',
        testUserEmails: [],
      }),
    ).toBe(true)
  })

  test('allows password sign-in only for configured test reader emails', () => {
    const allowed = ['vinarium.e2e+ios@gmail.com']
    expect(
      isSignInAllowed({
        provider: 'password',
        email: 'Vinarium.E2E+iOS@gmail.com ',
        testUserEmails: allowed,
      }),
    ).toBe(true)
    expect(
      isSignInAllowed({
        provider: 'password',
        email: 'stranger@example.com',
        testUserEmails: allowed,
      }),
    ).toBe(false)
    expect(isTestReader(undefined, allowed)).toBe(false)
  })
})
