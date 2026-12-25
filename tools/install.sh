#!/bin/bash
# Builds the app on this Mac, signs it with your own Apple Developer team and puts it on the iPhone paired with this Mac,
# over a cable or the same Wi-Fi. Run it again for every update.
#   tools/install.sh            build, sign, install
#   tools/install.sh --test     the same with a free team: a separate app, "Tank test", with its own ids and without widget push.
#                               It stops opening after 7 days; run this again to renew it.
#   add --check                 only say what's missing
# Your own tank.json and turn.json go into private/, which git ignores. They only get into the app on your phone.
# If it can't tell which team or phone to use, name them: TEAM=XXXXXXXXXX DEVICE=udid tools/install.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
kind=paid check=
for arg; do
  case $arg in
    --test) kind=free ;;
    --check) check=1 ;;
    *) echo "I don't know $arg."; exit 1 ;;
  esac
done
missing=0
lacks() { echo "✗ $1"; missing=1; }
count() { printf '%s' "$1" | grep -c . || true; }

# The paid or free teams that Xcode knows. A free one can't sign widget push, and it could hold on to the app's id,
# so it only ever signs the test app.
teams() {
  defaults export com.apple.dt.Xcode - 2> /dev/null | /usr/bin/python3 -c '
import plistlib, sys
teams = [t for ts in plistlib.loads(sys.stdin.buffer.read()).get("IDEProvisioningTeamByIdentifier", {}).values() for t in ts]
print("\n".join(sorted({t["teamID"] for t in teams if bool(t.get("isFreeProvisioningTeam")) == (sys.argv[1] == "free")})))' "$1" 2> /dev/null || true
}

# The paired iPhones that can be reached now.
phones() {
  local list; list=$(mktemp)
  xcrun devicectl list devices --json-output "$list" > /dev/null 2>&1 || return 0
  /usr/bin/python3 -c '
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    h, c = d.get("hardwareProperties", {}), d.get("connectionProperties", {})
    if h.get("deviceType") == "iPhone" and h.get("reality") == "physical" and c.get("pairingState") == "paired" and c.get("tunnelState") != "unavailable": print(h["udid"])' "$list"
}

[ "$(uname)" = Darwin ] || { echo "This has to run on a Mac."; exit 1; }
xcodebuild -version 2> /dev/null || lacks "Xcode is missing or was never opened."
command -v xcodegen > /dev/null || lacks "XcodeGen is missing: brew install xcodegen"
TEAM=${TEAM:-$(teams $kind)} DEVICE=${DEVICE:-$(phones)}
case $(count "$TEAM") in
  0) if [ $kind = free ]; then lacks "Xcode knows no free team. Is your Apple Account in Xcode > Settings > Apple Accounts?"
     else lacks "Xcode knows no paid team yet. Is the membership approved, and is the account in Xcode > Settings > Apple Accounts?"; fi ;;
  1) teams $kind | grep -qx "$TEAM" || lacks "Xcode doesn't know $TEAM as a $kind team." ;;
  *) lacks "More than one $kind team, so say which one with TEAM=: $(echo $TEAM)" ;;
esac
[ "$(count "$DEVICE")" = 1 ] || lacks "Expected one iPhone, found: $(echo ${DEVICE:-none}). Unlock it on the same Wi-Fi or plug it in, or say which one with DEVICE=."
[ -f private/tank.json ] || echo "· No private/tank.json, so the fish will be made up."
[ -f private/turn.json ] || echo "· No private/turn.json, so the projects in Whose Turn will be made up."
[ $missing = 0 ] || exit 1
echo "✓ Ready: $kind team $TEAM, iPhone $DEVICE"
[ -z "$check" ] || exit 0

# In a copy, so that nothing private ends up in the repo.
mkdir -p build-mac/src
rsync -a --delete --exclude .git --exclude 'build*' --exclude out --exclude private --exclude '*.xcodeproj' ./ build-mac/src/
[ ! -f private/tank.json ] || cp private/tank.json build-mac/src/Shared/tank.json
[ ! -f private/turn.json ] || cp private/turn.json build-mac/src/Turn/turn.json
cd build-mac/src
if [ $kind = free ]; then
  sed -e '/^    entitlements:$/,/^      properties:/d' -e 's/com\.yhirsh\.nyxtank/&.test/' \
    -e 's/CFBundleDisplayName: Nyx Tank/CFBundleDisplayName: Tank test/' ../../project.yml > project.yml
  # Never sign the real ids with a free team.
  if grep -q aps-environment project.yml || grep PRODUCT_BUNDLE_IDENTIFIER project.yml | grep -qv 'nyxtank\.test'; then
    echo "The test app didn't get its own ids, so I stopped."; exit 1
  fi
fi
xcodegen generate --quiet
xcodebuild -project NyxTank.xcodeproj -scheme NyxTank -configuration Release -destination "id=$DEVICE" -derivedDataPath ../$kind \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$TEAM" build -quiet
app=../$kind/Build/Products/Release-iphoneos/NyxTank.app
[ $kind = free ] || codesign -d --entitlements - --xml "$app/PlugIns/WhoseTurn.appex" 2> /dev/null | grep -q aps-environment || { echo "The signature came without widget push, so I didn't install it."; exit 1; }
xcrun devicectl device install app --device "$DEVICE" "$app"
echo "✓ Installed."
[ $kind = paid ] || echo "· It opens until $(date -v+7d '+%b %d, %H:%M') at most. The first time, trust it on the iPhone: Settings > General > VPN & Device Management."
