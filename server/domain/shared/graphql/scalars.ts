import { GraphQLError } from 'graphql'
import { ZodError } from 'zod'
import {
  AttachmentId,
  ByteSize,
  ContentType,
  FileName,
  SignedUrl,
} from '~/domain/attachment/primitives'
import {
  Appellation,
  BeverageId,
  BeverageName,
  Celsius,
  Classification,
  Cuvee,
  GrapeVariety,
  HexColor,
  Notes,
  Producer,
} from '~/domain/beverage/primitives'
import { CellarId, CellarName } from '~/domain/cellar/primitives'
import { CommentId, CommentText } from '~/domain/comment/primitives'
import { HouseholdId } from '~/domain/household/primitives'
import { JournalEntryId } from '~/domain/journal/primitives'
import { BottleDescription } from '~/domain/scan/primitives'
import {
  Country,
  Day,
  Eur,
  Latitude,
  Longitude,
  Percentage,
  PersonName,
  PlaceName,
  Region,
  UserId,
  Year,
} from '~/domain/shared/primitives'
import { Rating } from '~/domain/tasting/primitives'
import { builder } from './builder'

const validatedParse =
  <T>(name: string, parse: (value: unknown) => T) =>
  (value: unknown): T => {
    try {
      return parse(value)
    } catch (error) {
      const message =
        error instanceof ZodError
          ? error.issues.map(({ message }) => message).join(', ')
          : `Invalid ${name}`
      throw new GraphQLError(`Invalid value for ${name}: ${message}`, {
        extensions: { code: 'BAD_USER_INPUT' },
      })
    }
  }

builder.scalarType('UserId', {
  description:
    'A Firebase Auth user identifier, carried as an opaque non-empty string.\n\n' +
    'Every beverage and satellite record is owned by a `UserId`; the viewer identity ' +
    'is derived from the request Bearer token, so this is rarely passed as an input. ' +
    'Example: "KyTjMU39NBhfakGxExfqLmC5OYU2".',
  serialize: (value) => value as string,
  parseValue: validatedParse('UserId', UserId),
})

builder.scalarType('BeverageId', {
  description:
    'The unique identifier of a `Beverage`, formatted as a UUID v4.\n\n' +
    'Serves as the primary key of a bottle and as the pagination cursor on the ' +
    '`beverages` query (the `after` argument). Example: ' +
    '"f47ac10b-58cc-4372-a567-0e02b2c3d479".',
  serialize: (value) => value as string,
  parseValue: validatedParse('BeverageId', BeverageId),
})

builder.scalarType('JournalEntryId', {
  description:
    'The opaque identifier of a cellar journal entry, used as a page cursor.\n\n' +
    'Read it from `JournalEvents.endCursor` and pass it back as `journalEvents(after:)` ' +
    'to fetch the next page. Example: "Xk3v9Qb2LmT0pR7sYw1a".',
  serialize: (value) => value as string,
  parseValue: validatedParse('JournalEntryId', JournalEntryId),
})

builder.scalarType('HouseholdId', {
  description:
    'The unique identifier of a household, formatted as a UUID v4.\n\n' +
    'A household groups members who share a cellar. Example: ' +
    '"c9bf9e57-1685-4c89-bafb-ff5af830be8a".',
  serialize: (value) => value as string,
  parseValue: validatedParse('HouseholdId', HouseholdId),
})

builder.scalarType('BeverageName', {
  description:
    'The display name of a beverage, a non-empty string.\n\n' + 'Example: "Chateau Margaux".',
  serialize: (value) => value as string,
  parseValue: validatedParse('BeverageName', BeverageName),
})

builder.scalarType('Producer', {
  description:
    'The maker of a beverage, a non-empty string: a chateau, domaine, distillery or brewery.\n\n' +
    'Example: "Domaine de la Romanee-Conti".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Producer', Producer),
})

builder.scalarType('Notes', {
  description:
    'Free-form notes attached to a beverage, a non-empty string.\n\n' +
    'Personal remarks about the bottle. Example: "Bought on our trip to Bordeaux".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Notes', Notes),
})

builder.scalarType('Appellation', {
  description:
    'The appellation of a wine, a non-empty string (AOC, AOP, DOC and similar).\n\n' +
    'Example: "Saint-Emilion Grand Cru".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Appellation', Appellation),
})

builder.scalarType('Cuvee', {
  description:
    'The cuvee of a wine, a non-empty string.\n\n' +
    'The particular bottling the producer names on the label, apart from the estate ' +
    'and from the appellation. Example: "Les Pucelles".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Cuvee', Cuvee),
})

builder.scalarType('HexColor', {
  description:
    'A colour as six hexadecimal digits after a hash, lower case on the way out.\n\n' +
    'Example: "#d4b25c".',
  serialize: (value) => value as string,
  parseValue: validatedParse('HexColor', HexColor),
})

builder.scalarType('Classification', {
  description:
    'The official classification of a wine, a non-empty string.\n\n' +
    'Example: "Premier Grand Cru Classe".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Classification', Classification),
})

builder.scalarType('GrapeVariety', {
  description:
    'A single grape variety (cepage), a non-empty string.\n\n' +
    'A wine carries a list of these. Example: "Cabernet Sauvignon".',
  serialize: (value) => value as string,
  parseValue: validatedParse('GrapeVariety', GrapeVariety),
})

builder.scalarType('Celsius', {
  description:
    'A temperature in degrees Celsius, a number between -50 and 100.\n\n' +
    'Used for a wine serving temperature. Example: 16.',
  serialize: (value) => value as number,
  parseValue: validatedParse('Celsius', Celsius),
})

builder.scalarType('Country', {
  description:
    'A country name, a non-empty string.\n\n' +
    'The country a beverage comes from. Example: "France".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Country', Country),
})

builder.scalarType('Region', {
  description: 'A wine region, a non-empty string.\n\n' + 'Example: "Bourgogne".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Region', Region),
})

builder.scalarType('PersonName', {
  description:
    'A person name, a string of 1 to 200 characters.\n\n' +
    'Used for a gift giver or a household member display name. Example: "Marie Dupont".',
  serialize: (value) => value as string,
  parseValue: validatedParse('PersonName', PersonName),
})

builder.scalarType('PlaceName', {
  description:
    'A place name, a string of 1 to 200 characters.\n\n' +
    'The name of the shop or place where a bottle was bought. Example: "La Cave du Marais".',
  serialize: (value) => value as string,
  parseValue: validatedParse('PlaceName', PlaceName),
})

builder.scalarType('Year', {
  description:
    'A calendar year, an integer greater than or equal to 1800.\n\n' +
    'Used for a wine vintage and for the bounds of a drink window. Example: 2016.',
  serialize: (value) => value as number,
  parseValue: validatedParse('Year', Year),
})

builder.scalarType('Day', {
  description:
    'A calendar day in UTC, `YYYY-MM-DD`.\n\n' +
    'Used for the days of the admin metrics. Example: "2026-10-04".',
  serialize: (value) => value as string,
  parseValue: validatedParse('Day', Day),
})

builder.scalarType('Eur', {
  description:
    'An amount in euros, a non-negative number.\n\n' +
    'Used for a bottle purchase price. Example: 24.9.',
  serialize: (value) => value as number,
  parseValue: validatedParse('Eur', Eur),
})

builder.scalarType('Percentage', {
  description:
    'A percentage, a number between 0 and 100.\n\n' +
    'Used for alcohol content by volume. Example: 13.5.',
  serialize: (value) => value as number,
  parseValue: validatedParse('Percentage', Percentage),
})

builder.scalarType('Latitude', {
  description:
    'A geographic latitude in decimal degrees, a number between -90 and 90.\n\n' +
    'Part of the coordinates of a purchase place. Example: 44.8378.',
  serialize: (value) => value as number,
  parseValue: validatedParse('Latitude', Latitude),
})

builder.scalarType('Longitude', {
  description:
    'A geographic longitude in decimal degrees, a number between -180 and 180.\n\n' +
    'Part of the coordinates of a purchase place. Example: -0.5792.',
  serialize: (value) => value as number,
  parseValue: validatedParse('Longitude', Longitude),
})

builder.scalarType('Rating', {
  description:
    'A tasting rating, an integer from 1 to 5 (star rating).\n\n' +
    'Set on a consumed beverage. Example: 4.',
  serialize: (value) => value as number,
  parseValue: validatedParse('Rating', Rating),
})

builder.scalarType('AttachmentId', {
  description:
    'The unique identifier of an `Attachment`, formatted as a UUID v4.\n\n' +
    'Handed out when an upload slot is reserved, then used to register or delete ' +
    'the file. Example: "b2f1c0de-7a44-4e1b-9c3f-6d0a1f7e2b55".',
  serialize: (value) => value as string,
  parseValue: validatedParse('AttachmentId', AttachmentId),
})

builder.scalarType('FileName', {
  description:
    'The display name of an attached file, 1 to 255 characters.\n\n' +
    'Shown next to a document in the app; path separators are stripped, so this ' +
    'never designates a location. Example: "facture-margaux-2018.pdf".',
  serialize: (value) => value as string,
  parseValue: validatedParse('FileName', FileName),
})

builder.scalarType('ContentType', {
  description:
    'An IANA media type, lowercased.\n\n' +
    'Only the types an attachment may carry are accepted (JPEG, PNG, HEIC, HEIF, ' +
    'WebP and PDF); anything else is refused. Example: "image/jpeg".',
  serialize: (value) => value as string,
  parseValue: validatedParse('ContentType', ContentType),
})

builder.scalarType('ByteSize', {
  description:
    'A size in bytes, a non-negative integer.\n\n' +
    'An attachment may not exceed 10485760 bytes (10 MB). Example: 248312.',
  serialize: (value) => value as number,
  parseValue: validatedParse('ByteSize', ByteSize),
})

builder.scalarType('SignedUrl', {
  description:
    'A time-limited URL, signed by the server for exactly one file.\n\n' +
    'An upload URL lasts 15 minutes and expects a `PUT` carrying the exact ' +
    '`Content-Type` it was signed with; a download URL lasts one hour. Neither ' +
    'survives its window, and the bucket is unreachable by any other means.',
  serialize: (value) => value as string,
  parseValue: validatedParse('SignedUrl', SignedUrl),
})

builder.scalarType('BottleDescription', {
  description:
    'What someone types about a bottle, 1 to 300 characters once trimmed.\n\n' +
    'On its own it names the beverage for the AI to identify ' +
    '(example: "Grange des Pères 2016 rouge"); sent with a label photo it adds what ' +
    'the label does not show (example: "magnum, bought at the estate").',
  serialize: (value) => value as string,
  parseValue: validatedParse('BottleDescription', BottleDescription),
})

builder.scalarType('CellarId', {
  description:
    'The identifier of a cellar, an opaque non-empty string.\n\n' +
    'Listed by `cellars`; passed to the placement and cellar mutations to designate a cellar. ' +
    'Example: "hh_3b241101-e2bb-4255-8caf-4136c566a962".',
  serialize: (value) => value as string,
  parseValue: validatedParse('CellarId', CellarId),
})

builder.scalarType('CellarName', {
  description:
    'The name of a cellar, a string of 1 to 40 characters, trimmed.\n\n' + 'Example: "Garage".',
  serialize: (value) => value as string,
  parseValue: validatedParse('CellarName', CellarName),
})

builder.scalarType('CommentId', {
  description:
    'The unique identifier of a `Comment`.\n\n' +
    'A UUID for a comment written in the thread; a note written before the thread ' +
    'existed keeps a fixed id of letters, digits, dashes and underscores. ' +
    'Example: "b2f1c0de-7a44-4e1b-9c3f-6d0a1f7e2b55".',
  serialize: (value) => value as string,
  parseValue: validatedParse('CommentId', CommentId),
})

builder.scalarType('CommentText', {
  description:
    'What someone wrote about a bottle, 1 to 5000 characters once trimmed.\n\n' +
    'Leading and trailing whitespace is dropped; a blank text is refused. ' +
    'Example: "Cassis and cedar, the tannins have softened."',
  serialize: (value) => value as string,
  parseValue: validatedParse('CommentText', CommentText),
})
