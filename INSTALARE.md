# Cum instalezi VATRA

Alege după calculatorul tău:

| Ce ai | Ce primești | Cât ține | Cost |
| --- | --- | --- | --- |
| [Windows](#a-windows) | Jocul pe iPhone. Aplicația de ceas, **experimental** | 7 zile, apoi reînnoiești | 0 |
| [Mac cu Xcode](#b-mac-cu-xcode) | Jocul pe iPhone și pe ceas | 7 zile, apoi reînnoiești | 0 |
| [TestFlight](#c-testflight) | Jocul pe iPhone, fără cablu. **Nu și pe ceas** în forma de acum | până la 90 de zile pe build | 99 USD pe an |

**Ce nu a fost verificat:** jocul a fost compilat și pornit doar în simulatoarele Apple. Pașii cu un telefon și un ceas real nu au putut fi încercați de aici. Uneltele de mai jos sunt făcute de alte persoane, nu de Apple și nici de noi.

Ai nevoie de iPhone cu iOS 17 sau mai nou și, pentru ceas, de watchOS 10 sau mai nou.

## Despre Apple ID

- Niciun script din acest proiect nu îți cere Apple ID-ul sau parola. Le scrii doar în unealta de instalare sau în Xcode, ca să semneze aplicația.
- Pentru uneltele neoficiale e mai prudent un Apple ID separat, făcut special pentru asta.
- Un Apple ID gratuit are limitele puse de Apple: aplicația merge **7 zile**, cel mult **3 aplicații** instalate așa pe un dispozitiv și **10 identificatori** la 7 zile. Vatra cu ceas folosește doi identificatori.
- După 7 zile jocul nu mai pornește, dar **progresul rămâne**. Repeți instalarea peste cea veche, cu același Apple ID. Nu șterge aplicația: ștergerea ei șterge și progresul.

---

## A. Windows

### Pasul 1. Descarcă jocul

1. Apasă tasta Windows, scrie `powershell` și deschide **Windows PowerShell**.
2. Copiază comanda de mai jos, lipește-o cu clic dreapta și apasă Enter:

```powershell
irm https://raw.githubusercontent.com/seba212021-max/joc-dungeon/main/install.ps1 | iex
```

Pe Desktop apare folderul **JocDungeon**, cu fișierul `JocDungeon.ipa`. Comanda ia mereu ultima versiune care a trecut toate verificările. Are aproximativ 650 MB (grafica ceasului e pregătită dinainte), deci descărcarea și instalarea, mai ales cea pe ceas, durează mai mult decât la versiunile vechi.

**Vrei și tot codul, nu doar jocul?** Fă un folder gol oriunde pe PC și rulează comanda aceasta. Îți cere folderul: îl tragi cu mouse-ul în fereastră și apeși Enter.

```powershell
irm https://raw.githubusercontent.com/seba212021-max/joc-dungeon/main/pc.ps1 | iex
```

În folder apar `Joc` (fișierul `JocDungeon.ipa`), `Proiect` (tot codul, cu imaginile ceasului), `CITESTE.txt` (pe scurt, instalarea pe telefon și pe ceas) și legătura „Pasii urmatori”. Dacă vrei să pui jocul într-o aplicație cu mai multe jocuri, citește `Proiect\INTEGRARE.md`. Comanda nu scrie peste nimic: dacă folderul nu e gol, se oprește. Îți trebuie 2 GB liberi.

### Pasul 2. Pregătește PC-ul și telefonul

1. Instalează **Apple Devices** din Microsoft Store (sau iTunes). De aici vine legătura prin cablu.
2. Conectează iPhone-ul prin cablu, deblochează-l și apasă **Ai încredere** (Trust).

### Pasul 3, varianta 1: doar iPhone

Cea mai simplă variantă, cu [iPASide](https://github.com/pwnapplehat/iPASide/releases/latest) (gratuit, cod deschis).

1. Descarcă fișierul `iPASide-Setup-…-x64.exe` și instalează-l. Windows poate avertiza că aplicația nu e semnată.
2. Conectează-te cu Apple ID-ul și scrie codul primit de la Apple.
3. Trage `JocDungeon.ipa` în fereastră și apasă **Sideload to iPhone**.
4. Continuă cu [Pasul 4](#pasul-4-pornește-jocul).

iPASide scoate aplicația de ceas dacă nu alegi altceva în opțiunile avansate, iar autorii nu spun că ar instala-o pe ceas. Pentru ceas folosește varianta 2.

### Pasul 3, varianta 2: iPhone și Apple Watch (EXPERIMENTAL)

> **Experimental.** Folosește [WatchBridge](https://github.com/AdminZachary/WatchBridge), un proiect neoficial al comunității. Autorul spune că a încercat drumul complet pe dispozitive reale, dar și că fiecare combinație de iOS și watchOS trebuie testată. Noi nu am putut încerca. Codul lui ține cont de conturile gratuite (7 zile, 3 aplicații), dar autorul nu spune clar că a încercat ceasul cu un astfel de cont. Am citit codul: structura și identificatorii jocului trec de verificările lui, iar transferul pe ceas nu are o limită de mărime sau de timp total. Dacă nu merge, jocul de pe iPhone rămâne întreg și fără ceas.

Îți trebuie Windows 10 (22H2) sau Windows 11, un cablu și **un singur** Apple Watch asociat cu iPhone-ul.

**Înainte să începi, ca transferul să meargă repede:**

- Ține iPhone-ul pe cablu, nu pe Wi-Fi: programul renunță la copierea prin Wi-Fi pe iPhone după 5 minute.
- Pornește Wi-Fi pe iPhone și pe ceas, în aceeași rețea. Aplicația de ceas are 334 MB. La autor, 200 MB au durat puțin peste 2 minute prin Wi-Fi și 14 minute prin Bluetooth; pentru noi înseamnă cam 4 minute sau cam 25 de minute.
- Pune ceasul pe încărcător, deblocat și lângă iPhone, și lasă-l așa până la final.
- Ai nevoie de cel puțin 2 GB liberi pe iPhone și 1 GB pe ceas.

1. Din [pagina de versiuni](https://github.com/AdminZachary/WatchBridge/releases/latest) descarcă `watchbridge-windows.zip`. Dezarhivează-l și pornește `WatchBridge.exe`. Programul nu e semnat, deci Windows poate avertiza.
2. Conectează iPhone-ul prin cablu și alege-l în program.
3. Asociază ceasul din program și confirmă pe ceas că ai încredere. Cere apoi activarea comutatorului **Developer Mode**.
4. Pe ceas: **Configurări > Intimitate și securitate > Mod dezvoltator** (Settings > Privacy & Security > Developer Mode). Pornește-l, repornește ceasul și confirmă.
5. În program apasă **Check again**.
6. Conectează-te cu Apple ID-ul, alege `JocDungeon.ipa` (din folderul `JocDungeon` de pe Desktop sau din `Joc`, dacă ai pus și codul) și pornește semnarea și instalarea. Programul pune întâi jocul pe iPhone, apoi aplicația pe ceas.
7. Continuă cu Pasul 4, apoi deschide **Vatra** pe ceas.

Dacă programul spune că rezultatul nu e confirmat, uită-te întâi pe ceas: jocul poate fi deja instalat. Reînnoirea automată din program e doar pentru iPhone. La 7 zile repeți pasul 6 pentru ceas, fără să ștergi jocul.

**Sideloadly** e o altă unealtă cunoscută pentru Windows. Am găsit relatări că scoate aplicația de ceas la instalare și nu i-am putut verifica pagina oficială, deci nu o recomandăm pentru ceas.

### Pasul 4. Pornește jocul

1. Pe iPhone: **Configurări > General > VPN și gestionare dispozitiv**. Apasă pe Apple ID-ul tău, apoi **Ai încredere**.
2. Tot pe iPhone: **Configurări > Intimitate și securitate > Mod dezvoltator**. Pornește-l, repornește telefonul și confirmă.
3. Deschide **Vatra**.

---

## B. Mac cu Xcode

Calea oficială Apple și cea mai sigură pentru ceas.

1. Instalează **Xcode** din App Store (gratuit, descărcare mare) și deschide-l o dată. Instalează componentele cerute, inclusiv cele pentru watchOS.
2. Deschide **Terminal** și rulează:

```bash
curl -fsSL https://raw.githubusercontent.com/seba212021-max/joc-dungeon/main/install.command | bash
```

Comanda pune fișierul IPA și proiectul în folderul **JocDungeon** de pe Desktop și deschide proiectul în Xcode.

3. În Xcode: **Settings > Accounts**, adaugă Apple ID-ul tău.
4. Apasă pe **Vatra** în stânga sus, apoi tabul **Signing & Capabilities**. La **Team** alege numele tău, întâi pentru ținta `Vatra`, apoi pentru `VatraWatch`.
5. Dacă Xcode spune că identificatorul e deja folosit: alege proiectul **Vatra** (nu ținta), tabul **Build Settings**, caută `VATRA_ID` și scrie ceva doar al tău, de exemplu `ro.numeletau.vatra`.
6. Pornește **Mod dezvoltator** pe iPhone și pe ceas (**Configurări > Intimitate și securitate**) și repornește-le.
7. Conectează iPhone-ul prin cablu, alege-l în bara de sus, lângă `Vatra`, și apasă ▶.
8. Pentru ceas: alege schema `VatraWatch` și ceasul tău, apoi ▶. Poți încerca și din aplicația **Watch** de pe iPhone, la aplicațiile disponibile.
9. Dacă telefonul cere încredere în dezvoltator, fă [Pasul 4](#pasul-4-pornește-jocul) de la Windows.

Cu Apple ID gratuit, după 7 zile conectezi din nou telefonul și apeși iar ▶.

---

## C. TestFlight

Cea mai comodă variantă pentru folosire lungă și pentru prieteni, dar cere **Apple Developer Program: [99 USD pe an](https://developer.apple.com/programs/whats-included/)** și un Mac cu Xcode pentru încărcare.

1. Înscrie-te în program și creează aplicația în App Store Connect, cu identificatorul tău (`VATRA_ID`, vezi B5).
2. În Xcode: **Product > Archive**, apoi **Distribute App > TestFlight**.
3. Instalează aplicația **TestFlight** pe iPhone și acceptă invitația.

**Pentru ceas nu merge acum:** Apple primește în App Store Connect doar aplicații de ceas [sub 75 MB](https://developer.apple.com/help/app-store-connect/reference/maximum-build-file-sizes/), iar a noastră are 334 MB, din cauza graficii pregătite dinainte. Ar trebui făcută o variantă mai mică. Instalarea prin cablu (A și B) nu trece prin această limită.

Un build TestFlight expiră după 90 de zile. Poți invita până la 100 de colegi din echipă și [până la 10.000 de testeri externi](https://developer.apple.com/testflight/). Pentru cei externi, Apple verifică întâi primul build.

---

## Probleme frecvente

| Ce vezi | Ce faci |
| --- | --- |
| „Nu am putut descărca jocul” | Verifică internetul și rulează din nou comanda. |
| Unealta nu vede iPhone-ul | Deblochează-l, apasă **Ai încredere**, pornește Apple Devices, încearcă alt cablu sau alt port. |
| „Dezvoltator nesigur” (Untrusted Developer) | Pasul 4, punctul 1. |
| Jocul nu mai pornește după o săptămână | Au trecut cele 7 zile. Reinstalează peste, fără să ștergi aplicația. |
| Eroare despre App ID-uri sau numărul de aplicații | Ai atins limita contului gratuit. Șterge o altă aplicație instalată așa sau așteaptă 7 zile. |
| Progresul de pe ceas nu apare pe telefon | Deschide jocul pe ambele, cu telefonul aproape. Câștigurile rămân salvate pe ceas până le confirmă telefonul. |

## Surse, verificate pe 28 decembrie 2026 (WatchBridge și limita pentru ceas: 2 ianuarie 2027)

- [WatchBridge: cerințe, pași, limite](https://github.com/AdminZachary/WatchBridge) (versiunea 0.1.10 din cod; [transferul pe ceas, cu duratele măsurate](https://github.com/AdminZachary/WatchBridge/blob/main/docs/watch-install-transfer.md))
- [iPASide: cerințe, pași, limite, aplicații de ceas](https://github.com/pwnapplehat/iPASide) (versiunea 1.3.0)
- [Apple: ce poate face un cont gratuit](https://developer.apple.com/support/compare-memberships/)
- [Apple: costul programului](https://developer.apple.com/programs/whats-included/) și [TestFlight](https://developer.apple.com/testflight/)

Nu am putut deschide documentele Apple despre Mod dezvoltator și despre expirarea de 90 de zile din TestFlight. Pașii și cifra vin din alte ghiduri sau din practica obișnuită, iar numele meniurilor pot diferi puțin după versiune.
