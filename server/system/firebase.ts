import type { Firestore } from 'firebase-admin/firestore'
import { recordBootStep } from '~/system/boot-marks'
import { meterFirestoreReads } from '~/system/read-meter'

// Over REST rather than gRPC: a cold instance's first read no longer loads the
// gRPC stack and its protos (on Shiori, same stack, the first read went from 163
// to 121 ms). Queries, `getAll`, `count()` and transactions are all served over
// REST; only listeners need gRPC, and the server uses none. `settings` may be
// called once, before the first use: hence inside the guard.
// Not against the emulator: over REST the client still fetches a Google access
// token before every call, which fails with no credentials (CI) or expired ones
// (a laptop), so every read errors out. Over gRPC it talks to the emulator
// without credentials.
//
// Loaded on the first request that needs Firebase rather than at module evaluation,
// so the container binds its port before importing firebase-admin.
let firestoreInstance: Firestore | undefined
let readyPromise: Promise<Firestore> | undefined

export const ensureFirebase = (): Promise<Firestore> => {
  if (firestoreInstance) return Promise.resolve(firestoreInstance)
  if (!readyPromise) {
    const started = performance.now()
    readyPromise = Promise.all([
      import('firebase-admin/app'),
      import('firebase-admin/firestore'),
    ]).then(([appMod, firestoreMod]) => {
      if (appMod.getApps().length === 0) {
        appMod.initializeApp()
        if (!process.env.FIRESTORE_EMULATOR_HOST)
          firestoreMod.getFirestore().settings({ preferRest: true })
      }
      const instance = firestoreMod.getFirestore()
      // The client exports `AggregateQuery` as a type only; its class is taken from
      // an instance, which `count()` builds without any network call.
      const AggregateQuery = Object.getPrototypeOf(instance.collection('_').count()).constructor
      meterFirestoreReads({
        Firestore: firestoreMod.Firestore,
        Query: firestoreMod.Query,
        AggregateQuery,
        Transaction: firestoreMod.Transaction,
        DocumentReference: firestoreMod.DocumentReference,
      })
      firestoreInstance = instance
      recordBootStep('firebaseMs', performance.now() - started)
      return instance
    })
  }
  return readyPromise
}

export const db = (): Firestore => {
  if (!firestoreInstance) {
    throw new Error('Firestore not initialized — ensureFirebase() must run before db()')
  }
  return firestoreInstance
}
