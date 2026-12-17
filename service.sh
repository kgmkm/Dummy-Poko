#!/bin/bash
set -eu
app="$HOME/Applications/Dummy-Poko.app"
bin="$app/Contents/MacOS/Dummy-Poko"
running() { pgrep -x Dummy-Poko >/dev/null; }
case "$1" in
status)
  "$bin" status
  ;;
install)
  [[ $(id -u) != 0 && ! -e "$app" ]] || { echo 'Use a normal account and remove the previous app first.'; exit 1; }
  if running || pgrep -x VirtualDisplay >/dev/null || pgrep -x DisplayGuard >/dev/null; then
    echo 'An instance or older version is running. Stop it first with the lid open.'; exit 1
  fi
  mkdir -p "$HOME/Applications"
  stage=$(mktemp -d "$HOME/Applications/.poko.XXXXXX")
  installed=0
  cleanup() {
    if [[ $installed == 1 ]] && ! running; then mv "$app" "$stage/Dummy-Poko.app"; fi
    if [[ -d "$stage" ]]; then find "$stage" -depth -delete; fi
  }
  trap cleanup EXIT
  ditto build/Dummy-Poko.app "$stage/Dummy-Poko.app"
  codesign --verify --strict "$stage/Dummy-Poko.app"
  mv "$stage/Dummy-Poko.app" "$app"
  installed=1
  open "$app"
  for i in {1..10}; do
    sleep 1
    if running && [[ -x "$bin" ]]; then
      installed=0
      "$bin" status || echo 'Check the Poko menu for startup diagnostics.'
      exit 0
    fi
  done
  exit 1 ;;
uninstall)
  if running; then echo 'Open the lid and quit Dummy-Poko from its menu first.'; exit 1; fi
  [[ -d "$app" && ! -L "$app" ]] || exit 1
  [[ $(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist") == local.dummy-poko.Menu ]] || exit 1
  "$bin" unregister
  find "$app" -depth -delete
  defaults delete local.dummy-poko.Menu mode 2>/dev/null || true ;;
*) exit 2 ;;
esac
