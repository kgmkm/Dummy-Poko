#!/bin/bash
set -eu
app="$HOME/Applications/Dummy-Poko.app"
bin="$app/Contents/MacOS/Dummy-Poko"
running() { pgrep -x Dummy-Poko >/dev/null; }
case "$1" in
report|share)
  result=2
  for i in {1..32}; do
    result=0
    body=$("$bin" report) || result=$?
    if [[ $result != 2 ]]; then break; fi
    sleep 1
  done
  printf '%s\n' "$body"
  if [[ $1 == report || $result -gt 1 ]]; then exit "$result"; fi
  export GH_HOST=github.com
  repo=kgmkm/Dummy-Poko
  account=$(gh api user --jq .login)
  issue=$(gh issue list --repo "$repo" --state open --search '"Hardware compatibility reports" in:title' --json number,title --jq '[.[] | select(.title=="Hardware compatibility reports")] | if length>1 then "ambiguous" elif length==1 then .[0].number else empty end')
  if [[ -z "$issue" ]]; then
    printf 'No reporting thread. Create a new issue with this report as %s at https://github.com/%s? This may become public. Type SHARE to confirm: ' "$account" "$repo"
    read -r consent </dev/tty || exit 1
    [[ $consent == SHARE ]] || exit 1
    gh issue create --repo "$repo" --title "Hardware compatibility reports" --body "$body"
    exit 0
  fi
  [[ "$issue" =~ ^[0-9]+$ ]] || exit 1
  printf 'Post the above as %s to https://github.com/%s/issues/%s? This may become public. Type SHARE to confirm: ' "$account" "$repo" "$issue"
  read -r consent </dev/tty || exit 1
  [[ $consent == SHARE ]] || exit 1
  gh issue comment "$issue" --repo "$repo" --body "$body"
  ;;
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
  for key in compatibility compatibility.A compatibility.B compatibility.Unavailable backend compact displaySettings openLidAwake; do
    defaults delete local.dummy-poko.Menu "$key" 2>/dev/null || true
  done
  defaults delete local.dummy-poko.Menu mode 2>/dev/null || true ;;
*) exit 2 ;;
esac
