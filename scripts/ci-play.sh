#!/bin/bash
# Aplicațiile reale, jucate singure în simulator: salvare veche, atingeri, prima oră, tur prin toate zonele, renaștere, ceas și sincronizare.
# Utilizare: ci-play.sh <DerivedData> <folder rezultate>
set -uo pipefail
DD="$1"; OUT="$2"; mkdir -p "$OUT"; R=0
ID=ro.vatra.joc; WID=$ID.watchkitapp; PAPP="$DD/Build/Products/Release-iphonesimulator/Vatra.app"; WAPP="$DD/Build/Products/Release-watchsimulator/VatraWatch.app"
PASI="${PASI:-1 2 3 4 5 6}"; pas() { [[ " $PASI " == *" $1 "* ]]; }
T0=$(date +%s); say() { echo "[$(( $(date +%s) - T0 ))s] $*"; }
bad() { say "NU E BINE: $*"; echo "$*" >> "$OUT/probleme.txt"; R=1; }
lim() { local s=$1; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
sim() { lim "${LIM:-90}" xcrun simctl "$@"; }
make() { # un simulator nou, curat
  local t r; t=$(xcrun simctl list devicetypes | grep -F "$1 (com" | sed -E 's/.*\((com[^)]*)\).*/\1/' | head -1); xcrun simctl create "Proba $1" "$t" | tail -1; }
P=$(make "iPhone 17 Pro"); W=$(make "Apple Watch Series 10 (46mm)"); W2=$(make "Apple Watch Series 10 (42mm)")
[ -n "$P" ] && [ -n "$W" ] && [ -n "$W2" ] || { echo "Lipsește un simulator"; exit 1; }
boot() { LIM=90 sim boot "$1" || true; LIM=420 sim bootstatus "$1" -b >/dev/null || say "bootstatus a expirat"; say "pornit $2"; }
box() { sim get_app_container "$1" "$2" data; }
file() { local b k; for k in 1 2 3 4; do b=$(box "$1" "$2"); [ -n "$b" ] && break; sleep 3; done; echo "$b/Library/Application Support/proba.txt"; }
run() { # run <dispozitiv> <id> <probă>: pornește aplicația de la zero
  rm -f "$(file "$1" "$2")"; local k; for k in 1 2 3; do LIM=300 sim launch --terminate-running-process "$1" "$2" -auto "$3" >/dev/null && return 0; say "lansarea $3 a eșuat ($k)"; done; bad "lansarea $3"; return 1; }
alive() { sim spawn "$1" launchctl list 2>/dev/null | grep -q "$2"; }
finish() { # finish <dispozitiv> <id> <probă> <limită s>: așteaptă GATA, apoi arată jurnalul
  local f t=0; f=$(file "$1" "$2"); while [ $t -lt "$4" ]; do grep -q "^GATA $3" "$f" 2>/dev/null && break; sleep 5; t=$((t+5)); [ $((t % 60)) = 0 ] && { alive "$1" "$2" || { sleep 5; alive "$1" "$2" || { bad "$3: aplicația s-a închis"; break; }; }; LIM=60 sim io "$1" screenshot "$OUT/$3-$t.png" >/dev/null 2>&1; }; done
  echo "--- $3"; cat "$f"; cp "$f" "$OUT/$3.txt"
  grep -q "^GATA $3" "$f" || bad "$3: nu s-a terminat în $4 s"
  grep "^EROARE" "$f" >> "$OUT/probleme.txt" && R=1
}
last() { grep -E '^(stare|legătură|după renaștere): ' "$(file "$1" "$2")" | tail -1 | sed -E 's/^[^:]*: //'; }
fresh() { sim terminate "$P" $ID >/dev/null 2>&1; LIM=120 sim uninstall "$P" $ID; LIM=200 sim install "$P" "$PAPP"; }

boot "$P" iPhone; fresh
if pas 1; then
# 1. progresul vechi: fișierul scris de o versiune dinaintea redesignului
D="$(box "$P" $ID)/Library/Application Support/Vatra"; mkdir -p "$D"; cp Packages/VatraKit/Tests/VatraCoreTests/Fixtures/salvare-1d4a8bd.dat "$D/vatra.json"
run "$P" $ID verifica && finish "$P" $ID verifica 120
grep -q 'nivel 7, .*monede 322, obiecte 23, .*versiune 5' "$OUT/verifica.txt" && say "progresul vechi s-a deschis întreg" || bad "progresul vechi nu s-a deschis întreg"
mv "$OUT/verifica.txt" "$OUT/salvare-veche.txt"
fi; if pas 2; then
# 2. atingeri adevărate, pe o instalare nouă
fresh; sim terminate "$P" $ID >/dev/null 2>&1
if lim 900 xcodebuild -project App/Vatra.xcodeproj -scheme Proba -configuration Release -destination "id=$P" -derivedDataPath "$DD" -resultBundlePath "$OUT/atingeri.xcresult" ARCHS=arm64 CODE_SIGNING_ALLOWED=NO test-without-building > "$OUT/atingeri.log" 2>&1; then say "atingerile merg"; else bad "proba cu atingeri"; fi
grep -E 'error:|Test Case|\*\*' "$OUT/atingeri.log" | tail -20; xcrun xcresulttool export attachments --path "$OUT/atingeri.xcresult" --output-path "$OUT/atingeri" >/dev/null 2>&1; rm -rf "$OUT/atingeri.xcresult"
fi
# 3. prima oră a unui jucător nou, apoi închidere forțată și repornire: nu se pierde nimic
keep() { local a b; a=$(last "$P" $ID); sim terminate "$P" $ID; run "$P" $ID verifica && finish "$P" $ID verifica 120; b=$(last "$P" $ID); [ -n "$a" ] && [ "$a" = "$b" ] && say "$1: progresul e la loc după repornire" || bad "$1: după repornire „${b}”, era „${a}”"; }
if pas 3; then
fresh; run "$P" $ID joc && finish "$P" $ID joc 1200; keep "prima oră"
# trimisă în fundal și adusă înapoi
sim launch "$P" com.apple.Preferences >/dev/null; sleep 6; LIM=120 sim launch "$P" $ID >/dev/null; sleep 4; alive "$P" $ID && say "s-a întors din fundal" || bad "s-a închis în fundal"
fi; if pas 4; then
# 4. jucătorul avansat: toate zonele și tipurile de misiuni, Adâncul, renașterea, întoarcerea la copie
run "$P" $ID tur && finish "$P" $ID tur 2100; keep "turul"
fi; if pas 5; then
# 5. telefon și ceas împerecheate
sim terminate "$P" $ID; xcrun simctl shutdown "$P"; xcrun simctl pair "$W" "$P" || bad "împerecherea simulatoarelor"
boot "$P" iPhone; boot "$W" ceas; LIM=200 sim install "$P" "$PAPP"; LIM=200 sim install "$W" "$WAPP"; sleep 15
same() { local a b k; for k in 1 2 3 4 5 6; do a=$(last "$P" $ID); b=$(last "$W" $WID); [ -n "$a" ] && [ "$a" = "$b" ] && { say "$1: telefonul și ceasul arată la fel: $a"; return; }; sleep 5; done; bad "$1: telefon „${a}”, ceas „${b}”"; }
linked() { for k in $(seq 36); do xcrun simctl list pairs | grep -B1 "$W" | head -1 | grep -q ', connected' && return 0; sleep 5; done; return 1; }
# legătura dintre simulatoare nu pornește mereu; dacă nu s-au văzut deloc, ceasul simulat se repornește și se încearcă din nou
for n in 1 2 3; do
  linked && say "simulatoarele sunt conectate" || say "simulatoarele nu se văd încă"; xcrun simctl list pairs
  cp "$OUT/probleme.txt" "$OUT/inainte.tmp" 2>/dev/null || : > "$OUT/inainte.tmp"; R0=$R; OK=0
  run "$P" $ID legatura; run "$W" $WID legatura && finish "$W" $WID legatura 700; echo "--- telefon"; cat "$(file "$P" $ID)"; same "sincronizare"
  grep -q '^primit de la telefon' "$OUT/legatura.txt" 2>/dev/null && OK=1
  { [ $OK = 1 ] || [ $n = 3 ]; } && break
  say "legătura simulatoarelor nu a pornit, încercarea $n"; mv "$OUT/inainte.tmp" "$OUT/probleme.txt"; R=$R0; rm -f "$OUT/legatura.txt"
  xcrun simctl shutdown "$W"; sleep 5; boot "$W" ceas
done
rm -f "$OUT/inainte.tmp"
# telefonul e oprit, ceasul joacă; apoi telefonul pornește și renaște înainte să afle ce a făcut ceasul
sim terminate "$P" $ID; sleep 3; run "$W" $WID offline; F=$(file "$W" $WID); for k in $(seq 60); do grep -q '^netrimise' "$F" 2>/dev/null && break; sleep 5; done
run "$P" $ID renaste; finish "$W" $WID offline 960; echo "--- telefon"; cat "$(file "$P" $ID)"; cp "$(file "$P" $ID)" "$OUT/renaste.txt"; grep "^EROARE" "$OUT/renaste.txt" >> "$OUT/probleme.txt" && R=1; same "renaștere cu ceasul offline"
xcrun simctl shutdown "$P"; xcrun simctl shutdown "$W"
fi; if pas 6; then
# 6. ceasul mic: toate arenele
boot "$W2" "ceas 42"; LIM=200 sim install "$W2" "$WAPP"; run "$W2" $WID tur && { rm -f "$OUT/tur-ceas.txt"; mv "$OUT/tur.txt" "$OUT/tur-telefon.txt" 2>/dev/null; finish "$W2" $WID tur 1200; mv "$OUT/tur.txt" "$OUT/tur-ceas.txt"; }
xcrun simctl shutdown "$W2"
fi
find ~/Library/Logs/DiagnosticReports -name 'Vatra*' 2>/dev/null | head -5 | while read -r f; do cp "$f" "$OUT/"; echo "raport de închidere $(basename "$f")" >> "$OUT/probleme.txt"; done
for f in "$OUT"/*.png; do [ -f "$f" ] && sips -Z 1000 "$f" >/dev/null; done
[ -s "$OUT/probleme.txt" ] && { echo "=== Probleme"; cat "$OUT/probleme.txt"; R=1; }
say "gata, $R"; exit $R
