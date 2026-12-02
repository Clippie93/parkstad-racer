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

export default {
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
		sql.exec("CREATE TABLE IF NOT EXISTS identities (provider TEXT, sub TEXT, account TEXT, created INTEGER, PRIMARY KEY (provider, sub))");
		sql.exec("CREATE TABLE IF NOT EXISTS logins (id TEXT PRIMARY KEY, back TEXT, created INTEGER, sub TEXT, err TEXT)");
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

	async handle(method, path, tok, data, ip, admin) {
		const sql = this.ctx.storage.sql;
		const now = Date.now();
		sql.exec("DELETE FROM links WHERE expires < ?", now);
		sql.exec("DELETE FROM hits WHERE t < ?", now - 60 * 60 * 1000);
		const hits = (kind, ms) => sql.exec("SELECT COUNT(*) AS n FROM hits WHERE ip = ? AND kind = ? AND t > ?", ip, kind, now - ms).one().n;

		if (path === "/account" && method === "POST") {
			if (hits("new", 60 * 60 * 1000) >= (parseInt(this.env.NEW_ACCOUNTS_PER_HOUR, 10) || NEW_ACCOUNTS)) {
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
				await this.retire(tok, old, row.account);
			}
			return json({ account: row.account, token: await this.newToken(row.account) });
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
		};
	}

	forget(account) {
		const sql = this.ctx.storage.sql;
		for (const t of ["tokens", "saves", "links", "identities"]) {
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
