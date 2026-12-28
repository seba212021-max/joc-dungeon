#!/bin/bash
# Pornește aplicațiile în simulator și salvează capturi. Utilizare: ci-screenshots.sh <DerivedData> <folder capturi>
set -euo pipefail
DD="$1"; OUT="$2"; mkdir -p "$OUT"
PHONE_NAME="${PHONE_NAME:-iPhone 17 Pro}"; WATCH_NAME="${WATCH_NAME:-Apple Watch Series 11 (46mm)}"
udid() { xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']; n=sys.argv[1]; r=[(k,x['udid']) for k in d for x in d[k] if x['name']==n]
r.sort(); print(r[-1][1])" "$1"; }
P=$(udid "$PHONE_NAME"); W=$(udid "$WATCH_NAME")
xcrun simctl boot "$P" & xcrun simctl boot "$W" & wait
xcrun simctl bootstatus "$P" -b >/dev/null & xcrun simctl bootstatus "$W" -b >/dev/null & wait
xcrun simctl install "$P" "$DD/Build/Products/Release-iphonesimulator/Vatra.app"
xcrun simctl install "$W" "$DD/Build/Products/Release-watchsimulator/VatraWatch.app"
xcrun simctl launch "$P" ro.vatra.joc; xcrun simctl launch "$W" ro.vatra.joc.watchkitapp
sleep 15
xcrun simctl io "$P" screenshot "$OUT/iphone.png"; xcrun simctl io "$W" screenshot "$OUT/ceas.png"
