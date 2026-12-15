#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out=$(mktemp -d)
swiftc Luma/Services.swift Tests/main.swift -o "$out/check"
"$out/check"
xcodegen generate
xcodebuild -project Luma.xcodeproj -scheme Luma -configuration Release -destination 'generic/platform=iOS' -clonedSourcePackagesDirPath "$PWD/.packages" -derivedDataPath "$out" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
codesign -dv "$out/Build/Products/Release-iphoneos/Luma.app" 2> "$out/signature.txt" && exit 1 || grep -q "not signed" "$out/signature.txt"
mkdir "$out/Payload"
ditto "$out/Build/Products/Release-iphoneos/Luma.app" "$out/Payload/Luma.app"
test -x "$out/Payload/Luma.app/Luma"
(cd "$out" && zip -qry Luma.ipa Payload)
mv "$out/Luma.ipa" Luma.ipa
unzip -tq Luma.ipa
unzip -Z1 Luma.ipa | grep 'Frameworks/MobileVLCKit.framework/MobileVLCKit$'
