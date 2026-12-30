#!/system/bin/sh
# Runs detached on the Pixel. Only this process writes temporary settings, even if the host
# disappears halfway through setup. Keep the snapshot until restoration has been verified.
#
# The same file as Boukin's android/e2e/phone-guard.sh, on purpose: both suites share the test phone,
# this folder, its lock and its snapshot, so either one puts back what a run of the other left.
id=$1
full=$2

save() {
  value=$(settings get "$1" "$2") || return 1
  case "$value" in null) ;; ''|*[!0-9.]*) return 1 ;; esac
  printf '%s %s %s\n' "$1" "$2" "$value" >>pending
}

snapshot() {
  : >pending || return 1
  for key in window_animation_scale transition_animation_scale animator_duration_scale stay_on_while_plugged_in; do
    save global "$key" || return 1
  done
  save system user_rotation && save system accelerometer_rotation && save global zen_mode &&
    mv pending original
}

restore() {
  # Stop this run's recorder before unlocking notifications after a lost connection.
  if [ -f recorder ]; then
    pid=$(cat recorder)
    if tr '\000' '\n' <"/proc/$pid/cmdline" | grep -Fxq /sdcard/e2e-journey.mp4; then
      kill -INT "$pid"
      sleep 1
    fi
    rm -f /sdcard/e2e-journey.mp4 recorder
  fi
  failed=0
  if [ -f privacy ]; then
    cmd statusbar send-disable-flag none || failed=1
  fi
  while read -r namespace key value; do
    if [ "$key" = zen_mode ]; then
      # Never replace an existing manual or scheduled rule with a shell-created one.
      [ -f privacy ] && [ "$value" = 0 ] || continue
      cmd notification set_dnd off || failed=1
      sleep 1
    elif [ "$value" = null ]; then
      settings delete "$namespace" "$key" || failed=1
    else
      settings put "$namespace" "$key" "$value" || failed=1
    fi
    [ "$(settings get "$namespace" "$key")" = "$value" ] || failed=1
  done <original
  cmd power set-fixed-performance-mode-enabled false
  cmd connectivity airplane-mode disable
  svc wifi enable
  [ "$failed" = 0 ] && rm -f privacy original
}

finish() {
  trap - EXIT HUP INT TERM
  if restore; then echo "$id restored" >status; else echo "$id failed" >status; fi
  rm -f "$id.stop" "$id.pulse"
}

guard() (
  flock -n 8 || exit 1
  # A reboot or the guard itself being killed can leave an unfinished snapshot.
  if [ -f original ]; then restore || exit 1; fi
  snapshot || exit 1
  trap finish EXIT
  trap 'exit 1' HUP INT TERM
  for key in window_animation_scale transition_animation_scale animator_duration_scale; do
    settings put global "$key" 0 && [ "$(settings get global "$key")" = 0 ] || exit 1
  done
  settings put system accelerometer_rotation 0 && settings put system user_rotation 0 || exit 1
  svc power stayon usb || exit 1
  cmd power set-fixed-performance-mode-enabled true
  mode=plain
  if [ "$full" = 1 ]; then
    if grep -qx 'global zen_mode 0' original; then
      touch privacy && cmd notification set_dnd none || exit 1
      sleep 1
    fi
    # Whatever Do Not Disturb the owner has on: behind the shade is their own player, one tap away.
    if touch privacy &&
      cmd statusbar send-disable-flag statusbar-expansion notification-icons notification-peek &&
      [ "$(settings get global zen_mode)" = 2 ]; then
      mode=private
    fi
  fi
  echo "$id ready $mode" >status
  # A pulse every ten seconds. No host clock, USB link or host cleanup needed on expiry.
  missed=0
  while [ ! -f "$id.stop" ] && [ "$missed" -lt 30 ]; do
    if [ -f "$id.pulse" ]; then rm -f "$id.pulse"; missed=0; fi
    sleep 2
    missed=$((missed + 1))
  done
)

# Android's mksh closes descriptors opened by exec when invoking the flock utility.
guard 8>lock
