#!/usr/bin/env bash
# Runs inside the Android emulator job: installs the debug build, renders the
# widget gallery, hosts a real widget and taps it, opens the app, and saves
# screenshots + logs to shots/.
set -u
PKG=com.anuragk.quippets
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "shot $1"; }

# Let the emulator settle, and keep system "not responding" dialogs away.
adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = "1" ]; do sleep 2; done
adb shell settings put global hide_error_dialogs 1 || true
sleep 30
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS || true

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

# How fast the widget answers: six taps 400 ms apart, first with the widget's
# process just started. Compare "tap N" with "boop received" and "frame 0 shown".
adb shell setprop log.tag.QuippetsWidget DEBUG
adb logcat -c
adb shell am start -W -n $PKG/.WidgetGalleryActivity --es mode host --ei taps 6 --ei gap 400
sleep 12
adb logcat -d -v time -s QuippetsGallery:* QuippetsWidget:* AndroidRuntime:E > shots/logcat-taps.txt
cat shots/logcat-taps.txt
adb shell am force-stop $PKG

# The Flutter app itself (fresh install: onboarding).
adb logcat -c
adb shell am start -W -n $PKG/.MainActivity
sleep 25
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS || true
shot app-start
# Pick three pets (Elf, Reindeer, Goldfish), adopt, and see step 2.
adb shell input tap 205 850; sleep 1.5
adb shell input tap 540 850; sleep 1.5
adb shell input tap 205 1500; sleep 2
shot app-picked
adb shell input tap 745 2215; sleep 6
shot app-step2
# "Maybe later", then open the app the way the widget's arrow does.
adb shell input tap 540 2214; sleep 5
shot app-pet-tip
adb shell am start -a android.intent.action.VIEW -d "'quippets://pet/reindeer?tag=fortune%20cookie&dot=%23FF6B6B&text=A%20small%20kindness%20will%20come%20back%20to%20you%20this%20week.'" $PKG
sleep 5
shot app-from-widget
adb shell input tap 540 900; sleep 2
shot app-pet

# Settings > Add a widget: pick a pet, let the launcher place it, then boop in
# the app and go home: the widget should say what the pet said last.
tap_text() { # taps the first thing on screen whose text or description contains $1
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml
  local xy
  xy=$(python3 - "$1" <<'PY'
import re, sys
import xml.etree.ElementTree as E
want = sys.argv[1].lower()
try:
    hits = [n for n in E.parse('/tmp/ui.xml').iter('node') if want in (n.get('text', '') + '|' + n.get('content-desc', '')).lower()]
    # Flutter may merge labels: the smallest match is the thing itself.
    b = min(([int(v) for v in re.findall(r'-?[0-9]+', n.get('bounds'))] for n in hits), key=lambda b: (b[2] - b[0]) * (b[3] - b[1]))
    print((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
except Exception:
    pass
PY
)
  echo "tap '$1' at ${xy:-nowhere}"
  [ -n "$xy" ] && adb shell input tap $xy
}
adb shell input tap 563 2056; sleep 2   # Skip the tips
adb shell input tap 888 2258; sleep 2   # Settings
tap_text 'Add a widget'; sleep 3
tap_text 'Goldfish'; sleep 2
shot add-1-whose
tap_text 'Add Goldfish'; sleep 5
shot add-2-launcher-asks
tap_text 'Add to home screen' ; sleep 5
adb shell input keyevent KEYCODE_HOME; sleep 4
shot add-3-home
adb shell am start -a android.intent.action.VIEW -d "'quippets://pet/fish'" $PKG
sleep 5
adb shell input tap 540 1300; sleep 2
adb shell input tap 540 1300; sleep 1
shot said-1-app
adb shell input keyevent KEYCODE_HOME; sleep 4
shot said-2-home

# Film the tabs: tap Settings, tap Elf, then drag along the pill to All pets.
# (CI turns animations off; the app reads that as reduce motion.)
for a in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $a 1; done
adb shell am force-stop $PKG
adb shell am start -W -n $PKG/.MainActivity; sleep 4
adb shell screenrecord --time-limit 14 --bit-rate 12000000 /sdcard/tabs.mp4 &
sleep 3
adb shell input tap 888 2258; sleep 2
adb shell input tap 192 2258; sleep 2
adb shell input swipe 192 2258 716 2258 900; sleep 3
wait
adb pull /sdcard/tabs.mp4 shots/tabs.mp4
adb shell am start -a android.intent.action.VIEW -d "'quippets://customise/7'" $PKG
sleep 4
shot app-customise
adb logcat -d -s flutter:* AndroidRuntime:E > shots/logcat-app.txt
exit 0
