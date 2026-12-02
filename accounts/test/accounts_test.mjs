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
console.log("alles goed:", ok, "controles");
