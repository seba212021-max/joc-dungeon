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
