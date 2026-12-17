#!/bin/bash
set -eu
umask 077
base="$HOME/Library/Application Support/Dummy-Poko"
agents="$HOME/Library/LaunchAgents"
domain="gui/$(id -u)"
[[ $(id -u) != 0 ]] || exit 1
case "$1" in
status)
  for name in VirtualDisplay DisplayGuard; do
    echo "$name"
    launchctl print "$domain/local.dummy-poko.$name" | grep -E '^[[:space:]]*pid = [0-9]+' || exit 1
  done
  state=$("$base/DisplayGuard" status)
  echo "$state"
  [[ "$state" == *server=1 ]] || exit 1
  if [[ "$state" == "closed=1 AC=1 server=1" ]]; then
    pmset -g assertions | grep -F "Server Display: closed on AC" || exit 1
  fi ;;
install)
  if pgrep -x VirtualDisplay >/dev/null; then echo "VirtualDisplay already running. Stop it first."; exit 1; fi
  mkdir -p "$base" "$agents"
  for name in VirtualDisplay DisplayGuard; do
    label="local.dummy-poko.$name"
    plist="$agents/$label.plist"
    if [[ -e "$plist" ]]; then echo "Run make uninstall first."; exit 1; fi
    install -m 755 "build/$name" "$base/$name"
    plutil -create xml1 "$plist"
    plutil -insert Label -string "$label" "$plist"
    plutil -insert ProgramArguments -xml '<array/>' "$plist"
    plutil -insert ProgramArguments.0 -string "$base/$name" "$plist"
    plutil -insert KeepAlive -bool true "$plist"
    plutil -insert LimitLoadToSessionType -string Aqua "$plist"
    plutil -insert StandardErrorPath -string "$base/$name.log" "$plist"
    launchctl bootstrap "$domain" "$plist"
  done ;;
uninstall)
  for name in DisplayGuard VirtualDisplay; do
    label="local.dummy-poko.$name"
    if launchctl print "$domain/$label" >/dev/null 2>&1; then launchctl bootout "$domain/$label"; fi
    for file in "$agents/$label.plist" "$base/$name" "$base/$name.log"; do if [[ -f "$file" ]]; then unlink "$file"; fi; done
  done
  rmdir "$base" 2>/dev/null || true ;;
*) exit 2 ;;
esac
