---
name: android-device-qa
description: How to verify this app on a real Android phone over adb, screenshot every screen in light and dark, and measure scroll smoothness. Use whenever a phone is connected and a UI change needs checking for real.
---

# Real-device QA (Android, adb)

Test renders miss what only the device shows: the system bars, real blur,
frame pacing, live data. Check on the phone before calling a UI change done.

## Setup

1. `adb devices -l`. With more than one device, ask the user which to use.
2. Build a profile APK (real performance, no debug banner):
   `flutter build apk --profile`.
3. Install over the existing app, keeping the user's data:
   `adb -s <serial> install -r build/app/outputs/flutter-apk/app-profile.apk`.
   If it fails with a signature mismatch, stop and ask. Never uninstall,
   because that wipes the user's data.
4. Launch: `adb -s <serial> shell monkey -p app.tawabti -c android.intent.category.LAUNCHER 1`.

## Driving and capturing

- Screenshot: `adb -s <serial> exec-out screencap -p > <scratchpad>/name.png`,
  then read the PNG.
- Element bounds: `adb shell uiautomator dump /sdcard/ui.xml`, then
  `adb shell cat /sdcard/ui.xml`. Flutter exposes labels as `content-desc`.
  In Git Bash set `MSYS_NO_PATHCONV=1`, or `/sdcard` turns into a Windows path.
- Dump again after every scroll; stale bounds miss.
- Taps and swipes: `adb shell input tap x y`, `adb shell input swipe x1 y1 x2 y2 ms`.
- Dark mode is the app's own setting (Settings > الوضع الليلي), not the
  system's. If you change a system setting (`cmd uimode night`), restore it.

## Smoothness

Flutter draws into a SurfaceView, so `dumpsys gfxinfo` sees nothing. Use
SurfaceFlinger:

1. Find the layer: `adb shell dumpsys SurfaceFlinger --list | grep tawabti`
   (the `SurfaceView[...](BLAST)#N` one).
2. Run `dumpsys SurfaceFlinger --latency-clear '<layer>'`, fling the list a few
   times, then run `dumpsys SurfaceFlinger --latency '<layer>' > lat.txt`.
3. `python scripts/jank.py lat.txt` prints the frame count, janky frames
   (> 1.5 vsync), p50/p90/p99 and the max. It holds the last ~128 frames.

## Do not

- Do not tap anything that writes the user's real records (marking a prayer,
  resetting the tasbih, deleting) unless the user asks; widget tests cover it.
- Do not leave system settings changed.

## Known device findings (keep in mind)

- Android 10+ draws a grey contrast scrim behind a transparent navigation bar.
  `systemNavigationBarContrastEnforced: false` in `main.dart` removes it.
  Re-check the bottom edge after any change to system UI styles.
- BackdropFilter blur works on device even though test captures do not show it.
