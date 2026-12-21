import { describe, expect, test } from 'bun:test'
import { foldedText, withoutAccents } from '~/utils/slug'

describe('withoutAccents', () => {
  test('drops the accents and keeps the letters', () => {
    expect(withoutAccents('Hélène Ève crème brûlée Ñandú')).toBe('Helene Eve creme brulee Nandu')
  })

  // Only the combining marks go: a spacing accent or a middle dot stays a
  // character of its own, which slugify turns into a separator.
  test('leaves the spacing marks', () => {
    expect(withoutAccents('Pa`rt l·l')).toBe('Pa`rt l·l')
  })
})

describe('foldedText', () => {
  test('ignores accents, case and surrounding space', () => {
    expect(foldedText(" L'Étranger ")).toBe(foldedText("l'etranger"))
  })
})
