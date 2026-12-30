// Accounts van cliffwings-spellen (Parkstad Racer, later Heuvelland Racer en andere).
//
// Een account heeft geen e-mail en geen wachtwoord: het spel maakt er vanzelf een aan en
// krijgt een geheime sleutel (token) die alleen op dat apparaat staat. Een ander apparaat
// koppel je met een code van 6 tekens die 10 minuten geldig is; dat apparaat krijgt een eigen
// token. Per spel staat er één save (JSON). De server rekent niets uit en voegt niets samen:
// dat doet het spel zelf, zodat elk spel zijn eigen regels heeft. Een save heeft een
// versienummer (rev); wie een oude rev meestuurt krijgt 409 terug met de nieuwste save.
//
//   POST /account               -> {"account":"K7QX3MPA","token":"..."}   nieuw account
//   GET  /me                    -> {"account":"K7QX3MPA"}                (met token)
//   GET  /save/<spel>           -> {"rev":3,"data":{...}}  (rev 0 en data null: nog niets)
//   PUT  /save/<spel>           <- {"rev":3,"data":{...}}  -> {"rev":4}, of 409 {"rev":5,"data":{...}}
//   POST /link                  -> {"code":"AB3K7Q","expires":600}       koppelcode (met token)
//   POST /claim                 <- {"code":"AB3K7Q"}  -> {"account":"...","token":"..."}
//                                  Met de token van het vorige account van dit apparaat erbij
//                                  vervalt die token; heeft dat account dan geen apparaten
//                                  meer, dan wordt het met zijn saves gewist.
//   POST /admin/link            <- {"account":"K7QX3MPA"}  -> {"code":...}  herstel met de hand
//   GET  /export                -> alles wat er van je eigen account is (met token; inzage)
//   POST /delete                -> je eigen account wissen, op alle apparaten (met token)
//   POST /admin/show            <- {"account":"K7QX3MPA"}  -> alles wat er van dat account is (inzage)
//   POST /admin/delete          <- {"account":"K7QX3MPA"}  -> account met saves, apparaten en Google weg
//                                  (Authorization: Bearer <ADMIN_KEY>, geheim op Cloudflare)
//   GET  /auth/google/start?login=<id>&back=<url>   -> naar Google (in de browser, de hele pagina)
//   GET  /auth/google/callback  <- Google stuurt de browser hier terug -> terug naar <back>
//   POST /auth/poll             <- {"login":"<id>"}  (met token) -> {"pending":true}, of
//                                  {"account","google":true} en bij een ander account ook "token"
// Inloggen met Google: het spel kiest zelf een willekeurige login-id, stuurt de pagina naar
// /auth/google/start en vraagt na terugkomst met /auth/poll hoe het afliep. Hoort de Google-
// identiteit al bij een ander account, dan gaat dit apparaat naar dat account (zoals bij een
// koppelcode); anders hangt Google voortaan aan het account van dit apparaat. Van Google
// bewaren we alleen een hash van het vaste id ("sub"): geen naam, geen e-mail (scope: openid).
// Geheimen op Cloudflare: GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET. Lokaal testen zonder Google:
// FAKE_GOOGLE=1 in .dev.vars, dan geeft /auth/google/start?...&fake=<naam> die naam als id.
// Met token: header "Authorization: Bearer <token>".
//
// Ranglijsten (per spel en level, één regel per profiel):
//   POST /score/<spel>          <- {"pid","level","ms","name","num","star"} (met token) -> {"ok":true,"blocked":false}
//                                  Bewaart de beste tijd aller tijden en van deze week. "name" leeg = anoniem.
//                                  De naam geldt meteen voor alle tijden van dat profiel.
//                                  Optioneel "info" (hoe gereden, wordt getoond) en "splits" (tussentijden in ms).
//   GET  /chase/<spel>/<level>?pid=<pid>  -> {"target":{rank,name,num,ms,splits},"me":{ms,splits}}
//                                  tegen wie je rijdt: de tijd direct boven de jouwe (zonder eigen
//                                  tijd: nummer 10 of de laatste), met tussentijden
//   POST /score/<spel>/forget   <- {"pid"} (met token): tijden van een gewist profiel weg
//   GET  /board/<spel>/<level>?period=all|week&pid=<pid>  -> {"total","week","top":[{rank,name,num,ms,star,me}],"me":{rank,ms}}
//                                  (token mag, dan staat je eigen plek erbij; namen op de bloklijst of
//                                  van een verborgen account komen als "" = anoniem terug)
//   POST /share/<spel>          <- {"pid","level","name","num"} (met token) -> {"code"}
//                                  deelcode voor "Versla mijn tijd!": legt je tijd (en tussentijden) uit
//                                  de ranglijst vast, zodat de link zelf geen tijd bevat
//   GET  /share/<code>          -> {"game","level","ms","splits","name","num","ghost"} (namen op de bloklijst: "")
//   POST /ghost/<spel>          <- {"pid","level","ms","data"} (met token): spookrit (plek van de auto,
//                                  10x per seconde, base64) bij je tijd. Komt mee bij /chase (target.ghost,
//                                  me.ghost) en /share/<code>, alleen zolang ms gelijk is aan die tijd.
//   GET  /daily/<spel>          -> {"date","city","car","twist","ends","yesterday":{date,city,car,twist}}
//                                  dagelijkse uitdaging (dag loopt van middernacht tot middernacht,
//                                  Nederlandse tijd; "ends" = ms tot de volgende). Tijden van de dag:
//                                  spel "parkstad-dag", level = datum ("2026-12-08"); insturen kan
//                                  alleen voor vandaag (en nog 20 minuten na middernacht voor gisteren).
//                                  Met token en pid ook "me": reeks, dagen, dagzeges, keren maandkampioen
//                                  en je plek in de maand.
//   GET  /month/<spel>?pid=<pid> -> {"month","total","best_of","top":[{rank,name,num,points,days,wins,star,crown,me}],
//                                  "me":{rank,points,days,wins,behind,behind_name},"champion":{month,name,num,points,me}},
//                                  of {"month","starts"} zolang de eerste maand nog moet beginnen
//   GET  /daily/<spel>/plan?days=14 -> {"days":[{date,city,car,twist}, ...]}  vandaag en de dagen
//                                  erna (max 30), om uitdagingen vooraf te testen
//   POST /admin/hide            <- {"account"}  namen van dat account verbergen (nog eens: weer tonen)
//   POST /admin/blockword       <- {"word"}  woord op de bloklijst (met "remove":true eraf); zonder
//                                  woord: de lijst opvragen
//
// Bewaard: accountcode, gehashte tokens (SHA-256, de token zelf nooit), de saves, en voor
// het afremmen van raden een hash van het IP-adres die na een uur weer weg is.

import { DurableObject } from "cloudflare:workers";
import { send as pushSend, pushHostOk } from "./push.js";

const CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";   // geen I, O, 0 en 1
const LINK_MS = 10 * 60 * 1000;
const SAVE_MAX = 256 * 1024;
const GHOST_MAX = 120 * 1024;    // spookrit als tekst: ~11 kB per minuut
const CLAIM_FAILS = 10;          // mislukte koppelcodes per IP per 10 minuten
const NEW_ACCOUNTS = 500;        // nieuwe accounts per IP per uur (kantoor: iedereen achter één adres)
const HEADERS = {
	"Access-Control-Allow-Origin": "*",
	"Access-Control-Allow-Methods": "GET, POST, PUT, OPTIONS",
	"Access-Control-Allow-Headers": "Authorization, Content-Type",
};

function json(body, status = 200) {
	return Response.json(body, { status, headers: HEADERS });
}

function code(n) {
	const buf = new Uint8Array(n);
	crypto.getRandomValues(buf);
	return Array.from(buf, (b) => CHARS[b % CHARS.length]).join("");
}

function token() {
	const buf = new Uint8Array(32);
	crypto.getRandomValues(buf);
	return btoa(String.fromCharCode(...buf)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function sha(text) {
	const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
	return Array.from(new Uint8Array(d), (b) => b.toString(16).padStart(2, "0")).join("");
}

function bearer(request) {
	const h = request.headers.get("Authorization") || "";
	return h.startsWith("Bearer ") ? h.slice(7).trim() : "";
}

async function body(request) {
	const text = await request.text();
	if (text.length > SAVE_MAX + 1024) {
		return null;
	}
	try { return JSON.parse(text); } catch (e) { return null; }
}

// Alleen terug naar de eigen site (of localhost om te testen).
function safeBack(back) {
	try {
		const u = new URL(back);
		const host = u.hostname;
		if ((u.protocol === "https:" && (host === "cliffwings.nl" || host.endsWith(".cliffwings.nl")))
			|| host === "localhost" || host === "127.0.0.1") {
			return u.toString();
		}
	} catch (e) { /* geen geldige url */ }
	return "";
}

function page(text) {
	return new Response(`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Parkstad Racer</title><body style="font-family:system-ui;background:#101722;color:#fff;padding:40px;font-size:20px">
<p>${text}</p></body>`, { headers: { "Content-Type": "text/html; charset=utf-8" } });
}

function jwtPayload(jwt) {
	const part = String(jwt || "").split(".")[1] || "";
	return JSON.parse(atob(part.replace(/-/g, "+").replace(/_/g, "/")));
}

async function google(request, env, box, url) {
	const redirect = url.origin + "/auth/google/callback";
	if (url.pathname === "/auth/google/start") {
		const login = url.searchParams.get("login") || "";
		if (!/^[A-Za-z0-9_-]{16,64}$/.test(login)) {
			return page("Ongeldige aanvraag.");
		}
		await box.loginStart(login, safeBack(url.searchParams.get("back") || ""));
		if (env.FAKE_GOOGLE === "1") {
			return Response.redirect(`${redirect}?state=${login}&code=fake:${encodeURIComponent(url.searchParams.get("fake") || "test")}`, 302);
		}
		const q = new URLSearchParams({ client_id: env.GOOGLE_CLIENT_ID, redirect_uri: redirect, response_type: "code",
			scope: "openid", state: login, prompt: "select_account" });
		return Response.redirect("https://accounts.google.com/o/oauth2/v2/auth?" + q, 302);
	}
	// callback
	const login = url.searchParams.get("state") || "";
	const code = url.searchParams.get("code") || "";
	let sub = "";
	if (code && env.FAKE_GOOGLE === "1" && code.startsWith("fake:")) {
		sub = code.slice(5);
	} else if (code) {
		const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST",
			headers: { "Content-Type": "application/x-www-form-urlencoded" },
			body: new URLSearchParams({ code, client_id: env.GOOGLE_CLIENT_ID, client_secret: env.GOOGLE_CLIENT_SECRET,
				redirect_uri: redirect, grant_type: "authorization_code" }) });
		if (r.ok) {
			// rechtstreeks van Google over https: de inhoud van id_token is te vertrouwen
			const p = jwtPayload((await r.json()).id_token);
			if (p.aud === env.GOOGLE_CLIENT_ID && ["accounts.google.com", "https://accounts.google.com"].includes(p.iss)) {
				sub = String(p.sub || "");
			}
		}
	}
	const back = await box.loginDone(login, sub ? await sha("google:" + sub) : "", sub ? "" : (url.searchParams.get("error") || "mislukt"));
	if (back) {
		return Response.redirect(back, 302);
	}
	return page(sub ? "Ingelogd met Google. Ga terug naar Parkstad Racer." : "Inloggen is niet gelukt. Ga terug naar Parkstad Racer en probeer het opnieuw.");
}

// Levels met de kortst mogelijke tijd in seconden (ruim onder de ideale rit): wat sneller
// is, kan niet en telt niet mee. Onbekende levels ook niet.
const GAMES = {
	// Parkstad Racer, tijdrit (één ronde, iedereen in de John Hatchback zonder upgrades)
	"parkstad-tijdrit": { heerlen: 55, kerkrade: 49, landgraaf: 40, brunssum: 35, simpelveld: 42,
		voerendaal: 34, beekdaelen: 34, finale: 31 },
	// Parkstad Racer, race tegen de anderen (eigen auto met upgrades: ruimere ondergrens)
	"parkstad-race": { heerlen: 92, kerkrade: 81, landgraaf: 100, brunssum: 86, simpelveld: 104,
		voerendaal: 84, beekdaelen: 83, finale: 77 },
};
const SCORES_PER_HOUR = 3000;    // insturen per IP per uur (idem)

// Dagelijkse uitdaging: elke dag een stad, een auto (zonder upgrades) en een draai eraan, voor
// iedereen gelijk. Het spel weet wat elke draai betekent (zie race.gd):
//   ""          gewoon zo snel mogelijk
//   "palen"     elke omgereden lantaarnpaal of handwijzer: +2 s
//   "flits"     geflitst of flitser omgereden: rit ongeldig
//   "handrem"   zonder handrem
//   "rem"       zonder rem en handrem (alleen gas loslaten)
//   "verkeer"   spitsuur: veel verkeer op de weg
//   "rondes"    twee rondes
//   "netjes"    elke botsing: +3 s
//   "sloop"     elke omgereden paal: -1 s
//   "regen"     regen: wat minder grip
//   "sneeuw"    sneeuw: glad
//   "avond"     ondergaande zon
//   "nacht"     donker: lantaarnpalen en koplampen
//   "snel"      flitsen verplicht: bij elke flitser een minimumsnelheid (anders rit ongeldig)
//   "omgekeerd" omgekeerde besturing (vanaf 2027 in het rooster; op 1 april altijd, met de John)
const DAILY = "parkstad-dag";
const WINS_FROM = "2026-12-30";   // dagzeges (mijnpenning) tellen vanaf deze dag
// Kampioen van de maand (30-12): per dag 1 punt voor rijden en 1 punt voor elke andere speler
// (ander account) die langzamer was. Je beste MONTH_BEST dagen tellen.
const MONTHS_FROM = "2027-01";
const MONTH_BEST = 20;
const DAILY_CITIES = ["heerlen", "kerkrade", "landgraaf", "brunssum", "simpelveld", "voerendaal", "beekdaelen", "finale"];
const DAILY_CARS = ["john", "estate", "gt", "rolduc", "rally", "ranger", "koempel", "super", "special", "buitenring"];
const DAILY_TWISTS_V1 = ["", "palen", "flits", "handrem", "verkeer", "rondes"];   // tot en met 9-12-2026
const DAILY_TWISTS = ["", "palen", "flits", "handrem", "rem", "verkeer", "rondes", "netjes", "sloop", "regen", "sneeuw", "avond", "nacht", "snel", "omgekeerd"];
// Rooster in tijdperken: komt er een regel bij, dan begint een nieuw tijdperk, zodat de dagen
// ervoor (al getest) niet verschuiven. Per tijdperk: begindatum en de regels.
const DAILY_ERAS = [
	{ start: "2026-12-10", twists: DAILY_TWISTS.slice(0, 13) },
	{ start: "2026-12-23", twists: DAILY_TWISTS.slice(0, 14) },   // + flitsen verplicht
	{ start: "2027-01-01", twists: DAILY_TWISTS },                // + omgekeerd sturen
];
const DAILY_FAST = ["super", "special", "buitenring"];
const DAILY_POLES = ["heerlen", "kerkrade", "landgraaf", "simpelveld"];   // steden met veel palen

// Combinaties die niet leuk of niet zinnig zijn.
function dailyBad(city, car, twist) {
	return (["handrem", "rem", "sneeuw", "omgekeerd"].includes(twist) && DAILY_FAST.includes(car))
		|| (twist === "rondes" && ["heerlen", "kerkrade"].includes(city))
		|| (twist === "palen" && ["finale", "beekdaelen"].includes(city))
		|| (twist === "sloop" && !DAILY_POLES.includes(city))
		|| (twist === "nacht" && city === "finale")      // langs de Buitenring staan haast geen palen
		|| (twist === "" && car === "john");
}
const DAILY_GRACE = 20 * 60 * 1000;

// Pushmeldingen (zie push.js). Per abonnement (één browser of beginschermapp) kies je:
//   "reeks"  om PUSH_STREAK_HOUR als je vandaag de daguitdaging nog niet reed en een reeks hebt
//   "dag"    om PUSH_DAY_HOUR: de uitdaging van vandaag
//   "voorbij" zodra iemand je tijd verslaat (tijdrit of daguitdaging): hooguit één keer per dag
//            en niet 's nachts (dan om PASSED_FROM), zie passedRun
// De cron (elk heel uur, zie wrangler.toml) kijkt welk uur het in Nederland is.
const PUSH_STREAK_HOUR = 19;
const PUSH_DAY_HOUR = 8;
const PUSH_KINDS = ["reeks", "dag", "voorbij"];
const PASSED_FROM = 9, PASSED_TO = 22;    // tussen deze uren
const PUSH_PER_ACCOUNT = 10;
const PUSH_URL = "https://cliffwings.nl/parkstad-racer/";
const CITY_NAMES = { heerlen: "Heerlen", kerkrade: "Kerkrade", landgraaf: "Landgraaf", brunssum: "Brunssum", simpelveld: "Simpelveld",
	voerendaal: "Voerendaal", beekdaelen: "Beekdaelen", finale: "de Buitenring" };
const CAR_NAMES = { john: "John Hatchback", estate: "Parkstad Estate", gt: "Kirchroa GT", rolduc: "Rolduc Classic", rally: "Heuvelland Rally",
	ranger: "Heuvelland Ranger", koempel: "Koempel Express", super: "Wilhelmina Super", special: "Parkstad Special", buitenring: "Buitenring R" };
const TWIST_NAMES = { "": "zo snel mogelijk", palen: "palen kosten tijd", flits: "niet geflitst worden", handrem: "zonder handrem",
	rem: "zonder remmen", verkeer: "spitsuur", rondes: "twee rondes", netjes: "netjes rijden", sloop: "sloopkogel", regen: "regen",
	sneeuw: "sneeuw", avond: "avond", nacht: "nacht", snel: "flitsen verplicht", omgekeerd: "omgekeerd sturen" };

// "Kerkrade · Heuvelland Rally · sneeuw"
function dailyText(d) {
	return `${CITY_NAMES[d.city] || d.city} · ${CAR_NAMES[d.car] || d.car} · ${TWIST_NAMES[d.twist] ?? d.twist}`;
}

// Uur (0-23) in Nederland op tijdstip now.
function nlHour(now) {
	return Number(new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/Amsterdam", hour: "2-digit", hourCycle: "h23" }).format(new Date(now)));
}

// Datum in Nederland ("2026-12-08") op tijdstip now.
function nlDate(now) {
	return new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Amsterdam", year: "numeric", month: "2-digit", day: "2-digit" }).format(new Date(now));
}

// Uitdaging van een datum: vast, maar zonder twee dagen achter elkaar dezelfde stad of auto.
function dailyOf(date) {
	const day = Math.floor(Date.parse(date + "T12:00:00Z") / 86400000);
	const { city, car, h } = dailyBase(date, day);
	if (date <= "2026-12-09") {
		return { date, city, car, twist: DAILY_TWISTS_V1[(day + (h % 5)) % DAILY_TWISTS_V1.length] };
	}
	if (date.endsWith("-04-01")) {
		return { date, city, car: "john", twist: "omgekeerd", ...dailyOverride(date) };
	}
	let twist = dailyCycleTwist(date);
	// omgekeerd sturen niet naast 1 april (dan is het al omgekeerd): ruilen met de regel die
	// het rooster voor 1 april had (die dag wordt toch vervangen)
	if (twist === "omgekeerd" && (date.endsWith("-03-31") || date.endsWith("-04-02"))) {
		twist = dailyCycleTwist(date.slice(0, 4) + "-04-01");
	}
	return { date, city, car, twist, ...dailyOverride(date) };
}

// Regel van een datum volgens het rooster (zonder 1 april en vervangdagen).
function dailyCycleTwist(date) {
	const day = dayNum(date);
	let e = DAILY_ERAS.length - 1;
	while (date < DAILY_ERAS[e].start) e--;
	const k = day - dayNum(DAILY_ERAS[e].start), n = DAILY_ERAS[e].twists.length;
	return dailyCycle(e, Math.floor(k / n))[k % n];
}

// Vervangdagen: met de testmodus in het spel (5x tikken op de kop van de daguitdaging) rijd je
// komende dagen vooraf. Is een dag niet leuk, zet hier dan wat anders moet; de rest van de dag
// (en alle andere dagen) blijft zoals het rooster hem maakt. Alleen voor dagen die nog moeten komen!
//   "2026-12-23": { twist: "regen" },
//   "2026-12-24": { city: "heerlen", car: "gt" },
const DAILY_OVERRIDES = {
	// kerst: kerstavond (24e) is een avondrit, eerste en tweede kerstdag sneeuw (de 25e had het
	// rooster al). Op de 24e de Rolduc Classic in Kerkrade in plaats van de Buitenring R.
	"2026-12-24": { car: "rolduc", twist: "avond" },
	"2026-12-26": { twist: "sneeuw" },
	// oud en nieuw (21-12): oudejaarsdag 's nachts, dan is het vuurwerk (v2.7.0) op zijn mooist
	"2026-12-31": { twist: "nacht" },
};

// Vervanging van een dag; een tikfout (onbekende stad, auto of regel) wordt genegeerd.
function dailyOverride(date) {
	const o = DAILY_OVERRIDES[date] || {};
	const out = {};
	if (DAILY_CITIES.includes(o.city)) out.city = o.city;
	if (DAILY_CARS.includes(o.car)) out.car = o.car;
	if (DAILY_TWISTS.includes(o.twist)) out.twist = o.twist;
	return out;
}

// Vanaf 10-12-2026 gaan de regels in blokken van DAILY_TWISTS.length dagen: in elk blok komt
// elke regel precies één keer voor, in een vaste maar per blok andere volgorde. Past een regel
// niet bij de stad of auto van die dag, dan schuift hij naar een andere dag in het blok. Nooit
// twee dagen achter elkaar dezelfde regel, ook niet over de grens van twee blokken.
const dayNum = (date) => Math.floor(Date.parse(date + "T12:00:00Z") / 86400000);
const dailyCycles = new Map();
function dailyCycle(e, c) {
	const key = e + "/" + c;
	if (dailyCycles.has(key)) {
		return dailyCycles.get(key);
	}
	const era = DAILY_ERAS[e];
	const n = era.twists.length;
	const start = dayNum(era.start);
	// regel van de dag ervoor (vorig blok, of de laatste dag van het vorige tijdperk)
	const prev = c > 0 ? dailyCycle(e, c - 1)[n - 1] : (e > 0 ? dailyOf(prevDay(era.start)).twist : null);
	// vaste schudvolgorde per blok
	let seed = (c * 2654435761 + 12345) >>> 0;
	const rnd = () => {
		seed = (Math.imul(seed ^ (seed >>> 15), 2246822519) + 3266489917) >>> 0;
		return seed / 4294967296;
	};
	const left = era.twists.slice();
	for (let i = n - 1; i > 0; i--) {
		const j = Math.floor(rnd() * (i + 1));
		[left[i], left[j]] = [left[j], left[i]];
	}
	const days = [];
	for (let k = 0; k < n; k++) {
		const day = start + c * n + k;
		const date = new Date(day * 86400000 + 43200000).toISOString().slice(0, 10);
		const d = dailyBase(date, day);
		days.push(d);
	}
	// zoek met terugstappen een indeling waarin alles past
	const out = new Array(n);
	const used = new Array(n).fill(false);
	const fits = (k, t) => !dailyBad(days[k].city, days[k].car, t) && t !== (k > 0 ? out[k - 1] : prev);
	const place = (k) => {
		if (k === n) {
			return true;
		}
		for (let i = 0; i < n; i++) {
			if (!used[i] && fits(k, left[i])) {
				used[i] = true;
				out[k] = left[i];
				if (place(k + 1)) {
					return true;
				}
				used[i] = false;
			}
		}
		return false;
	};
	if (!place(0)) {
		// kan in theorie: dan per dag de eerste regel die past
		for (let k = 0; k < n; k++) {
			out[k] = left.find((t) => fits(k, t)) ?? "verkeer";
		}
	}
	dailyCycles.set(key, out);
	return out;
}

// Stad en auto van een dag.
function dailyBase(date, day) {
	let h = 2166136261;
	for (const ch of date) {
		h = Math.imul(h ^ ch.charCodeAt(0), 16777619) >>> 0;
	}
	const pick = (list, n, salt) => list[(n * salt + ((h >>> (salt % 13)) % 3)) % list.length];
	return { city: DAILY_CITIES[(day * 3) % DAILY_CITIES.length], car: pick(DAILY_CARS, day, 7), h };
}

// Dag ervoor ("2026-12-08" -> "2026-12-07").
function prevDay(date) {
	return new Date(Date.parse(date + "T12:00:00Z") - 86400000).toISOString().slice(0, 10);
}

function prevMonth(month) {
	return prevDay(month + "-01").slice(0, 7);
}

// 76370 -> "1:16.37"
function msText(ms) {
	const c = Math.round(ms / 10);
	const m = Math.floor(c / 6000);
	const s = ((c % 6000) / 100).toFixed(2);
	return m > 0 ? `${m}:${s.padStart(5, "0")}` : s;
}

function nextDay(date) {
	return new Date(Date.parse(date + "T12:00:00Z") + 86400000).toISOString().slice(0, 10);
}

// Reeks: zoveel dagen op rij gereden tot en met vandaag (of gisteren, als je vandaag nog niet
// reed), en de langste reeks ooit, uit de gereden dagen (Set van datums).
function streaks(days, today) {
	let d = days.has(today) ? today : prevDay(today);
	let now = 0;
	while (days.has(d)) {
		now++;
		d = prevDay(d);
	}
	let best = 0;
	for (const x of days) {
		if (!days.has(prevDay(x))) {
			let n = 0, y = x;
			while (days.has(y)) {
				n++;
				y = new Date(Date.parse(y + "T12:00:00Z") + 86400000).toISOString().slice(0, 10);
			}
			best = Math.max(best, n);
		}
	}
	return { streak: now, best_streak: best, today: days.has(today) };
}

// ms tot de volgende Nederlandse middernacht.
function dailyEnds(now) {
	const today = nlDate(now);
	let lo = now, hi = now + 26 * 3600 * 1000;
	while (hi - lo > 1000) {
		const mid = Math.floor((lo + hi) / 2);
		if (nlDate(mid) === today) lo = mid; else hi = mid;
	}
	return hi - now;
}

// Bestaat deze ranglijst (om op te vragen)?
function knownBoard(game, level) {
	if (game === DAILY) {
		return /^20\d\d-\d\d-\d\d$/.test(level) && !Number.isNaN(Date.parse(level + "T12:00:00Z"));
	}
	return !!(GAMES[game] && GAMES[game][level]);
}

// Snelst mogelijke tijd in seconden om in te sturen; 0 = insturen kan niet (onbekend, of een dag
// die voorbij is).
function minTime(game, level, now) {
	if (game === DAILY) {
		if (level !== nlDate(now) && level !== nlDate(now - DAILY_GRACE)) {
			return 0;
		}
		// snellere auto dan de John: ruim onder de tijdritgrens (sloop: palen geven tijd terug)
		const dd = dailyOf(level);
		return dd.twist === "sloop" ? 10 : Math.floor(GAMES["parkstad-tijdrit"][dd.city] * 0.7);
	}
	return (GAMES[game] || {})[level] || 0;
}

// Woorden die niet in een naam op de ranglijst mogen (de naam wordt dan "anoniem"). PART ook
// als deel van een naam ("kankerlijer"), WHOLE alleen als los woord (anders valt "Margreet"
// of "Janus" eronder). Cliff kan er met /admin/blockword woorden bij zetten: vanaf 5 letters
// als deel van een naam, korter alleen als los woord.
const PART = ["kanker", "kenker", "tering", "tyfus", "tiefus", "klere", "hoer", "neuk", "pijpen", "mongool",
	"debiel", "flikker", "neger", "nigger", "nigga", "nazi", "hitler", "fuck", "shit", "cunt", "bitch",
	"whore", "slut", "penis", "pussy", "porno", "porn", "jihad"];
const WHOLE = ["kut", "lul", "pik", "mof", "kkk", "sex", "seks", "slet", "homo", "jood", "kech", "reet", "aars",
	"drol", "anus", "isis", "dick", "cock", "ass", "kont", "piemel", "tiet", "tieten"];

function words(text) {
	const t = String(text || "").toLowerCase().replace(/0/g, "o").replace(/[1!|]/g, "i").replace(/3/g, "e")
		.replace(/[4@]/g, "a").replace(/[5$]/g, "s").replace(/7/g, "t");
	return t.split(/[^a-z]+/).filter((w) => w);
}

function blockedName(name, extra) {
	const ws = words(name);
	const joined = ws.join("");
	const part = PART.concat(extra.filter((w) => w.length >= 5));
	const whole = WHOLE.concat(extra.filter((w) => w.length < 5));
	return part.some((w) => joined.includes(w)) || whole.some((w) => ws.includes(w));
}

// Week van nu als "2026-W49" (ISO-week, begint op maandag, UTC).
function isoWeek(now) {
	const d = new Date(now);
	d.setUTCHours(0, 0, 0, 0);
	d.setUTCDate(d.getUTCDate() + 3 - ((d.getUTCDay() + 6) % 7));
	const year = d.getUTCFullYear();
	const week = 1 + Math.floor((d - Date.UTC(year, 0, 1)) / (7 * 86400000));
	return `${year}-W${String(week).padStart(2, "0")}`;
}

export default {
	// elk heel uur (wrangler.toml): pushmeldingen als het in Nederland het juiste uur is
	async scheduled(event, env, ctx) {
		const box = env.ACCOUNTS.get(env.ACCOUNTS.idFromName("all"));
		ctx.waitUntil(box.pushRun(Date.now(), "", false));
	},

	async fetch(request, env) {
		if (request.method === "OPTIONS") {
			return new Response(null, { headers: HEADERS });
		}
		// alles in één object: weinig spelers, en zo blijven koppelcodes en saves bij elkaar
		const box = env.ACCOUNTS.get(env.ACCOUNTS.idFromName("all"));
		const url = new URL(request.url);
		if (url.pathname === "/auth/google/start" || url.pathname === "/auth/google/callback") {
			return google(request, env, box, url);
		}
		const ip = request.headers.get("CF-Connecting-IP") || "local";
		const admin = env.ADMIN_KEY && bearer(request) === env.ADMIN_KEY;
		return box.handle(request.method, url.pathname + url.search, bearer(request),
			request.method === "GET" ? null : await body(request), await sha("ip:" + ip), admin);
	},
};

export class Accounts extends DurableObject {
	constructor(ctx, env) {
		super(ctx, env);
		const sql = this.ctx.storage.sql;
		sql.exec("CREATE TABLE IF NOT EXISTS accounts (id TEXT PRIMARY KEY, created INTEGER)");
		sql.exec("CREATE TABLE IF NOT EXISTS tokens (hash TEXT PRIMARY KEY, account TEXT, created INTEGER, used INTEGER)");
		sql.exec("CREATE TABLE IF NOT EXISTS saves (account TEXT, game TEXT, rev INTEGER, data TEXT, updated INTEGER, PRIMARY KEY (account, game))");
		sql.exec("CREATE TABLE IF NOT EXISTS links (code TEXT PRIMARY KEY, account TEXT, expires INTEGER)");
		// limieten per internetadres: één regel per minuut met een teller (was een regel per verzoek)
		sql.exec("DROP TABLE IF EXISTS hits");
		sql.exec("CREATE TABLE IF NOT EXISTS tally (ip TEXT, kind TEXT, t INTEGER, n INTEGER, PRIMARY KEY (ip, kind, t))");
		sql.exec("CREATE TABLE IF NOT EXISTS identities (provider TEXT, sub TEXT, account TEXT, created INTEGER, PRIMARY KEY (provider, sub))");
		sql.exec("CREATE TABLE IF NOT EXISTS logins (id TEXT PRIMARY KEY, back TEXT, created INTEGER, sub TEXT, err TEXT)");
		// period: "all" of een week ("2026-W49")
		sql.exec(`CREATE TABLE IF NOT EXISTS scores (account TEXT, pid TEXT, game TEXT, level TEXT, period TEXT,
			ms INTEGER, name TEXT, num INTEGER, t INTEGER, PRIMARY KEY (account, pid, game, level, period))`);
		sql.exec("CREATE INDEX IF NOT EXISTS scores_board ON scores (game, level, period, ms)");
		// info: hoe de tijd gereden is (bv. "Moeilijk · Mergelland GT"); splits: tussentijden
		// per checkpoint in ms (JSON), om tegen te rijden
		for (const col of ["info", "splits"]) {
			try { sql.exec(`ALTER TABLE scores ADD COLUMN ${col} TEXT DEFAULT ''`); } catch (e) { /* bestaat al */ }
		}
		// ster achter je naam: alle doelen van vrij rijden in alle steden gehaald
		try { sql.exec("ALTER TABLE scores ADD COLUMN star INTEGER DEFAULT 0"); } catch (e) { /* bestaat al */ }
		sql.exec("CREATE TABLE IF NOT EXISTS blockwords (word TEXT PRIMARY KEY)");
		sql.exec("CREATE TABLE IF NOT EXISTS hidden (account TEXT PRIMARY KEY)");
		sql.exec(`CREATE TABLE IF NOT EXISTS ghosts (account TEXT, pid TEXT, game TEXT, level TEXT, ms INTEGER, data TEXT, t INTEGER,
			PRIMARY KEY (account, pid, game, level))`);
		sql.exec(`CREATE TABLE IF NOT EXISTS shares (code TEXT PRIMARY KEY, account TEXT, pid TEXT, game TEXT, level TEXT,
			ms INTEGER, splits TEXT, name TEXT, num INTEGER, t INTEGER)`);
		// v1.5 hield racetijden bij (met tegenstanders, verkeer en eigen auto); de ranglijst
		// is nu alleen voor tijdritten
		sql.exec("DELETE FROM scores WHERE game = 'parkstad'");
		// v1.6 reed tijdritten over 2 of 3 ronden, vanaf 1.6.1 is het overal één ronde:
		// de oude tijden eenmalig weg
		sql.exec("CREATE TABLE IF NOT EXISTS meta (k TEXT PRIMARY KEY, v TEXT)");
		// pushabonnementen: endpoint (adres bij de pushdienst) met de sleutels van de browser,
		// welk profiel (pid, voor de reeks) en welke meldingen (kinds: "reeks,dag")
		sql.exec(`CREATE TABLE IF NOT EXISTS pushes (endpoint TEXT PRIMARY KEY, account TEXT, game TEXT, pid TEXT,
			p256dh TEXT, auth TEXT, kinds TEXT, created INTEGER, sent INTEGER, fails INTEGER)`);
		// elke gelezen rij telt mee voor de daglimiet van Cloudflare (gratis: 5 miljoen). Zonder deze
		// indexen las elk verzoek alle verzoeken van het laatste uur en elke nieuwe tijd alle tijden (23-12)
		sql.exec("CREATE INDEX IF NOT EXISTS tally_t ON tally (t)");
		sql.exec("CREATE INDEX IF NOT EXISTS scores_t ON scores (t)");
		sql.exec("CREATE INDEX IF NOT EXISTS scores_game_t ON scores (game, t)");
		sql.exec("CREATE INDEX IF NOT EXISTS ghosts_t ON ghosts (game, t)");
		sql.exec("CREATE INDEX IF NOT EXISTS shares_t ON shares (t)");
		sql.exec("CREATE INDEX IF NOT EXISTS shares_account ON shares (account, t)");
		sql.exec("CREATE INDEX IF NOT EXISTS tokens_account ON tokens (account)");
		sql.exec("CREATE INDEX IF NOT EXISTS identities_account ON identities (account)");
		sql.exec("CREATE INDEX IF NOT EXISTS pushes_account ON pushes (account)");
		// dagzeges: wie de daguitdaging won (zie closeDays)
		sql.exec("CREATE TABLE IF NOT EXISTS wins (game TEXT, level TEXT, account TEXT, pid TEXT, PRIMARY KEY (game, level))");
		sql.exec("CREATE INDEX IF NOT EXISTS wins_account ON wins (account, pid)");
		// maandkampioenen (zonder naam: die komt uit de tijden, zodat anoniem ook anoniem blijft)
		sql.exec("CREATE TABLE IF NOT EXISTS champs (game TEXT, month TEXT, account TEXT, pid TEXT, points INTEGER, PRIMARY KEY (game, month))");
		// wie er nog een melding "voorbij" krijgt: één per abonnement, de laatste telt
		sql.exec("CREATE TABLE IF NOT EXISTS passed (endpoint TEXT PRIMARY KEY, game TEXT, level TEXT, account TEXT, pid TEXT, t INTEGER)");
		try { sql.exec("ALTER TABLE pushes ADD COLUMN passed_day TEXT DEFAULT ''"); } catch (e) { /* bestaat al */ }
		if (sql.exec("SELECT v FROM meta WHERE k = 'tijdrit_1ronde'").toArray().length === 0) {
			sql.exec("DELETE FROM scores WHERE game = 'parkstad-tijdrit'");
			sql.exec("INSERT INTO meta (k, v) VALUES ('tijdrit_1ronde', '1')");
		}
	}

	extraWords() {
		return this.ctx.storage.sql.exec("SELECT word FROM blockwords").toArray().map((r) => r.word);
	}

	board(game, level, period, account, pid, now) {
		const sql = this.ctx.storage.sql;
		const week = isoWeek(now);
		const key = period === "week" ? week : "all";
		const extra = this.extraWords();
		const hidden = new Set(sql.exec("SELECT account FROM hidden").toArray().map((r) => r.account));
		const show = (r) => (hidden.has(r.account) || blockedName(r.name, extra) ? "" : r.name);
		const total = sql.exec("SELECT COUNT(*) AS n FROM scores WHERE game = ? AND level = ? AND period = ?", game, level, key).one().n;
		const rows = sql.exec("SELECT account, pid, ms, name, num, info, star FROM scores WHERE game = ? AND level = ? AND period = ? ORDER BY ms, t LIMIT 10",
			game, level, key).toArray();
		const champ = this.reigning(now);
		const top = rows.map((r, i) => ({ rank: i + 1, name: show(r), num: r.num, ms: r.ms, info: r.info || "", star: !!r.star,
			crown: !!champ && champ.account === r.account && champ.pid === r.pid,
			me: !!account && r.account === account && r.pid === pid }));
		let me = null;
		if (account && pid) {
			const mine = sql.exec("SELECT ms, t FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = ?",
				account, pid, game, level, key).toArray()[0];
			if (mine) {
				const ahead = sql.exec("SELECT COUNT(*) AS n FROM scores WHERE game = ? AND level = ? AND period = ? AND (ms < ? OR (ms = ? AND t < ?))",
					game, level, key, mine.ms, mine.ms, mine.t).one().n;
				me = { rank: ahead + 1, ms: mine.ms };
			}
		}
		return { period: key === "all" ? "all" : "week", week, total, top, me };
	}

	// Dagen waarvoor geen tijd meer kan binnenkomen afsluiten: de snelste krijgt de dagzege, als
	// er minstens twee spelers (accounts) reden. Meestal één gelezen rij: de laatst afgesloten dag.
	closeDays(now) {
		const sql = this.ctx.storage.sql;
		const open = nlDate(now - DAILY_GRACE);      // deze dag en later staan nog open
		const last = sql.exec("SELECT v FROM meta WHERE k = 'dagzege'").toArray()[0];
		let d = last ? nextDay(last.v) : WINS_FROM;
		if (d >= open) {
			return;
		}
		for (; d < open; d = nextDay(d)) {
			const n = sql.exec("SELECT COUNT(DISTINCT account) AS n FROM scores WHERE game = ? AND level = ? AND period = 'all'", DAILY, d).one().n;
			if (n >= 2) {
				const w = sql.exec("SELECT account, pid FROM scores WHERE game = ? AND level = ? AND period = 'all' ORDER BY ms, t LIMIT 1", DAILY, d).one();
				sql.exec("INSERT OR IGNORE INTO wins (game, level, account, pid) VALUES (?, ?, ?, ?)", DAILY, d, w.account, w.pid);
			}
			const month = d.slice(0, 7);
			if (nextDay(d).slice(0, 7) !== month && month >= this.monthsFrom()) {
				const list = this.standings(month, now, true);
				if (new Set(list.map((x) => x.account)).size >= 2) {
					sql.exec("INSERT OR IGNORE INTO champs (game, month, account, pid, points) VALUES (?, ?, ?, ?, ?)",
						DAILY, month, list[0].account, list[0].pid, list[0].points);
				}
			}
		}
		sql.exec("INSERT INTO meta (k, v) VALUES ('dagzege', ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v", prevDay(open));
	}

	monthsFrom() {
		return this.env.MONTHS_FROM || MONTHS_FROM;      // tests op de eigen computer beginnen eerder
	}

	// Kampioen van de vorige maand (draagt deze maand het kroontje), of undefined.
	reigning(now) {
		return this.ctx.storage.sql.exec("SELECT * FROM champs WHERE game = ? AND month = ?", DAILY, prevMonth(nlDate(now).slice(0, 7))).toArray()[0];
	}

	// Stand van een maand, de beste eerst. Vandaag telt al mee. Leest alle dagtijden van die maand,
	// dus een minuut bewaard (en meteen vernieuwd als er een dagtijd binnenkomt).
	standings(month, now, fresh = false) {
		const c = this.monthCache;
		if (!fresh && c && c.month === month && now - c.t < 60000) {
			return c.list;
		}
		const days = new Map();
		for (const r of this.ctx.storage.sql.exec(`SELECT level, account, pid, ms, t, name, num, star FROM scores
			WHERE game = ? AND level >= ? AND level <= ? AND period = 'all'`, DAILY, month + "-01", month + "-31")) {
			if (!days.has(r.level)) {
				days.set(r.level, []);
			}
			days.get(r.level).push(r);
		}
		const all = new Map();
		for (const rows of days.values()) {
			rows.sort((a, b) => a.ms - b.ms || a.t - b.t);
			const slower = new Set();       // accounts met een tijd achter deze
			for (let i = rows.length - 1; i >= 0; i--) {
				const r = rows[i];
				const beaten = slower.size - (slower.has(r.account) ? 1 : 0);
				slower.add(r.account);
				const key = r.account + "/" + r.pid;
				if (!all.has(key)) {
					all.set(key, { account: r.account, pid: r.pid, name: r.name, num: r.num, star: !!r.star, got: [], wins: 0, last: 0 });
				}
				const p = all.get(key);
				p.got.push(1 + beaten);
				p.last = Math.max(p.last, r.t);
				if (i === 0 && slower.size >= 2) {
					p.wins++;
				}
			}
		}
		const list = [...all.values()].map((p) => ({ account: p.account, pid: p.pid, name: p.name, num: p.num, star: p.star,
			points: p.got.sort((a, b) => b - a).slice(0, MONTH_BEST).reduce((a, b) => a + b, 0), days: p.got.length, wins: p.wins, last: p.last }));
		// gelijk: meeste dagzeges, dan meeste dagen, dan wie er het eerst was
		list.sort((a, b) => b.points - a.points || b.wins - a.wins || b.days - a.days || a.last - b.last);
		this.monthCache = { month, t: now, list };
		return list;
	}

	// Naam zoals anderen hem mogen zien ("" = anoniem).
	shown(account, name) {
		return this.ctx.storage.sql.exec("SELECT account FROM hidden WHERE account = ?", account).toArray().length > 0
			|| blockedName(name, this.extraWords()) ? "" : name;
	}

	// Je plek in de stand van een maand, en wie er direct boven je staat.
	monthMe(list, account, pid) {
		const i = list.findIndex((x) => x.account === account && x.pid === pid);
		if (i < 0) {
			return null;
		}
		const x = list[i], up = list[i - 1];
		return { rank: i + 1, points: x.points, days: x.days, wins: x.wins, behind: up ? up.points - x.points : 0,
			behind_name: up ? this.shown(up.account, up.name) : "" };
	}

	month(account, pid, now) {
		this.closeDays(now);
		const month = nlDate(now).slice(0, 7);
		if (month < this.monthsFrom()) {
			return { month, starts: this.monthsFrom() + "-01", best_of: MONTH_BEST };
		}
		const list = this.standings(month, now);
		const champ = this.reigning(now);
		const is = (x, y) => !!y && x.account === y.account && x.pid === y.pid;
		const me = { account, pid };
		const out = { month, best_of: MONTH_BEST, total: list.length, me: account ? this.monthMe(list, account, pid) : null, champion: null,
			top: list.slice(0, 10).map((x, i) => ({ rank: i + 1, name: this.shown(x.account, x.name), num: x.num, points: x.points,
				days: x.days, wins: x.wins, star: x.star, crown: is(x, champ), me: !!account && is(x, me) })) };
		if (champ) {
			const n = this.ctx.storage.sql.exec("SELECT name, num FROM scores WHERE account = ? AND pid = ? AND game = ? ORDER BY t DESC LIMIT 1",
				champ.account, champ.pid, DAILY).toArray()[0] || { name: "", num: 0 };
			out.champion = { month: champ.month, name: this.shown(champ.account, n.name), num: n.num, points: champ.points, me: !!account && is(champ, me) };
		}
		return out;
	}

	// Iemand reed een betere tijd (was old, of null bij de eerste): wie "voorbij" aan heeft staan en
	// daardoor een plek zakt, krijgt een melding. Geeft terug of er iets te versturen is.
	notePassed(game, level, account, pid, ms, old, now) {
		const sql = this.ctx.storage.sql;
		let any = false;
		for (const p of sql.exec("SELECT endpoint, account, pid FROM pushes WHERE (',' || kinds || ',') LIKE '%,voorbij,%'").toArray()) {
			if (p.account === account) {
				continue;
			}
			const s = sql.exec("SELECT ms, t FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = 'all'",
				p.account, p.pid, game, level).toArray()[0];
			const was = !old || (s && (s.ms < old.ms || (s.ms === old.ms && s.t < old.t)));     // stond eerst voor
			if (s && was && s.ms > ms) {
				sql.exec("INSERT OR REPLACE INTO passed (endpoint, game, level, account, pid, t) VALUES (?, ?, ?, ?, ?, ?)",
					p.endpoint, game, level, account, pid, now);
				any = true;
			}
		}
		return any;
	}

	// Meldingen "X is je voorbij" die nog klaarstaan: hooguit één per dag per abonnement en alleen
	// overdag. Klopt het niet meer (je pakte je plek al terug, de dag is om), dan vervalt hij.
	async passedRun(now) {
		const sql = this.ctx.storage.sql;
		const h = nlHour(now), date = nlDate(now);
		if (!this.env.VAPID_PUBLIC || !this.env.VAPID_PRIVATE || h < PASSED_FROM || h >= PASSED_TO) {
			return 0;
		}
		let sent = 0;
		for (const w of sql.exec("SELECT * FROM passed").toArray()) {
			const row = sql.exec("SELECT * FROM pushes WHERE endpoint = ?", w.endpoint).toArray()[0];
			const time = (a, p) => sql.exec("SELECT ms, name FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = 'all'",
				a, p, w.game, w.level).toArray()[0];
			const mine = row && time(row.account, row.pid), other = time(w.account, w.pid);
			const old = now - w.t > 24 * 3600 * 1000 || (w.game === DAILY && w.level !== date);
			if (!mine || !other || old || other.ms >= mine.ms || !row.kinds.split(",").includes("voorbij")) {
				sql.exec("DELETE FROM passed WHERE endpoint = ?", w.endpoint);
				continue;
			}
			if (row.passed_day === date) {
				continue;           // vandaag al een gehad: morgen, als het dan nog klopt
			}
			// eerst afvinken: tijdens het versturen kan er een nieuw verzoek tussendoor komen
			sql.exec("DELETE FROM passed WHERE endpoint = ?", w.endpoint);
			sql.exec("UPDATE pushes SET passed_day = ? WHERE endpoint = ?", date, w.endpoint);
			const where = w.game === DAILY ? `Daguitdaging in ${CITY_NAMES[dailyOf(w.level).city]}` : `Tijdrit ${CITY_NAMES[w.level] || w.level}`;
			const status = await this.pushOne(row, { title: `${this.shown(w.account, other.name) || "Iemand"} is je voorbij!`,
				body: `${where}: ${msText(other.ms)}, dat is ${((mine.ms - other.ms) / 1000).toFixed(2).replace(".", ",")} s sneller dan jij. Pak je je plek terug?`,
				url: PUSH_URL, tag: "voorbij" }, now);
			sent += Number(status >= 200 && status < 300);
		}
		return sent;
	}

	// Dagen waarop dit profiel de daguitdaging reed.
	dailyDays(account, pid) {
		return new Set(this.ctx.storage.sql.exec("SELECT level FROM scores WHERE account = ? AND pid = ? AND game = ? AND period = 'all'",
			account, pid, DAILY).toArray().map((r) => r.level));
	}

	// Tegen wie rijd je (aller tijden)? De tijd direct boven de jouwe, of als je er nog niet in
	// staat de laatste van de top 10; met tussentijden. Plus je eigen tijd en tussentijden.
	chase(game, level, account, pid) {
		const sql = this.ctx.storage.sql;
		const extra = this.extraWords();
		const hidden = new Set(sql.exec("SELECT account FROM hidden").toArray().map((r) => r.account));
		const splits = (t) => { try { const a = JSON.parse(t || "[]"); return Array.isArray(a) ? a : []; } catch (e) { return []; } };
		const ghost = (acc, p, ms) => {
			const g = sql.exec("SELECT ms, data FROM ghosts WHERE account = ? AND pid = ? AND game = ? AND level = ?", acc, p, game, level).toArray()[0];
			return g && g.ms === ms ? g.data : "";
		};
		const mine = account && pid ? sql.exec("SELECT ms, t, splits FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = 'all'",
			account, pid, game, level).toArray()[0] : null;
		let row;
		if (mine) {
			row = sql.exec(`SELECT account, pid, ms, t, name, num, splits FROM scores WHERE game = ? AND level = ? AND period = 'all'
				AND (ms < ? OR (ms = ? AND t < ?)) ORDER BY ms DESC, t DESC LIMIT 1`, game, level, mine.ms, mine.ms, mine.t).toArray()[0];
		} else {
			const top = sql.exec("SELECT account, pid, ms, t, name, num, splits FROM scores WHERE game = ? AND level = ? AND period = 'all' ORDER BY ms, t LIMIT 10",
				game, level).toArray();
			row = top[top.length - 1];
		}
		let target = null;
		if (row) {
			const rank = 1 + sql.exec("SELECT COUNT(*) AS n FROM scores WHERE game = ? AND level = ? AND period = 'all' AND (ms < ? OR (ms = ? AND t < ?))",
				game, level, row.ms, row.ms, row.t).one().n;
			target = { rank, name: hidden.has(row.account) || blockedName(row.name, extra) ? "" : row.name, num: row.num, ms: row.ms, splits: splits(row.splits),
				ghost: ghost(row.account, row.pid, row.ms) };
		}
		return { target, me: mine ? { ms: mine.ms, splits: splits(mine.splits), ghost: ghost(account, pid, mine.ms) } : null };
	}

	loginStart(id, back) {
		const sql = this.ctx.storage.sql;
		sql.exec("DELETE FROM logins WHERE created < ?", Date.now() - 30 * 60 * 1000);
		sql.exec("INSERT OR REPLACE INTO logins (id, back, created, sub, err) VALUES (?, ?, ?, '', '')", id, back, Date.now());
	}

	loginDone(id, sub, err) {
		const sql = this.ctx.storage.sql;
		const row = sql.exec("SELECT back FROM logins WHERE id = ?", id).toArray()[0];
		if (!row) {
			return "";
		}
		sql.exec("UPDATE logins SET sub = ?, err = ? WHERE id = ?", sub, err, id);
		return row.back;
	}

	// Het apparaat gaat van account "old" naar een ander account. Heeft old daarna geen
	// apparaten meer, dan verdwijnt het; zijn Google-koppeling gaat mee als het nieuwe
	// account er nog geen heeft.
	retire(tok, old, target) {
		const sql = this.ctx.storage.sql;
		return sha(tok).then((h) => {
			sql.exec("DELETE FROM tokens WHERE hash = ?", h);
			if (sql.exec("SELECT COUNT(*) AS n FROM tokens WHERE account = ?", old).one().n === 0) {
				if (!sql.exec("SELECT sub FROM identities WHERE account = ?", target).toArray().length) {
					sql.exec("UPDATE identities SET account = ? WHERE account = ?", target, old);
				}
				this.forget(old);
			}
		});
	}

	// tel een verzoek mee voor de limiet (t = begin van de minuut)
	hit(ip, kind, now) {
		this.ctx.storage.sql.exec("INSERT INTO tally (ip, kind, t, n) VALUES (?, ?, ?, 1) ON CONFLICT (ip, kind, t) DO UPDATE SET n = n + 1",
			ip, kind, now - now % 60000);
	}

	async handle(method, full, tok, data, ip, admin) {
		const sql = this.ctx.storage.sql;
		const now = Date.now();
		const q = new URLSearchParams(full.includes("?") ? full.slice(full.indexOf("?")) : "");
		const path = full.split("?")[0];
		sql.exec("DELETE FROM links WHERE expires < ?", now);
		sql.exec("DELETE FROM tally WHERE t < ?", now - 61 * 60 * 1000);
		const hits = (kind, ms) => sql.exec("SELECT COALESCE(SUM(n), 0) AS n FROM tally WHERE ip = ? AND kind = ? AND t > ?", ip, kind, now - ms - 60000).one().n;

		if (path === "/account" && method === "POST") {
			if (hits("new", 60 * 60 * 1000) >= (parseInt(this.env.NEW_ACCOUNTS_PER_HOUR, 10) || NEW_ACCOUNTS)) {
				return json({ error: "te veel nieuwe accounts, probeer het later" }, 429);
			}
			this.hit(ip, "new", now);
			let id = code(8);
			while (sql.exec("SELECT id FROM accounts WHERE id = ?", id).toArray().length) {
				id = code(8);
			}
			sql.exec("INSERT INTO accounts (id, created) VALUES (?, ?)", id, now);
			return json({ account: id, token: await this.newToken(id) });
		}
		if (path === "/claim" && method === "POST") {
			if (hits("claim", LINK_MS) >= CLAIM_FAILS) {
				return json({ error: "te vaak een verkeerde code, wacht 10 minuten" }, 429);
			}
			const c = String((data && data.code) || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
			const row = sql.exec("SELECT account FROM links WHERE code = ?", c).toArray()[0];
			if (!row) {
				this.hit(ip, "claim", now);
				return json({ error: "code onbekend of verlopen" }, 404);
			}
			sql.exec("DELETE FROM links WHERE code = ?", c);
			const old = await this.who(tok, now);
			if (old && old !== row.account) {
				await this.retire(tok, old, row.account);
			}
			return json({ account: row.account, token: await this.newToken(row.account) });
		}
		const ch = path.match(/^\/chase\/([a-z0-9-]{1,32})\/([a-z0-9-]{1,32})$/);
		if (ch && method === "GET") {
			if (!knownBoard(ch[1], ch[2])) {
				return json({ error: "onbekend level" }, 404);
			}
			return json(this.chase(ch[1], ch[2], await this.who(tok, now), q.get("pid") || ""));
		}
		const sh = path.match(/^\/share\/([A-Za-z0-9]{6,12})$/);
		if (sh && method === "GET") {
			sql.exec("DELETE FROM shares WHERE t < ?", now - 365 * 24 * 3600 * 1000);
			const r = sql.exec("SELECT * FROM shares WHERE code = ?", sh[1].toUpperCase()).toArray()[0];
			if (!r) {
				return json({ error: "uitdaging onbekend of verlopen" }, 404);
			}
			const hidden = sql.exec("SELECT account FROM hidden WHERE account = ?", r.account).toArray().length > 0;
			const g = sql.exec("SELECT ms, data FROM ghosts WHERE account = ? AND pid = ? AND game = ? AND level = ?",
				r.account, r.pid, r.game, r.level).toArray()[0];
			return json({ game: r.game, level: r.level, ms: r.ms, splits: JSON.parse(r.splits || "[]"),
				name: hidden || blockedName(r.name, this.extraWords()) ? "" : r.name, num: r.num,
				ghost: g && g.ms === r.ms ? g.data : "" });
		}
		const dl = path.match(/^\/daily\/([a-z0-9-]{1,32})$/);
		if (dl && method === "GET") {
			if (dl[1] !== DAILY) {
				return json({ error: "onbekend spel" }, 404);
			}
			const today = dailyOf(nlDate(now));
			const out = { ...today, ends: dailyEnds(now), yesterday: dailyOf(nlDate(now + dailyEnds(now) - 36 * 3600 * 1000)) };
			const account = await this.who(tok, now);
			if (account && q.get("pid")) {
				this.closeDays(now);
				const days = this.dailyDays(account, q.get("pid"));
				out.me = streaks(days, today.date);
				// voor de mijnpenningen: gereden dagen en dagzeges
				out.me.days = days.size;
				out.me.champ = sql.exec("SELECT COUNT(*) AS n FROM champs WHERE account = ? AND pid = ? AND game = ?", account, q.get("pid"), DAILY).one().n;
				const month = today.date.slice(0, 7);
				out.me.month = month >= this.monthsFrom() ? this.monthMe(this.standings(month, now), account, q.get("pid")) : null;
				out.me.wins = sql.exec("SELECT COUNT(*) AS n FROM wins WHERE account = ? AND pid = ? AND game = ?", account, q.get("pid"), DAILY).one().n;
				// je beste tijd van vandaag (ook als je op een ander apparaat reed)
				const mine = sql.exec("SELECT ms, splits FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = 'all'",
					account, q.get("pid"), DAILY, today.date).toArray()[0];
				if (mine) {
					let sp = [];
					try { sp = JSON.parse(mine.splits || "[]"); } catch (e) { /* leeg */ }
					out.me.ms = mine.ms;
					out.me.splits = Array.isArray(sp) ? sp : [];
				}
			}
			return json(out);
		}
		const mo = path.match(/^\/month\/([a-z0-9-]{1,32})$/);
		if (mo && method === "GET") {
			if (mo[1] !== DAILY) {
				return json({ error: "onbekend spel" }, 404);
			}
			return json(this.month(await this.who(tok, now), q.get("pid") || "", now));
		}
		const dp = path.match(/^\/daily\/([a-z0-9-]{1,32})\/plan$/);
		if (dp && method === "GET") {
			if (dp[1] !== DAILY) {
				return json({ error: "onbekend spel" }, 404);
			}
			const n = Math.max(1, Math.min(30, parseInt(q.get("days") || "14", 10) || 14));
			const t = Date.parse(nlDate(now) + "T12:00:00Z");
			const days = [];
			for (let i = 0; i < n; i++) {
				days.push(dailyOf(new Date(t + i * 86400000).toISOString().slice(0, 10)));
			}
			return json({ days });
		}
		const b = path.match(/^\/board\/([a-z0-9-]{1,32})\/([a-z0-9-]{1,32})$/);
		if (b && method === "GET") {
			if (!knownBoard(b[1], b[2])) {
				return json({ error: "onbekend level" }, 404);
			}
			const account = await this.who(tok, now);
			return json(this.board(b[1], b[2], q.get("period") === "week" ? "week" : "all", account, q.get("pid") || "", now));
		}
		if (path === "/admin/push-run" && method === "POST") {
			if (!admin) {
				return json({ error: "geen toegang" }, 401);
			}
			// at: doen alsof het dan is (tests: een reeks van gisteren)
			return json(await this.pushRun(Number(data && data.at) || now, String((data && data.kind) || ""), true));
		}
		if (path === "/admin/close-days" && method === "POST") {
			if (!admin) {
				return json({ error: "geen toegang" }, 401);
			}
			// at: doen alsof het dan is (alleen voor tests op de eigen computer)
			this.closeDays(Number(data && data.at) || now);
			return json({ ok: true });
		}
		if (path === "/admin/blockword" && method === "POST") {
			if (!admin) {
				return json({ error: "geen toegang" }, 401);
			}
			const w = words((data && data.word) || "").join("");
			if (w) {
				sql.exec(data.remove ? "DELETE FROM blockwords WHERE word = ?" : "INSERT OR IGNORE INTO blockwords (word) VALUES (?)", w);
			}
			return json({ part: PART, whole: WHOLE, extra: this.extraWords() });
		}
		if (path.startsWith("/admin/") && method === "POST") {
			if (!admin) {
				return json({ error: "geen toegang" }, 401);
			}
			const id = String((data && data.account) || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
			const acc = sql.exec("SELECT id, created FROM accounts WHERE id = ?", id).toArray()[0];
			if (!acc) {
				return json({ error: "account onbekend" }, 404);
			}
			if (path === "/admin/link") {
				return json(this.newLink(id, now));
			}
			if (path === "/admin/show") {
				return json(this.export(id));
			}
			if (path === "/admin/delete") {
				this.forget(id);
				return json({ deleted: id });
			}
			if (path === "/admin/hide") {
				if (sql.exec("SELECT account FROM hidden WHERE account = ?", id).toArray().length) {
					sql.exec("DELETE FROM hidden WHERE account = ?", id);
					return json({ account: id, hidden: false });
				}
				sql.exec("INSERT INTO hidden (account) VALUES (?)", id);
				return json({ account: id, hidden: true });
			}
		}

		if (path === "/push/key" && method === "GET") {
			return this.env.VAPID_PUBLIC ? json({ key: this.env.VAPID_PUBLIC, kinds: PUSH_KINDS, streak_hour: PUSH_STREAK_HOUR, day_hour: PUSH_DAY_HOUR })
				: json({ error: "geen pushmeldingen" }, 404);
		}

		// vanaf hier: alleen met een geldige token
		const account = await this.who(tok, now);
		if (!account) {
			return json({ error: "niet ingelogd" }, 401);
		}
		const hasGoogle = (a) => sql.exec("SELECT sub FROM identities WHERE account = ? AND provider = 'google'", a).toArray().length > 0;
		if (path === "/me" && method === "GET") {
			return json({ account, google: hasGoogle(account) });
		}
		if (path === "/auth/poll" && method === "POST") {
			const id = String((data && data.login) || "");
			const row = sql.exec("SELECT sub, err FROM logins WHERE id = ?", id).toArray()[0];
			if (!row) {
				return json({ error: "inloggen verlopen, probeer het opnieuw" }, 404);
			}
			if (!row.sub && !row.err) {
				return json({ pending: true });
			}
			sql.exec("DELETE FROM logins WHERE id = ?", id);
			if (!row.sub) {
				return json({ error: row.err === "access_denied" ? "inloggen geannuleerd" : "inloggen bij Google mislukt" }, 400);
			}
			const owner = sql.exec("SELECT account FROM identities WHERE provider = 'google' AND sub = ?", row.sub).toArray()[0];
			if (owner && owner.account !== account) {
				// deze Google-gebruiker heeft al een account: dit apparaat gaat daarheen
				await this.retire(tok, account, owner.account);
				return json({ account: owner.account, token: await this.newToken(owner.account), google: true });
			}
			if (!owner) {
				sql.exec("DELETE FROM identities WHERE provider = 'google' AND account = ?", account);
				sql.exec("INSERT INTO identities (provider, sub, account, created) VALUES ('google', ?, ?, ?)", row.sub, account, now);
			}
			return json({ account, google: true });
		}
		if (path === "/export" && method === "GET") {
			return json(this.export(account));
		}
		if (path === "/delete" && method === "POST") {
			this.forget(account);
			return json({ deleted: account });
		}
		if (path === "/link" && method === "POST") {
			return json(this.newLink(account, now));
		}
		const pm = path.match(/^\/push\/([a-z0-9-]{1,32})(\/off|\/test)?$/);
		if (pm && method === "POST") {
			return json(...(await this.pushRoute(account, pm[1], pm[2] || "", data || {}, now, hits, ip)));
		}
		const shp = path.match(/^\/share\/([a-z0-9-]{1,32})$/);
		if (shp && method === "POST") {
			const game = shp[1];
			const pid = String((data && data.pid) || "");
			const level = String((data && data.level) || "");
			const row = sql.exec("SELECT ms, splits FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = 'all'",
				account, pid, game, level).toArray()[0];
			if (!row) {
				return json({ error: "nog geen tijd in de ranglijst" }, 404);
			}
			let name = String(data.name || "").replace(/[\u0000-\u001f]/g, "").trim().slice(0, 16);
			if (name && blockedName(name, this.extraWords())) {
				name = "";
			}
			const num = Math.max(0, Math.min(99, Math.round(Number(data.num) || 0)));
			const same = sql.exec("SELECT code FROM shares WHERE account = ? AND pid = ? AND game = ? AND level = ? AND ms = ? AND name = ? AND num = ?",
				account, pid, game, level, row.ms, name, num).toArray()[0];
			if (same) {
				sql.exec("UPDATE shares SET t = ? WHERE code = ?", now, same.code);
				return json({ code: same.code, ms: row.ms, name });
			}
			if (hits("share", 60 * 60 * 1000) >= 60) {
				return json({ error: "te veel uitdagingen, probeer het later" }, 429);
			}
			this.hit(ip, "share", now);
			let c = code(8);
			while (sql.exec("SELECT code FROM shares WHERE code = ?", c).toArray().length) {
				c = code(8);
			}
			sql.exec("INSERT INTO shares (code, account, pid, game, level, ms, splits, name, num, t) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
				c, account, pid, game, level, row.ms, row.splits || "[]", name, num, now);
			// hoogstens 200 per account bewaren
			sql.exec("DELETE FROM shares WHERE account = ? AND code NOT IN (SELECT code FROM shares WHERE account = ? ORDER BY t DESC LIMIT 200)", account, account);
			return json({ code: c, ms: row.ms, name });
		}
		const gh = path.match(/^\/ghost\/([a-z0-9-]{1,32})$/);
		if (gh && method === "POST") {
			const game = gh[1];
			const pid = String((data && data.pid) || "");
			const level = String((data && data.level) || "");
			const ms = Math.round(Number(data && data.ms));
			const d = String((data && data.data) || "");
			if (!/^[A-Za-z0-9_-]{4,40}$/.test(pid) || !minTime(game, level, now)) {
				return json({ error: "onbekend level of profiel" }, 400);
			}
			if (!Number.isFinite(ms) || d.length < 20 || d.length > GHOST_MAX || !/^[A-Za-z0-9+/]+=*$/.test(d)) {
				return json({ error: "ongeldige spookrit" }, 400);
			}
			if (hits("ghost", 60 * 60 * 1000) >= SCORES_PER_HOUR) {
				return json({ error: "te veel spookritten, probeer het later" }, 429);
			}
			this.hit(ip, "ghost", now);
			// alleen bij een tijd die in de ranglijst staat (of nog komt: dan een betere dan de vorige)
			const cur = sql.exec("SELECT ms FROM ghosts WHERE account = ? AND pid = ? AND game = ? AND level = ?", account, pid, game, level).toArray()[0];
			const score = sql.exec("SELECT ms FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = 'all'",
				account, pid, game, level).toArray()[0];
			if ((cur && ms > cur.ms && !(score && score.ms === ms)) || (score && ms > score.ms)) {
				return json({ ok: false });
			}
			sql.exec("INSERT OR REPLACE INTO ghosts (account, pid, game, level, ms, data, t) VALUES (?, ?, ?, ?, ?, ?, ?)",
				account, pid, game, level, ms, d, now);
			return json({ ok: true });
		}
		const sc = path.match(/^\/score\/([a-z0-9-]{1,32})(\/forget)?$/);
		if (sc && method === "POST") {
			const game = sc[1];
			const pid = String((data && data.pid) || "");
			if (!/^[A-Za-z0-9_-]{4,40}$/.test(pid)) {
				return json({ error: "ongeldig profiel" }, 400);
			}
			if (sc[2]) {
				sql.exec("DELETE FROM scores WHERE account = ? AND pid = ? AND game = ?", account, pid, game);
				sql.exec("DELETE FROM shares WHERE account = ? AND pid = ? AND game = ?", account, pid, game);
				sql.exec("DELETE FROM ghosts WHERE account = ? AND pid = ? AND game = ?", account, pid, game);
				sql.exec("DELETE FROM wins WHERE account = ? AND pid = ? AND game = ?", account, pid, game);
				sql.exec("DELETE FROM champs WHERE account = ? AND pid = ? AND game = ?", account, pid, game);
				this.monthCache = null;
				return json({ ok: true });
			}
			const level = String(data.level || "");
			const ms = Math.round(Number(data.ms));
			const min = minTime(game, level, now);
			if (!min) {
				return json({ error: "onbekend level" }, 404);
			}
			if (!Number.isFinite(ms) || ms < min * 1000 || ms > 3600 * 1000) {
				return json({ error: "onmogelijke tijd" }, 400);
			}
			if (hits("score", 60 * 60 * 1000) >= SCORES_PER_HOUR) {
				return json({ error: "te veel tijden, probeer het later" }, 429);
			}
			this.hit(ip, "score", now);
			const name = String(data.name || "").replace(/[\u0000-\u001f]/g, "").trim().slice(0, 16);
			const num = Math.max(0, Math.min(99, Math.round(Number(data.num) || 0)));
			let info = String(data.info || "").replace(/[\u0000-\u001f]/g, "").trim().slice(0, 40);
			if (game === DAILY) {
				// bij de daguitdaging staat je reeks achter je naam (zoals die was toen je die dag reed)
				const days = this.dailyDays(account, pid);
				days.add(level);
				const st = streaks(days, level).streak;
				info = st >= 2 ? `${st} dagen op rij` : "";
			}
			// tussentijden: oplopend, binnen de eindtijd, hoogstens 64; anders geen
			let sp = Array.isArray(data.splits) ? data.splits.map((x) => Math.round(Number(x))) : [];
			if (sp.length > 64 || sp.some((x, i) => !Number.isFinite(x) || x <= 0 || x > ms || (i > 0 && x < sp[i - 1]))) {
				sp = [];
			}
			// oudere versies van het spel sturen geen ster mee: dan blijft hij zoals hij was
			const star = typeof data.star === "boolean" ? Number(data.star)
				: sql.exec("SELECT COALESCE(MAX(star), 0) AS s FROM scores WHERE account = ? AND pid = ? AND game = ?", account, pid, game).one().s;
			const before = sql.exec("SELECT ms, t FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = 'all'",
				account, pid, game, level).toArray()[0];
			for (const period of game === DAILY ? ["all"] : ["all", isoWeek(now)]) {
				const cur = sql.exec("SELECT ms FROM scores WHERE account = ? AND pid = ? AND game = ? AND level = ? AND period = ?",
					account, pid, game, level, period).toArray()[0];
				if (!cur || ms < cur.ms) {
					sql.exec("INSERT OR REPLACE INTO scores (account, pid, game, level, period, ms, name, num, t, info, splits) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
						account, pid, game, level, period, ms, name, num, now, info, JSON.stringify(sp));
				}
			}
			// naam, startnummer en ster gelden voor alle tijden van dit profiel
			sql.exec("UPDATE scores SET name = ?, num = ?, star = ? WHERE account = ? AND pid = ? AND game = ?", name, num, star, account, pid, game);
			this.monthCache = null;
			if ((game === DAILY || game === "parkstad-tijdrit") && (!before || ms < before.ms)
				&& this.notePassed(game, level, account, pid, ms, before, now)) {
				this.ctx.waitUntil(this.passedRun(now));
			}
			// oude weken opruimen (na een half jaar)
			sql.exec("DELETE FROM scores WHERE period != 'all' AND t < ?", now - 183 * 24 * 3600 * 1000);
			// dagelijkse uitdagingen: tijden na een jaar weg, spookritten na een week
			sql.exec("DELETE FROM scores WHERE game = ? AND t < ?", DAILY, now - 365 * 24 * 3600 * 1000);
			sql.exec("DELETE FROM ghosts WHERE game = ? AND t < ?", DAILY, now - 7 * 24 * 3600 * 1000);
			return json({ ok: true, blocked: !!name && blockedName(name, this.extraWords()) });
		}
		const m = path.match(/^\/save\/([a-z0-9-]{1,32})$/);
		if (m) {
			const game = m[1];
			const cur = sql.exec("SELECT rev, data FROM saves WHERE account = ? AND game = ?", account, game).toArray()[0];
			const current = cur ? { rev: cur.rev, data: JSON.parse(cur.data) } : { rev: 0, data: null };
			if (method === "GET") {
				return json(current);
			}
			if (method === "PUT") {
				if (!data || typeof data.rev !== "number" || typeof data.data !== "object" || data.data === null) {
					return json({ error: "verwacht {rev, data}" }, 400);
				}
				const text = JSON.stringify(data.data);
				if (text.length > SAVE_MAX) {
					return json({ error: "save te groot" }, 413);
				}
				if (data.rev !== current.rev) {
					return json(current, 409);
				}
				sql.exec("INSERT OR REPLACE INTO saves (account, game, rev, data, updated) VALUES (?, ?, ?, ?, ?)",
					account, game, current.rev + 1, text, now);
				return json({ rev: current.rev + 1 });
			}
		}
		return json({ error: "niet gevonden" }, 404);
	}

	async newToken(account) {
		const t = token();
		this.ctx.storage.sql.exec("INSERT INTO tokens (hash, account, created, used) VALUES (?, ?, ?, ?)",
			await sha(t), account, Date.now(), Date.now());
		return t;
	}

	async who(tok, now) {
		if (!tok) {
			return "";
		}
		const h = await sha(tok);
		const row = this.ctx.storage.sql.exec("SELECT account FROM tokens WHERE hash = ?", h).toArray()[0];
		if (!row) {
			return "";
		}
		this.ctx.storage.sql.exec("UPDATE tokens SET used = ? WHERE hash = ?", now, h);
		return row.account;
	}

	// Alles wat er van een account bewaard is (inzage).
	export(id) {
		const sql = this.ctx.storage.sql;
		const iso = (t) => new Date(t).toISOString();
		const acc = sql.exec("SELECT created FROM accounts WHERE id = ?", id).one();
		return {
			account: id,
			created: iso(acc.created),
			devices: sql.exec("SELECT created, used FROM tokens WHERE account = ? ORDER BY created", id).toArray()
				.map((r) => ({ linked: iso(r.created), last_seen: iso(r.used) })),
			google: sql.exec("SELECT created FROM identities WHERE account = ?", id).toArray()
				.map((r) => ({ linked: iso(r.created), stored: "alleen een hash van het Google-id" })),
			saves: sql.exec("SELECT game, rev, updated, data FROM saves WHERE account = ?", id).toArray()
				.map((r) => ({ game: r.game, version: r.rev, updated: iso(r.updated), data: JSON.parse(r.data) })),
			leaderboard: sql.exec("SELECT game, level, period, pid, ms, name, num, star, t FROM scores WHERE account = ? ORDER BY game, level, period", id).toArray()
				.map((r) => ({ game: r.game, level: r.level, period: r.period, profile: r.pid, time_ms: r.ms,
					name: r.name || "(anoniem)", number: r.num, star: !!r.star, set: iso(r.t) })),
			daily_wins: sql.exec("SELECT game, level, pid FROM wins WHERE account = ? ORDER BY level", id).toArray()
				.map((r) => ({ game: r.game, date: r.level, profile: r.pid })),
			month_wins: sql.exec("SELECT game, month, pid, points FROM champs WHERE account = ? ORDER BY month", id).toArray()
				.map((r) => ({ game: r.game, month: r.month, profile: r.pid, points: r.points })),
			names_hidden: sql.exec("SELECT account FROM hidden WHERE account = ?", id).toArray().length > 0,
			challenges: sql.exec("SELECT code, game, level, pid, ms, name, num, t FROM shares WHERE account = ? ORDER BY t", id).toArray()
				.map((r) => ({ code: r.code, game: r.game, level: r.level, profile: r.pid, time_ms: r.ms,
					name: r.name || "(zonder naam)", number: r.num, shared: iso(r.t) })),
			notifications: sql.exec("SELECT endpoint, kinds, created, sent FROM pushes WHERE account = ? ORDER BY created", id).toArray()
				.map((r) => ({ service: new URL(r.endpoint).host, kinds: r.kinds, on_since: iso(r.created), last_sent: r.sent ? iso(r.sent) : null,
					stored: "adres bij de pushdienst en de sleutels om het bericht te versleutelen" })),
			ghost_runs: sql.exec("SELECT game, level, pid, ms, data, t FROM ghosts WHERE account = ? ORDER BY game, level", id).toArray()
				.map((r) => ({ game: r.game, level: r.level, profile: r.pid, time_ms: r.ms, saved: iso(r.t),
					positions: "plek en richting van je auto, 10 keer per seconde (base64)", data: r.data })),
		};
	}

	// POST /push/<spel>        {endpoint, keys: {p256dh, auth}, pid, kinds: ["reeks", "dag"]}  aanmelden of wijzigen
	// POST /push/<spel>/off    {endpoint}                                                     afmelden
	// POST /push/<spel>/test   {endpoint}                                                     testmelding (5 per uur)
	async pushRoute(account, game, what, data, now, hits, ip) {
		const sql = this.ctx.storage.sql;
		const endpoint = String(data.endpoint || "").slice(0, 1024);
		if (!pushHostOk(endpoint, this.env)) {
			return [{ error: "onbekende pushdienst" }, 400];
		}
		if (what === "/off") {
			sql.exec("DELETE FROM pushes WHERE endpoint = ?", endpoint);
			return [{ off: true }];
		}
		if (what === "/test") {
			const row = sql.exec("SELECT * FROM pushes WHERE endpoint = ? AND account = ?", endpoint, account).toArray()[0];
			if (!row) {
				return [{ error: "niet aangemeld" }, 404];
			}
			if (hits("push", 60 * 60 * 1000) >= 5) {
				return [{ error: "even wachten, probeer het later" }, 429];
			}
			this.hit(ip, "push", now);
			const status = await this.pushOne(row, { title: "Testmelding", body: "Meldingen staan aan. Tot op de weg!", url: PUSH_URL, tag: "test" }, now);
			return [{ status }, status >= 200 && status < 300 ? 200 : 502];
		}
		const keys = data.keys || {};
		const p256dh = String(keys.p256dh || "");
		const auth = String(keys.auth || "");
		if (!/^[A-Za-z0-9_-]{80,100}$/.test(p256dh) || !/^[A-Za-z0-9_-]{20,30}$/.test(auth)) {
			return [{ error: "ongeldige sleutels" }, 400];
		}
		const kinds = (Array.isArray(data.kinds) ? data.kinds : []).map(String).filter((k) => PUSH_KINDS.includes(k));
		const pid = String(data.pid || "").replace(/[^A-Za-z0-9_-]/g, "").slice(0, 40);
		if (kinds.length === 0) {
			sql.exec("DELETE FROM pushes WHERE endpoint = ?", endpoint);    // niets meer aan: afmelden
			return [{ off: true }];
		}
		const mine = sql.exec("SELECT COUNT(*) AS n FROM pushes WHERE account = ? AND endpoint != ?", account, endpoint).one().n;
		if (mine >= PUSH_PER_ACCOUNT) {
			sql.exec("DELETE FROM pushes WHERE endpoint IN (SELECT endpoint FROM pushes WHERE account = ? ORDER BY created LIMIT 1)", account);
		}
		sql.exec(`INSERT INTO pushes (endpoint, account, game, pid, p256dh, auth, kinds, created, sent, fails) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, 0)
			ON CONFLICT (endpoint) DO UPDATE SET account = excluded.account, game = excluded.game, pid = excluded.pid,
			p256dh = excluded.p256dh, auth = excluded.auth, kinds = excluded.kinds, fails = 0`,
			endpoint, account, game, pid, p256dh, auth, kinds.join(","), now);
		return [{ on: true, kinds }];
	}

	// Eén melding; weg als de pushdienst zegt dat het abonnement niet meer bestaat.
	async pushOne(row, message, now) {
		const sql = this.ctx.storage.sql;
		let status = 0;
		try {
			status = await pushSend(row, message, this.env, now);
		} catch (e) {
			status = 0;
		}
		if (status === 404 || status === 410) {
			sql.exec("DELETE FROM pushes WHERE endpoint = ?", row.endpoint);
		} else if (status >= 200 && status < 300) {
			sql.exec("UPDATE pushes SET sent = ?, fails = 0 WHERE endpoint = ?", now, row.endpoint);
		} else {
			sql.exec("UPDATE pushes SET fails = fails + 1 WHERE endpoint = ?", row.endpoint);
			sql.exec("DELETE FROM pushes WHERE endpoint = ? AND fails >= 5", row.endpoint);
		}
		return status;
	}

	// Meldingen van dit uur (cron), of met force een soort meteen (admin, tests). Elke soort
	// gaat hooguit één keer per dag weg.
	async pushRun(now, kind, force) {
		const sql = this.ctx.storage.sql;
		if (!this.env.VAPID_PUBLIC || !this.env.VAPID_PRIVATE) {
			return { sent: 0, reason: "geen sleutels" };
		}
		const date = nlDate(now);
		if (!force) {
			this.closeDays(now);
			await this.passedRun(now);
			const h = nlHour(now);
			kind = h === PUSH_STREAK_HOUR ? "reeks" : h === PUSH_DAY_HOUR ? "dag" : "";
		}
		if (kind === "voorbij") {
			return { sent: await this.passedRun(now), kind };
		}
		if (!PUSH_KINDS.includes(kind)) {
			return { sent: 0 };
		}
		const mark = `push_${kind}`;
		if (!force && sql.exec("SELECT v FROM meta WHERE k = ? AND v = ?", mark, date).toArray().length) {
			return { sent: 0, reason: "al verstuurd" };
		}
		sql.exec("INSERT INTO meta (k, v) VALUES (?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v", mark, date);
		const today = dailyOf(date);
		let sent = 0, skipped = 0;
		const rows = sql.exec("SELECT * FROM pushes WHERE game = 'parkstad' AND (',' || kinds || ',') LIKE ?", `%,${kind},%`).toArray();
		for (const row of rows) {
			let message;
			// al gereden vandaag: geen herinnering en geen daguitdaging meer
			const days = this.dailyDays(row.account, row.pid);
			if (kind === "dag") {
				if (days.has(date)) {
					skipped++;
					continue;
				}
				message = { title: "Daguitdaging van vandaag", body: dailyText(today), url: PUSH_URL, tag: "dag" };
			} else {
				const st = streaks(days, date).streak;
				if (days.has(date) || st < 1) {
					skipped++;
					continue;
				}
				message = { title: `Je reeks: ${st} ${st === 1 ? "dag" : "dagen"} op rij`,
					body: `Rij vandaag nog de daguitdaging, anders begint je reeks opnieuw. Vandaag: ${dailyText(today)}`, url: PUSH_URL, tag: "reeks" };
			}
			const status = await this.pushOne(row, message, now);
			if (status >= 200 && status < 300) {
				sent++;
			}
		}
		return { sent, skipped, kind };
	}

	forget(account) {
		const sql = this.ctx.storage.sql;
		for (const t of ["tokens", "saves", "links", "identities", "scores", "hidden", "shares", "ghosts", "pushes", "wins", "champs", "passed"]) {
			sql.exec(`DELETE FROM ${t} WHERE account = ?`, account);
		}
		sql.exec("DELETE FROM accounts WHERE id = ?", account);
		this.monthCache = null;
	}

	newLink(account, now) {
		const sql = this.ctx.storage.sql;
		sql.exec("DELETE FROM links WHERE account = ?", account);   // één geldige code per account
		let c = code(6);
		while (sql.exec("SELECT code FROM links WHERE code = ?", c).toArray().length) {
			c = code(6);
		}
		sql.exec("INSERT INTO links (code, account, expires) VALUES (?, ?, ?)", c, account, now + LINK_MS);
		return { code: c, expires: LINK_MS / 1000 };
	}
}
