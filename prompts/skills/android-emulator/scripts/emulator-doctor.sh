#!/usr/bin/env bash
# Read-only SDK/emulator diagnostic report. Never changes device state.
set -uo pipefail
say(){ printf '\n### %s\n' "$1"; }
say 'Environment'
printf 'OS: %s\n' "$(uname -s 2>/dev/null || printf unknown)"
printf 'ANDROID_HOME: %s\nANDROID_SDK_ROOT: %s\n' "${ANDROID_HOME:-unset}" "${ANDROID_SDK_ROOT:-unset}"
for tool in java adb emulator sdkmanager avdmanager; do
  printf '%-14s %s\n' "$tool" "$(command -v "$tool" 2>/dev/null || printf not-in-PATH)"
done
say 'Likely SDK directory'
for p in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "${HOME:-}/Android/Sdk" "${HOME:-}/Library/Android/sdk"; do
  if [[ -n "$p" && -d "$p" ]]; then printf '%s\n' "$p"; fi
done
say 'ADB devices'
if command -v adb >/dev/null 2>&1; then adb devices -l || true; else echo 'adb unavailable'; fi
say 'AVDs'
if command -v emulator >/dev/null 2>&1; then emulator -list-avds || true; else echo 'emulator unavailable'; fi
say 'Project build'
[[ -f ./gradlew ]] && echo 'Gradle wrapper: ./gradlew' || echo 'Gradle wrapper not found in current directory'
[[ -f ./settings.gradle.kts || -f ./settings.gradle ]] && echo 'Gradle settings found' || echo 'Gradle settings not found in current directory'
say 'Finished (diagnostics only)'
