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

phone() {
  local id=ro.vatra.joc
  xcrun simctl install "$P" "$DD/Build/Products/Release-iphonesimulator/Vatra.app"
  xcrun simctl launch "$P" $id -demo titlu >/dev/null; sleep 12
  # nume captură : scenă : zonă
  for s in 01-tabara:tabara:galerii 02-lupta:lupta:galerii 03-boss:boss:forja 04-inventar:inventar:galerii 05-harta:harta:galerii 06-fierar:fierar:galerii 07-negustor:negustor:galerii \
           08-lupta-cisterne:lupta:cisterne 09-lupta-ocna:lupta:ocna 10-lupta-forja:lupta:forja 11-lupta-bolta:lupta:bolta 12-boss-bolta:boss:bolta 13-titlu:titlu:galerii 14-setari:setari:galerii 15-pauza:pauza:galerii 16-rezultat:rezultat:galerii; do
    IFS=: read -r n d z <<<"$s"
    xcrun simctl launch --terminate-running-process "$P" $id -demo "$d" -zona "$z" >/dev/null; sleep 4
    xcrun simctl io "$P" screenshot "$OUT/iphone-$n.png" >/dev/null 2>&1
  done
  # pornire reală, fără regie: tutorialul trebuie să ruleze singur, fără să se închidă
  xcrun simctl launch --terminate-running-process "$P" $id -auto tutorial >/dev/null; sleep 9
  xcrun simctl io "$P" screenshot "$OUT/iphone-17-tutorial.png" >/dev/null 2>&1
  xcrun simctl spawn "$P" launchctl list | grep -q "$id" && echo "iPhone: aplicația rulează" || { echo "iPhone: aplicația s-a închis"; return 1; }
}
watch() {
  local id=ro.vatra.joc.watchkitapp
  xcrun simctl install "$W" "$DD/Build/Products/Release-watchsimulator/VatraWatch.app"
  xcrun simctl launch "$W" $id -demo meniu >/dev/null; sleep 15
  for d in 1-meniu:meniu 2-arena:arena 3-echipament:echipament 4-rezultat:rezultat 5-arena-bolta:arena2; do
    xcrun simctl launch --terminate-running-process "$W" $id -demo "${d#*:}" >/dev/null; sleep 7
    xcrun simctl io "$W" screenshot "$OUT/ceas-${d%%:*}.png" >/dev/null 2>&1
  done
  xcrun simctl spawn "$W" launchctl list | grep -q "$id" && echo "Ceas: aplicația rulează" || { echo "Ceas: aplicația s-a închis"; return 1; }
}
phone & PP=$!; watch & WP=$!
R=0; wait $PP || R=1; wait $WP || R=1
# capturile iPhone vin în orientarea fizică a ecranului: le întoarcem și le micșorăm
for f in "$OUT"/iphone-*.png; do
  w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}'); h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/{print $2}')
  [ "$h" -gt "$w" ] && sips -r 270 "$f" >/dev/null
  sips -Z 1600 "$f" >/dev/null
done
ls "$OUT"; exit $R
