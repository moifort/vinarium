import * as firebase from '~/system/firebase'

// The auth identity provider (Firebase Auth), kept separate from the Firestore
// module so the "Firestore only through repositories" boundary stays about data.

// Delete the Firebase Auth user — the identity behind an account deletion.
// Idempotent: an already-absent user (a retried deletion) counts as done rather
// than an error, so the account wipe can be replayed safely after a partial failure.
export const deleteAuthUser = async (uid: string): Promise<void> => {
  await firebase.ensureFirebase?.()
  const { getAuth } = await import('firebase-admin/auth')
  try {
    await getAuth().deleteUser(uid)
  } catch (error) {
    if ((error as { code?: string }).code === 'auth/user-not-found') return
    throw error
  }
}
