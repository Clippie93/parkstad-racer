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

func set_solid(on: bool) -> void:
	solid = on and visible and Time.get_ticks_msec() >= _solid_from
