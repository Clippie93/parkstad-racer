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
//                                  (Authorization: Bearer <ADMIN_KEY>, geheim op Cloudflare)
// Met token: header "Authorization: Bearer <token>".
//
// Bewaard: accountcode, gehashte tokens (SHA-256, de token zelf nooit), de saves, en voor
// het afremmen van raden een hash van het IP-adres die na een uur weer weg is.

import { DurableObject } from "cloudflare:workers";

const CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";   // geen I, O, 0 en 1
const LINK_MS = 10 * 60 * 1000;
const SAVE_MAX = 256 * 1024;
const CLAIM_FAILS = 10;          // mislukte koppelcodes per IP per 10 minuten
const NEW_ACCOUNTS = 30;         // nieuwe accounts per IP per uur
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

export default {
	async fetch(request, env) {
		if (request.method === "OPTIONS") {
			return new Response(null, { headers: HEADERS });
		}
		// alles in één object: weinig spelers, en zo blijven koppelcodes en saves bij elkaar
		const box = env.ACCOUNTS.get(env.ACCOUNTS.idFromName("all"));
		const ip = request.headers.get("CF-Connecting-IP") || "local";
		const admin = env.ADMIN_KEY && bearer(request) === env.ADMIN_KEY;
		return box.handle(request.method, new URL(request.url).pathname, bearer(request),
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
		sql.exec("CREATE TABLE IF NOT EXISTS hits (ip TEXT, kind TEXT, t INTEGER)");
	}

	async handle(method, path, tok, data, ip, admin) {
		const sql = this.ctx.storage.sql;
		const now = Date.now();
		sql.exec("DELETE FROM links WHERE expires < ?", now);
		sql.exec("DELETE FROM hits WHERE t < ?", now - 60 * 60 * 1000);
		const hits = (kind, ms) => sql.exec("SELECT COUNT(*) AS n FROM hits WHERE ip = ? AND kind = ? AND t > ?", ip, kind, now - ms).one().n;

		if (path === "/account" && method === "POST") {
			if (hits("new", 60 * 60 * 1000) >= NEW_ACCOUNTS) {
				return json({ error: "te veel nieuwe accounts, probeer het later" }, 429);
			}
			sql.exec("INSERT INTO hits (ip, kind, t) VALUES (?, 'new', ?)", ip, now);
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
				sql.exec("INSERT INTO hits (ip, kind, t) VALUES (?, 'claim', ?)", ip, now);
				return json({ error: "code onbekend of verlopen" }, 404);
			}
			sql.exec("DELETE FROM links WHERE code = ?", c);
			const old = await this.who(tok, now);
			if (old && old !== row.account) {
				sql.exec("DELETE FROM tokens WHERE hash = ?", await sha(tok));
				if (sql.exec("SELECT COUNT(*) AS n FROM tokens WHERE account = ?", old).one().n === 0) {
					this.forget(old);
				}
			}
			return json({ account: row.account, token: await this.newToken(row.account) });
		}
		if (path === "/admin/link" && method === "POST") {
			if (!admin) {
				return json({ error: "geen toegang" }, 401);
			}
			const id = String((data && data.account) || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
			if (!sql.exec("SELECT id FROM accounts WHERE id = ?", id).toArray().length) {
				return json({ error: "account onbekend" }, 404);
			}
			return json(this.newLink(id, now));
		}

		// vanaf hier: alleen met een geldige token
		const account = await this.who(tok, now);
		if (!account) {
			return json({ error: "niet ingelogd" }, 401);
		}
		if (path === "/me" && method === "GET") {
			return json({ account });
		}
		if (path === "/link" && method === "POST") {
			return json(this.newLink(account, now));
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

	forget(account) {
		const sql = this.ctx.storage.sql;
		for (const t of ["tokens", "saves", "links"]) {
			sql.exec(`DELETE FROM ${t} WHERE account = ?`, account);
		}
		sql.exec("DELETE FROM accounts WHERE id = ?", account);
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
