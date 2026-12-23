extends Node3D
# De arrenslee van de Kerstman (23-12), alleen op 24, 25 en 26 december (Xmas.eve). Hij steekt
# schuin voor je de weg over, met belletjes, en klimt dan weg. Daarna een tijdje niets, en dan
# van de andere kant. Rendieren in galop, Rudolf met zijn rode neus
# voorop, en een spoor van sterretjes. Alles zit in een paar meshes met kleur per hoekpunt.
const Sfx = preload("res://scripts/sfx.gd")
const MeshArrays = preload("res://scripts/mesh_arrays.gd")

const SIZE := 3.2            # groter dan echt, anders zie je hem op deze afstand amper
const HEIGHT := 21.0
const AHEAD := 74.0          # zo ver voor je begint hij
const FASTER := 2.5          # m/s verder van je weg
const ASIDE := 46.0          # begint zo ver naast de weg
const CROSS := 7.5           # m/s dwars over de weg: lang boven de weg, kort achter de huizen
const TIME := 13.0           # s zichtbaar; de laatste seconden klimt hij weg
const CLIMB := 9.0
const FIRST := 3.0           # s na GO
const PAUSE := 32.0

var race
var aim := Vector3.FORWARD   # richting van de weg voor je, rustig gevolgd
var base_y := 0.0            # hoogte van je auto, rustig gevolgd
var flown := -1.0            # s onderweg; < 0: wachten
var wait := FIRST
var side := 1.0
var gallop := 0.0
var pairs: Array = []        # rendieren, twee aan twee
var bells: AudioStreamPlayer3D

static var _paint: StandardMaterial3D
static var _light: StandardMaterial3D

func setup(r) -> void:
	race = r

func _ready() -> void:
	name = "Arrenslee"
	add_to_group("keep_far")
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.85
		_light = StandardMaterial3D.new()
		_light.vertex_color_use_as_albedo = true
		_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scale = Vector3.ONE * SIZE
	_sleigh()
	for i in 4:
		_pair(-3.6 - float(i) * 2.3, i == 3)
	bells = AudioStreamPlayer3D.new()
	bells.stream = Sfx.get_stream("belletjes")
	bells.unit_size = 34.0
	bells.max_distance = 500.0
	bells.max_db = 2.0
	bells.bus = "SFX"
	add_child(bells)
	visible = false

# ---------------------------------------------------------------- bouwen
func _put(st: SurfaceTool, mesh: PrimitiveMesh, xf: Transform3D, col: Color) -> void:
	var arr: Array = MeshArrays.surface(mesh, 0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var nb: Basis = xf.basis.inverse().transposed()
	for i in arr[Mesh.ARRAY_INDEX]:
		st.set_color(col)
		st.set_normal((nb * n[i]).normalized())
		st.add_vertex(xf * v[i])

func _box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color, rot := Basis()) -> void:
	var m := BoxMesh.new()
	m.size = size
	_put(st, m, Transform3D(rot, c), col)

func _tube(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d: Vector3 = (b - a).normalized()
	var rot := Basis() if absf(d.y) > 0.9999 else Basis(Quaternion(Vector3.UP, d))
	_box(st, (a + b) * 0.5, Vector3(w, a.distance_to(b), w), col, rot)

func _ball(st: SurfaceTool, c: Vector3, r: float, col: Color, squash := Vector3.ONE) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 10
	m.rings = 5
	_put(st, m, Transform3D(Basis().scaled(squash), c), col)

func _new() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _done(st: SurfaceTool, n: String, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _sleigh() -> void:
	var st := _new()
	var red := Color("b3202a")
	var gold := Color("e0b040")
	var white := Color("f2f2ee")
	var skin := Color("e8c4a6")
	# bak met hoge rugleuning en opkrullende voorkant
	_box(st, Vector3(0, 0.55, 0.2), Vector3(1.3, 0.16, 2.3), red)
	for x in [-0.62, 0.62]:
		_box(st, Vector3(x, 0.88, 0.35), Vector3(0.1, 0.6, 1.9), red)
		_box(st, Vector3(x, 1.2, 0.35), Vector3(0.14, 0.07, 1.95), gold)
	_box(st, Vector3(0, 1.15, 1.32), Vector3(1.34, 1.25, 0.14), red, Basis(Vector3.RIGHT, 0.18))
	_box(st, Vector3(0, 1.78, 1.44), Vector3(1.4, 0.1, 0.18), gold)
	_box(st, Vector3(0, 0.85, -0.98), Vector3(1.3, 0.7, 0.12), red, Basis(Vector3.RIGHT, -0.35))
	_box(st, Vector3(0, 1.2, -1.12), Vector3(1.36, 0.1, 0.16), gold)
	# glij-ijzers, voorop omhoog gekruld
	for x in [-0.55, 0.55]:
		var prev := Vector3(x, 0.08, 1.5)
		for p in [Vector3(x, 0.05, -1.2), Vector3(x, 0.22, -1.65), Vector3(x, 0.58, -1.85), Vector3(x, 0.85, -1.65)]:
			_tube(st, prev, p, 0.08, gold)
			prev = p
		for z in [-0.6, 0.9]:
			_tube(st, Vector3(x, 0.06, z), Vector3(x, 0.52, z), 0.06, gold)
	# zak met cadeaus
	_ball(st, Vector3(0, 1.35, 0.8), 0.62, Color("7a5230"), Vector3(1.0, 1.05, 0.75))
	_box(st, Vector3(-0.25, 1.98, 0.75), Vector3(0.36, 0.3, 0.3), Color("2e8b57"), Basis(Vector3.UP, 0.4))
	_box(st, Vector3(0.22, 1.94, 0.85), Vector3(0.32, 0.36, 0.3), Color("2f5d8a"), Basis(Vector3.UP, -0.3))
	_box(st, Vector3(0.0, 2.08, 0.6), Vector3(0.24, 0.24, 0.24), Color("f2c230"))
	# de Kerstman
	_ball(st, Vector3(0, 1.18, -0.15), 0.42, Color("d62828"), Vector3(1.0, 1.1, 0.95))
	_box(st, Vector3(0, 1.08, -0.15), Vector3(0.84, 0.1, 0.8), Color("1c1c1e"))
	_ball(st, Vector3(0, 1.76, -0.2), 0.22, skin)
	_ball(st, Vector3(0, 1.62, -0.32), 0.21, white, Vector3(1.0, 1.15, 0.7))
	_tube(st, Vector3(0, 1.88, -0.18), Vector3(0, 1.95, -0.17), 0.46, white)
	_tube(st, Vector3(0, 1.95, -0.17), Vector3(0, 2.2, -0.05), 0.32, Color("d62828"))
	_tube(st, Vector3(0, 2.18, -0.06), Vector3(0, 2.26, 0.22), 0.18, Color("d62828"))
	_ball(st, Vector3(0, 2.24, 0.3), 0.1, white)
	for x in [-1.0, 1.0]:
		_tube(st, Vector3(x * 0.36, 1.42, -0.18), Vector3(x * 0.3, 1.25, -0.72), 0.17, Color("d62828"))
		_ball(st, Vector3(x * 0.3, 1.25, -0.8), 0.1, white)
		# teugels langs de rendieren
		_tube(st, Vector3(x * 0.3, 1.25, -0.8), Vector3(x * 0.2, 0.95, -10.4), 0.035, Color("5a3a22"))
	_tube(st, Vector3(0, 0.62, -1.0), Vector3(0, 0.75, -10.2), 0.06, Color("5a3a22"))
	_done(st, "Slee", _paint, self)
	# lantaarns en het spoor van sterretjes
	var li := _new()
	for x in [-0.7, 0.7]:
		_ball(li, Vector3(x, 1.38, -0.95), 0.13, Color("ffe9a0"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	for i in 46:
		var f: float = float(i) / 46.0
		var p := Vector3(rng.randfn(0.0, 0.35 + f * 0.9), 0.3 + rng.randfn(0.0, 0.25 + f * 0.6) - f * 1.2, 2.0 + f * 17.0)
		_box(li, p, Vector3.ONE * lerpf(0.15, 0.04, f), Color("ffe08a") if i % 3 else Color.WHITE, Basis(Vector3(1, 1, 0).normalized(), rng.randf() * 3.0))
	_done(li, "Lichtjes", _light, self)

func _pair(z: float, front: bool) -> void:
	var g := Node3D.new()
	g.position.z = z
	add_child(g)
	var st := _new()
	var fur := Color("5e3a20")
	var dark := Color("3a2414")
	for x in ([-0.5, 0.5] if not front else [0.0]):
		_ball(st, Vector3(x, 0.95, 0), 0.3, fur, Vector3(0.9, 1.0, 2.1))
		_tube(st, Vector3(x, 1.05, -0.5), Vector3(x, 1.5, -0.82), 0.2, fur)
		_ball(st, Vector3(x, 1.6, -0.98), 0.16, fur, Vector3(0.85, 0.9, 1.6))
		_ball(st, Vector3(x, 1.08, 0.64), 0.09, Color("f2f2ee"))
		_box(st, Vector3(x, 1.0, -0.28), Vector3(0.58, 0.62, 0.09), Color("c72d28"))
		for a in [-1.0, 1.0]:
			# gewei
			var b := Vector3(x + a * 0.07, 1.72, -0.88)
			var m := b + Vector3(a * 0.2, 0.32, 0.12)
			_tube(st, b, m, 0.05, Color("d9c4a0"))
			_tube(st, m, m + Vector3(a * 0.02, 0.28, -0.1), 0.04, Color("d9c4a0"))
			_tube(st, m, m + Vector3(a * 0.16, 0.14, 0.12), 0.04, Color("d9c4a0"))
			# poten in galop: voor gestrekt naar voren, achter naar achteren
			_tube(st, Vector3(x + a * 0.15, 0.85, -0.42), Vector3(x + a * 0.15, 0.55, -0.85), 0.1, fur)
			_tube(st, Vector3(x + a * 0.15, 0.55, -0.85), Vector3(x + a * 0.15, 0.3, -0.7 - a * 0.15), 0.08, dark)
			_tube(st, Vector3(x + a * 0.15, 0.85, 0.42), Vector3(x + a * 0.15, 0.5, 0.75), 0.1, fur)
			_tube(st, Vector3(x + a * 0.15, 0.5, 0.75), Vector3(x + a * 0.15, 0.3, 1.05 + a * 0.12), 0.08, dark)
	_done(st, "Rendier", _paint, g)
	if front:
		var n := _new()
		_ball(n, Vector3(0, 1.6, -1.26), 0.1, Color("ff2a1c"))
		_done(n, "Rode neus", _light, g)
	pairs.append(g)

# ---------------------------------------------------------------- vliegen
func _process(delta: float) -> void:
	if race == null or race.loading or race.car == null:
		return
	if flown < 0.0:
		if not race.car.controls_enabled:
			return          # aftellen of voorbij de finish
		wait -= delta
		if wait <= 0.0:
			_begin()
		return
	flown += delta
	gallop += delta * 9.0
	if flown > TIME:
		flown = -1.0
		wait = PAUSE
		side = -side
		visible = false
		bells.stop()
		return
	_apply(delta)

# Hij vliegt ten opzichte van jouw auto: altijd even ver voor je en boven de weg, hoe hard je
# ook optrekt en welke bocht er ook komt. (Eerst vloog hij rechtdoor met je snelheid van het
# begin: wie vol gas wegreed, zag hem niet.)
func _begin() -> void:
	aim = _road_dir()
	base_y = race.car.global_position.y
	flown = 0.0
	visible = true
	_apply(0.0)
	bells.play()

# Van je auto naar de weg verderop.
func _road_dir() -> Vector3:
	var r = race.level.route
	var s: float = race.player_s + 90.0
	var d: Vector3 = r.pos_at(fposmod(s, r.length) if r.closed else minf(s, r.length)) - race.car.global_position
	d.y = 0.0
	if d.length() < 5.0:
		d = -race.car.global_transform.basis.z
		d.y = 0.0
	return d.normalized()

func _apply(delta: float) -> void:
	var k: float = 1.0 - exp(-delta * 2.0)
	var to := _road_dir()
	aim = aim.rotated(Vector3.UP, aim.signed_angle_to(to, Vector3.UP) * k)
	base_y = lerpf(base_y, race.car.global_position.y, k)
	var right := aim.cross(Vector3.UP)
	var at: Vector3 = race.car.global_position
	at += aim * (AHEAD + FASTER * flown) + right * side * (CROSS * flown - ASIDE)
	# licht golvend, en op het eind omhoog de lucht in
	var up: float = maxf(0.0, flown - CLIMB)
	at.y = base_y + HEIGHT + sin(flown * 1.4) * 1.1 + up * up * 1.6
	# schuin van opzij te zien, ook als jullie samen hard gaan
	var nose: Vector3 = aim * 0.75 + right * side * 0.66 + Vector3(0, cos(flown * 1.4) * 0.05 + up * 0.08, 0)
	global_transform = Transform3D(Basis.looking_at(nose.normalized(), Vector3.UP).scaled_local(Vector3.ONE * SIZE), at)
	for i in pairs.size():
		var g: Node3D = pairs[i]
		g.position.y = sin(gallop - float(i) * 0.9) * 0.16
		g.rotation.x = cos(gallop - float(i) * 0.9) * 0.09
