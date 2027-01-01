# Android end-to-end run: Vinarium's procedure

The routine plays the Android flows on the test Pixel plugged into pi6, repairs what is red and ends on
a whole green suite. **This page replaces [the shared routine](../../stack/routines/e2e-nightly.md)
wherever they differ**. A whole run has two parts:

- **Local**: every flow, against the emulators and the server of the checkout,
  with no permanent test reader and no video. Everything it touches is thrown away.
- **Production**: one short flow, `smoke-prod`, from an account's creation to its deletion, with no
  invitation and in under three minutes. It runs once the e2e build carries a real Firebase app (the
  secrets `ANDROID_E2E_GOOGLE_SERVICES_JSON` and `ANDROID_DEBUG_KEYSTORE`); until then the run log says
  « prod smoke skipped », the suite is judged on the local part, and the report says production was not
  checked.

What the flows cover and how the stack is built: [docs/e2e.md](../e2e.md). No model is called, so a replay
costs nothing. The report is in French.

## A run

Every project command goes through the tools launcher of the host, `~/boukin-t3/outils`, where the
repository is `/workspace/vinarium`. The checkout there is fetch-only: a run has a worktree of its own,
under `build/` and never in `/tmp`, which is a small memory disk.

```bash
~/boukin-t3/outils bash -s <<'SH'
set -eu
cd /workspace/vinarium && git fetch -q origin
wt=build/wt-e2e-$(date +%Y%m%d-%H%M)
git worktree add -q --detach "$wt" origin/main
mkdir -p "$wt/build"
rc=0; timeout -k 180 110m "$wt/android/e2e/run.sh" >"$wt/build/e2e.log" 2>&1 || rc=$?
echo "exit $rc"; tail -40 "$wt/build/e2e.log"
SH
```

Start it in the background: about 40 minutes, after up to 45 minutes of waiting for the phone.
[`android/e2e/run.sh`](../../android/e2e/run.sh) installs the e2e build of the newest green Build Android
run of `main`, starts the server and the emulators from its own checkout, links the phone to them through
the cable, plays every flow on a new account, then production's short flow, and puts the phone's settings back. `--local-only` and
`--prod-smoke` play one part alone. Exit 0 is green, 1 is
red, 2 is a run that did not happen, with its reason on the last line. The reports are in
`~/.claude/taches-donnees/vinarium-e2e-android/runs`, where `latest` is the last whole run that had the
phone.

**One phone for every project.** `run.sh` takes the lock Boukin's night and the development sessions
take. Never break it, never start a second run beside one that may be alive. Two applications are on this
phone for Vinarium: the runs only ever name `com.polyforms.vinarium.app.e2e`. **The other,
`com.polyforms.vinarium.app`, is the owner's real cellar: never opened, read, updated or removed.**

## Repairing until green

- Read the text first: `report.md`, then `<flow>/failure.txt`, the end of `<flow>/maestro.log`, and the
  server's requests at the end of `stack.log`. The captures of a failed flow are in `<flow>/artifacts`:
  open those of that failure alone, and only when the text does not prove the cause.
- A `flaky` flow passed on its second try. It is not settled: find what it depends on and repair it.
- One flow alone: `android/e2e/run.sh android/e2e/flows/20-favorite.yaml`. Its report is under
  `runs/partial/` and never stands for a night.
- Repair the flow when the app is right, the app or the server when it is wrong, on a branch
  `claude/e2e-<slug>`. Never weaken, skip or remove an assertion to reach green. Look for the same
  mechanism in the other flows, in the iOS scenarios ([e2e-ios.md](e2e-ios.md)) and in the screens that
  share it. `bun test --isolate android/e2e` says at once whether a flow looks for a text the app no
  longer has.
- Before the merge, replay the **whole** suite from the repaired worktree. A repair in the app needs its
  build: the pull request's own, `E2E_APK_RUN=<id of its Build Android run> android/e2e/run.sh`.
- Then every check green, the squash, Build Android and Deploy on `main` when they run, and the whole
  suite again from a fresh worktree of `origin/main`. The occurrence ends on that green run. Still red:
  start again. There is no maximum number of replays, but each one follows a repair or new evidence.
- Remove the worktrees of the occurrence at the end.

Stop and report as blocked only when nothing on this side can move: the phone unplugged or refusing the
connection, a product or visual choice, a secret, an access, a new cost. The report names that one thing.

## Limits

- The monkey is off, and never set `E2E_MONKEY=1` here: it could start the audiobook player of the phone's
  owner and lose their place ([e2e.md](../e2e.md#on-android)). A report without its row is complete.
- Only `run.sh` uses the phone: no `adb` command and no `maestro` by hand.
- Never a tag, a release, a manual deployment or a write in production, the short flow's own account apart.
- The repository is public: no serial number, account, capture or raw log in a commit or a pull request.

## Report

The verdict first, whether production was checked, then each flow with its time, the commits of the build and of the server, what was
flaky, what was repaired with its pull request, and a flow 1.5 times slower than in the previous runs.
It says too that nothing checks which app is in front: the flows run on Maestro alone, and the owner's
Vinarium shows the same words. `flows.unit.test.ts` refuses a launch no screen is waited for, which is
what would let a "back" uncover it.
