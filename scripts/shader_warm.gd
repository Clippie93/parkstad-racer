extends Node
class_name ShaderWarm
# Shaders al in het menu voorbereiden (21-12). De eerste race na het openen van het spel liet op
# de iPhone ~5 s "shaders voorbereiden" zien (en ~1 s voor het eerste beeld): de browser
# vertaalt elke shadersoort één keer, en dat moet gebeuren voordat je rijdt. Terwijl je in het
# menu een stad kiest, tekent dit knooppunt in een klein verborgen beeld alle shadersoorten
# die in de races voorkomen (lijst: data/prewarm.json, gemaakt door tools/bake_prewarm.gd), met
# dezelfde zon, schaduwen en mist als in de race. De materialen blijven daarna bestaan (hangt
# onder Game), zodat de race dezelfde, al vertaalde shaders hergebruikt. Eén soort per paar
# beeldjes, zodat het menu niet lang blijft hangen. Komt een soort niet in de lijst voor, dan
# doet de race het zelf nog (zoals vroeger).
const LIST := "res://data/prewarm.json"
const Houses = preload("res://scripts/levels/houses.gd")
const PER_STEP := 1          # shadersoorten per stap
const STEP_FRAMES := 2       # beeldjes tussen twee stappen

var vp: SubViewport
var hold: Node3D
var todo: Array = []
var mats: Array = []          # vasthouden: zo blijven de vertaalde shaders bestaan
var wait := 0
var done := false
var quad: QuadMesh
var low := false            # zoals Game.low_graphics() (gezet door Game)
var no_shadow := false      # Batterij sparen of beeld op Snel
var weak := false           # beeld op Snel (Game.weak_device)
var total := 0
var t0 := 0
var ms := -1                # hoe lang het duurde (-1: nog bezig of gestopt)

# Alleen voor tools/bake_prewarm.gd: de race schrijft elke shadersoort die hij voorbereidt op.
static var logging := false
static var logged: Array = []
static func record(m: Material, multi: bool) -> void:
	var d = describe(m)
	if d == null:
		return
	var e := {"m": d, "multi": multi}
	if not logged.has(e):
		logged.append(e)

# Beschrijving van een materiaal: alleen wat de shader bepaalt (niet de kleur). null = niet
# na te maken (shader zonder bestand).
static func describe(m: Material) -> Variant:
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		if sh == null:
			return null
		if sh.resource_path != "":
			return {"shader": sh.resource_path}
		if m == Houses.material():
			return {"shader": "houses"}
		return null
	if not (m is BaseMaterial3D):
		return null
	var b := m as BaseMaterial3D
	return {"transparency": b.transparency, "shading_mode": b.shading_mode, "cull_mode": b.cull_mode,
		"emission_enabled": b.emission_enabled, "tex": b.albedo_texture != null,
		"uv1_triplanar": b.uv1_triplanar, "uv1_world_triplanar": b.uv1_world_triplanar,
		"vertex_color_use_as_albedo": b.vertex_color_use_as_albedo, "billboard_mode": b.billboard_mode,
		"texture_filter": b.texture_filter, "no_depth_test": b.no_depth_test, "blend_mode": b.blend_mode,
		"depth_draw_mode": b.depth_draw_mode, "diffuse_mode": b.diffuse_mode, "specular_mode": b.specular_mode,
		"disable_receive_shadows": b.disable_receive_shadows, "normal_enabled": b.normal_enabled,
		"grow": b.grow, "alpha_scissor_threshold": b.alpha_scissor_threshold}

static func make(d: Dictionary) -> Material:
	if d.has("shader"):
		if String(d["shader"]) == "houses":
			return Houses.material()
		var sm := ShaderMaterial.new()
		sm.shader = load(String(d["shader"]))
		return sm
	var m := StandardMaterial3D.new()
	for k in d:
		if k == "tex":
			continue
		var v = d[k]
		# JSON kent alleen kommagetallen: keuzelijsten (transparency e.d.) terug naar een geheel getal
		if v is float and k != "alpha_scissor_threshold" and typeof(m.get(k)) == TYPE_INT:
			v = int(v)
		m.set(k, v)
	if bool(d.get("tex", false)):
		var img := Image.create(4, 4, true, Image.FORMAT_RGBA8)
		img.fill(Color(0.6, 0.6, 0.6))
		img.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(img)
	return m

func _ready() -> void:
	if not FileAccess.file_exists(LIST):
		done = true
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	if not (data is Array):
		done = true
		return
	todo = data
	total = todo.size()
	t0 = Time.get_ticks_msec()
	vp = SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.scaling_3d_scale = RaceEnv.scale_3d(low, weak)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var scene := Node3D.new()
	vp.add_child(scene)
	for n in RaceEnv.nodes("", low, no_shadow):
		scene.add_child(n)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.current = true
	hold = Node3D.new()
	hold.position = Vector3(0, 0, -1.5)
	cam.add_child(hold)
	quad = QuadMesh.new()
	quad.size = Vector2(0.4, 0.4)

func _process(_delta: float) -> void:
	if done:
		return
	if wait > 0:
		wait -= 1
		return
	if todo.is_empty():
		# alles is één keer getekend: niet meer tekenen, wel alles vasthouden
		ms = Time.get_ticks_msec() - t0
		stop()
		return
	for i in PER_STEP:
		if todo.is_empty():
			break
		var e: Dictionary = todo.pop_front()
		var m: Material = make(e["m"])
		mats.append(m)
		if bool(e.get("multi", false)):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = bool(e["m"].get("vertex_color_use_as_albedo", false))
			mm.mesh = quad
			mm.instance_count = 1
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = m
			hold.add_child(mmi)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = m
			hold.add_child(mi)
	wait = STEP_FRAMES

# Niet meer tekenen, wel alles vasthouden. Bij het starten van een race die al begint voor
# alles klaar is: de race bereidt de rest zelf voor.
func stop() -> void:
	if done:
		return
	done = true
	todo.clear()
	if vp != null:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		hold.visible = false

# Voor de statistiek van het laden: "menu 25/25 3100" (klaar, ms) of "menu 9/25 -" (race
# begon voordat het klaar was).
func status() -> String:
	return "menu %d/%d %s" % [mats.size(), total, str(ms) if ms >= 0 else "-"]
