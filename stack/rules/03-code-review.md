# Code review

Every finished task is reviewed before its commit, inline, by re-reading the actual diff
(`git diff`, `git diff --staged`), never the memory of what was meant.

## The grid

| Axis | What to look for |
|---|---|
| Correctness | Does the code do what the task asked, entirely, and nothing more |
| Edge cases | Empty, absent, zero, duplicate, concurrency, network failure, partial data |
| Security | Unvalidated input at the boundary, secrets in clear, one user's data reachable by another |
| Cost | Reads in a loop, one query per row, work redone on every call, a paid call sized to a dataset |
| Consistency | The project's conventions: naming, structure, error handling, style |
| Debt | Duplication introduced, premature abstraction, dead code left behind |
| Tests | Would a test fail if the regression came back |
| Documentation | A surface the person sees changed without the documentation following |

Fix what must be fixed, then ask for the second review below when the change calls for it, then commit.

## Second review by Neon

In a session with the person, Gemini Neon gives a second look where a mistake is expensive:
another model sees what the author missed. The person does not have to ask.

| When | What Neon reads |
|---|---|
| Before the commit, after the inline review and with the checks green, when the change touches stored data or a migration, authentication or access, payments or a paid API, the API contract, infrastructure or a deploy workflow, or changes logic across several files | The uncommitted diff |
| Before the work, on a decision hard to undo: an architecture, a data model, a new paid service or dependency the product rests on | The decision, its context, the options weighed |

**In doubt, Neon reads.** The author's feeling that a change is minor is not a reason to skip it.
A change of prose, translations or generated files alone never needs it. Neither does a scheduled
routine, whose guard is its pull request, an agent working for another one, whose parent asks for
the review, nor a session that already runs on Neon.

- **How.** One T3 Code `delegate_task`: `role: "review"`, target `providerInstanceId: "antigravity"`
  and `model: "gemini-4-neon"`, `isolation: "shared"` (the session's own checkout, its worktree
  included) so it sees the uncommitted diff, and `mode: "async"`: a review outlasts the 45 seconds
  of `wait`, and its end wakes the session.
- **The brief** stands on its own, since the reviewer sees nothing of the conversation: what the
  person asked, the exact files changed, read with `git diff HEAD -- <files>` (a bare `git diff`
  misses what is staged and shows another session's edits) plus the untracked ones by name, the
  grid above, the rules of `stack/rules/` that apply. It asks for findings only, each with its
  file, line, failure scenario and severity, and says to edit nothing, commit nothing and start
  no agent. For a decision, it asks what is wrong with it and what Neon would do instead, without
  naming the option preferred. Never a secret or a person's data.
- **While it reads**, the files under review do not move. When another session edits the same
  files, the work goes to a worktree first ([02-commits.md](02-commits.md)).
- **After.** Each finding is verified as described below, the right ones are fixed and the checks
  run again. One review per task: a second and last one only when the fixes changed the design,
  its brief listing the earlier findings and why some were rejected. On a decision, a
  disagreement between the two models is shown to the person, never settled in silence.
- **The report** gives a code review one line, « Neon: x findings, y right », and names what was
  rejected and why: that count tells whether the rule is worth its wait. For a decision, it gives
  Neon's verdict.

When Neon cannot be reached (no T3 Code tools in the session, provider signed out, quota spent), or
its run fails or stops on a question, a run still open is cancelled (`task_cancel`), the task goes
on without it and the report says the second look is missing. Never another model in its place
without asking.

## Receiving a review remark

A remark is neither an order nor a truth. Verify it in the code before applying it. If right, fix
without a long comment. If wrong, say so with the fact that proves it. Agreeing with a wrong
remark costs more than contradicting it.
