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

Extinderea de conținut (renaștere, 10 zone, secrete) a intrat în `main` și e publicată în build-ul 31.

Capturile „înainte” sunt din commitul 1d4a8bd. Previzualizare HUD: `vatra-tool ui <dosar> <lățime> <înălțime> <dreapta> <jos>`. Scenele din meniuri: `vatra-tool vitrina <dosar>`; harta: `vatra-tool harta <fișier> <lățime> <înălțime>`; arena de ceas: `vatra-tool watch <fișier> <zonă>`.

## Proba jucată
`scripts/ci-play.sh` (jobul `proba` din CI) pornește aplicațiile reale în simulator: o salvare veche, atingeri adevărate, prima oră a unui jucător nou, un tur prin toate zonele și tipurile de misiuni, renașterea și întoarcerea la copie, închiderea forțată, sincronizarea cu ceasul (și o renaștere făcută cât ceasul joacă departe de telefon) și toate arenele de pe ceasul mic. Doar proba: workflow-ul CI pornit manual cu `doar_proba`; `pasi` alege pașii (5 = legătura cu ceasul). Jurnalele și capturile ajung pe ramura `proba`.

## Extinderea progresului (criteriile I-M din SPEC.md)
- [x] X1. Renașterea Jarului: logică, salvare v5, arbore cu 36 de noduri, regula pentru ceas, ecrane, aspectul eroului și al vetrei; teste în `RebirthTests`. Ecranele sunt confirmate pe capturi (29-32)
- [x] X2. 51 de obiecte, 28 de relicve, 13 obiecte Mitice, 10 seturi, 53 de rune cu 5 trepte, 16 combinații, rune cu preț; teste în `GearTests`. Ecranele sunt confirmate pe capturi (33-34)
- [x] X3. 10 zone cu mecanici proprii, 10 boși, peste 100 de camere, 5 tipuri noi de misiuni, Adâncul, 2 dificultăți, riscuri; teste în `DepthTests`. Ecranele sunt confirmate pe capturi (35-52, ceas 8-10)
- [x] X4. 17 obiecte secrete, zona și bossul secret, stele cu inscripții, Codex; soluțiile doar în SECRETE.md, testele în `SecretTests` (fiecare secret e obținut prin acțiuni din joc). Ecranele sunt confirmate pe capturi (53-57, ceas 11)
- [x] X5. Botul a jucat toată cariera, seed-urile sunt terminabile, toate capturile privite, CI verde (rularea 31); build-ul 31 publicat
  - Balans făcut (14 cariere întregi, `vatra-tool cariera 14 3 5 0.75`): prima renaștere la 4,3 h în medie (3,8–5,5), următoarele la 3,2 și 2,9 h, tot jocul în 14,5 h (13,3–16,8). Cea mai lungă pauză fără nimic nou: 13 minute.
  - Ora la care se termină ultima zonă, prima viață: Scânteie 0,8 h, Flacără 1,65 h, Infern 3,65 h. A patra viață: Scânteie 10,6 h, Flacără 11,0 h, Infern 11,5 h, Văpaie 12,2 h, Beznă 13,3 h, apoi zonele rămase.
  - Combinații (`vatra-tool combinatii`): nicio combinație la 75 de puncte de rune nu câștigă 4 din 4 cu 20 de puteri mai puțin; cele bune câștigă cu 12 mai puțin.

Previzualizare: `relicva-<id>:zona`, `echip-<obiect>-<obiect>:zona` = luptă cu acel echipament, `tabara:viata4` = tabăra în a patra viață, `viata:forja` = luptă în a cincea viață.

## Versiunea de ceas (criteriile din WATCH.md)
Versiunea a intrat în `main` după o rulare completă verde pe ramura `ceas` (rularea 52635486502: teste, 143 de capturi pe 46 și 42 mm, proba jucată pe telefon și pe ceas, IPA). Reparațiile de la final și motivele lor: DECISIONS.md, rândurile cu matricele lămpilor și „Cel mult 220 de lucruri pe un cadru”.

Publicată în **build-ul 60** (rularea 52696154368 pe `main`, totul verde: teste, capturi, proba cu atingeri pe telefon și pe ceasul de probă, IPA cu aplicația de ceas, instalarea pe Windows și pe Mac). Ultimele reparații: pauza răspunde și în numărătoarea de la revenire, și la o apăsare lungă.

Textele jocului sunt în engleză, pe telefon și pe ceas, din **build-ul 64** (rularea 52833418190 pe `main`, toate joburile verzi). Același build repară o închidere a jocului de pe ceas: când calitatea grafică scădea automat în mijlocul unei lupte, numărul de scântei putea ieși negativ (`WatchDirector.free`, testul `testQualityCanDropInTheMiddleOfAFight`). Defectul exista și în build-ul 60.

Rămâne de văzut doar pe un ceas adevărat: lista din WATCH.md.

- [x] C1. WATCH.md, controale cu un deget, tutorial, ceasul de probă de pe iPhone. Build-ul 36 publicat; capturile privite la mărimea reală, pe 46 și 42 mm
- [x] C2. Grafica unei zone la calitate finală, apoi optimizarea ei
- [x] C3. Restul zonelor, modurile, boșii
- [x] C4. Meniuri și vibrații
- [x] C5. Finisaj și audit cu subagent: toate cele 17 observații reparate, texte întregi și pe 42 mm
- [x] C6. Telefonul: calitatea Ultra, 60 sau 120 de cadre (criteriile N din SPEC.md)
- [x] C7. Performanță (60), Calitate (30), Economie și „Arată FPS” pe ceas; proba de memorie și procesor; comparația din aplicație trimisă. Scene de captură: `cal-<scenă>` = aceeași scenă în Calitate

Capturile „înainte” sunt pe ramura `capturi-ceas-inainte`. Scene noi pe ceas: `lectie1`…`lectie5`, `gesturi`, `amintire`, `pauza`, `coroana`, `sfat`, `buton`, `deget` (pata de mărimea degetului), `lupta-<zonă>`, `boss-<zonă>`, `etaj`, câte una pentru fiecare pagină și mod (lista e în `scripts/ci-screenshots.sh`); pe iPhone, `ceas-<scenă>` deschide aceeași scenă în ceasul de probă.

## Testele finale și folderul de pe PC (2 ianuarie 2027)
- [x] **Build-ul 67** (rularea 53245507830 pe `main`, toate joburile verzi; `probleme.txt` gol, 143 de capturi). Fișierul publicat a fost descărcat și verificat: suma SHA-256, versiunea 67 în ambele aplicații, 110 imagini identice pe telefon și pe ceas, ceasul pentru arm64_32 și arm64.
- [x] 176 de teste și 12.000 de misiuni jucate de bot, fără blocaj.
- [x] `pc.ps1`: jocul, codul și pașii de instalare într-un folder gol; testat pe Windows (jobul `pc`).
- [x] `INTEGRARE.md`: note pentru o aplicație cu mai multe jocuri. Îmbinarea se face separat.
- Neîncercat: instalarea pe un iPhone și un Apple Watch adevărate. Semnarea cu biblioteca din WatchBridge nu a fost probată; i-am citit doar codul.
