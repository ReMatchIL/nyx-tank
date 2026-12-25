#!/bin/bash
# Opens the app on a simulated iPhone, puts the widgets on its Home Screen and leaves pictures and a film in out/.
# usage: check.sh <runtime, like iOS-27-2> <phone> [arguments for xcodebuild]
set -uo pipefail
runtime=$1 name=$2; shift 2
mkdir -p out
phone=$(xcrun simctl list devices available -j | python3 -c "
import json, sys
for r, devices in json.load(sys.stdin)['devices'].items():
    if r.endswith('$runtime'):
        for d in devices:
            if d['name'] == '$name': print(d['udid'])" | head -1)
echo "$name on $runtime: $phone"
[ -n "$phone" ] || { xcrun simctl list devices available; exit 1; }
xcrun simctl boot "$phone"
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl io "$phone" recordVideo --codec=h264 --force out/film.mov > /dev/null 2>&1 & film=$!
xcodebuild test -project NyxTank.xcodeproj -scheme NyxTank -destination "id=$phone" -derivedDataPath build-sim \
  -resultBundlePath Checks.xcresult CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES "$@" > out/test.log 2>&1
grep -E "Test Case .*(passed|failed)|error:" out/test.log | sort -u | head -30
kill -INT $film; wait $film
xcrun xcresulttool export attachments --path Checks.xcresult --output-path shots
python3 - <<'PY'
import json, os, shutil
os.makedirs('out/shots', exist_ok=True)
for test in json.load(open('shots/manifest.json')):
    for a in test['attachments']:
        stem, ext = os.path.splitext(a.get('suggestedHumanReadableName', a['exportedFileName']))
        shutil.copy('shots/' + a['exportedFileName'], 'out/shots/' + stem.split('_')[0] + ext)
PY
(cd out && zip -qr shots.zip shots && rm -r shots)
ls -lh out
