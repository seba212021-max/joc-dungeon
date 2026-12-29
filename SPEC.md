# SPEC: VATRA, Jarul din Adânc

Vetrele de sub munte s-au stins. Iscar, purtătorul ultimului jar, coboară să le aprindă la loc.
Fiecare criteriu are un ID. **[T]** = verificat de un test automat, **[C]** = verificat în CI (build sau captură), **[M]** = verificare manuală pe dispozitiv.

## A. Luptă și control
- A1 [T] Combo melee de 3 lovituri: a treia dă mai mult damage; combo-ul se resetează după o pauză.
- A2 [T] Arcul consumă săgeți; la 0 săgeți nu trage; săgețile se recuperează din pradă.
- A3 [T] Rostogolirea are cooldown și invulnerabilitate scurtă.
- A4 [T] Poțiunea vindecă, are cooldown și nu se consumă la viață plină.
- A5 [T] 3 sloturi de relicve; relicvele cu cost consumă esență; esența vine de la inamici învinși.
- A6 [C] Cameră izometrică ce urmărește eroul, timp real.
- A7 [M] Joystick virtual stânga, butoane dreapta, controller, safe areas.

## B. Echipament și progres
- B1 [T] Conținut minim: 8 arme melee, 5 la distanță, 6 armuri, 10 relicve, 20 rune, toate din fișiere JSON.
- B2 [T] 3 rarități (Comun, Rar, Unic), nivel de putere, efecte unice pe obiectele Unice.
- B3 [T] Fiecare nivel nou dă puncte de rune. Un obiect are între 0 și 3 sloturi de rune.
- B4 [T] Reciclarea returnează integral punctele investite și dă monede.
- B5 [T] Damage-ul respectă formula din DECISIONS.md și crește monoton cu puterea.

## C. Lume
- C1 [T] 5 zone cu paletă, camere, inamici și boss propriu.
- C2 [T] Nivelurile sunt generate din camere scrise manual; pentru minimum 500 de seed-uri ieșirea, toate vetrele, toate cuferele și toți inamicii sunt accesibili.
- C3 [T] Fiecare nivel are cel puțin un secret (perete crăpat) și cel puțin un cufăr.
- C4 [T] Minimum 12 tipuri de inamici cu comportamente diferite și minimum 5 variante elite.
- C5 [T] 5 boși, fiecare cu 3 faze care schimbă atacurile; atacurile au zonă de avertizare.
- C6 [T] 3 dificultăți × amenințare 1-6; puterea și raritatea prăzii cresc cu ele.
- C7 [T] Un bot termină misiuni întregi, de la intrare la boss, în toate zonele.

## D. Tabăra și tutorialul
- D1 [T] Fierar (întărire și reciclare), negustor cu marfă aleatorie, manechin, cufăr ascuns, hartă.
- D2 [T] Tutorial jucabil cu pași: mișcare, atac, rostogolire, arc, poțiune, relicvă; se poate termina sub 60 s și se poate sări.
- D3 [C] Capturi: tabără, luptă, boss, inventar.

## E. iPhone: prezentare
- E1 [C] Randare 3D voxel: texturi pixelate, umbre, lumini dinamice, ceață, lavă și cristale luminoase.
- E2 [C] VFX: dâre de sabie, particule cubice, explozii, fulgere, aure, raze de loot, numere de damage, zone de avertizare, hit-stop, camera shake, haptics.
- E3 [T] Bugete: instancing, numărul de particule, lumini și instanțe este limitat pe fiecare nivel de calitate.
- E4 [M] 60 fps pe telefon real.
- E5 [C] Setări: calitate, efecte reduse, volum, haptics.
- E6 [T] Sunetele și muzica sunt sintetizate din cod; fără distorsiune (vârf ≤ 1) și fără tăcere.

## F. Apple Watch
- F1 [T] Arene de 1-3 minute, maximum 4 inamici simultan, țintire și atac automat.
- F2 [T] Inamici mai lenți, damage mai mic, avertizări mai lungi decât pe telefon, la aceeași putere.
- F3 [C] Interfață proprie: atingere/tragere pentru mișcare, Digital Crown pentru acțiune, un singur buton mare.
- F4 [M] Haptics înainte de lovitură; 30 fps; consum mic.
- F5 [T] Funcționează fără telefon: evenimentele rămân salvate pe ceas până la confirmare.

## G. Progres comun
- G1 [T] Ceasul trimite evenimente cu ID unic; telefonul le aplică exact o dată.
- G2 [T] Offline, duplicate, ordine greșită, moarte pe ceas, joc simultan: nimic pierdut, nimic dublat.
- G3 [T] Moartea sau abandonul pe ceas nu scade XP, monede, obiecte.
- G4 [T] Starea nouă de la telefon confirmă evenimentele aplicate; o stare mai veche nu o suprascrie pe una nouă.
- G5 [T] Salvare atomică, versionată, cu sumă de control, backup și migrare din versiunile vechi.
- G6 [C] Doar WatchConnectivity; fără entitlements iCloud sau App Groups.

## H. Livrare
- H1 [C] CI compilează și pornește ambele aplicații în simulator și salvează capturi.
- H2 [C] IPA nesemnat cu aplicația de ceas în `Payload/Vatra.app/Watch/`.
- H3 [C] install.ps1 testat pe runner Windows: descarcă, verifică și deschide folderul `JocDungeon` de pe Desktop.
- H4 install.command pentru Mac: descarcă IPA-ul, iar cu Xcode instalat și proiectul, pe care îl deschide.
- H5 INSTALARE.md pentru începători, cu Windows primul și partea experimentală marcată.
- H6 Niciun Apple ID, parolă sau token în repo ori scripturi.

# Extinderea progresului

Criterii noi, adăugate înaintea codului. Aceleași marcaje: [T] test automat, [C] captură sau CI, [M] verificare manuală pe dispozitiv.

## I. Renașterea Jarului
- I1 [T] Disponibilă de la nivelul 30, după terminarea ultimei zone pe Flacără. Pragul stă în `rebirth.json`.
- I2 [T] Se resetează nivelul, monedele și zonele deblocate. Rămân relicvele, colecția (Codexul), secretele și exact 3 obiecte alese.
- I3 [T] Obiectele păstrate pornesc slabe și își recâștigă puterea pe măsură ce eroul găsește obiecte mai bune, fără să o depășească pe cea veche.
- I4 [T] Dă Cenușă pentru un arbore permanent: minimum 30 de noduri pe 3 ramuri (luptă, supraviețuire, noroc); fiecare nod poate fi atins și are efect.
- I5 [T/C] Fiecare renaștere schimbă jocul: reguli și inamici noi, alt aspect al eroului, altă vatră în tabără.
- I6 [C] Ecranul arată exact ce se pierde, ce rămâne și ce se primește; confirmare dublă.
- I7 [T] Copie de rezervă automată înaintea renașterii, care poate fi restaurată.
- I8 [T] Renaștere pe telefon cu ceasul offline: evenimentele vechi de pe ceas se aplică exact o dată, după regula „viața veche” (XP și monede → Cenușă, obiecte → adormite, relicve și victorii → normal).
- I9 [T] Salvările v1–v4 se deschid în v5, cu tot progresul și cu dificultățile deja deblocate.

## J. Obiecte, relicve, rune
- J1 [T] Minimum 50 de obiecte de bază și 25 de relicve (fără cele secrete), fiecare cu iconiță.
- J2 [T] Raritatea Mitic: foarte rară, cu minimum 10 obiecte ale căror efecte schimbă stilul de joc.
- J3 [T] Seturi de echipament cu bonus la 2 și la 3 piese.
- J4 [T] Minimum 45 de rune, cu 5 trepte; runele puternice apar rar.
- J5 [T] Combinații de rune: perechi care creează un efect nou, descoperit prin joc și ținut minte.
- J6 [T] Rune cu preț: foarte puternice, cu un dezavantaj scris clar pe rună.
- J7 [T] Fiecare efect folosit în date e implementat în simulare și schimbă ceva măsurabil.

## K. Zone, misiuni, dificultăți
- K1 [T/C] 10 zone, fiecare cu mecanică, inamici și boss proprii, plus aspect propriu.
- K2 [T] Minimum 100 de camere manuale.
- K3 [T] Minimum 500 de seed-uri terminabile pentru fiecare zonă.
- K4 [T] Cinci tipuri noi de misiuni, terminate de bot: supraviețuire, escortă, vânătoare de elite, labirint, doar boși.
- K5 [T] „Adâncul fără Sfârșit”: etaje infinite, tot mai grele, boss la fiecare 10, record salvat.
- K6 [T] Două dificultăți peste Infern, cu reguli noi.
- K7 [T] Riscuri alese înainte de misiune, care îmbunătățesc prada.
- K8 [T] Pe ceas: toate zonele, dificultățile, obiectele, runele și Adâncul merg în arene, cu bugetul de 4 inamici.

## L. Secrete
- L1 [T] Minimum 15 iteme secrete, fiecare cu propria cale; un test obține fiecare item prin acțiuni din joc.
- L2 [T] O zonă secretă și un boss secret.
- L3 [C] Codexul arată ce s-a găsit și siluete pentru ce lipsește, fără să spună cum se obține.
- L4 Indiciile sunt în lume (inscripții, desene, sunete), nu într-o listă. Soluțiile stau doar în SECRETE.md.

## M. Durată și echilibru
- M1 [T] Botul termină toate zonele, dificultățile și minimum 3 renașteri. Prima renaștere: 4–6 ore de joc; următoarele: 2–4 ore; povestea completă: 12–20 de ore.
- M2 [T] Fără ziduri de progres (mai mult de 40 de minute fără nimic nou) și fără combinații invincibile.
- M3 [C] Capturi pentru fiecare ecran și zonă nouă; meniurile noi încap pe iPhone 17 Pro și pe lățimea de iPhone SE.
- M4 Fără cumpărături, reclame sau timpi de așteptare.

## N. Ultra și ritmul ecranului (cererea din 29 decembrie 2026)
- [x] N1. Pe iPhone 17 Pro, calitatea Ultra folosește placa video la maximum; diferența față de Ridicată se vede dintr-o privire (capturi alăturate).
- [x] N2. 60 sau 120 de cadre pe secundă, alese în Setări, la orice calitate. Ultra și 120 merg împreună. Când iPhone-ul e în Mod consum redus, iOS limitează ecranul la 60.
- [x] N3. Rezoluția și efectele urcă atât cât are loc telefonul și coboară înainte de sacadări sau la încălzire (test).
- [x] N4. „Arată FPS” afișează cadrele reale, rezoluția și timpul plăcii video.
- [ ] N5. Ceasul rulează la rezoluția nativă și cere 60 de cadre pe secundă; vezi WATCH.md, capitolul 7.
