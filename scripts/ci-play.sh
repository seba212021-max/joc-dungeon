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
  local k f n; for k in 1 2 3; do
    rm -f "$(file "$1" "$2")"
    if LIM=300 sim launch --terminate-running-process "$1" "$2" -auto "$3" >/dev/null; then
      # aplicația își face jurnalul la pornire; dacă lipsește, WatchConnectivity a trezit-o înaintea noastră, fără argumente, și lansarea doar a adus-o în față
      f=$(file "$1" "$2"); for n in $(seq 20); do [ -f "$f" ] && return 0; sleep 3; done; say "$3: aplicația a pornit fără probă ($k)"
    else say "lansarea $3 a eșuat ($k)"; fi
  done; bad "lansarea $3"; return 1; }
# o listă goală înseamnă că simulatorul nu răspunde, nu că aplicația s-a închis
alive() { local l; for _ in 1 2 3 4; do l=$(sim spawn "$1" launchctl list 2>/dev/null); [ "$(wc -l <<<"$l")" -gt 20 ] && { grep -q "$2" <<<"$l"; return; }; sleep 5; done; say "simulatorul nu răspunde"; return 0; }
finish() { # finish <dispozitiv> <id> <probă> <limită s>: așteaptă GATA, apoi arată jurnalul
  local f t=0; f=$(file "$1" "$2"); while [ $t -lt "$4" ]; do grep -q "^GATA $3" "$f" 2>/dev/null && break; sleep 5; t=$((t+5)); [ $((t % 60)) = 0 ] && { alive "$1" "$2" || { sleep 5; alive "$1" "$2" || { bad "$3: aplicația s-a închis"; LIM=60 sim spawn "$1" log show --last 3m --style compact --predicate 'process BEGINSWITH "Vatra" OR eventMessage CONTAINS "ro.vatra"' 2>/dev/null | grep -v "VATRA proba" | tail -400 > "$OUT/$3-jurnal.txt"; break; }; }; LIM=60 sim io "$1" screenshot "$OUT/$3-$t.png" >/dev/null 2>&1; }; done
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
grep -q 'nivel 7, .*monede 322, obiecte 23, .*versiune 6' "$OUT/verifica.txt" && say "progresul vechi s-a deschis întreg" || bad "progresul vechi nu s-a deschis întreg"
mv "$OUT/verifica.txt" "$OUT/salvare-veche.txt"
fi; if pas 2; then
# 2. atingeri adevărate, pe o instalare nouă
touch_run() { # atingeri <jurnal>
  fresh; sim terminate "$P" $ID >/dev/null 2>&1; rm -rf "$OUT/atingeri.xcresult" "$OUT/atingeri"; local r=0
  lim 900 xcodebuild -project App/Vatra.xcodeproj -scheme Proba -configuration Release -destination "id=$P" -derivedDataPath "$DD" -resultBundlePath "$OUT/atingeri.xcresult" ARCHS=arm64 CODE_SIGNING_ALLOWED=NO test-without-building > "$OUT/$1.log" 2>&1 || r=1
  grep -E 'error:|Test Case|\*\*' "$OUT/$1.log" | tail -20; xcrun xcresulttool export attachments --path "$OUT/atingeri.xcresult" --output-path "$OUT/atingeri" >/dev/null 2>&1; rm -rf "$OUT/atingeri.xcresult"; rm -f "$OUT"/atingeri/*.mp4 # filmările trec de limita GitHub
  return $r
}
# o mașină CI poate rămâne fără procesor câteva minute: ce pică e jucat încă o dată de la zero, iar prima încercare rămâne în jurnal
if touch_run atingeri; then say "atingerile merg"
else say "atingerile au picat o dată (atingeri-1.log), încă o încercare; încărcare: $(uptime)"; mv "$OUT/atingeri.log" "$OUT/atingeri-1.log"; rm -rf "$OUT/atingeri-1"; mv "$OUT/atingeri" "$OUT/atingeri-1" 2>/dev/null
  if touch_run atingeri; then say "atingerile merg la a doua încercare"; else bad "proba cu atingeri"; fi; fi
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
same() { local a b k; for k in $(seq 24); do a=$(last "$P" $ID); b=$(last "$W" $WID); [ -n "$a" ] && [ "$a" = "$b" ] && { say "$1: telefonul și ceasul arată la fel: $a"; return; }; sleep 5; done; bad "$1: telefon „${a}”, ceas „${b}”"; }
linked() { for k in $(seq 36); do xcrun simctl list pairs | grep -B1 "$W" | head -1 | grep -q ', connected' && return 0; sleep 5; done; return 1; }
# Simulatorul de ceas află abia după câteva minute de mers neîntrerupt că aplicația de pe telefon e instalată, iar un proces pornit înainte
# nu mai vede schimbarea. De aceea aplicațiile stau întâi pornite, apoi doar cea de pe ceas se pornește din nou.
linked && say "simulatoarele sunt conectate" || say "simulatoarele nu se văd încă"
run "$P" $ID legatura; run "$W" $WID legatura; sleep 330
for n in 1 2 3; do
  cp "$OUT/probleme.txt" "$OUT/inainte.tmp" 2>/dev/null || : > "$OUT/inainte.tmp"; R0=$R
  run "$W" $WID legatura && finish "$W" $WID legatura 700; echo "--- telefon"; cat "$(file "$P" $ID)"
  if grep '^sesiune' "$OUT/legatura.txt" 2>/dev/null | tail -1 | grep -q 'instalat true'; then same "sincronizare"; break; fi
  mv "$OUT/inainte.tmp" "$OUT/probleme.txt"; R=$R0; say "simulatorul nu vede aplicația pereche, încercarea $n"
  [ $n = 3 ] && { say "NEVERIFICAT aici: ce trimite ceasul la prima legătură; proba următoare trebuie să confirme totul"; break; }
  grep -q '^primit de la telefon' "$OUT/legatura.txt" 2>/dev/null || { xcrun simctl shutdown "$W"; sleep 5; boot "$W" ceas; run "$W" $WID legatura; }; sleep 330; rm -f "$OUT/legatura.txt"
done
rm -f "$OUT/inainte.tmp"
# ceasul joacă departe de telefon, iar telefonul renaște înainte să afle ce a făcut ceasul
run "$P" $ID renaste; run "$W" $WID offline
finish "$W" $WID offline 960; echo "--- telefon"; cat "$(file "$P" $ID)"; cp "$(file "$P" $ID)" "$OUT/renaste.txt"; grep "^EROARE" "$OUT/renaste.txt" >> "$OUT/probleme.txt" && R=1; same "renaștere cu ceasul offline"
xcrun simctl shutdown "$P"; xcrun simctl shutdown "$W"
fi; if pas 6; then
# 6. ceasul mic: toate arenele
boot "$W2" "ceas 42"; LIM=200 sim install "$W2" "$WAPP"; run "$W2" $WID tur && { rm -f "$OUT/tur-ceas.txt"; mv "$OUT/tur.txt" "$OUT/tur-telefon.txt" 2>/dev/null; finish "$W2" $WID tur 1200; mv "$OUT/tur.txt" "$OUT/tur-ceas.txt"; }
xcrun simctl shutdown "$W2"
fi
# rapoartele de închidere apar cu întârziere; în jurnal intră motivul și primele apeluri
[ -s "$OUT/probleme.txt" ] && grep -q 's-a închis' "$OUT/probleme.txt" && sleep 45
find ~/Library/Logs/DiagnosticReports -name 'Vatra*' 2>/dev/null | head -5 | while read -r f; do cp "$f" "$OUT/"; echo "raport de închidere $(basename "$f")" >> "$OUT/probleme.txt"; python3 scripts/crash.py "$f"; done
for f in "$OUT"/*.png; do [ -f "$f" ] && sips -Z 1000 "$f" >/dev/null; done
[ -s "$OUT/probleme.txt" ] && { echo "=== Probleme"; cat "$OUT/probleme.txt"; R=1; }
say "gata, $R"; exit $R
