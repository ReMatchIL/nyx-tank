#!/bin/bash
# Builds the unsigned app into out/NyxTank.ipa. Extra arguments go to xcodebuild.
set -uo pipefail
mkdir -p out
if ! xcodebuild -project NyxTank.xcodeproj -scheme NyxTank -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" "$@" build > out/build.log 2>&1; then
  grep -E "error:" out/build.log | sort -u | head -40 | sed -E 's/^/::error::/'
  tail -25 out/build.log
  exit 1
fi
grep -E "warning:" out/build.log | sort -u | head -20
rm -rf Payload && mkdir Payload && cp -R build/Build/Products/Release-iphoneos/NyxTank.app Payload/ && zip -qry out/NyxTank.ipa Payload
ls -lh out/NyxTank.ipa
test -f Payload/NyxTank.app/PlugIns/NyxTankWidget.appex/tank.json
