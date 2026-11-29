extends AnimatableBody3D
# Spookauto van een andere speler (of van een tegenstander van de computer bij de host).
# Met `speed`, zodat de tegenstanders van de computer en de slipstream hem zien als een
# auto die rijdt (en niet als iets dat stilstaat).
#
# Botsen (keuze van de host): de spookauto heeft dan hetzelfde botsblok als een echte auto.
# Raak je hem, dan krijg jij de helft van de duw (zie car.gd); de andere speler botst op
# zijn eigen scherm tegen jouw spookauto en krijgt daar zijn helft. Zo voelt het voor
# allebei als een botsing tussen twee auto's, zonder dat iemand de ander op afstand bestuurt.
var speed := 0.0
var net_vel := Vector3.ZERO      # snelheid zoals de speler hem doorgaf (voor de botsing)
var _solid_from := 0             # na een sprong (reset, terug op de weg) even niet botsen

func _init() -> void:
	sync_to_physics = false
	collision_layer = 0
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.85, 1.25, 3.85)   # zelfde blok als ArcadeCar
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.6
	add_child(cs)

# Na een sprong van de spookauto (reset met R, opnieuw geplaatst) een seconde doorzichtig,
# anders kan hij midden in je auto verschijnen en je wegschieten.
func jumped() -> void:
	_solid_from = Time.get_ticks_msec() + 1000

func set_solid(on: bool) -> void:
	var want: int = 1 if on and visible and Time.get_ticks_msec() >= _solid_from else 0
	if collision_layer != want:
		collision_layer = want
