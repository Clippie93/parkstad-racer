extends Node3D
# Oud en nieuw (31 december en 1 januari, zie xmas.gd newyear()): vuurwerk boven de stad.
# Tijdens het rijden af en toe een pijl die opstijgt en openbarst, ergens vóór je in de
# lucht (bij avond en nacht vaker), met een knal die later aankomt naarmate hij verder weg is.
# Na de finish een salvo recht boven de weg vóór je.
# Licht voor de telefoon: een vaste voorraad van 5 pijlen (elk een spoor en een ster van
# vonkjes, samen 10 tekenopdrachten als alles tegelijk brandt), geen echte lampen.
const Sfx = preload("res://scripts/sfx.gd")

const POOL := 5
const COLORS := [Color("ff3b30"), Color("ffd23f"), Color("3fa9ff"), Color("ffffff"), Color("3fdc6a"), Color("ff5fd2"), Color("ff9a2e")]
const RISE_TIME := 1.1

var race: Node = null
var _rockets: Array = []          # [{root, trail, burst, t, from, to, color}]
var _next := 3.0
var _finished := false
var _salvo := 0
var _salvo_t := 0.0
var _rng := RandomNumberGenerator.new()
var _dark := false

static var _mats := {}

# 's avonds en 's nachts oplichtend (optellen), overdag gewoon dekkend: oplichtend vuurwerk
# valt tegen een blauwe lucht weg.
static func material(glow: bool = true) -> StandardMaterial3D:
	if not _mats.has(glow):
		var _mat: StandardMaterial3D
		var tex := GradientTexture2D.new()
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.8))
		tex.gradient = g
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mat.vertex_color_use_as_albedo = true
		_mat.albedo_texture = tex
		_mat.disable_receive_shadows = true
		_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mat.disable_fog = true      # anders verdwijnt het in de nevel aan de horizon
		_mats[glow] = _mat
	return _mats[glow]

static func _quad(size: float, glow: bool = true) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = material(glow)
	return q

func setup(r: Node) -> void:
	race = r
	_rng.randomize()
	_dark = String(r.get("twist")) in ["avond", "nacht"]
	var low: bool = Game.low_graphics()
	for i in POOL:
		var root := Node3D.new()
		root.name = "Pijl%d" % i
		root.visible = false
		add_child(root)
		var trail := CPUParticles3D.new()
		trail.name = "Spoor"
		trail.mesh = _quad(1.2, _dark)
		trail.amount = 14
		trail.lifetime = 0.45
		trail.local_coords = false
		trail.emitting = false
		trail.direction = Vector3.DOWN
		trail.spread = 25.0
		trail.initial_velocity_min = 1.0
		trail.initial_velocity_max = 3.0
		trail.gravity = Vector3(0, -3, 0)
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tr := Gradient.new()
		tr.set_color(0, Color(1.0, 0.85, 0.55, 1.0))
		tr.set_color(1, Color(1.0, 0.5, 0.2, 0.0))
		trail.color_ramp = tr
		root.add_child(trail)
		var burst := CPUParticles3D.new()
		burst.name = "Ster"
		burst.mesh = _quad(3.2 if _dark else 4.6, _dark)
		burst.amount = 50 if low else 90
		burst.lifetime = 2.0
		burst.one_shot = true
		burst.explosiveness = 1.0
		burst.local_coords = false
		burst.emitting = false
		burst.direction = Vector3.UP
		burst.spread = 180.0
		burst.initial_velocity_min = 30.0
		burst.initial_velocity_max = 34.0
		burst.damping_min = 15.0
		burst.damping_max = 17.0
		burst.gravity = Vector3(0, -5, 0)
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shrink := Curve.new()
		shrink.add_point(Vector2(0, 1.0))
		shrink.add_point(Vector2(0.7, 0.8))
		shrink.add_point(Vector2(1, 0.15))
		burst.scale_amount_curve = shrink
		root.add_child(burst)
		_rockets.append({"root": root, "trail": trail, "burst": burst, "t": -1.0, "from": Vector3.ZERO, "to": Vector3.ZERO})

# Een losse kopie van de vonkjes, om tijdens het laden één keer te tekenen (race.gd _prewarm).
static func sample(glow: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _quad(1.0, glow)
	p.amount = 4
	p.lifetime = 0.5
	p.local_coords = true
	p.preprocess = 0.3
	p.emitting = true
	return p

func _process(delta: float) -> void:
	if race == null or race.get("loading") or get_tree().paused:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var st: int = int(race.state)
	var finished: bool = st == int(race.State.FINISHED)
	var racing: bool = st == int(race.State.RACING) or st == int(race.State.COUNTDOWN)
	if finished and not _finished:
		_finished = true
		_salvo = 7
		_salvo_t = 0.6
	if _salvo > 0:
		_salvo_t -= delta
		if _salvo_t <= 0.0:
			_salvo -= 1
			_salvo_t = _rng.randf_range(0.25, 0.55)
			_launch(cam, true)
	elif racing:
		_next -= delta
		if _next <= 0.0:
			_next = _rng.randf_range(1.2, 3.0) if _dark else _rng.randf_range(2.5, 5.5)
			_launch(cam, false)
	for r in _rockets:
		if float(r["t"]) < 0.0:
			continue
		r["t"] = float(r["t"]) + delta
		var t: float = float(r["t"])
		var root: Node3D = r["root"]
		if t < RISE_TIME:
			var k: float = t / RISE_TIME
			k = 1.0 - (1.0 - k) * (1.0 - k)          # remt af bij het hoogste punt
			root.global_position = (r["from"] as Vector3).lerp(r["to"], k)
		elif not bool(r.get("popped", false)):
			r["popped"] = true
			(r["trail"] as CPUParticles3D).emitting = false
			var b: CPUParticles3D = r["burst"]
			var c: Color = COLORS[_rng.randi() % COLORS.size()]
			var c2: Color = COLORS[_rng.randi() % COLORS.size()]
			var ramp := Gradient.new()
			ramp.set_color(0, Color(1, 1, 1, 1))
			ramp.set_color(1, Color(c2.r, c2.g, c2.b, 0.0))
			ramp.add_point(0.12, c)
			ramp.add_point(0.6, Color(c.r, c.g, c.b, 0.85))
			b.color_ramp = ramp
			b.restart()
			b.emitting = true
			var dist: float = cam.global_position.distance_to(root.global_position)
			# geluid gaat 343 m/s: hoe verder weg, hoe later en zachter de knal
			var vol: float = clampf(-4.0 - dist / 22.0, -22.0, -6.0)
			get_tree().create_timer(dist / 343.0).timeout.connect(func(): Sfx.play(self, "vuurwerk", vol, _rng.randf_range(0.85, 1.15)))
		elif t > RISE_TIME + 2.2:
			r["t"] = -1.0
			root.visible = false

func _launch(cam: Camera3D, salvo: bool) -> void:
	var slot = null
	for r in _rockets:
		if float(r["t"]) < 0.0:
			slot = r
			break
	if slot == null:
		return
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var base: Vector3 = cam.global_position
	var ahead: float = _rng.randf_range(80.0, 110.0) if salvo else _rng.randf_range(110.0, 210.0)
	var across: float = _rng.randf_range(-35.0, 35.0) if salvo else _rng.randf_range(-70.0, 70.0)
	var foot: Vector3 = base + fwd * ahead + side * across
	foot.y = base.y - 5.0
	var top: Vector3 = foot + Vector3(_rng.randf_range(-6.0, 6.0), _rng.randf_range(28.0, 40.0) if salvo else _rng.randf_range(35.0, 55.0), _rng.randf_range(-6.0, 6.0))
	slot["from"] = foot
	slot["to"] = top
	slot["t"] = 0.0
	slot["popped"] = false
	var root: Node3D = slot["root"]
	root.global_position = foot
	root.visible = true
	(slot["trail"] as CPUParticles3D).emitting = true
