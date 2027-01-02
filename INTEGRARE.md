# VATRA într-o aplicație cu mai multe jocuri

Pentru cine pune jocul de ceas din acest proiect lângă alte jocuri, într-o singură aplicație cu meniu. Notele spun ce e în cod acum; îmbinarea în sine nu a fost încercată aici.

## Ce se ia

| Din proiect | La ce folosește |
| --- | --- |
| `Packages/VatraKit` | pachet Swift local, cu produsele `VatraCore`, `VatraVoxel`, `VatraAudio`; se adaugă întreg |
| `App/Shared` | tot jocul de ceas (`Ceas/`) și ce are comun cu telefonul |
| `App/Shared/Ceas/Atlas` | 110 fișiere `.vatra`, cam 325 MB: imaginile gata desenate. Nu sunt în git; `pc.ps1` le pune la loc |
| `App/Watch/WatchLink.swift`, `WatchAuto.swift` | legătura cu telefonul și probele automate; `WatchGame` le folosește pe amândouă pe ceas |
| `App/Watch/VatraWatchApp.swift` | **doar ca exemplu** de pornire; are `@main`, iar o aplicație are voie unul singur |

Cerințe: watchOS 10, Swift 5 ca mod de limbaj, Xcode 26 (CI-ul folosește 26.6).

## Cum se pornește

```swift
@StateObject private var game = WatchGame()
WatchRoot().environmentObject(game)
```

- `WatchGame()` se face când jucătorul alege VATRA, nu la pornirea meniului: la creare citește salvarea, pornește sunetul, legătura cu telefonul și pregătirea eroului.
- Înainte de primul ecran se încarcă `ModelLibrary.shared` în fundal, ca în `VatraWatchApp.swift`. Altfel prima deschidere stă pe loc.
- Aplicația activă: `game.wake()`. Fundal sau ieșire spre meniu: `game.sleep()`, care pune lupta pe pauză și așteaptă scrierea salvării.
- VATRA nu are un buton „înapoi la meniul cu jocuri”. Trebuie adăugat de aplicația gazdă, de exemplu în `MenuView`.

## Ce se poate ciocni

- **Numele din cod.** `Input`, `Art`, `Symbol`, `Meter`, `Pager`, `MenuView`, `Font.chunky` și altele sunt scurte și pot exista și în alt joc. Cel mai sigur: fiecare joc în ținta lui de tip framework sau în pachetul lui, cu un singur ecran public. Dacă `App/Shared/Ceas` ajunge în alt modul, `WatchGame` și `WatchRoot` trebuie făcute `public`.
- **Imaginile.** `ArenaSheets.file` le caută în `Bundle.main`. Trebuie copiate în aplicația finală sau schimbat acel rând. Numele încep cu `foaie-` și `scena-`. Fără ele jocul merge, dar desenează totul pe loc, mult mai încet.
- **Salvarea.** Fișierul stă în `Application Support/Vatra`, sub numele `ceas`. Alegerile stau în `UserDefaults.standard`, cu chei scurte: `optiuni`, `antrenor`, `zona`, `dificultate`, `mod`, `iesire`, `etaj-start`. Alt joc nu are voie să folosească aceleași chei; mai sigur e un `UserDefaults(suiteName:)` pentru fiecare joc, schimbat în `WatchGame.init`.
- **Legătura cu telefonul.** `WCSession` are un singur delegat pe toată aplicația, iar `WatchLink` se pune pe el însuși. Cu mai multe jocuri e nevoie de un singur delegat comun, care împarte mesajele. Cele ale VATREI au cheile `salvare` și `evenimente`. „Starea” (`updateApplicationContext`) e și ea una singură: un joc o suprascrie pe a celuilalt.
- **Progresul.** Salvarea oficială e pe iPhone. Fără partea de telefon, ceasul se joacă, dar câștigurile așteaptă la nesfârșit confirmarea. Partea de telefon e în `App/iPhone/PhoneLink.swift`.
- **Identificatorul.** O aplicație cu alt identificator nu vede salvarea celei vechi de pe ceas. Progresul vine de la telefon doar dacă aplicația de iPhone rămâne aceeași (`ro.vatra.joc`).
- **Memoria.** `ArenaSheets.shared` rămâne în viață după luptă și poate ține până la 110 MB. La ieșirea spre meniul cu jocuri: `ArenaSheets.shared.keep(only: [])`, apoi se renunță la `WatchGame`.
- **Ecranul.** Lupta ocupă tot ecranul, iar tragerile cu degetul sunt ale jocului. Nu o pune într-un `TabView` cu pagini sau sub un gest de întoarcere: le-ar fura.
- **Ceasul de probă de pe iPhone** folosește aceleași fișiere din `App/Shared/Ceas`, deci orice schimbare se vede și acolo.

## Fără Mac

Nici acest proiect nu se compilează pe Windows: îl face GitHub Actions, pe un Mac al lor. `.github/workflows/ci.yml` are toți pașii, iar jobul `ipa` arată cum iese un IPA nesemnat cu aplicația de ceas înăuntru. Jobul `atlas` redesenează imaginile pe Linux.

WatchBridge cere ca IPA-ul să aibă și aplicația de iPhone, și pe cea de ceas în `Watch/`. Identificatorul celei de ceas trebuie să înceapă cu al celei de iPhone, iar `WKCompanionAppBundleIdentifier` să fie exact al ei.

Mărimile se adună: VATRA aduce 334 MB pe ceas. La instalarea prin cablu doar durează mai mult; în App Store Connect aplicațiile de ceas trebuie să fie sub 75 MB.
