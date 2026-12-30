# VATRA pe Apple Watch

Ecranul de referință este **Series 10, 46 mm: 416×496 px, adică 208×248 pt la 2x**. Camera, mărimea personajelor și meniurile se hotărăsc pe el. Pe 42 mm și pe cel mai mic ceas suportat (40 mm, 162×197 pt) jocul trebuie doar să încapă și să se citească. Series 10 are atingerea dublă a degetelor și nu are buton de acțiune.

Stare: **[ ]** nefăcut, **[x]** făcut și verificat. Lângă fiecare criteriu e etapa: (1) controale, tutorial, simulator; (2) grafica unei zone și optimizarea; (3) zone, moduri, boși; (4) meniuri și vibrații; (5) finisaj și audit.

## 1. Ce permite watchOS
Verificat în documentația Apple pe 29 decembrie 2026.

| Întrebare | Răspuns | Urmarea în joc |
|---|---|---|
| Metal, RealityKit | nu există pe watchOS | rămâne SpriteKit, cu imagini redate din modelele voxel |
| [`SpriteView`](https://developer.apple.com/documentation/spritekit/spriteview) | din watchOS 7 | un singur `SpriteView`, 60 fps |
| [`SKShader`](https://developer.apple.com/documentation/spritekit/skshader) | din watchOS 2; compilarea costă, deci se face la pornire | lumina, apa, lava, ceața și toate efectele sunt shadere mici, compilate în ecranul de încărcare. Fiecare are o pereche în Swift; `scripts/check-watch-shaders.sh` le rulează pe o placă video și compară imaginile |
| [Vibrații](https://developer.apple.com/documentation/watchkit/wkinterfacedevice/play(_:)) | doar tipurile gata făcute; una nouă o oprește pe cea veche, cu pauză de minimum 100 ms; nu merg în fundal; dese, consumă bateria | un singur loc le trimite, cu priorități și pauze (`Signals`) |
| [Atingerea dublă a degetelor](https://developer.apple.com/documentation/watchos-apps/enabling-double-tap) | din watchOS 11, pornește **un control aflat pe ecran**; una singură pe ecran; nu merge cu economisirea bateriei | iconița relicvei din colț e acel control; degetul nu trebuie să o nimerească |
| [Coroana](https://developer.apple.com/documentation/swiftui/view/digitalcrownrotation(detent:from:through:by:sensitivity:iscontinuous:ishapticfeedbackenabled:onchange:onidle:)) | din watchOS 9, cu pași și vibrație proprie; apăsarea ei nu ajunge la aplicație | alege relicva; în meniuri răsfoiește pagini |
| Al doilea deget | [`SpatialEventGesture`](https://developer.apple.com/documentation/swiftui/spatialeventgesture) urmărește mai multe atingeri din watchOS 11, dar Apple nu spune ce raportează fiecare ceas; `DragGesture` urmărește una | scurtătură oprită din start, în Opțiuni; pagina Gesturi arată dacă ceasul tău o vede |
| Marginile ecranului | glisările de la margine sunt ale sistemului și pot întrerupe gestul nostru | orice întrerupere oprește eroul; nimic important nu cere pornirea de la margine |

## 2. Controale
Un singur deget, trei gesturi, oriunde pe ecran. Pragurile stau în `gestures.json`, în puncte și secunde.

| Gest | Ce face | Cum se recunoaște |
|---|---|---|
| **Ții și tragi** | mergi; joystick relativ, pornit din locul atins | degetul a trecut de zona moartă; dacă merge mai departe decât raza joystickului, centrul vine după el |
| Ridici degetul | eroul se oprește, își alege ținta și atacă singur | – |
| **Glisare scurtă și rapidă** | rostogolire în direcția ei | atingere scurtă, cu drum și viteză minime. În timpul tragerii: o smucitură mult mai rapidă decât o întoarcere obișnuită |
| **Atingere scurtă** | relicva aleasă | scurtă și aproape pe loc. O atingere rapidă e mereu o comandă: ori glisare, ori atingere, niciodată nimic |

- Cât merge, eroul nu atacă. Asta face alegerea clară: ori te miști, ori lovești. Dacă ținta e puțin prea departe, face singur pasul care lipsește, dar nu într-un pericol anunțat. În lecția 2 atacă doar după ce ai mers și ai ridicat degetul.
- O comandă dată prea devreme așteaptă până când se poate; dacă trece timpul de așteptare, se aude și se simte că nu a mers.
- **Coroana** intră în joc la a doua relicvă echipată: un pas = următoarea relicvă, cu iconița arătată o clipă lângă coroană.
- **Atingerea dublă** și **al doilea deget** fac același lucru ca atingerea scurtă. Nimic nu depinde de ele.
- Fără buton pe ecran; „Buton mare” e o opțiune.
- **Pauza**: o atingere în colțul din stânga sus, unde se vede semnul ei. Tragerea și glisarea merg și de acolo.
- O dungă mică sub erou arată cât mai e până la următoarea rostogolire.
- Opțiuni: mâna (stânga sau dreapta), sensibilitate, buton mare, pilot automat, al doilea deget, grafică (Performanță, Calitate, Economie), Arată FPS.
- **Pilot automat**: eroul se mișcă singur; tu alegi rostogolirile și relicvele. Dacă tragi cu degetul, conduci tu.

## 3. Tutorial
60–90 de secunde, într-o cameră sigură. Nu poți muri, nu câștigi și nu pierzi nimic.

| # | Text (maximum 6 cuvinte) | Mâna animată | Reușita |
|---|---|---|---|
| 1 | Ține și trage ca să mergi | apasă, trage, ține | eroul ajunge la lumină |
| 2 | Ridică degetul. Eroul atacă singur | se ridică de pe ecran | inamicul lent cade |
| 3 | Glisează ca să te ferești | mișcare scurtă, cu dâră | rostogolire; lovitura vine încetinit și apoi **așteaptă** |
| 4 | Atinge ca să folosești relicva | o apăsare | grupul cade; până atunci eroul nu atacă singur |
| 5 | (fără text) | – | o luptă scurtă, în trei valuri mici |

- Lecția trece doar după gestul corect. După 5 s fără reușită animația se repetă; după 2 greșeli animația e mai lentă, lumea la fel, iar gestul se recunoaște mai ușor.
- Fiecare reușită: vibrație, lumină și bifă.
- Se poate sări din orice lecție. Se reia din Opțiuni. Dacă e întrerupt, continuă de la lecția la care a rămas, chiar și după închiderea aplicației.
- **Lecții târzii**, la prima ocazie reală, cel mult una pe luptă, niciodată în primele două lupte: simbolurile de pericol, rostogolirea perfectă, coroana, atingerea dublă, alegerea drumului (odată cu Expediția).
- **Pagina „Gesturi”**: câte un ecran animat pentru fiecare, unde îl exersezi și vezi dacă a fost recunoscut.
- După 14 zile fără joc: un singur ecran care amintește cele trei gesturi.

## 4. Dificultate
- Primele 3 lupte: doar cele 3 gesturi și inamici simpli. Apoi cel mult un lucru nou pe luptă.
- Cel mult 4 inamici, din care cel mult 2 pregătesc un atac în același timp.
- Atac greu = formă + lumină + vibrație. **Rostogolirea perfectă** (prin lovitură sau chiar înaintea ei) încetinește scurt inamicii și încarcă relicva. E bonus.
- Ajutor discret: ținta aleasă după apropiere, viața rămasă și pericol; prada vine singură; poțiunea se bea singură. După 2 înfrângeri la rând primești o variantă mai ușoară, dacă vrei.

## 5. Degetul și camera
- Eroul stă puțin mai sus de centru. Camera se mută spre pericol și departe de deget.
- Pericolele din afara ecranului au marcaj la margine. Nimic important nu stă doar sub deget.

## 6. Moduri
Se deschid pe rând: Arena → Expediția → Duelul → Provocarea zilei → Adâncul. Progresul de pe telefon le deschide mai repede.

| Mod | Durată | Pe scurt |
|---|---|---|
| Arenă rapidă | 60–90 s | valuri scurte |
| Expediție | 3–5 min | 3–4 camere mici și boss; între camere alegi din 2 căi, cu o atingere |
| Duel | 1–3 min | bossul fiecărei zone deschise, cu atacuri adaptate |
| Adâncul fără Sfârșit | etaje de ~40 s | boss la fiecare 10 |
| Provocarea zilei | 1–2 min | generată pe ceas din dată, cu un risc, pe măsura eroului; rămâne a zilei în care ai început-o; ratată, nu pierzi nimic și o poți încerca iar |

Când lași mâna jos, lupta se oprește și se salvează. La revenire continuă din același loc, după o numărătoare de 2 secunde. Dacă aplicația a fost închisă între timp, meniul arată „Continuă”: aceeași cameră, același val, aceeași viață și aceeași pradă.

Când se deschid (`outings.json`): după un număr de victorii pe ceas sau de zone terminate pe telefon. Meniul arată și următorul mod încuiat, cu victoriile rămase.

Ușile expediției: **Pândă** (luptă scurtă), **Elită** (un obiect sigur), **Comoară** (multe monede), **Vatră** (te vindecă). Ușa arată semnul camerei și câștigul, în două-trei cuvinte. Ultima ușă e mereu bossul.

## 6b. Meniuri
Șase pagini întregi, răsfoite cu coroana sau cu o glisare pe verticală: **Luptă** (modul și butonul mare), **Erou**, **Echipament**, **Provocare** (zona, dificultatea, amenințarea), **Opțiuni** (două pagini). Un pas de coroană din greșeală nu schimbă pagina; e nevoie de doi. De la deschidere la luptă: o atingere.

Din Echipament se deschide un singur obiect mare: săgețile sau coroana trec la următorul, o atingere îl echipează, alta îl întărește sau îi pune rune. „Echipează ce e mai bun” le face pe toate.

### Adaptări față de telefon
| Pe telefon | Pe ceas | De ce |
|---|---|---|
| Rostogolire, atac, arc, poțiune, 3 relicve pe butoane | 3 gesturi; atacul, arcul și poțiunea sunt automate | un deget |
| Grupuri mari | cel mult 4 inamici | ecran și lizibilitate |
| Renașterea | se vede, dar se confirmă pe telefon | telefonul deține salvarea |
| Misiuni de apărare, escortă, pradă și altele | camerele expediției: Pândă, Elită, Comoară, Vatră | o hartă mare și un însoțitor nu încap pe ecran |
| Reciclare, negustor, arborele de Cenușă | cufărul de pe pagina Erou; restul pe telefon | liste lungi |

## 6c. Vibrații
De la cea mai slabă la cea mai importantă; una importantă o întrerupe pe cea slabă, cele dese se răresc. Fiecare are și un semn pe ecran.

| Vibrație | Când | Semnul vizual |
|---|---|---|
| Click | coroana, răsfoirea paginilor, relicva gata | iconița se luminează și crește o clipă |
| În jos, scurt | cameră sau etaj terminat, ceva echipat | ușile, noul obiect |
| Pornire | începe lupta | titlul camerei |
| Oprire | lovitură primită | eroul clipește, arcul vieții scade |
| Notificare | pradă rară, relicvă nouă | raza de lumină și numele |
| Reluare | rostogolire perfectă | inel auriu, timp încetinit |
| În sus | pericol, înaintea loviturii | simbolul de pe podea |
| Succes, eșec | victorie, cădere | titlul mare |

## 6d. Botul cu limite de om
Un deget simulat: reacție de 350 ms, direcții greșite cu până la 20 de grade, o singură comandă odată. Joacă fiecare mod în fiecare din cele 11 zone, de 4 ori (`OutingTests`). Durata e a botului; un om joacă de vreo 1,5 ori mai încet.

| Mod | Victorii cu echipamentul potrivit | Cu 3 puteri sub el | Cu 5 puteri sub el | Durata |
|---|---|---|---|---|
| Arenă | 44 din 44 | 44 | 44 | 68 s |
| Expediție | 44 din 44 | 39 | 35 | 163 s |
| Duel | 44 din 44 | 39 | 34 | 74 s |
| Provocarea zilei | 44 din 44 | 44 | 44 | 69 s |
| Adâncul, 3 etaje | 44 din 44 | 44 | 33 | 126 s |

## 7. Grafica și bugetul (Series 10)
Un pixel de imagine cade pe un pixel de ecran: 416×496, nativ. Jocul cere 60 de cadre pe secundă, cât arată ecranul, sau 30 în modul Calitate.

- **Lumea** e desenată la build cu motorul voxel al telefonului: trei arene pe zonă, fiecare cu culoare, relief și decor decupat, prin spatele căruia trece eroul. Pe ceas, un shader îi dă lumină din șase lămpi (eroul, focul, magia, loviturile), apă și lavă care curg, ceață.
- **Personajele** au 8 direcții și cadre de pregătire, impact, revenire, lovire și moarte. Dușmanii și boșii, pe fiecare fază, vin gata desenați. Eroul depinde de echipament: se desenează pe ceas o singură dată și rămâne pe disc.
- **Memoria**: fișierele rămân pe disc, comprimate la rezoluția nativă (`scripts/pack-atlas.py`). În memorie intră doar cadrele folosite, cu limită; cele nefolosite de mult pleacă primele. Ecranul de încărcare aduce dinainte obiectele, eroul, mersul și atacurile dușmanilor; un cadru rar se citește de pe disc când apare, iar restul mișcării lui se pregătește în fundal.
- **Regizorul** (`WatchDirector`) hotărăște ce se vede în fiecare cadru. Același cod desenează și previzualizările de pe Linux: `vatra-tool ceas <dosar> <zone> [arena]`.

| Ce | Țintă |
|---|---|
| Cadre | 60 pe secundă; dacă ceasul nu ține pasul, scad întâi efectele, apoi cadrele la 30 |
| Intrarea în luptă | sub 2 s |
| Memorie | sub 150 MB în total, din care imagini sub 80 MB |
| Imagini în aplicație | cam 290 MB (limita e 400), la calitate aproape de original; CI-ul se oprește dacă trec |
| Noduri pe scenă | sub 260, refolosite; nicio formă vectorială și niciun text create în luptă |
| Prima apariție a unui inamic | nimic desenat în luptă; doar citit de pe disc |
| Ecran estompat, fundal | zero cadre |

Jucătorul alege în Opțiuni → „Grafică”; avertizările de pericol sunt aceleași în toate modurile:

| Mod | Cadre | Ce se vede | Dacă ceasul nu ține pasul |
|---|---|---|---|
| **Performanță** (implicit) | 60 | șase lămpi, relief, apă și lavă vii, ceață | trei lămpi → două, fără ceață → 30 de cadre |
| **Calitate** | 30 | tot ce poate ceasul: opt lămpi, dintre care patru aruncă umbre în mișcare (ziduri, stâlpi, dușmani, erou), podea udă care oglindește camera și personajele, lumină pe marginile personajelor, halouri și raze prin praf, de două ori mai multe particule | luminile de la Performanță, tot la 30 → trei lămpi |
| **Economie** | 30 | puține efecte, pentru baterie | nu are unde coborî |

După 30 de secunde line încearcă iar treapta de sus, tot mai rar dacă nu ține. „Arată FPS” pune cadrele reale pe secundă, măsurate la fiecare jumătate de secundă, jos în mijlocul luptei. Modul Calitate stă în `WatchRich.swift`, o dată în Swift și o dată în GLSL; `scripts/check-watch-shaders.sh` le compară pixel cu pixel.

Memoria cadrelor (`CelCache`) nu are o limită fixă: ia două cincimi din cât mai dă sistemul (`os_proc_available_memory`), între 28 și 110 MB, iar la un semn de lipsă se strânge pe loc. `vatra-tool proba-ceas <imagini> [MB] [încetinire]` joacă toate zonele cu botul și spune memoria, citirile de pe disc și timpul de procesor pe cadru.

Rezultatul probei (11 zone, arenă și duel, ambele moduri; timpii de procesor înmulțiți cu 4, fiindcă un procesor de ceas e mai lent):

| Ce | Măsurat |
|---|---|
| Cadrele personajelor în memorie, limită 60 MB | 50–64 MB (ce se vede acum nu se aruncă, deci poate trece puțin) |
| Același joc cu limita coborâtă la 28 MB | 29–33 MB, cu de 1,3–2,4 ori mai multe citiri de pe disc |
| Cadre de joc în care o imagine lipsea și s-a citit pe loc | 0,3–3,4 % în arene și 1,3–5,6 % în dueluri |
| Logica și regizorul, pe cadru | 0,1–0,4 ms, cel mai greu cadru 1,3 ms |
| Costul grafic al unui cadru Calitate față de Performanță (WebGL) | de 2–2,3 ori, la jumătate din cadre |

Proba nu cuprinde SpriteKit, placa grafică a ceasului și încălzirea.

Simulatorul nu poate confirma fps, baterie sau căldură; „Arată FPS” și Opțiuni → Diagnostic le arată pe ceasul real.

## 8. Criterii de acceptare

### Controale
- [x] C1 (1) Cele 3 gesturi merg oriunde pe ecran; testele acoperă tragere, glisare, smucitură, atingere, întoarcere rapidă fără rostogolire falsă, întrerupere de sistem.
- [x] C2 (1) Pragurile stau într-un fișier de date; sensibilitatea le schimbă.
- [x] C3 (1) Comanda dată prea devreme se păstrează.
- [x] C4 (1) Coroana schimbă relicva doar cu două sau mai multe relicve, cu pas tactil și iconiță lângă coroană.
- [x] C5 (1) Atingerea dublă și al doilea deget sunt doar scurtături.
- [x] C6 (1) Fără buton permanent; mâna, sensibilitatea, butonul mare și pilotul automat sunt în Opțiuni.

### Tutorial
- [x] T1 (1) Cinci lecții, în ordine, fiecare trece doar cu gestul corect; nu poți muri.
- [x] T2 (1) Repetare după 5 s, ajutor mai mare după 2 greșeli.
- [x] T3 (1) Se poate termina, sări, relua și continua după întrerupere (teste).
- [x] T4 (1) Pagina „Gesturi” cu exersare; reamintire după 14 zile.
- [x] T5 (1) Lecții târzii, cel mult una pe luptă.
- [x] T6 (1) Botul cu limite de om îl termină în 60–90 s.

### Dificultate
- [x] D1 (3) Primele 3 lupte simple, apoi cel mult un lucru nou pe luptă.
- [x] D2 (1) Cel mult 4 inamici și cel mult 2 atacuri pregătite deodată (test).
- [x] D3 (1) Rostogolirea perfectă încetinește timpul și încarcă relicva; niciun mod nu o cere.
- [x] D4 (3) Varianta mai ușoară după 2 înfrângeri.

### Ecran
- [x] E1 (1) Camera ferește eroul de deget și privește spre pericol.
- [x] E2 (1) Marcaje la margine pentru pericolele din afara ecranului.
- [x] E3 (5) Lupta se înțelege și cu o pată de mărimea degetului peste ecran.

### Moduri
- [x] M1 (3) Cele cinci moduri, deschise pe rând.
- [x] M2 (1) Pauză la mâna lăsată jos și numărătoare de 2 s. (3) Lupta se reia și după închiderea aplicației.
- [x] M3 (3) Toate zonele, boșii, relicvele, runele și dificultățile merg pe ceas.
- [x] M4 (3) Botul cu limite de om termină toate modurile și zonele; durata și procentul de victorii sunt raportate.

### Grafică
- [x] G1 (2) O zonă la calitate finală: siluete, contururi, animații cu pregătire, impact, revenire, lovire, moarte.
- [x] G2 (3) Celelalte zone, elementul unic al fiecăreia, boșii.
- [x] G3 (2) Pericolele folosesc simbolurile de pe telefon.
- [x] G4 (2) Viața e un arc pe marginea ecranului; nimic sub ora sistemului sau sub colțuri.

### Meniuri
- [x] N1 (4) Cel mult 2 atingeri de la deschidere la luptă; pagini întregi cu coroana; niciun rând tăiat.
- [x] N2 (4) Echipament: comparație, echipare, relicve, întărire, rune, „Echipează ce e mai bun”.
- [x] N3 (4) Text de minimum 12 pt, zone de atingere de minimum 44 pt.

### Vibrații și sunet
- [x] V1 (4) Vibrații distincte, fără suprapuneri; fiecare are și un semnal vizual.

### Performanță
- [x] P1 (2) Imagini pregătite la build sau pe disc; memorie limitată; nimic randat în luptă.
- [x] P2 (2) Calitate adaptivă; zero cadre când ecranul e estompat.
- [x] P3 (2) Ecran de diagnostic.
- [x] P4 (2) „Performanță” (60) și „Calitate” (30) arată vizibil diferit în aceeași scenă; „Arată FPS” în luptă; proba de memorie și procesor pe toate zonele.

### Progres
- [x] S1 (1) Moartea, abandonul și închiderea bruscă nu scad nimic.
- [x] S2 (4) Acțiunile noi (relicvă, rună, întărire) sunt evenimente cu ID unic, testate offline, dublate, în altă ordine și cu o renaștere făcută pe telefon.

### Simulatorul de pe iPhone
- [x] I1 (1) Setări → „Testează versiunea de ceas”: același cod, cadru de 46 mm la mărime reală, coroană pe margine.
- [x] I2 (1) Pornește cu o copie a progresului și nu îl modifică.

## 9. Ce confirmă doar un ceas adevărat
Simulatorul nu poate spune nimic sigur despre acestea; „Arată FPS” și Opțiuni → Diagnostic ajută la măsurat.
- cadrele pe secundă (60 pe Performanță, 30 pe Calitate) și scăderea automată a calității;
- bateria consumată și căldura;
- limita reală de memorie și intrarea în luptă sub 2 secunde;
- cum se simt vibrațiile și dacă obosesc;
- coroana, atingerea dublă a degetelor, al doilea deget și glisările pornite de la marginea ecranului;
- oprirea completă a desenării când ecranul e estompat.
