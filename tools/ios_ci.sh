#!/usr/bin/env bash
# Runs in the iOS workflow after the simulator build: installs the app on a
# simulator, renders the widget gallery (every widget state), opens the app
# (onboarding), and opens it the way the widget's arrow does. Saves
# screenshots and logs to shots/.
set -u
BUNDLE=com.anuragk.quippets
APP=build/ios/iphonesimulator/Runner.app
mkdir -p shots

# The widget extension must be inside the app.
ls "$APP/PlugIns" > shots/plugins.txt 2>&1
[ -d "$APP/PlugIns/QuippetsWidget.appex" ] || echo "::error::QuippetsWidget.appex is missing from Runner.app/PlugIns"

# Newest iPhone Pro simulator on this runner, else any iPhone.
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devs = [d for rt, ds in json.load(sys.stdin)["devices"].items() if "iOS" in rt for d in ds]
phones = [d for d in devs if d["name"].startswith("iPhone")]
pick = [d for d in phones if d["name"].endswith(" Pro")] or phones
print(pick[-1]["udid"])')
xcrun simctl list devices available | grep "$UDID" | tee shots/device.txt
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$UDID" "$APP"

shot() { xcrun simctl io "$UDID" screenshot "shots/$1.png" >/dev/null 2>&1; echo "shot $1"; }

# Widget gallery: every state the Wide widget can be in.
for page in 1 2 3 4 5 6; do
  xcrun simctl launch "$UDID" $BUNDLE -quippetsWidgetGallery $page
  sleep 10
  shot "widget-gallery-$page"
  # Nothing left to close means the page crashed.
  xcrun simctl terminate "$UDID" $BUNDLE || CRASHED="${CRASHED:-} $page"
  sleep 1
done

# The Flutter app itself (fresh install: onboarding), with its log.
xcrun simctl launch --console-pty "$UDID" $BUNDLE > shots/app-log.txt 2>&1 &
sleep 25
shot app-start

# Opened from a widget's arrow while running (a link with the line on show).
xcrun simctl openurl "$UDID" "quippets://pet/cat?tag=fortune%20cookie&dot=%23FF6B6B&text=A%20small%20kindness%20will%20come%20back%20to%20you."
sleep 5
shot app-from-widget-warm

# (The simulator asks "Open in Quippets?" for simctl links, so these two show
# that prompt; links from a real widget open straight away.)

# And from a cold start.
xcrun simctl terminate "$UDID" $BUNDLE || true
sleep 2
xcrun simctl openurl "$UDID" "quippets://pet/dog?tag=pun&dot=%23FF8FB1&text=Opened%20from%20a%20cold%20start."
sleep 20
shot app-from-widget-cold

# The App Group the app and the widget share (what the app wrote).
GROUP=$(xcrun simctl get_app_container "$UDID" $BUNDLE groups 2>/dev/null | head -1 | awk '{print $2}')
echo "group container: $GROUP" > shots/app-group.txt
find "$GROUP" -name '*.plist' -exec plutil -p {} \; >> shots/app-group.txt 2>&1 || true
if [ -n "${CRASHED:-}" ]; then
  sleep 10 # crash reports take a moment to appear
  cp ~/Library/Logs/DiagnosticReports/Runner*.ips shots/ 2>/dev/null || true
  echo "::error::Widget gallery crashed on page(s):$CRASHED"
  exit 1
fi
exit 0
