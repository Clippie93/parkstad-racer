// Test van de multiplayer-server: draai eerst `npm run dev` (lokaal) en dan `npm test`,
// of SERVER=https://... npm test voor de echte server.
// Controleert: nieuwe code, binnenkomen, host, tekst en binair doorsturen, ping/pong,
// vertrekken met hostwissel, en een volle kamer (9e speler).
const BASE = process.env.SERVER || "http://127.0.0.1:8787";
const WS_BASE = BASE.replace(/^http/, "ws");

function connect(code, name, key = "") {
	return new Promise((resolve, reject) => {
		const ws = new WebSocket(`${WS_BASE}/room/${code}?name=${encodeURIComponent(name)}` + (key ? `&key=${key}` : ""));
		ws.binaryType = "arraybuffer";
		ws.inbox = [];
		ws.onmessage = (e) => ws.inbox.push(e.data);
		ws.onopen = () => resolve(ws);
		ws.onerror = (e) => reject(new Error("verbinding mislukt: " + name));
	});
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let failed = 0;
function check(ok, what) {
	console.log((ok ? "OK   " : "FOUT ") + what);
	if (!ok) failed++;
}
const texts = (ws) => ws.inbox.filter((m) => typeof m === "string").map((m) => JSON.parse(m));
const bins = (ws) => ws.inbox.filter((m) => typeof m !== "string").map((m) => new Uint8Array(m));

const res = await fetch(`${BASE}/new`);
const { code } = await res.json();
check(/^[A-Z]{4}$/.test(code), `nieuwe kamercode ${code}`);

const a = await connect(code, "Cliff");
await sleep(150);
const wa = texts(a).find((m) => m.t === "welcome");
check(wa && wa.id === 1 && wa.host === 1, "eerste speler is nummer 1 en host");

const b = await connect(code, "Bram");
await sleep(150);
const wb = texts(b).find((m) => m.t === "welcome");
check(wb && wb.id === 2 && wb.host === 1 && wb.players.length === 2, "tweede speler ziet beide spelers");
check(texts(a).some((m) => m.t === "join" && m.id === 2 && m.name === "Bram"), "host hoort dat Bram erbij komt");

a.send(JSON.stringify({ t: "chat", text: "hoi" }));
b.send(new Uint8Array([10, 20, 30]));
b.send(JSON.stringify({ t: "ping", c: 123 }));
await sleep(200);
check(texts(b).some((m) => m.t === "chat" && m.from === 1 && m.text === "hoi"), "tekstbericht komt aan met afzender");
const bin = bins(a).find((m) => m.length === 4);
check(bin && bin[0] === 2 && bin[1] === 10 && bin[3] === 30, "binair bericht komt aan met afzender-byte");
check(texts(b).some((m) => m.t === "pong" && m.c === 123 && m.s > 0), "ping krijgt pong met servertijd");
check(!texts(a).some((m) => m.t === "pong"), "pong gaat alleen naar wie pingde");

// vol: 6 extra (samen 8), dan een 9e
const extra = [];
for (let i = 3; i <= 8; i++) extra.push(await connect(code, "Speler" + i));
await sleep(200);
const ninth = await connect(code, "Negen");
await sleep(200);
check(texts(ninth).some((m) => m.t === "error" && m.reason === "full"), "9e speler krijgt 'kamer vol'");

// host vertrekt: nummer 2 wordt host
a.close();
await sleep(300);
check(texts(b).some((m) => m.t === "leave" && m.id === 1), "anderen horen dat de host weg is");
check(texts(b).some((m) => m.t === "host" && m.id === 2), "speler 2 wordt de nieuwe host");

for (const ws of [b, ninth, ...extra]) ws.close();
await sleep(200);

// opnieuw verbinden (met key): plek blijft bewaard, zelfde nummer, host blijft host
{
	const { code: c2 } = await (await fetch(`${BASE}/new`)).json();
	const h = await connect(c2, "Host", "keyH");
	const g = await connect(c2, "Gast", "keyG");
	await sleep(200);
	h.close();     // verbinding weg (geen "bye")
	await sleep(300);
	check(texts(g).some((m) => m.t === "away" && m.id === 1), "weggevallen host: anderen horen 'away'");
	check(!texts(g).some((m) => m.t === "leave"), "nog geen 'leave' binnen de bewaartijd");
	check(!texts(g).some((m) => m.t === "host"), "host blijft host zolang zijn plek bewaard is");
	const n = await connect(c2, "Nieuw", "keyN");
	await sleep(200);
	const wn = texts(n).find((m) => m.t === "welcome");
	check(wn && wn.id === 3 && wn.players.some((p) => p.id === 1 && p.away), "nieuwe speler krijgt niet de bewaarde plek");
	const h2 = await connect(c2, "Host", "keyH");
	await sleep(200);
	const wh = texts(h2).find((m) => m.t === "welcome");
	check(wh && wh.id === 1 && wh.host === 1, "terug met dezelfde key: zelfde nummer en nog steeds host");
	check(texts(g).some((m) => m.t === "back" && m.id === 1), "anderen horen 'back'");
	// oude verbinding nog open en dezelfde key komt binnen: overnemen
	const g2 = await connect(c2, "Gast", "keyG");
	await sleep(300);
	const wg = texts(g2).find((m) => m.t === "welcome");
	check(wg && wg.id === 2, "dubbele verbinding met dezelfde key neemt de plek over");
	check(!texts(h2).some((m) => m.t === "leave" && m.id === 2), "geen 'leave' bij overnemen");
	// bewust weg (bye): meteen leave
	n.send(JSON.stringify({ t: "bye" }));
	await sleep(300);
	check(texts(h2).some((m) => m.t === "leave" && m.id === 3), "'bye' = meteen weg");
	// bewaartijd om (GRACE_MS in de testomgeving kort): leave
	if (process.env.GRACE_TEST) {
		g2.close();
		await sleep(Number(process.env.GRACE_TEST));
		check(texts(h2).some((m) => m.t === "leave" && m.id === 2), "na de bewaartijd: 'leave'");
	}
	for (const ws of [h2, g2, g, n]) ws.close();
	await sleep(200);
}
console.log(failed === 0 ? "\nAlles goed." : `\n${failed} fout(en).`);
process.exit(failed === 0 ? 0 : 1);
