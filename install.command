#!/bin/bash
# VATRA: descarcă ultimul build reușit în folderul „JocDungeon” de pe Desktop și îl deschide.
# Cu Xcode instalat descarcă și proiectul și îl deschide, gata de pus pe telefon.
#   curl -fsSL https://raw.githubusercontent.com/seba212021-max/joc-dungeon/main/install.command | bash
# Nu cere parolă sau Apple ID.
set -euo pipefail
main() {
  local repo="seba212021-max/joc-dungeon" src dir tmp
  src="${JOC_SURSA:-https://github.com/$repo/releases/latest/download}"
  dir="${JOC_FOLDER:-$HOME/Desktop/JocDungeon}"
  tmp="$(mktemp -d)"; trap "rm -rf '$tmp'" EXIT
  printf '\n  VATRA: Jarul din Adânc\n  Descarc ultimul build...\n'
  curl -fL --retry 3 --progress-bar -o "$tmp/JocDungeon.ipa" "$src/JocDungeon.ipa" && curl -fsSL --retry 3 -o "$tmp/JocDungeon.ipa.sha256" "$src/JocDungeon.ipa.sha256" || { echo "  Nu am putut descărca jocul. Verifică internetul și încearcă din nou."; exit 1; }
  [ "$(awk '{print $1}' "$tmp/JocDungeon.ipa.sha256")" = "$(shasum -a 256 "$tmp/JocDungeon.ipa" | awk '{print $1}')" ] || { echo "  Fișierul descărcat este incomplet. Rulează comanda din nou."; exit 1; }
  unzip -l "$tmp/JocDungeon.ipa" > "$tmp/lista"; grep -q 'Payload/.*\.app/Watch/.*\.app/Info.plist' "$tmp/lista" || { echo "  Fișierul descărcat nu conține aplicația de ceas."; exit 1; }
  mkdir -p "$dir"; cp -f "$tmp/JocDungeon.ipa" "$dir/"
  printf '[InternetShortcut]\nURL=https://github.com/%s/blob/main/INSTALARE.md\n' "$repo" > "$dir/Pașii următori.url"

  if ls -d /Applications/Xcode*.app >/dev/null 2>&1; then
    echo "  Ai Xcode, așa că descarc și proiectul..."
    local tag ref="refs/heads/main"
    tag="$(curl -fsS -o /dev/null -w '%{redirect_url}' "https://github.com/$repo/releases/latest" || true)"; tag="${tag##*/}"
    case "$tag" in build-*) ref="refs/tags/$tag";; esac   # exact versiunea din care s-a făcut IPA-ul
    curl -fsSL --retry 3 -o "$tmp/proiect.tar.gz" "https://codeload.github.com/$repo/tar.gz/$ref"
    mkdir "$tmp/proiect"; tar -xzf "$tmp/proiect.tar.gz" -C "$tmp/proiect" --strip-components 1
    if [ -d "$dir/Proiect" ]; then mv "$dir/Proiect" "$dir/Proiect vechi $(date +%Y%m%d-%H%M%S)"; fi   # nu ștergem ce ai modificat tu
    mv "$tmp/proiect" "$dir/Proiect"
    [ -n "${JOC_FARA_DESCHIDERE:-}" ] || open "$dir/Proiect/App/Vatra.xcodeproj"
  else
    echo "  Nu am găsit Xcode. Instalează-l din App Store și rulează din nou comanda, dacă vrei calea cu Xcode."
  fi
  printf '\n  Gata. Totul este în: %s\n\n' "$dir"
  [ -n "${JOC_FARA_DESCHIDERE:-}" ] || open "$dir"
}
main
