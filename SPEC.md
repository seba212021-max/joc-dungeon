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
