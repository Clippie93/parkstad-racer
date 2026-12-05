extends Node3D
const Sfx = preload("res://scripts/sfx.gd")
# Paal die afknakt als je er hard tegenaan rijdt (handwijzer, verkeersbord), net als de lantaarnpalen
# (lampposts.gd): alles onder `pivot` valt om in jouw rijrichting, rond de knik op
# hoogte hinge_y; wat ernaast hangt (de voet) blijft staan. De auto verliest snelheid in
# car.gd (het botsblok in pivot heeft meta "breakaway" = deze node). Bij samen racen valt
# hij bij iedereen om (op plek teruggevonden, zie net_ghosts.gd).
const FALL_TIME := 0.6
const FALL_ANGLE := 84.0
static var all: Array = []

var pivot := Node3D.new()
var hinge_y := 0.6
var tag := "handwijzer"   # voor het haperlogboek (Sfx.note)
var race = null
var down := false
var _t := 0.0
var _axis := Vector3.RIGHT

func _init() -> void:
	pivot.name = "Pivot"
	add_child(pivot)

func _ready() -> void:
	set_process(down)     # (in _init uitzetten werkt niet: Godot zet het bij _ready weer aan)

func _enter_tree() -> void:
	all.append(self)

func _exit_tree() -> void:
	all.erase(self)

# dir = rijrichting (wereld). Geeft false als hij al lag.
func knock(dir: Vector3) -> bool:
	if down:
		return false
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.1:
		d = Vector3.FORWARD
	var local: Vector3 = global_transform.basis.inverse() * d.normalized()
	local.y = 0.0
	_axis = Vector3.UP.cross(local.normalized()).normalized()
	down = true
	Sfx.note(tag)
	_t = 0.0
	# alleen de botsvormen uit (bij opnieuw weer aan): de paal zelf zit in hetzelfde botsblok en moet mee omvallen
	for b in pivot.find_children("*", "CollisionShape3D", true, false):
		b.set_deferred("disabled", true)
	set_process(true)
	return true

# Tijdrit opnieuw: weer overeind.
func reset() -> void:
	if not down:
		return
	down = false
	_t = 0.0
	pivot.transform = Transform3D()
	for b in pivot.find_children("*", "CollisionShape3D", true, false):
		b.set_deferred("disabled", false)
	set_process(false)

func _process(delta: float) -> void:
	if not down:
		set_process(false)
		return
	_t = minf(FALL_TIME, _t + delta)
	var f: float = _t / FALL_TIME
	var a: float = f * f * deg_to_rad(FALL_ANGLE)
	var h := Vector3(0, hinge_y, 0)
	pivot.transform = Transform3D(Basis(), h) * Transform3D(Basis(_axis, a), Vector3.ZERO) * Transform3D(Basis(), -h)
	if _t >= FALL_TIME:
		set_process(false)
