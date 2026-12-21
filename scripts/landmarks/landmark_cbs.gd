extends Node3D
# CBS-kantoor, Heerlen (CBS-weg, naast het Mijnmuseum). Naar foto's en de plattegrond uit
# OpenStreetMap (BAG): een windmolen van vijf vleugels rond een binnenhof met een glazen dak.
#  - vleugels van vijf lagen: een donkere, teruggezette begane grond met schuine zwarte
#    palen; daarboven lintramen afgewisseld met golvende grijs-paarse gevelbanden, die de
#    aardlagen van de mijnstreek voorstellen
#  - een hogere donkere kern bij de ingang (in de V tussen twee vleugels) en een glazen
#    entree ervoor. Bewust zonder letters of logo (jouw wens 21-12): herkennen moet je
#    het zelf
#  - grasvelden met witte berken
# De plattegrond is op 70% geschaald (de stad in het spel is compacter dan de echte).
# Lokale ruimte: -Z is de voorkant (de ingang, naar de weg).
const Kit = preload("res://scripts/build_kit.gd")

const SCALE := 0.7
const OUTER := [Vector2(24.9, 20.1), Vector2(63.5, 35.6), Vector2(68.7, 54.1), Vector2(-9.9, 22.6),
	Vector2(-9.5, 50.3), Vector2(-24.9, 41.9), Vector2(-26.1, -0.4), Vector2(-68.7, 17.6),
	Vector2(-56.8, -4.1), Vector2(-51.7, -6.4), Vector2(-50.4, -10.8), Vector2(-23.7, -38.2),
	Vector2(-32.2, -48.0), Vector2(-25.5, -61.1), Vector2(23.6, -13.3), Vector2(37.2, -47.3),
	Vector2(50.6, -39.9), Vector2(29.2, 13.6), Vector2(28.0, 12.3), Vector2(27.3, 17.7)]
const INNER := [Vector2(-14.8, -5.6), Vector2(-1.9, -11.3), Vector2(17.1, 6.1), Vector2(13.3, 16.7), Vector2(-15.2, 5.5)]

const G := 4.5          # begane grond (teruggezet, donker)
const FH := 3.5         # verdiepingshoogte erboven
const BAND := 1.9       # gevelband per verdieping, de rest is raam
const FLOORS := 4
const TOP := G + FH * FLOORS + BAND   # dakrand (borstwering is een gevelband)
const STRATA_W := 12.0  # meter per herhaling van de aardlagen
const RIBBON_W := 13.5
const INSET := 1.8      # zo ver staat de begane grond terug

var outer: PackedVector2Array
var front_apex := Vector2.ZERO

func _ready() -> void:
	name = "CBS"
	outer = _scaled(OUTER)
	if not Geometry2D.is_polygon_clockwise(outer):
		outer.reverse()
	var ground: PackedVector2Array = Geometry2D.offset_polygon(outer, -INSET)[0]
	var strata := StandardMaterial3D.new()
	strata.albedo_texture = load("res://assets/cbs_strata.png")
	strata.roughness = 0.9
	var ribbon := StandardMaterial3D.new()
	ribbon.albedo_texture = load("res://assets/cbs_ribbon.png")
	ribbon.roughness = 0.2
	ribbon.emission_enabled = true
	ribbon.emission_texture = ribbon.albedo_texture
	ribbon.emission_energy_multiplier = 0.08
	var bands := _st()
	var glass := _st()
	for i in range(FLOORS + 1):
		var y: float = G + FH * float(i)
		_walls(bands, outer, y, y + BAND, STRATA_W)
		if i < FLOORS:
			_walls(glass, outer, y + BAND, y + FH, RIBBON_W)
	_commit(bands, strata, "Gevelbanden")
	_commit(glass, ribbon, "Lintramen")
	# begane grond: donker glas, teruggezet onder de overstekende verdiepingen
	var low := _st()
	_walls(low, ground, 0.0, G, 6.0)
	_commit(low, Kit.glass_mat(Color("2a3036")), "Begane grond")
	# onderkant van de overstek, palen langs de gevel en het dak
	var dark := _st()
	_flat(dark, outer, G, false)
	_columns(dark)
	_commit(dark, Kit.mat(Color("26282b")), "Overstek en palen")
	var roof := _st()
	_flat(roof, outer, TOP, true)
	_commit(roof, Kit.mat(Color("5c5f63")), "Dak")
	# binnenhof met glazen dak (het blauwe vlak op de luchtfoto)
	var court := _st()
	_flat(court, _scaled(INNER), TOP + 0.08, true)
	_commit(court, Kit.glass_mat(Color("4d7fb4")), "Glazen dak")
	_core()
	_birches()
	# botsen tegen de gevel (de hele hoogte, zonder overstek)
	var col := _st()
	_walls(col, outer, 0.0, TOP, 10.0)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(col.commit().get_faces())
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

func _scaled(src: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in src:
		out.append(p * SCALE)
	return out

func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _commit(st: SurfaceTool, m: Material, n: String) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)

func _v(st: SurfaceTool, p: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.add_vertex(p)

# Gevel van y0 tot y1 langs een (met de klok mee gedraaide) veelhoek, naar buiten gericht.
# De textuur loopt door over de hoeken (u = afstand langs de gevel).
func _walls(st: SurfaceTool, poly: PackedVector2Array, y0: float, y1: float, tile: float) -> void:
	var u := 0.0
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var l: float = a.distance_to(b)
		var u1: float = u + l / tile
		var A0 := Vector3(a.x, y0, a.y)
		var B0 := Vector3(b.x, y0, b.y)
		var A1 := Vector3(a.x, y1, a.y)
		var B1 := Vector3(b.x, y1, b.y)
		_v(st, A0, Vector2(u, 1)); _v(st, B1, Vector2(u1, 0)); _v(st, B0, Vector2(u1, 1))
		_v(st, A0, Vector2(u, 1)); _v(st, A1, Vector2(u, 0)); _v(st, B1, Vector2(u1, 0))
		u = u1

func _flat(st: SurfaceTool, poly: PackedVector2Array, y: float, up: bool) -> void:
	if not Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	for t in range(0, tri.size(), 3):
		var idx := [tri[t], tri[t + 1], tri[t + 2]]
		if not up:
			idx.reverse()
		for k in idx:
			var p: Vector2 = poly[k]
			_v(st, Vector3(p.x, y, p.y), p / 8.0)

# Schuine zwarte palen onder de overstek, om de ~8 m langs de gevel.
func _columns(st: SurfaceTool) -> void:
	for i in outer.size():
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[(i + 1) % outer.size()]
		var l: float = a.distance_to(b)
		if l < 6.0:
			continue
		var dir: Vector2 = (b - a) / l
		var nrm := Vector2(dir.y, -dir.x)    # naar buiten (veelhoek met de klok mee)
		var n: int = int(l / 8.0)
		for k in range(1, n + 1):
			var p: Vector2 = a + dir * (l * float(k) / float(n + 1)) - nrm * 0.9
			var lean: Vector2 = dir * (0.9 if k % 2 == 0 else -0.9)
			_prism(st, Vector3(p.x - lean.x, 0.0, p.y - lean.y), Vector3(p.x + lean.x, G, p.y + lean.y), 0.22)

func _prism(st: SurfaceTool, p0: Vector3, p1: Vector3, r: float) -> void:
	var ax: Vector3 = (p1 - p0).normalized()
	var s: Vector3 = ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized() * r
	var t: Vector3 = ax.cross(s).normalized() * r
	var ring := [s + t, s - t, -s - t, -s + t]
	for i in 4:
		var c0: Vector3 = ring[i]
		var c1: Vector3 = ring[(i + 1) % 4]
		_v(st, p0 + c0, Vector2.ZERO); _v(st, p1 + c0, Vector2.ZERO); _v(st, p1 + c1, Vector2.ZERO)
		_v(st, p0 + c0, Vector2.ZERO); _v(st, p1 + c1, Vector2.ZERO); _v(st, p0 + c1, Vector2.ZERO)

# Hogere donkere kern in de V bij de ingang, met een glazen entree ervoor.
func _core() -> void:
	var apex: Vector2 = Vector2(23.6, -13.3) * SCALE
	var c := Vector3(apex.x - 1.0, 0, apex.y + 5.0)
	var h: float = TOP + 3.2
	Kit.box(self, "Kern", c + Vector3(0, h * 0.5, 0), Vector3(13.0, h, 12.0), Color("2b2d31"))
	Kit.box(self, "Kern dak", c + Vector3(0, h + 0.1, 0), Vector3(12.4, 0.2, 11.4), Color("4a4c50"))
	# glazen entreehal in de punt van de V
	var e := Vector3(apex.x - 1.0, 0, apex.y - 3.0)
	Kit.box(self, "Entree", e + Vector3(0, 8.0, 0), Vector3(8.0, 16.0, 6.0), Color("3b5f80"), false, Kit.glass_mat(Color("3b5f80")))

# Witte berken op de grasvelden rond het gebouw (één MultiMesh voor stammen, één voor kruinen).
func _birches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2009
	var spots: Array = []
	var tries := 0
	var grown: PackedVector2Array = Geometry2D.offset_polygon(outer, 3.5)[0]
	while spots.size() < 46 and tries < 2000:
		tries += 1
		# voorkant niet verder dan 36 m: daar ligt de weg (in Heerlen 54 m voor het midden)
		var p := Vector2(rng.randf_range(-56.0, 56.0), rng.randf_range(-36.0, 46.0))
		if Geometry2D.is_point_in_polygon(p, outer):
			continue
		# niet te dicht op de gevel en niet op de oprit naar de ingang
		if Geometry2D.is_point_in_polygon(p, grown) or (absf(p.x - 15.0) < 5.0 and p.y < -12.0):
			continue
		spots.append(p)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.18
	trunk.height = 7.0
	trunk.radial_segments = 6
	trunk.rings = 1
	trunk.material = Kit.mat(Color("e8e6df"))
	var crown := SphereMesh.new()
	crown.radius = 1.15
	crown.height = 5.0
	crown.radial_segments = 8
	crown.rings = 4
	crown.material = Kit.mat(Color("b4c47c"))
	for part in [[trunk, 3.5], [crown, 7.2]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			var p: Vector2 = spots[i]
			var s: float = 0.8 + 0.4 * float((i * 37) % 10) / 10.0
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(p.x, float(part[1]) * s, p.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
