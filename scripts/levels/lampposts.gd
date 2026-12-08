extends Node3D
const Sfx = preload("res://scripts/sfx.gd")
# Alle lantaarnpalen van een level. Nederlandse lantaarnpaal: slanke lichtgrijze mast van
# 8 m met een zwarte voet en twee naden, bovenop een platte, donkergrijze armatuur die iets
# schuin naar de weg wijst.
#
# Rij je er hard tegenaan, dan knakt de mast boven de voet af en valt hij om in jouw
# rijrichting (zoals echte lantaarnpalen langs de weg, die juist zo gemaakt zijn). Je verliest
# een flink stuk snelheid, maar je staat niet stil (zie car.gd). Bij samen racen valt hij bij
# iedereen om.
#
# Getekend als één groep per onderdeel (MultiMesh): ~200 palen kosten zo een paar
# tekenopdrachten, en een paal laten omvallen is alleen zijn plek in de groep aanpassen.
const Kit = preload("res://scripts/build_kit.gd")
const POLE := Color("b7bbb8")
const BREAK_Y := 0.9            # hier knakt de mast (bovenkant van de voet)
const FALL_TIME := 0.75         # s tot hij plat ligt
const FALL_ANGLE := 84.0        # graden

var lamps: Array = []           # [{"xf": Transform3D (voet, -Z naar de weg), "body": StaticBody3D, "down": bool, "t": float, "axis": Vector3}]
var _mm := {}                   # onderdeel -> MultiMesh
var _falling: Array = []        # indexen die nog aan het vallen zijn
var race = null                 # gezet door race.gd (samen racen: doorgeven aan de anderen)
# Licht (daguitdaging): 0 uit, 1 de lampen branden (avond), 2 branden en een lichtvlek op de
# weg eronder (nacht). Geen echte lampen (200 lichten is te zwaar voor een telefoon): de vlek
# is een plat vlak dat licht optelt bij wat eronder ligt.
var glow := 0

# Onderdelen in de ruimte van de paal (oorsprong = voet op de grond, -Z wijst naar de weg).
# [naam, mesh, aantal per paal, functie(k) -> Transform3D, valt mee]
func _parts() -> Array:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(10.0))
	return [
		["pole", _cyl(0.1, 0.065, 8.0), POLE, [Transform3D(Basis(), Vector3(0, 4.0, 0))], true],
		["foot", _cyl(0.12, 0.12, 0.9), Color("26282a"), [Transform3D(Basis(), Vector3(0, 0.45, 0))], false],
		["joint", _cyl(0.095, 0.095, 0.08), Color("9ea29f"), [Transform3D(Basis(), Vector3(0, 3.2, 0)), Transform3D(Basis(), Vector3(0, 5.6, 0))], true],
		["head", _box(Vector3(0.34, 0.11, 0.85)), Color("4a4f52"), [Transform3D(tilt, Vector3(0, 8.05, -0.32))], true],
		["lens", _box(Vector3(0.26, 0.02, 0.6)), Color("e8e2ba"), [Transform3D(tilt, Vector3(0, 7.99, -0.36))], true],
	] + ([["pool", _pool_mesh(), Color.WHITE, [Transform3D(Basis(), Vector3(0, 0.06, -2.6))], false]] if glow >= 2 else [])

func _pool_mesh() -> Mesh:
	var m := PlaneMesh.new()
	m.size = Vector2(11, 11)
	return m

# Zachte ronde lichtvlek: warm geel in het midden, naar de rand niets.
func _pool_mat() -> Material:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.78, 0.45, 1.0))
	g.set_color(1, Color(0, 0, 0, 1.0))
	g.add_point(0.45, Color(0.45, 0.33, 0.18, 1.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = t
	m.albedo_color = Color(0.8, 0.8, 0.8)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 1
	return m

func _cyl(rb: float, rt: float, h: float) -> Mesh:
	var m := CylinderMesh.new()
	m.bottom_radius = rb
	m.top_radius = rt
	m.height = h
	m.radial_segments = 8
	m.rings = 1
	return m

func _box(size: Vector3) -> Mesh:
	var m := BoxMesh.new()
	m.size = size
	return m

# Een paal op p (voet), armatuur richting to_road. Alleen tijdens het bouwen van het level.
func add(p: Vector3, to_road: Vector3) -> void:
	var d: Vector3 = Vector3(to_road.x, 0, to_road.z).normalized()
	var xf := Transform3D(Basis.looking_at(d, Vector3.UP), p)
	var body := StaticBody3D.new()
	body.name = "Lamppost"
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.1
	shape.height = 8.0
	cs.shape = shape
	body.add_child(cs)
	body.position = p + Vector3(0, 4.0, 0)
	body.set_meta("lamp_i", lamps.size())
	body.set_meta("lamps", self)
	add_child(body)
	lamps.append({"xf": xf, "body": body, "down": false, "t": 0.0, "axis": Vector3.RIGHT})

# Na het bouwen: de groepen maken, per CHUNK palen langs de route (zo worden palen ver
# weg niet getekend).
const CHUNK := 16
const FAR := 700.0
func finish() -> void:
	for part in _parts():
		var per: Array = part[3]
		var mms: Array = []
		var c := 0
		while c * CHUNK < lamps.size():
			var n: int = mini(CHUNK, lamps.size() - c * CHUNK)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[1]
			mm.instance_count = n * per.size()
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Lampposts %s %d" % [part[0], c]
			mmi.multimesh = mm
			mmi.material_override = Kit.mat(part[2])
			if String(part[0]) == "lens" and glow > 0:
				mmi.material_override = Kit.mat(Color("fff0c0"), 3.0)
			elif String(part[0]) == "pool":
				mmi.material_override = _pool_mat()
			mmi.visibility_range_end = FAR
			if String(part[0]) != "pole":
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
			mms.append(mm)
			c += 1
		_mm[part[0]] = [mms, per, part[4]]
	for i in lamps.size():
		_place(i)

func _place(i: int) -> void:
	var L: Dictionary = lamps[i]
	var base: Transform3D = L["xf"]
	var fallen := base
	if L["down"]:
		# om de knik boven de voet draaien (versnellend, zoals iets dat omvalt)
		var f: float = clampf(float(L["t"]) / FALL_TIME, 0.0, 1.0)
		var a: float = f * f * deg_to_rad(FALL_ANGLE)
		var hinge: Vector3 = base.origin + Vector3(0, BREAK_Y, 0)
		var rot := Transform3D(Basis(L["axis"], a), Vector3.ZERO)
		fallen = Transform3D(Basis(), hinge) * rot * Transform3D(Basis(), -hinge) * base
	for key in _mm:
		var entry: Array = _mm[key]
		var mm: MultiMesh = entry[0][i / CHUNK]
		var per: Array = entry[1]
		var xf: Transform3D = fallen if entry[2] else base
		if key == "pool" and L["down"]:
			xf = Transform3D(Basis().scaled(Vector3.ZERO), base.origin)   # paal om: geen licht meer
		var j: int = i % CHUNK
		for k in per.size():
			mm.set_instance_transform(j * per.size() + k, xf * (per[k] as Transform3D))

# Een auto reed paal i omver (dir = rijrichting). Geeft false als hij al lag.
func knock(i: int, dir: Vector3) -> bool:
	if i < 0 or i >= lamps.size() or lamps[i]["down"]:
		return false
	var L: Dictionary = lamps[i]
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.1:
		d = -(L["xf"] as Transform3D).basis.z
	d = d.normalized()
	L["down"] = true
	Sfx.note("lantaarnpaal")
	L["t"] = 0.0
	L["axis"] = Vector3.UP.cross(d).normalized()
	_solid(i, false)
	_falling.append(i)
	set_process(true)
	return true

# Botsvorm van paal i aan of uit (uit zodra hij ligt; tijdens een botsing mag dat pas na
# de natuurkundestap, vandaar set_deferred).
func _solid(i: int, on: bool) -> void:
	var body: StaticBody3D = lamps[i]["body"]
	if is_instance_valid(body):
		for cs in body.get_children():
			if cs is CollisionShape3D:
				cs.set_deferred("disabled", not on)

# Tijdrit opnieuw: alle palen weer overeind.
func reset() -> void:
	_falling.clear()
	set_process(false)
	for i in lamps.size():
		if lamps[i]["down"]:
			lamps[i]["down"] = false
			lamps[i]["t"] = 0.0
			_solid(i, true)
			_place(i)

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	var still: Array = []
	for i in _falling:
		lamps[i]["t"] = float(lamps[i]["t"]) + delta
		_place(i)
		if float(lamps[i]["t"]) < FALL_TIME:
			still.append(i)
	_falling = still
	if _falling.is_empty():
		set_process(false)
