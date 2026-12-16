import { describe, expect, test } from 'bun:test'
import { createHash } from 'node:crypto'
import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

// The vineyard photographs shipped in the app and their catalogue: every entry has
// its file, intact, at the size the screens are drawn for, and no name points at two
// places. Which landscape an origin gives is checked by scripts/check-landscapes.sh,
// against the app's own Swift code.

type Entry = {
  id: string
  country: string
  aliases: string[]
  file: string
  bytes: number
  sha256: string
  sky: string
  ground: string
}

const folder = join(import.meta.dir, '../../ios/Vinarium/Resources/Landscapes')
const catalogue = JSON.parse(readFileSync(join(folder, 'landscapes.json'), 'utf8')) as {
  width: number
  height: number
  fallback: string
  assets: Entry[]
}

// The canvas size a WebP declares: lossy (VP8), lossless (VP8L) or extended (VP8X).
const webpSize = (data: Buffer): { width: number; height: number } => {
  expect(data.toString('ascii', 0, 4)).toBe('RIFF')
  expect(data.toString('ascii', 8, 12)).toBe('WEBP')
  const chunk = data.toString('ascii', 12, 16)
  if (chunk === 'VP8X') {
    return { width: 1 + data.readUIntLE(24, 3), height: 1 + data.readUIntLE(27, 3) }
  }
  if (chunk === 'VP8L') {
    const bits = data.readUInt32LE(21)
    return { width: 1 + (bits & 0x3fff), height: 1 + ((bits >> 14) & 0x3fff) }
  }
  expect(chunk).toBe('VP8 ')
  return { width: data.readUInt16LE(26) & 0x3fff, height: data.readUInt16LE(28) & 0x3fff }
}

// The app's folding (VineyardAtlas.folded): case, accents and punctuation ignored.
const folded = (text: string) =>
  text
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim()

describe('vineyard landscapes', () => {
  test('120 landscapes over 33 countries, the neutral one included', () => {
    expect(catalogue.assets).toHaveLength(120)
    expect(catalogue.assets.find(({ id }) => id === catalogue.fallback)?.country).toBe('XX')
    const countries = new Set(catalogue.assets.map(({ country }) => country))
    countries.delete('XX')
    expect(countries.size).toBe(33)
  })

  test('every picture is the one catalogued, square at the catalogue size', () => {
    for (const entry of catalogue.assets) {
      const data = readFileSync(join(folder, entry.file))
      expect({ id: entry.id, bytes: data.byteLength }).toEqual({ id: entry.id, bytes: entry.bytes })
      expect(createHash('sha256').update(data).digest('hex')).toBe(entry.sha256)
      expect(webpSize(data)).toEqual({ width: catalogue.width, height: catalogue.height })
      expect(entry.sky).toMatch(/^#[0-9a-f]{6}$/)
      expect(entry.ground).toMatch(/^#[0-9a-f]{6}$/)
    }
  })

  test('the folder holds the catalogued pictures and nothing else', () => {
    const files = readdirSync(folder).filter((name) => name.endsWith('.webp'))
    expect(files.sort()).toEqual(catalogue.assets.map(({ file }) => file).sort())
  })

  test('no name points at two landscapes', () => {
    const owners = new Map<string, string>()
    for (const entry of catalogue.assets) {
      for (const alias of entry.aliases) {
        const key = folded(alias)
        expect(key.length).toBeGreaterThan(0)
        expect({ alias, owner: owners.get(key) ?? entry.id }).toEqual({ alias, owner: entry.id })
        owners.set(key, entry.id)
      }
    }
    expect(owners.size).toBe(788)
  })
})
