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
[ -n "$TYPE" ] || { echo "::error::No iPhone Duo simulator here"; exit 1; }
# Some iOS versions refuse the Duo ("Incompatible device"), so try the newest
# first and keep the one that takes it.
UDID=
for RT in $(xcrun simctl list runtimes | grep "^iOS" | sed -E 's/.*(com\.apple\.CoreSimulator\.SimRuntime\.[A-Za-z0-9-]+).*/\1/' | sort -rV); do
  if UDID=$(xcrun simctl create duo "$TYPE" "$RT"); then echo "Duo runs $RT" | tee -a shots/devices.txt; break; fi
  UDID=
done
[ -n "$UDID" ] || { echo "::error::No iOS version here takes the iPhone Duo"; exit 1; }
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
{ xcrun simctl help; xcrun simctl help io; xcrun simctl help ui; xcrun simctl io "$UDID" enumerate; xcrun simctl help | grep -i "fold\|hinge\|pose"; } > shots/simctl.txt 2>&1
xcrun simctl install "$UDID" "$APP"

# The Duo has two screens, so every picture says which: the cover (closed) and
# the inner one (open), told apart by their size.
xcrun simctl io "$UDID" enumerate | python3 -c '
import re, sys
found = re.findall(r"Screen ID: (\d+).*?Screen Type: (\w+).*?Pixel Size: \{(\d+), (\d+)\}", sys.stdin.read(), re.S)
own = sorted((int(w) * int(h), n) for n, kind, w, h in found if kind == "Integrated")
for name, (_, n) in zip(["closed", "open"], own): print(name, n)' | tee shots/screens.txt
[ "$(wc -l < shots/screens.txt)" -ge 2 ] || echo "::warning::Expected two screens"

shot() {
  while read -r screen n; do
    xcrun simctl io "$UDID" screenshot --display="$n" "shots/$1-$screen.png" 2>>shots/shot-errors.txt || echo "no picture of $1 $screen"
  done < shots/screens.txt
  echo "shot $1"
}
shot home

# The app says in its temporary folder when a page is ready (a file each), and waits for
# <page>.done before moving on.
tour() {
  local NEWS quiet=0 f name
  NEWS="$(xcrun simctl get_app_container "$UDID" $BUNDLE data)/tmp"
  mkdir -p "$NEWS"; rm -f "$NEWS"/[0-9]*-*.txt "$NEWS"/*.done
  xcrun simctl launch --terminate-running-process --console-pty "$UDID" $BUNDLE > "shots/log-$1.txt" 2>&1 &
  local app=$!
  # Slow Macs can take minutes to open the app; after 5 quiet ones, give up.
  while [ $quiet -lt 300 ]; do
    f=$(ls "$NEWS" 2>/dev/null | grep '^[0-9]*-.*\.txt$' | head -1)
    if [ -z "$f" ]; then
      sleep 1; quiet=$((quiet + 1))
      # Nothing for a while: see what it's up to.
      [ $((quiet % 75)) -eq 0 ] && shot "$1-waiting-$quiet"
      continue
    fi
    quiet=0
    name=$(echo "$f" | sed -E 's/^[0-9]+-(.*)\.txt$/\1/')
    echo "$1 $name: $(cat "$NEWS/$f")" | tee -a shots/tour.txt
    rm "$NEWS/$f"
    [ "$name" = DONE ] && break
    [ "$name" = STARTED ] && continue
    case "$name" in MISSING*) echo "::warning::$1: $name"; continue ;; esac
    sleep 2
    shot "$1-$name"
    touch "$NEWS/$name.done"
  done
  xcrun simctl spawn "$UDID" log show --last 20m --style compact --predicate 'process == "Runner"' 2>&1 | grep -i "flutter\|error\|exception\|fault\|crash" | tail -300 > "shots/applog-$1.txt"
  xcrun simctl io "$UDID" enumerate | grep -A12 "Screen ID" > "shots/screens-after-$1.txt"
  kill $app 2>/dev/null
}
tour first

# Opened up: simctl has no fold command, but turning the cover screen off and
# the inner one on may move the app there.
if grep -q "first DONE" shots/tour.txt; then
  C=$(awk '$1=="closed"{print $2}' shots/screens.txt); O=$(awk '$1=="open"{print $2}' shots/screens.txt)
  { xcrun simctl io "$UDID" screenConfig --display="$C" power off; xcrun simctl io "$UDID" screenConfig --display="$O" power on; } 2>&1 | tee shots/unfold.txt
  sleep 5
  shot unfolded
  tour second
fi

# No pictures of the app means the test showed nothing.
ls shots/first-pet-*.png >/dev/null 2>&1 || { echo "::error::The app never got as far as its first page"; exit 1; }
grep -q "first DONE" shots/tour.txt || { echo "::error::The app stopped before the last page"; exit 1; }
