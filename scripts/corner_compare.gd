extends Control
# Tijdrit "Analyse": waar verlies of win je tijd op de rit van de spookauto? Vergelijkt
# twee ritten (zie ghost.gd) stukje voor stukje: elk stuk begint kort voor een bocht en loopt
# tot kort voor de volgende, want met wie de bocht goed uitkomt gaat het rechte stuk erna mee.
# compare() rekent; dit scherm tekent de route met per stuk een kleur en de bochtnummers.

const Ghost = preload("res://scripts/ghost.gd")
const FASTER := Color("7be07b")
const SLOWER := Color("ef5a4f")
const EVEN := Color("9aa3ab")
const NOISE := 0.03          # kleiner verschil (s) telt als gelijk
const MIN_TURN := 0.35       # rad: flauwere knikken zijn geen bocht
const BEFORE := 40.0         # m voor de bocht begint het stuk (remmen hoort erbij)

var route = null
var result := {}

# Bochten van een route: [begin, eind, draai in rad (links positief)]
static func corners(r) -> Array:
	var out: Array = []
	var cur: Array = []
	var s := 5.0
	while s < r.length - 5.0:
		var a: Vector3 = r.dir_at(maxf(1.5, s - 5.0))
		var b: Vector3 = r.dir_at(minf(r.length - 1.5, s + 5.0))
		var turn: float = a.signed_angle_to(b, Vector3.UP)
		if absf(turn) > 0.05:
			if not cur.is_empty() and s - float(cur[1]) <= 15.0 and signf(cur[2]) == signf(turn):
				cur[1] = s
				cur[2] += turn * 0.5
			else:
				if not cur.is_empty():
					out.append(cur)
				cur = [s, s, turn * 0.5]
		s += 5.0
	if not cur.is_empty():
		out.append(cur)
	return out.filter(func(c): return absf(c[2]) > MIN_TURN)

# Afgelegde weg langs de route per stap van een rit. Loopt nooit terug: wie van de weg valt en
# wordt teruggezet, verliest die tijd op die plek.
static func progress(r, rec: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if rec.is_empty():
		return out
	var s: float = r.closest_s(rec[0][0])
	if r.closed and s > r.length * 0.5:
		s -= r.length
	var i: int = r._index(fposmod(s, r.length))
	var top := s
	for q in rec:
		var n: Array = r.nearest(q[0], i)
		i = int(n[1])
		var d: float = float(n[2]) - fposmod(s, r.length)
		if r.closed:
			d = wrapf(d, -r.length * 0.5, r.length * 0.5)
		s += d
		top = maxf(top, s)
		out.append(top)
	return out

static func time_at(p: PackedFloat32Array, s: float) -> float:
	var i: int = p.bsearch(s)
	if i <= 0:
		return 0.0
	if i >= p.size():
		return float(p.size() - 1) / Ghost.RATE
	var d: float = p[i] - p[i - 1]
	return (float(i - 1) + (0.0 if d <= 0.0 else (s - p[i - 1]) / d)) / Ghost.RATE

# [laagste snelheid in de bocht, snelheid kort erna] in km/u
static func _speeds(rec: Array, p: PackedFloat32Array, from: float, to: float) -> Array:
	var low := INF
	var out := 0.0
	for i in range(maxi(1, p.bsearch(from - 15.0)), mini(rec.size() - 1, p.bsearch(to + 40.0))):
		var v: float = (rec[i + 1][0] as Vector3).distance_to(rec[i - 1][0]) * Ghost.RATE * 0.5 * 3.6
		if v > 330.0:
			continue          # teruggezet na een val: geen echte snelheid
		if p[i] <= to + 15.0:
			low = minf(low, v)
		if p[i] >= to:
			out = maxf(out, v)
	return [low if low < INF else 0.0, out]

# {rows: [{nr, from, to, corner, dt, me: [laag, uit], other: [laag, uit]}], total}; nr 0 = de
# start. dt > 0: jij was daar langzamer. {} als de ritten niet te vergelijken zijn.
static func compare(r, laps: int, mine: Array, other: Array) -> Dictionary:
	if mine.size() < 20 or other.size() < 20:
		return {}
	mine = Ghost.smooth(mine)
	other = Ghost.smooth(other)
	var pm := progress(r, mine)
	var po := progress(r, other)
	var end: float = minf(pm[pm.size() - 1], po[po.size() - 1])
	if end < r.length * float(laps) * 0.9:
		return {}
	var cs := corners(r)
	if cs.is_empty():
		return {}
	var rows: Array = [{"nr": 0, "corner": [], "dt": 0.0, "from": 0.0}]
	for k in cs.size():
		var gap: float = float(cs[k][0]) - (float(cs[k - 1][1]) if k > 0 else 0.0)
		var from: float = float(cs[k][0]) - minf(BEFORE, gap * 0.5)
		rows[k]["to"] = from
		rows.append({"nr": k + 1, "corner": cs[k], "dt": 0.0, "from": from, "me": [0.0, 0.0], "other": [0.0, 0.0]})
	rows[cs.size()]["to"] = r.length
	var total := 0.0
	for l in maxi(1, laps):
		var off: float = r.length * float(l)
		for row in rows:
			var a: float = minf(float(row["from"]) + off, end)
			var b: float = minf(float(row["to"]) + off, end)
			if l == laps - 1 and int(row["nr"]) == cs.size():
				b = end
			var dt: float = (time_at(pm, b) - time_at(pm, a)) - (time_at(po, b) - time_at(po, a))
			total += dt
			# meer rondes: tijden opgeteld, snelheden van de ronde met het grootste verschil
			if int(row["nr"]) > 0 and (l == 0 or absf(dt) > absf(float(row["_most"]))):
				row["_most"] = dt
				row["me"] = _speeds(mine, pm, float(row["corner"][0]) + off, float(row["corner"][1]) + off)
				row["other"] = _speeds(other, po, float(row["corner"][0]) + off, float(row["corner"][1]) + off)
			row["dt"] = float(row["dt"]) + dt
	return {"rows": rows, "total": total, "end": end, "pm": pm, "po": po, "vm": speeds(mine), "vo": speeds(other)}

# Snelheid (km/u) per stap van een rit
static func speeds(rec: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var last := 0.0
	for i in rec.size():
		var a: int = maxi(0, i - 1)
		var b: int = mini(rec.size() - 1, i + 1)
		var v: float = (rec[b][0] as Vector3).distance_to(rec[a][0]) * Ghost.RATE / float(maxi(1, b - a)) * 3.6
		if v <= 330.0:        # anders teruggezet na een val
			last = v
		out.append(last)
	return out

# Eén zin over de plek waar je het meeste verliest. [tekst, kleur]
static func tip(res: Dictionary, who: String) -> Array:
	var worst: Dictionary = {}
	for row in res["rows"]:
		if worst.is_empty() or float(row["dt"]) > float(worst["dt"]):
			worst = row
	if float(worst["dt"]) <= NOISE:
		return ["Je was overal even snel of sneller. Knap!", FASTER]
	if int(worst["nr"]) == 0:
		return ["Het meeste verlies je bij de start: meteen vol gas bij GO.", Color("f3df68")]
	var head := "Bocht %d kost je het meest. " % int(worst["nr"])
	var me: Array = worst["me"]
	var ot: Array = worst["other"]
	if who == "je record":
		if float(ot[0]) - float(me[0]) > 6.0:
			return [head + "Je zakt naar %d km/u, in je record maar naar %d." % [roundi(me[0]), roundi(ot[0])], Color("f3df68")]
		if float(ot[1]) - float(me[1]) > 6.0:
			return [head + "Je komt eruit met %d km/u, in je record met %d." % [roundi(me[1]), roundi(ot[1])], Color("f3df68")]
	if float(me[0]) < 15.0 and float(ot[0]) > 30.0:
		return [head + "Jij stond bijna stil, %s reed door met %d km/u." % [who, roundi(ot[0])], Color("f3df68")]
	if float(ot[0]) - float(me[0]) > 6.0:
		return [head + "Jij zakt naar %d km/u, %s maar naar %d: neem hem ruimer." % [roundi(me[0]), who, roundi(ot[0])], Color("f3df68")]
	if float(ot[1]) - float(me[1]) > 6.0:
		return [head + "Je komt eruit met %d km/u, %s met %d: ga eerder op het gas." % [roundi(me[1]), who, roundi(ot[1])], Color("f3df68")]
	return [head + "De snelheid is bijna gelijk: kijk naar je remmoment en je lijn.", Color("f3df68")]

static func dt_color(dt: float) -> Color:
	return EVEN if absf(dt) <= NOISE else (SLOWER if dt > 0.0 else FASTER)

static func dt_text(dt: float) -> String:
	if absf(dt) < 0.005:
		return "0.00"
	return "%s%.2f" % ["-" if dt < 0.0 else "+", absf(dt)]

# ---------------------------------------------------------------- tekenen

func setup(r, res: Dictionary, size_px: Vector2) -> void:
	route = r
	result = res
	custom_minimum_size = size_px
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if route == null or result.is_empty():
		return
	var box := Rect2(Vector2(route.points[0].x, route.points[0].z), Vector2.ZERO)
	for p in route.points:
		box = box.expand(Vector2(p.x, p.z))
	var pad := 24.0
	var k: float = minf((size.x - pad * 2.0) / maxf(1.0, box.size.x), (size.y - pad * 2.0) / maxf(1.0, box.size.y))
	var mid: Vector2 = box.get_center()
	var at := func(s: float) -> Vector2:
		var p: Vector3 = route.pos_at(s)
		return (Vector2(p.x, p.z) - mid) * k + size * 0.5
	for row in result["rows"]:
		var line := PackedVector2Array()
		var s: float = row["from"]
		while s < float(row["to"]):
			line.append(at.call(s))
			s += 8.0
		line.append(at.call(minf(float(row["to"]), route.length - 0.01)))
		if line.size() > 1:
			draw_polyline(line, dt_color(row["dt"]), 6.0, true)
	draw_circle(at.call(0.0), 6.0, Color.WHITE)
	var font: Font = get_theme_default_font()
	for row in result["rows"]:
		if int(row["nr"]) == 0:
			continue
		var c: Array = row["corner"]
		var m: float = (float(c[0]) + float(c[1])) * 0.5
		var q: Vector2 = at.call(m)
		draw_circle(q, 11.0, Color("14181d"))
		draw_arc(q, 11.0, 0.0, TAU, 24, dt_color(row["dt"]), 2.0, true)
		var t := str(int(row["nr"]))
		var w: float = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, q + Vector2(-w * 0.5, 5.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
