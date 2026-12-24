#!/usr/bin/env bash
# Runs the self-driving build (tools/duo/main.dart) on an iPhone Duo
# simulator and saves a picture of every page to shots/.
set -u
BUNDLE=com.anuragk.quippets
APP=build/ios/iphonesimulator/Runner.app
mkdir -p shots
xcrun simctl list devicetypes | grep -i "iphone" | tail -12 | tee shots/devices.txt
xcrun simctl list runtimes | tee -a shots/devices.txt
TYPE=$(xcrun simctl list devicetypes | grep -i "iPhone Duo" | sed -E 's/.*\((com\.[^)]*)\).*/\1/' | tail -1)
<<<<<<< HEAD
RT=$(xcrun simctl list runtimes | grep -i "iOS 27" | sed -E 's/.*(com\.apple\.CoreSimulator\.SimRuntime\.[A-Za-z0-9-]+).*/\1/' | tail -1)
[ -n "$TYPE" ] || { echo "::error::No iPhone Duo simulator here"; exit 1; }
UDID=$(xcrun simctl create duo "$TYPE" $RT) || exit 1
=======
[ -n "$TYPE" ] || { echo "::error::No iPhone Duo simulator here"; exit 1; }
# Some iOS versions refuse the Duo ("Incompatible device"), so try the newest
# first and keep the one that takes it.
UDID=
for RT in $(xcrun simctl list runtimes | grep "^iOS" | sed -E 's/.*(com\.apple\.CoreSimulator\.SimRuntime\.[A-Za-z0-9-]+).*/\1/' | sort -rV); do
  if UDID=$(xcrun simctl create duo "$TYPE" "$RT"); then echo "Duo runs $RT" | tee -a shots/devices.txt; break; fi
  UDID=
done
[ -n "$UDID" ] || { echo "::error::No iOS version here takes the iPhone Duo"; exit 1; }
>>>>>>> origin/main
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
{ xcrun simctl help; xcrun simctl help io; xcrun simctl help ui; xcrun simctl io "$UDID" enumerate; xcrun simctl help | grep -i "fold\|hinge\|pose"; } > shots/simctl.txt 2>&1
xcrun simctl install "$UDID" "$APP"
xcrun simctl io "$UDID" screenshot shots/home.png

tour() {
  : > "shots/log-$1.txt"
  xcrun simctl launch --terminate-running-process --console-pty "$UDID" $BUNDLE > "shots/log-$1.txt" 2>&1 &
  local seen=0
  for _ in $(seq 1 200); do
    sleep 1
    local all; all=$(grep -c "DUO-SHOT" "shots/log-$1.txt")
    if [ "$all" -gt "$seen" ]; then
      seen=$((seen + 1))
      local name; name=$(grep "DUO-SHOT" "shots/log-$1.txt" | sed -n "${seen}p" | sed 's/.*DUO-SHOT //' | tr -d '\r')
      sleep 1
      xcrun simctl io "$UDID" screenshot "shots/$1-$name.png" >/dev/null 2>&1; echo "shot $1-$name"
    fi
    grep -q "DUO-DONE" "shots/log-$1.txt" && break
  done
}
tour first
exit 0
