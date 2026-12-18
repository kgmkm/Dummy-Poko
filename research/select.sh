#!/bin/bash
# Research only. Never retry after display creation, failed cleanup, or a crash.
set -eu
cd "$(dirname "$0")/.."
preflight_a() {
  case "$1" in
    auto) build/probe-A preflight ;;
    simulate-missing-A) return 11 ;;
    *) return 64 ;;
  esac
}
if preflight_a "${1:-auto}"; then
  choice=A
else
  rc=$?
  [[ $rc = 11 ]] || exit "$rc"
  choice=B
  build/probe-B preflight
fi
echo "Testing $choice"
exec "build/probe-$choice" check
