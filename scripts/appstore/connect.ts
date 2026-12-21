/**
 * The App Store Connect API, as the App Store scripts call it. Signs with the team key the
 * release workflow uses, found where Xcode and `altool` look for it on the Mac:
 * ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH say otherwise.
 */
import { createSign } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { join } from 'node:path'

const BUNDLE_ID = 'com.polyforms.vinarium.app'
const HOST = 'https://api.appstoreconnect.apple.com'

const keyId = process.env.ASC_KEY_ID ?? 'M7447599QX'
const issuerId = process.env.ASC_ISSUER_ID ?? '58ccb3ea-10df-4d1e-ae5c-02fba75ab425'
const keyPath =
  process.env.ASC_KEY_PATH ??
  join(homedir(), '.appstoreconnect/private_keys', `AuthKey_${keyId}.p8`)

/** A token lives twenty minutes, longer than any of these scripts. */
const token = (() => {
  const encode = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('base64url')
  const now = Math.floor(Date.now() / 1000)
  const head = encode({ alg: 'ES256', kid: keyId, typ: 'JWT' })
  const claims = encode({ iss: issuerId, iat: now, exp: now + 20 * 60, aud: 'appstoreconnect-v1' })
  const signature = createSign('SHA256')
    .update(`${head}.${claims}`)
    .sign({ key: readFileSync(keyPath, 'utf8'), dsaEncoding: 'ieee-p1363' })
    .toString('base64url')
  return `${head}.${claims}.${signature}`
})()

type Resource<Attributes> = {
  id: string
  type: string
  attributes: Attributes
  relationships?: Record<string, { data?: { id: string; type: string } | null }>
}
type Collection<Attributes> = { data: Resource<Attributes>[]; included?: Resource<unknown>[] }

const api = async <T>(path: string, init: RequestInit = {}): Promise<T> => {
  const response = await fetch(`${HOST}${path}`, {
    ...init,
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
  })
  if (!response.ok)
    throw new Error(`${init.method ?? 'GET'} ${path} → ${response.status} ${await response.text()}`)
  return (response.status === 204 ? undefined : await response.json()) as T
}

export const post = (path: string, data: unknown) =>
  api<unknown>(path, { method: 'POST', body: JSON.stringify({ data }) })

export const remove = (path: string) => api<void>(path, { method: 'DELETE' })

/** Every page of a collection, which the API cuts at 200. */
export const all = async <T>(path: string): Promise<Collection<T>> => {
  const data: Resource<T>[] = []
  const included: Resource<unknown>[] = []
  let next: string | undefined = `${path}${path.includes('?') ? '&' : '?'}limit=200`
  while (next) {
    const page: Collection<T> & { links?: { next?: string } } = await api(next)
    data.push(...page.data)
    included.push(...(page.included ?? []))
    next = page.links?.next?.replace(HOST, '')
  }
  return { data, included }
}

export const appId = async () => {
  const apps = await all<unknown>(`/v1/apps?filter[bundleId]=${BUNDLE_ID}`)
  const id = apps.data[0]?.id
  if (!id) throw new Error(`No app for ${BUNDLE_ID}`)
  return id
}
