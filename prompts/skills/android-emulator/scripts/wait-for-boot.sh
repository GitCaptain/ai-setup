#!/usr/bin/env bash
# Usage: wait-for-boot.sh emulator-5554 [timeout_seconds]
# Checks Android boot readiness with a bounded deadline.
set -euo pipefail
serial="${1:-}"
limit="${2:-180}"
if [[ ! "$serial" =~ ^emulator-[0-9]+$ ]]; then
  echo 'Usage: wait-for-boot.sh emulator-5554 [timeout_seconds]' >&2
  exit 2
fi
if [[ ! "$limit" =~ ^[0-9]+$ || "$limit" -lt 1 || "$limit" -gt 1800 ]]; then
  echo 'timeout_seconds must be an integer between 1 and 1800' >&2
  exit 2
fi
command -v adb >/dev/null 2>&1 || { echo 'adb not found' >&2; exit 127; }
start="$SECONDS"
while (( SECONDS - start < limit )); do
  if adb devices | awk -v s="$serial" '$1==s && $2=="device" { found=1 } END{ exit !found }'; then
    boot="$(adb -s "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
    if [[ "$boot" == '1' ]]; then
      echo "$serial boot complete"
      exit 0
    fi
  fi
  sleep 2
done
echo "Timed out after ${limit}s waiting for $serial boot completion" >&2
adb devices -l >&2 || true
exit 1
