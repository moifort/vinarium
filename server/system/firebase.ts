import { getApps, initializeApp } from 'firebase-admin/app'
import {
  DocumentReference,
  Firestore,
  getFirestore,
  Query,
  Transaction,
} from 'firebase-admin/firestore'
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
if (getApps().length === 0) {
  initializeApp()
  if (!process.env.FIRESTORE_EMULATOR_HOST) getFirestore().settings({ preferRest: true })
}

export const db = () => getFirestore()

// The client exports `AggregateQuery` as a type only; its class is taken from
// an instance, which `count()` builds without any network call.
const AggregateQuery = Object.getPrototypeOf(db().collection('_').count()).constructor

meterFirestoreReads({ Firestore, Query, AggregateQuery, Transaction, DocumentReference })
