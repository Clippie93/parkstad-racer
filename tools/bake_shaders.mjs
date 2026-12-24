// Maakt build/web/index.shaders.js: web/shaders.js plus de lijst met shaders die het spel gebruikt,
// per beeldstand (low, fast, high). Opent daarvoor de verse webexport in Chrome (zonder venster),
// laat het menu alles voorbereiden en schrijft op welke shaders Godot aan de browser geeft.
// Gebruik: node tools/bake_shaders.mjs [map met de export]. Zonder Chrome of bij een fout: stopt
// met een foutmelding, zodat publish_web.sh niet met een oude lijst doorgaat.
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdtempSync, rmSync, readFileSync, writeFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, extname } from 'node:path';

const dir = process.argv[2] || 'build/web';
const CHROME = process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png' };
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

// In de pagina, voor alles uit: geen verkeer naar buiten (geen statistieken of accounts), en
// elk gelinkt programma onthouden vanaf het moment dat het spel met voorbereiden begint.
function recorder(level) {
	window.pkBake = level;
	const lokaal = (u) => !/^(https?|wss?):/.test(u) || u.startsWith(location.origin);
	const f = window.fetch;
	window.fetch = function (u, x) { return lokaal(String((u && u.url) || u)) ? f.call(this, u, x) : Promise.reject(new Error('geblokt')); };
	navigator.sendBeacon = () => true;
	window.WebSocket = function () { throw new Error('geblokt'); };
	const xo = XMLHttpRequest.prototype.open;
	XMLHttpRequest.prototype.open = function (m, u, ...r) { return xo.call(this, m, lokaal(String(u)) ? u : '/geblokt', ...r); };
	if (navigator.serviceWorker) Object.defineProperty(navigator.serviceWorker, 'register', { value: () => new Promise(() => {}) });
	const P = WebGL2RenderingContext.prototype, src = P.shaderSource, link = P.linkProgram, tekst = new WeakMap();
	const uit = window.__paren = [];
	let aan = false;
	P.shaderSource = function (s, t) { tekst.set(s, t); return src.call(this, s, t); };
	P.linkProgram = function (p) {
		const a = this.getAttachedShaders(p) || [];
		const van = (soort) => a.filter((s) => this.getShaderParameter(s, this.SHADER_TYPE) === soort).map((s) => tekst.get(s))[0] || '';
		const v = van(this.VERTEX_SHADER), fr = van(this.FRAGMENT_SHADER);
		if (aan && fr.length > 50000) uit.push([v, fr]);
		return link.call(this, p);
	};
	const nep = { start() { aan = true; }, nu() {}, over: () => 0, stand: { gebruikt: 0, mis: 0 } };
	Object.defineProperty(window, 'pkShaders', { get: () => nep, set() {} });
}

const server = createServer((q, r) => {
	let p = decodeURIComponent(q.url.split('?')[0]);
	if (p === '/') p = '/index.html';
	const file = join(dir, p);
	if (p.includes('..') || !existsSync(file)) { r.writeHead(404); return r.end(); }
	r.writeHead(200, { 'Content-Type': TYPES[extname(file)] || 'application/octet-stream' });
	r.end(readFileSync(file));
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const url = `http://127.0.0.1:${server.address().port}/`;

async function vang(level) {
	const prof = mkdtempSync(join(tmpdir(), 'pk-bake-'));
	const c = spawn(CHROME, ['--headless=new', '--use-angle=metal', '--enable-gpu', '--no-first-run', '--mute-audio',
		'--disable-background-networking', '--window-size=844,390', '--user-data-dir=' + prof, '--remote-debugging-port=0', 'about:blank'], { stdio: 'ignore' });
	const weg = new Promise((r) => c.on('exit', r));
	try {
		let port = 0;
		for (let i = 0; i < 100 && !port; i++) { await wait(100); try { port = +readFileSync(join(prof, 'DevToolsActivePort'), 'utf8').split('\n')[0]; } catch {} }
		const t = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((x) => x.type === 'page');
		const ws = new WebSocket(t.webSocketDebuggerUrl);
		await new Promise((r) => { ws.onopen = r; });
		let id = 0;
		const open = {};
		ws.onmessage = (e) => { const d = JSON.parse(e.data); if (d.id) { open[d.id](d.result); delete open[d.id]; } };
		const send = (method, params = {}) => new Promise((r) => { open[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
		const js = async (expression) => (await send('Runtime.evaluate', { expression, returnByValue: true })).result.value;
		await send('Page.enable');
		await send('Emulation.setDeviceMetricsOverride', { width: 844, height: 390, deviceScaleFactor: level === 'high' ? 1 : 3, mobile: false });
		await send('Page.addScriptToEvaluateOnNewDocument', { source: `(${recorder})(${JSON.stringify(level)})` });
		await send('Page.navigate', { url });
		for (let i = 0; i < 360; i++) {
			await wait(250);
			if (await js('!!window.pkWarmKlaar')) return JSON.parse(await js('JSON.stringify(window.__paren)'));
		}
		throw new Error(`${level}: het menu was na 90 s niet klaar met voorbereiden`);
	} finally {
		c.kill(); await weg;
		rmSync(prof, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
	}
}

try {
	const D = { standen: {}, paren: [], teksten: [], regels: [] };
	const regel = new Map(), tekst = new Map(), paar = new Map();
	// elke tekst als stukken van een gezamenlijke lijst regels: de shaders lijken sterk op elkaar
	const zet = (t) => {
		if (tekst.has(t)) return tekst.get(t);
		const runs = [], r = t.split('\n');
		for (let i = 0; i < r.length;) {
			// het langste stuk dat al in de lijst staat; anders de regel erbij zetten
			let van = -1, lang = 0;
			for (const k of regel.get(r[i]) || []) {
				let n = 1;
				while (i + n < r.length && D.regels[k + n] === r[i + n]) n++;
				if (n > lang) { lang = n; van = k; }
			}
			if (!lang) {
				van = D.regels.push(r[i]) - 1;
				lang = 1;
				if (!regel.has(r[i])) regel.set(r[i], []);
				regel.get(r[i]).push(van);
			} else if (lang < 4) {
				// kort stukje: opnieuw opschrijven, zodat volgende shaders in één lang stuk passen
				lang = 1;
				van = D.regels.push(r[i]) - 1;
				regel.get(r[i]).push(van);
			}
			const n = runs.length;
			if (n && runs[n - 2] + runs[n - 1] === van) runs[n - 1] += lang; else runs.push(van, lang);
			i += lang;
		}
		tekst.set(t, D.teksten.length);
		D.teksten.push(runs);
		return D.teksten.length - 1;
	};
	const standen = ['low', 'fast', 'high'];
	const lijsten = await Promise.all(standen.map(vang));
	standen.forEach((s, i) => {
		const keer = {};
		D.standen[s] = lijsten[i].map(([v, f]) => {
			const a = [zet(v), zet(f)];
			keer[a] = (keer[a] || 0) + 1;            // twee keer dezelfde shader = twee keer nodig
			const k = a + '#' + keer[a];
			if (!paar.has(k)) { paar.set(k, D.paren.length); D.paren.push(a); }
			return paar.get(k);
		});
		if (D.standen[s].length < 15) throw new Error(`${s}: maar ${D.standen[s].length} shaders gevonden`);
	});
	writeFileSync(join(dir, 'index.shaders.js'), readFileSync('web/shaders.js', 'utf8') + '\nwindow.pkShaderData = ' + JSON.stringify(D) + ';\n');
	console.log('SHADERS ' + standen.map((s) => `${s} ${D.standen[s].length}`).join(', ') + `, ${D.regels.length} regels`);
} catch (e) {
	console.error('SHADERS FOUT ' + e.message);
	process.exitCode = 1;
} finally {
	server.close();
	server.closeAllConnections();
}
