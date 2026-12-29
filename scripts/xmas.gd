extends RefCounted
# Kerst (jouw idee, 9-12: feestdagthema's). Van 6 december (na Sinterklaas) tot en met
# 6 januari (Driekoningen) gaat het spel vanzelf in kerstsfeer:
# - lichtsnoeren boven de straat in de bebouwde kom
# - kerstbomen met ballen en een ster bij elke checkpoint, een grote boom bij de finish
# - een kerstmuts op het dak van elke racer (zie car.gd)
# - sneeuw en "Fijne feestdagen" in het menu, en kerstmuziek (zie game.gd)
# Geen echte lampen: de bomen worden door StaticMerge samengevoegd, en alle lampjes, ballen,
# sterren en draadjes van een level zitten samen in drie MultiMeshes (drie tekenopdrachten).
# Eerst was elk lampje een eigen mesh: 10-14% meer tekenopdrachten in Heerlen.
const Kit = preload("res://scripts/build_kit.gd")
const CarMerge = preload("res://scripts/car_merge.gd")

const BULB_COLORS := [Color("ff3b30"), Color("ffd23f"), Color("3fa9ff"), Color("ffffff"), Color("3fdc6a")]
const GARLAND_EVERY := 90.0     # m tussen de lichtsnoeren boven de straat
const POLE_W := 0.14             # dikte van de palen van de lichtsnoeren
const GARLAND_Y := 7.4          # hoogte van de ophangpunten (vrachtwagens passen eronder)
const GARLAND_SAG := 0.9        # zoveel hangt het snoer in het midden door
const BULB_STEP := 1.25         # m tussen de lampjes

static func active() -> bool:
	var o := OS.get_environment("PARKSTAD_HOLIDAY")   # alleen voor tests: "kerst" of "geen"
	if o != "":
		return o in ["kerst", "kerstavond", "oudnieuw"]
	var d: Dictionary = Time.get_date_dict_from_system()
	return (int(d["month"]) == 12 and int(d["day"]) >= 6) or (int(d["month"]) == 1 and int(d["day"]) <= 6)

# Kerstavond en beide kerstdagen: de arrenslee vliegt over (santa_sleigh.gd). Test met
# PARKSTAD_HOLIDAY=kerstavond.
static func eve(date := "") -> bool:
	var o := OS.get_environment("PARKSTAD_HOLIDAY")
	if o != "":
		return o == "kerstavond"
	var d := _day(date)
	return int(d["month"]) == 12 and int(d["day"]) in [24, 25, 26]

# Dag waarnaar gekeken wordt: die van de daguitdaging ("2026-12-24", zo zie je in de testmodus
# al wat er die dag te zien is), anders vandaag.
static func _day(date: String) -> Dictionary:
	if date.length() == 10:
		return {"month": int(date.substr(5, 2)), "day": int(date.substr(8, 2))}
	return Time.get_date_dict_from_system()

# Oud en nieuw (31 december en 1 januari): vuurwerk tijdens het rijden (fireworks.gd) en
# een andere groet in het menu. Test met PARKSTAD_HOLIDAY=oudnieuw.
static func newyear(date := "") -> bool:
	var o := OS.get_environment("PARKSTAD_HOLIDAY")
	if o != "":
		return o == "oudnieuw"
	var d := _day(date)
	return (int(d["month"]) == 12 and int(d["day"]) == 31) or (int(d["month"]) == 1 and int(d["day"]) == 1)

static func greeting() -> String:
	if newyear():
		var d: Dictionary = Time.get_date_dict_from_system()
		if OS.get_environment("PARKSTAD_HOLIDAY") == "" and int(d["month"]) == 12:
			return "Fijne jaarwisseling!"
		return "Gelukkig nieuwjaar!"
	var t: Dictionary = Time.get_date_dict_from_system()
	if int(t["month"]) == 12:
		if int(t["day"]) == 24:
			return "Fijne kerstavond!"
		if int(t["day"]) in [25, 26]:
			return "Vrolijk kerstfeest!"
	return "Fijne feestdagen!"

# Versiering in het level (na de checkpoints, vóór het samenvoegen en de botsvormen van
# de bomen). cp_s: afstanden van de checkpointpoorten langs de route.
static func decorate(level: Node3D, cp_s: Array) -> void:
	var route = level.route
	var root := Node3D.new()
	root.name = "Kerst"
	level.add_child(root)
	var acc := {"bulbs": [], "wires": [], "stars": []}
	var hw: float = float(level.road_hw)
	var dual: bool = bool(level.get("dual"))
	var side_off: float = hw + (2.6 if dual else 3.4)   # op het trottoir (band 0,4 + fietspad 2 + half trottoir)
	# bomen bij de checkpoints (beide kanten, net na de poort) en een grote bij de finish
	for i in range(cp_s.size()):
		var s: float = fposmod(float(cp_s[i]) + 6.0, route.length)
		var last: bool = i == cp_s.size() - 1
		for side in [-1.0, 1.0]:
			if dual and side < 0.0:
				continue      # Buitenring: links ligt de middenberm met de vangrail
			var p: Vector3 = _free_spot(level, s, side, side_off)
			if p != Vector3.INF:
				tree(root, p, 1.3, i * 2 + int(side > 0.0), acc)
		if last:
			# de grote boom vóór de finishpoort, zodat je hem ziet aankomen
			var big: Vector3 = _free_spot(level, fposmod(s - 40.0, route.length), 1.0, side_off + 4.0)
			if big != Vector3.INF:
				tree(root, big, 2.1, 99, acc)
	# lichtsnoeren boven de straat in de bebouwde kom (en altijd boven elke poort)
	var spots: Array = []
	var s2 := 20.0
	while s2 < route.length - 20.0:
		if level.is_town(s2):
			spots.append(s2)
			s2 += GARLAND_EVERY
		else:
			s2 += 10.0
	for s in cp_s:
		spots.append(fposmod(float(s) - 3.0, route.length))
	var half: float = hw + (0.5 if dual else 2.4)       # over rijbaan en fietspaden
	for k in range(spots.size()):
		garland(acc, route.pos_at(float(spots[k])), route.right_at(float(spots[k])), half, k)
	_flush(root, acc)

# Plek naast de weg voor een boom, niet in een bezienswaardigheid of tegen een lantaarnpaal
# (dan een paar meter verder proberen).
static func _free_spot(level: Node3D, s: float, side: float, off: float) -> Vector3:
	var route = level.route
	for shift in [0.0, 5.0, -5.0, 10.0]:
		var ss: float = fposmod(s + shift, route.length)
		var p: Vector3 = route.pos_at(ss) + route.right_at(ss) * side * off
		if level.near_lamp(p, 2.2) or _hard(level, p, 1.5):
			continue
		return p
	return Vector3.INF

static func _hard(level: Node3D, p: Vector3, margin: float) -> bool:
	for r in level.hard_exclusions:
		if (r as Rect2).grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false

# Kerstboom: drie lagen groen, een gouden ster en gekleurde ballen. scale 1 = 4,5 m hoog.
# Bij de poorten 1,3 (bijna 6 m), bij de finish 2,1 (ruim 9 m).
static func tree(parent: Node3D, p: Vector3, scale: float, seed_i: int, acc: Dictionary) -> void:
	var g := Node3D.new()
	g.name = "Kerstboom"
	g.position = p
	parent.add_child(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + seed_i
	Kit.cyl(g, "Xmas tree trunk", Vector3(0, 0.45 * scale, 0), 0.22 * scale, 0.18 * scale, 0.9 * scale, Color("5a4232"), 8)
	var green := Color("1f5e34")
	var layers := [[0.8, 1.55, 1.9], [1.8, 1.2, 1.6], [2.7, 0.85, 1.4]]   # [onderkant, straal, hoogte]
	for l in layers:
		Kit.cyl(g, "Xmas tree", Vector3(0, (float(l[0]) + float(l[2]) * 0.5) * scale, 0), float(l[1]) * scale, 0.05, float(l[2]) * scale, green, 10)
	# ster bovenop: twee gekruiste platte vierkanten (ruit), gloeiend goud
	var star_y: float = 4.25 * scale
	for yaw in [0.0, 45.0]:
		var b := Basis.from_euler(Vector3(0, deg_to_rad(yaw), deg_to_rad(45.0))).scaled(Vector3(0.42, 0.42, 0.08) * scale)
		acc["stars"].append(Transform3D(b, p + Vector3(0, star_y, 0)))
	# ballen op de buitenkant van de lagen
	for l in layers:
		var n: int = 7
		for k in range(n):
			var a: float = TAU * (float(k) + rng.randf_range(0.0, 0.6)) / float(n)
			var t: float = rng.randf_range(0.15, 0.55)            # hoe hoog op de laag
			var r: float = float(l[1]) * (1.0 - t) * 0.98
			var y: float = float(l[0]) + float(l[2]) * t
			var c: Color = BULB_COLORS[rng.randi_range(0, BULB_COLORS.size() - 1)]
			acc["bulbs"].append([p + Vector3(cos(a) * r, y, sin(a) * r) * scale, 0.13 * scale, c])

# Lichtsnoer dwars over de straat: een donker draadje dat in het midden doorhangt, met
# gekleurde lampjes. at = midden van de weg, right = richting naar rechts.
static func garland(acc: Dictionary, at: Vector3, right: Vector3, half: float, seed_i: int) -> void:
	var n: int = int(ceil(half * 2.0 / BULB_STEP))
	var prev := Vector3.INF
	for k in range(n + 1):
		var t: float = float(k) / float(n)
		var x: float = lerpf(-half, half, t)
		var y: float = GARLAND_Y - GARLAND_SAG * (1.0 - pow(2.0 * t - 1.0, 2.0))
		var p: Vector3 = at + right * x + Vector3(0, y, 0)
		if prev != Vector3.INF:
			acc["wires"].append([prev, p])
		prev = p
		if k > 0 and k < n:
			acc["bulbs"].append([p + Vector3(0, -0.14, 0), 0.11, BULB_COLORS[(k + seed_i) % BULB_COLORS.size()]])
	# aan elke kant een dunne paal waar het snoer aan hangt (anders zweeft het)
	for x in [-half, half]:
		var foot: Vector3 = at + right * x
		acc["wires"].append([foot, foot + Vector3(0, GARLAND_Y + 0.35, 0), POLE_W])

# Alle lampjes en ballen (bol met eigen kleur), sterren (goud) en draadjes (donker) als
# MultiMeshes, per vak van CELL m: wat buiten beeld of verder dan FAR m weg is, wordt niet
# getekend. Onbelicht: lampjes geven zelf licht, ook 's avonds en 's nachts.
const CELL := 250.0
const FAR := 450.0
static func _flush(root: Node3D, acc: Dictionary) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 5
	sphere.rings = 2
	var cube := BoxMesh.new()
	var cells := {}     # vak -> {"bulbs": [], "stars": [], "wires": []}
	for b in acc["bulbs"]:
		_cell(cells, b[0])["bulbs"].append(b)
	for t in acc["stars"]:
		_cell(cells, (t as Transform3D).origin)["stars"].append(t)
	for w in acc["wires"]:
		_cell(cells, (w[0] + w[1]) * 0.5)["wires"].append(w)
	for key in cells:
		var c: Dictionary = cells[key]
		var bulbs: Array = c["bulbs"]
		if not bulbs.is_empty():
			var mm := _multi(root, "Xmas bulbs", sphere, bulbs.size(), true)
			for i in range(bulbs.size()):
				var r: float = float(bulbs[i][1])
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(r, r, r)), bulbs[i][0]))
				mm.set_instance_color(i, bulbs[i][2])
		var stars: Array = c["stars"]
		if not stars.is_empty():
			var ms := _multi(root, "Xmas stars", cube, stars.size(), false, Color("ffd23f"))
			for i in range(stars.size()):
				ms.set_instance_transform(i, stars[i])
		var wires: Array = c["wires"]
		if not wires.is_empty():
			var mw := _multi(root, "Xmas wires", cube, wires.size(), false, Color("2a2a2a"))
			for i in range(wires.size()):
				var a: Vector3 = wires[i][0]
				var b: Vector3 = wires[i][1]
				var w: float = float(wires[i][2]) if (wires[i] as Array).size() > 2 else 0.04
				var z: Vector3 = (b - a).normalized()
				var side: Vector3 = Vector3.RIGHT if absf(z.y) > 0.99 else Vector3.UP
				var x: Vector3 = z.cross(side).normalized()
				var y: Vector3 = x.cross(z)
				mw.set_instance_transform(i, Transform3D(Basis(x * w, y * w, z * a.distance_to(b)), (a + b) * 0.5))

static func _cell(cells: Dictionary, p: Vector3) -> Dictionary:
	var k := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	if not cells.has(k):
		cells[k] = {"bulbs": [], "stars": [], "wires": []}
	return cells[k]

static var _mats := {}
static func _multi(root: Node3D, n: String, mesh: Mesh, count: int, colors: bool, color := Color.WHITE) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count
	var key := "%s|%s" % [colors, color.to_html()]
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		# ook zonder kleuren per lampje: zelfde shader als de lampjes (geen kleuren = wit)
		mat.vertex_color_use_as_albedo = true
		_mats[key] = mat
	var mi := MultiMeshInstance3D.new()
	mi.name = n
	mi.multimesh = mm
	mi.material_override = _mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = FAR
	root.add_child(mi)
	return mm

# Kerstmuts op het dak. roof = midden van het dak (lokaal), auto kijkt naar -Z.
static func hat(car: Node3D, roof: Vector3) -> void:
	var h := Node3D.new()
	h.name = "Kerstmuts"
	h.position = roof
	car.add_child(h)
	var red := Color("d62828")
	Kit.cyl(h, "Hat rim", Vector3(0, 0.09, 0), 0.4, 0.4, 0.18, Color("f4f4f4"), 12)
	# punt naar achteren, zoals hij in de wind wappert. Het kantelpunt ligt laag: zo komt de
	# voorkant van de muts niet boven de witte rand uit (de achterkant zakt in het dak)
	var cone := Node3D.new()
	cone.position = Vector3(0, 0.02, 0)
	cone.rotation_degrees.x = 24.0
	h.add_child(cone)
	Kit.cyl(cone, "Hat", Vector3(0, 0.36, 0), 0.36, 0.05, 0.72, red, 12)
	var ball := MeshInstance3D.new()
	ball.name = "Hat ball"
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	sm.radial_segments = 8
	sm.rings = 4
	ball.mesh = sm
	ball.material_override = Kit.mat(Color("f4f4f4"))
	ball.position = Vector3(0, 0.74, 0)
	cone.add_child(ball)
	CarMerge.merge(h, h.get_children())
