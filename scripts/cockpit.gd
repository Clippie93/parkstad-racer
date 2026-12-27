extends Node3D
# Binnenkant van de auto, voor het camerastandpunt "Binnenin" (proefversie 27-12, alleen het
# model "hatch": John en de Special). Stuur dat meedraait, een werkende snelheidsmeter in het
# dashboard, stijlen langs de voorruit, dakrand, en een stukje motorkap in lakkleur.
#
# Alles is getekend op ware grootte rond het oog van de bestuurder en daarna vanuit het oog
# SCALE keer vergroot: dat ziet er precies hetzelfde uit, maar zo ligt niets dichterbij dan de
# near-afstand van de camera (0,5 m; kleiner geeft geknipper op telefoons).
const Kit = preload("res://scripts/build_kit.gd")
const Merge = preload("res://scripts/static_merge.gd")
const Xmas = preload("res://scripts/xmas.gd")
const CarLook = preload("res://scripts/car_look.gd")

const SCALE := 1.25
# Per model: oog, dashboard en kleuren. Een nieuw model = een regel erbij.
const STYLES := {
	"hatch": {"eye": Vector3(-0.32, 1.22, 0.32), "dash_y": 0.90, "dash_z": -0.34, "glass_z": -0.52,
		"roof_y": 1.48, "roof_z": -0.16, "hw": 0.98, "roof_hw": 0.78,
		"hood": [Vector2(-0.80, 0.89), Vector2(-1.74, 0.80), Vector2(-1.92, 0.70)],
		"dash": Color("2b2f35"), "trim": Color("3a3f46"), "wheel_r": 0.2},
}
const STEER_ANGLE := 1.25      # rad stuuruitslag bij vol sturen
const GAUGE_R := 0.092
const START_ANGLE := deg_to_rad(225.0)   # 0 km/u linksonder, met de klok mee naar rechtsonder
const SWEEP := deg_to_rad(270.0)

var car: Node3D
var _wheel: Node3D
var _needle: Node3D
var _digits: Label3D
var _head: Node3D
var _top := 180.0
var _shown := 0.0
var _last := -1
var _nod := Vector2.ZERO
var _nod_v := Vector2.ZERO
var _steer_old := 0.0
var _speed_old := 0.0

static func has(style: String) -> bool:
	return STYLES.has(style)

static func eye(style: String) -> Vector3:
	return STYLES[style]["eye"]

func setup(c: Node3D) -> void:
	car = c
	var st: Dictionary = STYLES[c.car_style]
	var e: Vector3 = st["eye"]
	var cabin := Node3D.new()
	cabin.scale = Vector3.ONE * SCALE
	cabin.position = e * (1.0 - SCALE)
	add_child(cabin)
	var shell := Node3D.new()
	cabin.add_child(shell)
	_shell(shell, st)
	_hood(st)
	_gauge(cabin, shell, st)
	_steering(cabin, st)
	if Xmas.active():
		_santa(cabin, st)
	Merge.merge(shell)
	for g in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _shell(p: Node3D, st: Dictionary) -> void:
	var dash: Color = st["dash"]
	var trim: Color = st["trim"]
	var y: float = st["dash_y"]
	var z: float = st["dash_z"]
	var gz: float = st["glass_z"]
	var hw: float = st["hw"]
	var ry: float = st["roof_y"]
	var rz: float = st["roof_z"]
	var rhw: float = st["roof_hw"]
	var ex: float = (st["eye"] as Vector3).x
	# bovenkant van het dashboard tot onder de voorruit, met een rand en de voorkant eronder
	Kit.box(p, "Dash top", Vector3(0, y - 0.03, (z - 0.8) * 0.5), Vector3(hw * 2.0 + 0.5, 0.06, z + 0.8), dash)
	Kit.box(p, "Dash front", Vector3(0, y - 0.25, z - 0.03), Vector3(hw * 2.0 + 0.5, 0.4, 0.06), trim)
	Kit.box(p, "Dash strip", Vector3(0.45, y - 0.13, z + 0.004), Vector3(0.62, 0.025, 0.012), car.body_color)
	# middenconsole: twee ventilatieroosters en een radio
	for x in [0.10, 0.27]:
		Kit.box(p, "Vent", Vector3(x, y - 0.075, z + 0.004), Vector3(0.14, 0.055, 0.012), Color("14161a"))
		for k in 3:
			Kit.box(p, "Vent slat", Vector3(x, y - 0.092 + k * 0.017, z + 0.012), Vector3(0.13, 0.004, 0.008), Color("5b626b"))
	Kit.box(p, "Radio", Vector3(0.185, y - 0.2, z + 0.006), Vector3(0.24, 0.075, 0.014), Color("101418"))
	Kit.box(p, "Radio display", Vector3(0.185, y - 0.19, z + 0.015), Vector3(0.13, 0.03, 0.004), Color.WHITE, false, Kit.mat(Color("f2a33c"), 0.8))
	# kap boven de meter
	Kit.box(p, "Hood gauge", Vector3(ex, y + 0.105, z - 0.03), Vector3(0.25, 0.02, 0.15), dash)
	Kit.box(p, "Gauge pod", Vector3(ex, y + 0.04, z - 0.06), Vector3(0.23, 0.14, 0.13), dash)
	# stijlen langs de voorruit en de dakrand
	for s in [-1.0, 1.0]:
		var a := Vector3(s * (hw + 0.02), y - 0.06, gz)
		var b := Vector3(s * (rhw + 0.03), ry + 0.02, rz)
		Kit.beam(p, "A pillar", a, b, 0.038, trim)
		# portier: vensterbank en de raamlijst erboven
		Kit.beam(p, "Door top", Vector3(s * (hw + 0.08), y - 0.02, gz), Vector3(s * (hw + 0.08), y - 0.02, 0.6), 0.09, dash)
		Kit.beam(p, "Roof rail", b, Vector3(s * (rhw + 0.03), ry + 0.02, 0.6), 0.06, trim)
	Kit.box(p, "Roof edge", Vector3(0, ry + 0.13, rz - 0.01), Vector3(rhw * 2.0 + 0.3, 0.25, 0.05), trim)
	# zonneklep boven de bestuurder
	Kit.box(p, "Visor", Vector3(ex, ry + 0.045, rz + 0.02), Vector3(0.36, 0.08, 0.012), Color("4a5058"))

func _hood(st: Dictionary) -> void:
	var pts: Array = st["hood"]
	var h := Node3D.new()
	add_child(h)
	var lak := CarLook.paint(car.body_color)
	var stripe := CarLook.paint(car.stripe_color)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := Vector3(0, b.y - a.y, b.x - a.x)
		var basis_h := Basis.looking_at(d.normalized(), Vector3.UP)
		var mid := Vector3(0, (a.y + b.y) * 0.5, (a.x + b.x) * 0.5)
		var part := Kit.box(h, "Hood", mid, Vector3(1.8, 0.02, d.length()), Color.WHITE, false, lak)
		part.basis = basis_h
		for x in [-0.2, 0.2]:
			var s := Kit.box(h, "Hood stripe", mid + Vector3(x, 0.0, 0.0) + basis_h.y * 0.012, Vector3(0.16, 0.01, d.length()), Color.WHITE, false, stripe)
			s.basis = basis_h
	Merge.merge(h)

# Ronde meter tussen het stuur door: schaal zoals de meter op het scherm (speed_gauge.gd).
func _gauge(cabin: Node3D, shell: Node3D, st: Dictionary) -> void:
	_top = maxf(180.0, ceilf((car.max_forward_speed * (1.0 + car.slipstream_top_bonus) * 3.6 + 4.0) / 20.0) * 20.0)
	var e: Vector3 = st["eye"]
	var pos := Vector3(e.x, float(st["dash_y"]), float(st["dash_z"]) + 0.03)
	var face := Basis.looking_at((pos - e).normalized(), Vector3.UP)      # +Z wijst naar het oog
	for host in [shell, cabin]:
		var g := Node3D.new()
		g.transform = Transform3D(face, pos)
		host.add_child(g)
		if host == shell:
			Kit.cyl(g, "Ring", Vector3(0, 0, -0.012), GAUGE_R + 0.007, GAUGE_R + 0.007, 0.02, Color("9aa1a7"), 32, "z")
			Kit.cyl(g, "Face", Vector3(0, 0, -0.008), GAUGE_R, GAUGE_R, 0.02, Color("14181e"), 32, "z")
			for v in range(0, int(_top) + 1, 10):
				var a := START_ANGLE - SWEEP * float(v) / _top
				var major: bool = v % 20 == 0
				var len: float = 0.014 if major else 0.008
				var dir := Vector3(cos(a), sin(a), 0)
				var warn: bool = v >= _top * 0.78
				var tick := Kit.box(g, "Tick", dir * (GAUGE_R - 0.005 - len * 0.5) + Vector3(0, 0, 0.003), Vector3(len, 0.0032 if major else 0.0018, 0.002),
					Color.WHITE, false, Kit.mat(Color("efbd53") if warn else Color("f1eee2"), 0.8))
				tick.rotation.z = a
			continue
		for v in range(0, int(_top) + 1, 40):
			var a := START_ANGLE - SWEEP * float(v) / _top
			Kit.label(g, str(v), Vector3(cos(a), sin(a), 0) * (GAUGE_R - 0.031) + Vector3(0, 0, 0.004), 0.00029, Color("f1eee2"))
		_digits = Kit.label(g, "0", Vector3(0, -0.05, 0.005), 0.00046, Color("f3eee1"))
		_needle = Node3D.new()
		_needle.position.z = 0.007
		g.add_child(_needle)
		Kit.box(_needle, "Needle", Vector3(0.028, 0, 0), Vector3(0.08, 0.0045, 0.002), Color.WHITE, false, Kit.mat(Color("f44e42"), 0.8))
		Kit.cyl(g, "Needle cap", Vector3(0, 0, 0.008), 0.009, 0.009, 0.004, Color("f0e4cb"), 16, "z")

func _steering(cabin: Node3D, st: Dictionary) -> void:
	var e: Vector3 = st["eye"]
	var r: float = st["wheel_r"]
	var hub := Node3D.new()
	hub.position = Vector3(e.x, float(st["dash_y"]) - 0.045, float(st["dash_z"]) + 0.18)
	hub.rotation.x = deg_to_rad(-22.0)
	cabin.add_child(hub)
	_wheel = Node3D.new()
	hub.add_child(_wheel)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.013
	tm.outer_radius = r + 0.013
	tm.rings = 40
	tm.ring_segments = 10
	ring.mesh = tm
	ring.rotation.x = PI * 0.5
	ring.material_override = Kit.mat(Color("17191c"))
	_wheel.add_child(ring)
	for a in [0.0, PI, -PI * 0.5]:
		var spoke := Kit.box(_wheel, "Spoke", Vector3(cos(a), sin(a), 0) * r * 0.55 + Vector3(0, 0, -0.01), Vector3(r * 0.95, 0.03, 0.012), Color("7d848b"))
		spoke.rotation.z = a
	Kit.cyl(_wheel, "Hub", Vector3.ZERO, 0.036, 0.036, 0.03, Color("22262b"), 20, "z")
	Kit.cyl(_wheel, "Badge", Vector3(0, 0, 0.012), 0.018, 0.018, 0.012, car.body_color, 16, "z")
	# geel merkje bovenaan: zo zie je hoever je stuurt
	Kit.box(_wheel, "Top mark", Vector3(0, r, 0), Vector3(0.02, 0.0275, 0.0275), Color("f2c230"))

# Kerstmannetje op het dashboard, met een wiebelend hoofd.
func _santa(cabin: Node3D, st: Dictionary) -> void:
	var s := Node3D.new()
	s.position = Vector3(0.24, float(st["dash_y"]), float(st["dash_z"]) - 0.06)
	s.rotation.y = -0.45
	s.scale = Vector3.ONE * 1.3
	cabin.add_child(s)
	var red := Color("c4242b")
	var white := Color("f4f1ea")
	Kit.cyl(s, "Body", Vector3(0, 0.026, 0), 0.03, 0.017, 0.052, red, 16)
	Kit.cyl(s, "Belt", Vector3(0, 0.018, 0), 0.0285, 0.027, 0.008, Color("1a1a1a"), 16)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.052, 0)
	s.add_child(_head)
	_ball(_head, Vector3(0, 0.02, 0), 0.021, Color("eebc98"))
	_ball(_head, Vector3(0, 0.011, 0.008), 0.018, white)
	_ball(_head, Vector3(0, 0.022, 0.021), 0.0045, Color("e08a78"))
	for x in [-0.008, 0.008]:
		_ball(_head, Vector3(x, 0.028, 0.0185), 0.0028, Color("1a1a1a"))
	Kit.cyl(_head, "Hat rim", Vector3(0, 0.035, 0), 0.0205, 0.0205, 0.008, white, 16)
	Kit.cyl(_head, "Hat", Vector3(0, 0.055, 0), 0.018, 0.002, 0.034, red, 16)
	_ball(_head, Vector3(0, 0.074, 0), 0.007, white)

func _ball(p: Node3D, pos: Vector3, r: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 7
	mi.mesh = m
	mi.position = pos
	mi.material_override = Kit.mat(c)
	p.add_child(mi)

func _process(delta: float) -> void:
	if car == null or not visible:
		return
	_wheel.rotation.z = -car.steer_state * STEER_ANGLE
	var kmh: float = absf(car.drive_speed) * 3.6
	_shown = move_toward(_shown, kmh, 260.0 * delta)
	_needle.rotation.z = START_ANGLE - SWEEP * clampf(_shown / _top, 0.0, 1.0)
	var n: int = roundi(_shown)
	if n != _last:
		_last = n
		_digits.text = str(n)
	if _head != null:
		# veer: het hoofd zwaait mee met sturen, gas geven en remmen
		var dt: float = minf(delta, 0.033)
		var push := Vector2(car.drive_speed - _speed_old, (car.steer_state - _steer_old) * 6.0)
		_speed_old = car.drive_speed
		_steer_old = car.steer_state
		_nod_v += Vector2(clampf(push.x, -2.0, 2.0), clampf(push.y, -2.0, 2.0)) * 1.6 - _nod * 160.0 * dt - _nod_v * 3.0 * dt
		_nod = (_nod + _nod_v * dt).clamp(Vector2(-0.45, -0.45), Vector2(0.45, 0.45))
		_head.rotation = Vector3(_nod.x, 0, _nod.y)
