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

# The fish follow a pretend server at this Mac's own address, like the real one at home.
cp Shared/tank.json /tmp/tank.json
here=$(ipconfig getifaddr en0 || echo 127.0.0.1)
python3 tools/pretend.py /tmp/tank.json 8765 > out/pretend.log 2>&1 & server=$!
python3 - "$here" <<'PY'
import json, sys
t = json.load(open('/tmp/tank.json')); t['feed'] = f'http://{sys.argv[1]}:8765/tank.json'
json.dump(t, open('Shared/tank.json', 'w'))
PY
# test4Real is about real projects: from the real server, with made-up content.
if [ "${ONLY:-}" = test4Real ]; then
  mkdir -p /tmp/turn
  TURN_KEY='only for this check, nothing secret' PORT=8766 FOLDER=/tmp/turn node server/turn/turn.mjs > out/turn.log 2>&1 & turn=$!
  echo "{\"feed\":\"http://$here:8766/turn.json\",\"key\":\"only for this check, nothing secret\"}" > Turn/turn.json
fi

xcodebuild build-for-testing -project NyxTank.xcodeproj -scheme NyxTank -destination "id=$phone" -derivedDataPath build-sim \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES SWIFT_OPTIMIZATION_LEVEL=-O "$@" > out/test-build.log 2>&1 \
  || { grep -E "error:" out/test-build.log | sort -u | head -40; tail -20 out/test-build.log; kill $server; exit 1; }
xcrun simctl boot "$phone"
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl spawn "$phone" log stream --style compact --level default \
  --predicate 'subsystem == "com.yhirsh.nyxtank" OR subsystem == "com.clockhandkit" OR (process == "chronod" AND eventMessage CONTAINS[c] "nyxtank")' > out/phone.log 2>&1 & log=$!
# How much memory the widget takes. iOS stops a widget at 30 MB, the simulator doesn't.
(while sleep 1; do for p in $(pgrep -f '(NyxTankWidget|WhoseTurn).appex/'); do footprint "$p" 2> /dev/null | grep -m1 -E 'Footprint:' | sed "s/^/$(date +%T) $(basename "$(ps -o comm= -p "$p")") /"; done; done) > out/memory.log 2>&1 & memory=$!
xcrun simctl io "$phone" recordVideo --codec=h264 --force out/film.mov > /dev/null 2>&1 & film=$!
xcodebuild test-without-building -project NyxTank.xcodeproj -scheme NyxTank -destination "id=$phone" -derivedDataPath build-sim \
  ${ONLY:+"-only-testing:Checks/Checks/$ONLY"} -resultBundlePath Checks.xcresult > out/test.log 2>&1
grep -E "Test Case .*(passed|failed)|error:" out/test.log | sort -u | head -30
kill -INT $film; wait $film
kill $log $server $memory ${turn:-}
cp /tmp/tank.json Shared/tank.json
[ -z "${turn:-}" ] || echo '{ "feed": null, "key": null }' > Turn/turn.json
grep -hE "drawn in|no answer" out/phone.log | head -20
grep -oE 'Footprint: [0-9.]+ [KMG]B' out/memory.log | sort -t: -k2 -V | uniq -c | tail -5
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
