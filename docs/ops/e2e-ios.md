# iOS end-to-end run: Vinarium's procedure

The routine plays the iOS scenarios on the Mac hub's iPhone 17, repairs what is red and ends on a
whole green suite. What the scenarios cover and how the stack is built: [docs/e2e.md](../e2e.md).
The report is in French.

The scenarios are local and thrown away: Firebase emulators, the Nitro server, a stubbed scan. One short
flow then checks production, from an account's creation to its deletion, with no invitation and in under
three minutes. It runs once `~/Code/.vinarium-e2e.env` exists on the Mac with its account's email and
password; without it the run skips it, and the report says production was not checked. No model is called,
so a replay costs nothing.

## Access

The routine runs on pi6, the simulator is on the Mac. One key opens three commands there and nothing
else ([`ios/e2e/ssh-entry.sh`](../../ios/e2e/ssh-entry.sh)). On pi6, inside the tools launcher
(`~/boukin-t3/outils bash -s`, the repository is `/workspace/vinarium`):

```bash
K=/home/claude/.claude/taches-donnees/vinarium-e2e-ios
"$K/mac" status     # could a run start now
"$K/mac" run        # origin/main in the night checkout, then every scenario: 0 green, 1 red, 2 not run
"$K/mac" results    # the last run's folder, as a tar on stdout
```

`mac` is the private side of the access: the address, the key and the known host. Never print, copy
or commit it. `run` plays `origin/main` and nothing else, never a branch.

## A run

1. `mac status` must say `target: hub iPhone 17`, `simulator lock: free`, `xcodebuild: none`,
   `ports taken: none`, and the console user expected. Boukin's own night uses the same simulator from
   05:45 and holds the same lock: while it is busy, look again every ten minutes, for two hours.
   Never remove the lock, never take another simulator.
2. `rc=0; "$K/mac" run >"$K/last-run.log" 2>&1 || rc=$?`, in the background, for 60 minutes. A lost
   connection does not stop the run on the Mac: wait for the lock to be free before anything else, and
   never start a second run beside one that may be alive.
3. `mkdir -p "$K/runs" && "$K/mac" results | tar -xzf - -C "$K/runs"`, then read `report.md`, `junit.xml`, `run.log`. A report whose
   folder is older than the run is a stale one: the run did not happen.
4. Exit 2 is not a red suite: the reason is the last line of `last-run.log`. A run turned away because
   the simulator is in use leaves no report.

**The Mac does not answer, nobody is logged in, or `mac` is missing**: the night is played on GitHub
instead, `gh workflow run e2e.yml --ref main`, and the report says so. Its result bundle is the
artifact `e2e-xcresult` of a red run.

## Repairing until green

- Read the text first: the failed step in `report.md`, `e2e.log`, the server's requests at its end. The
  captures of a failed or `flaky` scenario are in `failures/`: open those of that failure alone, and
  only when the text does not prove the cause.
- A `flaky` scenario passed on a later try. It is not settled: find what it depends on and repair it.
- Repair the test when the app is right, the app or the server when it is wrong, on a branch
  `claude/e2e-<slug>` in a worktree of `origin/main`. Never weaken, skip or remove an assertion to reach
  green. Look for the same mechanism in the other scenarios, in the Android flows
  ([e2e-android.md](e2e-android.md)) and in the screens that share it.
- Before the merge, the branch proves itself on GitHub: `gh workflow run e2e.yml --ref <branch>`.
- Then the pull request, every check green, the squash, Deploy when it runs, and the **whole** suite
  again with `mac run`. The occurrence ends on that green run. Still red: start again. There is no
  maximum number of replays, but each one follows a repair or new evidence.
- `mac run` executes `run.sh` from the night checkout, always `origin/main`. `ssh-entry.sh` and
  `status` come from the owner's working checkout: a repair there applies once the owner has pulled it.

Stop and report as blocked only when nothing on this side can move: a product or visual choice, a
secret, an access, a new cost, a change on the Mac itself. The report names that one thing.

## Limits

- Never drive the interface by hand, never another simulator, never a runtime download.
- Never a tag, a release, a manual deployment or a write in production, the short flow's own account apart.
- The repository is public: no address, account, capture or raw log in a commit or a pull request.

## Report

The verdict first, whether production was checked, then each scenario with its time, the commit played, where it was played (hub or
GitHub), what was flaky, what was repaired with its pull request, and a scenario 1.5 times slower than
in the previous runs of `$K/runs`.

## Setting up the access, once

By the owner, or with their explicit go: it opens the Mac to pi6 for these three commands.

1. On pi6, a key of its own in `$K/ssh/`, the Mac's host key in `$K/ssh/known_hosts`, and `$K/mac`,
   executable by its owner alone:

   ```bash
   #!/bin/bash
   K=$(cd "$(dirname "$0")" && pwd)
   exec ssh -F /dev/null -n -i "$K/ssh/id_ed25519" -o BatchMode=yes -o ConnectTimeout=15 \
     -o ServerAliveInterval=60 -o UserKnownHostsFile="$K/ssh/known_hosts" <user>@<mac> "$@"
   ```

2. On the Mac, one line in `~/.ssh/authorized_keys`, which gives that key the entry script and nothing
   else, from pi6 alone:

   ```
   restrict,from="<pi6>",command="<checkout>/ios/e2e/ssh-entry.sh" ssh-ed25519 <public key> vinarium-e2e-ios
   ```
