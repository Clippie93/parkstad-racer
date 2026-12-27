extends Node3D
# Binnenkant van de auto, voor het camerastandpunt "Binnenin". Elk model heeft een eigen
# dashboard, stuur en meter: STYLES geeft de maten en kleuren, _console de losse onderdelen.
#
# Alles is getekend op ware grootte rond het oog van de bestuurder en daarna vanuit het oog
# SCALE keer vergroot: dat ziet er precies hetzelfde uit, maar zo ligt niets dichterbij dan de
# near-afstand van de camera (0,5 m; kleiner geeft geknipper op telefoons).
const Kit = preload("res://scripts/build_kit.gd")
const Merge = preload("res://scripts/static_merge.gd")
const Xmas = preload("res://scripts/xmas.gd")
const CarLook = preload("res://scripts/car_look.gd")

const SCALE := 1.25
# Per model: oog, dashboard, voorruit, motorkap en kleuren. Verder, als het afwijkt:
#   hood_w (breedte motorkap), paint_dash (dashboard in lakkleur), pod (kap boven de meter),
#   dial ("dark", "cream", "digital"), wheel (zie _steering), santa_x.
const STYLES := {
	# John en de Special: gewone hatchback
	"hatch": {"eye": Vector3(-0.32, 1.22, 0.32), "dash_y": 0.90, "dash_z": -0.34, "glass_z": -0.52,
		"roof_y": 1.48, "roof_z": -0.16, "hw": 0.98, "roof_hw": 0.78,
		"hood": [Vector2(-0.80, 0.89), Vector2(-1.74, 0.80), Vector2(-1.92, 0.70)],
		"dash": Color("2b2f35"), "trim": Color("3a3f46"), "wheel": {"r": 0.2}},
	# Parkstad Estate: beige en hout, met een navigatiescherm
	"estate": {"eye": Vector3(-0.32, 1.16, 0.40), "dash_y": 0.84, "dash_z": -0.26, "glass_z": -0.46,
		"roof_y": 1.42, "roof_z": -0.06, "hw": 0.98, "roof_hw": 0.80,
		"hood": [Vector2(-0.72, 0.85), Vector2(-1.80, 0.74), Vector2(-1.98, 0.62)],
		"dash": Color("4a3f36"), "trim": Color("8f8068"), "santa_x": 0.42,
		"wheel": {"r": 0.205, "spokes": [0.0, PI], "spoke_h": 0.05, "rim": Color("33291f"), "spoke": Color("6f624f")}},
	# Kirchroa GT en Wilhelmina Super: laag, lange motorkap, stuur met platte onderkant
	"coupe": {"eye": Vector3(-0.32, 1.06, 0.48), "dash_y": 0.775, "dash_z": -0.17, "glass_z": -0.42,
		"roof_y": 1.29, "roof_z": -0.02, "hw": 0.96, "roof_hw": 0.76,
		"hood": [Vector2(-0.62, 0.83), Vector2(-1.72, 0.70), Vector2(-1.94, 0.58)],
		"dash": Color("1d1f24"), "trim": Color("2a2d33"), "santa_x": 0.42,
		"wheel": {"r": 0.185, "flat": 0.72, "tube": 0.016, "spoke": Color("3a3f46"), "paint_mark": true}},
	# Rolduc Classic: blikken dashboard in lakkleur, groot dun stuur, crème klok
	"retro": {"eye": Vector3(-0.28, 1.14, 0.34), "dash_y": 0.83, "dash_z": -0.30, "glass_z": -0.46,
		"roof_y": 1.39, "roof_z": -0.12, "hw": 0.88, "roof_hw": 0.72, "hood_w": 1.6,
		"hood": [Vector2(-0.72, 0.84), Vector2(-1.55, 0.76), Vector2(-1.73, 0.62)],
		"dash": Color("b5aa90"), "trim": Color("b5aa90"), "paint_dash": true, "pod": false, "dial": "cream",
		"wheel": {"r": 0.225, "tube": 0.008, "rim": Color("d9cfb4"), "spokes": [0.0, PI], "spoke_h": 0.014,
			"spoke": Color("c9ced2"), "drop": 0.075}},
	# Heuvelland Rally: kaal en zwart, rolkooi, schakelaars en een routeboek
	"sedan": {"eye": Vector3(-0.32, 1.19, 0.36), "dash_y": 0.87, "dash_z": -0.30, "glass_z": -0.48,
		"roof_y": 1.45, "roof_z": -0.12, "hw": 0.98, "roof_hw": 0.79,
		"hood": [Vector2(-0.76, 0.875), Vector2(-1.72, 0.78), Vector2(-1.93, 0.66)],
		"dash": Color("202226"), "trim": Color("34383e"), "santa_x": 0.10,
		"wheel": {"r": 0.19, "tube": 0.017, "spokes": [0.35, PI - 0.35, -PI * 0.5], "spoke": Color("c9a227")}},
	# Heuvelland Ranger: hoog en recht, luchthapper op de motorkap, handgreep
	"pickup": {"eye": Vector3(-0.34, 1.42, -0.02), "dash_y": 1.09, "dash_z": -0.70, "glass_z": -0.88,
		"roof_y": 1.70, "roof_z": -0.48, "hw": 1.0, "roof_hw": 0.88,
		"hood": [Vector2(-1.15, 1.06), Vector2(-1.85, 1.00), Vector2(-2.04, 0.86)],
		"dash": Color("3b3a34"), "trim": Color("57544a"),
		"wheel": {"r": 0.215, "tube": 0.017, "spokes": [0.0, PI, -PI * 0.5 - 0.35, -PI * 0.5 + 0.35]}},
	# Koempel Express: hoog achter een grote voorruit, groot plat stuur, bijna geen neus
	"van": {"eye": Vector3(-0.36, 1.62, -0.35), "dash_y": 1.25, "dash_z": -1.00, "glass_z": -1.20,
		"roof_y": 1.92, "roof_z": -0.80, "hw": 1.04, "roof_hw": 0.98, "hood": [], "pod_back": 0.045,
		"dash": Color("4b5057"), "trim": Color("6a7078"),
		"wheel": {"r": 0.24, "tube": 0.012, "tilt": 42.0, "drop": 0.03, "back": 0.25, "spokes": [0.0, PI, -PI * 0.5]}},
	# Buitenring R: in het midden, racestuur met handgrepen, digitaal scherm, wielkasten naast de neus
	"proto": {"eye": Vector3(0.0, 1.00, 0.42), "dash_y": 0.71, "dash_z": -0.24, "glass_z": -0.46,
		"roof_y": 1.225, "roof_z": -0.06, "hw": 0.72, "roof_hw": 0.52, "hood_w": 1.1,
		"hood": [Vector2(-0.70, 0.70), Vector2(-1.20, 0.64), Vector2(-2.13, 0.46)],
		"dash": Color("17191d"), "trim": Color("24272c"), "dial": "digital", "santa_x": 0.33,
		"wheel": {"shape": "race", "r": 0.17, "tube": 0.016, "drop": 0.13, "spokes": [0.0, PI], "spoke_h": 0.07, "spoke": Color("2c3036")}},
}
const STEER_ANGLE := 1.25      # rad stuuruitslag bij vol sturen
const GAUGE_R := 0.092
const START_ANGLE := deg_to_rad(225.0)   # 0 km/u linksonder, met de klok mee naar rechtsonder
const SWEEP := deg_to_rad(270.0)

var car: Node3D
var _wheel: Node3D
var _needle: Node3D
var _bar: Node3D            # digitaal scherm: balk die met de snelheid groeit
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
	var far: float = (st["eye"] as Vector3).z - 1.12
	var top_mat: Material = Kit.mat(car.body_color.darkened(0.35)) if st.get("paint_dash", false) else null
	Kit.box(p, "Dash top", Vector3(0, y - 0.03, (z + far) * 0.5), Vector3(hw * 2.0 + 0.5, 0.06, z - far), dash, false, top_mat)
	Kit.box(p, "Dash front", Vector3(0, y - 0.25, z - 0.03), Vector3(hw * 2.0 + 0.5, 0.4, 0.06), trim, false, top_mat)
	_console(p, st)
	if st.get("pod", true):
		var wide: float = 0.33 if st.get("dial", "dark") == "digital" else 0.25
		Kit.box(p, "Hood gauge", Vector3(ex, y + 0.105, z - 0.03), Vector3(wide, 0.02, 0.15), dash)
		Kit.box(p, "Gauge pod", Vector3(ex, y + 0.04, z - 0.06 - float(st.get("pod_back", 0.015))), Vector3(wide - 0.02, 0.14, 0.13), dash)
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

# Wat er verder op het dashboard zit, per model.
func _console(p: Node3D, st: Dictionary) -> void:
	var y: float = st["dash_y"]
	var z: float = st["dash_z"]
	var w: float = float(st["hw"]) * 2.0 + 0.5
	var dark := Color("14161a")
	var chrome := Color("c9ced2")
	match String(car.car_style):
		"estate":
			# houten lijst over de hele breedte, breed navigatiescherm met een kaartje
			Kit.box(p, "Wood", Vector3(0, y - 0.105, z + 0.004), Vector3(w, 0.05, 0.012), Color("7a4a26"))
			Kit.box(p, "Wood line", Vector3(0, y - 0.134, z + 0.006), Vector3(w, 0.006, 0.012), chrome)
			Kit.box(p, "Nav", Vector3(0.17, y + 0.02, z - 0.03), Vector3(0.27, 0.15, 0.03), dark)
			Kit.box(p, "Nav map", Vector3(0.17, y + 0.022, z - 0.013), Vector3(0.24, 0.12, 0.004), Color.WHITE, false, Kit.mat(Color("5d7a5a"), 0.3))
			Kit.box(p, "Nav road", Vector3(0.15, y + 0.022, z - 0.010), Vector3(0.022, 0.12, 0.003), Color.WHITE, false, Kit.mat(Color("f2a33c"), 0.6))
			Kit.box(p, "Nav road", Vector3(0.17, y + 0.045, z - 0.010), Vector3(0.24, 0.014, 0.003), Color.WHITE, false, Kit.mat(Color("c9ced2"), 0.3))
			Kit.box(p, "Nav pos", Vector3(0.15, y + 0.0, z - 0.007), Vector3(0.016, 0.016, 0.003), Color.WHITE, false, Kit.mat(Color("2f6fd0"), 0.8))
			_vents(p, [0.10, 0.27], y - 0.185, z, 0.045)
		"coupe":
			# drie kleine klokken naar de bestuurder toe, lijst in lakkleur, startknop
			for i in 3:
				_small_dial(p, Vector3(0.03 + i * 0.115, y + 0.035, z - 0.03), 0.045, dark, [2.4, 1.2, 0.5][i])
			Kit.box(p, "Dial bank", Vector3(0.145, y + 0.02, z - 0.075), Vector3(0.36, 0.12, 0.07), st["dash"])
			Kit.box(p, "Dash strip", Vector3(0, y - 0.02, z + 0.004), Vector3(w, 0.012, 0.012), car.body_color)
			_vents(p, [0.08, 0.24], y - 0.075, z, 0.04)
			Kit.cyl(p, "Start", Vector3(0.0, y - 0.15, z + 0.01), 0.02, 0.02, 0.02, Color("c4242b"), 20, "z")
		"retro":
			# chromen lijst, klokje in het midden, radio met twee knoppen, dashboardkastje
			Kit.box(p, "Chrome", Vector3(0, y - 0.012, z + 0.004), Vector3(w, 0.01, 0.012), chrome)
			Kit.box(p, "Chrome", Vector3(0, y - 0.17, z + 0.004), Vector3(w, 0.01, 0.012), chrome)
			_small_dial(p, Vector3(0.04, y - 0.085, z + 0.008), 0.05, Color("f3ecd8"), 1.1)
			Kit.box(p, "Radio", Vector3(0.235, y - 0.085, z + 0.006), Vector3(0.19, 0.05, 0.014), Color("f3ecd8"))
			Kit.box(p, "Radio scale", Vector3(0.235, y - 0.08, z + 0.015), Vector3(0.11, 0.02, 0.004), Color.WHITE, false, Kit.mat(Color("f2a33c"), 0.6))
			for x in [0.16, 0.31]:
				Kit.cyl(p, "Knob", Vector3(x, y - 0.085, z + 0.018), 0.013, 0.013, 0.02, chrome, 16, "z")
			Kit.box(p, "Glovebox", Vector3(0.55, y - 0.09, z + 0.004), Vector3(0.3, 0.11, 0.008), st["dash"])
			Kit.cyl(p, "Glovebox knob", Vector3(0.55, y - 0.06, z + 0.012), 0.009, 0.009, 0.014, chrome, 12, "z")
		"sedan":
			# rolkooi langs de stijlen, paneel met schakelaars, routeboek voor de bijrijder
			for s in [-1.0, 1.0]:
				Kit.beam(p, "Cage", Vector3(s * (float(st["hw"]) - 0.02), y - 0.06, float(st["glass_z"]) + 0.05),
					Vector3(s * (float(st["roof_hw"]) + 0.01), float(st["roof_y"]) + 0.02, float(st["roof_z"]) + 0.04), 0.024, Color("f2c230"))
			Kit.box(p, "Panel", Vector3(0.13, y - 0.1, z + 0.006), Vector3(0.3, 0.13, 0.014), Color("8b9197"))
			for i in 5:
				var on: bool = i != 3
				Kit.box(p, "Switch", Vector3(0.02 + i * 0.055, y - 0.125, z + 0.02), Vector3(0.012, 0.03, 0.02), dark)
				Kit.box(p, "Switch lamp", Vector3(0.02 + i * 0.055, y - 0.07, z + 0.015), Vector3(0.014, 0.014, 0.006), Color.WHITE, false,
					Kit.mat(Color("5fd068") if on else Color("f44e42"), 0.8))
			var book := Node3D.new()
			book.position = Vector3(0.42, y + 0.062, z - 0.03)
			book.rotation.x = -0.35
			p.add_child(book)
			Kit.box(book, "Road book", Vector3.ZERO, Vector3(0.2, 0.15, 0.012), Color("d8d4c8"))
			for k in 4:
				Kit.box(book, "Road book line", Vector3(0, 0.048 - k * 0.032, 0.007), Vector3(0.15, 0.007, 0.004), Color("2f3a44"))
		"pickup":
			# recht dashboard met grote roosters, handgreep, radio met antennebol
			_vents(p, [0.04, 0.24], y - 0.075, z, 0.085)
			Kit.box(p, "Radio", Vector3(0.14, y - 0.18, z + 0.006), Vector3(0.3, 0.08, 0.014), dark)
			Kit.box(p, "Radio display", Vector3(0.14, y - 0.17, z + 0.015), Vector3(0.16, 0.03, 0.004), Color.WHITE, false, Kit.mat(Color("5fd068"), 0.6))
			Kit.beam(p, "Grab", Vector3(0.45, y - 0.06, z + 0.045), Vector3(0.75, y - 0.06, z + 0.045), 0.026, dark)
			for x in [0.46, 0.74]:
				Kit.box(p, "Grab foot", Vector3(x, y - 0.06, z + 0.02), Vector3(0.03, 0.03, 0.05), dark)
			# kompas op het dashboard
			Kit.cyl(p, "Compass foot", Vector3(0.05, y + 0.01, z - 0.08), 0.02, 0.014, 0.02, dark, 16)
			_ball(p, Vector3(0.05, y + 0.045, z - 0.08), 0.032, Color("20262c"))
			Kit.box(p, "Compass band", Vector3(0.05, y + 0.045, z - 0.051), Vector3(0.036, 0.012, 0.008), Color.WHITE, false, Kit.mat(Color("f1eee2"), 0.6))
		"van":
			# open vak met een pakbon en een koffiebeker, bakkie (27 MC) in het midden
			Kit.box(p, "Shelf", Vector3(0.45, y - 0.1, z + 0.004), Vector3(0.5, 0.1, 0.012), dark)
			Kit.box(p, "Paper", Vector3(0.44, y + 0.006, z - 0.1), Vector3(0.17, 0.004, 0.12), Color("f4f1ea")).rotation.y = 0.2
			Kit.box(p, "Paper head", Vector3(0.435, y + 0.009, z - 0.13), Vector3(0.12, 0.003, 0.02), car.body_color).rotation.y = 0.2
			Kit.cyl(p, "Cup", Vector3(0.0, y + 0.045, z - 0.07), 0.024, 0.032, 0.09, Color("f4f1ea"), 18)
			Kit.cyl(p, "Cup band", Vector3(0.0, y + 0.045, z - 0.07), 0.0285, 0.0315, 0.035, Color("8a5a33"), 18)
			Kit.cyl(p, "Cup lid", Vector3(0.0, y + 0.094, z - 0.07), 0.034, 0.032, 0.01, dark, 18)
			Kit.box(p, "Radio", Vector3(0.12, y - 0.1, z + 0.02), Vector3(0.22, 0.07, 0.04), dark)
			Kit.box(p, "Radio display", Vector3(0.08, y - 0.095, z + 0.042), Vector3(0.07, 0.03, 0.004), Color.WHITE, false, Kit.mat(Color("f44e42"), 0.7))
			Kit.cyl(p, "Knob", Vector3(0.19, y - 0.1, z + 0.045), 0.014, 0.014, 0.016, chrome, 16, "z")
		"proto":
			# smal en kaal: knoppen in kleur naast het scherm
			for s in [-1.0, 1.0]:
				for i in 3:
					Kit.cyl(p, "Button", Vector3(s * (0.24 + i * 0.05), y - 0.05, z + 0.008), 0.014, 0.014, 0.016,
						[Color("c4242b"), Color("f2c230"), Color("2f6fd0")][i], 16, "z")
			Kit.box(p, "Dash strip", Vector3(0, y - 0.012, z + 0.004), Vector3(w, 0.01, 0.012), car.stripe_color)
		_:
			# middenconsole: twee ventilatieroosters en een radio
			Kit.box(p, "Dash strip", Vector3(0.45, y - 0.13, z + 0.004), Vector3(0.62, 0.025, 0.012), car.body_color)
			for x in [0.10, 0.27]:
				Kit.box(p, "Vent", Vector3(x, y - 0.075, z + 0.004), Vector3(0.14, 0.055, 0.012), Color("14161a"))
				for k in 3:
					Kit.box(p, "Vent slat", Vector3(x, y - 0.092 + k * 0.017, z + 0.012), Vector3(0.13, 0.004, 0.008), Color("5b626b"))
			Kit.box(p, "Radio", Vector3(0.185, y - 0.2, z + 0.006), Vector3(0.24, 0.075, 0.014), Color("101418"))
			Kit.box(p, "Radio display", Vector3(0.185, y - 0.19, z + 0.015), Vector3(0.13, 0.03, 0.004), Color.WHITE, false, Kit.mat(Color("f2a33c"), 0.8))

func _vents(p: Node3D, xs: Array, y: float, z: float, h: float) -> void:
	for x in xs:
		Kit.box(p, "Vent", Vector3(x, y, z + 0.004), Vector3(0.14, h, 0.012), Color("14161a"))
		for k in 3:
			Kit.box(p, "Vent slat", Vector3(x, y + (k - 1) * h * 0.31, z + 0.012), Vector3(0.13, 0.004, 0.008), Color("5b626b"))

# Klein klokje met een vaste wijzer (temperatuur, olie, tijd).
func _small_dial(p: Node3D, pos: Vector3, r: float, face: Color, angle: float) -> void:
	var ink := Color("2a2a2a") if face.get_luminance() > 0.5 else Color("f1eee2")
	Kit.cyl(p, "Small ring", pos, r + 0.005, r + 0.005, 0.02, Color("9aa1a7"), 24, "z")
	Kit.cyl(p, "Small face", pos + Vector3(0, 0, 0.003), r, r, 0.02, face, 24, "z")
	for i in 9:
		var a := START_ANGLE - SWEEP * i / 8.0
		var t := Kit.box(p, "Small tick", pos + Vector3(cos(a), sin(a), 0) * r * 0.82 + Vector3(0, 0, 0.0135), Vector3(r * 0.2, 0.0025, 0.002), Color.WHITE, false, Kit.mat(ink, 0.5))
		t.rotation.z = a
	var n := Kit.box(p, "Small needle", pos + Vector3(cos(angle), sin(angle), 0) * r * 0.3 + Vector3(0, 0, 0.0145), Vector3(r * 0.75, 0.004, 0.002), Color.WHITE, false, Kit.mat(Color("f44e42"), 0.8))
	n.rotation.z = angle

func _hood(st: Dictionary) -> void:
	var pts: Array = st["hood"]
	if pts.is_empty():
		return
	var hood_w: float = st.get("hood_w", 1.8)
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
		var part := Kit.box(h, "Hood", mid, Vector3(hood_w, 0.02, d.length()), Color.WHITE, false, lak)
		part.basis = basis_h
		for x in [-0.2, 0.2]:
			var s := Kit.box(h, "Hood stripe", mid + Vector3(x, 0.0, 0.0) + basis_h.y * 0.012, Vector3(0.16, 0.01, d.length()), Color.WHITE, false, stripe)
			s.basis = basis_h
	if car.car_style == "pickup":
		# luchthapper
		Kit.box(h, "Scoop", Vector3(0, 1.06, -1.5), Vector3(0.62, 0.08, 0.5), Color.WHITE, false, lak)
		for x in [-0.2, 0.2]:
			Kit.box(h, "Scoop stripe", Vector3(x, 1.102, -1.5), Vector3(0.16, 0.01, 0.502), Color.WHITE, false, stripe)
	elif car.car_style == "proto":
		# wielkasten naast de lage neus
		for x in [-0.76, 0.76]:
			Kit.cyl(h, "Fender", Vector3(x, 0.36, -1.35), 0.44, 0.44, 0.4, Color.WHITE, 28, "x").material_override = lak
			Kit.cyl(h, "Fender stripe", Vector3(x, 0.36, -1.35), 0.446, 0.446, 0.08, Color.WHITE, 28, "x").material_override = stripe
	Merge.merge(h)

# Ronde meter tussen het stuur door: schaal zoals de meter op het scherm (speed_gauge.gd).
func _gauge(cabin: Node3D, shell: Node3D, st: Dictionary) -> void:
	_top = maxf(180.0, ceilf((car.max_forward_speed * (1.0 + car.slipstream_top_bonus) * 3.6 + 4.0) / 20.0) * 20.0)
	var e: Vector3 = st["eye"]
	var pos := Vector3(e.x, float(st["dash_y"]), float(st["dash_z"]) + 0.03)
	var face := Basis.looking_at((pos - e).normalized(), Vector3.UP)      # +Z wijst naar het oog
	if st.get("dial", "dark") == "digital":
		_screen(cabin, shell, Transform3D(face, pos))
		return
	var cream: bool = st.get("dial", "dark") == "cream"
	var ink := Color("2a2622") if cream else Color("f1eee2")
	for host in [shell, cabin]:
		var g := Node3D.new()
		g.transform = Transform3D(face, pos)
		host.add_child(g)
		if host == shell:
			Kit.cyl(g, "Ring", Vector3(0, 0, -0.012), GAUGE_R + 0.007, GAUGE_R + 0.007, 0.02, Color("9aa1a7"), 32, "z")
			Kit.cyl(g, "Face", Vector3(0, 0, -0.008), GAUGE_R, GAUGE_R, 0.02, Color("14181e"), 32, "z", false, Kit.mat(Color("d9d0b8"), 0.3) if cream else null)
			for v in range(0, int(_top) + 1, 10):
				var a := START_ANGLE - SWEEP * float(v) / _top
				var major: bool = v % 20 == 0
				var len: float = 0.014 if major else 0.008
				var dir := Vector3(cos(a), sin(a), 0)
				var warn: bool = v >= _top * 0.78
				var tick := Kit.box(g, "Tick", dir * (GAUGE_R - 0.005 - len * 0.5) + Vector3(0, 0, 0.003), Vector3(len, 0.0032 if major else 0.0018, 0.002),
					Color.WHITE, false, Kit.mat((Color("c4242b") if cream else Color("efbd53")) if warn else ink, 0.35 if cream else 0.8))
				tick.rotation.z = a
			continue
		for v in range(0, int(_top) + 1, 40):
			var a := START_ANGLE - SWEEP * float(v) / _top
			Kit.label(g, str(v), Vector3(cos(a), sin(a), 0) * (GAUGE_R - 0.031) + Vector3(0, 0, 0.004), 0.00029, ink)
		_digits = Kit.label(g, "0", Vector3(0, -0.05, 0.005), 0.00046, ink if cream else Color("f3eee1"))
		_needle = Node3D.new()
		_needle.position.z = 0.007
		g.add_child(_needle)
		Kit.box(_needle, "Needle", Vector3(0.028, 0, 0), Vector3(0.08, 0.0045, 0.002), Color.WHITE, false, Kit.mat(Color("f44e42"), 0.8))
		Kit.cyl(g, "Needle cap", Vector3(0, 0, 0.008), 0.009, 0.009, 0.004, Color("f0e4cb"), 16, "z")

# Digitaal scherm: grote cijfers en een balk die met de snelheid meegroeit.
func _screen(cabin: Node3D, shell: Node3D, at: Transform3D) -> void:
	var g := Node3D.new()
	g.transform = at
	shell.add_child(g)
	Kit.box(g, "Screen frame", Vector3(0, 0.005, -0.012), Vector3(0.3, 0.165, 0.02), Color("2c3036"))
	Kit.box(g, "Screen", Vector3(0, 0.005, -0.008), Vector3(0.28, 0.147, 0.02), Color("07090c"))
	Kit.box(g, "Bar back", Vector3(0, 0.055, 0.003), Vector3(0.25, 0.022, 0.002), Color("22272e"))
	for i in range(1, 12):
		Kit.box(g, "Bar gap", Vector3(-0.125 + i * 0.25 / 12.0, 0.055, 0.009), Vector3(0.003, 0.024, 0.002), Color("07090c"))
	var d := Node3D.new()
	d.transform = at
	cabin.add_child(d)
	_bar = Node3D.new()
	_bar.position = Vector3(-0.125, 0.055, 0.005)
	d.add_child(_bar)
	Kit.box(_bar, "Bar", Vector3(0.125, 0, 0), Vector3(0.25, 0.022, 0.002), Color.WHITE, false, Kit.mat(Color("5fd068"), 0.8))
	_digits = Kit.label(d, "0", Vector3(0, -0.008, 0.005), 0.0011, Color("f3eee1"))
	Kit.label(d, "km/u", Vector3(0.105, -0.045, 0.005), 0.00029, Color("9aa1a7"))

# Stuur. wheel: r (straal), tube (dikte), rim en spoke (kleuren), spokes (hoeken), spoke_h,
# tilt (graden achterover), drop en back (plek ten opzichte van de meter), flat (platte onderkant
# vanaf dit deel van de straal), shape "race" (handgrepen, bovenkant open).
func _steering(cabin: Node3D, st: Dictionary) -> void:
	var e: Vector3 = st["eye"]
	var w: Dictionary = st["wheel"]
	var r: float = w["r"]
	var tube: float = w.get("tube", 0.013)
	var rim: Color = w.get("rim", Color("17191c"))
	var hub := Node3D.new()
	hub.position = Vector3(e.x, float(st["dash_y"]) - float(w.get("drop", 0.045)), float(st["dash_z"]) + float(w.get("back", 0.18)))
	hub.rotation.x = deg_to_rad(-float(w.get("tilt", 22.0)))
	cabin.add_child(hub)
	_wheel = Node3D.new()
	hub.add_child(_wheel)
	var race: bool = w.get("shape", "") == "race"
	var c_top: float = r * 0.52
	if race:
		# twee handgrepen, onderaan verbonden
		var c: float = r * 0.52
		var pts: Array[Vector3] = [Vector3(-r * 0.72, c, 0), Vector3(-r * 0.98, c * 0.72, 0), Vector3(-r * 1.04, 0, 0), Vector3(-r * 0.92, -c * 0.8, 0),
			Vector3(-r * 0.66, -c, 0), Vector3(r * 0.66, -c, 0), Vector3(r * 0.92, -c * 0.8, 0), Vector3(r * 1.04, 0, 0), Vector3(r * 0.98, c * 0.72, 0), Vector3(r * 0.72, c, 0)]
		_tube(_wheel, pts, tube, false, rim)
	else:
		var low: float = -r * float(w.get("flat", 1.0))
		var pts: Array[Vector3] = []
		for i in 48:
			var a := TAU * i / 48.0
			pts.append(Vector3(cos(a) * r, maxf(sin(a) * r, low), 0))
		_tube(_wheel, pts, tube, true, rim)
	var spoke_h: float = w.get("spoke_h", 0.03)
	for a in w.get("spokes", [0.0, PI, -PI * 0.5]):
		var reach: float = r * (float(w.get("flat", 1.0)) if sin(a) < -0.9 else 1.0)
		var spoke := Kit.box(_wheel, "Spoke", Vector3(cos(a), sin(a), 0) * reach * 0.55 + Vector3(0, 0, -0.01), Vector3(reach * 0.95, spoke_h, 0.012), w.get("spoke", Color("7d848b")))
		spoke.rotation.z = a
	if race:
		Kit.box(_wheel, "Hub", Vector3(0, 0, 0), Vector3(r * 0.9, r * 0.6, 0.03), Color("22262b"))
		for i in 4:
			Kit.cyl(_wheel, "Wheel button", Vector3([-0.055, -0.055, 0.055, 0.055][i], [0.028, -0.024, 0.028, -0.024][i], 0.018), 0.01, 0.01, 0.01,
				[Color("5fd068"), Color("f2c230"), Color("c4242b"), Color("2f6fd0")][i], 14, "z")
		for x in [-1.0, 1.0]:
			Kit.box(_wheel, "Top mark", Vector3(x * r * 0.72, c_top, 0), Vector3(0.014, tube * 2.2, tube * 2.2), Color("f2c230"))
	else:
		Kit.cyl(_wheel, "Hub", Vector3.ZERO, 0.036, 0.036, 0.03, Color("22262b"), 20, "z")
		# geel merkje bovenaan: zo zie je hoever je stuurt
		var mark: Color = car.body_color if w.get("paint_mark", false) else Color("f2c230")
		Kit.box(_wheel, "Top mark", Vector3(0, r, 0), Vector3(0.02, tube * 2.0 + 0.0015, tube * 2.0 + 0.0015), mark)
	Kit.cyl(_wheel, "Badge", Vector3(0, 0, 0.012), 0.018, 0.018, 0.012, car.body_color, 16, "z")
	Merge.merge(_wheel)

# Ronde buis langs een lijn van punten in het vlak van het stuur.
func _tube(p: Node3D, pts: Array[Vector3], r: float, closed: bool, color: Color) -> void:
	const SIDES := 10
	var n := pts.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n:
		var before: Vector3 = pts[(i - 1 + n) % n] if closed or i > 0 else pts[i]
		var after: Vector3 = pts[(i + 1) % n] if closed or i < n - 1 else pts[i]
		var along := (after - before).normalized()
		var side := along.cross(Vector3.BACK).normalized()
		for k in SIDES:
			var a := TAU * k / SIDES
			var nn := side * cos(a) + Vector3.BACK * sin(a)
			verts.append(pts[i] + nn * r)
			norms.append(nn)
			uvs.append(Vector2.ZERO)
	for i in (n if closed else n - 1):
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			var c := ((i + 1) % n) * SIDES + k
			var d := ((i + 1) % n) * SIDES + (k + 1) % SIDES
			idx.append_array([a, b, c, b, d, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Rim"
	mi.mesh = m
	mi.material_override = Kit.mat(color)
	p.add_child(mi)

# Kerstmannetje op het dashboard, met een wiebelend hoofd.
func _santa(cabin: Node3D, st: Dictionary) -> void:
	var s := Node3D.new()
	s.position = Vector3(float(st.get("santa_x", 0.24)), float(st["dash_y"]), float(st["dash_z"]) - 0.06)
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
	var part: float = clampf(_shown / _top, 0.0, 1.0)
	if _needle != null:
		_needle.rotation.z = START_ANGLE - SWEEP * part
	if _bar != null:
		_bar.scale.x = maxf(part, 0.001)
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
