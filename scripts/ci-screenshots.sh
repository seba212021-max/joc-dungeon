#!/bin/bash
# Pornește aplicațiile în simulator și salvează capturi. Utilizare: ci-screenshots.sh <DerivedData> <folder capturi>
set -euo pipefail
DD="$1"; OUT="$2"; mkdir -p "$OUT"
PHONE_NAME="${PHONE_NAME:-iPhone 17 Pro}"; WATCH_NAME="${WATCH_NAME:-Apple Watch Series 11 (46mm)}"
udid() { xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']; n=sys.argv[1]; r=[(k,x['udid']) for k in d for x in d[k] if x['name']==n]
r.sort(); print(r[-1][1])" "$1"; }
# fiecare comandă are o limită de timp și lasă o urmă în jurnal, ca un simulator blocat să se vadă imediat
T0=$(date +%s); say() { echo "[$(( $(date +%s) - T0 ))s] $*"; }
lim() { local s=$1; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
sim() { lim "${LIM:-60}" xcrun simctl "$@"; }
shot() { local k; for k in 1 2 3; do LIM=60 sim io "$1" screenshot "$2" >/dev/null 2>&1 && return 0; sleep 3; done; say "captura $(basename "$2") a eșuat"; }
P=$(udid "$PHONE_NAME"); W=$(udid "$WATCH_NAME")
start() { say "pornește $2"; LIM=60 sim boot "$1" || true; LIM=420 sim bootstatus "$1" -b >/dev/null || say "$2: bootstatus a expirat"; say "$2 pornit"; }

alive() { # alive <dispozitiv> <id>: rulează încă? (se întreabă de până la 5 ori)
  local k r
  for k in 1 2 3 4 5; do r=$(LIM=60 sim spawn "$1" launchctl list 2>/dev/null) || { say "simulatorul nu răspunde, încercarea $k"; sleep 5; continue; }; grep -q "$2" <<<"$r" && return 0; return 1; done
  say "nu s-a putut verifica; contează captura și lipsa rapoartelor de închidere"; return 0
}
phone() {
  local id=ro.vatra.joc; start "$P" iPhone
  LIM=180 sim install "$P" "$DD/Build/Products/Release-iphonesimulator/Vatra.app"; say "iPhone: instalat"
  LIM=120 sim launch "$P" $id -demo titlu >/dev/null || say "prima lansare a expirat"; sleep 10
  # nume captură : scenă : zonă
  for s in 01-tabara:tabara:galerii 02-lupta:lupta:galerii 03-boss:boss:forja 04-inventar:inventar:galerii 05-harta:harta:galerii 06-fierar:fierar:galerii 07-negustor:negustor:galerii \
           08-lupta-cisterne:lupta:cisterne 09-lupta-ocna:lupta:ocna 10-lupta-forja:lupta:forja 11-lupta-bolta:lupta:bolta 12-boss-bolta:boss:bolta 13-titlu:titlu:galerii 14-setari:setari:galerii 15-pauza:pauza:galerii 16-rezultat:rezultat:galerii \
           18-boss-galerii:boss:galerii 19-boss-cisterne:boss:cisterne 20-boss-ocna:boss:ocna 21-cufar:cufar:ocna 22-nivel:nivel:galerii 23-vatra:vatra:galerii \
           24-foc:efect-foc:galerii 25-gheata:efect-gheata:forja 26-otrava:efect-otrava:cisterne 27-fulger:efect-fulger:cisterne 28-vindecare:vindecare:bolta; do
    IFS=: read -r n d z <<<"$s"
    sim launch --terminate-running-process "$P" $id -demo "$d" -zona "$z" >/dev/null || say "lansarea $n a eșuat"; sleep 4
    shot "$P" "$OUT/iphone-$n.png"; say "iPhone: $n"
  done
  # pornire reală, fără regie: tutorialul trebuie să ruleze singur, fără să se închidă
  sim launch --terminate-running-process "$P" $id -auto tutorial >/dev/null; sleep 9
  shot "$P" "$OUT/iphone-17-tutorial.png"
  alive "$P" "$id" && say "iPhone: aplicația rulează" || { say "iPhone: aplicația s-a închis"; return 1; }
}
watch() {
  local id=ro.vatra.joc.watchkitapp; start "$W" ceas
  LIM=180 sim install "$W" "$DD/Build/Products/Release-watchsimulator/VatraWatch.app"; say "Ceas: instalat"
  LIM=120 sim launch "$W" $id -demo meniu >/dev/null || say "prima lansare pe ceas a expirat"; sleep 15
  for d in 1-meniu:meniu 2-arena:arena 3-echipament:echipament 4-rezultat:rezultat 5-arena-bolta:arena2 6-arena-forja:arena3 7-optiuni:optiuni; do
    sim launch --terminate-running-process "$W" $id -demo "${d#*:}" >/dev/null || say "lansarea ${d%%:*} a eșuat"; sleep 7
    shot "$W" "$OUT/ceas-${d%%:*}.png"; say "Ceas: ${d%%:*}"
  done
  alive "$W" "$id" && say "Ceas: aplicația rulează" || { say "Ceas: aplicația s-a închis"; return 1; }
}
# telefon îngust: se verifică doar că textele și butoanele încap
small() {
  local id=ro.vatra.joc n S
  S=$(sim create "Vatra SE" "iPhone SE (3rd generation)" | tail -1) || { say "SE: nu există în acest Xcode"; return 0; }
  start "$S" "iPhone SE"
  LIM=180 sim install "$S" "$DD/Build/Products/Release-iphonesimulator/Vatra.app"
  LIM=120 sim launch "$S" $id -demo titlu >/dev/null || true; sleep 10
  for n in tabara boss inventar fierar harta negustor setari rezultat; do
    sim launch --terminate-running-process "$S" $id -demo $n >/dev/null || say "lansarea se-$n a eșuat"; sleep 4
    shot "$S" "$OUT/se-$n.png"; say "SE: $n"
  done
}
phone & PP=$!; { R=0; watch || R=1; sim shutdown "$W" || true; small || true; exit $R; } & WP=$!
R=0; wait $PP || R=1; wait $WP || R=1
# rapoartele de închidere, dacă există
find ~/Library/Logs/DiagnosticReports -name 'Vatra*' 2>/dev/null | head -3 | while read -r f; do cp "$f" "$OUT/"; done
for f in "$OUT"/iphone-*.png "$OUT"/se-*.png; do
  [ -f "$f" ] || continue
  w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}'); h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/{print $2}')
  [ "$h" -gt "$w" ] && sips -r 270 "$f" >/dev/null
  sips -Z 1600 "$f" >/dev/null
done
N=$(ls "$OUT"/iphone-*.png "$OUT"/ceas-*.png | wc -l | tr -d ' '); say "$N capturi"
[ "$N" -eq 35 ] || { echo "Lipsesc capturi: $N din 35"; R=1; }
exit $R
