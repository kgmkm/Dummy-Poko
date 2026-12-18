#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'find "$tmp" -depth -delete' EXIT
mkdir "$tmp/research" "$tmp/build"
cp research/select.sh "$tmp/research/"
cd "$tmp"
cat > build/probe-A <<'MOCK'
#!/bin/bash
echo "${0##*/} $1" >> trace
if [[ "$1" = preflight ]]; then
  if [[ "$0" == *-A ]]; then exit "$A"; else exit "$B"; fi
fi
exit "$RESULT"
MOCK
cp build/probe-{A,B}
chmod +x build/probe-*
expect() {
  : > trace
  rc=0
  A=$1 B=$2 RESULT=$3 bash research/select.sh >/dev/null || rc=$?
  [[ $rc = "$4" && "$(cat trace)" = "$5" ]]
}
expect 0 0 0 0 $'probe-A preflight\nprobe-A check'
expect 11 0 0 0 $'probe-A preflight\nprobe-B preflight\nprobe-B check'
expect 11 11 0 11 $'probe-A preflight\nprobe-B preflight'
expect 1 0 0 1 'probe-A preflight'
expect 0 0 20 20 $'probe-A preflight\nprobe-A check'
expect 0 0 21 21 $'probe-A preflight\nprobe-A check'
echo '6 selection cases passed'
