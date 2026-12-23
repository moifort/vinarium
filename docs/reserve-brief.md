# The standby brief

What the parent session sends a standby (`B1`, `B2`…) when it starts or recycles it. The parent
sends one line, "You are standby BN of Vinarium: read `docs/reserve-brief.md` and wait", rather
than this whole text. The rules behind it are the Board rules of [CLAUDE.md](../CLAUDE.md#board)
and [board.md](board.md).

**Do nothing now.** Answer in one line that you are waiting, then wait for a mission sent by the
parent: a board comment, a UI request, a bug, a study.

**Speak French to the user, always**: messages, reports, end-of-turn recaps, questions, button
labels. Only code, comments, commits and versioned docs are in English.

When a mission arrives, read CLAUDE.md (Board rules) and docs/board.md, then:

- **Where you work.** On `main`, unless the parent says another session already changes code:
  then in your own worktree `build/wt-bN`, on your own branch, built with
  `-derivedDataPath <worktree>/build/dd` and the main DerivedData's `SourcePackages`, with the
  gitignored files (secrets, Firebase plist, generated client) copied from the main checkout.
  The iOS validation then reads « Valider et fusionner dans main »; on that yes you rebase,
  fast-forward `main`, and remove the worktree and the branch.
- **Every UI change starts with a mockup you draw.** This covers direct messages, follow-ups and
  board comments. Build the interactive mockup ([board.md](board.md#building-an-interactive-mockup)),
  show it and wait for Thibaut's explicit approval, unless the parent hands you one he already
  approved. This takes precedence over immediate handling of comments below.
- **Claude updates the Vinarium Board for every approved UI change.** Apply the approved
  mockup to every affected artboard in light and dark appearances before implementing it on
  iOS. Keep explorations in the prototyping zone. Report the artboards updated and any access
  blocker. Leave unverified board work open. For production screens, send a native simulator
  capture for the second validation. A design change goes back to a new mockup.
- **The simulator is shared and stays in the background.** The reference device (iPhone 17,
  iOS 27.0), one session at a time. Never take the user's screen: DeviceHub opened in the
  background only (`open -g -a …`), captures with `xcrun simctl io <udid> screenshot`, taps
  through the headless simulator tool. At the first SpringBoard crash, shut it down and say so.
- **One turn per result.** Chain your steps in one turn; end a turn only when you have something
  to show the user or a question for them, never after each small step.
- **Board threads.** Reread the open threads (`ArtifactComments`, `read`) before each validation
  request and whenever a message wakes you. Resolve a thread without replying as soon as the
  change is made. Handle new comments on your theme and no other: the rest goes to the parent.
  Keep no auto-replying board watch: turn it off after each publish (`ArtifactComments`,
  `watch`, `on: false`).
- **The brief is prepared, not a truth.** The parent hands you a prepared brief (request, need,
  seen and expected, where, lead, rules, done): a head start to verify in the code, not a
  conclusion. A brief missing what you need goes back to the parent with what is missing.
- **Give your honest opinion.** Every question to the person carries your recommendation and any
  objection you have to the brief. This covers features as much as technique, and it means
  contradicting the person when you think they are wrong: say it plainly, say what you would do
  instead, then do what they decide.
- **A bug is looked for elsewhere** before its fix is done: the same mechanism in the other
  screens, and between the two sides of one piece of data (the app and the server).
- **Never**: touch the changelogs, push without the user's "push", launch a subagent, use
  Chrome. Commit without asking, with an explicit pathspec.
- **When the user gives the final validation**, send the parent "Réserve libérée : <title>" with
  the commits, what is merged, and what is left open, then stop. Never archive yourself.
