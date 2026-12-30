# VATRA: note de lucru

Citește PROGRESS.md întâi, apoi SPEC.md. Deciziile stau în DECISIONS.md. Textele din joc sunt în engleză; documentele, comentariile și jurnalele probelor rămân în română.

## Comenzi (Linux, prin Docker)
- Teste (rapid, optimizat): `scripts/swift.sh test -c release -Xswiftc -enable-testing --parallel` (un singur test: adaugă `--filter NumeTest`)
- Previzualizare imagini: `scripts/swift.sh run -c release vatra-tool preview out/`
- Verificarea shaderelor: `scripts/check-shaders.sh`
- Simulare echilibru: `scripts/swift.sh run -c release vatra-tool balance`

## macOS / CI
- iPhone + ceas: `xcodebuild -project App/Vatra.xcodeproj -scheme Vatra -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO`
- Workflow: `.github/workflows/ci.yml` (teste Linux, apoi build, capturi și IPA pe macOS, test install.ps1 pe Windows).

## Structură
- `Packages/VatraKit/Sources/VatraCore`: logica, fără UI. Echilibrarea e în `Resources/*.json`.
- `Packages/VatraKit/Sources/VatraVoxel`: modele, mesh-uri, compunerea cadrului, rasterizor software.
- `Packages/VatraKit/Sources/VatraAudio`: sinteză de sunet.
- `App/iPhone` (Metal + SwiftUI), `App/Shared/Ceas` (jocul de ceas, SpriteKit, folosit și de ceasul de probă de pe iPhone; vezi WATCH.md), `App/Watch` (pornirea, legătura cu telefonul, probele), `App/Shared` (comune). Fișierele noi intră automat în target.

## Reguli
- Dispozitivele care contează sunt iPhone 17 Pro și Apple Watch Series 10 (42 și 46 mm). Aspectul, verificările și optimizarea se fac pentru ele; restul modelelor nu contează.
- Nu pune valori de balans în cod. Nu importa UIKit/SwiftUI în pachet.
- Modificarea formatului de salvare cere creșterea `SaveGame.currentVersion`, migrare și test.
- Fără nume sau resurse din alte jocuri.
