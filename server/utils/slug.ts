/** A text with its accents dropped and its letters kept: "Hélène" reads
 *  "Helene". Only the combining marks go — the accents a decomposed letter
 *  carries; a spacing mark such as "´" or "·" stays a character of its own.
 *  Every comparison that has to ignore accents starts here. */
export const withoutAccents = (value: string): string =>
  value.normalize('NFD').replace(/[\u0300-\u036f]/g, '')

/** A text folded for a loose comparison: no accents, no case, no surrounding
 *  space. "L'Étranger " and "l'etranger" are one title. */
export const foldedText = (value: string): string => withoutAccents(value).toLowerCase().trim()
