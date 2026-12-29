#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export COUNTER="$tmp/count"
export PATH="$tmp:$PATH"
cat >"$tmp/sleep" <<'EOF'
#!/bin/bash
exit 0
EOF
cat >"$tmp/fake" <<'EOF'
#!/bin/bash
n=0
[[ ! -f "$COUNTER" ]] || n=$(cat "$COUNTER")
n=$((n+1))
echo "$n" >"$COUNTER"
case "$1" in
  ok) exit 0;;
  transient) if ((n<3)); then echo 'Received status code 429 from server: Too Many Requests' >&2; exit 7; fi; exit 0;;
  forever) echo 'Received status code 429 from server: Too Many Requests' >&2; exit 7;;
  fatal) echo 'Compilation failed' >&2; exit 9;;
esac
EOF
chmod +x "$tmp/sleep" "$tmp/fake"
check() {
  rm -f "$COUNTER"
  local scenario="$1" expected="$2" calls="$3" code=0
  bash "$root/scripts/gradle_retry.sh" "$tmp/fake" "$scenario" || code=$?
  [[ "$code" == "$expected" && "$(cat "$COUNTER")" == "$calls" ]]
}
check ok 0 1
check transient 0 3
check forever 7 3
check fatal 9 1
echo 'PASS: 4 retry scenarios'
