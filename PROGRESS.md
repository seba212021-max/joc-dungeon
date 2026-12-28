# Stadiu
- [x] 1. SPEC.md, CLAUDE.md, schelet
- [x] 2. CI verde cu ambele aplicații goale
- [x] 3a. Logica jocului completă (toate zonele, boșii, ceasul, sincronizarea), testată
- [x] 3b. Motor voxel comun, sunet și muzică sintetizate, previzualizare pe Linux
- [ ] 3c. Aplicația iPhone (`App/iPhone`): scrisă, în curs de compilare și verificare pe capturi
- [ ] 4. Aplicația de ceas (`App/Watch`) și sincronizarea: scrisă, în curs de compilare și verificare pe capturi
- [ ] 5. Livrare: `install.ps1`, `install.command`, INSTALARE.md scrise; publicarea și testele pe Windows și Mac rulează în CI
- [ ] 6. Audit față de SPEC.md și reparații

## Cum se verifică
- CI pune capturile pe ramura `capturi` (`git fetch origin capturi && git show origin/capturi:iphone-01-tabara.png > a.png`).
- Scenele de captură: argumentul `-demo` (iPhone: titlu, tabara, lupta, boss, inventar, fierar, negustor, harta, setari, pauza, rezultat; ceas: meniu, arena, arena2, echipament, rezultat).

## Enchanted Redesign (vezi ART.md)
- [x] E1. Lupta din Galerii și HUD-ul nou: în cod, previzualizate local; de confirmat pe capturile din CI
- [ ] E2. Lume, materiale, lumină: scrise pentru toate zonele, de finisat după capturi
- [ ] E3. Personaje, arme, VFX: scrise, de finisat după capturi
  - Finisat local după 65e1881: tabăra evoluează (rune și ghirlande), boșii rămân vizibili la schimbarea fazei, Ocna mai închisă, efectele elementare vizibile în capturi; de confirmat pe următoarele capturi
- [ ] E4. Meniuri: toate rescrise (erou 3D, fierar cu forjare, negustor, harta adâncurilor, titlu, încărcare, setări, pauză, rezultat); de confirmat pe capturi
- [ ] E5. Ceasul: arena, avertizările, meniul pe o pagină, echipamentul și rezultatul rescrise; de confirmat pe capturi
- [ ] E6. Optimizare, comparația finală, build publicat

Capturile „înainte” sunt din commitul 1d4a8bd. Previzualizare HUD: `vatra-tool ui <dosar> <lățime> <înălțime> <dreapta> <jos>`. Scenele din meniuri: `vatra-tool vitrina <dosar>`; harta: `vatra-tool harta <fișier> <lățime> <înălțime>`; arena de ceas: `vatra-tool watch <fișier> <zonă>`.

## Extinderea progresului (ramura `extindere`, criteriile I-M din SPEC.md)
- [x] X1. Renașterea Jarului: logică, salvare v5, arbore cu 36 de noduri, regula pentru ceas, ecrane, aspectul eroului și al vetrei; teste în `RebirthTests`. Ecranele sunt verificate doar ca sintaxă: de confirmat pe Mac (scenele 29-32)
- [x] X2. 51 de obiecte, 28 de relicve, 13 obiecte Mitice, 10 seturi, 53 de rune cu 5 trepte, 16 combinații, rune cu preț; teste în `GearTests`. Ecranele (scenele 33-34) de confirmat pe Mac
- [ ] X3. Zone, camere, misiuni, Adâncul, dificultăți, riscuri
- [ ] X4. Secrete și Codex (lista doar în SECRETE.md)
- [ ] X5. Balans cu botul pe toată cariera, seed-uri, capturi, build

Previzualizare: `relicva-<id>:zona`, `echip-<obiect>-<obiect>:zona` = luptă cu acel echipament, `tabara:viata4` = tabăra în a patra viață, `viata:forja` = luptă în a cincea viață.
