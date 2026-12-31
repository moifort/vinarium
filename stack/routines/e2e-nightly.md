---
id: e2e-nightly
scope: project
runtime: server
cadence: "after android-catch-up, 0 7 * * * as a fallback"
title: "Vinarium E2E tests (nightly)"
---

Nightly end-to-end tests of Vinarium (repository `/Users/thibaut/Code/vinarium`), on a real Android
phone and, with the `ios` stack, on a simulator of the person's Mac. This session runs on Opus. The tests themselves are a script and
Maestro flows, deterministic and versioned in the repository: the session does not drive the
phone, it runs the script, reads what it wrote, analyses a failure and reports in the person's
language.

**A project without the `android` stack runs the iOS side alone.** It reads
[its section](#the-ios-side-projects-with-the-ios-stack-and-a-mac-left-on), whose task is then the
only one and waits for no phone lock, then "Test accounts", "What the flows may cost", "Clean
production", "One failure counts once", "The cleanup has its own verdict", the QA step and the
report. What names the phone, adb, the APK, the monkey or the Android catch-up does not apply, its
trigger included: the cadence is the fallback time.

## The setup this routine assumes
- **A test phone on USB to the server** (the Docker host of the routines), on a powered hub,
  charge limited to 80 %, no screen lock, "Stay awake" off: the script wakes it for the run and
  puts it back to sleep. The container reaches it through the USB bus mounted as a volume
  (`/dev/bus/usb`, device cgroup rule `c 189:* rmw`) and a host udev rule giving the vendor id
  mode 0666. adb, a Java 21 runtime and the Maestro CLI live in the persistent tools volume
  (`/opt/outils/{android,jre21,maestro}`), adb's key in the routine's data directory, so the
  phone's "always allow" survives a container rebuild.
- **The phone lent to a workstation, never shared.** A development session on the person's
  computer may borrow the test phone as if it were on its own USB (adb, logcat, screencap,
  Maestro, a Gradle install): `android/e2e/remote-adb.sh up` sends a small relay
  (`android/e2e/adb-relay.py`) into the container, which relays the container's adb server on
  the docker bridge address only, and opens an SSH tunnel to it from the workstation's port 5037,
  adb's own, since Maestro reaches no other (it ignores `ANDROID_ADB_SERVER_PORT`): the
  workstation's own adb server is stopped for the borrow, and another port (5038) keeps it for
  adb and Gradle without Maestro. Nothing is published on the network: an open adb
  port would let anyone on it drive the phone. The container's adb server is never restarted.
  **One holder at a time**: the relay and `run.sh` take the same lock (`flock` on
  `<data dir>/phone.lock`, the holder written in `phone.holder`). A borrow is refused while a
  run holds the phone; the relay ends with its tunnel and after four hours in any case; a run
  that finds the phone lent waits 15 minutes, then takes it back from a borrow two hours old or
  more, else ends with exit 2 and says so. `run.sh` closes the lock's descriptor on every adb
  and Maestro call, so an adb server it starts never inherits the lock.
- **A test build beside the owner's**: the `e2e` build type (debug, `applicationIdSuffix
  ".e2e"`, its own launcher name and Firebase app, signed with the debug key Firebase trusts),
  built by Build Android on every push to `main` and on demand, kept as the artifact
  `<app>-e2e-apk`. The owner's own install on the phone is never opened, read or touched.
- **The owner's app on the same phone is one "back" away.** Both apps show the same words: a flow that ends
  on a launch leaves the next one to press back on an app still opening, which uncovers the owner's, and
  the journeys go on in it. So, on a phone that carries both:
  - a flow never ends on `launchApp` without waiting for a screen of the app, and a test that reads every
    flow refuses one that does;
  - a runner of the project's own reads which app is in front (`dumpsys window`, the focused window) before
    each read and each touch. Another app: it brings the test app back, and nothing of the other is
    returned; the other still in front, the flow fails. Its test plays both;
  - the standard Maestro CLI has no such guard: a project that runs it alone says so in the report.
- **Test accounts, against production.** Two test Google accounts, both on the phone (added
  once by the person, who types their passwords; the routine never does). **B is permanent**
  and holds a one-time copy of a real reader's library (a dry-run-first script with the
  person's own gcloud session; never connections, friendships, subscriptions or AI-made
  content). **A lives one night**: B shares an invitation, A signs up from nothing and pastes
  it, every journey runs on A, A looks at B's shelves, then A is deleted from the app, so
  sign-up and deletion are tested too. Switching account is a tap in Google's account picker.
  Since A comes back under a new uid, the server knows the test accounts by **sign-in email**
  (`TEST_USER_EMAILS`): Premium from their first request, left out of the admin metrics and of
  the daily-health activity. Both stay out of the scheduled passes, B included: a pass over the
  subscribers would pay for them ([09-backend](../rules/09-backend.md#end-to-end-tests-pay-nothing)). A journey that
  needs recommendations on B's shelves gets fixed ones.
- **What the flows may cost.** Nothing, the first night included: the server refuses every paid call of a
  test account at one point, and answers a fixed content where a journey needs one
  ([09-backend](../rules/09-backend.md#end-to-end-tests-pay-nothing)). Until the project has that refusal, a flow
  opens no path that leads to a paid call, and the report says it is missing. Whatever the server refuses, a
  flow opens a page made for everyone (an announced volume, a person) on one fixed entry, never "the
  first" of a list that moves, and nothing the test does may write to a shared catalogue. A flow added
  says in its commit which paid steps it goes by, and that none is called.
- **What a test account cannot reach.** Test accounts are Premium by email, so a subscription
  wall or a quota gate is captured through the debug build's previews (an intent extra), on
  fixture data, and its live counterpart (the Premium sheet, restoring purchases) checked as
  it is. A screen debug builds skip (a forced-update gate) is left out and said so.
- **Two readers on one phone.** At least one flow switches accounts the way a reader does:
  signed out from the profile, the app not cleared, the other account picked; then it checks
  that nothing of the first (snapshots, figures, titles, a book hidden from friends) shows on
  the second.
- **The phone always back as it was.** A flow that changes the phone's state (airplane mode
  for the offline journey) is undone by the script's exit trap and again before the journeys,
  so a failed or killed night never leaves the phone offline.
- **Fast execution on the test phone.** By default `android/e2e/run.sh` drives the Maestro YAML
  flows through a Bun gRPC runner (`android/e2e/fast-runner.ts`) talking directly to Maestro's
  on-device instrumentation server (`dev.mobile.maestro.test`) over HTTP/2 + ADB: about 25 minutes
  against 80, with the same JUnit XML, `commands.json` chapters/masks and screenshots (pass `--maestro`
  to fall back to the standard Maestro CLI). On full runs, `00-reset` is skipped (`RESET=0`)
  when the previous full run confirmed A's deletion, `focus.log` uses one persistent `adb shell`
  loop, the 3,000-event monkey uses `--throttle 25`, and `ffmpeg` masking uses `-preset ultrafast`.
- **Wait for the screen, never for a fixed delay.** A runner that saves time with fixed sleeps taps
  what is still sliding in: another account, the next row of a menu. The runner reads whether the app
  is still drawing (its frame counter, `dumpsys gfxinfo`, and the focused window, 0.1 s) and reads the
  accessibility tree again only when it drew something; a system window, whose frames it cannot count,
  is read twice; typed text is checked in its field. The script installs the driver when it is missing
  (the Maestro CLI removes it as it ends) and films nothing without `ffmpeg`, which masks the pickers.
- **A speed or stability claim is a whole night.** A runner change is accepted after two whole green
  nights in a row, and the time cap is set from their measured duration, never from a partial run.
- **Clean production.** The last flow deletes A, which wipes everything it created; the first
  flow deletes whatever A a failed night left. B is never deleted.
- **A screen library.** Every journey captures each screen it opens; the run replaces one
  folder of PNGs every night (never a pile of nights), for visual and UX reviews.
- **Monkey testing.** After the journeys, `adb shell monkey` restricted to the e2e package,
  system keys off, camera permission revoked (no paid scan), a seed taken from the date so a
  crash replays; a crash or an ANR fails the night with its stack. Every picture it leaves in
  the gallery (a random gesture can take a system screenshot) is deleted right after it: a
  journey that picks the newest photo would otherwise scan it the next night.
- **One failure counts once.** With `stopApp: false`, a sheet a failed flow left open fails every flow
  after it. Each flow starts by closing what is open, or relaunches the app; the closing of the
  sheet itself is checked in the flow it belongs to, so that this hides no defect.
- **The cleanup has its own verdict.** The script logs the exit code of the deletion of A by itself, and
  exits non-zero when either the journeys or the cleanup failed: a code added up says "A was not
  deleted" when three journeys failed and the deletion went well.
- **A script that calls `adb shell` closes its standard input** (`exec </dev/null` at its top), unless it
  reads it on purpose: `adb shell` reads it to the end, and swallows the rest of a command given through
  `bash -s`. The exit code after it is then never printed, and a red run answers 0. Checked on a red suite
  too: its `exit 1` shows.
- **A flow touches a name, never a point.** A button found by its position has no accessible name: it
  gets one (rule 19-android on Android, the accessibility rule of 10-ios on iOS). Two rows whose labels differ only by
  case, or a counter and the row below it, are told apart by an id (`testTagsAsResourceId`), once
  the content that moves them has loaded, and each id is checked to open its own page. A tab is
  named by its row (`leftOf` or `rightOf` a neighbour that is always there) or by an id, never by its
  text alone: the page may say the same word, and the tap opens that instead.

## The iOS side (projects with the `ios` stack and a Mac left on)
The same journeys run on iOS from the person's Mac, started by the server over SSH, after the
Android run, as a second task of this routine (`<app>-e2e-ios`, 5:45, Opus).
- **No Sign in with Apple in a test.** An e2e build (Debug plus the `E2E` compilation condition,
  `$(inherited) E2E` on the `xcodebuild` command line) signs the test readers in by Firebase
  email and password, at launch (`-e2eAccount`) and by a deep link on the running app; the
  passwords are compiled in from a 600 file outside the repository, never passed as launch
  arguments. The server refuses a password sign-in for any email outside `TEST_USER_EMAILS`.
  No Release build contains the code (`#if DEBUG && E2E`).
- **Its own throwaway reader** (`<A>+ios@…`), never Android's A: two suites deleting one account
  break each other. B is shared, read only. The runner refuses a flow naming Android's A, and
  the deletion flow checks the reader's profile name first.
- **The Mac lets the server in with one forced command** (`ios/e2e/ssh-entry.sh` in
  `authorized_keys`: `restrict,from="<server>",command=...`, the server's own key), actions
  `run` (a separate night clone reset to `origin/main`, then `ios/e2e/run.sh`), `results` (a
  tar of the last run and the screens) and `status`. The Mac stays on power with `sleep 0`;
  after a reboot someone logs in once (no GUI session, no simulator: exit 2).
- **The runner** builds once (signed locally, `CODE_SIGN_IDENTITY=-`: an unsigned simulator
  build cannot reach the keychain), takes the build slot and the simulator lock, uses the one
  existing simulator booted with DeviceHub open, and writes the same report as Android.
- **The task** waits for Android's phone lock where there is one (`flock -w 5400`), runs, fetches the results,
  reruns the whole suite once on a failure to tell flaky from broken, then **repairs what is
  broken before it ends**: the test when the app is right, the app or the server when it is
  wrong, never a weakened assertion. It brings its `claude/e2e-<slug>` pull request to `main`
  and replays the suite there until it is green, with no maximum number of replays
  ([04-push](../rules/04-push.md#a-pull-request-has-one-owner-until-main-is-green)). It stops at
  a report only for what needs the person: a product choice, a secret, an access, a new cost.
- **A simulator shared with other projects** holds their photos too, some dated later than the
  test's own: the e2e build finds its test photo by what it is (its size), never as the newest, and
  the suite stops before the scan, with a clear message, when it is not there: another photo would not
  get the fixed answer. The library itself is never emptied.
- **A failure is read before it is looked at**: `screen-hierarchy/*.json` gives the texts on screen, and
  `device-simulator.log` the size and the duration of each request. Take the useful lines only
  (the log reaches 30 MB and may hold identifiers) and delete the copy. A picture comes after.
- **SSH from a sandbox** (`bwrap`): the system's own client configuration may be unreadable there and
  fail before any connection. The direct link to the Mac takes `-F /dev/null` with everything it
  needs on the command line: its key, its `UserKnownHostsFile`, `StrictHostKeyChecking=yes` and
  `ConnectTimeout`. `status` succeeds, and an unknown host key is refused, before any `run`.

## When it runs
Chained on the Android catch-up: that routine's last step writes a dated marker
(`<data dir of android-catch-up>/done`), a systemd path unit on the host starts this routine
as soon as it changes, so the APK tested is the one of `main` after tonight's port. Every
night, even when nothing was ported: a server deploy can break the app too. A fallback timer
at 7:00 starts it on the last APK of `main` if the catch-up never finished, and the report
says so. A guard on the service (`ExecCondition` on a `last-run` date) keeps it to one run a
day, whichever trigger comes first. Under a supervisor that gives each run a stamp, whatever
checks that the APK was tested today reads that stamp (this routine, this project, this local
date), never a `last-run` file nobody writes any more; a proof absent, out of date or already
used is refused.

## Steps
1. Fetch, and run the script from a detached worktree of `origin/main` (the main checkout is
   shared with other sessions), after checking that it is one and that `TMPDIR` is on the disk
   ([16-routines](../rules/16-routines.md#rules)): `android/e2e/run.sh`, 40 minutes at most after acquiring the locks
   (a green night takes about 25). It writes
   `<data dir>/runs/latest/report.md` with `junit.xml`, `maestro.log` and the screenshots of
   every failed step. Exit 0 all green, 1 a flow failed, 2 the run could not start.
2. Exit 2: say why in one line at the top (phone unplugged, debugging not authorised,
   battery, no APK, the phone lent to a workstation session) and what the person must do. Stop.
3. A failed flow: open its screenshots and the end of `maestro.log`, run it once more alone
   (`run.sh --no-install <flow>`), and file it under one of:
   - **the app**: the screen, what the flow expected, what is on screen, the likely commit. Repair
     the cause with a regression test; a design choice or visual work is reported instead;
   - **the server**: the API error, the request, the likely commit. Same repair;
   - **the test**: a label renamed by a port, a timing. Fix the flow in a pull request
     `claude/e2e-<date>`, merge it once every check is green;
   - **the environment**: phone asleep, a system dialog, the network.
   Green on the second run: flaky, said so, and its cause is repaired too.
   **Then replay the whole suite, until it is green, without the person**: on the fix, never the
   repaired flow alone; repair what is still red and replay; merge; replay on `main` with the build
   of `main`. The run is finished on that last green suite. **No maximum number of
   replays**: nobody comes after this run to repair what it leaves. Each replay follows a repair or new
   evidence, never the same suite played again in the hope of a green; when the same red comes back, the
   cause was wrong, so gather what is missing and take another way. A lock is waited for, an outside
   service that does not answer is a fact the test lives with. The run ends on a red only when nothing on
   its side can move: a phone unplugged, a secret, an access, a new cost, a product or design choice, a
   quota spent. It then names the one thing it asks, and the next run starts there. A red
   left by an earlier night, or this routine's open pull request, comes before anything else.
   The test scripts have a CI check of their own that needs no phone (shell syntax, the runner's
   tests, each flow parsed, its commands and files known, its place in the order): a repair no
   workflow watches has an empty check list, and waits for a person for ever.
4. Never impose a short shell or background-command timeout (such as 10 minutes) on a chained
   reset + sign-up + retry + cleanup, or A's deletion can be killed mid-flight; run the deletion
   flow (`android/e2e/flows/end`) in its own command after a failure so A is guaranteed gone.
5. **QA.** From tonight's screens and the day's commits, list the journeys the suite does not
   cover yet, most valuable first, and add at most two flows a night (each green twice, no
   paid call) in the same kind of pull request.

## Standing authorisation
Push `claude/e2e-<date>` branches, open the pull request, merge it once every check is green. They
hold the tests and, for a defect the suite proves, the smallest repair of its cause in the app or
the server. Never push to `main`, never tag, never deploy by hand, never resolve Sentry issues,
never weaken an assertion. What needs the person is reported with its evidence: a product or design
choice, a secret, an access, a new cost.

## Report
Clear and short, in the person's language: the verdict in one line; the APK tested (commit of
`main`, or the commit built for iOS) and whether the catch-up had finished; every scenario as a checklist with its title,
passed, failed or flaky, with its time; the night's times (start, end, total, and each phase:
phone and install, journeys, monkey, deletion of A), a flow or a phase that took half as long
again as on the previous nights said so; for each failure what broke in one sentence, its category and its
screenshot (sent as a file when the session can); what was fixed tonight; the flows added; the
journeys still missing. A flow red two nights in a row is said so.
