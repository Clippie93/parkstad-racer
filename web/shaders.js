/* Shaders tegelijk vertalen (24-12). Godot laat de browser elke shader apart vertalen en wacht er
   telkens op: op een iPhone samen tot 15 s. Hier gaan ze, zodra het menu er is, allemaal alvast naar
   de browser, die er meerdere tegelijk doet zonder dat het menu hapert. Vraagt Godot daarna precies
   dezelfde shader, dan krijgt hij die klaargezette. Past er een niet (andere tekst), dan gaat het
   zoals altijd. De lijst (window.pkShaderData, onderaan dit bestand in de webversie) maakt
   tools/bake_shaders.mjs bij het publiceren. */
(function () {
	if (typeof WebGL2RenderingContext === 'undefined') return;
	var P = WebGL2RenderingContext.prototype;
	var o = {};
	['shaderSource', 'compileShader', 'getShaderParameter', 'attachShader', 'linkProgram', 'getProgramParameter', 'deleteProgram', 'bindAttribLocation', 'transformFeedbackVaryings'].forEach(function (k) { o[k] = P[k]; });
	var LINK = 0x8B82, COMPILE = 0x8B81, KLAAR = 0x91B1;
	var TEGELIJK = 6;
	/* op het laadscherm meer tegelijk, maar niet alles: dat kost een telefoon te veel geheugen */
	var HAAST = Math.max(TEGELIJK, Math.min(12, 2 * (navigator.hardwareConcurrency || 4)));
	var gl = null, vals = null, level = '', alles = false, timer = 0;
	var entries = {};      /* nummer in de lijst -> {v, f, p, af, weg} */
	var T = new Map(), paar = new Map();   /* tekst -> hoe vaak nog nodig; vertex + fragment -> entries */
	var wacht = [], bezig = [];
	/* let: 'e' = browser kan niet tegelijk vertalen, 't...' = teksten passen niet (met de eerste regel die afwijkt) */
	var stand = { gebruikt: 0, mis: 0, let: '' };
	var gestopt = false;
	var MAX_MIS = 4;

	/* grenzen die per apparaat verschillen (aantal lampen e.d.): overnemen uit een
	   echte shader. MAX_VIEWS niet: die staat er twee keer in, met een andere waarde. */
	var MAX = /^(#define MAX_(?!VIEWS)\w+) (.*)$/gm;
	function leer(t) {
		vals = {};
		t.replace(MAX, function (_, k, v) { vals[k] = v; });
	}
	function tekst(D, i) {
		/* teksten: [eerste regel, aantal, eerste regel, aantal, ...] uit de gezamenlijke lijst regels */
		var a = D.teksten[i], uit = [];
		for (var j = 0; j < a.length; j += 2) uit.push(D.regels.slice(a[j], a[j] + a[j + 1]).join('\n'));
		return uit.join('\n').replace(MAX, function (a, k) { return k in vals ? k + ' ' + vals[k] : a; });
	}
	function vul() {
		var D = window.pkShaderData;
		if (gestopt || !D || !gl || !vals || !level || !D.standen[level]) return;
		if (!gl.getExtension('KHR_parallel_shader_compile')) { gestopt = true; stand.let = 'e'; return; }
		var t = {};
		D.standen[level].forEach(function (n) {
			if (entries[n]) return;
			var a = D.paren[n];
			var e = entries[n] = { v: t[a[0]] || (t[a[0]] = tekst(D, a[0])), f: t[a[1]] || (t[a[1]] = tekst(D, a[1])), p: null, af: false, weg: false };
			T.set(e.v, (T.get(e.v) || 0) + 1); T.set(e.f, (T.get(e.f) || 0) + 1);
			var k = e.v + e.f;
			if (paar.has(k)) paar.get(k).push(e); else paar.set(k, [e]);
			wacht.push(e);
		});
		level = '';
		pomp();
	}
	/* gebruikt of niet meer nodig: teksten loslaten (samen tientallen MB) */
	function laatlos(e) {
		if (e.v === null) return;
		[e.v, e.f].forEach(function (t) { var n = T.get(t) - 1; if (n > 0) T.set(t, n); else T.delete(t); });
		var k = e.v + e.f, l = (paar.get(k) || []).filter(function (x) { return x !== e; });
		if (l.length) paar.set(k, l); else paar.delete(k);
		e.v = e.f = null;
	}
	/* de lijst past niet bij dit toestel: niets meer klaarzetten en alles opruimen */
	function stop(t) {
		gestopt = true;
		var best = 0, regel = '';
		T.forEach(function (_, x) {
			var i = 0, n = Math.min(x.length, t.length);
			while (i < n && x.charCodeAt(i) === t.charCodeAt(i)) i++;
			if (i > best) { best = i; regel = t.slice(t.lastIndexOf('\n', i - 1) + 1).split('\n')[0]; }
		});
		stand.let = 't' + regel.replace(/[^\w.#()]+/g, '_').slice(0, 24);
		wacht = [];
		Object.keys(entries).forEach(function (n) {
			var e = entries[n];
			if (e.weg) return;
			e.weg = true;
			if (e.s) e.s.forEach(function (s) { gl.deleteShader(s); });
			if (e.p) o.deleteProgram.call(gl, e.p);
			e.p = e.s = null;
			laatlos(e);
		});
		bezig = bezig.filter(function (e) { return e.p; });
	}
	function stuur(e) {
		var p = gl.createProgram();
		e.s = [[gl.VERTEX_SHADER, e.v], [gl.FRAGMENT_SHADER, e.f]].map(function (x) {
			var s = gl.createShader(x[0]);
			o.shaderSource.call(gl, s, x[1]);
			o.compileShader.call(gl, s);
			o.attachShader.call(gl, p, s);
			return s;
		});
		o.linkProgram.call(gl, p);
		e.p = p;
		bezig.push(e);
	}
	function pomp() {
		timer = 0;
		if (gl.isContextLost()) { wacht = []; bezig = []; return; }
		bezig = bezig.filter(function (e) {
			if (!e.weg && !o.getProgramParameter.call(gl, e.p, KLAAR)) return true;
			e.af = true;
			if (e.s) e.s.forEach(function (s) { gl.deleteShader(s); });
			e.s = null;
			return false;
		});
		while (wacht.length && bezig.length < (alles ? HAAST : TEGELIJK)) {
			var e = wacht.shift();
			if (!e.p && !e.weg) stuur(e);
		}
		if (bezig.length || wacht.length) timer = setTimeout(pomp, alles ? 8 : 40);
	}

	P.shaderSource = function (s, t) {
		if (t.length > 50000 && t.indexOf('#define MAX_LIGHT_DATA_STRUCTS') > 0) {
			gl = this;
			if (!vals) { leer(t); setTimeout(vul, 0); }
		}
		s.__t = t;
		s.__uitgesteld = T.has(t);
		if (!s.__uitgesteld) o.shaderSource.call(this, s, t);
	};
	P.compileShader = function (s) { if (!s.__uitgesteld) o.compileShader.call(this, s); };
	P.getShaderParameter = function (s, w) { return s && s.__uitgesteld && w === COMPILE ? true : o.getShaderParameter.call(this, s, w); };
	function echt(g, s) {
		if (!s.__uitgesteld) return;
		s.__uitgesteld = false;
		o.shaderSource.call(g, s, s.__t);
		o.compileShader.call(g, s);
	}
	P.attachShader = function (p, s) { (p.__s = p.__s || []).push(s); o.attachShader.call(this, p, s); };
	P.bindAttribLocation = function (p) { p.__eigen = true; o.bindAttribLocation.apply(this, arguments); };
	P.transformFeedbackVaryings = function (p) { p.__eigen = true; o.transformFeedbackVaryings.apply(this, arguments); };
	P.linkProgram = function (p) {
		var g = this, s = p.__s || [];
		p.__pk = null;
		if (s.length === 2 && !p.__eigen && (s[0].__uitgesteld || s[1].__uitgesteld)) {
			var l = paar.get(s[0].__t + s[1].__t) || paar.get(s[1].__t + s[0].__t) || [];
			var e = l.filter(function (x) { return !x.weg; })[0];
			if (e) {
				if (!e.p) stuur(e);
				e.weg = true;
				laatlos(e);
				p.__pk = e.p;
				stand.gebruikt++;
				if (!timer) timer = setTimeout(pomp, 40);
				return;
			}
		}
		var groot = s.filter(function (x) { return x.__t && x.__t.length > 50000 && x.__t.indexOf('#define DISABLE_LIGHTMAP') > 0; })[0];
		if (groot) {
			stand.mis++;
			if (!gestopt && !stand.gebruikt && T.size && stand.mis >= MAX_MIS) stop(groot.__t);
		}
		s.forEach(function (x) { echt(g, x); x.__t = null; });
		p.__s = null;
		o.linkProgram.call(this, p);
	};
	P.getProgramParameter = function (p, w) {
		if (!p || !p.__pk) return o.getProgramParameter.call(this, p, w);
		var r = o.getProgramParameter.call(this, p.__pk, w), g = this;
		if (w === LINK && !r) {   /* klaarzetten mislukt: alsnog op de gewone manier */
			p.__pk = null;
			(p.__s || []).forEach(function (x) { echt(g, x); });
			o.linkProgram.call(this, p);
			r = o.getProgramParameter.call(this, p, w);
		}
		if (w === LINK && p.__s) { p.__s.forEach(function (x) { x.__t = null; }); p.__s = null; }
		return r;
	};
	P.deleteProgram = function (p) { if (p && p.__pk) { o.deleteProgram.call(this, p.__pk); p.__pk = null; } o.deleteProgram.call(this, p); };
	var use = P.useProgram;   /* heel vaak per beeldje, dus zo kort mogelijk */
	P.useProgram = function (p) { use.call(this, p !== null && p.__pk || p); };
	['getProgramInfoLog', 'getUniformLocation', 'getActiveUniform', 'getActiveUniforms', 'getUniformIndices', 'getUniformBlockIndex', 'getActiveUniformBlockName', 'getActiveUniformBlockParameter', 'uniformBlockBinding', 'getAttribLocation', 'getActiveAttrib', 'getFragDataLocation', 'getUniform', 'validateProgram'].forEach(function (k) {
		var f = P[k];
		P[k] = function (p) {
			if (p && p.__pk) { arguments[0] = p.__pk; }
			return f.apply(this, arguments);
		};
	});

	window.pkShaders = {
		/* beeldstand bekend (low, fast of high): begin met klaarzetten */
		start: function (l) { level = l; vul(); },
		/* de speler drukt op start: alles meteen naar de browser */
		nu: function () { alles = true; if (gl && wacht.length) { clearTimeout(timer); pomp(); } },
		/* hoeveel er nog niet klaar zijn */
		over: function () { return wacht.length + bezig.length; },
		stand: stand
	};
})();
