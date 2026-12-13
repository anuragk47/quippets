#!/usr/bin/env bash
# Runs inside the Android emulator job: installs the debug build, renders the
# widget gallery, hosts a real widget and taps it, opens the app, and saves
# screenshots + logs to shots/.
set -u
PKG=com.anuragk.quippets
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "shot $1"; }

adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell appwidget grantbind --package $PKG --user 0 || true
adb shell settings put system screen_off_timeout 1800000 || true
adb shell input keyevent KEYCODE_WAKEUP || true
adb shell wm dismiss-keyguard || true

for mode in day night states; do
  adb shell am start -W -n $PKG/.WidgetGalleryActivity --es mode $mode
  sleep 6
  shot "widget-$mode"
  adb shell am force-stop $PKG
done

adb logcat -c
adb shell am start -W -n $PKG/.WidgetGalleryActivity --es mode host --ei taps 4
sleep 2;   shot host-0-before
sleep 1.2; shot host-1-first-tap
sleep 1.2; shot host-2-second-tap
sleep 1.2; shot host-3-third-tap
sleep 1.5; shot host-4-fourth-tap
adb logcat -d -s QuippetsGallery:* AndroidRuntime:E ActivityManager:W > shots/logcat-host.txt
adb shell am force-stop $PKG

# The Flutter app itself (fresh install: onboarding).
adb logcat -c
adb shell am start -W -n $PKG/.MainActivity
sleep 25
shot app-start
adb logcat -d -s flutter:* AndroidRuntime:E > shots/logcat-app.txt
exit 0
