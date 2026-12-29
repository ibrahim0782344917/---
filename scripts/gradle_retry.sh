#!/usr/bin/env bash
# Retry a transient Maven/Gradle HTTP 429 only. Never hide real build failures.
set -euo pipefail
if (( $# == 0 )); then echo 'usage: gradle_retry.sh command [args...]' >&2; exit 2; fi
log=$(mktemp)
trap 'rm -f "$log"' EXIT
for attempt in 1 2 3; do
  set +e
  "$@" 2>&1 | tee "$log"
  result=( "${PIPESTATUS[@]}" )
  set -e
  code=${result[0]}
  if (( result[1] != 0 )); then exit "${result[1]}"; fi
  if (( code == 0 )); then exit 0; fi
  if (( attempt == 3 )) || ! grep -Eiq 'Received status code 429|HTTP([ /][0-9.]+)?[ :]+429|429 Too Many Requests|status code[: ]+429' "$log"; then
    exit "$code"
  fi
  delay=$((30 * 2 ** (attempt - 1)))
  printf 'Gradle dependency HTTP 429: retry %s/3 in %ss\n' "$((attempt + 1))" "$delay" >&2
  sleep "$delay"
done
