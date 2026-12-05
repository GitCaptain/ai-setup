---
name: android-emulator
description: >-
  Set up, discover, launch, diagnose, and safely operate Android Virtual Devices
  with SDK tools and ADB; tap, swipe, type, inspect UI; build, install, exercise, and verify Android applications
  using real emulator UI/instrumentation tests. Use for Android Gradle, Kotlin,
  Jetpack Compose, Espresso, UI Automator, emulator boot, screenshots, and logcat.
---

# Android Emulator: evidence-based development and testing

Use this skill when Android implementation requires an emulator, ADB, screenshots, UI tests, installation, device debugging, or acceptance checks. Act as the sole agent: **do not launch other LLMs, OMP processes, or subagents**. Emulator/Gradle subprocesses are normal tools, not additional agents.

## Required outcome

Do not accept a successful build, `adb devices`, or an app merely starting as proof that a feature works. Prove the requested user workflow with **meaningful assertions** on a booted emulator, and preserve failure evidence. Use the project's established tests and build conventions before creating new ones.

## 1. Inspect the environment first

Use the `bash`/terminal tool. Commands shown are Unix shell examples; adapt to Windows/PowerShell when necessary.

```bash
pwd
ls -la
printf 'ANDROID_HOME=%s\nANDROID_SDK_ROOT=%s\n' "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}"
command -v adb || true
command -v emulator || true
command -v sdkmanager || true
command -v avdmanager || true
command -v java || true
ls -l ./gradlew 2>/dev/null || true
adb devices -l
emulator -list-avds
```

SDK tools can live under `$ANDROID_HOME/{platform-tools,emulator,cmdline-tools/latest/bin}` or the platform's default SDK directory even when absent from PATH. Detect the actual installed SDK; do not assume it exists or blindly install a second one. Check `local.properties` for `sdk.dir`, without committing host-specific paths.

Inspect `settings.gradle[.kts]`, module names, Android Gradle Plugin/Gradle/JDK versions, `build.gradle[.kts]`, SDK levels, build variants, `src/androidTest`, and application IDs before choosing commands. Do not assume a module is named `app`.

For an optional concise environment report, run `bash ~/.omp/agent/skills/android-emulator/scripts/emulator-doctor.sh` (or locate this script relative to the discovered SKILL.md path). This script is diagnostic and read-only.

## 2. Select a safe test device

1. Prefer an already configured **AVD** compatible with the app's min SDK and ABI. Check `emulator -list-avds` and `adb devices -l`.
2. Never run installs, taps, wipes, reboots, or tests on a physical user phone unless explicitly authorized.
3. If multiple Android devices are attached, choose one emulator serial (`emulator-5554`, etc.) and consistently use `adb -s "$SERIAL"`.
4. If no compatible AVD exists, inspect installed system images and SDK components with `sdkmanager --list_installed`; install minimal required Android SDK/AVD components using the configured SDK manager if locally permitted. Choose an ABI matching host acceleration; prefer reasonably small images under tight RAM constraints. Do not wipe an existing AVD to work around failures.
5. Create a new named test AVD when needed and appropriate; do not modify the user's existing AVD settings. Example *after selecting an actually installed or installable image*:

```bash
# Replace all example values with verified installed packages/paths.
sdkmanager 'platform-tools' 'emulator' 'platforms;android-35' \
  'system-images;android-35;google_apis;x86_64'
avdmanager create avd -n omp_test_api35 \
  -k 'system-images;android-35;google_apis;x86_64'
```

Never assume API 35/x86_64 is compatible with the host or app; on ARM Macs use a compatible ARM image, and check host virtualization support first. Be mindful of disk/network cost and licensing. **Do not use `-wipe-data` without explicit permission.**

## 3. Boot and verify readiness

Start an AVD *only when it is not already running*. Example:

```bash
emulator -avd "$AVD_NAME" -no-snapshot-load > /tmp/omp-emulator.log 2>&1 &
# Take care to keep the process alive under your shell/session manager.
```

For headless sessions, `-no-window` may be used if supported, but visual review is easier with a window. If graphics acceleration causes problems, consult the installed emulator's `-help` and official documentation before switching rendering modes.

Wait with a **bounded timeout** and confirm all of the following:

```bash
adb -s "$SERIAL" wait-for-device
adb -s "$SERIAL" shell getprop sys.boot_completed  # must return 1
adb -s "$SERIAL" shell pm list packages | head
```

`wait-for-device` alone does not prove Android finished booting. If multiple emulators exist, do not infer the serial from `adb devices` without checking. Use the optional `scripts/wait-for-boot.sh` helper for a bounded boot check. If boot fails, inspect emulator logs, ADB state, hypervisor availability, disk/RAM pressure, and SDK compatibility; do not blindly recreate or wipe devices.

## 4. Build and install the app

Determine real module/build variant/application ID. For a standard Android Gradle module called `app` (adjust as necessary):

```bash
./gradlew :app:assembleDebug
./gradlew :app:testDebugUnitTest
# Find the APK actually produced for the selected variant, then:
adb -s "$SERIAL" install -r /absolute/path/to/app-debug.apk
```

If the project has flavors, use its matching tasks. Inspect Gradle test output and exit codes. Do not let automatic package installers or app launches target the wrong device. Do not bypass signing/permission errors by weakening security settings.

You can launch the installed test app using its verified package ID:

```bash
adb -s "$SERIAL" shell monkey -p "$APP_ID" \
  -c android.intent.category.LAUNCHER 1
```

`monkey` in this single-event form is only a basic launch check; it is not proof of user-visible feature correctness.

## 5. Verify real UI behavior

For Jetpack Compose, prefer **Compose UI tests** (`createAndroidComposeRule`, semantics selectors, `performClick`, `performTextInput`, `assertIsDisplayed`, state assertions). For View-based apps, use Espresso; for system UI and cross-app workflows, use UI Automator. Read the relevant current official Android test docs when test APIs or library versions are uncertain.

A meaningful acceptance test must perform a complete user action and assert the actual outcome. Examples:

- Navigate to a screen, enter data, save, and assert the new item appears.
- Restart the activity/process and assert persistence, where required.
- Exercise validation/error states and navigation back.
- Verify permissions or external-intent behavior only when relevant.

For a typical module (`app`, Debug variant):

```bash
./gradlew :app:connectedDebugAndroidTest
```

**Caution:** `connectedDebugAndroidTest` can run on all connected eligible devices, depending on build tooling. Ensure it cannot hit a personal phone; disconnect/disable unauthorized devices or use a preconfigured Gradle Managed Device. `ANDROID_SERIAL` controls many ADB operations but must not be assumed to restrict every Gradle test invocation.

Check test count, failures, ignored/skipped tests, and XML/HTML reports under the module's `build/outputs/androidTest-results/` or `build/reports/androidTests/` locations (paths vary by plugin version). A command that succeeds because there are no tests does not verify behavior. Do not silently ignore failed tests or alter assertions to make them pass.

## 6. Interactively operate the app (ADB taps, swipes, text, and keys)

When exploring an app manually or reproducing a user's problem, **actually interact with the emulator**, not just launch it. Use `adb shell input` for straightforward gestures, and inspect the UI before and after each meaningful interaction. Always operate on the selected emulator (`-s "$SERIAL"`); never send input to an attached personal phone.

### Observe and locate controls

```bash
# Confirm the target, display size, and orientation before using coordinates:
adb devices -l  # Confirm that $SERIAL is an emulator, not a personal device.
adb -s "$SERIAL" shell wm size
adb -s "$SERIAL" shell wm density
adb -s "$SERIAL" exec-out screencap -p > /tmp/omp-before.png

# UI hierarchy often exposes text, accessibility labels, and clickable bounds:
adb -s "$SERIAL" shell uiautomator dump /sdcard/window.xml
adb -s "$SERIAL" shell cat /sdcard/window.xml > /tmp/omp-window.xml
```

Use screenshot viewing if the active tool/model can inspect images. Otherwise use the UI hierarchy and accessibility information, and prefer UI Automator/Compose instrumentation to address controls semantically. **Do not pretend to visually inspect a screenshot if your tools cannot actually view it.** Compose semantics are not always fully visible in a `uiautomator` hierarchy dump.

### Perform interactions

The following coordinates are **examples only**: first inspect the current screen and display dimensions, then substitute measured coordinates within the desired control's bounds.

```bash
# Tap an on-screen button or input field:
adb -s "$SERIAL" shell input tap 420 880

# Long press (~900 ms):
adb -s "$SERIAL" shell input swipe 420 880 420 880 900

# Swipe up to scroll down the visible content (start near bottom):
adb -s "$SERIAL" shell input swipe 480 1500 480 450 400

# Swipe down to scroll up:
adb -s "$SERIAL" shell input swipe 480 450 480 1500 400

# Horizontal swipe, e.g. moving to the next card:
adb -s "$SERIAL" shell input swipe 850 900 180 900 350

# Enter simple ASCII after focusing the correct input control:
adb -s "$SERIAL" shell input text 'Hello%sworld'

# Common Android key events:
adb -s "$SERIAL" shell input keyevent KEYCODE_BACK
adb -s "$SERIAL" shell input keyevent KEYCODE_HOME
adb -s "$SERIAL" shell input keyevent KEYCODE_ENTER
adb -s "$SERIAL" shell input keyevent KEYCODE_DEL
```

`input text` is suitable only for simple text and can behave inconsistently with spaces, Unicode, punctuation, and shell special characters. `%s` represents a space in that command. For Cyrillic, accented text, IME-sensitive entry, passwords, or reliable text assertions, prefer Compose tests (`performTextInput`), Espresso, UI Automator `setText`, or another *verified* compatible input mechanism. Never put secrets into recorded shell commands or test logs.

Basic `adb shell input` provides simple single-pointer gestures; multi-touch (pinch/zoom) and robust element selection require dedicated UI automation such as UI Automator. Coordinate taps can break when resolution, orientation, insets, keyboard visibility, or layout changes. Prefer **semantics-based test selectors** for reproducible tests; coordinate input is best for exploration, smoke interactions, and reproducing bugs.

### Observe -> act -> verify loop

For every important workflow:

1. Capture the current screen or hierarchy and identify the intended target, not an assumed coordinate.
2. Perform one interaction.
3. Capture the resulting screen/hierarchy and inspect the actual change; check logs when needed.
4. Continue through the workflow (for example, open form -> enter input -> save -> return to list).
5. Check the final **expected outcome**, not only that the input command returned exit code 0.
6. Convert a meaningful discovered scenario into an automated Compose/Espresso/UI Automator test with assertions, whenever practical.

Example final verification after interacting:

```bash
adb -s "$SERIAL" exec-out screencap -p > /tmp/omp-after.png
adb -s "$SERIAL" shell uiautomator dump /sdcard/window-after.xml
adb -s "$SERIAL" shell cat /sdcard/window-after.xml > /tmp/omp-after.xml
```

A shell command returning success only means the input was dispatched; it **does not prove** the correct button was pressed or the feature works. If a UI hierarchy does not expose the result, use a real instrumentation assertion or an actually inspected screenshot. For persistence requirements, restart the app and verify the state again. Record expected vs. observed outcomes.

## 7. Diagnose and capture evidence

Use serial-qualified ADB commands:

```bash
adb -s "$SERIAL" logcat -d -t 400
adb -s "$SERIAL" shell dumpsys activity activities
adb -s "$SERIAL" shell uiautomator dump /sdcard/window.xml
adb -s "$SERIAL" shell cat /sdcard/window.xml
adb -s "$SERIAL" exec-out screencap -p > /tmp/omp-screen.png
```

Capture logs near the failure and narrow by process/tag instead of dumping enormous log histories. The UI hierarchy dump is supplemental and may not reveal every Compose semantics property; use Compose test semantics where suitable.

A screenshot can help visual review but does **not** establish click behavior, persistence, navigation, or absence of regression. Do not commit screenshots containing personal or sensitive information. Prefer a `.gitignore`d test evidence directory.

For failures, record the failing command, actual exit code, relevant log excerpt, test case, expected/observed behavior, and artifact paths. Use Exa/`web_search` to investigate unfamiliar SDK, Gradle, ADB, and emulator issues, prioritizing docs matching the installed versions. Re-run checks after fixes.

## 8. Resource-aware operation

This workflow is intended to run alongside a locally hosted LLM on a machine with constrained GPU VRAM. The emulator is **not** another AI agent, but it may consume substantial host RAM and graphics memory. Prefer one AVD, minimal background processes, and hardware/graphics configuration that fits the host. Stop duplicate emulators. Do not repeatedly cold-boot or re-download system images unnecessarily.

## 9. Completion contract

Before reporting a task as DONE, provide evidence for:

- [ ] Correct emulator serial selected and Android fully booted.
- [ ] Expected build variant assembled successfully.
- [ ] Meaningful tests with actual assertions executed and passed.
- [ ] Required user-visible interaction and persistence checks verified (tap/type/swipe interactions when relevant, with observed outcomes).
- [ ] Relevant failures resolved without suppressing tests.
- [ ] Test evidence/commands recorded; repo state accurately updated.
- [ ] Only verified intended changes committed; hash inspected.

If any required step cannot be performed, label it **UNVERIFIED** or **BLOCKED**, document why, preserve the work, and do not declare feature completion.

## References

- Android emulator CLI: https://developer.android.com/studio/run/emulator-commandline
- Android Compose UI testing: https://developer.android.com/develop/ui/compose/testing
- Android testing fundamentals: https://developer.android.com/training/testing/fundamentals
- Android SDK manager: https://developer.android.com/tools/sdkmanager
- Android AVD manager: https://developer.android.com/tools/avdmanager
- Android ADB: https://developer.android.com/tools/adb
- Android UI Automator: https://developer.android.com/training/testing/other-components/ui-automator
