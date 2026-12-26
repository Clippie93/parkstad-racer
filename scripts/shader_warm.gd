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
# Letters (22-12): op de iPhone kostte het eerste beeldje van het voorbereiden in de race ~2 s,
# vooral doordat elke letter op elke grootte voor het eerst getekend wordt. Het lettertype
# onthoudt getekende letters, dus dat kan ook hier al: 3D-teksten (plaatsnaamborden, borden,
# naambordjes) met dezelfde instellingen, en de schermteksten op elke grootte.
const TEXT_LIST := "res://data/prewarm_text.json"
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,:;-+!?'\"()/%€"
const LABEL_PROPS := ["font_size", "outline_size", "billboard", "no_depth_test", "double_sided",
	"fixed_size", "shaded", "alpha_cut", "texture_filter"]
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
var key := ""               # beeldstand waarvoor dit is (gezet door Game)
var low := false            # zoals Game.low_graphics() (gezet door Game)
var no_shadow := false      # Batterij sparen of beeld op Snel
var weak := false           # beeld op Snel (Game.weak_device)
var skip := 0               # zoveel stappen (letters) zijn al gedaan door een vorige keer
var texts := 0              # aantal stappen met letters (die komen eerst)
var total := 0
var t0 := 0
var known := {}             # soorten uit de lijst (plus wat een race er zelf bij vond)
var spent := 0              # ms bezig geweest, zonder de tijd in een race
var ms := -1                # hoe lang het duurde (-1: nog bezig of gestopt)

# Alleen voor tools/bake_prewarm.gd: de race schrijft elke shadersoort die hij voorbereidt op.
static var logging := false
static var logged: Array = []
static var logged_labels := {}   # instellingen (json) -> letters
static var logged_sizes: Array = []
static func record_label(l: Label3D) -> void:
	var props := {}
	for k in LABEL_PROPS:
		props[k] = l.get(k)
	var key := JSON.stringify(props)
	var have: String = logged_labels.get(key, "")
	for c in l.text:
		if not have.contains(c) and not CHARS.contains(c):
			have += c
	logged_labels[key] = have
static func record_size(fs: int) -> void:
	if not logged_sizes.has(fs):
		logged_sizes.append(fs)
static func text_list() -> Dictionary:
	var labels: Array = []
	for key in logged_labels:
		var e: Dictionary = JSON.parse_string(key)
		e["extra"] = logged_labels[key]
		labels.append(e)
	logged_sizes.sort()
	return {"labels": labels, "sizes": logged_sizes}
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
	# letters eerst: op de iPhone kosten die het meest (22-12: eerste beeldje 2,2 s als het menu
	# er nog niet aan toe was, 0,47 s als wel), en wie snel start heeft ze dan al
	todo = []
	if FileAccess.file_exists(TEXT_LIST):
		var tx = JSON.parse_string(FileAccess.get_file_as_string(TEXT_LIST))
		if tx is Dictionary:
			for e in tx.get("labels", []):
				todo.append({"label": e})
			for fs in tx.get("sizes", []):
				todo.append({"size": int(fs)})
	texts = todo.size()
	todo = todo.slice(mini(skip, texts))
	todo.append_array(data)
	for e in data:
		known[_key(e["m"], bool(e.get("multi", false)))] = true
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

# Alleen als je even niets doet (22-12): elke stap laat het menu even haperen (op de Mac 70-150
# ms per shader, op de iPhone meer), en dat voel je bij tikken, vegen of de muis bewegen. De
# browser kan shaders niet op de achtergrond voorbereiden, dus wachten we op een rustig moment.
const IDLE_MS := 700
var last_input := 0
func _input(event: InputEvent) -> void:
	if done:
		return
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventKey or event is InputEventJoypadButton \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3):
		last_input = Time.get_ticks_msec()

func _process(_delta: float) -> void:
	if done:
		return
	if Time.get_ticks_msec() - last_input < IDLE_MS:
		return
	if wait > 0:
		wait -= 1
		return
	if todo.is_empty():
		# alles is één keer getekend: niet meer tekenen, wel alles vasthouden
		stop()
		ms = spent
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.pkWarmKlaar = 1", true)   # voor tools/bake_shaders.mjs
		return
	# de browser vertaalt ze op dit moment tegelijk (web/shaders.js): pas tekenen als ze klaar
	# zijn, anders wacht het menu op elke shader apart
	if todo[0].has("m") and web_left() > 0 and Time.get_ticks_msec() - t0 < WEB_WAIT_MS:
		wait = 5
		return
	for i in PER_STEP:
		if todo.is_empty():
			break
		_add(todo.pop_front())
	wait = STEP_FRAMES

# Shaders die de browser nog tegelijk aan het vertalen is (zie web/shaders.js); 0 buiten de webversie.
const WEB_WAIT_MS := 20000
static func web_left() -> int:
	if not OS.has_feature("web"):
		return 0
	return int(JavaScriptBridge.eval("window.pkShaders ? window.pkShaders.over() : 0", true))

# Eén stap: letters of een vlakje met dit materiaal in het verborgen beeld zetten.
func _add(e: Dictionary) -> void:
	if e.has("label"):
		hold.add_child(_label3d(e["label"]))
		mats.append(e)
		return
	if e.has("size"):
		_label2d(int(e["size"]))
		mats.append(e)
		return
	var m: Material = make(e["m"])
	mats.append(m)
	if bool(e.get("multi", false)):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = bool(e["m"].get("vertex_color_use_as_albedo", false))
		mm.mesh = quad
		mm.instance_count = 1
		# zonder plek is een veelvoud leeg en wordt het nooit getekend (23-12: huizen,
		# muurschilderingen en bomen kwamen daardoor pas in de race aan de beurt)
		mm.set_instance_transform(0, Transform3D())
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		hold.add_child(mmi)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = m
		hold.add_child(mi)

# De rest op het laadscherm (23-12): wie op start drukt voordat het menu klaar was, keek anders
# tot 45 s naar een stilstaand scherm, omdat de browser dan alles in één beeldje klaarzet. Hier
# gaat het soort voor soort, met een balk die meeloopt. Alleen wat deze race nodig heeft
# (needed: [materiaal, veelvoud]); de rest doet het menu later. Op een snel apparaat gaan er
# meer tegelijk, zodat het geen tijd kost. tick(klaar, totaal) na elke stap.
const FAST_MS := 40
func finish_for(needed: Array, tick: Callable) -> void:
	if vp == null:
		return
	var want := {}
	for n in needed:
		var d = describe(n[0])
		if d != null:
			want[_key(d, n[1])] = {"m": JSON.parse_string(JSON.stringify(d)), "multi": n[1]}
	var own: Array = []
	var rest: Array = []
	for e in todo:
		if e.has("m") and not want.has(_key(e["m"], bool(e.get("multi", false)))):
			rest.append(e)
		else:
			own.append(e)
	# soorten die niet in de lijst staan (seizoen, nieuw): ook meteen, en één keer
	for k in want:
		if not known.has(k):
			known[k] = true
			own.append(want[k])
			total += 1
	if own.is_empty():
		return
	todo = rest
	var from := Time.get_ticks_msec()
	# eerst alles tegelijk laten vertalen; het tekenen daarna gaat dan vlot
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.pkShaders && window.pkShaders.nu()", true)
	var left := web_left()
	var first := left
	while left > 0 and Time.get_ticks_msec() - from < WEB_WAIT_MS:
		tick.call(first - left, first + own.size())
		await get_tree().process_frame
		if not is_inside_tree():
			return
		left = web_left()
	_draw(true)
	var i := 0
	var batch := 1
	while i < own.size():
		for b in batch:
			if i < own.size():
				_add(own[i])
				i += 1
		var t := Time.get_ticks_msec()
		await get_tree().process_frame
		tick.call(first + i, first + own.size())
		batch = mini(batch * 2, 8) if Time.get_ticks_msec() - t < FAST_MS else 1
	await get_tree().process_frame
	_draw(false)
	spent += Time.get_ticks_msec() - from
	if todo.is_empty():
		ms = spent

static func _key(d: Dictionary, multi: bool) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(d))) + str(multi)

func _draw(on: bool) -> void:
	var mode := SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if vp != null:
		vp.render_target_update_mode = mode
		hold.visible = on
	if not on and text_layer != null:
		text_layer.queue_free()
		text_layer = null

# Niet meer tekenen, wel alles vasthouden. Bij het starten van een race die al begint voor
# alles klaar is: de race bereidt de rest zelf voor. Wat nog niet gedaan is, blijft in todo
# staan; terug in het menu gaat resume() daarmee verder.
func stop() -> void:
	if done:
		return
	done = true
	spent += Time.get_ticks_msec() - t0
	_draw(false)

# Verder waar het gebleven was (23-12): wie snel op start drukte, had bij de tweede race nog
# bijna niets voorbereid (iPhone: 22 van de 46 stappen, tweede keer laden 7,4 s).
func resume() -> void:
	if not done or todo.is_empty() or vp == null:
		return
	done = false
	wait = 0
	t0 = Time.get_ticks_msec()
	_draw(true)

# Hoeveel letterstappen er al klaar zijn (die hangen niet af van de beeldstand).
func texts_done() -> int:
	return mini(skip + mats.size(), texts)

# Voor de statistiek van het laden: "menu 25/25 3100" (klaar, ms) of "menu 9/25 -" (race
# begon voordat het klaar was).
func status() -> String:
	# k40/2 = 40 shaders tegelijk klaargezet en gebruikt, 2 grote pasten niet; met een letter
	# erachter: niet klaargezet, en waarom (stand.let in web/shaders.js)
	var k := ""
	if OS.has_feature("web"):
		k = String(JavaScriptBridge.eval("window.pkShaders ? ' k' + pkShaders.stand.gebruikt + '/' + pkShaders.stand.mis + pkShaders.stand.let : ''", true))
	return "menu %d/%d %s%s" % [mats.size(), total, str(ms) if ms >= 0 else "-", k]

func _label3d(d: Dictionary) -> Label3D:
	var l := Label3D.new()
	for k in LABEL_PROPS:
		if d.has(k):
			var v = d[k]
			l.set(k, int(v) if v is float else v)
	l.pixel_size = 0.0002
	l.text = CHARS + String(d.get("extra", ""))
	return l

# schermtekst: bijna doorzichtig in een eigen laag; na het tekenen mag hij weg (de letters
# blijven in het lettertype)
var text_layer: CanvasLayer
func _label2d(fs: int) -> void:
	if text_layer == null:
		text_layer = CanvasLayer.new()
		text_layer.layer = -10
		add_child(text_layer)
	var t := Label.new()
	t.text = CHARS
	t.add_theme_font_size_override("font_size", fs)
	t.modulate = Color(1, 1, 1, 0.01)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_layer.add_child(t)
