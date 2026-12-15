#!/bin/bash
set -euo pipefail
out=$(mktemp -d)
xcodebuild -project Luma.xcodeproj -scheme Luma -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$out" CODE_SIGNING_ALLOWED=NO build
xcrun simctl list devices available -j > "$out/devices.json"
for kind in iPhone iPad; do
  device=$(python3 - "$kind" "$out/devices.json" <<'PY'
import json,sys
data=json.load(open(sys.argv[2]))["devices"]
print(next(d['udid'] for runtime in reversed(list(data)) if 'iOS-' in runtime and not runtime.endswith('beta') for d in data[runtime] if d['name'].startswith(sys.argv[1])))
PY
)
  xcrun simctl bootstatus "$device" -b
  xcrun simctl install "$device" "$out/Build/Products/Debug-iphonesimulator/Luma.app"
  xcrun simctl launch "$device" hr.filipkos4.luma
  sleep 12
  xcrun simctl io "$device" screenshot "$kind.png"
  xcrun simctl shutdown "$device"
done
