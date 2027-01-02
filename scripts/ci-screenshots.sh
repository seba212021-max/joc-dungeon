#!/bin/bash
# Pornește aplicațiile în simulator și salvează capturi. Utilizare: ci-screenshots.sh <DerivedData> <folder capturi>
set -euo pipefail
DD="$1"; OUT="$2"; mkdir -p "$OUT"
PHONE_NAME="${PHONE_NAME:-iPhone 17 Pro}"; WATCH_NAME="${WATCH_NAME:-Apple Watch Series 10 (46mm)}"; WATCH_SMALL="Apple Watch Series 10 (42mm)"
udid() { xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']; n=sys.argv[1]; r=[(k,x['udid']) for k in d for x in d[k] if x['name']==n]
r.sort(); print(r[-1][1])" "$1"; }
# fiecare comandă are o limită de timp și lasă o urmă în jurnal, ca un simulator blocat să se vadă imediat
T0=$(date +%s); say() { echo "[$(( $(date +%s) - T0 ))s] $*"; }
lim() { local s=$1; shift; perl -e 'alarm shift; exec @ARGV' "$s" "$@"; }
sim() { lim "${LIM:-60}" xcrun simctl "$@"; }
# o imagine aproape goală înseamnă că aplicația nu a apucat să deseneze: se mai așteaptă
shot() { local k; for k in 1 2 3 4; do LIM=60 sim io "$1" screenshot "$2" >/dev/null 2>&1 && { [ "$k" = 4 ] || [ "$(stat -f %z "$2")" -gt 70000 ]; } && { flat "$2"; return 0; }; sleep 4; done; say "captura $(basename "$2") a eșuat"; }
# telefonul se fotografiază în picioare: se întoarce pe loc, ca imaginile să fie bune și dacă pasul se oprește la jumătate
flat() {
  case "$(basename "$1")" in ceas*) return 0;; esac
  local w h; w=$(sips -g pixelWidth "$1" | awk '/pixelWidth/{print $2}'); h=$(sips -g pixelHeight "$1" | awk '/pixelHeight/{print $2}')
  [ "$h" -gt "$w" ] && sips -r 270 "$1" >/dev/null; sips -Z 1600 "$1" >/dev/null
}
# prima lansare poate dura minute pe un Mac încărcat; dacă tot nu merge, simulatorul se repornește o dată
warm() { # warm <dispozitiv> <nume> <id> <scenă>
  local k; for k in 1 2 3; do
    LIM=200 sim launch "$1" "$3" -demo "$4" >/dev/null && { say "$2: prima lansare a mers"; sleep 10; return 0; }
    say "$2: prima lansare a expirat ($k)"; [ "$k" = 2 ] && { LIM=60 sim shutdown "$1" || true; start "$1" "$2"; }
  done; return 1
}
go() { # go <dispozitiv> <nume> <id> <argumente>: lansează o scenă, cu o a doua încercare
  local d=$1 n=$2 k; shift 2; for k in 1 2; do LIM=120 sim launch --terminate-running-process "$d" "$@" >/dev/null && return 0; say "lansarea $n a eșuat ($k)"; done; return 1
}
# modelele jucătorului: iPhone 17 Pro și Apple Watch Series 10; dacă simulatorul lipsește, se creează
model() { udid "$1" 2>/dev/null || { local t; t=$(xcrun simctl list devicetypes | grep -F "$1 (com" | sed -E 's/.*\((com[^)]*)\).*/\1/' | head -1); [ -n "$t" ] && xcrun simctl create "$1" "$t" | tail -1; }; }
P=$(model "$PHONE_NAME" || true); W=$(model "$WATCH_NAME" || true); W2=$(model "$WATCH_SMALL" || true)
[ -n "$P" ] && [ -n "$W" ] && [ -n "$W2" ] || { echo "Lipsește un model: iPhone=$P ceas46=$W ceas42=$W2"; exit 1; }
echo "iPhone: $PHONE_NAME, ceas: $WATCH_NAME și $WATCH_SMALL"
start() { say "pornește $2"; LIM=60 sim boot "$1" || true; LIM=420 sim bootstatus "$1" -b >/dev/null || say "$2: bootstatus a expirat"; say "$2 pornit"; }

alive() { # alive <dispozitiv> <id>: rulează încă? (se întreabă de până la 5 ori)
  local k r
  for k in 1 2 3 4 5; do r=$(LIM=60 sim spawn "$1" launchctl list 2>/dev/null) || { say "simulatorul nu răspunde, încercarea $k"; sleep 5; continue; }; grep -q "$2" <<<"$r" && return 0; return 1; done
  say "nu s-a putut verifica; contează captura și lipsa rapoartelor de închidere"; return 0
}
phone() {
  local id=ro.vatra.joc; start "$P" iPhone
  LIM=180 sim install "$P" "$DD/Build/Products/Release-iphonesimulator/Vatra.app"; say "iPhone: instalat"
  warm "$P" iPhone $id titlu || return 1
  # nume captură : scenă : zonă
  for s in 01-tabara:tabara:galerii 02-lupta:lupta:galerii 03-boss:boss:forja 04-inventar:inventar:galerii 05-harta:harta:galerii 06-fierar:fierar:galerii 07-negustor:negustor:galerii \
           08-lupta-cisterne:lupta:cisterne 09-lupta-ocna:lupta:ocna 10-lupta-forja:lupta:forja 11-lupta-bolta:lupta:bolta 12-boss-bolta:boss:bolta 13-titlu:titlu:galerii 14-setari:setari:galerii 15-pauza:pauza:galerii 16-rezultat:rezultat:galerii \
           18-boss-galerii:boss:galerii 19-boss-cisterne:boss:cisterne 20-boss-ocna:boss:ocna 21-cufar:cufar:ocna 22-nivel:nivel:galerii 23-vatra:vatra:galerii \
           24-foc:efect-foc:galerii 25-gheata:efect-gheata:ocna 26-otrava:efect-otrava:cisterne 27-fulger:efect-fulger:cisterne 28-vindecare:vindecare:bolta \
           29-arbore:arbore:galerii 30-renastere:renastere:galerii 31-renastere-sigur:renastere-sigur:galerii 32-viata-noua:viata:forja 33-mitic:mitic:galerii 34-rune:rune:galerii \
           35-ghetar:mecanica:ghetar 36-stup:lupta:stup 37-arhiva:mecanica:arhiva 38-orologiu:mecanica:orologiu 39-inima:mecanica:inima \
           40-boss-ghetar:boss:ghetar 41-boss-stup:boss:stup 42-boss-arhiva:boss:arhiva 43-boss-orologiu:boss:orologiu 44-boss-inima:boss:inima \
           45-asediu:misiune-supravietuire:ghetar 46-escorta:misiune-escorta:stup 47-vanatoare:misiune-vanatoare:arhiva 48-labirint:misiune-labirint:orologiu 49-bosi:misiune-bosi:forja \
           50-misiuni:misiuni:galerii 51-adanc:adanc:galerii 52-rezultat-adanc:rezultat-adanc:galerii \
           53-codex:codex:galerii 54-codex-secrete:codex-secrete:galerii 55-stela:stela:galerii 56-lupta-gradina:mecanica:gradina 57-boss-gradina:boss:gradina; do
    IFS=: read -r n d z <<<"$s"; [ -n "${SCURT:-}" ] && ! grep -qE "$SCURT" <<<"$n" && continue
    go "$P" "$n" $id -demo "$d" -zona "$z" || continue; sleep 4
    shot "$P" "$OUT/iphone-$n.png"; say "iPhone: $n"
  done
  # aceleași scene pe Ridicată, ca diferența față de Ultra să se vadă
  for s in 61-ridicata-galerii:lupta:galerii 62-ridicata-cisterne:lupta:cisterne 63-ridicata-bolta:lupta:bolta; do
    IFS=: read -r n d z <<<"$s"; go "$P" "$n" $id -demo "$d" -zona "$z" -calitate 2 || continue; sleep 4; shot "$P" "$OUT/iphone-$n.png"; say "iPhone: $n"
  done
  # doar la cerere (nume „aer”): cât praf luminat e în aer pe Ultra, pentru reglaj
  [[ "${SCURT:-}" == *aer* ]] && for s in 71-aer0:lupta:cisterne:0 72-aer2:lupta:cisterne:1 73-aer0:lupta:galerii:0 74-aer2:lupta:galerii:1; do
    IFS=: read -r n d z k <<<"$s"; go "$P" "$n" $id -demo "$d" -zona "$z" -aer "$k" || continue; sleep 4; shot "$P" "$OUT/iphone-$n.png"; say "iPhone: $n"
  done
  # doar la cerere (nume „repetat”): prima lecție din ceasul de probă, pornită de șase ori și privită la 2, 5, 10 și 20 s
  [[ "${SCURT:-}" == *repetat* ]] && for k in 1 2 3 4 5 6; do go "$P" "lectie-$k" $id -demo ceas-lectie3 || continue; for t in 2 5 10 20; do sleep $((t == 2 ? 2 : t / 2)); shot "$P" "$OUT/iphone-75-lectie-$k-$t.png"; done; say "iPhone: lecția $k"; done
  [ -n "${SCURT:-}" ] && return 0
  # ceasul de probă de pe telefon
  for s in 58-ceas-lectie:ceas-lectie3 59-ceas-lupta:ceas-arena 60-ceas-meniu:ceas-meniu; do
    go "$P" "${s%%:*}" $id -demo "${s#*:}" || continue; sleep 7; shot "$P" "$OUT/iphone-${s%%:*}.png"; say "iPhone: ${s%%:*}"
  done
  # pornire reală, fără regie: tutorialul trebuie să ruleze singur, fără să se închidă
  go "$P" tutorial $id -auto tutorial || return 1; sleep 9
  shot "$P" "$OUT/iphone-17-tutorial.png"
  alive "$P" "$id" && say "iPhone: aplicația rulează" || { say "iPhone: aplicația s-a închis"; return 1; }
}
watch() { # watch <dispozitiv> <prefixul capturilor>
  local W=$1 pre=$2 id=ro.vatra.joc.watchkitapp; start "$W" "$pre"
  LIM=180 sim install "$W" "$DD/Build/Products/Release-watchsimulator/VatraWatch.app"; say "$pre: instalat"
  warm "$W" "$pre" $id meniu || return 1; sleep 5
  go "$W" încălzire $id -demo arena || true; sleep 15 # prima luptă desenează eroul și îl ține pe disc
  # lupta-<zona> și boss-<zona>: fiecare zonă și fiecare boss; ceasul mic are doar meniurile, tutorialul și o luptă
  for d in 1-meniu:meniu 2-arena:arena 3-echipament:echipament 4-rezultat:rezultat 7-optiuni:optiuni 10-etaj:etaj 12-lectie-mers:lectie1 13-lectie-atac:lectie2 14-lectie-rostogolire:lectie3 15-lectie-relicva:lectie4 16-lectie-lupta:lectie5 17-gesturi:gesturi 18-pauza:pauza 19-coroana:coroana 20-sfat:sfat 21-buton:buton 22-amintire:amintire 23-diagnostic:diagnostic \
           24-erou:erou 25-provocare:provocare 26-optiuni2:optiuni2 38-optiuni3:optiuni3 27-obiect:obiect 28-relicva:relicva 29-intarire:intarire 30-continua:continua 31-drumuri:drumuri 32-expeditie:expeditie 33-duel:duel 34-zi:zi 35-adanc:adanc 36-infrangere:infrangere 37-deget:deget \
           80-calitate-galerii:cal-lupta-galerii 81-calitate-cisterne:cal-lupta-cisterne 82-calitate-forja:cal-lupta-forja 83-calitate-bolta:cal-lupta-bolta 84-calitate-ghetar:cal-lupta-ghetar 85-calitate-boss:cal-boss-bolta \
           40-lupta-galerii:lupta-galerii 41-lupta-cisterne:lupta-cisterne 42-lupta-ocna:lupta-ocna 43-lupta-forja:lupta-forja 44-lupta-bolta:lupta-bolta 45-lupta-ghetar:lupta-ghetar 46-lupta-stup:lupta-stup 47-lupta-arhiva:lupta-arhiva 48-lupta-orologiu:lupta-orologiu 49-lupta-inima:lupta-inima 50-lupta-gradina:lupta-gradina \
           60-boss-galerii:boss-galerii 61-boss-cisterne:boss-cisterne 62-boss-ocna:boss-ocna 63-boss-forja:boss-forja 64-boss-bolta:boss-bolta 65-boss-ghetar:boss-ghetar 66-boss-stup:boss-stup 67-boss-arhiva:boss-arhiva 68-boss-orologiu:boss-orologiu 69-boss-inima:boss-inima 70-boss-gradina:boss-gradina; do
    [ "$pre" = ceas42 ] && ! grep -qE "^(1|2|3|4|7|12|13|14|15|16|24|25|26|27|28|29|31|33|38)-" <<<"$d" && continue
    [ -n "${SCURT:-}" ] && ! grep -qE "$SCURT" <<<"ceas-${d%%:*}" && continue
    go "$W" "${d%%:*}" $id -demo "${d#*:}" || continue; sleep 7
    shot "$W" "$OUT/$pre-${d%%:*}.png"; say "$pre: ${d%%:*}"
  done
  # SpriteKit desenează imaginea simplă când un shader nu se compilează, iar un cadru necitit lipsește: se văd doar în jurnal
  local bad; bad=$(LIM=150 sim spawn "$W" log show --last 60m --style compact --predicate 'process == "VatraWatch"' 2>/dev/null | grep -E "SKShader failed|program_source.*error|VATRA ceas: cadru necitit" | sort | uniq -c | sort -rn | head -12)
  [ -z "$bad" ] || { echo "$bad" | cut -c1-300; say "$pre: shadere sau imagini care nu merg"; return 1; }
  alive "$W" "$id" && say "$pre: aplicația rulează" || { say "$pre: aplicația s-a închis"; return 1; }
}
# un singur simulator o dată: trei deodată au blocat lansările pe Mac-ul din CI
R=0; phone || R=1; sim shutdown "$P" || true; watch "$W" ceas || R=1; sim shutdown "$W" || true
[ -n "${SCURT:-}" ] || { watch "$W2" ceas42 || R=1; sim shutdown "$W2" || true; }
# rapoartele de închidere, dacă există
find ~/Library/Logs/DiagnosticReports -name 'Vatra*' 2>/dev/null | head -3 | while read -r f; do cp "$f" "$OUT/"; done
! ls "$OUT"/Vatra*.ips >/dev/null 2>&1 || { say "o aplicație s-a închis singură"; R=1; }
N=$(find "$OUT" -maxdepth 1 \( -name "iphone-*.png" -o -name "ceas*.png" \) | wc -l | tr -d " "); say "$N capturi"
[ -n "${SCURT:-}" ] || [ "$N" -eq 143 ] || { echo "Lipsesc capturi: $N din 143"; R=1; }
exit $R
