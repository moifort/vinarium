/**
 * In-memory Firestore fake for unit tests. Records every created batch and every
 * direct (non-batched) write so tests can assert the atomicity contract: all
 * writes of an operation enlisted into one batch, committed exactly once, and
 * nothing applied when the commit fails.
 *
 * Test files mock the firebase module with the shared holder so file ordering
 * does not matter:
 *   mock.module('~/system/firebase', () => ({ db: fakeDb }))
 */
import { FieldPath, FieldValue, Filter, type Firestore, Timestamp } from 'firebase-admin/firestore'

type Doc = Record<string, unknown>
type Converter = {
  toFirestore: (data: Doc) => Doc
  fromFirestore: (snapshot: { data: () => Doc }) => Doc
}

export type FakeSnapshot = { exists: boolean; id: string; data: () => Doc | undefined }

export type FakeRef = {
  collection: string
  id: string
  converter?: Converter
  get: () => Promise<FakeSnapshot>
  set: (data: Doc, options?: { merge?: boolean }) => Promise<void>
  update: (data: Doc) => Promise<void>
  delete: () => Promise<void>
}

export type BatchOp =
  | { type: 'set'; ref: FakeRef; data: Doc }
  | { type: 'merge'; ref: FakeRef; data: Doc }
  | { type: 'update'; ref: FakeRef; data: Doc }
  | { type: 'delete'; ref: FakeRef }

export type FakeBatch = {
  ops: BatchOp[]
  commits: number
  set: (ref: FakeRef, data: Doc, options?: { merge?: boolean }) => FakeBatch
  update: (ref: FakeRef, data: Doc) => FakeBatch
  delete: (ref: FakeRef) => FakeBatch
  commit: () => Promise<void>
}

export type FakeTransaction = {
  get: (ref: FakeRef) => Promise<FakeSnapshot>
  set: (ref: FakeRef, data: Doc, options?: { merge?: boolean }) => FakeTransaction
  delete: (ref: FakeRef) => FakeTransaction
}

export type DirectWrite = { type: 'set' | 'update' | 'delete'; collection: string; id: string }

type FieldKey = string | FieldPath

type FakeQuery = {
  where: (field: FieldKey | Filter, op?: string, value?: unknown) => FakeQuery
  orderBy: (field: FieldKey, direction?: 'asc' | 'desc') => FakeQuery
  limit: (count: number) => FakeQuery
  offset: (count: number) => FakeQuery
  select: (...fields: FieldKey[]) => FakeQuery
  startAfter: (cursor: FakeSnapshot) => FakeQuery
  get: () => Promise<{ docs: Array<{ id: string; data: () => Doc; ref: FakeRef }> }>
  count: () => { get: () => Promise<{ data: () => { count: number } }> }
}

type FakeCollection = {
  withConverter: (converter: Converter) => FakeCollection
  doc: (id?: string) => FakeRef
  add: (data: Doc) => Promise<FakeRef>
  where: FakeQuery['where']
  orderBy: FakeQuery['orderBy']
  limit: FakeQuery['limit']
  select: FakeQuery['select']
  get: FakeQuery['get']
  count: FakeQuery['count']
}

export const createFakeFirestore = () => {
  const store = new Map<string, Map<string, Doc>>()
  const batches: FakeBatch[] = []
  const directWrites: DirectWrite[] = []
  // The writes each committed transaction applied, in order — lets a test prove a
  // read-modify-write went through one transaction rather than a bare set.
  const transactions: BatchOp[][] = []
  let commitError: Error | undefined
  const outages = new Map<string, Error>()
  let generatedIds = 0
  let docReads = 0
  let queryReads = 0
  // What a query is billed: every document it returns and every one an offset
  // skipped, with a floor of one read for a query that matched nothing.
  let queryDocReads = 0

  const docsOf = (collection: string) => {
    const existing = store.get(collection)
    if (existing) return existing
    const created = new Map<string, Doc>()
    store.set(collection, created)
    return created
  }

  // Resolve a document write the way Firestore does: FieldValue.increment
  // sentinels add to the stored number (`operand` is the transform's runtime
  // field), a Timestamp reads back as the Date the converter gives, nested maps
  // recurse, and a merge keeps whatever the write does not name. A batch and a
  // transaction store what a direct write stores.
  const resolveWrite = (existing: Doc | undefined, data: Doc, merge: boolean): Doc => {
    const result: Doc = merge ? { ...(existing ?? {}) } : {}
    for (const [key, value] of Object.entries(data)) {
      const current = merge ? existing?.[key] : undefined
      if (value instanceof FieldValue && 'operand' in value) {
        const operand = (value as unknown as { operand: number }).operand
        result[key] = (typeof current === 'number' ? current : 0) + operand
      } else if (value instanceof Timestamp) {
        result[key] = value.toDate()
      } else if (
        value &&
        typeof value === 'object' &&
        !(value instanceof Date) &&
        !Array.isArray(value)
      ) {
        result[key] = resolveWrite(current as Doc | undefined, value as Doc, merge)
      } else {
        result[key] = value
      }
    }
    return result
  }

  // Firestore rejects `undefined` anywhere in a document, including inside an
  // array: a fake that accepts it lets a write production refuses pass its test.
  const rejectUndefined = (value: unknown, path: string): void => {
    if (value === undefined) {
      throw new Error(`Cannot use "undefined" as a Firestore value (found at ${path})`)
    }
    if (Array.isArray(value)) {
      for (const [index, entry] of value.entries()) rejectUndefined(entry, `${path}[${index}]`)
      return
    }
    if (value === null || typeof value !== 'object' || value instanceof Date) return
    if (value instanceof FieldValue || value instanceof Timestamp) return
    for (const [key, entry] of Object.entries(value as Record<string, unknown>)) {
      rejectUndefined(entry, path ? `${path}.${key}` : key)
    }
  }

  const encode = (data: Doc, converter?: Converter): Doc =>
    converter ? converter.toFirestore(data) : data

  const decode = (raw: Doc | undefined, converter?: Converter): Doc | undefined => {
    if (raw === undefined) return undefined
    const copy = structuredClone(raw)
    return converter ? converter.fromFirestore({ data: () => copy }) : copy
  }

  const makeRef = (collection: string, id: string, converter?: Converter): FakeRef => ({
    collection,
    id,
    converter,
    get: async () => {
      docReads += 1
      const raw = docsOf(collection).get(id)
      const decoded = decode(raw, converter)
      return { exists: raw !== undefined, id, data: () => decoded }
    },
    set: async (data, options) => {
      const encoded = encode(data, converter)
      rejectUndefined(encoded, `${collection}/${id}`)
      directWrites.push({ type: 'set', collection, id })
      docsOf(collection).set(
        id,
        resolveWrite(docsOf(collection).get(id), encoded, options?.merge === true),
      )
    },
    // Like Firestore's update: merges into an existing document, and refuses to
    // create one. A caller racing with a deletion must fail, not resurrect a
    // ghost document holding only the field it wrote.
    update: async (data) => {
      rejectUndefined(data, `${collection}/${id}`)
      const existing = docsOf(collection).get(id)
      if (existing === undefined) {
        throw new Error(`NOT_FOUND: no document to update at ${collection}/${id}`)
      }
      directWrites.push({ type: 'update', collection, id })
      docsOf(collection).set(id, resolveWrite(existing, data, true))
    },
    delete: async () => {
      directWrites.push({ type: 'delete', collection, id })
      docsOf(collection).delete(id)
    },
  })

  const isDocumentIdField = (field: FieldKey): boolean =>
    field instanceof FieldPath && field.isEqual(FieldPath.documentId())

  const fieldValue = (id: string, data: Doc, field: FieldKey): unknown => {
    if (isDocumentIdField(field)) return id
    const path = typeof field === 'string' ? field : field.toString()
    if (!path.includes('.')) return data[path]
    let current: unknown = data
    for (const part of path.split('.')) {
      if (!current || typeof current !== 'object') return undefined
      current = (current as Doc)[part]
    }
    return current
  }

  const sortValue = (value: unknown) =>
    value instanceof Date ? value.getTime() : (value as number | string | null | undefined)

  // Firestore ranks null before all non-null values in ascending order.
  const compareValues = (left: unknown, right: unknown): number => {
    const a = sortValue(left)
    const b = sortValue(right)
    if (a === b) return 0
    if (a === null || a === undefined) return -1
    if (b === null || b === undefined) return 1
    return a < b ? -1 : a > b ? 1 : 0
  }

  type FieldFilter = [field: FieldKey, op: string, value: unknown]
  type Condition = FieldFilter | { or: FieldFilter[] }
  type OrderSpec = { field: FieldKey; direction: 'asc' | 'desc' }
  type QueryState = {
    filters: Condition[]
    orders: OrderSpec[]
    limit?: number
    offset?: number
    selected?: FieldKey[]
    startAfter?: { id: string; raw: Doc }
  }

  // Only the operators production code actually uses — fail loudly otherwise.
  const matchesFilter = (id: string, data: Doc, [field, op, value]: FieldFilter) => {
    const held = fieldValue(id, data, field)
    if (op === '==') return held === value
    if (op === '!=') return held !== undefined && held !== value
    if (op === '>') return held !== undefined && held !== null && compareValues(held, value) > 0
    if (op === '>=')
      // Firestore leaves out a document missing the field, as it does on order.
      return held !== undefined && held !== null && compareValues(held, value) >= 0
    if (op === 'in') return Array.isArray(value) && value.includes(held)
    if (op === 'array-contains') return Array.isArray(held) && held.includes(value)
    if (op === 'array-contains-any')
      return (
        Array.isArray(held) && Array.isArray(value) && value.some((wanted) => held.includes(wanted))
      )
    throw new Error(
      `fake-firestore only supports '==', '!=', '>', '>=', 'in', 'array-contains' and ` +
        `'array-contains-any' queries, got '${op}'`,
    )
  }

  // A Filter hides its parts behind private accessors. Only an OR of plain field
  // filters is read, the one shape production code builds.
  type FilterParts = {
    _getOperator: () => string
    _getFilters?: () => FilterParts[]
    _getField?: () => FieldKey
    _getValue?: () => unknown
  }
  const conditionOf = (field: FieldKey | Filter, op?: string, value?: unknown): Condition => {
    if (!(field instanceof Filter)) return [field, op ?? '', value]
    const parts = field as unknown as FilterParts
    if (parts._getOperator() !== 'OR' || !parts._getFilters)
      throw new Error('fake-firestore only supports Filter.or of field filters')
    return {
      or: parts._getFilters().map((part) => {
        if (!part._getField || !part._getValue)
          throw new Error('fake-firestore only supports Filter.or of field filters')
        return [part._getField(), part._getOperator(), part._getValue()]
      }),
    }
  }

  const matches = (id: string, data: Doc, condition: Condition) =>
    Array.isArray(condition)
      ? matchesFilter(id, data, condition)
      : condition.or.some((filter) => matchesFilter(id, data, filter))

  const makeQuery = (collection: string, state: QueryState, converter?: Converter): FakeQuery => ({
    where: (field, op, value) =>
      makeQuery(
        collection,
        { ...state, filters: [...state.filters, conditionOf(field, op, value)] },
        converter,
      ),
    orderBy: (field, direction = 'asc') =>
      makeQuery(
        collection,
        { ...state, orders: [...state.orders, { field, direction }] },
        converter,
      ),
    limit: (count) => makeQuery(collection, { ...state, limit: count }, converter),
    offset: (count) => makeQuery(collection, { ...state, offset: count }, converter),
    select: (...fields) => makeQuery(collection, { ...state, selected: fields }, converter),
    // Like Firestore, the cursor is the snapshot's stored position (its sort values
    // then its id), so it works for a document the query itself would not return.
    startAfter: (cursor) =>
      makeQuery(
        collection,
        {
          ...state,
          startAfter: {
            id: cursor.id,
            raw: docsOf(collection).get(cursor.id) ?? cursor.data() ?? {},
          },
        },
        converter,
      ),
    get: async () => {
      queryReads += 1
      let matching = [...docsOf(collection).entries()].filter(([id, data]) => {
        if (!state.filters.every((filter) => matches(id, data, filter))) return false
        // Firestore's orderBy drops any document missing an ordered field (null is kept).
        return state.orders.every(({ field }) => fieldValue(id, data, field) !== undefined)
      })
      const compare = ([idA, a]: [string, Doc], [idB, b]: [string, Doc]) => {
        for (const { field, direction } of state.orders) {
          const primary = compareValues(fieldValue(idA, a, field), fieldValue(idB, b, field))
          if (primary !== 0) return direction === 'desc' ? -primary : primary
        }
        const tie = idA < idB ? -1 : idA > idB ? 1 : 0
        const lastDirection = state.orders.at(-1)?.direction ?? 'asc'
        return lastDirection === 'desc' ? -tie : tie
      }
      if (state.orders.length > 0) matching.sort(compare)
      const cursor = state.startAfter
      if (cursor) matching = matching.filter((entry) => compare(entry, [cursor.id, cursor.raw]) > 0)
      const before = matching.length
      if (state.offset !== undefined) matching = matching.slice(state.offset)
      const skipped = before - matching.length
      if (state.limit !== undefined) matching = matching.slice(0, state.limit)
      queryDocReads += Math.max(1, skipped + matching.length)
      return {
        docs: matching.map(([id, data]) => {
          const decoded =
            state.selected !== undefined && state.selected.length === 0
              ? {}
              : (decode(data, converter) ?? {})
          return {
            id,
            data: () => decoded,
            ref: makeRef(collection, id, converter),
          }
        }),
      }
    },
    // Aggregation count: like Firestore, one billed query round-trip, no documents.
    count: () => ({
      get: async () => {
        queryReads += 1
        const matching = [...docsOf(collection).entries()].filter(([id, data]) =>
          state.filters.every((filter) => matches(id, data, filter)),
        )
        return { data: () => ({ count: matching.length }) }
      },
    }),
  })

  const reachable = (name: string): FakeCollection => {
    const outage = outages.get(name)
    if (outage) throw outage
    return makeCollection(name)
  }

  const makeCollection = (name: string, converter?: Converter): FakeCollection => ({
    withConverter: (next) => makeCollection(name, next),
    doc: (id) => makeRef(name, id ?? `generated-${++generatedIds}`, converter),
    add: async (data) => {
      const ref = makeRef(name, `generated-${++generatedIds}`, converter)
      await ref.set(data)
      return ref
    },
    where: (field, op, value) =>
      makeQuery(name, { filters: [conditionOf(field, op, value)], orders: [] }, converter),
    orderBy: (field, direction) =>
      makeQuery(name, { filters: [], orders: [] }, converter).orderBy(field, direction),
    limit: (count) => makeQuery(name, { filters: [], orders: [] }, converter).limit(count),
    select: (...fields) =>
      makeQuery(name, { filters: [], orders: [] }, converter).select(...fields),
    get: () => makeQuery(name, { filters: [], orders: [] }, converter).get(),
    count: () => makeQuery(name, { filters: [], orders: [] }, converter).count(),
  })

  // The writes of a batch or a transaction, all or none: each is worked out on
  // what the ones before it leave, and nothing is stored before the last one is.
  const applyTogether = (ops: readonly BatchOp[]) => {
    const staged = new Map<string, { ref: FakeRef; doc: Doc | undefined }>()
    for (const op of ops) {
      const { collection, id, converter } = op.ref
      const path = `${collection}/${id}`
      const before = staged.get(path)
      const existing = before ? before.doc : docsOf(collection).get(id)
      if (op.type === 'update' && existing === undefined)
        throw new Error(`NOT_FOUND: no document to update at ${path}`)
      const doc =
        op.type === 'delete'
          ? undefined
          : resolveWrite(
              existing,
              op.type === 'update' ? op.data : encode(op.data, converter),
              op.type !== 'set',
            )
      staged.set(path, { ref: op.ref, doc })
    }
    for (const { ref, doc } of staged.values())
      if (doc) docsOf(ref.collection).set(ref.id, doc)
      else docsOf(ref.collection).delete(ref.id)
  }

  // Refused as it is enlisted, as Firestore does: nothing of the batch or of the
  // transaction is written.
  const enlistedSet = (ref: FakeRef, data: Doc, options?: { merge?: boolean }): BatchOp => {
    rejectUndefined(encode(data, ref.converter), `${ref.collection}/${ref.id}`)
    return { type: options?.merge ? 'merge' : 'set', ref, data }
  }

  const makeBatch = (): FakeBatch => {
    const ops: BatchOp[] = []
    const batch: FakeBatch = {
      ops,
      commits: 0,
      // A merge set is recorded as an update that may create the document, which is
      // what Firestore does with `{ merge: true }`.
      set: (ref, data, options) => {
        ops.push(enlistedSet(ref, data, options))
        return batch
      },
      update: (ref, data) => {
        rejectUndefined(data, `${ref.collection}/${ref.id}`)
        ops.push({ type: 'update', ref, data })
        return batch
      },
      delete: (ref) => {
        ops.push({ type: 'delete', ref })
        return batch
      },
      commit: async () => {
        if (commitError) throw commitError
        // Firestore refuses a batch of more than 500 writes outright.
        if (ops.length > 500)
          throw new Error(`INVALID_ARGUMENT: ${ops.length} writes in one batch, 500 at most`)
        applyTogether(ops)
        batch.commits += 1
      },
    }
    batches.push(batch)
    return batch
  }

  // Transactions run one after another rather than concurrently. Real Firestore
  // aborts and retries the loser of a contended write; serialising the bodies
  // reaches the same end state and makes a concurrency test deterministic instead
  // of retry-dependent.
  let transactionQueue: Promise<unknown> = Promise.resolve()

  const runTransaction = <T>(run: (tx: FakeTransaction) => Promise<T>): Promise<T> => {
    const result = transactionQueue.then(async () => {
      const writes: BatchOp[] = []
      const tx: FakeTransaction = {
        get: async (ref) => {
          docReads += 1
          const raw = docsOf(ref.collection).get(ref.id)
          const decoded = decode(raw, ref.converter)
          return { exists: raw !== undefined, id: ref.id, data: () => decoded }
        },
        set: (ref, data, options) => {
          writes.push(enlistedSet(ref, data, options))
          return tx
        },
        delete: (ref) => {
          writes.push({ type: 'delete', ref })
          return tx
        },
      }
      const value = await run(tx)
      // Applied only once the body succeeded — a throw leaves the store untouched.
      applyTogether(writes)
      transactions.push(writes)
      return value
    })
    // The queue must keep flowing even when a transaction throws, or every later
    // one would inherit the rejection.
    transactionQueue = result.catch(() => undefined)
    return result
  }

  const getAll = async (...refs: FakeRef[]) => {
    docReads += refs.length
    return refs.map((ref) => {
      const raw = docsOf(ref.collection).get(ref.id)
      const decoded = decode(raw, ref.converter)
      return { exists: raw !== undefined, id: ref.id, data: () => decoded }
    })
  }

  return {
    db: {
      collection: reachable,
      batch: makeBatch,
      getAll,
      runTransaction,
    } as unknown as Firestore,
    seed: (collection: string, id: string, data: Doc) => {
      const col = docsOf(collection)
      const overwriting = col.has(id)
      col.set(id, { ...data })
      // A test mutating a seeded doc directly bypasses repository.save() and its
      // cache eviction; drop the per-request cache so the next call sees the write.
      if (overwriting) {
        try {
          const event = (
            globalThis as unknown as { useEvent?: () => { context?: Record<string, unknown> } }
          ).useEvent?.()
          if (event?.context) delete event.context._queryCache
        } catch {
          // Outside a request there is no cache to drop.
        }
      }
    },
    snapshot: (collection: string) => new Map(docsOf(collection)),
    /** One stored document, or null. */
    data: (collection: string, id: string) => docsOf(collection).get(id) ?? null,
    batches,
    directWrites,
    transactions,
    // Firestore round-trips (document gets + query gets) — lets tests assert read budgets
    get reads() {
      return docReads + queryReads
    },
    // Keyed document gets only (ref.get + getAll) — one read per document fetched
    get docReads() {
      return docReads
    },
    // Collection query gets only — a scan counts 1 whatever the number of docs returned,
    // so asserting queryReads === 0 is the proof that a path never scans a collection
    get queryReads() {
      return queryReads
    },
    // Documents billed by collection queries (returned + skipped by an offset) —
    // the cost that grows with the data, where queryReads only counts round-trips
    get queryDocReads() {
      return queryDocReads
    },
    failCommitsWith: (error: Error) => {
      commitError = error
    },
    // One collection out of reach while the others answer.
    failCollectionWith: (collection: string, error: Error) => {
      outages.set(collection, error)
    },
  }
}

export type FakeFirestore = ReturnType<typeof createFakeFirestore>

const holder = { current: createFakeFirestore() }

export const resetFakeFirestore = () => {
  holder.current = createFakeFirestore()
  startFakeRequest()
  return holder.current
}

/** Give the next calls a fresh, stable request context so memoizedPerRequest()
 *  caches within it (mirroring one HTTP request). Each test starts one; a test
 *  that spans two requests (a screen read, then a mutation) starts the second. */
export const startFakeRequest = () => {
  const context: Record<string, unknown> = {}
  ;(globalThis as unknown as { useEvent: () => unknown }).useEvent = () => ({ context })
}

export const fakeDb = () => holder.current.db
