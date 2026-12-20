extends Node2D
# Oud en nieuw (xmas.gd newyear()): af en toe een stil vuurwerkpijltje dat achter het menu
# openbarst (groot, zodat je het tussen de knoppen door ziet). Vier vaste ploffers, geen geluid (de menumuziek speelt).
const COLORS := [Color("ff3b30"), Color("ffd23f"), Color("3fa9ff"), Color("ffffff"), Color("3fdc6a"), Color("ff5fd2"), Color("ff9a2e")]
var _bursts: Array[CPUParticles2D] = []
var _next := 0.6
var _i := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 16
	tex.height = 16
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for k in 4:
		var p := CPUParticles2D.new()
		p.texture = tex
		p.material = add
		p.amount = 110
		p.lifetime = 1.8
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		p.spread = 180.0
		p.initial_velocity_min = 330.0
		p.initial_velocity_max = 360.0
		p.damping_min = 170.0
		p.damping_max = 190.0
		p.gravity = Vector2(0, 40)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.1
		add_child(p)
		_bursts.append(p)

func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = _rng.randf_range(0.8, 2.2)
	var p: CPUParticles2D = _bursts[_i % _bursts.size()]
	_i += 1
	var c: Color = COLORS[_rng.randi() % COLORS.size()]
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(c.r, c.g, c.b, 0.0))
	ramp.add_point(0.15, Color(c.r, c.g, c.b, 0.8))
	p.color_ramp = ramp
	p.position = Vector2(_rng.randf_range(80.0, 1200.0), _rng.randf_range(120.0, 620.0))   # groot, zodat je het tussen de knoppen door ziet
	p.restart()
	p.emitting = true
