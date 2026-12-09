// Pushmeldingen (Web Push) zonder externe bibliotheek: versleutelen volgens RFC 8291
// (aes128gcm, RFC 8188) en aanmelden bij de pushdienst met VAPID (RFC 8292).
//
// Een abonnement komt van de browser: een adres (endpoint) bij de pushdienst van Apple,
// Google of Mozilla, en twee sleutels (p256dh, auth). Alleen de browser kan het bericht
// ontsleutelen; de pushdienst ziet alleen versleutelde bytes.
//
// VAPID-sleutels: VAPID_PUBLIC (niet geheim, ook in het spel) en VAPID_PRIVATE (geheim op
// Cloudflare), allebei base64url: de publieke als 65 bytes (04 || x || y), de geheime als 32 bytes (d).

const te = new TextEncoder();

export function b64u(bytes) {
	let s = "";
	for (const b of bytes) s += String.fromCharCode(b);
	return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function unb64u(str) {
	const s = String(str).replace(/-/g, "+").replace(/_/g, "/");
	const bin = atob(s + "===".slice((s.length + 3) % 4));
	const out = new Uint8Array(bin.length);
	for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
	return out;
}

function concat(...parts) {
	const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
	let o = 0;
	for (const p of parts) {
		out.set(p, o);
		o += p.length;
	}
	return out;
}

async function hkdf(salt, ikm, info, bytes) {
	const key = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
	return new Uint8Array(await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt, info }, key, bytes * 8));
}

// Sleutel uit een publieke punt (65 bytes) en eventueel een geheime d (32 bytes).
async function ecKey(pub, d, usage) {
	const jwk = { kty: "EC", crv: "P-256", x: b64u(pub.slice(1, 33)), y: b64u(pub.slice(33, 65)), ext: true };
	if (d) jwk.d = b64u(d);
	return crypto.subtle.importKey("jwk", jwk, usage === "sign" ? { name: "ECDSA", namedCurve: "P-256" } : { name: "ECDH", namedCurve: "P-256" },
		false, usage === "sign" ? ["sign"] : usage === "derive" ? ["deriveBits"] : []);
}

// Bericht versleutelen voor één abonnement. test: {asPublic, asPrivate, salt} (RFC 8291,
// bijlage A); anders een nieuw sleutelpaar en zout per bericht.
export async function encrypt(payload, p256dh, auth, test = null) {
	const uaPublic = unb64u(p256dh);
	const authSecret = unb64u(auth);
	if (uaPublic.length !== 65 || authSecret.length !== 16) {
		throw new Error("ongeldige sleutels");
	}
	let asPublic, asPrivKey, salt;
	if (test) {
		asPublic = unb64u(test.asPublic);
		asPrivKey = await ecKey(asPublic, unb64u(test.asPrivate), "derive");
		salt = unb64u(test.salt);
	} else {
		const pair = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
		asPublic = new Uint8Array(await crypto.subtle.exportKey("raw", pair.publicKey));
		asPrivKey = pair.privateKey;
		salt = crypto.getRandomValues(new Uint8Array(16));
	}
	const uaKey = await ecKey(uaPublic, null, "public");
	const shared = new Uint8Array(await crypto.subtle.deriveBits({ name: "ECDH", public: uaKey }, asPrivKey, 256));
	const ikm = await hkdf(authSecret, shared, concat(te.encode("WebPush: info\0"), uaPublic, asPublic), 32);
	const cek = await hkdf(salt, ikm, te.encode("Content-Encoding: aes128gcm\0"), 16);
	const nonce = await hkdf(salt, ikm, te.encode("Content-Encoding: nonce\0"), 12);
	const data = typeof payload === "string" ? te.encode(payload) : payload;
	const key = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["encrypt"]);
	const ct = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, key, concat(data, new Uint8Array([2]))));
	const rs = new Uint8Array([0, 0, 16, 0]);       // recordgrootte 4096
	return concat(salt, rs, new Uint8Array([65]), asPublic, ct);
}

// Authorization-kop voor de pushdienst van dit endpoint (geldig 12 uur).
export async function vapid(endpoint, env, now) {
	const pub = unb64u(env.VAPID_PUBLIC);
	const key = await ecKey(pub, unb64u(env.VAPID_PRIVATE), "sign");
	const head = b64u(te.encode(JSON.stringify({ typ: "JWT", alg: "ES256" })));
	const body = b64u(te.encode(JSON.stringify({
		aud: new URL(endpoint).origin,
		exp: Math.floor(now / 1000) + 12 * 3600,
		sub: env.VAPID_SUBJECT || "https://cliffwings.nl/parkstad-racer/",
	})));
	const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, te.encode(head + "." + body)));
	return `vapid t=${head}.${body}.${b64u(sig)}, k=${env.VAPID_PUBLIC}`;
}

// Alleen naar bekende pushdiensten (geen willekeurige adressen laten aanroepen).
const PUSH_HOSTS = [/^web\.push\.apple\.com$/, /^fcm\.googleapis\.com$/, /^updates\.push\.services\.mozilla\.com$/,
	/^[a-z0-9-]+\.notify\.windows\.com$/, /^push\.services\.mozilla\.com$/];
export function pushHostOk(endpoint, env) {
	let u;
	try {
		u = new URL(endpoint);
	} catch (e) {
		return false;
	}
	if (env && env.PUSH_TEST_HOST && u.host === env.PUSH_TEST_HOST) {
		return true;                                  // lokale tests: nep-pushdienst
	}
	return u.protocol === "https:" && PUSH_HOSTS.some((r) => r.test(u.hostname));
}

// Eén melding versturen. Geeft de HTTP-status van de pushdienst terug (201 = goed; 404 of
// 410 = abonnement bestaat niet meer).
export async function send(sub, message, env, now) {
	const body = await encrypt(JSON.stringify(message), sub.p256dh, sub.auth);
	const r = await fetch(sub.endpoint, {
		method: "POST",
		headers: {
			"Content-Encoding": "aes128gcm",
			"Content-Type": "application/octet-stream",
			TTL: "14400",                              // 4 uur: daarna is de herinnering niet meer zinvol
			Urgency: "normal",
			Authorization: await vapid(sub.endpoint, env, now),
		},
		body,
	});
	return r.status;
}
