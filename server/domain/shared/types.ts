import type { Brand } from 'ts-brand'

export type UserId = Brand<string, 'UserId'>
/** What an account is entitled to. `premium` is a verified App Store purchase, the
 *  account's or a household member's. `free` is the plan of the accounts opened before
 *  2026-12-22, which keep it; `none` is everybody else's starting point, the app standing
 *  behind its subscription wall. */
export type Plan = 'none' | 'free' | 'premium'
export type Eur = Brand<number, 'Eur'>
export type Year = Brand<number, 'Year'>
export type Country = Brand<string, 'Country'>
export type Region = Brand<string, 'Region'>
export type Month = Brand<string, 'Month'>
/** A calendar day in UTC, `"2026-10-04"`: the unit the bill and the sessions are
 *  reported in. */
export type Day = Brand<string, 'Day'>
export type Count = Brand<number, 'Count'>
export type PersonName = Brand<string, 'PersonName'>
export type Latitude = Brand<number, 'Latitude'>
export type Longitude = Brand<number, 'Longitude'>
export type PlaceName = Brand<string, 'PlaceName'>
export type Percentage = Brand<number, 'Percentage'>
