#!/bin/zsh
# Takes the App Store screenshots on iOS simulators (on a Mac):
#   tool/app_store_screenshots.sh <out dir> [<simulator name>...]
# Default simulators give the sizes App Store Connect asks for:
# iPhone 6.3" (1206x2622, the size App Store Connect asks for under
# "iPhone with Dynamic Island") and iPad 13" (2064x2752).
set -euo pipefail
out=${1:?out dir}; shift
devices=("${@:-iPhone 17 Pro}")
(( $# )) || devices=("iPhone 17 Pro" "iPad Pro 13-inch (M5)")
cd "$(dirname "$0")/.."
for name in "${devices[@]}"; do
  udid=$(xcrun simctl list devices available | grep -F "    $name (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
  [[ -n $udid ]] || { echo "no simulator named $name"; exit 1; }
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl ui "$udid" appearance light
  xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
  dir="$out/$(echo "$name" | tr -cs 'A-Za-z0-9' '_' | sed 's/_$//')"
  sync=$(mktemp -d); mkdir -p "$dir"
  flutter test integration_test/app_store_screenshots_test.dart -d "$udid" --dart-define=SHOT_DIR="$sync" &
  pid=$!
  while kill -0 $pid 2>/dev/null; do
    for req in "$sync"/req-*(N); do
      shot=${req##*/req-}
      xcrun simctl io "$udid" screenshot --type=png "$dir/$shot.png" >/dev/null 2>&1
      echo "$name: $shot"
      rm "$req"; touch "$sync/ack-$shot"
    done
    sleep 0.3
  done
  wait $pid
  xcrun simctl status_bar "$udid" clear
  xcrun simctl shutdown "$udid"
done
