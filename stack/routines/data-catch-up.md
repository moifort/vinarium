---
id: data-catch-up
scope: project
runtime: server
cadence: "0 3 * * *"
title: "Vinarium data catch-up (nightly)"
---

Nightly catch-up of Vinarium's content records (repository `/Users/thibaut/Code/vinarium`): first
answer what readers reported wrong on a page (« Signaler une erreur »), then fill what old records
lack (genre, subgenres, first publication year, synopsis, ISBN, page count, publisher, cover) from
free sources found in this session, write both as one forward-only migration, and merge it once
CI is green. This is the only thing it does: no server job writes guessed facts into production,
and the daily health routine only counts the gaps. Report in the person's language. Work inline,
never a subagent.

It runs after the nightly passes that create records (library syncs, imports): placed before them, it
finds nothing to fill and their records wait a whole day. Compare its hour with theirs, and count
the records created since by their creation time in the database, not by a date the record carries
(a purchase date is older).

## Standing authorisation
The person authorised this routine to push branches named `claude/catch-up-<date>`, to open a pull
request from them, to **merge it once every one of its checks is green**, and to watch `main` to
the end of its deploy, the migration step included. Nothing else: never push to `main` directly,
never merge a red, pending or partial pull request, never tag, never deploy or migrate by hand.
Every other rule of the project's `CLAUDE.md` and of the stack rules applies.

## State between nights
`<data dir>/state.md` (persistent across runs) lists the works already filled with their migration
number, the works looked up with nothing reliable found, with the date, and the reports still
open with the nights they have been tried. Read it first; rewrite
it last. A work found empty-handed is tried again after 30 days, not before.
A search is recorded per edition (its volume, format and ISBN beside the title) and per field, with
what it gave: found, nothing reliable, or left out. Only the field searched on that same edition
waits 30 days: another volume or format of the same work, or a field left out that night, does not.
An older line that does not say which edition or field it covers holds nothing back. A `<data dir>/lock`
younger than 5 hours means the previous night still runs: stop and say so.

## 1. Last night
A `claude/catch-up-*` pull request still open: read its checks; red, fix it on its branch first;
green, merge it. Never more than one open: tonight's batch waits, except the readers' reports,
whose migration joins that branch so the 24 hours hold.

## 2. Readers' reports first
The app promises a reported page is checked and corrected **within 24 hours**: every open report
is answered tonight, before any gap is filled, and never counts against the 200 works.

Read the reports collection (`data-reports`, `status == "open"`) with the read-only
configuration. Each names its reader, the problem picked (`missing-series`, `wrong-series`,
`wrong-book`, `wrong-synopsis`, `wrong-cover`, `wrong-details`, or `other` with the reader's
`note`), where the page was opened (`library`, `friend`, `discovery`) and the book as the page
showed it (`bookId` for a library book, `releaseKey` for a shared release, else title, authors,
format, language, saga and volume, ISBN, publisher). Several reports of one book are one case.

For each case:
- **Find the record the page draws**: the book by `bookId`; the shared release by `releaseKey`,
  else by its key from title, first author, format and language; the saga catalogue the page's
  row reads. Read what it holds now: the page may have changed since.
- **Check the problem against free sources** (step 4's), starting from the problem picked: a
  missing saga is looked up with its volume number; a wrong book compares title, author and
  edition with the record's ISBN; a wrong cover is checked by ISBN. A report that turns out
  right is fixed; one the sources contradict is dismissed, with the source that says so.
- **Find why it was wrong**: which write put the wrong value there (an AI description, a scan, an
  import, a catalogue), from the record's own dates and the server's logs. When the cause is the
  code (a rule that drops or overwrites a value), name the file and the mechanism in the report;
  never fix code here.
- **The fix goes in tonight's migration** (step 5): the reported field, on the record the page
  draws, corrected even where a scan or an import set it, since the reader said it is wrong;
  the shared catalogue when the error is there, for every reader. The migration also writes each
  report's `status` (`fixed` or `dismissed`), its `verdict` (one sentence: what was wrong, the
  source, the cause) and `handledAt`; a second run writes nothing.

A case the sources cannot settle stays `open` with a verdict saying what was searched, and is
tried again the next night; after three nights it is `dismissed` as unconfirmed.

## 3. Extract (read only)
Read the content collection once with the read-only observer configuration (the daily health
routine's audit script when the project has one). List the incomplete records grouped by work:
title, authors, edition language, format, the fields each lacks, and the language of the readers
who hold it (that profile field only, nothing else of the account). A recording takes no ISBN,
page count or publisher. Leave out the works the state file lists. **At most 200 works a night**,
most held first.

## 4. Find the values (free sources only)
Open Library (`/search.json`, `/isbn/<isbn>.json`), the national library's catalogue by ISBN for
its language (the BnF SRU for French), web search. Never a paid AI or search API: the session
itself is the only model. Keep the source of each value.
**How many works a web search takes depends on the tool of the session**, the most held works first:
- Claude's `WebSearch`: **one work per search**, in `standard` mode, five searches a night at most, sent in
  the same turn. Asked about several unrelated works, it answers on the first alone, in `extended` mode
  too. `extended` only when the standard search of that work gave nothing, and it counts in the five.
- A grounded Gemini session: one search for the night, ten works at most in it.

Either way, a value whose page is not known is not written, and the report says how many works got at
least one page they can name.

- A value fills an empty field only; what a reader, a scan or an import set is never replaced.
- Genre from the project's closed list; at most three subgenres, title-cased, in the edition's
  language.
- Year: the work's first publication, never the edition's.
- Synopsis: two or three sentences in your own words, in the reader's language; never a
  publisher's or a store's blurb copied or reworded, no invented plot. No reliable source: left
  empty. Note per work whether it comes from pages read tonight or from what is commonly known.
- ISBN, page count, publisher only when the edition is certain (the ISBN the record holds, or one
  edition whose title, author and language agree). Print editions that disagree on the page count
  leave an ebook empty.
- A cover only for a record with no cover of any kind; the app's cover order holds.

## 5. Migration
The next free number, with a data module keyed by work (title, authors, language, format), never
by reader or record id: the repository may be public. Each value goes through its primitive; only
empty fields are written; a second run writes nothing; one log line per record written (its id
and the fields), so a wrong value can be found and undone by a later migration; each touched
reader's derived figures are marked stale. Integration test: fills, replaces nothing, drops a
refused value, idempotent. Then the project's checks before commit, a worktree on
`claude/catch-up-<date>`, the pull request, every check green, merge, and `main` followed to the
end of its deploy with the migration's line in its log.

## 6. Report (in the person's language, short): reports, then before and after
- **Readers' reports**, one line each: the book, the problem picked, the verdict (fixed,
  dismissed, still open) and the cause, with the file and the mechanism when the code is at
  fault. None tonight: one line saying so.
- **Stock before and after**, one table, one row per field: records missing it before the night,
  filled, still missing it after the deploy. "After" is measured: once the migration ran, read the
  collection again (the audit script when there is one). Keep each night's figures in the state
  file and compare with the previous night.
- **Ten records before and after**, field by field (reader id and title, never an email or a
  name).

Then the source split per field, what stays empty and why, the cost (none: how many free calls),
the pull request, its merge and the migration number. A night with nothing left to fill gives the
table and one line.
