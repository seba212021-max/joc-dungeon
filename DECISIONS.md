# Decizii

| Decizie | De ce |
|---|---|
| **Numele**: VATRA, eroul Iscar, 5 zone subterane cu nume și creaturi inventate | Originalitate; limba jocului a fost româna până la build-ul 60, apoi engleza |
| **iPhone: Metal scris de mână**, prin MTKView | SceneKit e deprecat pe toate platformele din iOS 26 (documentația Apple). RealityKit ar limita controlul asupra luminilor și al instancing-ului. Un singur format de vârf și un singur tip de instanță acoperă tot jocul |
| **Shaderele se compilează la pornire**, din text | Xcode 26 cere descărcarea separată a uneltelor Metal pentru fișiere `.metal`; așa proiectul se deschide direct |
| **Ceas: SpriteKit + sprite-uri redate din aceleași modele voxel** | Metal și RealityKit nu există pe watchOS, SceneKit e deprecat. Sprite-urile gata redate consumă puțin |
| **Rasterizor software în pachetul comun** | Produce sprite-urile ceasului, iconițele obiectelor și previzualizări pe Linux, fără Mac |
| **Xcode 26.6 pe `macos-26`**, minimum iOS 17 și watchOS 10 | Versiunea stabilă implicită a runnerului; SpriteKit are `introducedAt` watchOS 10 în documentația actuală |
| **Simulare deterministă, separată de prezentare** | Se testează pe Linux; un bot joacă sute de misiuni pentru verificare și echilibrare |
| **Formula de damage**: `bază × 1,07^(putere-1) × raritate × combo × (1 + bonusuri) × critic` | O singură scară pentru obiecte și inamici |
| **Punctele de rune libere nu se salvează**, ci se calculează: câștigate − investite | Reciclarea le returnează integral prin construcție; nu se pot pierde sau dubla la sincronizare |
| **Sincronizare prin adunări** cu ID `dispozitiv#număr` | Ordinea și duplicatele nu contează |
| **Cheltuieli simultane pe ambele**: soldul poate coborî sub zero | Alternativa ar fi pierderea unui obiect sau monede gratuite. Datoria se acoperă din câștigurile următoare |
| **3 reveniri pe misiune** pe telefon; prada rămâne și la eșec | Presiune fără pedeapsă |
| **Ușurința pe ceas** vine din `watch.json`, nu din cod separat | Aceeași simulare, alte valori |
| **Repo public** | Minute macOS gratuite și descărcare fără autentificare |
| **Controale desenate în UIKit**, meniuri în SwiftUI | Atingeri simultane citite direct, fără întârzierea gesturilor SwiftUI |
| **Fundalul arenei de pe ceas se randează o singură dată**, sprite-urile înainte de luptă | În timpul luptei ceasul doar mută imagini, la 30 fps |
| **Pe ceas: atingere = mergi acolo, tragere = joystick**; poțiunea se bea singură | Un singur buton mare, ales din coroană |
| **XP-ul și monedele de pe ceas se trimit în pachete** (cel mult la 15 s), obiectele imediat | Mai puține mesaje și baterie, fără pierderi la închidere |
| **Build-ul se publică în GitHub Releases** numai după teste și capturi | Scripturile iau mereu ultimul build reușit, cu sumă SHA-256 |
| **`VATRA_ID`** într-un singur loc în proiect | Cine semnează cu alt Apple ID schimbă un singur câmp |
| **Ceasul primește o stare nouă doar după ce telefonul a scris-o pe disc**, iar evenimentele pleacă de pe ceas doar după ce sunt salvate | O închidere bruscă nu poate pierde câștiguri deja „confirmate” și nu poate refolosi un număr de eveniment |
| **Copia de rezervă încărcată primește o revizie mult mai mare** | Altfel ceasul ar respinge-o ca fiind mai veche |
| **Salvare făcută de o versiune mai nouă = mod fără salvare** | Mai bine nu se salvează nimic decât să se strice progresul |
| **Meniurile iPhone au propriul `Button`** care se înscrie pentru controller | iOS nu dă navigare cu controllerul în meniurile SwiftUI; așa niciun ecran nu trebuie modificat |
| **Texturi 32×32 color**, 35 de materiale × 3 variante, cu relief și luciu, generate la pornire | Cerința redesignului; două rețele de texturi în loc de una, circa 1,1 MB cu tot cu mipmap-uri |
| **Bugete mărite**: 60 000 de vârfuri de efecte (cercuri runice, dâre în straturi), 210 000 de triunghiuri pe harta unei zone | Relief și decor real în locul cuburilor goale; doar bucățile din cadru se desenează. De măsurat pe telefon |
| **Contur prin fețe din spate umflate**, numai la personaje | Le separă de fundal și pe ceas, fără un post-proces pe tot ecranul |
| **Decorul taberei ocupă loc** (cort, atelier) | Altfel eroul ar trece prin el; misiunile nu se schimbă |
| **Interfața e desenată din cod** (`UIArt`, `Symbols`): 1 pixel = 1 punct, aceeași piatră și bronz ca în lume | Un singur stil pe telefon și ceas, fără simboluri Apple și fără fișiere imagine |
| **Așezarea butoanelor stă în pachet** (`HUDLayout`) | Un test verifică pe Linux că nu se ating și au minimum 44 pt, inclusiv pe iPhone SE |
| **Shaderele se verifică pe Linux** cu `scripts/check-shaders.sh` | Prinde greșelile de tip în secunde, nu după o oră de CI |
| **Scena din meniuri** (`Showcase`) trece prin același motor ca jocul | Eroul de pe piedestal, fierarul și negustorul au aceeași lumină și aceleași materiale; lumea nu se mai desenează cât e deschis meniul |
| **Avertizările de pe ceas** se desenează cu funcția shaderului de pe telefon (`Sprites.telegraph`), în 8 trepte de umplere păstrate în memorie | Același simbol pe ambele ecrane; fiecare treaptă se calculează o singură dată |
| **Podeaua arenei de pe ceas are contrast redus**, iar camera nu iese din fundal | Personajele ies în față; nu mai apare banda goală de jos |
- Bara bossului stă jos, între joystick și butoane: sus acoperea capul bossului pe iPhone SE.
- Capturile din CI folosesc un singur simulator o dată: trei deodată blocau lansările.
- Jucătorul a cerut explicit doar iPhone 17 Pro și Apple Watch Series 10. Capturile pe iPhone SE au fost scoase; ceasul se verifică pe Series 10, 46 și 42 mm.

## Extinderea progresului

| Decizie | De ce |
|---|---|
| **Renașterea la nivelul 30**, nu 50 | Cererea avea ambele valori; ultima regulă scrisă, cu ținta de 4-6 ore, spune 30 |
| **Toate bonusurile trec prin aceeași listă de efecte** (`FX`): arbore, rune, obiecte unice | Un singur loc unde se adună și se testează; niciun caz special în luptă |
| **Cenușa liberă se calculează** (câștigată − investită) și se poate reașeza oricând | La fel ca punctele de rune: nu se poate pierde sau dubla |
| **Obiectele păstrate „adorm”**: pornesc de la puterea 3 și urmează cel mai bun obiect găsit în viața nouă, până la puterea veche | Le recâștigi jucând; începutul rămâne provocator |
| **Regula „viața veche”** pentru ceas: fiecare eveniment ține minte în ce viață s-a întâmplat. Dacă telefonul a renăscut între timp, XP-ul și monedele devin Cenușă, obiectele intră adormite, relicvele, victoriile și recordurile se adună normal | Nimic pierdut, nimic dublat, iar viața nouă nu începe cu nivelul vechi |
| **Renașterea se face doar pe telefon** | Telefonul deține salvarea oficială; ceasul arată viața și Cenușa |
| **Fără copie de siguranță verificată nu se renaște**; copia stă separat și se pune la loc din Setări | Salvările obișnuite nu o pot suprascrie |
| **Ecranul și renașterea folosesc aceeași funcție**, verificată de test | Ce scrie pe ecran este exact ce se întâmplă |
| **Dificultățile deblocate înainte de actualizare rămân deschise** (`legacyDifficulty`) | Zonele noi nu iau înapoi ce era câștigat |
| **Build-ul se publică numai din `main`** | Ramura `extindere` se poate verifica pe Mac fără să ajungă la install.ps1 |
| **Mitic numai de la Flacără în sus**, în jur de 1 obiect din câteva sute; cere o variantă scrisă de mână | Raritatea schimbă stilul de joc, nu doar cifrele |
| **Treapta 4 cere obiect Unic, treapta 5 cere Mitic** | Obiectele rare rămân dorite și după ce runele obișnuite sunt pline |
| **Combinațiile se declanșează și înainte de a fi descoperite**; numele și explicația apar la prima folosire în luptă | Se descoperă jucând, nu citind o listă |
| **Prețul runelor stă în aceleași date ca efectul** și apare cu roșu pe rună | Jucătorul vede dezavantajul înainte să plătească |
| **Prețul de sânge nu poate omorî eroul** | O apăsare de buton nu trebuie să încheie misiunea |
| **Mecanica zonei lovește și dușmanii** (daune × 1,4), cu semn portocaliu propriu | Devine o unealtă, nu doar o pedeapsă |
| **Fiecare zonă are camerele, bossul și muzica ei**, iar camerele comune sunt folosite doar ca umplutură | Zonele nu sunt aceeași hartă cu altă culoare |
| **Tipurile de misiuni se deschid după câte zone au fost terminate vreodată** și rămân deschise după renaștere | O viață nouă nu ia înapoi varietatea |
| **Numai Drumul deblochează zona următoare** | Labirintul sau vânătoarea nu pot sări peste boși |
| **Riscuri: cel mult 3 deodată** | Suma lor rămâne un pariu, nu o fermă de pradă |
| **În Adânc, etajul următor pornește cu viața, săgețile și prada curente**; începutul se alege din 10 în 10 | Coborârea e o singură luptă lungă, iar recordul nu cere reluarea de la zero |
| **Pe ceas, Adâncul se joacă pe etaje scurte de arenă**; recordul se trimite ca „cel mai adânc etaj” | Două recorduri făcute offline nu se bat cap în cap |
| **Văpaie și Beznă aduc reguli** (umbre care se ridică, scuturi, lumină care scade, dușmani grăbiți), nu doar cifre | Cerința cere reguli noi |
| **Obiectul secret are mereu același ID** (`secret-<id>`), iar însemnarea din Codex e o mulțime | Găsit pe telefon și pe ceas, offline, rămâne unul singur, fără nicio regulă specială |
| **Obiectele secrete nu se reciclează și trec prin renaștere în afara celor 3 alese** | Un secret găsit nu se poate pierde din greșeală |
| **Zona ascunsă nu apare pe hartă**; se intră prin stela din tabără, după 7 secrete, cu dificultatea aleasă după puterea eroului | Locul ei e parte din secret |
| **O stelă pe misiune, într-un loc liniștit**, cu un indiciu ales mai des din zona curentă | Indiciile stau în lume, iar cine joacă o zonă află întâi despre ea |
| **Codexul arată siluete, niciodată calea** | Cerința cere indicii în lume, nu o listă |
| **Condițiile urmăresc doar faptele eroului**: dușmanii uciși de zonă sau de ei înșiși nu se pun | Un secret nu se pierde din întâmplare |
| **În labirint, vetrele se aprind și cu paznicii în viață** | Labirintul e despre drum; se poate trece și pe furiș |
| **Săgeata de drum alege doar puncte spre care se poate merge drept** | Un colț de zid oprea jucătorul care o urma întocmai |
| „Povestea completă” = 3 renașteri și toate cele 10 zone pe toate cele 5 dificultăți | E tot ce are un capăt; Adâncul e fără sfârșit și nu se numără |
| Durata se măsoară cu un jucător simulat: timpul misiunii ×1,5, plus 60 s de tabără între misiuni | Botul nu explorează și nu citește; un om da. Ținta e verificată de `CareerTests` |
| XP mai greu (baza 185), relicve mai rare, iar raritatea aduce mai puțină putere | Prima renaștere venea după 2 ore, în loc de 4-6 |
| La trecerea la versiunea 5 a salvării, XP-ul se recalculează pe curba nouă | Nivelul, drumul spre următorul și punctele de rune rămân cele de dinainte |
| Negustorul și cuferele din tabără nu trec de cel mai greu loc terminat în viața aceasta (+1) | Banii săreau peste zone: marfa creștea cu echipamentul, iar echipamentul cu marfa |
| Furtul de viață are o rezervă: cel mult 8% deodată și 3,5% pe secundă | Armele largi cu Foame refăceau toată viața la fiecare lovitură |
| Botul poate juca și în aplicație, dar numai cu argumentul de lansare `-auto` | Lasă CI-ul să treacă prin ecranele, salvarea și sincronizarea adevărate; pe telefon nu se poate porni din joc |
| Ceasul trimite câștigurile pe trei căi: coada sistemului, mesaj direct și „starea” ceasului; cât aplicația e deschisă, reîncearcă la 15 secunde | Fiecare eveniment are număr unic, deci dublurile nu contează; o cale blocată nu mai ține progresul pe loc. În plus, pleacă doar ce e deja sigur pe discul ceasului |
| Limita de triunghiuri a unei hărți în test: 250 000 | Zonele mari (Ghețarul, camerele secrete) au 240 000; ecranul desenează doar bucățile vizibile |
| **Pe ceas, eroul nu lovește cât merge**; ridici degetul și atacă singur | O alegere clară cu un singur deget: ori te miști, ori lovești. Înainte se putea alerga în cerc, lovind |
| **O atingere rapidă e mereu o comandă**: sub 0,28 s e glisare sau relicvă, după cât s-a mutat degetul | O comandă înghițită fără semn e cel mai supărător lucru pe un ecran mic |
| **Codul de ceas stă în `App/Shared/Ceas`** și intră în ambele aplicații; doar pornirea, sincronizarea și probele rămân în `App/Watch` | Ceasul de probă de pe iPhone e chiar aplicația de ceas, nu o copie |
| **Ceasul de probă primește o copie a progresului** și nu scrie nici fișiere, nici evenimente | Testele nu schimbă progresul real |
| **Pauza e o atingere în colțul din stânga sus** | În dreapta sus e ora sistemului; restul ecranului rămâne liber pentru gesturi |
| **Al doilea deget e oprit din start** | Apple nu spune ce ceasuri îl raportează; pagina „Gesturi” arată pe loc dacă ceasul tău îl vede |
| **Ceasul cere 60 de cadre din start**; scad întâi efectele, abia la urmă cadrele | Atât arată ecranul lui Series 10; ținta de 30 din prima cerere a fost ridicată de utilizator |
| **Imaginile ceasului se desenează la build**, într-un job de CI cu memorie de la o rulare la alta | Pe ceas ar dura zeci de secunde; așa intrarea în luptă rămâne scurtă. Mărimea lor: vezi rândul următor |
| **Fiecare cadru e strâns separat, la rezoluția nativă și la calitate mare: culori JPEG, opacitate fără pierderi**; memoria are o limită care urmează ce mai dă sistemul (28–110 MB) | Utilizatorul are loc pe ceas, deci spațiul nu se drămuiește; paginile întregi, necomprimate, cereau însă sute de MB de memorie în luptele cu boși. WebP ar fi ocupat aproape jumătate, dar watchOS nu îl citește (probat în simulator), iar cadrele lipseau fără nicio eroare |
| **Shaderele ceasului scriu `gl_FragColor` o singură dată, fără `return`, iar lămpile stau câte patru în matrice** | SpriteKit traduce altfel `return` și are loc pentru 31 de valori; peste ele shaderul nu se compilează, iar imaginea se desenează simplă, fără eroare. `scripts/check-spritekit.swift` le rulează în SpriteKit adevărat, un test verifică regulile, iar capturile din CI pică dacă jurnalul are asemenea erori |
| **Cel mult 220 de lucruri pe un cadru de ceas** (`WatchDirector.most`) | SpriteKit pornește cu loc pentru 10 imagini cu valori proprii și îl tot mărește. `jet_buffer_pool::resize` notează mărimea nouă, dar nu mărește memoria dacă placa grafică o folosește încă; valorile se scriu peste margine și aplicația se închide, rar, în luptele aglomerate (văzut în raportul de închidere și în codul dezasamblat). De aceea primele cadre desenează sub podea 260 de puncte și apoi câte o imagine cu fiecare shader: memoria crește o singură dată, înainte de luptă, peste limita de 220. Peste limită pleacă întâi praful, apoi scânteile, cuburile și luminile; personajele, avertizările și cifrele rămân. Testul `testCrowdedFramesStayUnderTheSpriteLimit` păzește limita |
| Matricele lămpilor se creează într-o funcție care primește numele ca parametru și nu se topește în locul apelului | Cu câte o închidere în fiecare listă, compilatorul Swift (Release) le contopea: lista culorilor ieșea cu numele lămpilor, iar podeaua rămânea fără lumină. Găsit rulând aplicația adevărată cu mai multe variante; bănuiala că SpriteKit aruncă valorile egale a fost infirmată |
| Pe ceas se alege între **Performanță** (60) și **Calitate** (30); Calitate schimbă felul luminii, nu doar cantitatea | La 30 de cadre fiecare are timp dublu: umbre vii, reflexii, margini luminate. Cu doar câteva lămpi în plus diferența abia se vedea |
| Calitate are lumină ambientală mai mică și torța eroului mai caldă | Cu lumina ambientală de la Performanță, umbrele se spălau și cele două moduri păreau la fel |
| Provocarea zilei alege prima zonă a zilei pe care o poate duce eroul | Amenințarea era calculată pentru altă zonă și uneori ieșea imposibilă |
| Bălțile de pe Ultra oglindesc întuneric, torțe și vrăji, nu cerul | Un cer uniform spăla piatra; așa se vede dintr-o privire că podeaua e udă |
| Trei arene pe zonă, nu una la fiecare luptă | Fiecare are fundalul ei pregătit; dușmanii și valurile rămân la întâmplare |
| **Ultra la 120 folosește mai puține probe** decât la 60, dar urcă singur la toate dacă placa video are loc | Un cadru are jumătate din timp; efectele rămân aceleași, ca imaginea să nu se schimbe la comutare |
| Telefoanele de clasa iPhone 15 Pro sau mai noi pornesc pe Ultra, 60 | Cine avea Ridicată primește Ultra; restul setărilor se păstrează |
| Rasterizorul de pe Linux nu desenează Ultra | Previzualizările verifică forma și culorile; Ultra se verifică pe capturile din simulator |
| **Salvarea trece la versiunea 6**: se ține minte când au fost alese relicvele | Telefonul și ceasul pot schimba amândouă relicvele; câștigă ultima alegere |
| Întărirea făcută pe ceas trimite prețul plătit și adună o treaptă | Așa nu contează ordinea în care ajung mai multe; un obiect reciclat între timp nu costă nimic |
| O întărire dintr-o viață încheiată ridică puterea adormită a obiectului | Monedele vieții vechi au fost deja plătite; nu se pierde nimic și nici nu se sare progresul nou |
| Ieșirea neterminată de pe ceas stă în preferințele ceasului, nu în salvare | Ține de ceas; prada ei e deja trimisă pe măsură ce se câștigă |
| Imaginile ceasului se desenează în CI pe Linux, nu pe Mac | Coada pentru Mac-uri e cea mai lungă așteptare; desenul nu are nevoie de Mac |
| Botul de ceas mișcă un deget simulat prin același cititor de gesturi | Probează și recunoașterea, nu doar lupta; are 350 ms reacție și direcții greșite cu până la 20 de grade |
| **Praful luminat de pe Ultra e la o treime** din prima variantă și curge în fuioare | Un văl întins spăla culorile, iar Ridicată arăta mai bine; `-aer 0…2` la pornire compară variantele |
| Ultra vede mai departe și are ceața de la sol mai subțire decât Ridicată | Diferența trebuie să vină din relief, umbre, reflexii și adâncime, nu din ceață |
| Lumina adunată pe un personaj de pe ceas e limitată după culoarea cea mai puternică | Mai multe lămpi deodată albeau boșii; așa rămân în culoarea lor |
| Bossul de pe ceas are viața doar sus, în HUD | Două bare spuneau același lucru, iar a doua ajungea sub oră |
| Ceasul își construiește modelele în fundal, sub siglă; eroul de început vine gata desenat | Prima pornire ținea ecranul negru câteva secunde |
- Un subagent care nu a scris codul a comparat cele 42 de capturi cu cererea de redesign; cele 20 de observații au fost reparate într-un singur lot.
- Când bossul acoperă eroul, eroul se desenează în fața lui, pe aceeași rază a camerei. O plasă transparentă pe boss strica silueta bossului și tot nu arăta eroul.
- Obiectivul și lecțiile stau în coloana din stânga, sub viață; mijlocul ecranului rămâne liber pentru luptă. Butoanele se estompează când au un dușman în spate.
- Numerele de daune caută un loc liber; când nu mai e niciunul, se adună în ultimul.
- La cererea utilizatorului, toate textele din joc au trecut în engleză (telefon, ceas, VoiceOver, date), fără opțiune de limbă. ID-urile din date și din salvări au rămas aceleași, deci progresul vechi se deschide neschimbat. Numele VATRA și eroul Iscar au rămas. Documentele, instalarea și jurnalele probelor sunt tot în română.
- Numărul versiunii din ambele aplicații este numărul rulării din CI. Înainte era mereu 1, iar ceasul putea păstra desenul vechi al eroului după o actualizare.
- `pc.ps1` nu descarcă WatchBridge, doar trimite la pagina lui: e un program nesemnat, făcut de altcineva, și alegerea rămâne a utilizatorului.
- Botul de test încheie camera cu ultima vatră înainte să se întoarcă la ucenic. Cele două misiuni care nu se terminau erau din cauza lui; jocul nu s-a schimbat.
