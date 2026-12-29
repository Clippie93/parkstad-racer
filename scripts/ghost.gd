extends Node3D
# Spookauto van een tijdrit: een doorzichtige auto die een eerder gereden rit precies narijdt
# (je eigen record, de speler boven je in de ranglijst of je uitdager). Botst nergens tegen.
#
# Een rit is 10 keer per seconde de plek en richting van de auto, vanaf GO. Opgeslagen als
# base64 van: versie (1 byte), aantal per seconde (1 byte), dan per stap x, y, z in cm (int32)
# en de richting in 1/10000 radiaal (int16). Een minuut is zo ~11 kB tekst.

const CarLook = preload("res://scripts/car_look.gd")
const RATE := 10
const VERSION := 1
const STEP := 14
const MAX_SAMPLES := 3600 * RATE

var samples: Array = []      # [Vector3 plek, float richting]
var near_car: Node3D = null  # jouw auto: dichtbij wordt de spookauto doorzichtiger
var _mats: Array = []        # eigen, doorzichtige kopieën van de lak en de rest
var _labels: Array = []
var _shown := -1.0

# ---------------------------------------------------------------- opnemen

static func encode(rec: Array) -> String:
	var b := StreamPeerBuffer.new()
	b.put_u8(VERSION)
	b.put_u8(RATE)
	for s in rec:
		var p: Vector3 = s[0]
		b.put_32(roundi(p.x * 100.0))
		b.put_32(roundi(p.y * 100.0))
		b.put_32(roundi(p.z * 100.0))
		b.put_16(roundi(wrapf(float(s[1]), -PI, PI) * 10000.0))
	return Marshalls.raw_to_base64(b.data_array)

# Terug naar [[plek, richting], ...]; [] als de tekst niet klopt.
static func decode(text: String) -> Array:
	if text == "" or text.length() > 400000:
		return []
	var raw: PackedByteArray = Marshalls.base64_to_raw(text)
	if raw.size() < 2 + STEP or raw[0] != VERSION or raw[1] != RATE or (raw.size() - 2) % STEP != 0:
		return []
	var b := StreamPeerBuffer.new()
	b.data_array = raw
	b.seek(2)
	var out: Array = []
	var n: int = mini((raw.size() - 2) / STEP, MAX_SAMPLES)
	for i in n:
		var x: float = b.get_32() / 100.0
		var y: float = b.get_32() / 100.0
		var z: float = b.get_32() / 100.0
		var yaw: float = b.get_16() / 10000.0
		out.append([Vector3(x, y, z), yaw])
	return out

# Gladstrijken: ritten van vóór 25-12-2026 zijn op trage toestellen onregelmatig opgenomen (de
# plek tot 0,4 m ernaast, langs de rijrichting). Schuift alleen vooruit of achteruit, dus de
# gereden lijn blijft. Een sprong (teruggezet na een val) blijft een sprong.
static func smooth(rec: Array) -> Array:
	var out: Array = rec.duplicate()
	for _k in 3:
		var src: Array = out.duplicate()
		for i in range(1, src.size() - 1):
			var a: Vector3 = src[i - 1][0]
			var b: Vector3 = src[i][0]
			var c: Vector3 = src[i + 1][0]
			if a.distance_to(b) < 10.0 and b.distance_to(c) < 10.0:
				var dir: Vector3 = (c - a).normalized()
				out[i] = [b + dir * ((a + b * 2.0 + c) * 0.25 - b).dot(dir), src[i][1]]
	return out

# ---------------------------------------------------------------- afspelen

func setup(rec: Array, label: String, look: Array) -> void:
	samples = smooth(rec)
	var tilt := Node3D.new()
	add_child(tilt)
	CarLook.build(tilt, look[0], look[1], look[2], look[3], false)
	# doorzichtig maken via het materiaal (GeometryInstance3D.transparency werkt niet in de
	# renderer van de webversie); elk materiaal één keer gekopieerd
	var copies := {}
	for m in tilt.find_children("*", "GeometryInstance3D", true, false):
		var g := m as GeometryInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g is Label3D:
			_labels.append(g)
			continue
		if not (g is MeshInstance3D):
			continue
		var mi := g as MeshInstance3D
		if mi.material_override != null:
			mi.material_override = _see_through(mi.material_override, copies)
		elif mi.mesh != null:
			for k in mi.mesh.get_surface_count():
				var sm: Material = mi.get_surface_override_material(k)
				if sm == null:
					sm = mi.mesh.surface_get_material(k)
				if sm != null:
					mi.set_surface_override_material(k, _see_through(sm, copies))
	var lab := Label3D.new()
	lab.text = label
	lab.font_size = 56
	lab.pixel_size = 0.01
	lab.outline_size = 12
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.modulate = Color(0.75, 0.88, 1.0, 0.85)
	lab.position = Vector3(0, 2.6, 0)
	add_child(lab)
	place(0.0)

func _see_through(m: Material, copies: Dictionary) -> Material:
	if copies.has(m):
		return copies[m]
	var c: Material = m
	if m is BaseMaterial3D:
		var b := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats.append([b, b.albedo_color.a])
		c = b
	copies[m] = c
	return c

# Op de plek van tijdstip t (s na GO). Na de finish nog even blijven staan, dan weg.
func place(t: float) -> void:
	if samples.is_empty():
		visible = false
		return
	var end: float = float(samples.size() - 1) / RATE
	visible = t <= end + 2.0
	var f: float = clampf(t, 0.0, end) * RATE
	var i: int = mini(int(f), samples.size() - 1)
	var k: float = f - i
	var p1: Vector3 = samples[i][0]
	var p2: Vector3 = samples[mini(i + 1, samples.size() - 1)][0]
	var p0: Vector3 = samples[maxi(i - 1, 0)][0]
	var p3: Vector3 = samples[mini(i + 2, samples.size() - 1)][0]
	# vloeiend door de punten (Catmull-Rom), zodat hij niet hoekig door de bochten gaat
	var pos: Vector3 = p1 if p1.distance_to(p2) > 30.0 else p1.cubic_interpolate(p2, p0, p3, k)
	var yaw: float = lerp_angle(float(samples[i][1]), float(samples[mini(i + 1, samples.size() - 1)][1]), k)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	# dichtbij jouw auto doorzichtiger, zodat hij je zicht niet wegneemt
	var a := 0.55
	if near_car != null and is_instance_valid(near_car):
		var d: float = near_car.global_position.distance_to(pos)
		a = lerpf(0.85, 0.55, clampf((d - 3.0) / 12.0, 0.0, 1.0))
		# camera binnenin en het spook rijdt door je heen: even weg, anders kijk je door zijn
		# carrosserie naar buiten
		if near_car.get("cam_inside") == true and d < 3.5:
			visible = false
	if absf(a - _shown) > 0.02:
		_shown = a
		for e in _mats:
			var b: BaseMaterial3D = e[0]
			b.albedo_color.a = float(e[1]) * (1.0 - a)
		for l in _labels:
			(l as Label3D).modulate.a = clampf(1.35 - a, 0.3, 0.9)
