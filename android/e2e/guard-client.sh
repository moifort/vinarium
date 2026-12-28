# Sourced by run.sh while it holds phone.lock.
# The same file as Boukin's: see phone-guard.sh. The folder keeps its name for that reason.
guard_dir=/data/local/tmp/boukin-e2e
guard_id="$$-$RANDOM-$RANDOM"
guard_pid=''
guard_mode=''

guard_start() {
  local script="$guard_dir/$guard_id.sh" reply
  adb shell "mkdir -p $guard_dir" &&
    adb push "$REPO/android/e2e/phone-guard.sh" "$script" >/dev/null &&
    adb shell "cd $guard_dir || exit 1; nohup setsid sh $script $guard_id $full_run </dev/null >/dev/null 2>&1 &" ||
    return 1
  reply=$(adb shell "cd $guard_dir || exit 1
    for i in \$(seq 20); do
      if grep -q '^$guard_id ' status 2>/dev/null; then cat status; break; fi
      sleep 1
    done
    rm -f $script") || return 1
  case "$reply" in
    "$guard_id ready private") guard_mode=private ;;
    "$guard_id ready plain") guard_mode=plain ;;
    *) return 1 ;;
  esac
  # In a Bash subshell $$ is the original runner's PID. Never keep renewing an orphan's lease.
  ( failures=0
    while kill -0 "$$" 2>/dev/null; do
      if timeout 4 adb shell "cd $guard_dir && grep -q '^$guard_id ready ' status && touch $guard_id.pulse"; then
        failures=0
      else
        failures=$((failures + 1))
        if [ "$failures" -ge 3 ]; then
          kill -TERM "$$"
          exit 1
        fi
      fi
      sleep 10
    done ) </dev/null >/dev/null 2>&1 9>&- &
  guard_pid=$!
}

guard_stop() {
  [ -n "$guard_pid" ] || return 0
  kill "$guard_pid" 2>/dev/null || true
  wait "$guard_pid" 2>/dev/null || true
  guard_pid=''
  adb shell "cd $guard_dir || exit 1
    touch $guard_id.stop
    for i in \$(seq 20); do
      grep -qx '$guard_id restored' status && exit 0
      grep -qx '$guard_id failed' status && exit 1
      sleep 1
    done
    exit 1"
}
