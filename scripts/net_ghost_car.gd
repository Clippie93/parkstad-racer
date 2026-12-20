extends AnimatableBody3D
# Spookauto van een andere speler (of van een tegenstander van de computer bij de host).
# Met `speed`, zodat de tegenstanders van de computer en de slipstream hem zien als een
# auto die rijdt (en niet als iets dat stilstaat).
#
# Botsen (keuze van de host): geen hard botsblok, maar een zachte botsing in car.gd
# (_ghost_contacts). De spookauto loopt een rondje over het netwerk achter: met een hard
# blok werd langdurig duwen tik-los-tik (jij stopt tegen hem, hij schuift pas later weg op
# jouw scherm, jij rijdt er weer tegenaan), en dat voelde als stotteren. Nu mogen de auto's
# een klein stukje in elkaar en duwt een veer je weg. Bij de eerste tik krijg jij de helft
# van de klap; de andere speler botst op zijn eigen scherm tegen jouw spookauto en krijgt
# daar zijn helft. Niemand bestuurt de ander op afstand.
static var all: Array = []        # spookauto's in de wereld (voor car.gd)

var speed := 0.0
var solid := false               # doet mee met botsen
var shown_vel := Vector3.ZERO    # hoe hij op dit scherm beweegt (vloeiend gemeten)
var for_car = null               # alleen voor tests: alleen deze auto botst ertegen
var _solid_from := 0             # na een sprong (reset, terug op de weg) even niet botsen
var _last_pos := Vector3.ZERO
var _have_last := false
var _apart := Vector3.ZERO       # zo ver moet het beeld opzij om niet in jouw auto te zitten
var _apart_frame := -10
var _shown_apart := Vector3.ZERO
var car_style := "hatch"
var smoke: Array = []             # bandenrook, pas gemaakt bij de eerste slip

func _init() -> void:
	sync_to_physics = false
	collision_layer = 0
	collision_mask = 0

func _enter_tree() -> void:
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)

func _physics_process(delta: float) -> void:
	if not _have_last or delta <= 0.0:
		_last_pos = global_position
		_have_last = true
		return
	var v: Vector3 = (global_position - _last_pos) / delta
	v.y = 0.0
	_last_pos = global_position
	shown_vel = shown_vel.lerp(v, 0.5)

# Overlap van twee auto's van bovenaf gezien (beide het botsblok van 1,85 x 3,85 m):
# [diepte, richting van b naar a]; diepte <= 0 als ze elkaar niet raken.
const HX := 0.925
const HZ := 1.925
static func overlap(a: Node3D, b: Node3D) -> Array:
	var d: Vector3 = a.global_position - b.global_position
	if absf(d.y) > 1.5:
		return [-1.0, Vector3.ZERO]
	d.y = 0.0
	if d.length_squared() > 25.0:
		return [-1.0, Vector3.ZERO]
	var ar: Vector3 = a.global_transform.basis.x
	ar.y = 0.0
	ar = ar.normalized()
	var af := Vector3(ar.z, 0.0, -ar.x)
	var br: Vector3 = b.global_transform.basis.x
	br.y = 0.0
	br = br.normalized()
	var bf := Vector3(br.z, 0.0, -br.x)
	var depth := INF
	var n := Vector3.ZERO
	for ax in [ar, af, br, bf]:
		var x: Vector3 = ax
		var o: float = HX * (absf(x.dot(ar)) + absf(x.dot(br))) + HZ * (absf(x.dot(af)) + absf(x.dot(bf))) - absf(d.dot(x))
		if o <= 0.0:
			return [-1.0, Vector3.ZERO]
		if o < depth:
			depth = o
			n = x * (1.0 if d.dot(x) >= 0.0 else -1.0)
	return [depth, n]

# Botsing in car.gd: de auto's mogen een stukje in elkaar (zachte botsing), maar zo zie
# je dat niet: het beeld van de spookauto schuift net zo ver weg.
func show_apart(v: Vector3) -> void:
	var f := Engine.get_physics_frames()
	if f != _apart_frame or v.length_squared() > _apart.length_squared():
		_apart = v
	_apart_frame = f
	if v.length_squared() > _shown_apart.length_squared():
		_shown_apart = v                                     # meteen eruit
		_show()

func _process(delta: float) -> void:
	var want: Vector3 = _apart if Engine.get_physics_frames() - _apart_frame <= 1 else Vector3.ZERO
	if want.length_squared() >= _shown_apart.length_squared():
		_shown_apart = want
	else:
		_shown_apart = _shown_apart.lerp(want, 1.0 - exp(-12.0 * delta))   # rustig terug
	_show()

func _show() -> void:
	var tilt := get_node_or_null("Tilt") as Node3D
	if tilt != null:
		var local: Vector3 = global_transform.basis.inverse() * _shown_apart
		tilt.position.x = local.x
		tilt.position.z = local.z

# Na een sprong van de spookauto (reset met R, opnieuw geplaatst) een seconde doorzichtig,
# anders kan hij midden in je auto verschijnen en je wegschieten.
func jumped() -> void:
	_solid_from = Time.get_ticks_msec() + 1000
	_have_last = false
	shown_vel = Vector3.ZERO

# Bandenrook: deze auto rijdt niet echt op dit scherm, dus rekenen we het slippen uit
# de doorgestuurde snelheid en draaiing (net_ghosts.gd _place): hoe hard hij dwars schuift.
# Zelfde drempel als car.gd; net als de tegenstanders alleen dichtbij de camera.
func set_slide(vel: Vector3, yaw: float) -> void:
	var flat := Vector3(vel.x, 0.0, vel.z)
	var right := Basis(Vector3.UP, yaw).x
	var sk: float = clampf((absf(flat.dot(right)) - 2.5) / 6.0, 0.0, 1.0)
	var on: bool = visible and sk > 0.35 and flat.length() > 5.0
	if on:
		var cam := get_viewport().get_camera_3d()
		on = cam != null and cam.global_position.distance_squared_to(global_position) < 3600.0
	if smoke.is_empty():
		if not on:
			return
		smoke = load("res://scripts/car.gd").make_smoke(self, car_style, 6)
	for p in smoke:
		if p.emitting != on:
			p.emitting = on

func set_solid(on: bool) -> void:
	solid = on and visible and Time.get_ticks_msec() >= _solid_from
