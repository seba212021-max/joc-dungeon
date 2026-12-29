# VATRA: direcția vizuală „Enchanted”

Fantezie voxel fermecată: piatră veche, bronz, jar viu și rune care pulsează. În jurul eroului e cald; în rest, umbre reci. Totul e desenat din cod, original.

## 1. Principii
1. **Citești întâi personajele.** Podeaua are contrast mic și detaliu mărunt; eroul are lumină caldă și contur auriu, dușmanii contur rece sau roșu. Nimic din decor nu e mai luminos decât o lovitură.
2. **Un singur meșteșug.** Lumea, obiectele, iconițele și interfața folosesc aceleași materiale: piatră cioplită, bronz ciocănit, lemn vechi, rune de jar.
3. **Margini neregulate.** Nicio tranziție dreaptă între două materiale, nicio margine de hartă tăiată.
4. **Pixeli clari.** Texturile au 32×32 și se văd ca pixeli; netede sunt doar lumina și efectele.
5. **Pericolul are formă, nu doar culoare.**

## 2. Paleta zonelor

| Zonă | Podea | Pereți | Lumină | Umbră / ceață | Element unic |
|---|---|---|---|---|---|
| Tabăra | pământ bătătorit, iarbă, cărări | piatră cu iederă | chihlimbar `FFB862` | albastru de noapte `1B2A45` | vatra mare, atelierul, taraba, corturile; crește cu fiecare zonă terminată |
| Galeriile Mușchiului | dale sparte, mușchi, rădăcini | blocuri cu iederă și arcade | mentă `7AF0C8` + raze aurii | verde adânc `17352D` | ciuperci uriașe, raze de lumină |
| Cisternele | dale ude, alge | cărămidă udă, canale | cyan `5CE0FF` | bleumarin `0C2D42` | cascade, caustice |
| Ocna Albă | sare bătătorită, scânduri | sare stratificată, grinzi | portocaliu de felinar `FFAE5C` | prun `4A2A40` | cristale de sare translucide |
| Forja | bazalt, plăci de fontă | bazalt cu nituri și țevi | lavă `FF8A34` | violet-cărbune `2A1620` | roți dințate, jgheaburi de lavă |
| Bolta Stinsă | lespezi cu rune, covoare | cărămidă violet, coloane | violet `C070FF` | indigo `1A1238` | rune plutitoare, fragmente suspendate |
| Ghețarul Adormit | lespezi cu chiciură, zăpadă, gheață vie | cărămidă de gheață, țurțuri | chihlimbar `FFB866` | bleumarin `0A1C34` | cristale de gheață, luciu de râu înghețat |
| Stupul de Chihlimbar | ceară roșcată, faguri | faguri cu celule pline | miere `FFB03C` | maro ars `261204` | cascade de miere, faguri uriași |
| Arhiva Scufundată | marmură verzuie, covoare | rafturi cu cărți | lumânare `FFC070` | verde de apă `061A20` | cărți care plutesc, cerneală |
| Orologiul Îngropat | plăci de alamă, covor | lambriuri cu cadrane | alamă `FFCF7E` | bleu-noapte `100E1E` | roți dințate și cadrane uriașe |
| Inima Stinsă | cenușă, os | piatră arsă cu vene | alb cald `FFE2C8` | vișiniu `18060C` | coaste uriașe, vene care pulsează |
| Grădina de Sub Cenușă | iarbă argintie cu petale, marmură, alei | gard viu albastru cu flori care lucesc | lavandă `C9B6FF` | violet închis | copaci mari înfloriți în jurul hărții; ecoul eroului, siluetă rece care îi calcă pe urme |

Accentul eroului (jar `FF9A3C`) nu apare ca lumină dominantă în nicio zonă în afară de vetre, ca eroul să rămână ușor de găsit. În Forja, unde tot decorul e portocaliu, eroul și bossul primesc contur rece.

## 3. Materiale
Fiecare strat are 32×32, culoare proprie, trei variante și patru date pe pixel: relief (normală x/y), luciu, înălțime. Al patrulea canal al culorii e strălucirea proprie.

- **Tranziții:** materialul B (mușchi, sare, praf, cărare) intră întâi în rosturile materialului A, după înălțime, cu un prag de zgomot.
- **Metal:** luciu mare, muchii deschise. **Piatră udă:** luciu mediu, culoare mai închisă. **Cristal:** luciu mare, miez luminos, contur fresnel.
- **Lavă:** crustă închisă, fisuri incandescente care curg, mal luminos, aer care tremură deasupra. **Apă:** se închide spre adânc, spumă la mal, sclipiri mișcătoare.

## 4. Lumină
- Ambient în două culori (cer rece, sol cald), soare moale cu umbre filtrate, ocluzie în colțuri și la baza pereților.
- Eroul poartă o lumină caldă cu rază de 6 unități. Vetrele, lămpile și ferestrele au lumină volumetrică.
- Ceață la sol, cu zgomot care se mișcă; adâncul se pierde în straturi, nu în negru.
- Gradare pe zonă: umbrele trag spre culoarea ceții, luminile spre culoarea soarelui. Bloom-ul pornește abia de la 1,1, ca detaliile să nu se ardă.

## 5. Efecte
- Orice efect are **pregătire → impact → rest**.
- **Pericol inamic:** inel cu colți spre interior, hașură, roșu-portocaliu, marginea umplerii albă. **Efectul eroului:** cerc runic neted, cu puncte, cyan sau auriu. **Inofensiv** (decor de luptă): contur întrerupt. Diferența se vede și în alb-negru. Auriul nu apare niciodată la un atac care te poate lovi.
- Element → formă: foc = limbi care urcă; gheață = ace și stele; otravă = bule; fulger = linii frânte; vindecare = frunze și cruci care urcă; umbră = fâșii spiralate; lumină = raze.
- „Efecte reduse”: o treime din particule, fără tremur, fără distorsiune de căldură și fără opriri de impact. Zonele de avertizare rămân neschimbate.
- Mecanica zonei are semn portocaliu cu margine zimțată (`FF7008`): lovește pe oricine, deci arată altfel și decât pericolul dușmanilor, și decât efectele eroului.

## 6. Personaje
- Siluetă întâi: eroul se recunoaște după glugă și pelerină; fiecare armură schimbă coiful, umerii, pelerina și centura.
- Dușmanii au ochi mari luminoși, gură sau mască și un material dominant. Elitele poartă coroană de cristale și au aură.
- Boșii au trei înfățișări: întreg → crăpat → dezlănțuit.
- Lovitura luminează modelul cel mult 35 %, 0,08 s; forma rămâne vizibilă.

## 7. Interfață
- Panouri de piatră închisă cu grăunte, ramă de bronz cu muchie luminoasă, colțuri sculptate, separatoare runice.
- Titluri: serif greu, gravat, cu degrade de bronz. Text: sans rotunjit, minimum 12 pt, alb-cald pe piatră (contrast peste 7:1). Ambele au ă â î ș ț.
- Raritate = formă + culoare: comun ramă simplă, rar ramă cu colțuri de argint albastru, unic ramă cu coroană și jar.
- Butoane de luptă: ramă de bronz pe piatră; gata = ramă aprinsă, apăsat = scufundat, așteptare = umbră radială, fără resurse = piatră stinsă cu X. Puls la revenire. Transparență 55 % când nu sunt atinse.
- Orice buton are cel puțin 44 pt; tranziții de 0,18–0,25 s, cu sunet și haptic.

### Ultra
Pe Ultra, aceeași lume are în plus: relief adevărat în piatră (privirea coboară în rosturi, marginile umbresc), bălți și piatră lustruită care oglindesc scena, torțe cu umbre proprii, umbre moi care se lățesc cu distanța, ocluzie la colțuri, praf luminat în aer, strălucire din cinci mărimi, 32 de lumini și de peste două ori mai multe particule. Lizibilitatea rămâne regula: conturul eroului, al dușmanilor și avertizările se desenează la fel la orice calitate.

## 8. Ceasul
Același limbaj, simplificat: podea cu contrast redus, contur luminos la personaje, aceleași simboluri de pericol. Esențialul încape fără derulare și ocolește ora sistemului și colțurile rotunjite.

## 9. Listă de verificare
Se bifează doar cu captura care dovedește.

### Lumea
- [x] 1.1 podea cu tranziții neregulate, variații, crăpături, pietricele, rădăcini, covoare, cărări → lupta-*, tabara
- [x] 1.2 pereți: cornișe, cărămizi ieșite, arcade, stâlpi, nișe, lanțuri, steaguri, plante, cristale, rune → lupta-ocna, lupta-forja, boss-bolta
- [x] 1.3 marginea hărții: stânci, ruine, straturi de ceață, particule → boss-*
- [x] 1.4 texturi 32×32 color, variante, relief, luciu → lupta-*
- [x] 1.5 lavă și apă → lupta-forja, lupta-cisterne; mișcarea se vede doar în joc
- [x] 1.6 element unic în fiecare zonă → lupta-galerii, -cisterne, -ocna, -forja, -bolta
- [x] 1.7 tabăra primitoare, care evoluează → 01-tabara, 13-titlu; evoluția pe zone: previzualizarea `tabara`
### Personaje
- [x] 2.1 armuri cu siluetă proprie → inventar, tabara, lupta-*
- [x] 2.2 dușmani clari, elite cu aură și detalii → lupta-*
- [x] 2.3 Meșterul Zgură separat de fundal, faze vizibile → 03-boss
- [x] 2.4 flash scurt la lovire → 02-lupta, 20-boss-ocna
- [x] 2.5 arma din tabără → 01-tabara: în tabără arma stă pe spate, nu în mână
- [x] 2.6 arme rare și unice fermecate → 04-inventar, 06-fierar
- [x] 2.7 animații: anticipare, urmărire, pelerină, apariții, morți → fazele din 02, 08, 09, 19; mișcarea în sine se vede doar pe telefon
### Lumină și VFX
- [x] 3.1 umbre moi, ocluzie, volumetrie, ceață, gradare, bloom controlat → tabara, lupta-*
- [x] 3.2 cercuri runice de avertizare → 03-boss, 18-boss-galerii, 20-boss-ocna
- [x] 3.3 dâre de armă în straturi → lupta, lupta-bolta
- [x] 3.4 efecte elementare și de relicvă în trei timpi → 24-foc, 25-gheata, 26-otrava, 27-fulger, 28-vindecare
- [x] 3.5 prada rară, cufărul, numerele de daune, criticul → 21-cufar, 03-boss
- [x] 3.6 momente mari: vatră, nivel nou, intrarea și moartea bossului → nivel, vatra
### HUD
- [x] 4.1 butoane compacte și transparente, cameră mutată → 02-lupta, 22-nivel, 27-fulger
- [x] 4.2 rame de bronz cu stări și puls → lupta
- [x] 4.3 set unitar de iconițe → lupta, inventar
- [x] 4.4 joystick runic → lupta
- [x] 4.5 rame pentru vitale, vieți, monede; bara bossului cu portret; fără simboluri Apple → lupta, boss
### Meniuri
- [x] 5.1 sistem comun de panouri, titluri, separatoare → toate meniurile
- [x] 5.2 inventar cu erou 3D pe piedestal → 04-inventar
- [x] 5.3 fierar și negustor → 06-fierar, 07-negustor
- [x] 5.4 harta ilustrată → 05-harta
- [x] 5.5 titlu, încărcare, setări, pauză, rezultat, tutorial, tranziții → titlu, setari, pauza, rezultat, tutorial
### Ceas
- [x] 6.1 arena umple ecranul → ceas-2-arena, ceas42-2-arena
- [x] 6.2 meniul și echipamentul încap → ceas-1, ceas-3, ceas42-1, ceas42-3
- [x] 6.3 personajele se separă de fundal → ceas-5-arena-bolta
- [x] 6.4 simboluri de avertizare → ceas-2-arena
- [x] 6.5 butonul mare, barele, sprite-urile noi → ceas-2, ceas-5, ceas-6
