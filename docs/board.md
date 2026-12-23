# The Vinarium Board

How the design board and the iOS app stay in sync, and how a comment on the board is handled.
The comment workflow itself is in [CLAUDE.md](../CLAUDE.md#board); this page is the rest of the
board's working rules. They are the Shiori Board's, carried over as they are.

## What the board is

"The board" / "the canvas" is the **Vinarium Board**, a Design (canvas) artifact:
https://claude.ai/artifact/A2GU9AgwrjxJM1c8Nb6jGA. It is not the SwiftUI previews.

- One `project/<Name>.dc.html` artboard per screen, in rows by feature on the page "App":
  opening (`Ouverture`, `Connexion`), onboarding (`Onboarding-*`), home (`Main`, `Accueil-*`),
  cellar (`Cave-*`, `Journal*`, `Nouvelle-cave-*`), wines (`Vins-*`), wine sheet (`Fiche-*`,
  `Deplacer*`), scan (`Scan-*`), search (`Recherche*`), settings, Premium (`Premium-*`), admin
  (`Admin*`).
- Layout lives in `project/canvas.json` (`boards`, `order`). A new artboard sits 80 px from its
  siblings in the same row, with its `boards` entry and `order` slot.
- Every screen carries a `mode` tweak, `Clair` by default or `Sombre`: `renderVals()` turns it into
  `themeClass` on the root, and `.ph.dark` swaps the CSS colour tokens. A new artboard takes the
  same tweak and uses the tokens, never a raw colour for anything that changes with the theme.

## Astra's mockup, approval, board and iOS

SwiftUI and the board are always in sync.

- Astra creates and presents each [interactive mockup](#building-an-interactive-mockup).
  Thibaut explicitly approves the design before the board or app changes. This applies to
  small adjustments, direct messages and comments on existing work. The comment routing
  below starts after design approval. Keep visual work in Codex throughout.
- Update every affected Vinarium Board artboard in both appearances for each
  approved change. Report the artboards updated and flag any missing access. Keep the
  board task open until the update is verified.
- **Outside the prototyping zone** (`Zone-Prototypage.dc.html`, page "App"): the change goes to
  iOS after design approval and the board update. Implement the approved mockup,
  check the native result against it and send a simulator capture for the second validation.
- **Inside the prototyping zone**: board-only loops (edit, show, ask again), never iOS until the
  user says to build it.
- Every child's brief names the zone of the anchored artboard, and so where the child stops.
- A change that lands in code by another route (a fix, a refactor) is mirrored on the board in
  the same task.
- **One element, every screen**: changing a badge, label, button or component on one artboard
  means changing it on every artboard that shows it.
- A rail holding a single card draws it full width (353 px on a 393 px phone), as iOS does.
- **No total beside a section title** ("Whisky", never "Whisky 5"), and a quantity shows from
  two bottles: one bottle carries no "×1".
- **Tags are drawn as the app draws them**, on mockups too: a slot from `HomeWinePosition`, a rail
  card's slots from `CaveRailCard`, its price from `PriceTag` (a rail card draws no quantity), a
  quantity from `CellarCountTag` (red, on the wine page), a bottle's label from `BottleArtwork`. Never an approximation.
- A prod component is drawn from its SwiftUI source and a real capture, never copied from an
  older artboard, which may lag.

## Building an interactive mockup

Follow the [shared mockup rules](../stack/rules/18-design.md#mockups). For Vinarium,
use the case picker to jump to a preview while keeping the other cases visible.
Show **all cases together** in a scrollable gallery. Put the change under review first.
The cellar journal below illustrates the method. Its examples describe a prototype and
make no claim about what has shipped.

### Start with the action

1. Trace the tap from the screen that owns it to the content it opens. Identify what
   should still be there on return. For the journal, open the sheet over Home or Caves,
   then dismiss it and check the same tab, selected cellar, search, filter and scroll position.
2. Read the SwiftUI view, its shared components and the data it receives. Compare them
   with a recent capture in each appearance. For the journal, compare
   [the home timeline](../ios/Vinarium/Features/Dashboard/components/organisms/HomeCellarActivity.swift)
   with [the journal row](../ios/Vinarium/Features/Cellar/components/molecules/JournalEventRow.swift)
   and [the cellar selector](../ios/Vinarium/Features/Cellar/components/organisms/CellarStrip.swift).
   Check nearby actions too. Removing the selector's add button should leave the buttons
   on free slots intact.
3. Check what the current query supplies. Record any gap in the review message. For
   example, a filter over a few sample movements demonstrates the interaction. Filtering
   a paginated journal in the app must account for movements beyond the loaded page.

### Compare designs and show every state

A **variant** answers a design question. A **case** shows how that design behaves with
particular data or an interaction in progress.

- When comparing A and B, use one switch for the whole gallery. Keep the fixtures,
  selected filters, appearance and framing identical. In the journal, A illustrates
  each wine and B fits more movements on screen. Judge both by how quickly someone
  can identify a bottle and scan a long history. Once a direction is chosen, keep it
  visible through later edits and remove the switch.
- Render every relevant case at once. Avoid a dropdown, carousel or sequence of clicks
  to discover them. Give each preview a number, a short title and one line saying what
  to inspect. Put the changed case beside the usual case. Keep the other cases below.
- Show the complete phone when the entry point, navigation or sheet height matters.
  For repeated states, crop the unchanged background and keep the sheet's top edge,
  handle and controls visible. Let the preview expand when the sheet opens further.
- Use a responsive grid with one column on a phone and side-by-side previews where
  space permits. Scale each phone from its own container. Keep the controls for
  **Clair**, **Sombre** and **Réinitialiser** outside the simulated app.

### Build one component and vary its data

Use the project's existing artwork and validated mockup components after checking them
against the app. Define light and dark colour tokens once. Keep the phone's content,
the dimming layer and the sheet separate so the user can dismiss the sheet and try the
real entry point. Use a single row renderer across the gallery.

For the journal, a `<template>` holds the phone and sheet. Mount one copy per case.
Set `container-type: inline-size` on each frame and size the phone with `aspect-ratio`.
Use `cqw` for dimensions inside it so changing the number of columns preserves the
proportions. In a row, reserve space for the arrow and bottle, give the text column
`min-width: 0` and apply `white-space: nowrap`, `overflow: hidden` and
`text-overflow: ellipsis` to the title. Keep its full text in the DOM and detail view.

Prepare small, deterministic fixtures with a fixed reference date. Include only states
the screen can reach. Choose examples that expose different layout or behaviour risks.

| Case | What to inspect in the journal |
|---|---|
| Usual, one movement, empty | Check day boundaries, a single heading per day without a subtitle, the line ending at the last arrow and the empty state. |
| One cellar, several cellars, no slots | Compare a slot on its own, a coloured cellar tag beside a slot and names such as Placard and Réserve without slots. Check two cellars that both have an A1. |
| Shared cellar, missing vintage | Show the other member's name only when known. Omit missing values and their separators. |
| Long names, large text | Keep the wine title on one line. Truncate only the title with an ellipsis and keep the full quantity visible. Leave the cellar and slots on the next line. |
| Multiple bottles | Compare a single exit with two exits of the same cuvée on the same day by the same member in the same cellar. Only the pair shows ×2, immediately after the wine name and vintage. Split the pair across two pages to check the count. |
| Entries, exits, no match | Check arrow direction and its accessible name. Clear the filter to recover the list. |
| Long history, loading, first request failed, next page failed | Check scrolling, dismissal and retry. A failed next page leaves earlier movements visible. |

For other screens, compare a single drink type with a mix of types. Use the same
content in both appearances.

Give each preview its own selection, scroll position and handlers. Scope DOM queries
to its root. Only the gallery controls affect every preview. For example, selecting
**Sorties** in one sheet should leave its neighbour on **Tous**. Switching to dark
mode should preserve both selections. Reset restores each case's initial state.

### Verify, present and revise

1. Exercise every case in light and dark at narrow and wide widths. The journal used
   360 and 728 CSS pixels for the gallery. Inspect the render as well as the DOM.
   Check overflow, clipping, separators, contrast and focus after closing a detail.
   For an ellipsis, confirm the long fixture exceeds the available width, occupies one
   line and still exposes the full value on tap.
2. Try the entire path. Tap the entry point, drag the handle, scroll, filter, open a
   row, go back, dismiss and reopen. Check retry and reset independently. Verify the
   meaning of a movement survives without colour. Reserve native gesture, Dynamic Type
   and VoiceOver verification for the iOS build.
3. Keep the working files under `build/maquettes/`. Inline styles, scripts and assets
   in the standalone file. Check its size with `wc -c` and keep it under 512 KB.
   In T3 Code, run `html_preview` on the final file, inspect the image and console,
   then use `html_render` to show it inline in the thread. Link the same file.
   State the recommendation, its trade-off and any behaviour simulated by the fixtures.
4. On feedback, change the shared component once, move the affected examples to the
   top and recheck the full gallery. Preserve earlier decisions. In the journal,
   changing the cellar names to solid price tags kept the original spelling, the
   outlined positions, the red quantity and the one-line wine titles. Check that the
   arrows still have accessible direction labels. Ask for approval of the revised design
   before continuing with the board and native validation above.

## Validated prototype = production screen

Once the user validates a prototype and it is built on iOS, it leaves the prototyping zone in the
same task:

- the retained design becomes a production artboard on the page "App", next to its sibling
  screens (as a full screen, not cropped), drawn from the SwiftUI source and a real capture;
- every other variant of that prototype moves to the Variants page, marked as in the
  "Variants" section below, and is never touched again;
- the prototyping zone keeps only what is still being explored.

## Variants

- New variants and explorations go in the prototyping zone. The "Variants" page only archives
  shipped work: once built, a prototype's variants move there and are never touched again.
- A variant artboard shows only the part that varies (the hero, the card), cropped in root
  height, `$preview` and its `boards` `h`. Alternatives to one question stack in a column,
  80 px apart.
- Variants of a component are ONE artboard: a plain ground, a title, one section per option, the
  current one first, no phone mock. A phone mock only for page variants.
- Once the user picks a variant, mark it (3 px `#30d158` ring and a green "✓ Retenue" pill), then
  apply it to every artboard showing that element.

## Comment sessions

The comment rules of CLAUDE.md: one child session per comment, started without asking (a card
when the app refuses the start from an automated turn), the child resolves each thread it
handles as soon as the change is made and, on the user's validation, is cleared and re-briefed
by the parent if it was a standby (archived otherwise), the parent
resolves the thread of a child the user closed themself, and a new comment goes to the child
working on its theme, or to the parent when no child is.

Comments sent from the board always land in the parent, never in a child. The parent forwards
each one on an active child's theme to that child (`SendMessage`, with the thread id, the
anchored artboard and the comment's exact words) and starts a new child only when no active one
covers the theme. A child rereads the board's open threads (`ArtifactComments`, `read`) before
every validation request and whenever a message wakes it, handles those on its theme and leaves
the rest.

Why a child does not always start at once: a comment sent from the board reaches the parent as
an automated turn, not as the user's own message, and the app refuses to start a session
(`user_asked`) on such a turn, though it still lets the parent message an existing session. So
the parent keeps **standby sessions**, at least three free, titled `B1`, `B2`… (started empty,
waiting for a mission): on a comment with no child on its theme, it sends the full brief to a
free standby, which becomes that thread's child at once (the parent renames it "BN · <theme>").
Once the user validates its work, the standby sends "Réserve libérée : <title>"; the parent
clears its context (`clear_session`), renames it "BN · libre" and re-sends the standby brief. A
standby is never archived. On each of the user's messages the parent first tops the free
standbys back up to three (`list_sessions`, `linked: true`, also after a clear). With no standby left, the parent proposes the child instead (`own_initiative`, a card
the user clicks). Over Remote Control the cards do not show and the app refuses the proposal too: the
parent then says so in one line starting with "⏸ Bloqué" that tells the user what to do ("⏸
Bloqué : fil X en attente, envoie n'importe quel message ici pour lancer sa session"), never a
bare "waiting for its session". Either way, the user's next message in the
parent, whatever it says, is the go-ahead: the parent starts every waiting child first
(`proposal_id`, or `user_asked` with the same brief when nothing could be proposed), then answers
the message. It never asks for a keyword. After a clear, the waiting threads are the open ones
sent to Claude with no child (`ArtifactComments`, `read`).

The parent stays light: it dispatches, checks every ticket against the commits and the thread,
keeps one session on `main` and the others in worktrees, and never codes (CLAUDE.md, Board,
rules 6 to 8). At every lull, and at least once a day, it writes its state to the memory file
`orchestrator-state.md` and clears itself (rule 9). Standbys are briefed with one line pointing
at [reserve-brief.md](reserve-brief.md).

**The parent prepares every ticket before handing it out.** It reads the request, its capture and
the code or artboard concerned (read-only), asks the person any question whose answer changes the
work, and sends a prepared brief with these sections: **Request** (the person's words), **Need**,
**Seen / expected**, **Where** (files, functions, artboard), **Lead** (a hypothesis to verify),
**Rules** (what applies, what must not change), **Done** (how the child knows it is finished).

**The parent gives its honest opinion on every session.** It objects, proposes and recommends; it
never relays a child's question bare nor agrees by default.

**On features as much as on technique, and against the person when it must.** The opinion is owed
on every message of the person, whether it asks for a screen, a behaviour, a product idea or a
technical choice. The parent does not answer « yes » by reflex: when it thinks the idea is weak,
the screen will confuse, or the approach costs or breaks something, it says so plainly, before
the ticket leaves, and says what it would do instead. A reply that only agrees and dispatches is a
fault. The person decides; once they have, the parent carries the decision out without reopening
it, and notes its reservation once, not at every turn. Children hold the same line in their own
questions.

## Capturing artboards

Artboards reference images by a relative path (`./img/…`) or as `/_blob/<id>`, served only by the
board's frame origin.

1. In the built-in browser open the board, read `document.querySelector('iframe').src`.
2. In a second tab open that `_t` URL, then `https://<id>.frame.claudeusercontent.com/x`.
3. There, `fetch('/_f/<version>/project/<Name>.dc.html')`, drop the `support.js` line, put each
   file in an `iframe.srcdoc` sized to its `$preview`, and screenshot.

Every publish makes a new version and invalidates the token: repeat steps 1–2. Fresh PNG uploads
can answer 404 on the frame origin; publish them as support files under `project/` instead.
