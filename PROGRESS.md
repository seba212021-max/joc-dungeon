# Stadiu
- [x] 1. SPEC.md, CLAUDE.md, schelet
- [x] 2. CI verde cu ambele aplicații goale
- [x] 3a. Logica jocului completă (toate zonele, boșii, ceasul, sincronizarea), testată
- [x] 3b. Motor voxel comun, sunet și muzică sintetizate, previzualizare pe Linux
- [x] 3c. Aplicația iPhone (`App/iPhone`): compilată și verificată pe capturi
- [x] 4. Aplicația de ceas (`App/Watch`) și sincronizarea: compilată și verificată pe capturi (46 și 42 mm)
- [x] 5. Livrare: `install.ps1`, `install.command`, INSTALARE.md; build-ul 18 publicat, testul pe Windows trece
- [x] 6. Audit față de SPEC.md și reparații

## Cum se verifică
- CI pune capturile pe ramura `capturi` (`git fetch origin capturi && git show origin/capturi:iphone-01-tabara.png > a.png`).
- Scenele de captură: argumentul `-demo` (iPhone: titlu, tabara, lupta, boss, inventar, fierar, negustor, harta, setari, pauza, rezultat; ceas: meniu, arena, arena2, echipament, rezultat).

## Enchanted Redesign (vezi ART.md)
- [x] E1. Lupta din Galerii și HUD-ul nou
- [x] E2. Lume, materiale, lumină pentru toate zonele și tabăra
- [x] E3. Personaje, arme, VFX
- [x] E4. Meniurile
- [x] E5. Ceasul
- [x] E6. Auditul subagentului reparat și confirmat pe cele 42 de capturi din CI (rularea 18); build-ul 18 publicat, testul pe Windows trece

Extinderea de conținut (renaștere, 10 zone, secrete) se lucrează pe ramura `extindere` și intră în `main` după build-ul de redesign.

Capturile „înainte” sunt din commitul 1d4a8bd. Previzualizare HUD: `vatra-tool ui <dosar> <lățime> <înălțime> <dreapta> <jos>`. Scenele din meniuri: `vatra-tool vitrina <dosar>`; harta: `vatra-tool harta <fișier> <lățime> <înălțime>`; arena de ceas: `vatra-tool watch <fișier> <zonă>`.
