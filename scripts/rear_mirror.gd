extends Control
# Achteruitkijkspiegel bovenin het scherm (Instellingen > Spiegel). Een tweede camera net
# achter de auto kijkt naar achteren; het beeld wordt gespiegeld getoond, zoals een echte
# spiegel. Zuinig voor de telefoon: klein beeld en niet ver kijken. Elk beeldje bijgewerkt
# (om en om gaf ongelijke beeldjes: haperen), en tijdens het aftellen bekijkt de spiegel
# alle materialen een keer (race.gd _prewarm), anders haperde ronde 1 bij alles wat voor
# het eerst in de spiegel kwam.
const W := 360
const H := 96
const FAR := 130.0

var car: Node3D
var _vp: SubViewport
var _cam: Camera3D
var prewarm_view: Node3D = null    # tijdens het voorbereiden: hier naar kijken

func setup(c: Node3D) -> void:
	car = c

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W + 8, H + 8)
	size = custom_minimum_size
	var scale_px: float = 0.6 if Game.low_graphics() else 1.0
	_vp = SubViewport.new()
	_vp.size = Vector2i(int(W * scale_px), int(H * scale_px))
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# zelfde instellingen als het hoofdbeeld, zodat de voorbereide shaders ook hier passen
	_vp.msaa_3d = get_viewport().msaa_3d
	_vp.positional_shadow_atlas_size = get_viewport().positional_shadow_atlas_size
	# tekent het hoofdbeeld op een lagere 3D-resolutie (telefoon), dan gebruikt Godot andere
	# shadervarianten dan op schaal 1. Met een andere schaal dan 1 vraagt de spiegel geen tweede set
	# (24-12: een derde minder shaders, op de iPhone seconden bij de eerste rit). Iets erboven,
	# want eronder (0,99) wordt het spiegelbeeld wazig; het zijn maar weinig beeldpunten.
	if get_viewport().scaling_3d_scale < 0.999:
		_vp.scaling_3d_scale = 1.5
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.near = 0.3
	_cam.far = FAR
	_cam.current = true
	_vp.add_child(_cam)
	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.1, 0.9)
	sb.set_corner_radius_all(10)
	frame.add_theme_stylebox_override("panel", sb)
	frame.size = Vector2(W + 8, H + 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var tr := TextureRect.new()
	tr.texture = _vp.get_texture()
	tr.flip_h = true               # spiegelbeeld
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = Vector2(4, 4)
	tr.size = Vector2(W, H)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)

func _process(_delta: float) -> void:
	if prewarm_view != null and is_instance_valid(prewarm_view):
		_cam.global_transform = prewarm_view.global_transform.translated_local(Vector3(0, 0, 1.5))
		return
	if car == null or not is_instance_valid(car):
		return
	# vlak achter de auto, op dakhoogte, naar achteren kijkend (auto kijkt naar -Z)
	var b := Basis(Vector3.UP, car.global_rotation.y + PI)
	_cam.global_transform = Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-4.0)), car.global_position + Basis(Vector3.UP, car.global_rotation.y) * Vector3(0, 1.3, 2.3))
