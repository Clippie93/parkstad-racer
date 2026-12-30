# Verbeterlijst gebouwen

## Nog niet live
- **Kampioen van de maand** (30-12, begint 1 januari 2027): per daguitdaging 1 punt plus 1 punt per speler die je verslaat, je beste 20 dagen tellen. Stand bij Ranglijst > Daguitdaging > Maand en in de balk op Racen. De winnaar krijgt de penning Maandkampioen en de maand erna een kroontje op de ranglijsten.
- **Melding "iemand is je voorbij"** (tijdrit en daguitdaging): zelf aanzetten bij Meldingen, hooguit één per dag, tussen 9 en 22 uur, en alleen als het dan nog klopt.
- Bij het live zetten eerst de accountserver.

## v3.6.0 (30-12)
- **Mijnpenningen** (30-12, jouw idee): 12 penningen met vier rangen (Sleper, Houwer, Meesterhouwer, Opzichter) en 3 geheime, samen 51. Pil bovenin beeld als je er een haalt (tijdens een race of tijdrit pas na de finish), knop Penningen bovenin het menu, eigen pagina met hoe ver je bent. Geld per rang en de lak Steenkoolzwart bij je eerste Opzichter. Telt mee over je apparaten.
  - Vlaaien, doelen, goud, daguitdagingen en je reeks tellen met terugwerkende kracht; ritten, zeges, ontsnappen en netjes rijden vanaf nu.
  - Dagzeges houdt de accountserver bij (tabel `wins`, vanaf 30-12, alleen met minstens twee spelers).

## v3.5.3 (30-12)
- **Races veel soepeler op trage telefoons (29-12):** een race haperde op Android (12-24 beeldjes per seconde) terwijl een tijdrit op dezelfde telefoon 31-43 haalde: het lag aan de zeven tegenstanders. Elke auto (ook die van jou en de politie) bestaat nu uit 5 vormen in plaats van zo'n 70 losse onderdelen (`car_merge.gd`): samen 507 -> 63 tekenopdrachten. En de tegenstanders rekenen zuiniger (niet meer alles afzoeken wat toch te ver weg is): ongeveer een derde tot 40% minder rekenwerk per stap. Ze rijden exact hetzelfde: in alle acht levels 4 minuten vergeleken, 0,00 m verschil. Webversie met 8x vertraagde processor: Heerlen 6-10 -> 31-39, finale 5-8 -> 17-20 beeldjes per seconde. Op een echte Android nog te bevestigen in de statistieken.

## v3.5.2 (28-12)
- **Vijverpark in Brunssum dicht (27-12, gevonden door je zoontje):** de keermuur tussen het park en het Lindeplein was alleen getekend. Vanuit het park reed je er doorheen en viel je van de map. Nu is de muur echt, en onder de trap is het ook dicht. Nagereden met 320 testritten langs de hele rand: eerst 26 keer eraf, nu 0.

## v3.5.1 (27-12)
- **Camera Binnenin voor alle auto's (27-12):** elk model heeft een eigen interieur (`STYLES` en `_console` in `scripts/cockpit.gd`). Estate: hout, beige en een navigatiescherm. GT en Super: laag, drie extra klokjes, stuur met platte onderkant. Rolduc: dashboard in lakkleur, crème klok en dun crème stuur. Rally: rolkooi, schakelaars en een routeboek. Ranger: hoog, luchthapper op de motorkap, kompas en handgreep. Koempel: grote voorruit, groot stuur, koffiebeker en pakbon, geen motorkap in beeld. Buitenring R: in het midden, racestuur, digitaal scherm met groeiende balk, wielkasten naast de neus. De stand heet nu gewoon "Binnenin".

## v3.5.0 (27-12)
- **Camera Binnenin, proefversie (27-12, jouw idee):** op de stoel van de bestuurder, met een stuur dat meedraait, een werkende snelheidsmeter in het dashboard, stijlen, dakrand, een stukje motorkap in lakkleur en met kerst een wiebelend kerstmannetje op het dashboard. Alleen voor het model van John (ook de Special); de andere auto's slaan deze stand over. De spiegel valt samen met de dakrand. Tekent minder dan de gewone camera. Bevalt het op de telefoon, dan de andere zeven modellen: elk een eigen regel in `STYLES` in `scripts/cockpit.gd` (Rolduc klassiek met ronde klok, busje met groot plat stuur, Buitenring R met racestuur en digitaal scherm).

## v3.4.3 (26-12)

- **Controller in het menu:** alles is nu met de controller te bedienen, ook de garage, het pauzemenu en het scherm na de finish. Stick of kruis = kiezen (gele rand), A = tikken, B = terug, LB/RB = ander tabblad. Godot 4.7 heeft standaard geen controllerknop op "kiezen" en "terug", daardoor deden de knoppen niets. Tijdens het rijden pauzeert B niet.
- **Schermtoetsenbord voor de controller** (pad_keys.gd): profielnaam, startnummer, kamercode, koppelcode en de tekst bij een probleemrapport. X = wissen, Y = hoofdletters, Start = klaar. Alleen als je laatste invoer van de controller kwam; anders zoals vroeger.

## v3.4.2 (25-12)

- **Beeld weg:** gooit de telefoon het beeld weg (vaak als het spel op de achtergrond staat), dan kwam er een Engelse melding en moest je zelf herladen; in de geïnstalleerde app kan dat niet. Nu een eigen scherm "Het beeld viel weg" met een knop: het spel herlaadt en opent dezelfde rit (stad, soort rit, daguitdaging of uitdaging van een vriend). Samen racen en een tweede keer binnen een minuut: terug naar het menu.
- De melding op de server zegt nu of het spel op de achtergrond stond (hidden, hidden_ago, visible_ago in seconden).

## v3.4.1 (25-12)

- **Spookauto rijdt vloeiend:** de rit wordt nu opgenomen op dezelfde vaste klok als waarop de auto beweegt, en de spookauto rijdt daar ook op. Op een haperend toestel trilde hij ten opzichte van jouw auto zo'n 44 cm per beeldje, nu 4 cm.
- **Spookauto op de juiste plek:** hij werd steeds een beeldje te laat getekend (0,8 m op een snel toestel, ruim 2 m op een trage telefoon). Daardoor leek je sneller dan je was. De tijden zelf klopten wel.
- Ritten die al opgeslagen zijn, worden bij het afspelen en in de analyse gladgestreken, alleen in de rijrichting.

## v3.4.0 (25-12)

- **Analyse:** na een tijdrit of daguitdaging een knop "Analyse". Kaartje van de route met per bocht groen of rood, je laagste snelheid naast die van de spookauto, het tijdsverschil, en één tip over de bocht die je het meest kost. Tegen de speler boven je, je uitdager of je eigen record.
- **Snelheidsgrafiek** in de analyse (knop Grafiek): jouw snelheid en die van de spookauto over elkaar, met de bochtnummers en daaronder het opgelopen tijdsverschil. Vinger of muis erop: de cijfers op die plek.

## v3.3.1 (24-12)

- Shaders klaarzetten: past de lijst niet bij een toestel (gezien op Android met een Mali-chip), dan stopt het spel ermee na vier missers en ruimt het alles op. Op het laadscherm hooguit 12 tegelijk, en teksten van gebruikte shaders worden eerder losgelaten.
- Statistiek van het laden laat nu zien waarom klaargezette shaders niet passen.
- Nog open: op 24-12 viel twee keer het beeld weg (iPhone in het menu, Android in een tijdrit). Oorzaak niet gevonden.

## v3.3.0 (24-12)
- Uitslag met strafseconden: titel, medaille, prijzengeld en tabel zeggen nu altijd hetzelfde. Bovenaan kon 2e staan terwijl je in de tabel naar 4e zakte, omdat de tijd van wie nog reed eerst geschat werd. De uitslag ligt nu vast zodra je finisht, met een betere schatting (zijn eigen tijd over dat stuk in de vorige ronde).

## v3.2.9 (24-12)
- Sneller laden bij de eerste rit, vooral op de iPhone (daar tot 17,5 s): alle shaders gaan in het menu tegelijk naar de browser, in plaats van één voor één tijdens het laden (web/shaders.js; de lijst maakt tools/bake_shaders.mjs bij het publiceren, met Chrome). Past een shader niet, dan gaat het zoals vroeger. In de statistiek: "k34/3" = 34 klaargezet en gebruikt, 3 niet.
- De spiegel gebruikt op telefoons dezelfde shaders als het hoofdbeeld (een derde minder) en is iets scherper.
- Gemeten in WebKit op de Mac, Heerlen, meteen starten: 7,1 -> 3,5 s; na 3 s menu 2,2 s; menu helemaal klaar 1,7 s. Nog niet op een echte iPhone.
- Nog open: nachtritten staan niet op de lijst en laden dus nog op de oude manier.
- Statistieken: laadtijden per versie en apparaat.

## v3.2.8 (24-12)
- Bevriezen opgelost: reed je weg terwijl het menu nog op de browser wachtte (pushmeldingen, bij de eerste keer openen tot 6 s), dan kon de webversie crashen (get_tree() op een knoop buiten de boom: "memory access out of bounds"). Gevonden bij een test: 3 van de 4 keer raak in een nagebootste trage browser, daarna 0 van de 4. Ook afgevangen bij de ranglijst (anoniem), het profiel, de testmodus en de doelen van vrij rijden. Let op bij elke await: eerst is_inside_tree(), dan pas get_tree().
- Laden met minder dan de helft van de shaders. Aanleiding: een Windows-laptop (AMD, Chrome) deed 3,5 minuut over de eerste rit. Godot laat de browser van elk materiaal ook vier standaardversies vertalen (met alle lampsoorten en lichtkaarten) die nooit getekend worden; een klein script op de spelpagina vervangt die door een lege shader (html/head_include in export_presets.cfg). Eerste rit Heerlen: 131 -> 59 vertaalde shaders. Getest in alle 8 steden, met avond, nacht, regen, sneeuw en de arrenslee: geen enkele lege shader wordt getekend. Gemeten in Chrome op een Windows-server van GitHub (zonder grafische kaart): vertalen 51 -> 5,3 s. Op een echte laptop nog niet nagekeken.

## v3.2.7 (23-12)
- De arrenslee vliegt nu ten opzichte van je auto en de weg, zodat je hem ook ziet als je vol gas wegrijdt of een bocht neemt. Hij komt 3 s na GO en blijft langer boven de weg. Getest met vol gas in alle 8 steden: steeds in beeld.

## v3.2.6 (23-12)
- Daguitdagingen in de testmodus tonen de feestdag van die dag: de arrenslee bij 24, 25 en 26 december, het vuurwerk bij 31 december en 1 januari. Eerst telde alleen de datum van je toestel.
- De arrenslee vliegt ook op tweede kerstdag (26 december).

## v3.2.5 (23-12)
- Laadscherm: de balk is een weg waar je eigen auto (kleur, vorm, startnummer) van start naar finishvlag rijdt, langs de bezienswaardigheden van die stad (scripts/loading_road.gd, plat getekend zonder nieuwe 3D-shaders).
- Eerste rit na een snelle start: de shaders worden soort voor soort klaargezet op het laadscherm, met "De eerste keer duurt het laden wat langer... 8 van 13". Aanleiding: een pc stond 45 s stil. Nagebootst met 80 ms per shader: langste stilstand 5,8 -> 1,3 s, totaal gelijk (8,2 s); meteen daarna een andere stad 3,7 -> 1,5 s. Nachtritten nog op de oude manier.
- Kerstavond en eerste kerstdag (24 en 25 december): de arrenslee van de Kerstman vliegt met belletjes voor je langs, kort na de start en daarna ongeveer elke 45 s (scripts/santa_sleigh.gd; test met PARKSTAD_HOLIDAY=kerstavond). Alleen om te zien, hij raakt niets.
- Laadscherm in de kersttijd: kerstmuts op je auto en vallende sneeuw. Groet in het menu: "Fijne kerstavond!" (24e) en "Vrolijk kerstfeest!" (25e en 26e).
- Daguitdaging 24-12: avondrit in Kerkrade met de Rolduc Classic (was sneeuw); sneeuw blijft op 25 en 26 december. Vraagt een update van de accountserver.

## v3.2.4 (23-12)
- Tweede rit laadt sneller na een snelle start: was het menu nog niet klaar met voorbereiden, dan gaat het na de rit verder waar het gebleven was. Aanleiding: een iPhone die bij stap 22 van 46 startte (eerste rit 19,3 s, tweede 7,4 s). Nieuwe shaders bij de tweede rit (Heerlen, dan Kerkrade, 8 s in het menu): 29 -> 0. De allereerste rit na een snelle start blijft traag (77 shaders).

## v3.2.3 (23-12)
- Sneller laden na een wissel van beeldstand: bij twee nieuwe spelers duurde de tweede rit 18 en 20 s, omdat het spel net op Snel stond en het menu die shaders niet opnieuw voorbereidde. Nu doet het menu dat per beeldstand (ook na wisselen bij Instellingen of Batterij sparen). Nieuwe shaders bij die rit: 33 -> 6 (12 als je meteen start).
- Sneller laden bij de eerste rit: het menu sloeg alles over wat in veelvoud getekend wordt (huizen, muurschilderingen, bomen). Nieuwe shaders bij de eerste rit: 28 -> 6. Nog na te kijken in de statistieken van echte iPhones.
- Meer fatbikes in Heerlen (tip van een oud-collega): 12 van de 20 fietsers, was 3.

## v3.2.2 (22-12)
- Gouden ster achter je naam op de ranglijsten (tijdrit, race, daguitdaging) als je alle 7 doelen in alle 8 gebieden hebt gehaald, ook bij tijden die je al had. Melding bij het laatste doel: HEEL PARKSTAD UITGESPEELD!
- Accountserver: 500 nieuwe spelers en 3000 tijden/spookritten per uur per internetadres (was 30 en 300), voor een kantoor achter één adres.

## v3.2.1 (22-12)
- Sneller laden: het menu bereidt nu ook de letters voor (12 soorten 3D-tekst, 9 schermtekstgroottes) en de spiegelvariant van elke shader (de spiegel tekent op volle resolutie, ook als de race lager tekent). iPhone 3.1.3: het eerste beeldje van het voorbereiden kostte 1,96 s van de 3,96 s. Mac: eerste beeldje 0,39 -> 0,15 s, eerste race Heerlen 1,85 -> 1,4 s (zonder menu 2,4 s).
- Letters als eerste in het menu (zelfde versie 3.2.1): iPhone met menu klaar 2,2 s (eerste beeldje 0,47 s); bij een snelle start (21/46, letters nog niet gedaan) 4,4 s (eerste beeldje 2,2 s). Nu heeft wie snel start de letters al.
- Vrij rijden, doel Donuts (bugmelding van een collega, video): bij de poort van Kasteel Strijthagen ("VOLGENDE ... 10 m") telde het niet als "bij een bezienswaardigheid". De poort staat overal 70 m voor het meetpunt, en donuts telden alleen binnen 70 m van dat punt. Nu binnen 90 m van de bezienswaardigheid of 60 m van de poort: zo'n 35-60% van de route telt (was 22-39%).
- Menu: het voorbereiden pauzeert zolang je tikt, veegt, de muis beweegt of een toets indrukt (pas na 0,7 s rust verder). Elke stap liet het menu even haperen (Mac 70-150 ms per shader); je merkte vertraging in het menu.
- Sneeuw verdween als je hard reed (je reed onder de vallende sneeuw uit): het sneeuwvak schuift nu mee naar voren met je snelheid (halve valtijd; 144 km/u: 66 m voor de auto).
- Daguitdaging: je record van een ander apparaat (telefoon -> Mac) kwam zonder spookrit. Nu komt de spookrit online mee (me.ghost uit /chase), zoals bij de tijdrit al.
- Tijdrit/daguitdaging: in Brunssum staat een stoplicht vlak na een checkpoint, en DOOR ROOD! overschreef je tussentijd. De tussentijd gaat nu voor (1,8 s); DOOR ROOD! vervalt dan in tijdrit en vrij rijden (levert daar niets op; later tonen voelt willekeurig). In een race blijft het zoals het was.
- Finale, vrij rijden: Sloopkogel was onhaalbaar (alle 16 palen en 5 borden staan achter de vangrail). Daar nu Inhaalkoning: haal 10 auto's of motoren in zonder te botsen. In de andere steden zijn 50 tot 220 palen en borden bereikbaar, daar blijft Sloopkogel.
- Geheugen: Safari herlaadde de pagina van een speler ("veel geheugen gebruikt"). Godot kopieert in de browser elk geluid bij elk afspelen; gemeten in WebKit 700 -> 821 MB na 10 ritten. Nu delen spelers de opname (publish_web.sh) en blijven opnames geladen (Sfx.keep/hold): vlak op ~693 MB. Nog open: het basisgebruik (~700 MB + ~240 MB beeld), en niet gemeten op de iPhone.
- Statistiek 22-12: een nieuwe speler (Mac) begon in Landgraaf (2e) en kreeg daarna in Brunssum 5x TIJD OP op 3.1.3, maar zette door; kocht de Heuvelland Rally.

## v3.2.0 (22-12)
- Race zonder tijdslimiet: in de statistiek vielen 8 van de 13 spelers in hun eerste races af met TIJD OP, bijna altijd al voor het eerste checkpoint (na 30-38 s); 3 kwamen daarna niet meer terug. De checkpoints blijven en moeten op volgorde (afsnijden kan niet).
- Strafseconden op je eindtijd, zoals in de Formule 1: fietser, scooter of motorrijder de eerste keer +5 s, daarna elke keer +10 s (ook per ongeluk); aangehouden +5 s plus de boete. In beeld "+5 s STRAF", onder je racetijd "STRAF +15 s". De eindstand gaat op tijd met straf; wie nog rijdt krijgt een geschatte eindtijd. Eindscherm: "Over de finish als 3e, met 10 s straf 6e". Samen racen: straf zit in de tijd die je doorgeeft.
- Bonus Netjes gereden (+EUR 200): niemand geraakt en niet aangehouden. Flitspaal omver: alleen nog geld.
- Normaal: tegenstanders krijgen 75% van het voordeel van jouw auto (was 50%); met de Buitenring R won je in Heerlen met 30 s voorsprong. In de startauto verandert niets.
- Uitleg en Instellingen: teksten over tijd aangepast.
- Testrace 3.1.3 / daguitdaging Brunssum (iPhone): derde race na openen in 1,0 s, geen haperingen.

## v3.1.3 (22-12)
- Statistiek: het shaderdeel van het laden uitgesplitst (klaarzetten, eerste beeldje met vlakjes, de drie daarna, rondvlucht en het traagste beeld daarvan). Mac op Gemiddeld: het eerste beeldje kost ~0,4 s ondanks voorbereiden in het menu, vooral letters tekenen (~0,2 s) en de spiegel (~0,1 s). Eerst de iPhone-cijfers bekijken, dan eventueel de letters ook in het menu voorbereiden.
- Testrace 3.1.2 (iPhone, eerste race Heerlen): 4,1 s (was 4,7-5,1), geen haperingen.

## v3.1.2 (22-12)
- Sneller laden: de rondvlucht achter het laadscherm (tegen haperingen in ronde 1) is gehalveerd, nu alle shadersoorten al vooraf klaarstaan. iPhone: de stap shaders kostte ~3,2 s van de ~5 s, verwacht ~1,5 s winst; Mac op Gemiddeld 2,2 -> 1,8 s. Haperingen in ronde 1 terug in de haperlog? Dan terugdraaien.
- Testraces 22-12 (iPhone, eerste race Heerlen, 3.1.1): 4,7-5,1 s, menu klaar of niet maakte ~0,15 s uit. De 23 s van 21-12 was de hele telefoon die traag was (ook level bouwen 2x zo traag), niet het menu.
- Statistiek (dashboard): ook de laatste laadbeurten met stappen, niet alleen de trage, met hoe ver het voorbereiden in het menu was.

## v3.1.1 (22-12)
- Voorbereiden in het menu hielp op de telefoon niet: de race tekent daar op lagere resolutie en gebruikt dan andere shadervarianten. Het menu bereidt nu dezelfde voor. Mac op Gemiddeld: eerste race 2,8 -> 2,2 s.
- Start je een race voordat het menu klaar is, dan stopt het voorbereiden en doet de race de rest (iPhone 21-12, 23:20: eerste race Heerlen 23 s, vermoedelijk doordat beide tegelijk liepen).
- Statistiek: de laadstappen beginnen met hoe ver het menu was ("menu 25/25 2800" of "menu 6/25 -").

## v3.1.0 (21-12)
- Sneller laden bij de eerste race na het openen van het spel: terwijl je in het menu een stad kiest, bereidt het spel alle shadersoorten van de races alvast voor (in een klein verborgen beeld met dezelfde zon, mist en schaduw). Mac, eerste race Heerlen: 2,6 -> 1,9 s. Op de iPhone kostte dit bij de eerste race ruim 6 s; daar verwachten we de grootste winst (na te kijken in de statistieken).
- Minder verschillende shaders: fietssymbolen enkelzijdig, kerstversiering één shader, CBS-lintramen zonder eigen gloed (Heerlen 17 -> 14 soorten).
- Publiceren maakt de lijst met shadersoorten vanzelf opnieuw (tools/bake_prewarm.gd).

## v3.0.2 (21-12)
- Portofoon: alle opnames door jou beluisterd (luisterpagina); 14 opnieuw ingesproken en door jou gekozen. "O.C." klinkt nu als "oh see" bij staken en motorrijder, roze goed uitgesproken, geen brabbelstaartjes meer, de oproep met echte pauzes. Teksten: geen "over" na de oproep, "wij pakken 'm opnieuw op", "wij zitten ervoor en geven een stopteken", "daar is hij weer" weg. Fietser en scooter op de Buitenring weg (komen daar niet voor).
- Beeld Automatisch: kiest niet meer op Android of iPhone, maar meet na elke race hoe soepel het liep. Haperde het, dan een stap lager (Mooi, Gemiddeld, Snel); na drie soepele races weer een stap hoger. De uitleg bij Instellingen noemt niet meer wat Automatisch precies doet.
- Kerstmuts: de voorkant zweeft niet meer boven de witte rand (zichtbaar in de garage).

## v3.0.1 (21-12)
- Heerlen: een kantoorgebouw schuin tegenover het Mijnmuseum, naar de echte plattegrond (vijf vleugels rond een binnenhof met een glazen dak). Gevelbanden als golvende aardlagen, verwijzend naar het mijnverleden, verdiepingen die op schuine palen zweven, en berken op het gras. Zonder naam: herkennen moet je het zelf.

## v3.0.0 (21-12)
- Alle steden meteen open: racen, tijdrit en vrij rijden in elke stad, dus je kunt direct in je eigen stad rijden. Alleen de finale (Buitenring) speel je nog vrij: win in 4 steden of rij er 4 gouden tijdritten. Onder het finalebord zie je hoe ver je bent. Wie de finale al open had, houdt hem.
- Tijdritmedailles: goud binnen 1% van de ideale rit, zilver binnen 8%, brons binnen 18%. Na een tijdrit zie je je medaille en de tijd voor de volgende. Je bestaande records tellen mee.
- Telefoon: de pauzeknop staat rechtsboven (boven R) in plaats van boven de spiegel; de spiegel staat weer helemaal bovenin en zit minder in je zicht.
- Statistieken (dashboard): prestaties per beeldstand.
- Sinds 2.0: daguitdaging met reeks en delen, kerst en oud en nieuw, bezienswaardigheden in de echte volgorde, sneller laden en de beeldstand Snel voor eenvoudige telefoons.

## v2.7.1 (21-12)
- Sneller laden: de straatinrichting (plantenbakken, containers, borden) zoekt lege plekken veel sneller; in Heerlen 0,74 → 0,21 s op de Mac, op Android naar schatting 2-3 s minder. Alles staat op precies dezelfde plek.
- Instellingen > Beeld: Automatisch, Mooi, Gemiddeld (de oude telefoonstand) en Snel (zonder schaduwen, lagere resolutie, minder detail in de verte; in Heerlen 40% minder tekenwerk). Automatisch kiest Snel op Android: daar liep het spel met 17-27 beeldjes per seconde.
- Daguitdaging op 31 december: nacht (met vuurwerk).
- Statistieken (dashboard): per speler hoeveel dagen en races en de verste stad, en of spelers terugkomen.

## v2.7.0 (21-12)
- Oud en nieuw (31 december en 1 januari): vuurwerk boven de stad tijdens het rijden (bij avond en nacht vaker en oplichtend), met een knal die later aankomt naarmate het verder weg is, en een salvo na de finish. In het menu "Fijne jaarwisseling!" of "Gelukkig nieuwjaar!" met stil vuurwerk achter de knoppen.
- Bandenrook ook bij de tegenstanders (dichtbij, minder wolkjes) en bij samen racen ook bij de auto's van de andere spelers.
- Kerst: de lichtsnoeren hangen aan palen in plaats van te zweven.
- Tegenstanders kijken bij het inhalen langs de weg in plaats van recht vooruit: in bochten zien ze tegenliggers op tijd (frontale botsingen 29 → 1 per 2 minuten in de test).
- Flitser meet vóór de paal (neus 1 m ervoor) in plaats van net erna: zodra je de paal voorbij bent, mag je weer gas geven.
- Paneel Rit ongeldig: de uitleg over twee regels, en een knop Ranglijst naast Opnieuw.

## v2.6.1 (20-12)
- Daguitdaging delen: knop Delen op het eindscherm. Op de telefoon opent het deelmenu met een tekst (datum, stad, auto, regel, je beste tijd van vandaag en je reeks) en een plaatje; op de computer gaat de tekst met de link naar het klembord.
- Daguitdaging met kerst: sneeuw op 24, 25 en 26 december (op de 24e met de Rolduc Classic in Kerkrade).

## v2.6.0 (20-12)
- Kerst! Van 6 december tot en met 6 januari gaat het spel vanzelf in kerstsfeer:
  - lichtsnoeren boven de straat in de bebouwde kom en bij elke checkpointpoort (ook mooi bij avond en nacht)
  - kerstbomen met ballen en een ster bij elke checkpoint, een grote boom bij de finish
  - een kerstmuts op elke racer
  - sneeuw en "Fijne feestdagen!" in het menu, en Jingle Bells als menumuziek
- Kost op de telefoon weinig extra (2-5% meer tekenwerk).

## v2.5.0 (20-12)
- Bezienswaardigheden in de echte volgorde (nagekeken met OpenStreetMap) in Kerkrade, Landgraaf, Simpelveld en Voerendaal. De wegen zelf zijn gelijk gebleven, dus tijden en spookauto's blijven geldig.
  - Kerkrade: GaiaZOO tussen Rolduc en het stadion, Schacht Nulland vlak na het Discovery Museum.
  - Landgraaf: Slot Schaesberg als laatste, na Strijthagen en de watertoren van Rimburg.
  - Simpelveld: Sint-Remigiuskerk vlak voor het station, Huize Loreto op weg naar De Bongard.
  - Voerendaal: station Klimmen-Ransdaal in het dorp, Kasteel Cortenbach op het laatste stuk.

## v2.4.6 (19-12)
- Doelenpaneel staat weer midden op het scherm. Sinds 2.4.3 hing het op de telefoon onder het scherm uit, waardoor Terug achter de thuisbalk viel.

## v2.4.5 (18-12)
- Schampen langs een vangrail of muur kost bij hoge snelheid flink snelheid, en de muur stuurt de auto dan niet meer de bocht in. Vol gas langs de rails was sneller dan netjes rijden; nu loont netjes rijden weer.

## v2.4.4 (18-12)
- Spel weer kleiner om te downloaden (5,7 MB in plaats van 18 MB): in 2.4.3 zaten per ongeluk promobeelden in de spelbestanden.

## v2.4.3 (18-12)
- Nieuw camerastandpunt Drone: hoog en schuin achter de auto, je ziet meer van de stad (C of Y, pauzemenu en instellingen).
- Knoppen in het pauzemenu en na de finish staan altijd op dezelfde plek: Opnieuw rechtsboven, Menu daaronder, op dezelfde hoogte.

## v2.4.2 (15-12)
- Geen haperingen meer bij flitsers (vlak ervoor en na het omrijden, op de iPhone 100 tot 200 ms): de flitspaal heeft geen echte lamp meer. Bij een flits licht het flitsvenster op en flitst je scherm kort wit.
- Daguitdaging gereden op een ander apparaat (zelfde account) telt nu ook hier: startscherm, reeks en record.
- Spookauto rijdt soepeler (niet meer even stilstaan en vooruitspringen). Geldt voor nieuwe records; oude spookritten blijven zoals ze waren.

## v2.4.1 (11-12)
- Geen hapering meer vlak voor een flitser (zo'n 28 m ervoor, bijv. in Landgraaf): het lampje van de flitser wordt nu tijdens het laden klaargezet.
- Meldingen: de daguitdaging om 8:00 komt niet als je die dag al gereden hebt; de testmelding heet nu Testmelding.

## v2.4.0 (9-12)
- Pushmeldingen (op de iPhone alleen als het spel op je beginscherm staat): knop Meldingen in het venster van de daguitdaging. Kies een herinnering voor je reeks (om 19:00, alleen als je die dag nog niet gereden hebt) en/of de uitdaging van de dag (om 8:00, met stad, auto en regel). Met testmelding en meldingen uit. Tik op een melding om het spel te openen.
- Privacypagina: stuk over meldingen erbij.

## v2.3.0 (9-12)
- Vrij rijden heeft nu 7 doelen per stad: rondleiding (alle bezienswaardigheden), 10 verstopte vlaaien (langs de weg en op het fietspad; gevonden blijft gevonden), flitserkoning (alle flitsers zonder flits, in één rit), sloopkogel (15 palen of borden in één rit), topsnelheid (155 km/u), donutkoning (3 donuts op rij bij een bezienswaardigheid) en een sprint tussen twee bezienswaardigheden (tijd past bij je auto).
- Lijst met de doelen in het pauzemenu (knop Doelen), voortgang linksboven tijdens het rijden. Elk doel +€ 250.
- Alle 7 gehaald: een gouden ster op het plaatsnaambord en een speciale lakkleur in de garage (per stad één, bijv. Glaspaleis-zilver of Parkstad-goud). Op het bord staat anders hoeveel doelen je al hebt (3/7).
- Daguitdaging: omgekeerd sturen komt vanaf 1-1-2027 ook in het gewone rooster (niet met de 3 snelste auto's). Eerdere dagen blijven gelijk.

## v2.2.0 (9-12)
- Daguitdaging: nieuwe regel Flitsen verplicht. Bij elke flitser een minimumsnelheid (groot in beeld als je eraan komt), per stad en auto berekend: 70% van wat een perfecte rit daar haalt, minstens 25 km/u boven de limiet. Te langzaam, eromheen of omver: rit ongeldig. In het rooster vanaf 23-12 (eerdere dagen blijven gelijk).
- Spitsuur nog drukker (2,2 keer zoveel verkeer, hooguit 45 auto's).
- Testmodus: zelf een stad, auto en regel kiezen en rijden.

## v2.1.1 (9-12)
- Netjes rijden: ook schampen (bijv. langs de vangrail) kost +3 s, en er rijdt verkeer mee.
- Regen merkbaar gladder (sneeuw nog gladder).
- Nacht: koplampen en regen/sneeuw worden tijdens het laden klaargezet, zodat het onderweg minder hapert.

## v2.1.0 (9-12)
- Startscherm: je reeks (dagen op rij) groot in de balk van de daguitdaging. Oranje als je vandaag gereden hebt, oranje rand als het vandaag nog moet ("Rijd vandaag voor dag N!"). Lange titels worden kleiner zodat ze passen.
- Daguitdaging: nieuwe regel nacht (gloeiende lantaarnpalen met lichtvlekken op de weg en koplampen, met nep-licht zodat het licht blijft voor de iPhone). Bij avond branden de lantaarnpalen nu ook.
- Eerlijke verdeling: in elke 13 dagen komt elke regel precies één keer voor, nooit twee dagen achter elkaar dezelfde.
- Verborgen testmodus: 5 keer snel tikken op de kop van de daguitdaging toont vandaag en de 13 dagen erna; elke dag vooraf te rijden, telt nergens mee.
- Server: vervangdagen, om een dag uit het rooster aan te passen als hij in de test niet leuk blijkt.

## v2.0.0 (9-12)
- Daguitdaging: nieuwe regels. Niet geflitst worden (geflitst of flitser omver: rit ongeldig), zonder remmen (ook geen handrem, alleen gas loslaten), netjes rijden (elke botsing +3 s), sloopkogel (elke paal -1 s), regen, sneeuw (glad), avond (ondergaande zon) en op 1 april omgekeerd sturen. Spitsuur is nu echt druk (drie keer zoveel verkeer).
- Foute combinaties komen niet meer voor (bijv. sneeuw of zonder remmen in de snelste auto's, twee rondes in Heerlen of Kerkrade, palenregels in steden met weinig palen).
- Je reeks (dagen op rij) en langste reeks staan nu ook online, dus ze tellen over al je apparaten. In de ranglijst van de dag staat je reeks achter je naam.
- Ranglijst: de lijst heet nu Daguitdaging.
- Menu: plaatsnaamborden en de dagbalk iets lager, zodat de pagina Racen op een liggende iPhone 17 past zonder scrollen.

## v1.9 (8-12)
- Uitdaging van de dag (balk onder de stadsborden): elke dag om middernacht een nieuwe stad, auto (zonder upgrades) en extra regel, voor iedereen gelijk. Regels: zo snel mogelijk, palen kosten tijd (+2 s), pas op voor flitsers (+3 s, omrijden +5 s), zonder handrem, spitsuur (met verkeer) of twee rondes.
- Eigen ranglijst per dag (Ranglijst > Van de dag, vandaag en gisteren), spookauto van de speler boven je, en je reeks (dagen op rij gereden).
- Privacypagina: dagtijden een jaar, spookritten daarvan een week.

## v1.8.2 (8-12)
- Telefoon (joystickbesturing): gas, rem en handrem laten niet meer los als je duim een stukje buiten de knop schuift; ze blijven ingedrukt tot je je duim optilt. Van gas naar rem schuiven werkt nog, en net naast een knop tikken telt ook.

## v1.8.1 (7-12)
- Spookauto: heeft de speler boven je nog geen spookrit (nog niet gereden sinds 1.8), dan blijft je eigen record op de weg rijden in plaats van te verdwijnen. Zo ook bij een uitdaging zonder spookrit.

## v1.8 (6-12)
- Spookauto in de tijdrit: een doorzichtige auto rijdt de rit na van wie je achterna zit (je uitdager, de speler boven je in de ranglijst of je eigen record), met de naam erboven. Zo zie je welke lijn hij neemt. Aan/uit in het pauzemenu.
- Je rit wordt daarvoor opgenomen (plek van de auto, 10 keer per seconde) en bij een record bewaard, ook online bij je tijd. Privacypagina bijgewerkt.

## v1.7.2 (6-12)
- Tijdrit: Opnieuw laadt niet meer, je staat meteen weer aan de start (ook vanuit het pauzemenu). Omgereden lantaarnpalen, handwijzers en flitsers staan dan weer overeind, en je rijdt meteen tegen je nieuwe record of uitdager.

## v1.7.1 (4-12)
- Uitdagen gaat via een korte code (?uitdaging=6WEZVS2B): de link bevat geen tijd meer, de server legt je tijdrit uit de ranglijst vast. Met de link knoeien kan dus niet meer, en de naam gaat langs de bloklijst. Uitdagen kan met online opslaan aan. De links uit 1.7 (?daag=) werken niet meer.
- Privacypagina: uitdagingen worden een jaar bewaard.

## v1.7 (4-12)
- Deelkaartje "Versla mijn tijd!": na een tijdrit (knop Daag uit) en in de ranglijst onder de tijdritlijst. Op de telefoon opent het deelmenu met een plaatje (stad, tijd, startnummer en naam) en een link; op de computer gaan tekst en link naar het klembord.
- Wie de link opent, krijgt in het spel de uitdaging te zien en kan meteen die tijdrit rijden (ook in een stad die nog op slot zit). Onderweg tussentijden tegen de uitdager, na de finish of je hem verslagen hebt.

## v1.6.3 (4-12)
- Uitleg: de tekst over statistieken en online opslaan onderaan breekt nu af en loopt niet meer buiten beeld.

## v1.6.2 (3-12)
- Uitleg: de vier blokken staan in twee kolommen (twee rijen) en passen weer op het scherm; het laatste blok viel er rechts af.

## v1.6.1 (3-12)
- Tijdrit is overal één ronde. Oude tijdrittijden (2 of 3 ronden) zijn gewist, ook je eigen records.
- In de tijdrit geen fietsers en geen verkeer op de zijweg van kruisingen meer.
- Na een tijdrit op Ranglijst tikken: je nieuwe tijd staat er meteen in (de lijst wacht tot de tijd verstuurd is).
- Knoppen Racen / Tijdrit / Vrij rijden met meer ruimte rond de tekst.

## v1.6 (3-12)
- Nieuwe modus Tijdrit (naast Racen en Vrij rijden): alleen tegen de klok, zonder tegenstanders, verkeer of politie en zonder tijdslimiet. Iedereen rijdt in de John Hatchback zonder upgrades, dus de tijden zijn eerlijk te vergelijken. Geen geld of medailles.
- Tussentijden: bij elk checkpoint zie je groen of rood hoeveel je voor of achter ligt op de speler net boven je in de ranglijst, of op je eigen record. Na de finish zie je of je die speler voorbij bent.
- Ranglijst met keuze Tijdrit of Race. Racetijden tonen ook het niveau en de auto. De oude ranglijsttijden zijn gewist.
- Ranglijst-tab ingedeeld in groepjes met kopjes: stad, lijst, periode en jij in de lijst (anoniem of met naam).

## v1.5.1 (3-12)
- Ranglijst is een eigen tab (tussen Racen en Multiplayer): kies de stad en aller tijden of deze week, en zet daar ook meteen anoniem of met naam aan. De knop bij de stad is weg.

## v1.5 (3-12)
- Online ranglijst per stad: top 10 aller tijden en van deze week, met je eigen plek (ook buiten de top 10). Tik op een stad > Ranglijst.
- Beste tijden gaan vanzelf naar de ranglijst (met online opslaan aan), over alle niveaus; ook records van vóór deze versie.
- Per profiel kiezen: anoniem (standaard) of met naam en startnummer. Namen met grove woorden komen er anoniem in (bloklijst); Cliff kan woorden toevoegen en namen van een account verbergen met tools/account.sh.
- Wis je een profiel of je account, dan verdwijnen ook de tijden. Privacypagina bijgewerkt.

## v1.4.4 (2-12)
- Ondergrondse containers en bloembakken worden gezocht op lege plekken (geen huis of voortuin erachter), verspreid over de bebouwde kom. Containers staan nu in elk level met bebouwing (2 tot 6), ook weer in Simpelveld, en er zijn meer bloembakken.

## v1.4.3 (2-12)
- Omgereden verkeersborden en handwijzers: de paal valt nu mee om in plaats van te verdwijnen.
- Snelheids- en voorrangsborden staan op de stoep aan de kant van het fietspad, niet meer in voortuinen of huizen.
- Bushokjes en ondergrondse containers niet meer in voortuinen of heggen: het huis op die plek maakt plaats. Bloembakken staan tussen de huizen, niet meer voor opritten of tuinpaden. Gecontroleerd in alle levels: niets meer op een perceel.
- Twee-onder-een-kap: de topgeveltjes boven de voordeur zijn dicht, met een raampje en een kleine overstek.
- Theepothuis (Simpelveld): het einde van het rode tuinpad knippert niet meer.

## v1.4.2 (2-12)
- Zebrapaden zonder paaltjes op de stoep (staan er in het echt nooit).
- Verkeersborden (snelheid, voorrangsweg, zebrapad) botsen en vallen om als je er hard tegenaan rijdt, net als handwijzers en lantaarnpalen; in multiplayer bij iedereen.

## v1.4.1 (2-12)
- Racen: tekst "nog niet gereden" weg (de rij Makkelijk/Normaal/Moeilijk zegt genoeg); na een sync wordt het tabblad Racen bijgewerkt met records en medailles van je andere apparaat. Inloggen met Google getest op de iPhone: werkt.

## v1.4 (2-12)
- Online opslaan: je profielen staan ook online (account wordt vanzelf aangemaakt), synchroniseren bij opstarten en na elke opslag. Ander apparaat: inloggen met Google of koppelen met een code. Samenvoegen: geld opgeteld, auto's en upgrades behouden, hoogste medaille, snelste record.
- Zelf regelen bij Profiel > Online opslaan: Mijn gegevens (download) en Account wissen. Privacyverklaring op cliffwings.nl/parkstad-racer/privacy/. Beheer: tools/account.sh (inzien, wissen, herstel).
- Nieuwe server cliffwings-accounts (ook bruikbaar voor Heuvelland Racer). Wacht op jouw test met echt Google op de iPhone.

## v1.3.1 (2-12)
- Uitleg: kolom Besturing eruit (staat bij Instellingen), nieuwe kolom Politie, teksten nagelopen op de huidige versie (niet op Makkelijk, scooter/motor, slipstream, roekeloos = gestaakt, startnummer, Batterij sparen).
- Tab Samen heet nu Multiplayer, TEST-label weg.

## v1.3 (2-12)
- Samen racen: wie pas na het startsein klaar is met laden, start meteen ("De anderen zijn al onderweg") in plaats van eeuwig te wachten (laptop van een collega, sessie moest opnieuw); host stuurt het startsein opnieuw en wacht 40 s (was 25). Getest met twee bots, gast laadde 63 s.
- Naambordjes van spookauto's tijdens het laden voorbereid; haperlogboek legt ook geheugengroei van de browser, camera wisselen, botsingen van tegenstanders en nieuwe spookauto's vast.

## v1.2.9 (2-12)
- Haperingen: bandenrook wordt tijdens het laden voorbereid (gaf vermoedelijk ~130 ms haperingen bij de eerste slip, Heerlen 1-12 om 20:51) en staat in het haperlogboek; server geeft de laatste races met haperingen terug. Wacht op jouw testrit.

## v1.2.8 (1-12)
- Menu bleef vastzitten na het kiezen in een keuzelijst op de telefoon (bv. Moeilijkheid); vegen werkt nu weer.

## v1.2.7 (1-12)
- Eigen startnummer per profiel (Profiel > Startnummer, 0-99), ook zichtbaar bij samen racen (dubbele nummers mogen).
- Portofoon loopt niet meer achter: berichten die bij het uitspreken niet meer kloppen vervallen.
- Lopend verhaal bij een volgende achtervolging in dezelfde race (wederom geflitst, hoe het vorige keer afliep, opnieuw koppelen).

## v1.2.6 (1-12)
- Blauwe lamp van het zwaailicht eruit (kleurde vooral de politieauto zelf, ook bij nacht getest); knipperende lichtbalk blijft, flitser ongewijzigd.

## v1.2.5 (1-12)
- ONTSNAPT en AANGEHOUDEN blijven in beeld (niet meer overschreven door een checkpoint); ACHTERVOLGING GESTAAKT in beeld als de OC stopt; "wij zijn hem kwijt" zonder over tussendoor.

## v1.2.4 (1-12)
- Portofoon tijdens de achtervolging: door rood, aanrijding (auto, bestelbus, fietser, scooter, motor), lantaarnpaal, zeer hoge snelheid, berm, verkeerde weghelft, uit zicht, roekeloos rijgedrag; OC "denk om uw veiligheid" en "in verband met de veiligheid wordt de achtervolging gestaakt". Alle opnames door jou nagelopen.
- Na een botsing niet meer ineens met topsnelheid wegschieten (vastzitten = snelheid zakt naar wat er echt gebeurt). Nog niet door jou bevestigd.
- Rondvlucht over de route tijdens het laden, tegen de haperingen in ronde 1 op de iPhone. Nog niet bevestigd.

## v1.2.3 (1-12)
- Portofoon: "Het betreft een ... personenauto" (signalement werd verkeerd uitgesproken).

## v1.2.2 (1-12)
- Camera wisselen tijdens het rijden (C), achteruitkijken op B; controller (RT gas, LT rem, stick sturen, A handrem, X achteruit, Y camera, Start pauze); toetsen en controllerknoppen zelf instellen (pc/Mac), op telefoon alleen de controller als er een gekoppeld is. **Getest met een echte controller: werkt (jouw oordeel, 21-12).**

## v1.2.1 (1-12)
- Haperingen opsporen: elke hanger boven 0,1 s komt met plek en aanleiding in de log en de statistiek (jouw 2-3 korte hangers in Heerlen op de iPhone, 1-12).

## v1.2 (1-12)
- **Gedaan sinds v1.1:** samen racen (kamers, eigen of gelijke auto's met lakkleur, startnummers op het dak, zacht botsen), lantaarnpalen en handwijzers die afknakken, van de map gevallen: terug naar het checkpoint, achteruitkijken (C / ACHTER) en spiegel, portofoon zoals het echt gaat (jouw voorbeelden: roepnummer, roepnummer, over; OC; spoedmelding met toestemming) met gesproken berichten (Chatterbox, twee stemmen) en het signalement met de lakkleur van jouw auto.
- **Nog open:** alle 58 gesproken stukjes door jou laten beluisteren, haperen in ronde 1 op de iPhone nog bevestigen.

## v1.1 (uitgebracht 25-11)
- **Gedaan:** verkeer met de Car Kit van Kenney (CC0), in de verkeerskleuren gelakt (jouw eigen racers vond je mooier dan de gekochte modellen); balkons van de flats dicht en als één geheel; SnowWorld-naam op het hout; Glaspaleis-terras aan de achterkant.
- **Jouw oordeel 25-11:** nieuwe gebouwen Simpelveld, Voerendaal en Beekdaelen toppie; Cortenbach en Watertoren prima; rijgedrag tevreden (heel soms nog een stotter bij zijdelings botsen); mobiele besturing dik in orde; motorkapcamera mag wegblijven.
- **Ook gedaan:** stoomfluit: vijf losse tooten uit jouw gekozen opname (craigsmith, freesound 675313, CC0), willekeurig; vijf nieuwe auto's in de garage (Parkstad Estate, Rolduc Classic, Heuvelland Ranger met minder last van gras, Koempel Express, Buitenring R), garagelijst in twee kolommen; SnowWorld-voorkant en hotel naar jouw luchtfoto.
- **Nog open:** rijgedrag van de nieuwe auto's door jou testen. SnowWorld-hal als S-bocht: bewust gelaten (jouw keuze, 25-11).
- **Na v1.1:** plan maken voor multiplayer.

## Op weg naar v1 (single player), stand 24-11
- **25-11 afronding:** versienummer "v1.0" klein naast de titel in het menu (uit project.godot, application/config/version); Uitleg-pagina bijgewerkt (aanraakbesturingen, camera, Batterij sparen, checkpoints vóór de bezienswaardigheden, mini-leaderboard, flitsklassement); de spelmap is nu een git-repository (alleen lokaal, niet gepusht) met een eerste commit, zodat de broncode veilig is. Na jouw volledige test: tag "v1.0".
- ~~**Bezienswaardigheden op de terugwegen**~~ **gedaan 25-11**: Simpelveld (Sint-Remigiuskerk, Kasteel De Bongard), Voerendaal (Molen op de Vrouweheide, Station Klimmen-Ransdaal), Beekdaelen (Alfa-brouwerij, Kasteel Amstenrade, Nonke Buusjke).
- **Heerlen:** goed zo (24-11): ON I en Pancratiusplein in de eerste helft, Maankwartier en Kasteel Hoensbroek op de terugweg.
- **Brunssum:** goed zo (jouw oordeel, 24-11).
- **Moeilijkheid:** Moeilijk is pittig genoeg (jij wint, maar niet altijd). Normaal nog testen.
- **Volledige test** van de single player (geld, medailles, politie), zodra de rest van v1 af is.
- ~~**Dialectnamen op de plaatsnaamborden**~~ **gedaan 25-11** (zie Plaatsnaamborden).
- Handwijzers (echte richtingen) en fietsers: nog niet door jou bekeken.
- Al nagelopen door jou op de iPhone (24-11): zijdelings botsen tussen auto's, nieuw eindscherm, joystick bij de tabjes, camera, toetsenbord bij profielnaam, geen knipperen meer, menu's scrollen, geen zwarte balken, alle gebouwen goed voor nu.

Gebouwen die later nog een ronde naar foto's krijgen. Doen we in één keer zodra alle levels er staan.
Status: **goed** = naar jouw foto's nagelopen; **eerste versie** = gebouwd naar een paar foto's van Wikimedia Commons of naar een beschrijving, nog niet door jou bekeken.

| Gebouw | Level | Status | Wat nog kan beter / wat ik nodig heb |
|---|---|---|---|
| Parkstad Limburg Stadion | Kerkrade, finale | goed | 20-11: rotonde voor de hoofdentree vervangen door een plein met het zitobject: de zwarte vlakken van het Roda JC-logo als banken, de dunne cirkel als staande stalen ring, de letters als zitplaten (jouw keuze; het echte object heeft ook die vorm). |
| ON I / Mijnmuseum | Heerlen | goed | — |
| Pancratiuskerk | Heerlen | goed (jouw oordeel, 20-11) | — |
| Glaspaleis + kubus | Heerlen | goed voor nu (jouw oordeel, 20-11); **25-11 achterkant naar jouw foto**: verhoogd terras met brede trap naar het plein, glazen balustrade, grote palmen in witte bakken, parasols, glazen toren met pictogrammen, licht gestucte gevel, SCHUNCK in witte letters op donkergroen glas | Knik in de voorgevel en de gefacetteerde kubus zijn vereenvoudigd; verdiept terras met kelderpui ontbreekt |
| Abdij Rolduc | Kerkrade, finale | goed (jouw oordeel, 20-11) | Poortgebouw met twee rondbogen (deuren met bovenlicht, smeedijzeren hek), Mariabeeld in witte nis onder het opschrift; rood-witte luiken op alle vleugels; hoektorens met barokke kappen; middenrisaliet met ROLDUC-bord; apsis achter de kerk. Complex blijft ingekort. |
| Schacht Nulland | Kerkrade | tweede versie naar jouw foto's (23-11); **goed voor nu (jouw oordeel, 24-11)** | Na het stadion op het oostwaartse stuk, links van de weg. Zandkleurig gepleisterd blok op een donkere stenen voet met een rij grote rondbogen (diepe loggia's met balustrades) en kleine vierkante raampjes; het wapen als donker reliëf (twee steigerende gekroonde leeuwen met klauwen en gekrulde staart, schild met leeuw, kroon met bogen en kruis, naambalk "SCHACHT NULLAND"), ook op de lage vleugel; halfronde uitbouw met een rand van boogjes, hoge ronde toren met kroonlijst, ladderkooi en rood-witte vlag; twee sleuven met donkere kabelwielen, waaruit twee staalkabels in een rechte lijn schuin naar beneden lopen: het voorgebouw in, door twee vierkante openingen in de zijgevel weer naar buiten en verder het dak van de lage vleugel in; schuine muur met openingen; lage vleugel met blauwe boogramen en terras. Achterkant: rechtopstaand halfrond ventilatorhuis met de geribde kant naar achteren en een motor, ernaast de ventilatortoren van gestapelde uitlopende ringen. Voor het gebouw een zwart-rood diesellocomotiefje op spoor met dwarsliggers op een sokkel, en mijnkarretjes. Checkpoint "SCHACHT NULLAND". |
| Discovery Museum | Kerkrade | eerste versie naar jouw foto's (23-11); **goed voor nu (jouw oordeel, 24-11)** | Op de terugweg (noordwaarts), links van de weg. Hoge grijze doos met verticaal geribbelde bekleding, glasstrook en naambord; lage, brede groengrijze koepel in een betonnen bak met een lijn eromheen (23-11 lager gemaakt); lange donkere zwevende vleugel boven een glazen pui, groot raam aan het eind, rode paal en schuin oranje portaal; gestreept plein; bakstenen hal met paars bovendeel en groen blok erachter; schachttoren-kunstwerk naar jouw extra foto's (wit blok van planken, hoge kast van geperforeerde panelen, stalen kooi die naar rechts uitsteekt met staanders tot de grond, twee open schachtwielen (buitenring, binnenring, spaken) achter elkaar op één as met wat ruimte ertussen, toren tegen de bakstenen hal, dunne paal, rode wenteltrap tegen de bakstenen hal naar een bordes met reling en deur); in het grasveld vóór het museum eerst de kogelmolen op betonnen steunen en ~100 m verder de rode stoommachine met vliegwiel. Checkpoint "DISCOVERY MUSEUM". |
| GaiaZOO (uitkijktoren) | Kerkrade | eerste versie naar jouw foto (23-11); **goed voor nu (jouw oordeel, 24-11)** | Verderop op de terugweg, links: alleen wat je vanaf de weg ziet. Zwarte stalen toren (24 m) met ringvormige platforms, wenteltrap en vlag, achter een hek met struiken en bomen. Checkpoint "GAIAZOO". |
| Nieuwstraat / Neustraße | Kerkrade | goed (jouw oordeel, 20-11) | Geen middenberm meer (gewone straat met middenstreep); heggen met bomen langs de stoep; links Duits-ogende huizen (gestuct, donkere baksteen, zwarte bekleding), Lidl en MediaMarkt; rechts rode rijtjeshuizen met witte rolluiken en een flat met balkons; blauwe Duitse bushalte. De EU-grensborden staan er in het echt niet, maar blijven als herkenbare toevoeging (jouw keuze, 20-11). |
| SnowWorld + Wilhelminaberg | Landgraaf, finale | goed genoeg voor de herkenbaarheid (jouw oordeel, 20-11); **25-11 voorkant opnieuw naar jouw gemarkeerde luchtfoto en foto's**: van noord naar zuid terras, de drie huisjes (puntgevels naar het terras, westgevel van licht hout met SNOWWORLD), de glazen ingang iets terug, het restaurant met vijf puntgevels in het grote dak, Duijvestein (witte onderbouw, donker hout erboven) en het hotel naar jouw foto (wit blok met één lang steil leien dak naar een toren van donker hout, glazen entreepaviljoen met oranje houtwerk; lager dan de oude toren). In de finale staat SnowWorld 14 m verder van de weg (bredere voorkant). **Nice to have (jouw oordeel: nu al hartstikke tevreden):** de echte hal is in bovenaanzicht een S-bocht en wordt naar de top toe smaller (luchtfoto 25-11) | Hal tot op de top van de berg (met een knik: bovenste deel steiler), zonnepanelen, chaletgevels (FITNESS/WELLNESS/BEAUTY), glazen ingang met S-logo, hotel, trap met kunstwerk op de top naast de kop van de hal. Zendmast weggehaald (jouw keuze). Schachtwiel langs de toegangsweg bewust weggelaten (te druk). |
| Slot Schaesberg | Landgraaf | eerste versie naar jouw foto's (23-11); **goed voor nu (jouw oordeel, 24-11)** | Op de terugweg oostwaarts, links: ruïne in een vijver. Hoge vierkante toren met twee hoge zijmuren (rafelige bovenkant, natuurstenen hoekblokken) en grotendeels ingestorte voor- en achtermuur, daarin een zwarte stalen trappentoren met kruisverbanden en een vlag; lagere muur met kantelen en een stenen kruisvenster; lage ommuring op het eiland met loopbrug en donkere reling, brug van de bovenkant van de ommuring schuin naar beneden tot op de oever (pijler met boog, landhoofd), rood gebouwtje aan de overkant. Checkpoint "SLOT SCHAESBERG". |
| Kasteel Strijthagen | Landgraaf | eerste versie naar jouw foto's (23-11); **goed voor nu (jouw oordeel, 24-11)** | Noordwaarts, links, in de gracht: groot rechthoekig huis van natuursteen met baksteen, drie lagen ramen met witte kozijnen en donkergroene luiken, kelderraampjes, hoog donker schilddak met schoorstenen en dakkapel; uitgebouwde traptoren in het midden met tentdak; lage walmuur langs het water met twee ronde hoektorentjes (leien koepeldakje met spits); ouder gebouw met puntgevel; houten loopbrug op paaltjes van een opening in de walmuur over de gracht naar de oever. Checkpoint "KASTEEL STRIJTHAGEN". |
| Watertoren Rimburg | Landgraaf | eerste versie naar jouw foto's (23-11); **goed voor nu (jouw oordeel, 24-11)** | Verderop noordwaarts, links in de wei: achtkantige toren van donkere baksteen, naar boven smaller, witte hoekribben en banden, smalle raampjes en een rode deur; breder achtkantig reservoir op een witte uitkraging met ramen in rode kozijnen, donker tentdak; cortenstalen uitkijkbak links en rechts een schuine trap naar een balkon. Checkpoint "WATERTOREN RIMBURG". Prima zo (jouw oordeel, 25-11). |
| Megaland / Pinkpop | Landgraaf, finale | goed (jouw oordeel, 20-11) | Ovale renbaan met gras, lichtmasten en wit hoofdgebouw; podium met bonte roze pixelband en rond embleem (zonder het babylogo), ledschermen met PINKPOP, line-arrays, twee delaytorens, mixtoren, tentjes. Baan is kleiner dan in het echt. |
| Heilige Gregoriuskerk | Brunssum, finale | goed (jouw oordeel, 20-11) | Slanke betonnen toren met vierkante galmgaten en piramidekap (geen klok), kerkzaal met betonnen plint en baksteen erboven, achthoekige vensters, raamband met glas-in-lood, rond erkertorentje met witte kegel, betonblok ernaast, doopkapel met witte piramide vast aan de zijgevel (glazen tussenlid), drie verspringende rijen achthoeken op de zijgevel, ronde vijver met beeldengroep. |
| Clemensdomein (Oude Clemenskerk) | Brunssum | eerste versie naar jouw foto's (23-11); **goed voor nu (jouw oordeel, 24-11)** | Op het stuk naar het noorden vlak voor de heide, rechts op een begraste heuvel: wit gekalkt kerkje met donkergrijze plint, vierkante toren met steile leien naaldspits en kruis, galmgaten, muurankers 1746 en donkere deur; schip met donker zadeldak en rondboogramen, koor met hoog schilddak, lagere aanbouw met puntgevel. Langs de straat een bakstenen keermuur met scheve pijlers en gouden geometrisch hekwerk; ernaast een brok ruïne, grafkruizen, een taxus en bomen. Checkpoint "CLEMENSDOMEIN". |
| Vijverpark, oude gemeentehuis en Lindeplein | Brunssum | **goed (jouw oordeel, 25-11: mooier dan de 3D-luchtfoto)**; 25-11: nieuw gemeentehuis naar de andere kant van het plein (links, gezien vanaf de weg, zoals op de luchtfoto); de trap met waterval is nu berijdbaar (onzichtbare helling, eerst zakte je erdoorheen), en bij de trap is het hek aan de pleinrand open; daarna (jouw test): de onzichtbare botsing naast de trap weg (het hek begon precies bij de leuning), botsranden langs de buitenste leuningen zodat je niet van de trap af rijdt, het zwevende wiel vervangen door een sierboog op de bovenste tree (halve cirkel met binnenring, spaken en rozet, naar jouw foto) waar je niet doorheen rijdt, en de vijver/het park veel groter dan het plein (vijver ~110 x 140 m); eerste versie naar jouw foto's (23-11); **herzien 24-11 naar jouw kaart en foto's**: het Lindeplein ligt nu aan de weg, met de vijver erachter (trap met waterval naar beneden), op het stuk vóór de grote bocht (checkpoint "LINDEPLEIN"). Aan het eind van het plein het nieuwe gemeentehuis (gele baksteen, glazen pui, zwart trappenhuis, hogere schijf met lintramen, toren met stalen kroon, vlaggen). Het oude gemeentehuis met de bollenfontein staat op de buitenhoek van de bocht: je rijdt er over het Lindeplein recht op af, zoals op jouw foto. Tegenover het plein de Brikke Oave (gele baksteen, laag deel met hoge glazen puien, toren met glasbouwstenen en lantaarn met vlag, uitkragend blok met donkere ramen en de naam in rode letters, terras met loungebanken en tafels; de naam binnen de gevel met "Brikke" rood en "Oave" grijs). Een stukje verder richting de heide Steakhouse Dalmacija (donkerbruine baksteen, witte kozijnen met witte vitrage, rode luifelband met de borden "Steakhouse" en "Dalmacija", klein terras met grijze plantenbakken) met links een rood bakstenen buurpand met een grijze winkelpui. Checkpoint na de bocht weer "CENTRUM". Plein: grijze plantenbakken met schuine kanten en kale boompjes, betonnen bankjes, donker rond vlak, grondfontein, hoge masten met lichtsnoeren.; **goed voor nu (jouw oordeel, 24-11)** | In het centrum links van de weg (checkpoint "VIJVERPARK", vervangt "CENTRUM"). Eerst het oude raadhuis op de hoek: wit op een breukstenen plint, rondboogramen met crème kozijnen, gele lijsten en hoekblokken, middenrisaliet met puntgevel, balkon en bordestrap, leien schilddak met dakkapellen en een klokkentorentje met spits en windvaan; ervoor de bollenfontein. Daarachter het rode klinkerplein met plantenbakken, bankjes en lichtsnoeren, en de trap met de waterval naar beneden (groene sierhekken, boog met wiel). De vijver ligt 3,5 m lager dan de weg: de grond van het level heeft nu echte gaten (`pits`). Taluds, lage haag langs de weg, eilandje met treurwilg, fontein, beeld van twee bollen, moerascipressen. |
| Schachtwiel | Brunssum | goed (jouw oordeel, 20-11); **verplaatst 24-11** (Brunssum had te veel bij elkaar): nu op de terugweg aan de rand van de heide, links in het open heideveld, schuin naar het aankomende verkeer; checkpoint "SCHACHTWIEL" daar | Lichtgrijs wiel met vlakke velg en twaalf spaken, naaf op een stalen arm naar een staande plaat met ovaal gat op een betonnen voet, kabel naar een driehoekig betonnen anker, tegelpad, bloemenperkje en gedenksteen. |
| Brunssummerheide | Brunssum | goed (jouw oordeel, 20-11) | Bos van loofbomen en grove dennen (lange roodbruine stam, platte kroon) met een dichte struikrand langs de weg; heidevelden met paarse heide en strogeel gras, heidestruikjes, jonge dennetjes en berkjes, witte zandpaden en lichte zandvlakten; de sterrenwacht (laag beige gebouw met witte koepel, patrijspoorten, glazen uitbouw, vlaggenmasten en schotel) links van de weg vlak na de start. Geen vangrail: die hoort bij de Buitenring. |
| Station Simpelveld | Simpelveld, finale | goed (jouw oordeel, 20-11) | Straatkant: links het blok met de topgevel naar de straat (grote witte ramen, granieten plint, luik in de top), lage vleugel met drie dakkapelletjes en bloembakken, hoofdgebouw van drie lagen met witte windveren en hoedjes, dwarsgevel, rode en groene deur en een Nederlandse gevelvlag met de broeking langs de schuine stok. Perronkant met overkapping en terras. Nieuw in de Stationsstraat (alleen Simpelveld): het theepottenhuis (rode baksteen, gestreepte bogen, luiken, donkerblauwe theepotten met witte hartjes op consoles, zonder naambord, voortuintje met smeedijzeren hek en fiets) met een crèmekleurig buurhuis. |
| Stoomtrein Miljoenenlijn | Simpelveld, finale | goed (jouw oordeel, 20-11) | Zwarte loc met hoge schoorsteen, twee domen, grote koplamp boven op de rookkast, rode bufferbalk met twee lampen en twee rode baanschuivers, vier grote drijfwielen (zwarte spaken, rode band) en een voorloopwiel, rode biezen, cabine met ronde raampjes; tender met kolen; drie rijtuigen crème boven en rood onder met een rond grijs dak. |
| Huize Loreto | Simpelveld | goed (jouw oordeel, 20-11) | Symmetrisch: kapel in het midden met de puntgevel naar de straat (hoog spitsboogvenster met tracering, trap en portaal, hoektorentjes met pinakels, galerijen, kruis, steunberen, dakruiter), aan weerszijden een vleugel van vier lagen met gele en donkere sierbanden, rondboogfries, dakkapellen met trapgeveltjes en een kopbouw met trapgevel; laag muurtje met smeedijzeren hek. Iets dichter bij de weg gezet. |
| Sint-Remigiuskerk | Simpelveld | eerste versie naar jouw foto's (25-11), **goed (jouw oordeel, 25-11: toppie)** | Op de terugweg (x 260, noordwaarts) in het dorp, links: lichtgrijze breuksteen, hoge vierkante toren midden voor met leien naaldspits, gouden bol en kruis, vier uurwerken met daaronder drie galmgaten, rondboogportaal met groene bronzen deur en bordes; lage delen met lessenaarsdak naast de toren, schip met dakkapellen en dakruiter, langs beide kanten een rij kapellen met eigen puntdakjes, dwarspand en apsis; lage muur met pijlers en zwart hek, rode esdoorn bij de ingang. |
| Kasteel De Bongard | Simpelveld | eerste versie naar jouw foto's (25-11), **goed (jouw oordeel, 25-11: toppie)** | Verderop op de terugweg, buiten het dorp rechts in de wei achter een draadhek: gevels in banden van rode baksteen en lichte mergel (eigen textuur), grijze hardstenen hoekblokken, waterlijsten en vensteromlijstingen met witte kruisvensters; hoofdblok met hoog leien schilddak en schoorsteen, dikke ronde toren met kegeldak links, poortgebouw rechts met rondboogpoort, wapensteen en houten deur; brug met lage muurtjes, gebeeldhouwde stenen blokken en potten met geraniums; stenen bollen, treurwilg, schuurtje. |
| Molen op de Vrouweheide | Voerendaal | eerste versie naar jouw foto's (25-11), **goed (jouw oordeel, 25-11: toppie)** | Op de terugweg over het heuvelland (x -460, noordwaarts), rechts op een heuveltje: romp bekleed met donkere leien en kleine witte raampjes, witte band, donkergroene kap met naambord "OP DE VROUWEHEIDE", rode askop met witte ster, vier zwarte wieken met hekwerk die langzaam draaien, witte schoren en staart; halfrond bakstenen molenhuis met rondboogpui, raampjes en een molensteen; trapje van de weg omhoog. |
| Station Klimmen-Ransdaal | Voerendaal | eerste versie naar jouw foto's (25-11), **goed (jouw oordeel, 25-11: toppie)** | Verderop rechts: begane grond donkerbruine baksteen op een lichte plint, verdieping wit; donker pannendak met twee topgevels (witte windveren, donker vakwerk, consoles), dakkapel, twee witte dakruitertjes en een schoorsteen; witte ramen met roedes, rode en groene deur, blauw naambord (geen NS-logo); lage aanbouw met schilddak en groene deur; perron met abri en spoor erachter. |
| Alfa Bierbrouwerij | Beekdaelen | tweede versie naar jouw nieuwe foto's (25-11), **goed (jouw oordeel, 25-11: toppie)** | Langs de weg een lage witte hal met rood pannen-schilddak en rode dakrand, twee garagedeuren met ruitjes, drie bakstenen vakken met een beeld in reliëf en rode deuren, rode letters op het dak (gewone letters, geen logo) en een leien spitsje erachter; links van het laantje de witte brouwerij met hoge rondboogramen, kroonlijst en buitentrap, en een hoog wit blok met leien schilddak en drie schoorstenen (één dampt); een witte silo met trechter op een stalen poort; achterin het witte huis met rode luiken en rode houten top, het bakstenen huis met twee rondboogdeuren en bloembakken, en de witte poortschuur met rode top, rondboog en rode deur; op het gras het achtkantige glazen paviljoen met rode stijlen; achter alles de tanks. |
| Kasteel Amstenrade | Beekdaelen | eerste versie naar jouw foto's (25-11), **goed (jouw oordeel, 25-11)**; daarna bijgewerkt naar jouw foto's: ramen in de kopgevel van de linkervleugel, schoorstenen staan op het dak (zweefden), openslaande glasdeuren met rondboog en roedes, poort met vier hekpijlers (twee aan de stoep, twee verder naar achteren bij de oprit, met schuine hekken ertussen) van lichtgrijze steen met gedempte baksteenbanden en stenen bollen | Verderop in het heuvelland, rechts: oranjerode baksteen met grijze lisenen en banden, drie lagen hoge ramen, drie rondboogdeuren in het middendeel met fronton en rond venster, leien mansardedak met dakkapellen en schoorstenen; vleugel naar voren met in de hoek een toren met uurwerken, koepel en witte lantaarn met windvaan; grindplein, hekpijlers met stenen bollen, muurtje met zwart hek, bomen. |
| Nonke Buusjke | Beekdaelen | eerste versie naar jouw foto's (25-11), **goed (jouw oordeel, 25-11: toppie)** | In het bos (Schinveld), rechts: binnenplaats van grind onder hoge bomen met een lang wit vakwerkhuis (rode schoren, dakkapel, groene deur en luiken), een wit vakwerkhuis met strodak, een okergeel huis met bruin vakwerk in de puntgevel en een open schuur met strodak en kraampjes; groene tafels met rode banken. De struikenrand van het bos is daar weggehaald zodat je het ziet. |
| Carréboerderij (van jouw oudtante) | Simpelveld | eerste versie naar jouw foto's en de luchtfoto (25-11), **goed (jouw oordeel, 25-11: toppie)** | Vlak voor de bebouwde kom en vlak voor start/finish, op het laatste stuk (naar het westen), met een checkpoint "CARREBOERDERIJ" (zonder adres in het spel): gesloten vierkant van gele mergelblokken met oranjerode pannendaken rond een binnenplaats; links het woonhuis met hoge puntgevel en schoorsteen, ramen in brede omlijstingen van rode baksteen (ook dichtgemetselde) en een gedenksteen, lange zijgevel met twee rijen van vier ramen, daarachter een lagere stal; in het midden een lage poortvleugel met rondboogpoort en groene deuren; rechts de grote schuur met rond venstertje in de top en een grote rondboogpoort; achtervleugel; haag en een geknipte haagboog. |
| Kasteel Cortenbach | Voerendaal, finale | voorburcht goed (jouw oordeel, 20-11); **prima zo (jouw oordeel, 25-11)** | Poortgebouw met natuurstenen hoekblokken, rondboog met open rode deur, plaquette, twee vensters en wapenschild, schilddak met een grote leien ui; geelbruine hoevegebouwen met schilddaken en (rechts) dakkapellen; vierkante hoektoren rechts, ronde toren met spits links; open karschuur met rode palen, grind, haag en bomen. Het herenhuis in de gracht is nog de eerste versie (niet op deze foto's). Iets verder van de weg gezet. |
| Kasteel Puth | Voerendaal | goed (jouw oordeel, 20-11) | Lange poortschuur met pannendak en poortpaviljoen (puntgevel met stenen afdekking en rond venster, korfboog op stenen pilasters, open doorgang met smeedijzeren hek); rechts schietgaten in mergelblokken, links rondboogvensters en ovale gaten, lagere bijgebouwen aan de uiteinden. Herenhuis in de gracht: twee lagen tussen brede stenen pilasters, vijf traveeën, witte voordeur met trap, mansardedak met dakkapellen, stenen voet en bakstenen brug. |
| Maankwartier | Heerlen | tweede versie naar jouw foto's en de luchtfoto (23-11); **goed voor nu (jouw oordeel, 24-11)** | Op de terugweg, ~250 m na het centrum, rechts achter een stationsplein. Geen ronde ring meer: langs de weg een gevelwand van een lang wit gebouw met schuin aflopend dak, het brugdeel met twee grote bogen (spoor) en rode letters HEERLEN, een rood bakstenen blok en een wit blok met groen glas; aan de kant waar je aan komt rijden de gebogen vleugel om de hoek (lichte natuursteen, donkere plint met boogetalages zonder namen/logo's, grote poort met trap en roze binnenkant). Daarachter het binnenplein met gebouwen in wit stucwerk met boogramen en grijze/donkere baksteen, en de maantoren: roze ronde zuilengalerij, zwarte stalen toren met uitstekende ringen, gouden Romeinse cijfers, een halve maan met kraters, arm en windvaan met bol. Checkpoint "MAANKWARTIER". |
| Kasteel Hoensbroek | Heerlen | eerste versie naar jouw foto's (23-11); **goed voor nu (jouw oordeel, 24-11)** | Op de terugweg (westkant), na het Maankwartier, vlak voor de bocht terug naar Heerlen-Noord (Hoensbroek ligt ten noorden van Heerlen); rechts achter een grasveld met bomen, je ziet hem al van ver schuin vooruit. Hoofdburcht in de gracht: rode baksteen met vlakke natuurstenen hoekblokken, vensters met lichte omlijsting en rode luiken, grijze leien schilddaken met dakkapellen en schoorstenen; hoge ronde toren met spitse kegel; vierkante toren met uitlopende spitse kap en lantaarntje; twee torens met uivormige koepel; laag rond torentje vooraan in het water. Voorburcht met lange lage vleugels en hoge schilddaken, hoekpaviljoen en poorttorentje, boogbrug naar de hoofdburcht. Nieuw checkpoint "KASTEEL HOENSBROEK". |
| Kasteel Terborgh | Beekdaelen, finale | goed (jouw oordeel, 20-11) | Gesloten carré rond een grindbinnenplaats in de gracht: poortgebouw met puntgevel en rondboogdoorgang, brug met borstwering, banken en lantaarns; lange lage voorvleugel met kleine vensters en een halsgevel; hoofdhuis van drie lagen met kruiskozijnen, muurankers, dakkapelletjes en een tuitgevel op de kop; vakwerkhuisje en bomen aan de straatkant. 10 m verder van de weg. |
| Schinveldse bossen + AWACS | Beekdaelen (AWACS ook in de finale) | goed (jouw oordeel, 20-11) | AWACS nagebouwd: 707-romp met spitse neus, cockpitramen en zijgondels, pijlvleugels met vier motoren aan pylonen, hoge staart, radarschotel (zwart met witte streep en rand) op twee steunen, landingsgestel uit; hij daalt licht, alsof hij gaat landen. Bosrand: dichte strook struiken en jonge bomen in groen en geelgroen achter de berm. Naderingslichten: open grasstrook door het bos langs zijn baan met masten en dwarsbalken (in het echt net over de grens, net als de EU-borden een leuke toevoeging). Geen opschriften of emblemen. |
| Wegkruis met knotbomen | Beekdaelen | goed (jouw oordeel, 20-11) | Grijs stenen kruis met klaverblad-uiteinden op een getrapte sokkel, krans met rode en witte bloemen; twee knotlinden die zich splitsen in dikke rechtopstaande takken vol lichtgroene scheuten en een linde als rechte zuil; grasveldje met paaltjes. |
| Buitenring (weg, viaducten, portaalborden) | Finale | aangepast naar jouw foto's (20-11); **goed voor nu (jouw oordeel, 24-11)** | Middenberm met geleiderails aan beide kanten, asfaltberm en geleiderail langs de buitenkant (geen stoepen meer); twee verdiepte bakken met een betonnen barrier, schanskorvenmuur en groene terrasmuur, geluidsschermen erop en hoge lantaarnpalen; viaducten met slank dek, hekwerk en vier ronde pijlers; taluds met bomen; betonnen geluidsscherm met groeven; vier geasfalteerde vluchthavens met het blauwe vluchthavenbord (vrij van palen, borden en flitsers); grastegels in de berm op een paar plekken voor de afwatering; groene hectometerpaaltjes in de middenberm (geen reflectorpalen meer langs de buitenkant); blauwe bewegwijzering met de palen achter het bord (zonder afslagpijl: er zijn geen afslagen in het spel). Tracé blijft verzonnen. |

## Levels en racegevoel
- **Auto kantelt mee met hellingen (25-11, jouw melding "hij zweeft over de trappen, bij alle heuvels"):** de auto bleef altijd waterpas en hing op een helling half in de lucht. Nu kantelt het beeld van de auto (ook tegenstanders en politie) mee met de grond en zakt het tot op de helling; het botsblok blijft rechtop, dus rijden en botsen werken hetzelfde.
- **25-11, tweede ronde (verdeling van de checkpoints):** gemeten hoeveel meter er tussen de checkpoints zat; er waren stukken van 700-1000 m en een paar checkpoints vlak na de start. Nu:
  - Heerlen: Heerlen-Noord van vlak na de start naar het lege laatste stuk (688 / 284 / 372 / 706 / 715 / 534 / 411 m).
  - Brunssum: de Brunssummerheide van vlak na de start naar het laatste stuk over de heide (449 / 329 / 140 / 375 / 238 / 448 / 455 m).
  - Simpelveld: Stationsstraat weg (het station ligt nu eenmaal aan de Stationsstraat), Sint-Remigiuskerk eerder op de terugweg, Kasteel De Bongard aan de dorpsrand, nieuwe carréboerderij vlak voor start/finish (90 / 478 / 408 / 517 / 600 / 594 / 258 m).
  - Voerendaal: Centrum weg, molen eerder, station op het laatste stuk naar het oosten (180 / 311 / 337 / 493 / 569 / 500 m).
  - Beekdaelen: Schinnen weg (het plaatsnaambord staat er al), Alfa, Amstenrade (nu in het bos) en Nonke Buusjke (nu op het laatste stuk in de Schinveldse bossen) gelijk verdeeld (110 / 332 / 437 / 373 / 380 / 369 / 400 m).
  - Heerlen heeft nog twee stukken van ruim 700 m (Maankwartier en Kasteel Hoensbroek); daar ligt geen andere bezienswaardigheid tussen.
- **25-11 (jouw testrit na de nieuwe bezienswaardigheden):**
  - **Checkpoints vóór de bezienswaardigheid:** de poort staat nu 70 m vóór het punt (de finish blijft op de lijn), zodat je eerst de naam ziet en dan het gebouw. Geldt voor alle levels; de tijdlimiet en medailles rekenen automatisch mee.
  - **Nieuwe checkpoints** bij de nieuwe bezienswaardigheden: Simpelveld (Sint-Remigiuskerk, Kasteel De Bongard), Voerendaal (Molen Vrouweheide, Station Klimmen-Ransdaal), Beekdaelen (Alfa Brouwerij, Kasteel Amstenrade, Nonke Buusjke).
  - **Beekdaelen beter verdeeld** over de terugweg: Alfa bij z 200, Amstenrade bij z 380, Nonke Buusjke dieper in het bos bij z 740.
  - **AWACS minder vaak:** na elke overvlucht ruim 40 s niets (eerst kwam hij elke 24 s over).
  - **Sint-Remigiuskerk:** de lichte grond van het kerkplein lag over de weg; loopt nu tot de muur.
  - **Molen:** de heuvel lag over de stoep; kleiner gemaakt.
  - **Plaatsnaambord Simpelveld:** grotere letters (de kleine regel "gem. Simpelveld" bepaalt de maat niet meer).
  - **Gevonden bij het testen:** de finale startte niet meer in de vorige push (twee functies met dezelfde naam). Opgelost.
Uit jouw eigen testritten.

| Level | Wat | Toelichting / plan |
|---|---|---|
| Alle levels (gemeld 24-11, later) | ~~Heel soms een stotter bij zijdelings botsen tussen auto's: de auto wordt naar voren/achteren geduwd~~ **opgelost 24-11, door jou getest: werkt goed** | **Auto tegen auto (wat jij bedoelde):** twee auto's zijn botsdozen; schuur je langs een auto die iets schuin staat of een hoek naar je toe heeft, dan kreeg de botsrichting een stuk naar voren/achteren mee. Rijdt een van de twee sneller (inhalen terwijl je elkaar raakt), dan kreeg de snellere bij elk tikje een ruk naar achteren (in de test 1,5-3 m/s per tik) en de ander soms een duw naar voren, en het contact sprong elk beeldje tussen de twee auto's heen en weer. Nu: rijden twee auto's ongeveer dezelfde kant op (minder dan 35 graden verschil) en echt naast elkaar, dan duwt de botsing alleen opzij. Langs elkaar schuren remt de snellere een beetje af en trekt de langzamere een beetje mee (wrijving op het snelheidsverschil, eerlijk verdeeld). In de tests: geen rukken meer bij schuren, ook niet bij 10 m/s verschil. Achterop tikken (neus tegen achterkant) duwt de voorste nog wel naar voren, zoals hoort. **Ook gevonden en opgelost:** langs een rij huizen die een paar cm verspringen bleef de neus achter de hoek van het volgende huis haken.
| Alle levels (gemeld 24-11) | ~~Hoge prio: zijdelings botsen geeft raar gedrag~~ **opgelost 24-11** (jouw testrit: "al veel beter") | Oorzaak (nagebootst in een test): elk frame dat de auto een muur raakte ging er 28% snelheid af, ook bij schampen. Daardoor stond je bij een tik van 10 graden op 150 km/u binnen 0,2 s stil en plakte je aan de muur. Bij een andere auto werd je na een zijdelingse tik de andere kant op gelanceerd. Nu wordt per contact alleen de snelheid de muur in weggenomen (met een kleine terugstuit). Langs de muur verlies je snelheid naar hoe hard je erin stootte: schampen kost weinig, frontaal veel. Bij schampen draait de neus mee met de muur, zodat je erlangs schuurt. Racers duwen elkaar: allebei de helft van de botssnelheid. Achterop een even snelle auto tikken kost niets meer. Oorspronkelijke melding: Als je met de zijkant tegen iets botst (gebouw, muur of auto), reageert de auto vreemd. Eerst nagaan wat er precies gebeurt (wegschieten, vastplakken, rondtollen) en de botsingsrespons voor zijdelingse contacten aanpassen. |
| Alle levels (gemeld 23-11) | ~~ZSM: camera draait het gebouw in na een botsing~~ **opgelost 24-11, goed voor nu (jouw test)** | Tweede stap (door mij): de camera zit niet meer vast aan de draaiing van de auto, maar draait met een lichte vertraging mee (`CAMERA_YAW_RATE`). In een gewone bocht loopt hij een paar graden achter; na een botsing of spin volgt hij rustig in plaats van mee het gebouw in te zwiepen. In een test (35 graden tegen een muur) bleef de camera steeds vóór de muur. Bij resetten of wegzetten springt hij meteen mee. Eerste stap (door jou): Nu: sta je langer stil met de camera achter een muur, dan zoomt de camera in op de auto. Dat gebeurt bewust pas na een tijdje, anders springt de camera heen en weer als je snel langs een muur rijdt. Kan nog mooier. Oorspronkelijke melding: Als je tegen een gebouw botst, draait de achtervolgcamera mee en komt in het gebouw terecht, waardoor je niets meer ziet. Plan: de camera afschermen tegen gebouwen (raycast van de auto naar de camera en de camera vóór de muur zetten), en/of de camera bij een botsing niet laten meedraaien met een plotselinge draai van de auto. |
| Heerlen (getest 18-11) | ~~Bezienswaardigheden slecht verdeeld~~ **goed zo (24-11): Maankwartier en Kasteel Hoensbroek op de terugweg** | ON I en het Pancratiusplein liggen in de eerste helft van de ronde. De terugweg (via het zuiden, de westkant en het noorden, zo'n 2 km) heeft alleen straatbebouwing. Plan: een of twee Heerlense bezienswaardigheden langs de terugweg (bijv. Thermenmuseum, Maankwartier, station; foto's nodig), of het rondje inkorten zodat de terugweg korter wordt. |
| Heerlen (getest 18-11) | ~~Medailles veel te makkelijk~~ **opgelost 18-11** (zie bochtfysica) | Jij reed de hele race (2 ronden, 7,4 km) in 2:42,55. Dat is gemiddeld 45,6 m/s (164 km/u), bijna de topsnelheid van 166 km/u: je hoeft nergens af te remmen. Goud ligt op 4:07 (30 m/s gemiddeld) en is dus bijna een minuut te ruim. Ook de tijdslimiet per checkpoint (21 m/s gemiddeld) is erg ruim. Plan: goud rond 2:50 voor Heerlen (ongeveer 43 m/s gemiddeld), zilver en brons daaronder, en de checkpointtijd krapper (`GOLD_SPEED`, `SILVER_SPEED` en `AVG_SPEED` in `race.gd`). Daarnaast overwegen of bochten meer uitdaging moeten geven: de auto stuurt nu op elke snelheid even scherp, waardoor je vol gas door alle bochten kunt. |
| Kerkrade (getest 18-11) | Bezienswaardigheden slecht verdeeld (**opgelost 23-11: Schacht Nulland, Discovery Museum en GaiaZOO-toren op de terugweg**) | De terugweg (langs het stadion naar het oosten en via de oostkant terug naar de Nieuwstraat, zo'n 1,8 km) heeft geen bezienswaardigheden. Ideeën: Continium of GaiaZOO (foto's nodig), of Rolduc ook vanaf de terugweg zichtbaar maken. |
| Kerkrade (getest 18-11) | ~~Medailles veel te makkelijk~~ **opgelost 18-11** (zie bochtfysica) | Jij reed de hele race (2 ronden, 6,6 km) in 2:23,20, gemiddeld 46 m/s, praktisch de topsnelheid. Goud ligt op 3:40. Zelfde oorzaak als bij Heerlen: zonder bochtfysica kun je altijd topsnelheid rijden. |
| Landgraaf (getest 18-11) | Bezienswaardigheden slecht verdeeld (**opgelost 23-11: Slot Schaesberg, Kasteel Strijthagen en Watertoren Rimburg op de terugweg**) | De terugweg (voor SnowWorld langs naar het oosten en via de oostkant terug naar Schaesberg, zo'n 1,5 km) heeft geen bezienswaardigheden. |
| Landgraaf (getest 18-11) | ~~Medailles veel te makkelijk~~ **opgelost 18-11** (zie bochtfysica) | 3 ronden (8,3 km) in 2:59,81, gemiddeld 46 m/s (166 km/u), dus weer op topsnelheid. Goud ligt op 4:35,50. |
| Brunssum (getest 18-11) | ~~Bezienswaardigheden slecht verdeeld~~ **goed zo (jouw oordeel, 24-11)**: Clemensdomein en het schachtwiel op de terugweg | Schachtwiel en Gregoriuskerk liggen dicht bij elkaar; de terugweg (via de westkant door de heide, zo'n 1 km) en de heide zelf hebben geen herkenbare plekken. |
| Brunssum (getest 18-11) | ~~Gras/heide op de weg~~ **opgelost 18-11** | Heideplekken en zandduinen controleren nu hun hele omvang tegen de weg; een controlescript vindt in Brunssum geen plekken meer op de rijbaan. |
| Brunssum (getest 18-11) | ~~Brunssummerheide te kaal~~ **opgelost 19-11** | De heide moet veel bosachtiger aanvoelen: dichter dennen- en berkenbos met open heidevelden ertussen, in plaats van een open vlakte met losse bomen. Kan met `forest()` (al gebruikt in Beekdaelen) plus open plekken. |
| Brunssum (getest 18-11) | ~~Medailles veel te makkelijk~~ **opgelost 18-11** (zie bochtfysica) | 3 ronden in 3:07,33, terwijl je ook nog stilstond voor een screenshot; goud ligt op 4:03,50. |
| Alle levels | ~~Afsnijden over het gras loont~~ **opgelost 18-11** | Vooral in Brunssum kun je bochten flink afsnijden over het gras. Op gras moet de auto langzamer gaan en/of gaan glijden. Hoort bij de bochtfysica (zie "Later: meer auto's"). |
| Simpelveld (getest 18-11) | ~~Stoomtrein uit het zicht~~ **opgelost 19-11, verbeterd 20-11**: het spoor is nu een gesloten lus (westspoor 120 m verder, bochten aan beide einden). De trein staat 12 s op het station, rijdt de lus rond en wacht aan het noordeinde van het westspoor tot jij aan de oostkant rijdt; hij verdwijnt dus niet meer en je haalt hem elke ronde in. Het ballastbed heeft schuine kanten en een botsvorm: de auto rijdt over het spoor in plaats van erdoorheen, en de trein zelf is ook massief | De race tegen de trein is leuk, maar daarna staat hij achter het stationsgebouw en zie je alleen de rook. Plan: de trein elke ronde laten rijden (na het station door naar het einde van het spoor en buiten beeld terug naar het begin), zodat je hem elke ronde tegenkomt en inhaalt. Eventueel ook het spoor bij het station aan de straatkant leggen, zodat de trein daar zichtbaar stilstaat. |
| Voerendaal (getest 18-11) | Bezienswaardigheden | Verder in orde, op de standaardpunten na (medailles, afsnijden). Kasteel Puth en Cortenbach liggen allebei in de eerste helft; de terugweg over het heuvelland (zo'n 1 km) heeft niets. Ideeën: Kasteel Haeren, Hoenshuis, de Sint-Laurentiuskerk, of een kalkoven of uitzicht bij de Kunderberg (foto's nodig). |
| Beekdaelen (getest 18-11) | ~~AWACS niet te zien~~ **opgelost 19-11**: hij komt ongeveer 6 s na de start van voren op 38 m hoogte over de weg aanvliegen, ook in de finale | Verder in orde, op de standaardpunten na. Aan het begin zie je alleen de schaduw van de AWACS: hij vliegt recht boven je, buiten beeld van de volgcamera. Plan: lager vliegen en zijn baan zo leggen dat hij een paar honderd meter vóór je schuin over de weg komt, op het moment dat de race begint (en daarna elke ronde rond dezelfde plek). Hetzelfde nalopen voor de AWACS in de finale. |
| Finale (getest 18-11) | ~~Stoomtrein nooit zichtbaar~~ **opgelost 24-11** | Hij stond stil achter station Simpelveld. Nu ligt er buiten de ring een spoorlus (ballast, rails, dwarsliggers): het voorste rechte stuk loopt achter het perron evenwijdig aan de ring, het achterste 70 m verder weg. De trein rijdt in jouw rijrichting, stopt 8 s bij het station en rijdt meteen weer door, dus je ziet hem elke ronde ergens op de lus. |
| Finale (jouw opmerking, 23-11) | ~~Checkpointnamen klopten niet met de bezienswaardigheden~~ **opgelost 23-11** | Volgorde langs de ring nu: Kerkrade (stadion, Rolduc), Heerlen (ON I), Landgraaf (Pinkpop, SnowWorld), Brunssum (Gregoriuskerk), Simpelveld (station en stoomtrein, nieuw checkpoint), Beekdaelen (Terborgh), Voerendaal (Cortenbach); elk checkpoint net na zijn bezienswaardigheden, stadsranden bij hun eigen stuk. De Schinveldse bossen met de AWACS liggen nog bij start/finish (tussen Voerendaal en Kerkrade). |
| Alle levels | Verdeling bezienswaardigheden nalopen | Sinds de rondjes hebben alle gemeente-levels een terugweg zonder bezienswaardigheden. Dezelfde controle als bij Heerlen per level. |

## Online account: voortgang synchroniseren tussen apparaten (jouw idee, 2-12; gebouwd in v1.4)
- Eén cliffwings-account voor alle spellen (Parkstad Racer, later Heuvelland Racer): eigen server (Worker "cliffwings-accounts", map `accounts/`), per spel een eigen save. De server rekent niets uit; het spel voegt samen.
- Account wordt vanzelf aangemaakt (geen e-mail, geen wachtwoord). Ander apparaat: inloggen met Google (alleen een hash van het Google-id) of een koppelcode van 6 tekens, 10 minuten geldig. Inzien en wissen doet de speler zelf; herstel zonder Google met tools/account.sh. Inloggen met Apple kan pas met een betaald Apple Developer-account.
- Alle profielen syncen (max. 3). Een profiel met dezelfde naam op een nieuw gekoppeld apparaat wordt samengevoegd.
- Samenvoegen:
  - geld: wat je op elk apparaat erbij verdiend (of uitgegeven) hebt, wordt opgeteld
  - garage: alle auto's van beide apparaten, per upgrade het hoogste niveau
  - medailles: de hoogste; records: de snelste tijd
  - naam, startnummer, lak, gekozen auto: wat het laatst veranderd is
  - instellingen (besturing, geluid, moeilijkheid, Batterij sparen) blijven per apparaat
- Sync bij het opstarten en na elke opslag (na een race, in de garage); zonder internet speel je gewoon door.
- Later: online ranglijsten per circuit (tijden controleren met de racegegevens tegen valsspelen).

## Januari: iets voor wie alles al heeft (22-12)
Aanleiding: de dochter van een collega haalde in één dag alle doelen in alle gebieden.
- **Politiedienst:** je rijdt zelf de politieauto. Vrij te spelen met alle doelen in alle acht de gebieden; dan staat de politieauto in de garage en komt er een knop Politiedienst in het menu.
  - De meldkamer roept je op via de portofoon: een automobilist is veel te hard geflitst. Jij zet de achtervolging in, met zwaailicht en sirene, en houdt hem aan door hem in te halen en af te remmen.
  - Elke volgende melding is lastiger: snellere auto, meer verkeer, regen of nacht. Score = aantal aanhoudingen in één dienst, met een eigen ranglijst.
  - Is er al: politieauto, portofoon, flitsers, zelfrijdende tegenstanders. Nieuw: vluchtgedrag, het aanhouden, nieuwe portofoonteksten.
  - **Eerst een proefrit in Heerlen:** één vluchter, één aanhouding. Pas verder bouwen als dat leuk is.
- ~~**Gouden ster naast je naam** op de ranglijsten als je alles hebt gehaald~~ **gebouwd 22-12 (v3.2.2)**. Alle 7 doelen in alle 8 gebieden; geldt voor tijdrit, race en daguitdaging, ook voor tijden die je al had. Staat ook bij wie anoniem in de lijst staat.
- Alles omgekeerd rijden: zie hieronder bij de daguitdaging.
- **Groepsklassement** (voorkeur van Claude, liefst vóór het Slack-bericht): groep aanmaken, link delen, eigen ranglijst voor alleen die groep; groepen tegen elkaar op de gemiddelde tijd in de daguitdaging.
- **Vlaaikoerier:** zoveel mogelijk vlaaien bezorgen binnen de tijd. Elke botsing of te wilde bocht beschadigt de vlaai en kost fooi.
- **Race tegen de stoomtrein:** de trein vertrekt in Simpelveld, jij moet eerder bij het volgende station zijn.
- **Carnaval** (begin februari 2027): versiering langs de weg, een optocht op de weg, confetti bij de finish.
- **Ansichtkaart:** spel stilzetten bij een bezienswaardigheid, camera draaien, foto delen met "Groeten uit Parkstad".
- **Ronde van Parkstad:** alle acht gebieden achter elkaar, één totaaltijd, schade gaat mee.

## Later: daguitdaging uitbreiden (jouw ideeën, 9-12)
- **Omgekeerd rijden:** de route andersom. Meer werk: start, finish, checkpoints en bordjes staan in één richting.
- **Thema's op feestdagen:** ~~kerst~~ (gebouwd in v2.6.0, sneeuw in de daguitdaging op 24-26 december in v2.6.1), ~~oud en nieuw~~ (vuurwerk op 31 december en 1 januari, gebouwd 21-12), Sinterklaas, Pasen, Halloween enzovoort: versiering langs de route (bijv. kerstbomen en lichtjes, pompoenen), passende muziek, en de daguitdaging die dag in thema (kerst met sneeuw).
- **Door rood** als regel laten we weg: te willekeurig (of het licht rood is, hangt van het moment af).
- ~~**Avond met lantaarnpalen die branden**~~: was al zo sinds de nachtregel. Koplampen bij avond geprobeerd (20-12): bij de ondergaande zon zie je ze niet, dus weggelaten.

## Middellang: levels geografisch kloppend met OpenStreetMap (jouw idee, 1-12)
- Wegen, kruispunten en straatnamen van een gemeente uit OpenStreetMap (Overpass) halen en de routes daarop leggen.
- Gebouwen met vorm en hoogte uit de 3DBAG (heel Nederland, CC BY); de bezienswaardigheden blijven met de hand gebouwd.
- Naamsvermelding in de Uitleg: "© OpenStreetMap-bijdragers" (ODbL) en 3DBAG.
- Eerst één level (Heerlen) ombouwen en meten op de iPhone: echte straten hebben veel meer gebouwen.

## Lang: open wereld door heel Parkstad (jouw idee, 1-12)
- Stap 1: één stad uit OpenStreetMap (zie hierboven).
- Stap 2: de steden verbinden via de Buitenring.
- Stap 3: laden in vakken (streamen): de wereld in stukken die laden en verdwijnen terwijl je rijdt, zonder haperen; ~200 km² past nooit in één keer in een iPhone-browser.
- Verkeer en tegenstanders rijden dan over het wegennetwerk (uit OpenStreetMap) in plaats van over één vaste route; races worden routes door de open wereld.

## Later: replay om bugs te analyseren (jouw idee, 30-11)
- Tijdens elke race steeds de laatste 60 s onthouden (20x per seconde): je eigen auto (plek, richting, snelheid, gas/rem/sturen, op de grond), alle andere auto's, en gebeurtenissen (botsingen, palen, R, van de map vallen, verbinding weg/terug, ping, fps), plus versie, level en toestel.
- Knop "Replay opslaan" in het pauzemenu, en automatisch opslaan als je van de map valt. Opslaan op de multiplayer-server (Cloudflare-opslag, server opnieuw uitrollen); je krijgt een korte code (bijv. R-7KQX) die je aan Claude stuurt.
- Eerst een afspeelhulpmiddel voor Claude (in het echte level, camera vanuit elke hoek); later eventueel een replay-kijker in het spel zelf.

## Geld, auto's kopen en upgrades (eerste versie 19-11)
- Gebouwd: prijzengeld, flitspaalbonus, boetes, garage met 5 auto's, 4 upgrades in 3 niveaus en lakkleuren. Nog af te stellen na jouw testritten: bedragen, prijzen, en hoe veel sterker de tegenstanders per level worden.

### Oorspronkelijk plan (18-11)
- **Fictief geld verdienen:** prijzengeld per plaats in een race, en een bonus voor elke omvergereden flitspaal. Nu levert omrijden 5 s extra tijd op.
- **Boetes:** geflitst worden kost geld. Nu is het alleen een melding.
- **Uitgeven:** duurdere auto's kopen (snellere auto's met eigen handling, zie hieronder) en upgrades voor je auto (motor, banden/grip, remmen, eventueel nitro).
- Hoort samen met het afstellen van de tegenstanders en de moeilijkheid: met betere auto's of upgrades moeten de latere levels en hogere moeilijkheden haalbaar worden.

## Later: meer auto's
- **Automodellen verbeteren** (jouw wens, 20-11): de auto's zien er nog eenvoudig uit. Plan (24-11): online zoeken naar mooie, vrij te gebruiken modellen (CC0 of vergelijkbaar, low-poly zodat het op de telefoon soepel blijft).
- ~~**Eerst bochtfysica.**~~ **Opgelost 18-11:** grip van 15 m/s²; te snel een bocht in en je glijdt naar buiten. Met de handrem kun je driften. Bij hoge snelheid moet de auto minder scherp sturen en/of naar buiten glijden, zodat je voor bochten moet remmen. Zonder dat rij je in elk level bijna de hele race op topsnelheid (Heerlen en Kerkrade: gemiddeld 164-166 km/u).
- ~~**Ondergrond**~~ **Opgelost 18-11:** naast de weg (meer dan 3 m buiten het asfalt) halve topsnelheid en 55% grip.
- **Medailles: opgelost 18-11.** Goud = ideale rit + 6%, zilver + 20%, tijdslimiet per stuk + 45% (aangescherpt na jouw test: goud was ruim te halen). De ideale rit wordt per level berekend uit de bochten en de grip, optrekken en remmen van de auto, dus bij een andere auto rekent hij vanzelf mee.
  - Getest met een autopiloot zonder verkeer die netjes in zijn rijstrook blijft en voor bochten remt: in alle levels rond de goudtijd.
  - Een autopiloot die overal vol gas rijdt, haalt geen goud en geen zilver (Heerlen 4:05, Kerkrade 3:32), of de tijd loopt op (Brunssum).
  - **Handrem (23-11, jouw opmerking "doet niet wat een handrem doet"):** met gas erbij (of het automatische gas op de telefoon) remde hij helemaal niet en de auto draaide nauwelijks meer. Nu: gas telt niet zolang je de handrem vasthoudt, hij remt met 11 m/s² en de achterkant breekt veel sterker uit. Gemeten: een ruk van 0,3 s op 90 km/u draait de auto 37° om en zakt naar ~65 km/u, daarna trekt hij met gas weer recht op. Vasthouden op hoge snelheid met vol sturen = spin. Tegenstanders gebruiken de handrem niet. **Donuts (23-11):** onder 50 km/u met gas + handrem + sturen duwt de motor de achterkant rond: ruim twee rondjes in 4 s, binnen 6 m van de plek (niet in de uitleg: zelf ontdekken). Met piepende banden en **bandenrook** (23-11): zachte witte wolkjes achter de achterwielen bij slippen, donuts en de handrem; alleen bij jouw auto.
  - **Rijgedrag aangepast na jouw test (18-11):** de achterkant breekt nu uit in plaats van onderstuur, de handrem geeft een echte drift, en optrekken is trager zodat gras pijn doet. Jouw oordeel: "voelt al een stuk beter, nog niet perfect". Verder fijnstellen samen met de verschillende auto's.
- Snellere auto's met elk een eigen handling: topsnelheid, acceleratie, grip in bochten, glijden.
- Medailletijden en tijdslimieten pas definitief afstellen als die auto's er zijn. Anders moeten ze opnieuw. Mogelijke aanpak: tijden per auto(klasse), of goud alleen haalbaar met een snellere auto.

## Tegenstanders (eerste versie 18-11)
- ~~**Rokende banden voor de tegenstanders (jouw idee, 1-12)**~~ **gebouwd 20-12** (6 wolkjes per wiel, alleen binnen 60 m van de camera; ze roken zo'n 1% van de tijd). Samen racen (21-12): ook bij de auto's van andere spelers, berekend uit hun doorgestuurde snelheid en draaiing (geen serverwijziging). Oorspronkelijk: nu heeft alleen jouw auto bandenrook. Kan licht blijven: alleen bij tegenstanders binnen ~60 m van de camera, minder wolkjes per auto (8 in plaats van 18) en het rookmateriaal voorbereiden tijdens het aftellen (geen haperinkje bij de eerste wolk). Ze slippen weinig, dus meestal kost het niets.
- **25-11 (jouw volledige test op Normaal):** alle levels gereden: 2x goud, 2x zilver, 3x brons en een 4e plaats in Beekdaelen (met botsingen). Normaal lijkt goed in balans. **Finale:** de tegenstanders werden per level 2,5% sterker, ook in topsnelheid; in de finale reden ze daardoor ~195 km/u tegen 166 km/u van de startauto, op de lange rechte stukken niet bij te houden. Op Moeilijk kregen ze bovendien het héle voordeel van jouw auto erbij, dus een snellere auto of motor-upgrade hielp daar niets voor de topsnelheid. Nu: topsnelheid groeit 1,75% per level (grip, acceleratie en remmen nog 2,5%). **Jouw keuze (25-11):** op Moeilijk groeien de tegenstanders volledig mee met jouw auto en upgrades (Moeilijk blijft altijd even zwaar, het draait om rijden); op Normaal krijgen ze de helft van jouw voordeel, op Makkelijk 30%, dus daar maken upgrades het makkelijker. Normaal moet met de startauto te winnen zijn. Finale in de test: snelste tegenstander op Normaal ~2:35 (was ~2:32), op Moeilijk ~2:27 (was ~2:22). Wacht op jouw testrit van de finale (Normaal en Moeilijk).
- **25-11, finale op Normaal met de startauto (jouw testrit):** steeds 2e, omdat de koploper op de lange rechte stukken wegreed. Nu mogen de tegenstanders op Normaal hoogstens 6% sneller zijn dan jouw topsnelheid (Makkelijk 2%; Moeilijk ongewijzigd). In de test won de snelste tegenstander in ~2:40,0-2:40,8 (jij reed 2:39,5): spannend maar te winnen. Raakt alleen de latere levels (vanaf Simpelveld).
- **Finishlijn (25-11, jouw melding over de finale):** de geblokte lijn was maar 14 m breed (op de Buitenring liep hij half over de weg en over de middenberm) en de zwarte vakjes vielen weg tegen het asfalt. Nu twee rijen wit-zwarte vakjes over de volle breedte van de rijbaan (bij de Buitenring per rijbaan, niet over de middenberm). Op de poort staat nu gewoon "START / FINISH" (was "FINISH - START / FINISH"). Na jouw testrit: finale op Normaal gewonnen met 0,7 s, "prima niveautje".
- **Finishvolgorde (25-11, jouw melding):** je werd 2e terwijl je duidelijk achter nummer 2 finishte. Oorzaak: de tegenstanders telden pas als gefinisht ~10 m na de finishpoort (bij het begin van de route), dus ~0,2 s te laat. Nu finishen ze op precies dezelfde plek als jij.
- **Boetes (25-11, jouw keuze, zoals in de meeste racegames):** de boetes waren soms even groot als het prijzengeld (Beekdaelen: -1.300, uitbetaling 0). Nu kost geflitst worden geen geld meer: het gevolg is dat de politie achter je aan komt. Alleen aangehouden worden kost een boete (plus tijd), ontsnappen levert een bonus op. Vangnet: boetes kosten hoogstens de helft van wat je in een race verdient, dus goed rijden levert altijd iets op. Uitleg-pagina bijgewerkt.
- **20-11: Heerlen op Moeilijk te makkelijk** (jij won met 3 grote fouten nog met bijna 10 s). Oorzaak: de tegenstanders keken ~1,3 s vooruit in het snelheidsprofiel en reden een heel stuk voor elke bocht al op bochtsnelheid, terwijl het profiel het remmen al meeneemt. Nu 0,35 s. Gemeten met de Special op Moeilijk: Heerlen snelste tegenstander 160 → 147 s, Landgraaf 176 → 165 s, finale 122 → 118 s (die blijft dus ongeveer zoals jij hem goedkeurde). Opgehouden tijd in Heerlen 318 → 124 s. Op Normaal en Makkelijk worden ze in bochtige levels ook wat sneller. Wacht op jouw testrit.
- **20-11: Kerkrade op Moeilijk** (jij won met wat foutjes met 1,7 s): Moeilijk iets zwaarder gemaakt, niveau 1,04 → 1,052 en auto 1,025 → 1,04. Gemeten met de Special: Kerkrade snelste 125,1 → 123,7 s, finale 117,7 → 116,9 s. Wacht op jouw testrit.
- **20-11: Heerlen op Moeilijk nog te makkelijk** (met een flinke fout tegen een huis nog 4,6 s gewonnen). Per level instelbaar gemaakt: `hard_boost` (sterkere tegenstanderauto's) en `hard_catch_up` (inhaalhulp: ligt jij voor, dan krijgen tegenstanders achter je tot zoveel extra topsnelheid en acceleratie, maximaal bij 150 m achterstand; geen extra grip). Heerlen: 1,06 en 0,2; andere levels: geen. Getest met een 'spookrit' van jouw auto naast de weg (zonder verkeer): op 99% van de ideale rit verlies je in Heerlen nu met 0,8 s, op 96% win je met 0,5 s. Kerkrade op 99%: gelijk (0,1 s). Finale op 99%: 2,4 s verlies, dus mogelijk nu te zwaar, testen.
- ~~**Inhalen in bochten:**~~ **opgelost 21-12**: ze kijken nu langs de weg in plaats van recht vooruit. Frontale botsingen met tegenliggers in Heerlen, Kerkrade, Brunssum en Voerendaal samen: 29 → 1 per 2 minuten racen; ze halen even vaak in. Oorspronkelijk: de computercoureurs kijken bij het inhalen recht vooruit in plaats van langs de weg. In bochten zien ze een tegenligger daardoor soms te laat en botsen ze frontaal (in een test kostte dat de testspeler in Voerendaal zijn tijd).
- **Veel onderlinge tikken:** gemeten 21-12: nog 10-20 keer contact per 2 minuten voor het hele veld (7 auto's), nauwelijks echte botsingen; voorlopig goed zo. Oorspronkelijk: in het pakket botsen ze vaak tegen elkaar (100-240 tikken per race). Een tik kost maar 5%, maar ze kunnen netter afstand houden.
- ~~**Vastlopen**~~ **opgelost 24-11**: gemeten met een testrace per level (Normaal en Moeilijk, 7 tegenstanders): eerst 2-9 keer terugzetten per coureur per race, nu gemiddeld zo'n 1 keer per race voor het hele veld (Moeilijk 11 en Normaal 6, over alle 8 levels samen). Wat er mis was: (1) na de finish bleven ze remmen, en remmen bij stilstand is achteruit: ze scheurden met 43 km/u achteruit de berm in; nu rollen ze uit. (2) Na een klap stonden ze dwars of achterstevoren en bleven vol gas geven; nu steken ze even rustig achteruit met het stuur andersom en rijden dan door. Ver naast de weg sturen ze onder een flauwe hoek terug in plaats van dwars over de weg te schieten. (3) Op de tegenrijbaan remden ze voor een tegenligger; nu breken ze de inhaalactie af en sturen ze snel terug (een frontale klap kan nog, net als bij jou). (4) In de rij wachten achter verkeer voor rood telde als vastzitten; dat niet meer.
- ~~**Moeilijkheid instelbaar**~~ **gebouwd 19-11** (Instellingen > Moeilijkheid; Makkelijk 93% niveau en 25% meer tijd, Normaal 101,5%, Moeilijk 104% en 8% minder tijd). Oorspronkelijk idee (18-11): bijv. Makkelijk / Normaal / Moeilijk in het menu, met per stand een vermenigvuldiger op het niveau van de tegenstanders (en eventueel minder ruime tijdslimieten).
- ~~**Dure auto te sterk**~~ **gebouwd 20-11**: de maximaal opgevoerde Special won met veel fouten nog met 45 s voorsprong. Tegenstanders krijgen nu een deel van jouw voordeel ten opzichte van de startauto (snelheid, acceleratie, grip, remmen): 30% op Makkelijk, 50% op Normaal, 100% op Moeilijk (eerst 65% en 80%, beide te makkelijk na testen) (`DIFF_CATCHUP` in `race.gd`). Medailletijden en tijdslimieten worden daardoor ook strakker met een betere auto. Door jou getest (20-11): Moeilijk met de Special 3e, 2e en toen 1e; niveau goed.
- ~~**Tegenstanders bleven hangen achter twee auto's naast elkaar**~~ **opgelost 20-11**: ze wisselden alleen naar een strook die tientallen meters leeg was. Nu kiezen ze de strook waar ze het hardst kunnen (alleen de plek naast ze moet vrij zijn) en wisselen ze vlotter; meerijdend verkeer op de Buitenring rijdt in de linkerstrook duidelijk sneller. Gemeten in de Finale: langste keer vastzitten van 20 naar 9 s.
- ~~**Verkeer reed tijdens het aftellen door de startgrid**~~ **opgelost 20-11** (Finale): 200 m vóór de grid geen meerijdend verkeer.
- **Tegenstanders nu te traag:** Normaal is op 19-11 1,5% sneller gezet; nog testen of dat genoeg is. Heerlen, 18-11: jij won met 3:18,76, terwijl je "echt niet perfect" reed, en Sjef was 14 s langzamer. De ideale rit is 3:04, dus de beste tegenstander zou rond 3:10 moeten zitten op Normaal. Ze verliezen nu veel tijd door onderlinge tikken en vastlopen.
- ~~**Oude records**~~ **opgelost 19-11:** alle beste tijden zijn één keer gewist (in alle profielen, op elk apparaat); medailles bleven staan. Oorspronkelijk: je record in Heerlen (2:42,55) stamt van vóór de bochtfysica en is met de huidige auto niet meer te halen. Opties: records één keer wissen, of records per spelversie bijhouden.
- **Niveau afstellen** na jouw testritten (jij won makkelijk, 18-11): winnen ze te makkelijk of te moeilijk? Nu rijden ze 89-98,5% van de ideale snelheid.

## Slipstream (20-11, wacht op jouw testrit)
- **Opgelost 24-11, door jou; door mij nagekeken.** Op Moeilijk wordt jouw extra topsnelheid bij volle slipstream zo gekozen dat je 6,6 m/s (ca. 24 km/u) boven de topsnelheid van de tegenstanders uitkomt (`HARD_SLIP_PASS_SPEED`); minimaal +10% (`SLIP_TOP`). Een tegenstander in de slipstream van een andere haalt +10%, dus ca. 4,6 m/s: jij blijft sneller. Na het uitsturen zakt de slipstream snel weg, maar de opgebouwde snelheid loopt rustig terug (1,05 m/s², `HARD_SLIP_COAST`), zodat je een paar seconden hebt om de inhaalactie af te maken. De inhaalhulp van de tegenstanders in Heerlen (`hard_catch_up`) begint pas als jij voor ligt en is vlak na het inhalen nog klein, dus die maakt het niet ongedaan.
- **Gemeld 24-11: te zwak op Moeilijk.** In de slipstream haal je de tegenstanders niet in en bereik je hun snelheid niet eens. De slipstream moet genoeg extra snelheid geven om een inhaalactie te kunnen zetten, ook op Moeilijk (waar de tegenstanders sneller zijn). Plan: de bonus voor de speler groter maken (vooral de topsnelheid) en/of de tegenstanders op Moeilijk minder slipstream geven.
- Rij je 3 tot 30 m recht achter een auto die dezelfde kant op gaat (tegenstander, politie of verkeer), dan bouw je slipstream op: tot +5% topsnelheid en +30% acceleratie, dichterbij = sterker. Het bouwt in ongeveer een halve seconde op en zakt buiten de slipstream langzaam weg. In beeld staat dan SLIPSTREAM boven de snelheidsmeter. De tegenstanders (en de politie) hebben het ook.

## Politie (eerste versie 20-11, wacht op jouw testrit)
- Alle auto's (jij, tegenstanders, politie) zakten met hun wielen 22 cm in het asfalt: het botsblok zat te laag. Opgelost 20-11; racetests op alle levels en de inhaaltest slagen nog.
- Bijna-zwarte lak (leek op het asfalt) uit de garage, het verkeer en bij tegenstander Kevin gehaald (nu bordeauxrood en petrol); wie die lak had, krijgt de standaardkleur terug.
- Geflitst of een fietser aangereden (Normaal en Moeilijk, niet bij vrij rijden): een politieauto start 150 m achter je, met sirene (Nederlandse twee-toon, 3D-geluid) en blauwe zwaailichten. Uiterlijk naar jouw foto: witte stationwagen in de vorm van een Audi A6 Avant (grote donkere grille, smalle koplampen, dakrails, lichtbalk achterklep) met rood-oranje en blauwe schuine striping en een platte lichtbalk; geen tekst, embleem of merkteken.
- De politieauto groeit mee met jouw auto, inclusief upgrades (Normaal: 6% sneller, 15% meer acceleratie, 8% meer grip; Moeilijk iets meer), en rijdt met een eigen snelheidsprofiel. Alleen als jij hém raakt terwijl hij voor je rijdt, telt dat als tik.
- Hij haalt je in via de strook naast je, gaat vóór je rijden en remt af. Houdt hij je ongeveer 3 s vast (2,5 s op Moeilijk) of tik je hem 3 keer: **aangehouden**, boete (€ 300, meeschalend met het level) en 6 s eraf.
- Rij je 300 m voor hem uit, of duurt het langer dan 55 s en is hij minstens 80 m achter geraakt: **ontsnapt**, € 100 bonus. Hij start 120 m achter je. **24-11 (jouw melding "soms ontsnap ik terwijl hij naast me rijdt"):** na 55 s gaf hij het altijd op, ook als hij naast of vlak voor je reed. Nu gaat hij dan door; na 100 s breekt hij in elk geval af ("andere melding binnen"), zonder ontsnapbonus.
- Portofoonberichten in beeld met een krakend piepje (melding, "we zitten erachter", "we gaan ervoor rijden", bon of gestaakt).
- Maar één tegelijk, daarna 25 s rust. Aan/uit bij Instellingen; uitleg bij Help.
- Mogelijke vervolgstappen: politie ook zonder flitser op de Buitenring, meerdere eenheden, wegversperring.

## Geluid
- **Stoomtrein (23-11):** tsjoeken als loop uit "Steam Train Locomotive" (MeijstroAudio, freesound, CC BY 4.0), toonhoogte en tempo met de snelheid mee, hoorbaar tot ruim een kilometer. **Fluit goed genoeg voor nu** (jouw oordeel, 23-11): de eerste 4 s van "steam-train-whistle" (gadzooks, freesound, CC0), één keer bij het begin van het level (ook in de finale), bij vertrek uit het station en als hij weer langs de weg komt. Kan later nog beter (bijv. een andere opname of een dubbele toot).
- **AWACS (23-11):** motorgeraas uit "airplane pass" (Pixabay, freesound_community) als loop vast aan het vliegtuig: harder als hij dichtbij is, hoger/lager als hij nadert/wegvliegt. (Eerst de hele opname getimed op het overvliegen, maar dat liep uit de pas omdat jij in de tussentijd doorrijdt.)

## Straatbebouwing
- ~~**Standaard rijtjeshuizen in plaats van de generieke flatblokken**~~ **gebouwd 23-11** (jouw wens, 20-11). Zeven huistypes (`scripts/levels/houses.gd`): rijtjeshuizen, twee-onder-een-kap (jaren dertig, met erker en topgeveltje), vrijstaand (topgevel naar de straat, garage, boom), mijnwerkerswoningen (laag met steil dak en dakkapellen), Limburgse hoeve (witte gevel, poort, luiken, vakwerk), flat en winkelpanden met luifels. Voortuinen met heg en tuinpad. Per huis een eigen gevel- en dakkleur.
  - Mix per gemeente (`street_mix` in elk level): Heerlen winkels en flats; Kerkrade rijtjes en mijnwerkerswoningen; Landgraaf rijtjes en twee-onder-een-kap; Brunssum mijnkolonie; Simpelveld, Voerendaal en Beekdaelen vrijstaand en hoeves.
  - Snel: elk type is één mesh, langs de weg via MultiMesh; in een drukke straat 30-75 tekenopdrachten extra.
  - **Muurschilderingen in Heerlen (23-11):** eigen ontwerpen (geen namaak van bestaande werken) op blinde zijgevels van flats en winkelpanden die echt vrij staan (gekozen nadat kruisingen en borden hun plek hebben, minstens 7 m open ervoor, minstens 110 m uit elkaar; zo'n 11 in heel Heerlen; niet op woonhuizen, zoals in het echt): geometrische vlakken, golven, heuvellandschap met zon en vogels, mijnwerker met helmlamp, bloem. In de shader getekend (`scripts/mural.gdshader`), elke muur anders.
  - ~~De Nieuwstraat in Kerkrade gebruikt nog zijn eigen huizen~~: klopt zo, die is bewust naar jouw Street View-foto's gebouwd. Eventueel later: eventueel meer variatie (hoekpanden, kerkjes, bedrijfspanden, tuinen met schuurtjes); jouw oordeel op de telefoon.

## Nederlandse verkeerselementen (eerste versie 18-11)
- Fietspaden, fietsers, zebrapaden, borden, bushaltes, flitspalen, bloembakken en containers staan erin; rotondes en drempels bewust niet (jouw keuze).
- Aangepast na jouw test (18-11): haaientanden bij zebrapaden weg, abri's met de lange open kant naar de stoep, ondergrondse containers op z'n Nederlands, grotere flitspaal op de band die je omver kunt rijden (+5 s).
- Aangepast na jouw test (19-11): zebrabord L2, modern bushalteperron met geleidelijn en abri (geen H-bord), voorrangsborden alleen vlak voor kruisingen, handwijzers (pijlbladen) op de hoek van de kruising, 50-bord niet bij het plaatsnaambord, borden met grijze achterkant, 100-bord en hectometerpaaltjes passend, borden niet achter lantaarnpalen.
- **Handwijzers 25-11, tweede ronde:** bladen iets groter (2,5 m lang).
- **Handwijzers 25-11 (jouw foto):** geen witte streep meer tussen het blauwe vlak en de punt, een hogere en dikkere mast (bladen op 3,3-4,3 m) en geen kilometers meer, zoals in het echt.
- ~~Handwijzers met verzonnen richtingen en afstanden~~ **opgelost 24-11:** elk blad wijst nu alleen een zijweg op die ongeveer de echte kant van die plaats op gaat (binnen 65 graden), met de echte afstand hemelsbreed vanaf het centrum plus een kwart omrijden. Naast de Parkstad-gemeenten ook Hoensbroek, Schinveld, Ubach over Worms, Eygelshoven, Bocholtz, Klimmen, Nuth, Schinnen, Valkenburg, Gulpen, Maastricht, Sittard, Geleen, Aken, Herzogenrath en Geilenkirchen. Voorbeeld Brunssum, westwaarts: links Simpelveld 16 en Heerlen 8, rechts Schinveld 4.
- ~~Fietsers verdwijnen even waar een gebouw of plein over het fietspad ligt~~ **opgelost 24-11:** ze werden onzichtbaar op het hele terrein rond een bezienswaardigheid (in Heerlen 15% van de tijd), terwijl het fietspad daar gewoon doorloopt. Nu verdwijnen ze alleen als er echt een muur of gebouw op het fietspad staat; in alle levels gebeurt dat nu nergens meer.

## Plaatsnaamborden
- **25-11, naar jouw Street View-foto's: elke gemeente een eigen bord.** Frame van palen met een dwarsbalk, met daarin een stapel panelen:
  - Heerlen: geel frame, "Heerlen / Heële", twee schrikhekken (Valkenburgerweg).
  - Kerkrade: geel frame, alleen "Kerkrade" (geen dialectnaam, zoals op de foto), 50-bord, twee schrikhekken.
  - Brunssum: goudkleurig frame, "Brunssum / Broenssem" (met dubbel s, de oude "Broensem" klopte niet), het blauw-witte "Host to / Home to you!"-paneel (zonder NAVO-logo), "Partnergemeente Alsdorf" en een welkomstrook in vier talen.
  - Simpelveld: blauw frame, "Simpelveld / Zumpelveld / gem. Simpelveld", wit paneel met golvende heuvels (geel, groen, rood) en de naam (zonder het vlindertje).
  - Voerendaal: geel frame, "Voerendaal / Voelender", 50-bord met "welkom !" (zonder gemeentelogo), twee schrikhekken (Putterweg).
  - Beekdaelen: elke kern een eigen bord; het dorp in het level is Schinnen: "Schinnen / Sjènne" met een wit vlakje met silhouet (kerk, huizen, molen), zone 30, "Welkom" en een schrikhek. (Schinveld / Sjilvend heeft hetzelfde soort bord, maar dat dorp ligt niet op de route.)
  - Landgraaf blijft zoals het was (Sjaasberg, naar jouw eerdere foto).
- **Alle borden zoals het Landgraaf-bord** (jouw voorkeur, het meest realistisch):
  - bovenaan de plaatsnaam in blauw met witte letters;
  - daaronder een wit bord met blauwe letters en de dialectnaam van de wijk of kern;
  - tussen twee gele palen.

  Daarvoor per level de juiste kern op de plek van het bord nodig, plus de dialectnaam (het liefst van een foto, zoals bij Sjaasberg).
- Landgraaf/Sjaasberg (gele palen) is naar jouw foto.
- Plaatsnaamborden staan sinds 19-11 minstens 10 m van een lantaarnpaal.

## Instellingen
- **Hoofdvolume (25-11, jouw wens):** bij Geluid een slider "Hoofdvolume" boven Muziek, Effecten en Motor en banden.

## Profielnaam
- **24-11 (jouw melding):** in het leaderboard en de uitslag staat nu je profielnaam in plaats van "JIJ"/"Jij" (lange namen worden afgekapt met ...).
- **Geen toetsenbord op iOS bij het hernoemen:** op de telefoon (web) opent nu het invulvenster van de browser zelf, waarbij het toetsenbord gewoon verschijnt. Werkt op jouw iPhone (24-11). Getest in Chrome met een nagebootste telefoon (naam aangepast en opgeslagen); op de iPhone nog niet getest. Op de computer blijft het venster in het spel.

## Eindscherm
- **Flitsklassement (24-11, jouw idee):** in het eindscherm twee tabjes, Uitslag en Flitsklassement. Het flitsklassement zet iedereen op volgorde van de hoogste snelheid waarmee hij geflitst is, met de plek (het dichtstbijzijnde checkpoint); wie nooit te hard langs een paal reed staat eronder als "keurig". Past op jouw iPhone 17 (net). Het eindscherm schaalt mee met de schermhoogte, dus op elk toestel van 16:9 of breder ziet het er hetzelfde uit (kleiner, maar het past). Ook de tegenstanders worden nu gemeten (zonder flits, boete of politie). Onderaan: welke flitspalen zijn gesloopt en door wie (jij, een tegenstander, of zelfs de politie). Jij staat er met je profielnaam in, niet als "Jij". Een gesloopte paal meet daarna niets meer. Loopt bij gefinisht nog mee terwijl de anderen binnenkomen.
- **24-11 (jouw wensen):** na de finish (en als de tijd op is) verdwijnt het mini-leaderboard rechtsboven, de uitslag staat dan toch in beeld. De uitslag en het flitsklassement staan in twee kolommen naast elkaar (plaats 1-4 links, 5-8 rechts), zodat het eindscherm een stuk minder hoog is. De knoppen onder in het paneel (Volgende, Opnieuw, Garage, Menu, en in het pauzemenu Doorgaan enz.) zien er nu uit als knoppen: gevuld vlak met een gele rand; de geselecteerde knop heeft een witte rand. De tabjes zijn gebleven zoals ze waren.
- **24-11 (jouw test):** tikken op de tabjes in het eindscherm liet de stuurjoystick naar je vinger springen. Nu verdwijnen de aanraakknoppen zolang het eindscherm of het pauzemenu in beeld is, en reageren joystick, pijltjesvlakken en kantelen dan niet; bij Doorgaan komen ze terug.

## HUD
- **Mini-leaderboard (24-11, jouw wens):** rechtsboven de coureur voor je, jijzelf (geel, met je plaats van het totaal) en de coureur achter je, met het verschil in seconden: oranje + = hoeveel hij voor ligt, groen - = hoeveel jij voor ligt. Ben je eerste of laatste, dan zie je twee achter of twee voor je. Het verschil wordt gemeten (per 5 m onthoudt het spel wanneer elke coureur daar was), dus het klopt ook in bochten en bij verschillende snelheden. De oude x / 8 rechtsboven is weg. Linksboven staan titel, tijd, racetijd en ronde/checkpoint nu samen in één half doorzichtig blokje. Bij vrij rijden geen leaderboard. **24-11 (jouw test, de verschillen sprongen heen en weer):** het spel onthoudt nu per 2 m precies wanneer elke coureur daar was (tussen twee beeldjes in berekend) en rekent tussen die punten door; het verschil staat in duizendsten zoals in de racerij (+1.234) en wordt vier keer per seconde ververst. In een test liep het vloeiend op en af.
- **Snelheidsmeter (24-11, jouw wens):** streepjes korter en dunner, en streepjes en getallen schalen nu mee met de maat van de meter. Op de telefoon (kleinere meter) staan de getallen daardoor niet meer tegen de streepjes aan.
- ~~**Snelheidsmeter:** PARKSTAD stond tussen de getallen 80 en 100~~ **opgelost 18-11**: PARKSTAD, de digitale snelheid en km/u staan nu gecentreerd onderin de meter, in het vrije stuk onder de naald.
- Mobiele besturing: Joystick + knoppen is sinds 20-11 de standaard (jouw keuze); Pijltjes en Kantelen blijven te kiezen in Instellingen. **Prima zo (jouw oordeel, 21-12).** Eerder gepland: later opnieuw bekijken (gevoeligheid, plek en grootte van de vlakken, eventueel keuze in het pauzemenu). Kantelen werkt (door jou getest op de telefoon, 20-11). Joystick bevalt jou (24-11); Pijltjes en Kantelen zijn door anderen nog niet uitgebreid getest.

## Camera (24-11, jouw wens)
- **24-11 (jouw test):** op de telefoon verdween de auto bij Achter en Dichtbij achter de snelheidsmeter (die staat daar onderin het midden). Nu kijkt de camera op de telefoon iets meer omlaag, zodat de auto boven de teller staat.
- Vier standpunten, te kiezen bij Instellingen > Camera en in het pauzemenu (knop "Camera: ..." wisselt meteen): Achter (standaard), Achter hoger en verder, Achter dichtbij, Bumper (geen auto in beeld, vast op de auto). De keuze wordt onthouden. Eventueel later: een echte motorkapcamera waarbij je de motorkap ziet.

## Menu's scrollen op de iPhone (24-11)
- **Opgelost 24-11, door jou getest:** het vegen luisterde alleen naar 'vinger 0'. Chrome op Android en mijn testbrowser nummeren vingers vanaf 0, maar Safari op de iPhone geeft elke aanraking een willekeurig groot nummer, dus op de iPhone werd elke veeg genegeerd. Nu onthoudt het menu welke vinger veegt (zoals de rijknoppen al deden). In een test met zo'n groot vingernummer scrolde de oude code niet en de nieuwe wel.

## Beeld op telefoon (19-11)
- **Batterij (24-11, jouw melding "vreet batterij"):** gemeten: het rekenwerk van het spel zelf is licht (minder dan 1 ms per beeldje op de Mac); de batterij gaat vooral naar het tekenen. Daarom:
  - tijdens het racen maximaal 60 beeldjes per seconde (een 120 Hz-scherm zou anders het dubbele tekenen);
  - in menu's, garage, laadscherm, pauzemenu en eindscherm maximaal 30;
  - op de telefoon een schaduwkaart van 2048 in plaats van 4096 pixels (op 90 m schaduwafstand geen verschil te zien);
  - nieuwe instelling **Batterij sparen** (Instellingen, onder Camera): racen op 30 beeldjes per seconde en zonder zonschaduwen.
  Op de desktop gecontroleerd (menu 30, race 60 of 30, pauze 30). In de browser kon ik het niet nameten (de testbrowser tekent zelf al maar 30 keer per seconde); jouw indruk op de iPhone telt.
- **Zwarte balken links en rechts op de iPhone (24-11, jouw melding):** de pagina vroeg Safari niet om het hele scherm te gebruiken (viewport-fit=cover), dus hield Safari de stroken bij de Dynamic Island en de ronde hoeken zwart. Nu loopt het beeld tot de randen; de HUD, de snelheidsmeter en de aanraakknoppen blijven zelf binnen het veilige gebied (`screen_fit.gd` leest de randen van de iPhone uit). Door jou getest op de iPhone 17: geen zwarte balken meer.
- **Icoon in het browsertabblad (24-11):** Godot zette bij het opstarten zijn eigen logo neer; nu zet het spel het Parkstad Racer-icoon terug (gecontroleerd in Chrome).
- Knipperende vlakken (akkers, heide) op telefoons: overlappende vlakken hebben nu elk een eigen hoogte en de camera een grotere near-afstand. Door jou niet meer gezien op de iPhone (24-11).
- Gebouwen hebben hele verdiepingen: de onderste ramen zitten niet meer half in de grond.
- Testmodus ook op telefoon: vijf keer snel op de titel tikken. In testmodus zijn alle auto's en upgrades gratis, met een knop om upgrades terug te zetten (20-11), om tegenstanders en beloningen te kunnen testen.
