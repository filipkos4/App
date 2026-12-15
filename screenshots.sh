#!/bin/bash
set -euo pipefail
out=$(mktemp -d)
xcrun simctl list devices available -j > "$out/devices.json"
function find_device {
  python3 - "$1" "$out/devices.json" <<'PY'
import json,sys
data=json.load(open(sys.argv[2]))["devices"]
print(next(d['udid'] for runtime in sorted(data,key=lambda r: 'iOS-18-5' not in r) if 'iOS-' in runtime for d in data[runtime] if d['name'].startswith(sys.argv[1])))
PY
}
phone=$(find_device iPhone)
tablet=$(find_device iPad)
xcrun simctl boot "$phone"
xcodebuild -project Luma.xcodeproj -scheme Luma -configuration Debug -destination "id=$phone" -clonedSourcePackagesDirPath "$PWD/.packages" -derivedDataPath "$out" ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO build
app="$out/Build/Products/Debug-iphonesimulator/Luma.app"
cp Tests/sample.mkv "$app/"
for kind in iPhone iPad; do
  device="$phone"
  if [[ "$kind" == iPad ]]; then device="$tablet"; xcrun simctl boot "$device"; fi
  xcrun simctl bootstatus "$device" -b
  xcrun simctl install "$device" "$app"
  xcrun simctl launch "$device" hr.filipkos4.luma
  sleep 15
  xcrun simctl io "$device" screenshot "$kind.png"
  if [[ -f deliver.sh ]]; then bash deliver.sh "$kind.png" || echo "::warning::Capture transfer failed"; fi
  if [[ "$kind" == iPhone ]]; then
    xcrun simctl terminate "$device" hr.filipkos4.luma
    xcrun simctl launch "$device" hr.filipkos4.luma --catalog-test
    sleep 10
    xcrun simctl io "$device" screenshot Catalogs.png
    if [[ -f deliver.sh ]]; then bash deliver.sh Catalogs.png; fi
    xcrun simctl terminate "$device" hr.filipkos4.luma
    xcrun simctl launch "$device" hr.filipkos4.luma --test-mkv
    dir=$(xcrun simctl get_app_container "$device" hr.filipkos4.luma data)
    for i in {1..75}; do
      if [[ -s "$dir/tmp/VLC-ready" ]]; then touch "$out/decoded"; break; fi
      sleep 1
    done
    xcrun simctl io "$device" screenshot Player.png
    if [[ -f deliver.sh ]]; then bash deliver.sh Player.png || echo "::warning::Player capture transfer failed"; fi
  fi
  xcrun simctl shutdown "$device"
done
test -f "$out/decoded" || { echo "::error::VLC MKV test did not report video dimensions and advancing time"; exit 1; }
