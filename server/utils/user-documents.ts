import type { CollectionReference, DocumentData, WriteBatch } from 'firebase-admin/firestore'
import {
  evictFromRequestCache,
  isInRequestCache,
  memoizedPerRequest,
  rememberInRequestCache,
} from '~/system/request-cache'
import {
  compositeId,
  deleteAllOwnedBy,
  readDocuments,
  transactionally,
  withoutAbsentFields,
} from '~/utils/firestore'

// The two shapes most private documents take, written once for every
// repository that stores one: a document per user, and a document per user and
// thing they hold an opinion of. Each repository keeps its own collection,
// opened in its own file (the account deletion test reads it there), and exports
// its own names.

type OwnedDocument = DocumentData & { userId: string }

/** One document per user, whose id IS the user: a connection, an
 *  entitlement — there is one of each, nothing else to key it on and nothing
 *  to query. Memoized for the request; a write is remembered, so the rest of
 *  the request reads what was written without asking Firestore again. */
export const oneDocumentPerUser = <T extends OwnedDocument>({
  collection,
  cacheKeyOf,
}: {
  collection: () => CollectionReference<T>
  cacheKeyOf: (userId: T['userId']) => string
}) => ({
  findByUser: (userId: T['userId']): Promise<T | undefined> =>
    memoizedPerRequest(cacheKeyOf(userId), async () =>
      (await collection().doc(userId).get()).data(),
    ),

  /** Every user's document, for a nightly job: one read each. Not memoized —
   *  the job passes over each user once. */
  findAll: async (): Promise<T[]> => (await collection().get()).docs.map((doc) => doc.data()),

  /** Changes what is stored now, in one transaction. A `save` of a document read
   *  earlier in the request, or before a slow call, puts back a setting changed
   *  or a connection removed in between. `change` answers the whole document, or
   *  undefined to leave it as it is; Firestore may replay it, so it only computes.
   *  One read more than a `save`. */
  revise: async (
    userId: T['userId'],
    change: (stored: T | undefined) => T | undefined,
  ): Promise<T | undefined> => {
    const ref = collection().doc(userId)
    const current = await transactionally(async (tx) => {
      const stored = (await tx.get(ref)).data()
      const changed = change(stored)
      if (changed === undefined) return stored
      tx.set(ref, withoutAbsentFields(changed))
      return changed
    })
    rememberInRequestCache(cacheKeyOf(userId), Promise.resolve(current))
    return current
  },

  /** For a document written whole, whatever was stored: a first connection. One
   *  read before goes through `revise`. A full set rather than a merge: a field
   *  the document no longer holds has to disappear from what is stored. */
  save: async (document: T): Promise<T> => {
    await collection().doc(document.userId).set(withoutAbsentFields(document))
    rememberInRequestCache(cacheKeyOf(document.userId), Promise.resolve(document))
    return document
  },

  remove: async (userId: T['userId']): Promise<void> => {
    await collection().doc(userId).delete()
    evictFromRequestCache(cacheKeyOf(userId))
  },
})

/** The lookups of one document at a time a request made in one collection, for
 *  one user. */
type Lookups<T> = {
  /** By key, from the moment each is asked: an absent one is remembered too. */
  documents: Map<string, Promise<T | undefined>>
  /** The lookups asked in this turn, which leave as one read. */
  gathering?: { keys: Set<string>; read: Promise<Map<string, T | undefined>> }
  /** The keys a batch of this request writes. Nothing tells when it commits, so
   *  what is read of them, alone or with the whole collection, is never remembered. */
  enlisted: Set<string>
}

/** Once every promise already settled has run what waited on it: the resolvers
 *  of a list have all asked by then. */
const endOfTurn = () =>
  new Promise<void>((resolve) => {
    void Promise.resolve().then(() => process.nextTick(resolve))
  })

/** One document per user and thing — an item they rated, one they hearted,
 *  one they turned down — keyed by the pair, which IS the identity: the thing
 *  not held has no document at all, rather than one saying so.
 *
 *  With `cacheTag`, the user's documents are read once per request, shared in
 *  flight with the requests the app sends alongside, and every write forgets
 *  them; one document is then taken from that read when the request holds it.
 *  Without that read, the documents asked one by one in the same turn (a field
 *  of each row of a list) leave together, each asked once per request. */
export const oneDocumentPerUserAndKey = <T extends OwnedDocument>({
  collection,
  keyOf,
  cacheTag,
  legacyIdOf,
}: {
  collection: () => CollectionReference<T>
  keyOf: (document: T) => string
  cacheTag?: string
  /** The id a document had before ids took one separator. Read where the
   *  current one holds nothing, and removed with it, until the migration that
   *  moves the documents has run. */
  legacyIdOf?: (userId: T['userId'], key: string) => string
}) => {
  const idOf = (userId: T['userId'], key: string) => compositeId(userId, key)
  const allCacheKey = (userId: T['userId']) => `${cacheTag}:all:${userId}`
  const lookupsKey = (userId: T['userId']) => `${cacheTag}:one:${userId}`
  const lookupsOf = (userId: T['userId']) =>
    memoizedPerRequest<Lookups<T>>(lookupsKey(userId), () => ({
      documents: new Map(),
      enlisted: new Set(),
    }))
  /** The one place every write goes through to drop what the request remembers,
   *  exported for a write a repository makes beside this helper. */
  const forget = (userId: T['userId'], key: string, batch?: WriteBatch) => {
    if (!cacheTag) return
    evictFromRequestCache(allCacheKey(userId))
    const lookups = lookupsOf(userId)
    lookups.documents.delete(key)
    if (batch) lookups.enlisted.add(key)
  }
  const forgetAll = (userId: T['userId']) => {
    if (!cacheTag) return
    evictFromRequestCache(allCacheKey(userId))
    lookupsOf(userId).documents.clear()
  }
  // A document stored under both ids — written again before the migration
  // moved it — answers once, as written last: under its current id.
  const readAll = async (userId: T['userId']): Promise<T[]> => {
    const { docs } = await collection().where('userId', '==', userId).get()
    if (!legacyIdOf) return docs.map((doc) => doc.data())
    const byKey = new Map<string, T>()
    for (const doc of docs) {
      const document = doc.data()
      const key = keyOf(document)
      if (!byKey.has(key) || doc.ref.id === idOf(userId, key)) byKey.set(key, document)
    }
    return [...byKey.values()]
  }

  // Read on its own once a batch of this request writes one of them: neither kept nor
  // shared in flight, since it holds the old value until the batch commits.
  const findAllByUser = (userId: T['userId']): Promise<T[]> =>
    cacheTag && lookupsOf(userId).enlisted.size === 0
      ? memoizedPerRequest(allCacheKey(userId), () => readAll(userId), { shareInFlight: true })
      : readAll(userId)

  const readOne = async (userId: T['userId'], key: string): Promise<T | undefined> => {
    const stored = (await collection().doc(idOf(userId, key)).get()).data()
    if (stored || !legacyIdOf) return stored
    return (await collection().doc(legacyIdOf(userId, key)).get()).data()
  }

  const readTogether = async (userId: T['userId'], keys: readonly string[]) => {
    const stored = await readDocuments(
      collection(),
      keys.map((key) => idOf(userId, key)),
    )
    const found = new Map(keys.map((key, index) => [key, stored[index]]))
    if (!legacyIdOf) return found
    const missing = keys.filter((key) => !found.get(key))
    const legacy = await readDocuments(
      collection(),
      missing.map((key) => legacyIdOf(userId, key)),
    )
    for (const [index, key] of missing.entries()) found.set(key, legacy[index])
    return found
  }

  /** The read the lookups of this turn share. Closed as it starts, so a lookup
   *  asked after a write never joins one that began before it. */
  const gather = (userId: T['userId'], lookups: Lookups<T>) => {
    const keys = new Set<string>()
    const read = endOfTurn().then(() => {
      lookups.gathering = undefined
      return readTogether(userId, [...keys])
    })
    return { keys, read }
  }

  return {
    findAllByUser,
    forget,

    findOne: async (userId: T['userId'], key: string): Promise<T | undefined> => {
      if (!cacheTag) return readOne(userId, key)
      if (isInRequestCache(allCacheKey(userId)))
        return (await findAllByUser(userId)).find((document) => keyOf(document) === key)
      const lookups = lookupsOf(userId)
      if (lookups.enlisted.has(key)) return readOne(userId, key)
      const known = lookups.documents.get(key)
      if (known) return known
      lookups.gathering ??= gather(userId, lookups)
      lookups.gathering.keys.add(key)
      const found = lookups.gathering.read.then((documents) => documents.get(key))
      lookups.documents.set(key, found)
      return found
    },

    /** Enlisted in the caller's batch when it gives one. */
    save: async (document: T, batch?: WriteBatch): Promise<T> => {
      const ref = collection().doc(idOf(document.userId, keyOf(document)))
      const data = withoutAbsentFields(document)
      if (batch) batch.set(ref, data)
      else await ref.set(data)
      forget(document.userId, keyOf(document), batch)
      return document
    },

    /** Under the legacy id too, or a document the migration had not moved
     *  yet would come back. */
    remove: async (userId: T['userId'], key: string, batch?: WriteBatch): Promise<void> => {
      const refs = [idOf(userId, key), ...(legacyIdOf ? [legacyIdOf(userId, key)] : [])].map((id) =>
        collection().doc(id),
      )
      for (const ref of refs) {
        if (batch) batch.delete(ref)
        else await ref.delete()
      }
      forget(userId, key, batch)
    },

    removeAllByUser: async (userId: T['userId']): Promise<void> => {
      await deleteAllOwnedBy(collection(), userId)
      forgetAll(userId)
    },
  }
}
