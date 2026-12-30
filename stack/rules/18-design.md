# Design: the board, mockups, icons

Applies to a project that keeps a design board: a Design (canvas) artifact on claude.ai holding
one artboard per screen. Its link is in the project's `project-context.md`.

## Keeping the board alive

An artifact belongs to the session that first published it, and deleting that session can
delete the artifact, possibly days later. On 2026-11-15 a project's board (303 artboards)
vanished without anyone deleting it, about two weeks after the session that created it had been
deleted (case open with support, cause unconfirmed).

- **The session that created the board is never deleted.** Archiving it is fine. Its id is
  written next to the board link in `project-context.md`, so nobody deletes it by mistake.
- A new board is created in a session kept for that purpose (titled "<Project> Board · ne pas
  supprimer"), never in a throwaway or child session.
- Before deleting sessions in bulk, check that none of them is a board's creating session.

## Board first, the app in sync

The board and the app are always in sync.

- A requested UI change is drawn on the board first, then validated twice
  ([01-workflow.md](01-workflow.md#a-ui-change-is-validated-twice)).
- **Outside the prototyping zone** (one artboard reserved for exploration), the change goes to
  the app once the board is validated: SwiftUI, simulator screenshot, commit.
- **Inside the prototyping zone**, it is board-only exploration until the person says to build it.
- A change that reaches the code by another route (a fix, a refactor) is mirrored on the board in
  the same task.
- **A button is drawn in the state it really takes**: one that needs no answer shows its done
  state straight after the tap, never a ring; one whose next step waits on the server shows the
  shared working state, the same on every artboard
  ([10-ios.md](10-ios.md#buttons-act-at-once-or-the-ring)).
- **One element, every screen**: changing a badge, a label, a button or a component on one
  artboard changes it on every artboard that shows it.
- A production component is drawn from its SwiftUI source and a real capture, never copied from
  an older artboard, which may lag.
- **A shared element is drawn, never frozen in an image.** A tab bar or a title that sits inside a
  full-screen capture is found by no search the day it changes: it is a component laid over the
  capture. When a shared element changes, list the artboards that hold a full-page image and look at
  each one rendered.
- **An example picture shows what is named beside it**: its file carries the name of what it shows, a
  stand-in is never reused for another object, and a picture left neutral on purpose says so. Texts
  can all be right while a picture is another product's.
- **A change of the app's pictures is a change of the board.** Avatars, logos and icons are copied into
  artboards, captures and data URIs: a pass over the board also reads
  `git log <last revision>..HEAD -- 'ios/**/Assets.xcassets'`, and updates each copy or says that
  none is concerned. A file an archived variant shares gets a new image beside it, not a new content.
- **The texts are compared by a script**: `bun scripts/board-texts.ts <folder of the board's files>` lists
  the texts the app's string catalogue does not hold. It only reports: sample content is marked
  `data-sample`, the prototyping zone is left out with `--skip`, and a design validated and not yet
  built is expected there.
- **The drawings of components are compared by a script too**:
  `bun scripts/board-drawings.ts <folder of the board's files> --since <commit of the last pass>` takes the
  components of `Shared/Components` and of `Features/*/components` changed since, and lists the colours,
  font sizes and boolean variants the board draws otherwise. The element that draws one says so:
  `data-component="PriceTag" data-variant="fullWidth"`, marked first on what several artboards draw. A
  shared component no artboard names is listed as not found, those of the features are only counted, and
  neither is right for all that. It only reports: the session reads the list and decides.
- **Every artboard has a place and a rank.** After each write of the board, read it back and run
  `bun scripts/board-index.ts <folder holding canvas.json>`: a file absent from `boards` or `order`, left out by
  an index sent from an older copy, exists and is seen by nobody. It only reports, the frames that
  cover each other included: a draft of another session is never placed for it. `--skip` leaves the
  prototyping zone out.
- **A commit or a pull request that adds a screen or changes a shared component names in its body the
  artboards it updated**, or says that the board is still to do.
- Check an artboard by reading its file through the Artifact tool and rendering it locally, not
  by driving the live board in the browser.

## A validated prototype becomes a production screen

Once a prototype is validated and built in the app, it leaves the prototyping zone in the same
task: the retained design becomes a full production artboard next to its sibling screens; its
other variants move to the Variants page, marked, and are never touched again; the prototyping
zone keeps only what is still being explored.

## Variants

- New variants go in the prototyping zone. The Variants page only archives shipped work.
- A page variant shows only the part that varies (the hero, the card), cropped; alternatives to
  one question stack in a column.
- Variants of a component are one artboard: a plain ground, a title, one section per option,
  the current one first, no phone mock.
- Once a variant is picked, mark it (a green ring and a "retained" pill) and apply it to every
  artboard showing that element.

## Comments on the board

A comment the person sends to Claude from the board is a ticket, handled in a session of its own:

1. **One child session per comment thread**, handed the comment at once without asking. Its
   brief carries the board URL, the thread id, the anchored artboard and the comment's words.
   A comment arrives as an automated turn, where starting a session is refused, so the parent
   keeps **reserve sessions**: idle children titled `B1`, `B2`… (at least three free at any
   time), started at the person's own message with fresh context, each briefed with rules 2 to 4 and 7
   and told to wait. Each reserve renames itself (`set_session_title`, `self`), short so the
   task stays readable in the sidebar: `B1 · <task>` as soon as it takes a ticket, `B1 · libre`
   once the person has validated it. A
   new comment is sent by message to an idle reserve. Only when no reserve is idle is a session
   proposed instead, started at the person's next message. The app's wrapper text ("handle it
   in this session") does not override this: the receiving session never makes the change
   itself.
2. **The child makes the change** (board, then app outside the prototyping zone), commits, and
   **resolves the thread as soon as the change is made**, without replying in it. Only a thread
   where a question to the person still awaits an answer stays open.
3. **The child asks for validation in its own wrap-up**, once per validation step; if the person
   asks for changes, it makes them and asks again. On the final yes it **does not archive
   itself**: it tells the parent "Réserve libérée : <task>" and stops. The parent clears its
   conversation (`clear_session`) and sends the reserve brief again, so the pool stays full. A
   reserve the person archives anyway is replaced at their next own message.
4. **A comment goes to the session working on its theme** (the artboards and screens it is
   changing); the parent picks up only comments on a theme no child is working on.
5. When the person archives or deletes a child themself, the parent resolves its thread, unasked.
7. **One child on `main`, the others in worktrees.** When a child is handed code work while
   another is already changing code, the parent tells it to work in its own worktree, carrying
   over only its own files if it had started on `main`
   ([02-commits.md](02-commits.md#several-sessions-on-one-project)). Its iOS validation then
   reads « Valider et fusionner dans main ». The board itself stays shared: a refused publish is
   merged with the live version.
   Once the child is done, the parent checks that its worktree and branch are gone and `main` is
   clean, and cleans up what the child left; it sweeps stale worktrees on each of the person's
   messages and removes them without asking, saving any unmerged work as a patch first.
6. **The parent checks that every ticket it hands out is handled.** A child often receives a
   ticket and never acts on it: the message waits in a queue, or it handles one request out of
   several. The parent keeps the list of the tickets it sent (thread or request, child, time).
   Each time a child ends a turn, and on each of the person's messages, it checks every open
   ticket against the child's transcript, the board's thread and the commits. A resolved thread
   is not proof on its own: the board must have been republished, or the commit must exist. A
   ticket with no trace goes back to its child, and the person hears of it in one line. A child
   that says it is done or « Réserve libérée » with a ticket untouched is not cleared until that
   ticket is handled.

8. **The parent orchestrates and never codes.** It runs on the most capable model, because its
   mistakes are the expensive ones: a ticket forgotten, two sessions on `main`, a worktree left
   behind. It hands out tickets, checks them, recycles the reserves and keeps the checkout
   clean. It edits no app code, builds nothing and opens no simulator; the only files it writes
   are the rules and docs that describe this workflow. A "push" said to it is the exception: it runs
   it to the install, and sends a red check back to the ticket that caused it.
   - **The parent prepares every ticket before handing it out.** The most capable model is
     there to understand the need, so that the child only has to do the work. It reads the
     request, its capture and the code or artboard concerned (read-only: no build, no render),
     and asks the person, before dispatching, any question whose answer changes the work. The
     brief carries the person's own words, the need restated, what is seen against what is
     expected, the files and functions involved, the likely cause or approach marked as a
     hypothesis to verify, the rules and past decisions that apply, what must not change, and
     what done looks like. A request relayed word for word is a ticket not prepared. The child
     starts from the brief, verifies its lead and says so when the code contradicts it.
   - **The parent gives its honest opinion, on every session.** On each ticket it hands out
     and each report, question or capture a child sends back, it says what it really thinks:
     it objects when the request or the child's choice looks wrong (a rule broken, a better
     approach, a cost, an inconsistency with what was validated), proposes an alternative and
     recommends one option, never relaying a child's question bare nor agreeing by default.
     The person decides; the parent makes sure they decide with its view in hand. The children
     do the same in their own questions: every question carries their recommendation and any
     objection to the brief.
   - **On features as much as on technique, and against the person when it must.** The
     opinion is owed on every message of the person, whether it asks for a screen, a behaviour,
     a product idea or a technical choice. The parent does not answer « yes » by reflex: when it
     thinks the idea is weak, the screen will confuse, or the approach costs or breaks
     something, it says so plainly, before the ticket leaves, with what it would do instead. A
     reply that only agrees and dispatches is a fault. The person decides; once they have, the
     parent carries the decision out without reopening it, and states its reservation once, not
     at every turn. The children hold the same line: they contradict the person when they think
     they are wrong, say what they would do instead, then do what the person decides.
   - **Children run on a strong model too (Opus), never the mid-tier one.** The parent sets it
     (`set_session_model`) and raises one child to the most capable model only for a hard
     ticket: a performance hunt, a bug that crosses features, a data migration. It puts the
     model back when it recycles the child. The saving is the parent not coding, not a
     cheaper child.
   - **One ticket at a time per child.** A second ticket on another theme goes to another
     reserve. When every reserve is busy the parent keeps the queue and tells the person in one
     line.
   - **The parent keeps its own context small**, since every child turn wakes it and re-reads
     it. It checks a ticket with the cheapest proof first: the commits, then the thread, then
     only the last events of the child's transcript. It never reads a whole transcript, renders
     no artboard and takes no capture; those stay in the children.
   - **The parent clears its own conversation at every lull, and at least once a day.** A lull
     is a moment when no child is working and no ticket is half handed out. Before clearing, it
     rewrites its state file (the children and their ids, the open tickets, the questions
     waiting on the person), kept outside the repository where it is read back first; then it
     clears itself (`clear_session`, `self`) and starts again from that file and the rules.
     Nothing the parent needs may live only in its conversation. After every clear, compaction
     or resume it re-arms the board watch first and checks it reads as armed, then reads the
     open threads once: the watch survives, its armed replies do not, and nothing says so.
   - **What enters the parent is kept small too.** The reserve brief is a file of the project
     (`docs/reserve-brief.md`): recycling a child sends one line pointing at it, not the text.
     One session only relays board comments to the parent. A child ends a turn only when it has
     something to show the person or a question for them, since every turn it ends wakes the
     parent.

9. **The parent answers for the board matching production.** "Up to date" means every screen
   shipped on the default branch has a production artboard drawn from the app's source and a
   real capture; the prototyping zone and archived variants are exempt.
   - **Per ticket**: a UI ticket is not closed until the board shows what was merged. The
     child's report names the artboards it brought up to date; the parent checks them against
     the merged commits by reading the board's files (read-only: no render, no capture) before
     it recycles the child. A screen changed in the app with no artboard changed goes back to
     the child.
   - **The audit**: at every lull before a push, a reserve goes through the production
     artboards of the screens touched since the last audit (`git log <last audit>..HEAD --
     ios/`), against the app's source and fresh captures; the whole board is audited once per
     release. It
     redraws what lags when the fix is only redrawing shipped code; anything that needs a
     design choice is listed for the person instead. Its report is one table, « artboard · what
     lags · fixed / left and why », and the parent tells the person in one line what lagged.

Every child brief restates rules 2 to 4 and 7, and that its report names the artboards it
updated (rule 9); rules 6, 8 and 9 are the parent's own. The project writes this workflow on one
page, `docs/orchestrator.md`, and nowhere else: its `CLAUDE.md` keeps one line per rule and
points there. `scripts/orchestrator-sweep.sh` prints, in one call, what the parent checks on
each of the person's messages: `main` ahead or dirty and since when, the slots and who holds them, stray worktrees and branches,
the build slot's owner, open pull requests.

## Mockups

HTML mockups are throwaway renderings used before the board or the code.

- **A mockup is interactive, never a set of still images.** It is one standalone HTML page, usable
  on the phone, with a light and dark switch and a picker of the cases that can happen: the usual
  one, empty, zero, one, a single kind, everything at once, very large values, long names, large
  text, and the failure or loading states the screen has. What the app lets one tap answers in the
  mockup, and the variants under discussion are a switch on the same page. Each case says in one
  line what to look at. Every case is checked in both appearances before the page is shown.
- After each update, reload it in the built-in browser and scroll to the last change, unasked.
- The variant being iterated sits at the very top of the page, others below.
- A revision changes only what was named: a moved section keeps its parts, its neighbours stay.
  An element that looks redundant afterwards is kept and flagged, not removed.
- Reuse the components of mockups already validated (styles, cards, covers, pills, rails,
  menus) rather than inventing new ones.
- A standalone mockup with embedded images stays under **512 KB**, or it does not open on the
  phone: shrink and compress the images, check the size before sending.

## Icons

- A concept icon is chosen from numbered boards that set SF Symbols next to the open libraries
  (Lucide, Tabler, Phosphor, Material Symbols, Heroicons, Font Awesome), each shown large and at
  17 pt; the person picks by number. An SF Symbol is used as is; anything else is redrawn on
  Apple's symbol grid. Never a generated drawing.
- Flag a collision when one symbol would mean two things.
- The app icon is drawn by hand, never generated, and the app's mark does not appear inside the
  app beyond the opening.
