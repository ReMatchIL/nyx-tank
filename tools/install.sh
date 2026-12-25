#!/bin/bash
# Builds the app on this Mac, signs it with your own Apple Developer team and puts it on the iPhone paired with this Mac,
# over a cable or the same Wi-Fi. Run it again for every update.
#   tools/install.sh            build, sign, install
#   tools/install.sh --check    only say what's missing
# Your own tank.json and turn.json go into private/, which git ignores. They only get into the app on your phone.
# If it can't tell which team or phone to use, name them: TEAM=XXXXXXXXXX DEVICE=udid tools/install.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
missing=0
lacks() { echo "✗ $1"; missing=1; }
count() { printf '%s' "$1" | grep -c . || true; }

# The paid teams that Xcode knows. A free one can't sign widget push, and it could hold on to the app's id.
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
    if h.get("deviceType") == "iPhone" and h.get("reality") != "virtual" and c.get("pairingState") == "paired" and c.get("tunnelState") != "unavailable": print(h["udid"])' "$list"
}

[ "$(uname)" = Darwin ] || { echo "This has to run on a Mac."; exit 1; }
xcodebuild -version 2> /dev/null || lacks "Xcode is missing or was never opened."
command -v xcodegen > /dev/null || lacks "XcodeGen is missing: brew install xcodegen"
TEAM=${TEAM:-$(teams paid)} DEVICE=${DEVICE:-$(phones)}
case $(count "$TEAM") in
  0) lacks "Xcode knows no paid team yet. Is the membership approved, and is the account in Xcode > Settings > Apple Accounts?" ;;
  1) if teams free | grep -qx "$TEAM"; then lacks "$TEAM is a free team. It can't sign widget push, and it could hold on to the app's id."; fi ;;
  *) lacks "More than one paid team, so say which one with TEAM=: $(echo $TEAM)" ;;
esac
[ "$(count "$DEVICE")" = 1 ] || lacks "Expected one iPhone, found: $(echo ${DEVICE:-none}). Unlock it on the same Wi-Fi or plug it in, or say which one with DEVICE=."
[ -f private/tank.json ] || echo "· No private/tank.json, so the fish will be made up."
[ -f private/turn.json ] || echo "· No private/turn.json, so the projects in Whose Turn will be made up."
[ $missing = 0 ] || exit 1
echo "✓ Ready: team $TEAM, iPhone $DEVICE"
[ "${1:-}" != --check ] || exit 0

# In a copy, so that nothing private ends up in the repo.
mkdir -p build-mac/src
rsync -a --delete --exclude .git --exclude 'build*' --exclude out --exclude private --exclude '*.xcodeproj' ./ build-mac/src/
[ ! -f private/tank.json ] || cp private/tank.json build-mac/src/Shared/tank.json
[ ! -f private/turn.json ] || cp private/turn.json build-mac/src/Turn/turn.json
cd build-mac/src
xcodegen generate --quiet
xcodebuild -project NyxTank.xcodeproj -scheme NyxTank -configuration Release -destination "id=$DEVICE" -derivedDataPath ../build \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$TEAM" build -quiet
app=../build/Build/Products/Release-iphoneos/NyxTank.app
codesign -d --entitlements - --xml "$app/PlugIns/WhoseTurn.appex" 2> /dev/null | grep -q aps-environment || { echo "The signature came without widget push, so I didn't install it."; exit 1; }
xcrun devicectl device install app --device "$DEVICE" "$app"
echo "✓ Installed."
