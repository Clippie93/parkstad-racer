// Test van de accountserver tegen `npm run dev` (standaard http://localhost:8790).
const BASE = process.env.ACCOUNTS_URL || "http://localhost:8790";
let ok = 0;
function check(c, what) { if (!c) { console.error("FOUT:", what); process.exit(1); } ok++; }
async function call(method, path, token, body) {
	const r = await fetch(BASE + path, { method, headers: { "Content-Type": "application/json", ...(token ? { Authorization: "Bearer " + token } : {}) }, body: body ? JSON.stringify(body) : undefined });
	return { status: r.status, body: await r.json() };
}
const a = await call("POST", "/account");
check(a.status === 200 && a.body.account.length === 8 && a.body.token, "account aanmaken");
check((await call("GET", "/me", a.body.token)).body.account === a.body.account, "me");
check((await call("GET", "/me", "fout")).status === 401, "foute token");
let s = await call("GET", "/save/parkstad", a.body.token);
check(s.body.rev === 0 && s.body.data === null, "lege save");
s = await call("PUT", "/save/parkstad", a.body.token, { rev: 0, data: { geld: 5 } });
check(s.body.rev === 1, "save 1");
s = await call("PUT", "/save/parkstad", a.body.token, { rev: 0, data: { geld: 6 } });
check(s.status === 409 && s.body.rev === 1 && s.body.data.geld === 5, "oude rev geeft 409");
check((await call("GET", "/save/heuvelland", a.body.token)).body.rev === 0, "ander spel apart");
const l = await call("POST", "/link", a.body.token);
check(l.body.code.length === 6, "koppelcode");
const b = await call("POST", "/claim", null, { code: l.body.code.toLowerCase() });
check(b.body.account === a.body.account && b.body.token !== a.body.token, "koppelen");
check((await call("GET", "/save/parkstad", b.body.token)).body.data.geld === 5, "tweede apparaat ziet save");
check((await call("POST", "/claim", null, { code: l.body.code })).status === 404, "code maar één keer");
check((await call("POST", "/admin/link", "fout", { account: a.body.account })).status === 401, "admin zonder sleutel");
// koppelen met een eigen (oud) account: dat oude account verdwijnt, tenzij een ander apparaat het nog gebruikt
const c = await call("POST", "/account");
await call("PUT", "/save/parkstad", c.body.token, { rev: 0, data: { oud: 1 } });
const l2 = await call("POST", "/link", a.body.token);
const c2 = await call("POST", "/claim", c.body.token, { code: l2.body.code });
check(c2.body.account === a.body.account, "koppelen vanaf eigen account");
check((await call("GET", "/me", c.body.token)).status === 401, "oude token vervallen");
const d = await call("POST", "/account");
const dl = await call("POST", "/link", d.body.token);
const d2 = await call("POST", "/claim", null, { code: dl.body.code });     // tweede apparaat op account d
const l3 = await call("POST", "/link", a.body.token);
await call("POST", "/claim", d.body.token, { code: l3.body.code });         // eerste apparaat van d gaat naar a
check((await call("GET", "/me", d2.body.token)).body.account === d.body.account, "account met ander apparaat blijft");
// inloggen met (nep-)Google
async function google(token, fake, login, cancel) {
	const back = encodeURIComponent("http://localhost:9/spel/");
	const r1 = await fetch(`${BASE}/auth/google/start?login=${login}&back=${back}&fake=${fake}`, { redirect: "manual" });
	let cb = r1.headers.get("location");
	if (cancel) cb = `${BASE}/auth/google/callback?state=${login}&error=access_denied`;
	const r2 = await fetch(cb, { redirect: "manual" });
	check(r2.status === 302 && r2.headers.get("location") === "http://localhost:9/spel/", "terug naar het spel");
	return call("POST", "/auth/poll", token, { login });
}
const lid = () => "L" + Math.random().toString(36).slice(2) + Math.random().toString(36).slice(2);
const g1 = "g" + Date.now();
let p = await google(a.body.token, g1, lid());
check(p.body.account === a.body.account && p.body.google && !p.body.token, "google aan account A");
check((await call("GET", "/me", a.body.token)).body.google === true, "me: google");
const e = await call("POST", "/account");
p = await google(e.body.token, g1, lid());
check(p.body.account === a.body.account && p.body.token, "ander apparaat met dezelfde google: naar A");
check((await call("GET", "/me", e.body.token)).status === 401, "oud account weg");
const pend = lid();
await fetch(`${BASE}/auth/google/start?login=${pend}&fake=x`, { redirect: "manual" });
check((await call("POST", "/auth/poll", a.body.token, { login: pend })).body.pending === true, "nog bezig");
p = await google(a.body.token, "x", lid(), true);
check(p.status === 400 && p.body.error === "inloggen geannuleerd", "geannuleerd");
// koppelcode vanaf een account met google: google gaat mee naar het nieuwe account
const gg = await call("POST", "/account");
const g3 = "h" + Date.now();
await google(gg.body.token, g3, lid());
const h = await call("POST", "/account");
const hl = await call("POST", "/link", h.body.token);
await call("POST", "/claim", gg.body.token, { code: hl.body.code });
const n = await call("POST", "/account");
p = await google(n.body.token, g3, lid());
check(p.body.account === h.body.account, "google verhuist mee bij koppelen");
// zelf inzien en wissen
const z = await call("POST", "/account");
await call("PUT", "/save/parkstad", z.body.token, { rev: 0, data: { profiles: { p1: { profile: { name: "\"Zelf\"" } } } } });
const zl = await call("POST", "/link", z.body.token);
const z2 = await call("POST", "/claim", null, { code: zl.body.code });
const ex = await call("GET", "/export", z.body.token);
check(ex.body.account === z.body.account && ex.body.devices.length === 2 && ex.body.saves[0].data.profiles.p1, "eigen gegevens");
check((await call("POST", "/delete", z.body.token)).body.deleted === z.body.account, "zelf wissen");
check((await call("GET", "/me", z2.body.token)).status === 401, "ook het andere apparaat is eruit");
// ranglijst
const lvl = "/board/parkstad-tijdrit/heerlen";
const r1 = await call("POST", "/account");
const r2 = await call("POST", "/account");
check((await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "heerlen", ms: 50000, name: "Snel" })).status === 400, "onmogelijke tijd");
check((await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "nergens", ms: 150000, name: "X" })).status === 404, "onbekend level");
check((await call("POST", "/score/parkstad-tijdrit", null, { pid: "pidA1", level: "heerlen", ms: 150000 })).status === 401, "insturen zonder token");
const base = (await call("GET", lvl)).body.total;
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "heerlen", ms: 190000, name: "Anna", num: 7 });
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "heerlen", ms: 200000, name: "Anna", num: 7 });   // langzamer: telt niet
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "heerlen", ms: 180000, name: "Anna", num: 7 });
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA2", level: "heerlen", ms: 111000, name: "", num: 3 });    // anoniem
const bl = await call("POST", "/score/parkstad-tijdrit", r2.body.token, { pid: "pidB1", level: "heerlen", ms: 112000, name: "K4nk3r Kees", num: 1 });
check(bl.body.ok && bl.body.blocked === true, "naam op de bloklijst");
check((await call("POST", "/score/parkstad-tijdrit", r2.body.token, { pid: "pidB2", level: "heerlen", ms: 300000, name: "Margreet", num: 2 })).body.blocked === false, "Margreet mag");
let bd = await call("GET", lvl + "?pid=pidA1", r1.body.token);
check(bd.body.total === base + 4, "vier profielen in de lijst");
const mine = bd.body.top.find((x) => x.me);
check(bd.body.me.ms === 180000 && mine && mine.name === "Anna" && mine.num === 7, "eigen plek met beste tijd");
check(bd.body.top.some((x) => x.ms === 112000 && x.name === ""), "geblokte naam anoniem");
check(bd.body.top.some((x) => x.ms === 111000 && x.name === ""), "anoniem blijft anoniem");
bd = await call("GET", lvl + "?period=week&pid=pidA1", r1.body.token);
check(bd.body.period === "week" && /^\d{4}-W\d{2}$/.test(bd.body.week) && bd.body.me.ms === 180000, "weeklijst");
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "kerkrade", ms: 150000, name: "Anna", num: 7 });
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "kerkrade", ms: 160000, name: "Annie", num: 8 });
bd = await call("GET", lvl + "?pid=pidA1", r1.body.token);
check(bd.body.top.find((x) => x.me).name === "Annie", "nieuwe naam geldt voor alle tijden");
check(bd.body.top.every((x) => x.star === false), "nog geen sterren");
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "kerkrade", ms: 150000, name: "Annie", num: 8, star: true });
bd = await call("GET", lvl + "?pid=pidA1", r1.body.token);
check(bd.body.top.find((x) => x.me).star === true && bd.body.top.filter((x) => x.star).length === 1, "ster bij alle tijden van dit profiel, niet bij anderen");
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "heerlen", ms: 179000, name: "Annie", num: 8 });
bd = await call("GET", lvl + "?pid=pidA1", r1.body.token);
check(bd.body.me.ms === 179000 && bd.body.top.find((x) => x.me).star === true, "oud spel zonder ster: ster blijft bij een nieuw record");
await call("POST", "/score/parkstad-tijdrit", r1.body.token, { pid: "pidA1", level: "heerlen", ms: 179000, name: "Annie", num: 8, star: false });
bd = await call("GET", lvl + "?pid=pidA1", r1.body.token);
check(bd.body.top.find((x) => x.me).star === false, "ster weer weg als het spel dat zegt");
await call("POST", "/score/parkstad-tijdrit/forget", r1.body.token, { pid: "pidA1" });
bd = await call("GET", lvl + "?pid=pidA1", r1.body.token);
check(bd.body.me === null && bd.body.total === base + 3, "profiel gewist: tijden weg");
const ADMIN = process.env.ADMIN_KEY;
if (ADMIN) {
	await call("POST", "/admin/blockword", ADMIN, { word: "Margreet" });
	bd = await call("GET", lvl);
	check(bd.body.top.some((x) => x.ms === 300000 && x.name === ""), "eigen bloklijst-woord");
	await call("POST", "/admin/blockword", ADMIN, { word: "margreet", remove: true });
	await call("POST", "/admin/hide", ADMIN, { account: r2.body.account });
	await call("POST", "/score/parkstad-tijdrit", r2.body.token, { pid: "pidB3", level: "heerlen", ms: 113000, name: "Bob", num: 4 });
	check((await call("GET", lvl)).body.top.some((x) => x.ms === 113000 && x.name === ""), "verborgen account anoniem");
	const ex2 = await call("POST", "/admin/show", ADMIN, { account: r2.body.account });
	check(ex2.body.leaderboard.length >= 2 && ex2.body.names_hidden === true, "inzage met ranglijst");
}
await call("POST", "/delete", r2.body.token);
check((await call("GET", lvl)).body.total === base + 1, "account gewist: tijden weg");
// tussentijden, info en tegenstander
const k1 = await call("POST", "/account");
const k2 = await call("POST", "/account");
await call("POST", "/score/parkstad-race", k1.body.token, { pid: "pidC1", level: "landgraaf", ms: 200000, name: "Snelle", num: 1, info: "Moeilijk · Mergelland GT", splits: [50000, 120000, 200000] });
await call("POST", "/score/parkstad-race", k2.body.token, { pid: "pidC2", level: "landgraaf", ms: 210000, name: "Trage", num: 2, splits: [60000, 50000] });
let ch = await call("GET", "/chase/parkstad-race/landgraaf?pid=pidC2", k2.body.token);
check(ch.body.target && ch.body.target.name === "Snelle" && ch.body.target.splits.length === 3 && ch.body.me.splits.length === 0, "tegenstander met tussentijden (foute eigen tussentijden weg)");
ch = await call("GET", "/chase/parkstad-race/landgraaf?pid=pidC1", k1.body.token);
check(ch.body.me.ms === 200000 && (!ch.body.target || ch.body.target.ms < 200000), "bovenaan: niemand of een snellere");
check((await call("GET", "/board/parkstad-race/landgraaf")).body.top.some((x) => x.info === "Moeilijk · Mergelland GT"), "info in de lijst");
// deelcodes ("Versla mijn tijd!"): de tijd komt uit de ranglijst, niet uit de link
await call("POST", "/score/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", ms: 70000, name: "Snelle", num: 1, splits: [30000, 70000] });
check((await call("POST", "/share/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "heerlen", name: "Snelle", num: 1 })).status === 404, "delen zonder tijd");
check((await call("POST", "/share/parkstad-tijdrit", null, { pid: "pidC1", level: "kerkrade" })).status === 401, "delen zonder token");
check((await call("POST", "/share/parkstad-tijdrit", k2.body.token, { pid: "pidC1", level: "kerkrade" })).status === 404, "andermans profiel delen");
const sh1 = await call("POST", "/share/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", name: "Snelle", num: 1, ms: 1000 });
check(sh1.status === 200 && sh1.body.code.length === 8, "deelcode");
const sg = await call("GET", "/share/" + sh1.body.code.toLowerCase());
check(sg.body.ms === 70000 && sg.body.level === "kerkrade" && sg.body.game === "parkstad-tijdrit" && sg.body.name === "Snelle" && sg.body.splits.length === 2, "deelcode ophalen: tijd uit de ranglijst");
check((await call("POST", "/share/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", name: "Snelle", num: 1 })).body.code === sh1.body.code, "zelfde tijd: zelfde code");
check((await call("GET", "/share/ZZZZZZZZ")).status === 404, "onbekende code");
const sh2 = await call("POST", "/share/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", name: "K4nk3r", num: 1 });
check((await call("GET", "/share/" + sh2.body.code)).body.name === "", "naam op de bloklijst niet in de uitdaging");
// spookritten: alleen bij de tijd die in de ranglijst staat
const G1 = "AQo" + "A".repeat(40);
check((await call("POST", "/ghost/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", ms: 70000, data: "geen base64!" })).status === 400, "spookrit: rommel geweigerd");
check((await call("POST", "/ghost/parkstad-tijdrit", null, { pid: "pidC1", level: "kerkrade", ms: 70000, data: G1 })).status === 401, "spookrit zonder token");
check((await call("POST", "/ghost/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", ms: 75000, data: G1 })).body.ok === false, "spookrit van een tragere tijd geweigerd");
check((await call("POST", "/ghost/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", ms: 70000, data: G1 })).body.ok === true, "spookrit opslaan");
check((await call("GET", "/share/" + sh1.body.code)).body.ghost === G1, "spookrit bij de uitdaging");
await call("POST", "/score/parkstad-tijdrit", k2.body.token, { pid: "pidC2", level: "kerkrade", ms: 80000, name: "Trage", num: 2 });
ch = await call("GET", "/chase/parkstad-tijdrit/kerkrade?pid=pidC2", k2.body.token);
check(ch.body.target.ghost === G1 && ch.body.me.ghost === "", "spookrit van je tegenstander");
ch = await call("GET", "/chase/parkstad-tijdrit/kerkrade?pid=pidC1", k1.body.token);
check(ch.body.me.ghost === G1, "eigen spookrit online");
await call("POST", "/score/parkstad-tijdrit", k1.body.token, { pid: "pidC1", level: "kerkrade", ms: 65000, name: "Snelle", num: 1 });
check((await call("GET", "/chase/parkstad-tijdrit/kerkrade?pid=pidC2", k2.body.token)).body.target.ghost === "", "betere tijd zonder spookrit: oude spookrit niet meer getoond");
await call("POST", "/score/parkstad-tijdrit/forget", k1.body.token, { pid: "pidC1" });
check((await call("GET", "/share/" + sh1.body.code)).status === 404, "profiel gewist: uitdaging weg");
// dagelijkse uitdaging
const dy = await call("GET", "/daily/parkstad-dag");
check(dy.status === 200 && /^20\d\d-\d\d-\d\d$/.test(dy.body.date) && dy.body.city && dy.body.car && typeof dy.body.twist === "string", "uitdaging van vandaag");
check(dy.body.ends > 0 && dy.body.ends <= 25 * 3600 * 1000 && dy.body.yesterday.date < dy.body.date, "eindtijd en gisteren");
check(dy.body.yesterday.city !== dy.body.city && dy.body.yesterday.car !== dy.body.car, "niet twee dagen dezelfde stad of auto");
check((await call("GET", "/daily/iets")).status === 404, "onbekend spel");
const pl = await call("GET", "/daily/parkstad-dag/plan?days=20");
check(pl.status === 200 && pl.body.days.length === 20 && pl.body.days[0].date === dy.body.date && pl.body.days[0].twist === dy.body.twist, "plan: begint met vandaag");
check(pl.body.days.every((d, i) => i === 0 || (d.date > pl.body.days[i - 1].date && (d.twist !== pl.body.days[i - 1].twist || /-12-2[56]$/.test(d.date)))), "plan: nooit twee dagen dezelfde regel (behalve met kerst)");
check((await call("GET", "/daily/parkstad-dag/plan?days=999")).body.days.length === 30, "plan: hooguit 30 dagen");
const k3 = await call("POST", "/account");
check((await call("POST", "/score/parkstad-dag", k3.body.token, { pid: "pidD1", level: dy.body.date, ms: 5000, name: "Dag", num: 3 })).status === 400, "dag: onmogelijke tijd");
check((await call("POST", "/score/parkstad-dag", k3.body.token, { pid: "pidD1", level: "2020-01-01", ms: 90000, name: "Dag", num: 3 })).status === 404, "dag: oude dag kan niet meer");
check((await call("POST", "/score/parkstad-dag", k3.body.token, { pid: "pidD1", level: dy.body.date, ms: 90000, name: "Dag", num: 3, splits: [30000, 60000, 90000] })).body.ok, "dag: tijd insturen");
await call("POST", "/score/parkstad-dag", k3.body.token, { pid: "pidD2", level: dy.body.date, ms: 95000, name: "Dag2", num: 4 });
let db = await call("GET", "/board/parkstad-dag/" + dy.body.date + "?pid=pidD2", k3.body.token);
check(db.body.total === 2 && db.body.top[0].name === "Dag" && db.body.me.rank === 2, "dag: ranglijst");
check((await call("GET", "/board/parkstad-dag/2020-01-01")).body.total === 0, "dag: oude ranglijst leeg maar op te vragen");
check((await call("GET", "/board/parkstad-dag/gisteren")).status === 404, "dag: rare datum");
check((await call("POST", "/ghost/parkstad-dag", k3.body.token, { pid: "pidD1", level: dy.body.date, ms: 90000, data: G1 })).body.ok === true, "dag: spookrit");
ch = await call("GET", "/chase/parkstad-dag/" + dy.body.date + "?pid=pidD2", k3.body.token);
check(ch.body.target.rank === 1 && ch.body.target.ghost === G1 && ch.body.target.splits.length === 3, "dag: tegen de nummer 1 met spookrit");
check((await call("GET", "/board/parkstad-dag/" + dy.body.date + "?period=week")).body.total === 0, "dag: geen weeklijst");
let st = await call("GET", "/daily/parkstad-dag?pid=pidD1", k3.body.token);
check(st.body.me && st.body.me.streak === 1 && st.body.me.best_streak === 1 && st.body.me.today === true, "dag: reeks van 1");
st = await call("GET", "/daily/parkstad-dag?pid=pidX", k3.body.token);
check(st.body.me.streak === 0 && st.body.me.today === false, "dag: geen reeks zonder ritten");
check((await call("GET", "/daily/parkstad-dag?pid=pidD1")).body.me === undefined, "dag: reeks alleen met token");
// mijnpenningen: gereden dagen en dagzeges
check(st.body.me.days === 0 && st.body.me.wins === 0, "dag: niets gereden, geen zeges");
if (ADMIN) {
	const wins = async (k, pid) => (await call("GET", "/daily/parkstad-dag?pid=" + pid, k.body.token)).body.me;
	const k4 = await call("POST", "/account");
	check((await call("POST", "/admin/close-days", k3.body.token, {})).status === 401, "dagzege: alleen admin sluit af");
	check((await wins(k3, "pidD1")).days === 1 && (await wins(k3, "pidD1")).wins === 0, "dagzege: vandaag nog open");
	await call("POST", "/score/parkstad-dag", k4.body.token, { pid: "pidE1", level: dy.body.date, ms: 89000, name: "E", num: 5 });
	const noon = Date.parse(dy.body.date + "T12:00:00Z");
	await call("POST", "/admin/close-days", ADMIN, { at: noon + 86400000 });
	check((await wins(k4, "pidE1")).wins === 1 && (await wins(k3, "pidD1")).wins === 0, "dagzege: de snelste, met twee spelers");
	await call("POST", "/admin/close-days", ADMIN, { at: noon + 3 * 86400000 });
	check((await wins(k4, "pidE1")).wins === 1, "dagzege: telt één keer, lege dagen geven niets");
	check((await call("GET", "/export", k4.body.token)).body.daily_wins.length === 1, "dagzege: staat in inzage");
	// maandstand (met --var MONTHS_FROM:<deze maand>); profielen van hetzelfde account tellen niet als verslagen
	const mo = async (k, pid, at) => (await call("GET", "/month/parkstad-dag?pid=" + pid, k && k.body.token)).body;
	let ms = await mo(k4, "pidE1");
	if (!ms.starts) {
		check(ms.month === dy.body.date.slice(0, 7) && ms.total === 3 && ms.top.map((x) => x.points).join() === "2,1,1", "maand: 1 punt + 1 per ander account");
		check(ms.me.rank === 1 && ms.me.wins === 1 && ms.top[0].me && ms.champion === null, "maand: eigen plek");
		ms = await mo(k3, "pidD1");
		check(ms.me.rank === 2 && ms.me.behind === 1 && ms.me.behind_name === "E", "maand: achter wie");
		check((await wins(k3, "pidD1")).month.rank === 2 && (await mo(null, "x")).me === null, "maand: ook bij de daguitdaging, en zonder account");
		// maand voorbij: kampioen (het kroontje geldt de maand erna)
		await call("POST", "/admin/close-days", ADMIN, { at: noon + 40 * 86400000 });
		check((await wins(k4, "pidE1")).champ === 1 && (await wins(k3, "pidD1")).champ === 0, "maand: kampioen");
		check((await call("GET", "/export", k4.body.token)).body.month_wins[0].points === 2, "maand: staat in inzage");
	} else {
		console.log("(maandstand niet getest: start met --var MONTHS_FROM:" + dy.body.date.slice(0, 7) + ")");
	}
	check((await call("GET", "/month/iets")).status === 404, "maand: onbekend spel");
	await call("POST", "/score/parkstad-dag/forget", k4.body.token, { pid: "pidE1" });
	check((await wins(k4, "pidE1")).wins === 0, "dagzege: profiel gewist");
	await call("POST", "/delete", k4.body.token);
}
// pushmeldingen: een nep-pushdienst op 8799 ontsleutelt de berichten (eigen uitwerking van
// RFC 8291 met node:crypto) en controleert de VAPID-handtekening
const pk = await call("GET", "/push/key");
if (pk.status === 200) {
	const nc = await import("node:crypto");
	const http = await import("node:http");
	const ua = nc.createECDH("prime256v1");
	ua.generateKeys();
	const uaAuth = nc.randomBytes(16);
	const got = [];
	const srv = http.createServer((req, res) => {
		const parts = [];
		req.on("data", (x) => parts.push(x));
		req.on("end", () => {
			const buf = Buffer.concat(parts);
			try {
				const [, jwt, k] = req.headers.authorization.match(/^vapid t=([^,]+), k=(.+)$/);
				const [h, b, sig] = jwt.split(".");
				const key = nc.createPublicKey({ key: { kty: "EC", crv: "P-256", x: Buffer.from(k, "base64url").subarray(1, 33).toString("base64url"),
					y: Buffer.from(k, "base64url").subarray(33).toString("base64url") }, format: "jwk" });
				const okSig = nc.verify("sha256", Buffer.from(h + "." + b), { key, dsaEncoding: "ieee-p1363" }, Buffer.from(sig, "base64url"));
				const claims = JSON.parse(Buffer.from(b, "base64url"));
				const salt = buf.subarray(0, 16), idlen = buf[20], asPub = buf.subarray(21, 21 + idlen), ct = buf.subarray(21 + idlen);
				const shared = ua.computeSecret(asPub);
				const ikm = Buffer.from(nc.hkdfSync("sha256", shared, uaAuth, Buffer.concat([Buffer.from("WebPush: info\0"), ua.getPublicKey(), asPub]), 32));
				const cek = Buffer.from(nc.hkdfSync("sha256", ikm, salt, Buffer.from("Content-Encoding: aes128gcm\0"), 16));
				const nonce = Buffer.from(nc.hkdfSync("sha256", ikm, salt, Buffer.from("Content-Encoding: nonce\0"), 12));
				const dc = nc.createDecipheriv("aes-128-gcm", cek, nonce);
				dc.setAuthTag(ct.subarray(ct.length - 16));
				const plain = Buffer.concat([dc.update(ct.subarray(0, ct.length - 16)), dc.final()]);
				got.push({ path: req.url, okSig, k, aud: claims.aud, enc: req.headers["content-encoding"], msg: JSON.parse(plain.subarray(0, plain.length - 1)), pad: plain[plain.length - 1] });
			} catch (err) {
				got.push({ path: req.url, error: String(err) });
			}
			res.statusCode = req.url.startsWith("/gone") ? 410 : 201;
			res.end();
		});
	}).listen(8799);
	const kp = await call("POST", "/account");
	const sub = (path, kinds, pid) => ({ endpoint: "http://localhost:8799" + path, keys: { p256dh: ua.getPublicKey().toString("base64url"), auth: uaAuth.toString("base64url") }, pid, kinds });
	check((await call("POST", "/push/parkstad", kp.body.token, { ...sub("/a", ["reeks"], "pidP1"), endpoint: "https://evil.example/x" })).status === 400, "push: onbekende pushdienst");
	check((await call("POST", "/push/parkstad", null, sub("/a", ["reeks"], "pidP1"))).status === 401, "push: alleen met token");
	check((await call("POST", "/push/parkstad", kp.body.token, sub("/a", ["reeks", "dag", "onzin"], "pidP1"))).body.kinds.join() === "reeks,dag", "push: aanmelden");
	check((await call("POST", "/push/parkstad", kp.body.token, sub("/gone", ["dag"], "pidP2"))).body.on, "push: tweede apparaat");
	let t = await call("POST", "/push/parkstad/test", kp.body.token, { endpoint: "http://localhost:8799/a" });
	check(t.status === 200 && got.length === 1 && !got[0].error && got[0].okSig && got[0].k === pk.body.key && got[0].aud === "http://localhost:8799"
		&& got[0].enc === "aes128gcm" && got[0].pad === 2 && got[0].msg.body.includes("Meldingen staan aan"), "push: testmelding versleuteld en ondertekend");
	if (ADMIN) {
		got.length = 0;
		let run = await call("POST", "/admin/push-run", ADMIN, { kind: "dag" });
		const dagA = got.find((x) => x.path === "/a");
		check(run.body.sent === 1 && dagA && dagA.msg.title === "Daguitdaging van vandaag" && dagA.msg.body.includes(" · "), "push: dagmelding");
		const ex = await call("GET", "/export", kp.body.token);
		check(ex.body.notifications.length === 1 && ex.body.notifications[0].kinds === "reeks,dag", "push: 410 = afgemeld, staat in inzage");
		// reeks: vandaag gereden (pidP1) of geen reeks: geen herinnering; morgen wel (reeks van 1)
		await call("POST", "/score/parkstad-dag", kp.body.token, { pid: "pidP1", level: dy.body.date, ms: 90000, name: "P", num: 1, splits: [30000, 60000] });
		const meD = (await call("GET", "/daily/parkstad-dag?pid=pidP1", kp.body.token)).body.me;
		check(meD && meD.today && meD.ms === 90000 && meD.splits.join() === "30000,60000", "daguitdaging: eigen tijd van vandaag voor andere apparaten");
		got.length = 0;
		run = await call("POST", "/admin/push-run", ADMIN, { kind: "reeks" });
		check(run.body.sent === 0 && run.body.skipped === 1 && got.length === 0, "push: geen herinnering als je vandaag reed");
		run = await call("POST", "/admin/push-run", ADMIN, { kind: "dag" });
		check(run.body.sent === 0 && run.body.skipped === 1 && got.length === 0, "push: geen daguitdaging als je vandaag al reed");
		run = await call("POST", "/admin/push-run", ADMIN, { kind: "reeks", at: Date.parse(dy.body.date + "T12:00:00Z") + 86400000 });
		check(run.body.sent === 1 && got.length === 1 && got[0].msg.title === "Je reeks: 1 dag op rij", "push: herinnering met reeks");
	}
	if (ADMIN) {
		// voorbijgegaan: alleen wie zakt, hooguit één per dag, niet 's nachts, niet als het niet meer klopt
		const day = 86400000, noon = Date.parse(dy.body.date + "T11:00:00Z");
		const run = async (at) => { got.length = 0; return (await call("POST", "/admin/push-run", ADMIN, { kind: "voorbij", at })).body.sent; };
		const kq = await call("POST", "/account");
		const rit = (k, pid, level, ms, name) => call("POST", "/score/parkstad-tijdrit", k.body.token, { pid, level, ms, name, num: 2 });
		await rit(kp, "pidP1", "landgraaf", 70000, "P");
		await call("POST", "/push/parkstad", kp.body.token, sub("/a", ["voorbij"], "pidP1"));
		got.length = 0;
		await rit(kq, "pidQ1", "landgraaf", 71000, "Joost");
		check(await run(noon) === 0, "voorbij: langzamer geeft niets");
		got.length = 0;
		await rit(kq, "pidQ1", "landgraaf", 69800, "Joost");
		await new Promise((ok) => setTimeout(ok, 400));
		let msg = got.find((x) => x.path === "/a");          // overdag gaat hij meteen
		if (!msg) {
			await run(noon);
			msg = got[0];
		}
		check(msg && msg.msg.title === "Joost is je voorbij!" && msg.msg.body.startsWith("Tijdrit Landgraaf: 1:09.80, dat is 0,20 s sneller"), "voorbij: melding");
		await rit(kq, "pidQ1", "landgraaf", 69000, "Joost");
		check(await run(noon) === 0, "voorbij: niet nog eens als hij al voor je stond");
		await rit(kp, "pidP1", "kerkrade", 80000, "P");
		await rit(kq, "pidQ1", "kerkrade", 79000, "");
		check(await run(noon) === 0, "voorbij: hooguit één per dag");
		check(await run(noon + day - 9 * 3600000) === 0, "voorbij: niet 's nachts");
		check(await run(noon + day - 3 * 3600000) === 1 && got[0].msg.title === "Iemand is je voorbij!", "voorbij: de volgende ochtend, anoniem");
		await rit(kp, "pidP1", "heerlen", 90000, "P");
		await rit(kq, "pidQ1", "heerlen", 89000, "Joost");
		await rit(kp, "pidP1", "heerlen", 88000, "P");
		check(await run(noon + 2 * day - 3 * 3600000) === 0, "voorbij: plek al teruggepakt = geen melding");
		await call("POST", "/delete", kq.body.token);
	}
	check((await call("POST", "/push/parkstad", kp.body.token, sub("/a", [], "pidP1"))).body.off, "push: niets aan = afgemeld");
	await call("POST", "/push/parkstad", kp.body.token, sub("/a", ["dag"], "pidP1"));
	check((await call("POST", "/push/parkstad/off", kp.body.token, { endpoint: "http://localhost:8799/a" })).body.off, "push: afmelden");
	check((await call("POST", "/push/parkstad/test", kp.body.token, { endpoint: "http://localhost:8799/a" })).status === 404, "push: afgemeld = geen test");
	await call("POST", "/delete", kp.body.token);
	srv.close();
}
await call("POST", "/delete", k3.body.token);
await call("POST", "/delete", k1.body.token);
await call("POST", "/delete", k2.body.token);
console.log("alles goed:", ok, "controles");
