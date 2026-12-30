extends Node3D
# Racescène voor één gemeente-level, à la A2 Racer: aftellen, de klok loopt af,
# elk checkpoint geeft extra tijd, verkeer in beide richtingen, medaille bij de finish.
# Vrij rijden (Game.free_ride): dezelfde stad, maar zonder tegenstanders, checkpoints,
# klok of geld. De HUD toont de eerstvolgende bezienswaardigheid.
const PadNav = preload("res://scripts/pad_nav.gd")
const ScreenFit = preload("res://scripts/screen_fit.gd")
const Kit = preload("res://scripts/build_kit.gd")
const Xmas = preload("res://scripts/xmas.gd")
const SantaSleigh = preload("res://scripts/santa_sleigh.gd")
const Fireworks = preload("res://scripts/fireworks.gd")
const TrafficCar = preload("res://scripts/traffic_car.gd")
const MotoRider = preload("res://scripts/moto_rider.gd")
const Share = preload("res://scripts/share.gd")
const NetGhosts = preload("res://scripts/net_ghosts.gd")
var net_ghosts: Node = null
const RivalDriver = preload("res://scripts/rival_driver.gd")
const Police = preload("res://scripts/police.gd")
const DutchStreets = preload("res://scripts/levels/dutch_streets.gd")
var streets = null   # zebrapaden, borden enz. (o.a. voor tests: streets.zebra_s)
const Sfx = preload("res://scripts/sfx.gd")
const CarAudio = preload("res://scripts/car_audio.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const RearMirror = preload("res://scripts/rear_mirror.gd")
const FreeGoals = preload("res://scripts/free_goals.gd")
var goals = null       # vrij rijden: de doelen van deze stad (free_goals.gd)
const StaticMerge = preload("res://scripts/static_merge.gd")
const Breakaway = preload("res://scripts/levels/breakaway.gd")
const SpeedCamera = preload("res://scripts/speed_camera.gd")
const Ghost = preload("res://scripts/ghost.gd")
const CornerCompare = preload("res://scripts/corner_compare.gd")
const SpeedGraph = preload("res://scripts/speed_graph.gd")

# De 7 tegenstanders: naam, kleur en niveau (fractie van de ideale snelheid).
# [naam, lak, niveau, model, strepen, startnummer]
const RIVALS := [
	["Sjef", Color("1f5fae"), 0.985, "coupe", Color("f4f4ee"), 2],
	["Mia", Color("f2c230"), 0.97, "hatch", Color("1a1a1a"), 3],
	["Jo", Color("2e8b57"), 0.955, "sedan", Color("f2c230"), 4],
	["Truus", Color("e07b28"), 0.94, "coupe", Color("1a1a1a"), 5],
	["Bert", Color("7a3fa0"), 0.925, "sedan", Color("f4f4ee"), 6],
	["Ilse", Color("e8e6e0"), 0.91, "hatch", Color("1f5fae"), 7],
	["Kevin", Color("0f7c84"), 0.89, "coupe", Color("e2363c"), 8],
]
const PLAYER_NAME := "Jij"
const GRID_CLEAR := 200.0   # meter vóór de startgrid zonder meerijdend verkeer (rondje)
const PLAYER_SLOT := 6        # startplek van de speler (0 = pole position)
const LEVEL_BOOST := 0.025    # tegenstanders per level 2,5% sterker (acceleratie, grip, remmen)
# Topsnelheid groeit minder hard per level (1,75% i.p.v. 2,5%) (25-11, jouw testrit): in de finale reden ze
# anders ~195 km/u tegen 166 km/u van de startauto, op de lange rechte stukken van de
# Buitenring niet bij te houden. Ze worden vooral sterker in de bochten.
const LEVEL_BOOST_SPEED := 0.0175
const SPEED_MARGIN := [0.02, 0.06]   # Makkelijk/Normaal: hoogstens zoveel sneller dan jouw topsnelheid
# Moeilijkheid (Makkelijk, Normaal, Moeilijk): niveau en auto van de tegenstanders, en de
# tijdslimiet per stuk. Normaal is na jouw testritten iets sneller gezet (ze waren te traag).
const DIFF_SKILL := [0.93, 1.015, 1.052]
const DIFF_CAR := [0.97, 1.0, 1.04]
# Tegenstanders groeien deels mee met jouw auto: van elk voordeel t.o.v. de startauto
# (snelheid, acceleratie, grip, remmen) krijgen zij dit deel ook. Een dure auto blijft
# sneller, maar wint niet meer vanzelf.
# Hoeveel van het voordeel van jouw auto (gekochte auto en upgrades) de tegenstanders
# ook krijgen. Moeilijk = alles: daar blijft het even zwaar wat je ook koopt (jouw keuze,
# 25-11); op Normaal en Makkelijk maken upgrades het merkbaar makkelijker.
# Normaal 0,5 -> 0,75 (22-12): met de Buitenring R won je in Heerlen met 30 s voorsprong.
# Voor wie in de startauto rijdt (nieuwe spelers) verandert dit niets.
const DIFF_CATCHUP := [0.3, 0.75, 1.0]
# Inhaalhulp per moeilijkheid: maximale extra topsnelheid/acceleratie voor een tegenstander
# die achter jou ligt. Op Moeilijk kan een level dit verhogen (level.hard_catch_up).
const CATCH_UP := [0.0, 0.0, 0.0]
const HARD_SLIP_PASS_SPEED := 6.6  # m/s boven de topsnelheid van een rivaal bij volle slipstream
const HARD_SLIP_EXIT_FADE := 3.0   # slipstreamsterkte per seconde na uitsturen
const HARD_SLIP_COAST := 1.05     # m/s² afbouw van de opgebouwde snelheid bij vol gas
# Geld: prijzengeld per plaats (fractie van het levelbedrag), flitspaal-bonus en boetes.
const PRIZE_BASE := 1000
const PRIZE_PER_LEVEL := 400
const PRIZE_SHARE := [1.0, 0.6, 0.4, 0.25, 0.15, 0.1, 0.05, 0.05]
const CAMERA_BONUS := 250
# Prijzengeld-factor per moeilijkheid (Makkelijk, Normaal, Moeilijk).
const PRIZE_DIFF := [0.6, 1.0, 1.5]
# Geflitst worden kost geen geld meer (25-11, zoals in de meeste racegames): het gevolg is
# dat de politie achter je aan komt. Alleen aangehouden worden kost een boete.
# Vangnet: boetes kunnen nooit meer dan dit deel van wat je in een race verdient opeten,
# zodat goed rijden altijd iets oplevert.
const FINE_CAP := 0.5
# Boetes groeien mee met het level (Heerlen de helft, finale volledig), net als het
# prijzengeld. En je raakt in een race nooit meer kwijt dan je die race verdient: je
# spaargeld blijft altijd veilig (zie _payout).

const GOLD_FACTOR := 1.06    # goud: binnen 6% van de ideale rit
const SILVER_FACTOR := 1.20  # zilver: binnen 20%
const LAUNCH := 2.4          # tijdverlies door de staande start (optrekken tot topsnelheid duurt ~5 s)
const PROFILE_STEP := 2.0
const OFF_ROAD_MARGIN := 3.0 # stoep telt nog als weg
const OFF_GRIP := 0.55
const OFF_SPEED := 0.5
const START_S := 14.0

enum State { COUNTDOWN, RACING, FINISHED, TIME_UP }

var level
var free := false             # vrij rijden
var trial := false            # tijdrit: alleen jij, geen verkeer of politie, geen tijdslimiet of geld
var snel_cams: Array = []     # flitsen verplicht: [flitser, s, minimum km/u, gewaarschuwd, gepasseerd]
var testing := false         # testrit van een (komende) uitdaging: telt nergens mee
var daily := {}               # dagelijkse uitdaging (een tijdrit met een auto en draai van de dag), anders {}
var twist := ""               # draai van de dag (zie Game.DAILY_TWISTS)
var penalty := 0.0            # strafseconden van de draai (zitten al in elapsed)
var sloop_count := 0          # sloopkogel: zoveel palen omgereden
var splits: Array = []        # tussentijden (s) bij elk checkpoint, ook over de rondes heen
var chase_ref: Array = []     # tijdrit: tussentijden om tegen te rijden (s)
var chase_name := ""          # "4. Kees" of "je record"
var chase_time := 0.0         # eindtijd daarvan
var chase_ghost := ""         # spookrit op de weg (Ghost.encode), of ""
var ghost_name := ""          # van wie die spookrit is (kan je record zijn als de ander er geen heeft)
var chase_num := 0            # startnummer op de spookauto
var ghost: Node3D = null      # de spookauto (ghost.gd)
var ghost_rec: Array = []     # deze rit, voor je eigen spookauto bij een record
var _rec_next := 0.0
# vorig beeldje bij het opnemen: [klok, plek, richting], of [] aan het begin
var _rec_prev: Array = []
var landmark_i := -1          # vrij rijden: laatst gepasseerde bezienswaardigheid
var world: Node3D
var car: ArcadeCar
var state := State.COUNTDOWN
var countdown := 3.5
var last_beep := 0
# Strafseconden in een race (22-12, in plaats van de tijdslimiet): komen bij je eindtijd, zoals
# in de Formule 1. Zitten niet in elapsed (bij samen racen is dat de klok van de server).
var race_penalty := 0.0
var rider_hits := 0           # fietsers, scooters en motorrijders aangereden deze race
var cash_clean := 0           # bonus Netjes gereden
var elapsed := 0.0
var next_cp := 0
var lap := 1
var laps := 1
var cp_s: Array[float] = []
const CP_LEAD := 70.0      # zoveel meter vóór de bezienswaardigheid staat de checkpointpoort
var cp_nodes: Array[Node3D] = []
var gold_time := 0.0
var ideal_time := 0.0
var profile := PackedFloat32Array()
var near_i := 0
var silver_time := 0.0
var rivals: Array = []        # RivalDriver per tegenstander
var traffic: Array = []
var player_lap := 0           # keer over de finishlijn (voor de stand)
var player_s := 0.0
var finish_order: Array = []  # namen in volgorde van finishen
var race_pos := 8
var ref_car: ArcadeCar        # referentieauto van het level (ideale rit, tegenstanders)
var cash_cameras := 0
var cash_fines := 0
var cash_red := 0          # bonus voor door rood rijden
var cash_escape := 0       # bonus voor ontsnappen aan de politie
var police = null          # actieve politie-eenheid (police.gd) of null
var police_spare: ArcadeCar = null   # alvast gebouwde politieauto, onzichtbaar en stil
var police_cool := 0.0     # na een achtervolging even geen nieuwe
var radio_label: Label
var radio_timer := 0.0
var late_start := false     # samen racen: pas na GO klaar met laden
var paid := false
var tick_clock := 0.0          # tijdrit: tijd na GO in stapjes van de natuurkunde (spookauto, opname)
var race_clock := 0.0          # loopt door na jouw finish, voor de tijden van de anderen
var result_cells: Array = []    # [positie, naam, tijd]-labels van de uitslag
# Flitsklassement (eindscherm): hoogste geflitste snelheid per coureur, en wie welke
# flitspaal heeft gesloopt.
var flits := {}                 # naam -> [km/u, plek]
var flits_measured := {}        # naam -> hoogste gemeten km/u (ook als niet te hard)
var flits_sloop: Array = []     # [plek, naam]
var flits_cells: Array = []
var flits_box: Control
var results_box: Control
var result_timer := 0.0

# HUD
var speed_gauge: SpeedGauge
var time_label: Label
var elapsed_label: Label
var cp_label: Label
var big_label: Label
var big_timer := 0.0
var panel: PanelContainer
var touch_ui: CanvasLayer = null   # aanraakknoppen (weg zolang het paneel in beeld is)
var panel_box: VBoxContainer
var pause_open := false
var pos_label: Label
# Mini-leaderboard rechtsboven: de coureur voor je, jijzelf en de coureur achter je, met
# het verschil in seconden. Daarvoor onthouden we per coureur elke GAP_STEP meter wanneer
# hij daar was (race_clock): het verschil met de auto voor je is hoe lang geleden hij op
# jouw plek reed, met de auto achter je hoe lang geleden jij op zijn plek was.
const GAP_STEP := 2.0
var gap_hist := {}          # naam -> [tijden per GAP_STEP, laatste index, vorige afstand, vorige tijd]
var board_timer := 0.0
var board: PanelContainer
var board_rows: Array = []  # [[pos, naam, verschil, achtergrond], ...]
var info_box: PanelContainer

var loading := true
var start_xf := Transform3D()   # startplek van de speler (tijdrit opnieuw)
signal loaded

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ev_load_t0 = Time.get_ticks_msec()
	# voorbereiden in het menu: hoe ver was het (statistiek), en stoppen (de race doet de rest)
	Game.warm_shaders()      # past bij de beeldstand van nu, ook als het menu nog niets deed
	if Game.shader_warm != null:
		_ev_steps = Game.shader_warm.status()
		Game.shader_warm.stop()
	free = Game.free_ride
	trial = Game.time_trial and not free
	daily = Game.daily if trial else {}
	twist = String(daily.get("twist", ""))
	testing = bool(daily.get("test", false))
	var info: Dictionary = Game.current_level()
	# laadscherm: eerst tonen, dan pas het level opbouwen (dat duurt op een telefoon even)
	var screen := _loading_screen(info)
	var bar: LoadingRoad = screen.get_meta("bar")
	_road = bar
	# is er nog veel klaar te zetten? dan duurt dat het langst, dus krijgt het de meeste balk
	# (zie _warm_rest); tot die tijd de wereld niet tekenen, anders gebeurt alles in één beeldje
	var cold: bool = Game.shader_warm != null and not Game.shader_warm.todo.is_empty() and String(Game.daily.get("twist", "") if Game.time_trial else "") != "nacht"
	if cold:
		_bar_part = 0.3
		get_viewport().disable_3d = true
	Game.web_stage("laden: %s, level bouwen" % info["name"])
	Game.web_ride(Game.current_ride())
	await _loaded_step(bar, 0.04)
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	_environment()
	level = load(String(info["script"])).new()
	world.add_child(level)
	level.build()
	_ev_mark("bouwen")
	Game.web_stage("laden: %s, straten" % info["name"])
	await _loaded_step(bar, 0.55)
	_ev_mark("wacht1")
	streets = DutchStreets.new()
	streets.build(level, self)
	level.finish_streetscape()
	_ev_mark("straten")
	Game.web_stage("laden: %s, auto en checkpoints" % info["name"])
	await _loaded_step(bar, 0.7)
	_ev_mark("wacht2")
	_car()
	_checkpoints()
	if Xmas.active():
		Xmas.decorate(level, cp_s)
	if Xmas.eve(String(daily.get("date", ""))):
		var sl := SantaSleigh.new()
		sl.setup(self)
		world.add_child(sl)
	if Xmas.newyear(String(daily.get("date", ""))):
		var fw := Fireworks.new()
		fw.name = "Vuurwerk"
		world.add_child(fw)
		fw.setup(self)
	if level.has_method("solid_trees"):
		level.solid_trees()
	if level.get("lamps") != null:
		level.lamps.glow = {"avond": 1, "nacht": 2}.get(twist, 0)
		level.lamps.finish()
		level.lamps.race = self
	StaticMerge.merge(level)
	_cull_details(level)
	_ev_mark("auto")
	Game.web_stage("laden: %s, verkeer" % info["name"])
	await _loaded_step(bar, 0.85)
	_ev_mark("wacht3")
	_traffic()
	_build_police_spare()
	_hud()
	_radio_preload()
	# samen racen: eigen auto versturen en de anderen als spookauto tonen
	if Game.in_room():
		net_ghosts = NetGhosts.new()
		net_ghosts.name = "NetGhosts"
		add_child(net_ghosts)
		net_ghosts.setup(self)
	_ev_mark("verkeer")
	# regen/sneeuw en koplampen vóór het voorbereiden, zodat hun shaders al klaarstaan
	if not daily.is_empty():
		_weather()
		if twist == "nacht":
			_headlights()
		if twist == "snel":
			_snel_setup()
	Game.web_stage("laden: %s, shaders voorbereiden" % info["name"])
	var prewarm_t0 := Time.get_ticks_msec()
	if cold:
		await _warm_rest(screen)
		get_viewport().disable_3d = false
	await _prewarm()
	_ev_prewarm_ms = Time.get_ticks_msec() - prewarm_t0
	if Game.mp_active() and net_ghosts != null:
		world.process_mode = Node.PROCESS_MODE_DISABLED
		net_ghosts.mp_loaded()
	_bar_part = 1.0
	await _loaded_step(bar, 1.0)
	_road = null
	screen.queue_free()
	loading = false
	_ev_load_ms = Time.get_ticks_msec() - _ev_load_t0
	_ev_mark("klaar")
	Game.races_opened += 1
	_ev_nth = Game.races_opened
	Game.web_stage("%s: %s" % ["vrij rijden" if free else ("tijdrit" if trial else "race"), info["name"]])
	if trial:
		_load_chase()
	if not daily.is_empty():
		car.bumped.connect(_daily_bump)
		car.scraped.connect(_daily_bump)
	if free:
		state = State.RACING
		car.controls_enabled = true
		goals = FreeGoals.new()
		goals.name = "FreeGoals"
		add_child(goals)
		goals.setup(self)
		_race_event_start()
		_big(String(Game.current_level()["name"]).to_upper(), 1.6, Color("f3df68"))
	loaded.emit()

# Wat het menu nog niet voorbereid had, soort voor soort op het laadscherm (zie
# ShaderWarm.finish_for). De uitleg komt pas in beeld als het echt even duurt.
var _bar_part := 0.6         # deel van de weg voor het bouwen (de rest: shaders en rondvlucht)
var _road: LoadingRoad = null   # laadbalk, zolang het laadscherm er is
func _warm_rest(screen: CanvasLayer) -> void:
	var bar: LoadingRoad = screen.get_meta("bar")
	var hint: Label = screen.get_meta("hint")
	var mv: SubViewport = mirror._vp if mirror != null else null
	if mv != null:
		mv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var t0 := Time.get_ticks_msec()
	await Game.shader_warm.finish_for(_surface_mats(), func(n: int, all: int):
		bar.progress = lerpf(_bar_part, 0.85, float(n) / float(all))
		if Time.get_ticks_msec() - t0 > 700:
			hint.text = "De eerste keer duurt het laden wat langer... %d van %d" % [n, all])
	if mv != null:
		mv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_ev_mark("eerst")

# Alle materialen in de wereld en van je auto: [materiaal, als veelvoud getekend].
func _surface_mats() -> Array:
	var out: Array = []
	var geo: Array[Node] = world.find_children("*", "GeometryInstance3D", true, false)
	if car != null and not world.is_ancestor_of(car):
		geo.append_array(car.find_children("*", "GeometryInstance3D", true, false))
	for g in geo:
		var multi: bool = g is MultiMeshInstance3D
		var mesh: Mesh = null
		if multi:
			mesh = g.multimesh.mesh if g.multimesh != null else null
		elif g is MeshInstance3D:
			mesh = g.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D:
				m = (g as MeshInstance3D).get_active_material(i)
			if m == null:
				m = mesh.surface_get_material(i)
			if m != null:
				out.append([m, multi])
	return out

func _loaded_step(bar: LoadingRoad, f: float) -> void:
	bar.progress = maxf(bar.progress, f * _bar_part)
	# twee frames wachten, zodat het laadscherm echt getekend is voor het volgende zware stuk
	await get_tree().process_frame
	await get_tree().process_frame

# Eenvoudig laadscherm in de stijl van het menu: titel, levelnaam en een voortgangsbalk.
func _loading_screen(info: Dictionary) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("111723")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	layer.add_child(box)
	var title := Label.new()
	title.text = "PARKSTAD RACER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("f3df68"))
	box.add_child(title)
	var name_l := Label.new()
	name_l.text = String(info["name"])
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 26)
	name_l.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(name_l)
	# de laadbalk is een weg waar je eigen auto overheen rijdt (zie loading_road.gd)
	var bar := LoadingRoad.new()
	var car_id: String = String(daily.get("car", "john")) if trial else Game.selected_car()
	if Game.mp_active() and String(Game.mp.get("rule", "")) == "equal":
		car_id = "john"
	var look: Dictionary = Game.Catalog.car(car_id)
	bar.style = String(look["style"])
	bar.body = Game.car_paint(car_id)
	bar.stripe = look["stripe"]
	bar.number = Game.race_number()
	bar.xmas = Xmas.active()
	for stop in String(info.get("sub", "")).split(">", false):
		bar.stops.append(stop.strip_edges())
	box.add_child(bar)
	var hint := Label.new()
	hint.text = "Laden..."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color("9aa3ab"))
	box.add_child(hint)
	layer.set_meta("bar", bar)
	layer.set_meta("hint", hint)
	return layer

# ---------------------------------------------------------------- opbouw
func _environment() -> void:
	for n in RaceEnv.nodes(twist, Game.low_graphics(), Game.battery_saver() or Game.weak_device()):
		world.add_child(n)
	if Game.low_graphics():
		# telefoon: schaduwen alleen dichtbij, in één laag, en 3D op een lagere resolutie
		# (de knoppen en teksten blijven scherp)
		get_viewport().scaling_3d_scale = RaceEnv.scale_3d(true, Game.weak_device())
		# kleinere schaduwkaart (standaard 4096x4096): op 90 m schaduwafstand zie je het
		# verschil niet, en het scheelt de telefoon elk beeldje veel tekenwerk
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	else:
		get_viewport().scaling_3d_scale = 1.0
		RenderingServer.directional_shadow_atlas_set_size(4096, true)


# Nacht: koplampen van jouw auto (één echt licht, schuin naar de weg voor je).
func _headlights() -> void:
	var l := SpotLight3D.new()
	l.name = "Koplampen"
	l.position = Vector3(0, 1.0, -1.9)
	l.rotation_degrees = Vector3(-9, 0, 0)
	l.light_color = Color("fff3dc")
	l.light_energy = 6.0
	l.spot_range = 55.0
	l.spot_angle = 34.0
	l.spot_attenuation = 0.8
	l.shadow_enabled = false
	car.add_child(l)
	# lichtbundel op de weg (plat vlak dat licht optelt, net als de vlekken onder de palen)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.82, 1.0))
	g.set_color(1, Color(0, 0, 0, 1.0))
	g.add_point(0.5, Color(0.42, 0.40, 0.34, 1.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.6)     # helderst een stuk voor de auto, naar alle randen uitlopend
	t.fill_to = Vector2(0.5, 0.1)
	t.width = 64
	t.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = t
	m.albedo_color = Color(0.7, 0.7, 0.7)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 1
	var beam := MeshInstance3D.new()
	beam.name = "Lichtbundel"
	var pm := PlaneMesh.new()
	pm.size = Vector2(9, 26)
	beam.mesh = pm
	beam.material_override = m
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 0.08, -14.5)
	car.add_child(beam)

# Regen of sneeuw: deeltjes rond de auto (in de wereld, zodat je erdoorheen rijdt).
func _weather() -> void:
	if twist != "regen" and twist != "sneeuw":
		return
	var snow: bool = twist == "sneeuw"
	var p := CPUParticles3D.new()
	p.name = "Weer"
	p.local_coords = false
	p.amount = (900 if snow else 900) / (2 if Game.low_graphics() else 1)
	p.lifetime = 2.6 if snow else 0.9
	p.preprocess = p.lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(28, 2, 34)
	p.position = Vector3(0, 13, -14)
	p.direction = Vector3(0.15, -1, 0)
	p.spread = 8.0 if snow else 2.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 3.5 if snow else 20.0
	p.initial_velocity_max = 5.5 if snow else 26.0
	var q := QuadMesh.new()
	q.size = Vector2(0.15, 0.15) if snow else Vector2(0.03, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.95) if snow else Color(0.82, 0.88, 0.96, 0.6)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if snow else BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(p)
	weather_p = p

# Het weer valt in een vak rond de auto, maar blijft in de wereld hangen. Bij hoge snelheid
# rij je onder vallende sneeuw uit voordat die beneden is (22-12: "de sneeuw gaat weg als je
# hard rijdt"). Daarom schuift het vak naar voren: zo ver als je rijdt in de halve valtijd.
var weather_p: CPUParticles3D = null
func _weather_follow() -> void:
	if weather_p == null:
		return
	var v: float = maxf(0.0, -(car.global_transform.basis.inverse() * car.velocity).z)
	weather_p.position.z = -14.0 - v * weather_p.lifetime * 0.5

# Kleine dingen (paaltjes, borden, bloembakken, ramen) hoeven in de verte niet getekend te
# worden: dat scheelt de grafische chip duizenden tekenopdrachten per frame. Hoe kleiner, hoe
# eerder ze wegvallen; heel kleine dingen werpen ook geen schaduw. Bewegende dingen in de
# groep "keep_far" (zoals de AWACS) blijven altijd zichtbaar.
func _cull_details(root: Node) -> void:
	var f: float = (0.55 if Game.weak_device() else 0.7) if Game.low_graphics() else 1.0
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		if g is MultiMeshInstance3D or g.visibility_range_end > 0.0 or _keep_far(g):
			continue
		var box: AABB = g.global_transform * g.get_aabb()
		var size: float = box.size.length()
		if size < 2.0:
			g.visibility_range_end = 160.0 * f
		elif size < 8.0:
			g.visibility_range_end = 320.0 * f
		elif size < 25.0:
			g.visibility_range_end = 650.0 * f
		if size < 1.2:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _keep_far(n: Node) -> bool:
	while n != null:
		if n.is_in_group("keep_far"):
			return true
		n = n.get_parent()
	return false

# Voorbereiden tijdens het aftellen, zodat het spel later niet even hapert als iets voor het
# eerst gebeurt (vooral op een telefoon in de browser):
# - alle geluiden worden nu al opgebouwd en één keer onhoorbaar afgespeeld (sirene,
#   portofoon, flits, botsing ...);
# - elk soort oppervlak wordt één keer piepklein vlak voor de camera getekend, ook met een
#   lamp erbij (zwaailicht, flitser) en als 'veelvoud' (bomen), zodat de grafische chip die
#   tekeninstructies al klaar heeft;
# - alle letters van de borden en schermteksten worden alvast in het lettertype-geheugen gezet.
const PREWARM_SOUNDS := ["screech", "beep", "go", "bump", "crash", "coin", "flash", "checkpoint", "lap", "finish", "fail", "siren", "radio_open", "radio_close", "click"]
const PREWARM_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,:;-+!?'\"()/%€"

func _prewarm() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var nodes: Array[Node] = []
	# geluiden
	for n in PREWARM_SOUNDS:
		var p := AudioStreamPlayer.new()
		p.stream = Sfx.get_stream(n)
		p.volume_db = -80.0
		p.bus = "SFX"
		add_child(p)
		p.play()
		nodes.append(p)
	# oppervlakken: één per soort shader, gewoon en als veelvoud
	var hold := Node3D.new()
	hold.name = "Prewarm"
	hold.position = Vector3(0, 0, -1.5)
	cam.add_child(hold)
	nodes.append(hold)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.0005, 0.0005)
	var seen := {}
	var lens := StandardMaterial3D.new()
	lens.emission_enabled = true
	lens.emission = Color("3a7bff")
	lens.emission_energy_multiplier = 4.0
	var extra: Array = [lens, Kit.mat(Color.WHITE, 1.0), Kit.two_sided_mat(Color.WHITE)]
	for m in extra:
		_prewarm_mat(hold, quad, m, false, seen)
		_prewarm_mat(hold, quad, m, true, seen)
	var label_chars := {}
	var geo: Array[Node] = world.find_children("*", "GeometryInstance3D", true, false)
	if car != null and not world.is_ancestor_of(car):
		geo.append_array(car.find_children("*", "GeometryInstance3D", true, false))
	for g in geo:
		if g is Label3D:
			if ShaderWarm.logging:
				ShaderWarm.record_label(g)
			var key := "%d|%d" % [g.font_size, g.outline_size]
			label_chars[key] = String(label_chars.get(key, "")) + g.text
	for sm_ in _surface_mats():
		_prewarm_mat(hold, quad, sm_[0], sm_[1], seen)
	# 3D-teksten: per lettergrootte alle letters die erin voorkomen plus het alfabet
	for key in label_chars:
		var parts: PackedStringArray = String(key).split("|")
		var l := Label3D.new()
		l.font_size = int(parts[0])
		l.outline_size = int(parts[1])
		l.pixel_size = 0.000001
		l.text = PREWARM_CHARS + String(label_chars[key]).substr(0, 400)
		hold.add_child(l)
	# samen racen: het naambordje boven de spookauto's (met alle namen in de kamer)
	if Game.in_room():
		var names := ""
		for id in Game.net().players:
			names += String(Game.net().players[id])
		for r in RIVALS:
			names += String(r[0])
		var nl: Label3D = NetGhosts.name_label(PREWARM_CHARS + names, Color.WHITE)
		nl.pixel_size = 0.000001
		hold.add_child(nl)
	# bandenrook (eigen shader, ontstaat pas bij de eerste slip), heel klein vlak voor de camera
	if car != null:
		var sm: CPUParticles3D = car.smoke_sample()
		sm.scale = Vector3.ONE * 0.001
		hold.add_child(sm)
	# oud en nieuw: de vonkjes van het vuurwerk (en de knal)
	if Xmas.newyear(String(daily.get("date", ""))):
		var fws: CPUParticles3D = Fireworks.sample(twist in ["avond", "nacht"])
		fws.scale = Vector3.ONE * 0.001
		hold.add_child(fws)
		var fwp := AudioStreamPlayer.new()
		fwp.stream = Sfx.get_stream("vuurwerk")
		fwp.volume_db = -80.0
		fwp.bus = "SFX"
		add_child(fwp)
		fwp.play()
		nodes.append(fwp)
	# 's nachts: ook een spotlamp (zoals de koplampen), anders zet de browser die pas onderweg klaar
	if twist == "nacht":
		var spot := SpotLight3D.new()
		spot.position = Vector3(0, 0, 0.5)
		spot.spot_range = 2.0
		spot.light_energy = 0.05
		hold.add_child(spot)
	# schermteksten: alle letters op elke gebruikte grootte, bijna doorzichtig
	var sizes := {}
	var text_layer := CanvasLayer.new()
	add_child(text_layer)
	nodes.append(text_layer)
	for lbl in find_children("*", "Label", true, false):
		var fs: int = (lbl as Label).get_theme_font_size("font_size")
		if not sizes.has(fs):
			sizes[fs] = true
			if ShaderWarm.logging:
				ShaderWarm.record_size(fs)
			var t := Label.new()
			t.text = PREWARM_CHARS
			t.add_theme_font_size_override("font_size", fs)
			t.modulate = Color(1, 1, 1, 0.01)
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text_layer.add_child(t)
	# statistiek: het voorbereiden in stukjes (klaarzetten = alles hierboven, vlak1 = het eerste
	# beeldje met alle vlakjes, letters en geluiden, vlak2-4, dan de rondvlucht)
	_ev_mark("klaarzetten")
	# de spiegel tekent met een eigen camera: die laat ik ook even naar alles kijken
	if mirror != null:
		mirror.prewarm_view = hold
	for i in 4:
		await get_tree().process_frame
		if i == 0:
			_ev_mark("vlak1")
	_ev_mark("vlak2-4")
	if mirror != null:
		mirror.prewarm_view = null
	for n in nodes:
		if is_instance_valid(n):
			n.queue_free()
	await _prewarm_flyover(cam)
	_ev_mark("vlucht")

# Rondvlucht tijdens het laden: een losse camera springt in stappen over de route en tekent
# elke plek één keer, met de spiegel mee. Zo komt alles wat je onderweg ziet (met de echte
# verlichting, op afstand, doorzichtig glas ...) al een keer in beeld voor de start. Zonder
# dit haperde ronde 1 op de iPhone nog op een paar plekken (Heerlen, rond het Pancratiusplein),
# omdat de browser daar pas een shader klaarzette. 13 tot 20 beeldjes, achter het laadscherm.
# Was 25 tot 40 (stap 100 m); gehalveerd 22-12 nu alle shadersoorten al in het menu en met de
# vlakjes hierboven klaarstaan: op de iPhone kostte de rondvlucht ~3 s (zo'n 65 ms per beeldje).
# Haperingen in ronde 1 terug in de haperlog? Dan weer 100 / 40.
const FLYOVER_MIN_STEP := 200.0
const FLYOVER_MAX_FRAMES := 20

func _prewarm_flyover(back_to: Camera3D) -> void:
	var r = level.route
	if r == null or r.length < 1.0:
		return
	var fly := Camera3D.new()
	fly.fov = back_to.fov
	fly.near = back_to.near
	fly.far = back_to.far
	world.add_child(fly)
	fly.current = true
	if mirror != null:
		mirror.prewarm_view = fly
	var step: float = maxf(FLYOVER_MIN_STEP, r.length / float(FLYOVER_MAX_FRAMES))
	var s := 0.0
	var worst := 0
	var last := Time.get_ticks_msec()
	while s < r.length:
		var p: Vector3 = r.pos_at(s) + Vector3(0, 2.6, 0)
		var ahead: Vector3 = r.pos_at(fposmod(s + 60.0, r.length) if r.closed else minf(s + 60.0, r.length)) + Vector3(0, 1.5, 0)
		if (ahead - p).length() > 1.0:
			fly.look_at_from_position(p, ahead, Vector3.UP)
		# het volgende beeldje wordt vanaf deze plek getekend (frame_post_draw komt zonder
		# scherm of met de pagina op de achtergrond nooit, dan zou het laden blijven hangen)
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		worst = maxi(worst, now - last)
		last = now
		s += step
		if _road != null:
			_road.progress = maxf(_road.progress, lerpf(0.85, 1.0, minf(s / r.length, 1.0)))
	# statistiek: het traagste beeldje van de rondvlucht (veel trager dan gemiddeld = daar werd
	# nog iets klaargezet). Geen aparte stap: zit al in "vlucht".
	_ev_steps += ", traagste beeld %d" % worst
	if mirror != null:
		mirror.prewarm_view = null
	back_to.current = true
	fly.queue_free()

func _prewarm_mat(hold: Node3D, quad: QuadMesh, m: Material, multi: bool, seen: Dictionary) -> void:
	# zelfde shader = zelfde tekeninstructies, dus één keer per shader is genoeg
	var shader: Variant = m.get_rid()
	if m is ShaderMaterial:
		shader = (m as ShaderMaterial).shader
	elif m is BaseMaterial3D:
		# de shader van een standaardmateriaal hangt af van deze eigenschappen, niet van kleur
		var b := m as BaseMaterial3D
		shader = [b.transparency, b.shading_mode, b.cull_mode, b.emission_enabled,
			b.albedo_texture != null, b.uv1_triplanar, b.uv1_world_triplanar,
			b.vertex_color_use_as_albedo, b.billboard_mode, b.texture_filter,
			b.no_depth_test, b.blend_mode, b.depth_draw_mode, b.diffuse_mode,
			b.specular_mode, b.disable_receive_shadows, b.normal_enabled, b.grow, b.alpha_scissor_threshold]
	var key := "%s|%s" % [shader, multi]
	if seen.has(key):
		return
	seen[key] = true
	if ShaderWarm.logging:
		ShaderWarm.record(m, multi)
	if multi:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())   # anders is het leeg en wordt het niet getekend
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		hold.add_child(mmi)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = m
		hold.add_child(mi)

# Grond onder de hele route, met gaten waar het level een verlaagd stuk heeft (pits): het
# vlak wordt dan in een raster van blokken gesneden en de cellen in een gat vallen weg.
func _ground(area: Rect2) -> void:
	var pits: Array = level.pits
	var xs: Array = [area.position.x, area.end.x]
	var zs: Array = [area.position.y, area.end.y]
	for p in pits:
		xs.append_array([p.position.x, p.end.x])
		zs.append_array([p.position.y, p.end.y])
	xs.sort()
	zs.sort()
	for i in range(xs.size() - 1):
		for j in range(zs.size() - 1):
			var w: float = xs[i + 1] - xs[i]
			var d: float = zs[j + 1] - zs[j]
			if w < 0.01 or d < 0.01:
				continue
			var c := Vector2(xs[i] + w * 0.5, zs[j] + d * 0.5)
			var hole := false
			for p in pits:
				if p.has_point(c):
					hole = true
			if not hole:
				Kit.box(world, "Ground", Vector3(c.x, -0.35, c.y), Vector3(w, 0.7, d), Color("5d7659"), true)

# Geblokte finishlijn: twee rijen wit-zwarte vakjes over de volle breedte van de rijbaan
# (bij de Buitenring over elke rijbaan apart, niet over de middenberm). Eerst was hij 14 m
# breed en vielen de zwarte vakjes weg tegen het asfalt.
func _finish_line(node: Node3D) -> void:
	var hw: float = float(level.road_hw)
	var spans: Array = [[-hw, -1.3], [1.3, hw]] if level.dual else [[-hw, hw]]
	var sq := 0.75
	var t_white: Array = []
	var t_black: Array = []
	for sp in spans:
		var a: float = sp[0]
		var b: float = sp[1]
		var n: int = maxi(2, int(round((b - a) / sq)))
		var w: float = (b - a) / float(n)
		for row in range(2):
			for k in range(n):
				var x0: float = a + float(k) * w
				var z0: float = -sq + float(row) * sq
				var dst: Array = t_white if (k + row) % 2 == 0 else t_black
				Kit._quad(dst, Vector3(x0, 0.06, z0), Vector3(x0 + w, 0.06, z0), Vector3(x0 + w, 0.06, z0 + sq), Vector3(x0, 0.06, z0 + sq))
	for pair in [[t_white, Color("f2f2ee")], [t_black, Color("0c0c0e")]]:
		var mi := MeshInstance3D.new()
		mi.name = "Finish line"
		mi.mesh = Kit._mesh_from(pair[0], Kit._two_sided(pair[1]))
		node.add_child(mi)

func _checkpoints() -> void:
	var r = level.route
	# grond onder de hele route
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for p in r.points:
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	var mid: Vector3 = (lo + hi) * 0.5
	_ground(Rect2(mid.x - (hi.x - lo.x + 600) * 0.5, mid.z - (hi.z - lo.z + 600) * 0.5, hi.x - lo.x + 600, hi.z - lo.z + 600))

	var count: int = level.checkpoints.size()
	for i in range(count):
		var def: Dictionary = level.checkpoints[i]
		var s: float = r.closest_s(def["at"])
		# de poort staat een stukje vóór de bezienswaardigheid: eerst zie je de naam, dan
		# het gebouw (de finish blijft op de lijn)
		if i < count - 1:
			var prev_s: float = cp_s[i - 1] if i > 0 else 0.0
			s = maxf(s - CP_LEAD, prev_s + 20.0) if s - CP_LEAD > 0.0 else s
		cp_s.append(s)
		if free:
			continue
		var is_finish: bool = i == count - 1
		var node := Node3D.new()
		node.name = "Checkpoint_%d" % (i + 1)
		node.transform = Transform3D(r.basis_at(s), r.pos_at(s))
		world.add_child(node)
		var col := Color("dc4741") if is_finish else Color("e6bd48")
		var half: float = float(level.road_hw) + 2.0
		for x in [-half, half]:
			Kit.box(node, "Post", Vector3(x, 3.2, 0), Vector3(0.6, 6.4, 0.6), col)
		Kit.box(node, "Beam", Vector3(0, 6.6, 0), Vector3(half * 2.0 + 0.6, 1.4, 0.5), col)
		var title: String = String(def["name"])   # de finish heet al "START / FINISH"
		var l := Kit.label(node, title, Vector3(0, 6.6, 0.3), 0.012, Color("1a1a1a"), 80)
		l.modulate = Color("1a1a1a") if not is_finish else Color.WHITE
		if is_finish:
			_finish_line(node)
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(half * 2.0 + 8.0, 8, 5)
		cs.shape = shape
		cs.position.y = 3.0
		area.add_child(cs)
		node.add_child(area)
		area.body_entered.connect(_on_checkpoint.bind(i))
		cp_nodes.append(node)
	if free:
		return
	# Medailles (tijdrit) volgen uit een ideale rit: overal zo hard als de bochten (grip van
	# de auto) toelaten, met optrekken en remmen ertussen. Geen verkeer. (Tot 22-12 ook een
	# tijdslimiet per checkpoint in een race; beginners vielen daardoor al voor het eerste
	# checkpoint af.)
	_ideal_profile(r)
	laps = (2 if twist == "rondes" else 1) if trial else int(level.laps)   # tijdrit: overal één ronde
	ideal_time = _leg_time(START_S, cp_s[count - 1]) + LAUNCH
	if laps > 1:
		ideal_time += float(laps - 1) * _leg_time(0.0, r.length)
	gold_time = snappedf(ideal_time * GOLD_FACTOR, 0.5)
	silver_time = snappedf(ideal_time * SILVER_FACTOR, 0.5)

# Ideaal snelheidsprofiel langs de route (elke PROFILE_STEP meter).
func _ideal_profile(r) -> void:
	if ref_car == null:
		ref_car = ArcadeCar.new()
		_apply_stats(ref_car, _rival_stats())
	profile = profile_for(ref_car, r)

# Snelheidsprofiel (m/s per PROFILE_STEP) voor een auto met deze rijwaarden: bochtsnelheid
# uit de grip, optrekken en remmen ervoor en erna. Ook voor de politie, die met jouw auto
# meegroeit en dus zijn eigen profiel heeft.
func profile_for(c: ArcadeCar, r) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n: int = int(r.length / PROFILE_STEP)
	out.resize(n)
	for i in range(n):
		out[i] = c.corner_speed(r.curvature(float(i) * PROFILE_STEP))
	var b: float = c.braking
	var passes: int = 2 if r.closed else 1
	for _p in range(passes):
		for i in range(1, n + (n if r.closed else 0)):
			var cur: int = i % n
			var pre: int = (i - 1) % n
			out[cur] = minf(out[cur], sqrt(out[pre] * out[pre] + 2.0 * c.accel_at(out[pre]) * PROFILE_STEP))
		for i in range(n - 2 + (n if r.closed else 0), -1, -1):
			var cur: int = i % n
			var nxt: int = (i + 1) % n
			out[cur] = minf(out[cur], sqrt(out[nxt] * out[nxt] + 2.0 * b * PROFILE_STEP))
	return out

# Ideale tijd om van s0 vooruit naar s1 te rijden (rondt af over de finish op een rondje).
func _leg_time(s0: float, s1: float) -> float:
	var r = level.route
	var dist: float = s1 - s0
	if dist <= 0.0:
		dist += r.length
	var n: int = profile.size()
	var t := 0.0
	var d := 0.0
	while d < dist:
		var i: int = posmod(int((s0 + d) / PROFILE_STEP), n)
		t += PROFILE_STEP / maxf(profile[i], 1.0)
		d += PROFILE_STEP
	return t

func _exit_tree() -> void:
	if ref_car != null:
		ref_car.free()
	# weggegaan tijdens de race (menu, opnieuw, garage)
	if _ev_started and not _ev_ended:
		_race_event("quit", 0)

# Statistieken: start en afloop van elke race (anoniem, alleen in de webversie).
var _ev_started := false
var _ev_ended := false
var _ev_load_t0 := 0
var _ev_load_ms := 0
var _ev_prewarm_ms := 0
var _ev_steps := ""            # "bouwen 812, wacht1 40, ..." : ms per laadstap
var _ev_step_t := -1
var _ev_nth := 0               # hoeveelste race sinds het spel geopend is (1 = koude start, nog niets in de cache)
var _ev_frames := 0
var _ev_frame_time := 0.0
var _ev_slow := 0              # beeldjes trager dan 50 ms (haperingen)

# Haperingen opsporen: een beeldje van meer dan HITCH seconden komt in de log (te zien in
# een probleemrapport) en in de statistiek bij race_end, met de plek op de route en wat er
# in de seconde ervoor gebeurde (geluiden, lantaarnpaal, politie, portofoon ...).
const HITCH := 0.1
var _hitches: Array = []

# Geheugen van het spel in de browser (MB), of 0 buiten de browser. Groeit dat, dan
# kopieert de browser al het geheugen naar een groter blok: op een telefoon kan dat
# een hapering geven die niets met het spel zelf te maken heeft.
var _heap_t := 0.0
var _heap_last := 0
func _heap_mb() -> int:
	if not OS.has_feature("web"):
		return 0
	var v = JavaScriptBridge.eval("(typeof engine!=='undefined'&&engine.rtenv&&engine.rtenv.HEAP8)?engine.rtenv.HEAP8.length:0", true)
	return int(v) / 1048576 if v != null else 0

func _hitch(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var what: Array = []
	var heap := _heap_mb()
	if _heap_last > 0 and heap > _heap_last:
		what.append("geheugen %d>%d MB" % [_heap_last, heap])
	if heap > 0:
		_heap_last = heap
	for e in Sfx.recent:
		if now - int(e[0]) <= 1000 + int(delta * 1000.0) and not what.has(e[1]):
			what.append(e[1])
	var where := "%.0f m r%d" % [player_s, lap]
	var line := "%d ms bij %s: %s" % [int(delta * 1000.0), where, ", ".join(what) if not what.is_empty() else "-"]
	push_warning("HAPERING " + line)
	_hitches.append("%d@%.0f:%s" % [int(delta * 1000.0), player_s, "/".join(what).left(40)])

func _ev_mark(step: String) -> void:
	var now := Time.get_ticks_msec()
	var from := _ev_load_t0 if _ev_step_t < 0 else _ev_step_t
	_ev_steps += ("" if _ev_steps == "" else ", ") + "%s %d" % [step, now - from]
	_ev_step_t = now

func _race_event_start() -> void:
	_ev_started = true
	Game.web_event("race_start", {"lvl": String(Game.current_level()["id"]), "mode": _ev_mode(),
		"diff": Game.difficulty(), "car": "john" if (Game.mp_active() and String(Game.mp.get("rule", "")) == "equal") else Game.selected_car(),
		"n": 1 + rivals.size() + (net_ghosts.rows().size() if net_ghosts != null else 0),
		"load_ms": _ev_load_ms, "prewarm_ms": _ev_prewarm_ms, "steps": _ev_steps, "nth": _ev_nth, "gpu": RenderingServer.get_video_adapter_name().substr(0, 60),
		"gfx": Game.graphics_mode() + ("" if Game.graphics_mode() != "auto" else ":" + Game.gfx_level())})

func _race_event(res: String, pos: int) -> void:
	if not _ev_started or _ev_ended:
		return
	_ev_ended = true
	Game.auto_gfx_feedback(_ev_frames, 100.0 * _ev_slow / maxf(1.0, float(_ev_frames)))
	Game.web_event("race_end", {"lvl": String(Game.current_level()["id"]), "mode": _ev_mode(), "diff": Game.difficulty(),
		"res": res, "pos": pos, "secs": snappedf(elapsed + race_penalty, 0.01), "cp": next_cp + (lap - 1) * cp_s.size(),
		"fps": snappedf(_ev_frames / _ev_frame_time, 0.1) if _ev_frame_time > 1.0 else 0.0,
		"slow": snappedf(100.0 * _ev_slow / _ev_frames, 0.01) if _ev_frames > 0 else 0.0,
		"steps": " ".join(_hitches).left(200),
		"gpu": RenderingServer.get_video_adapter_name().substr(0, 60)})

# Van de map gevallen (door de grond gezakt of ergens vanaf): na een halve seconde ver onder
# de weg terug naar het laatste checkpoint, zoals met R. De plek gaat mee in de statistiek,
# zodat we kunnen zien waar het gebeurt.
const FALL_DEPTH := 8.0
var mirror = null    # achteruitkijkspiegel (rear_mirror.gd), als die aan staat
var _fall_t := 0.0
func _fall_check(delta: float) -> void:
	if car == null or level == null:
		return
	var road_y: float = level.route.pos_at(player_s).y
	if car.global_position.y < road_y - FALL_DEPTH:
		_fall_t += delta
		if _fall_t > 0.5:
			_fall_t = 0.0
			var p: Vector3 = car.global_position
			Game.web_event("fell", {"lvl": String(Game.current_level()["id"]), "mode": _ev_mode(),
				"s": snappedf(player_s, 1.0), "x": snappedf(p.x, 0.1), "y": snappedf(p.y, 0.1), "z": snappedf(p.z, 0.1)})
			print("van de map gevallen bij s=%.0f (%.1f, %.1f, %.1f)" % [player_s, p.x, p.y, p.z])
			car.respawn()
	else:
		_fall_t = 0.0
	var r = level.route
	for d in rivals:
		if d.car.global_position.y < r.pos_at(d.s).y - FALL_DEPTH:
			d.car.start_transform = Transform3D(r.basis_at(d.s), r.pos_at(d.s) + r.right_at(d.s) * float(level.traffic_lanes[0]) + Vector3(0, 0.3, 0))
			d.car.reset_to_start()

func _ev_mode() -> String:
	return "free" if free else ("mp" if Game.mp_active() else ("trial" if trial else "race"))

# Jouw auto uit de garage: model, kleur en rijwaarden inclusief upgrades.
func _apply_player_car(c: ArcadeCar) -> void:
	var id: String = Game.selected_car()
	var info: Dictionary = Game.Catalog.car(id)
	c.car_style = String(info["style"])
	c.body_color = Game.car_paint(id)
	c.stripe_color = info["stripe"]
	# je eigen startnummer (Profiel); samen racen zien de anderen het ook op jouw auto
	c.race_number = Game.race_number()
	c.offroad = float(info.get("offroad", 0.0))
	if trial:
		# tijdrit: voor iedereen dezelfde auto, de John Hatchback zonder upgrades (eerlijke
		# ranglijst), in de lak die jij hem in de garage gaf. Dagelijkse uitdaging: de auto van de dag.
		var cid: String = String(daily.get("car", "john"))
		var j: Dictionary = Game.Catalog.car(cid)
		c.body_color = Game.car_paint(cid)
		c.no_handbrake = twist == "handrem" or twist == "rem"
		c.no_brake = twist == "rem"
		c.mirror_steer = twist == "omgekeerd"
		c.offroad = float(j.get("offroad", 0.0))
		c.car_style = String(j["style"])
		c.stripe_color = j["stripe"]
		_apply_stats(c, j)
		c.grip *= {"regen": 0.68, "sneeuw": 0.52}.get(twist, 1.0)
		return
	if Game.mp_active() and String(Game.mp["rule"]) == "equal":
		# samen racen met gelijke auto's: de John Hatchback zonder upgrades, in je eigen kleur
		var john: Dictionary = Game.Catalog.car("john")
		c.body_color = Game.mp_paint()          # gekozen in de kamer
		c.car_style = String(john["style"])
		c.stripe_color = john["stripe"]
		c.offroad = 0.0
		_apply_stats(c, john)
		return
	_apply_stats(c, Game.car_stats(id))

func _apply_stats(c: ArcadeCar, st: Dictionary) -> void:
	c.max_forward_speed = float(st["speed"])
	c.acceleration = float(st["accel"])
	c.grip = float(st["grip"])
	c.braking = float(st["brake"])

# Tegenstanders: de startauto, per level iets sterker, plus een deel van het voordeel
# van jouw auto (DIFF_CATCHUP).
# Niveau van de tegenstanders van de computer: je eigen moeilijkheid, of bij samen racen
# wat de host in de kamer koos.
func ai_diff() -> int:
	if Game.mp_active():
		return clampi(int(Game.mp.get("ai", 0)) - 1, 0, 2)
	return Game.difficulty()

# Hoe ver de voorste speler is (voor de inhaalhulp van de tegenstanders): jij, of bij samen
# racen de voorste van de spelers.
func lead_progress() -> float:
	var p: float = player_progress()
	if net_ghosts != null:
		for row in net_ghosts.rows():
			if not row.get("ai", false) and not row.get("gone", false):
				p = maxf(p, float(row["progress"]))
	return p

func _rival_stats() -> Dictionary:
	var base: Dictionary = Game.Catalog.CARS[0]
	var mine: Dictionary = Game.car_stats(Game.selected_car())
	if Game.mp_active() and String(Game.mp["rule"]) == "equal":
		mine = base   # samen racen met gelijke auto's: iedereen de startauto zonder upgrades
	var share: float = DIFF_CATCHUP[ai_diff()]
	var hard: float = float(level.hard_boost) if ai_diff() == 2 and level != null else 1.0
	var out := {}
	for k in ["speed", "accel", "grip", "brake"]:
		var boost: float = LEVEL_BOOST_SPEED if k == "speed" else LEVEL_BOOST
		var f: float = (1.0 + boost * float(Game.current_index)) * DIFF_CAR[ai_diff()] * hard
		var extra: float = maxf(float(mine[k]) - float(base[k]), 0.0)
		out[k] = float(base[k]) * f + extra * share
	# Makkelijk en Normaal: op de rechte stukken nooit (veel) sneller dan jouw auto, anders
	# rijdt een koploper in de finale (lange rechte stukken) onbereikbaar weg met de
	# startauto (jouw test, 25-11). In bochten blijven ze sterker (grip, acceleratie, remmen).
	if ai_diff() < 2:
		out["speed"] = minf(float(out["speed"]), float(mine["speed"]) * (1.0 + SPEED_MARGIN[ai_diff()]))
	return out

# Startopstelling: 4 rijen van 2, de speler op PLAYER_SLOT, de tegenstanders ervoor/ernaast.
func _car() -> void:
	var r = level.route
	var lanes: Array = level.traffic_lanes
	var grid_lanes: Array = [float(lanes[0]), -float(lanes[0])] if lanes.size() == 1 else [float(lanes[0]), float(lanes[1])]
	var rival_i := 0
	var used_numbers: Array = []
	var rival_stats := _rival_stats()
	var hard_race := _hard_slip()
	for slot in range(8):
		var row: int = slot / 2
		var s: float = START_S + float(3 - row) * 10.0
		var l: float = grid_lanes[slot % 2] if slot % 2 == 0 else grid_lanes[1]
		var xf := Transform3D(r.basis_at(s), r.pos_at(s) + r.right_at(s) * l + Vector3(0, 0.16, 0))
		if slot == _my_slot():
			car = ArcadeCar.new()
			car.name = "PlayerCar"
			_apply_player_car(car)
			if hard_race:
				var pass_speed := float(rival_stats["speed"]) + HARD_SLIP_PASS_SPEED
				car.slipstream_top_bonus = maxf(car.SLIP_TOP, pass_speed / car.max_forward_speed - 1.0)
				car.slipstream_coast = HARD_SLIP_COAST
			car.transform = xf
			start_xf = xf
			car.controls_enabled = false
			world.add_child(car)
			car.add_child(CarAudio.new())
			player_s = s
			continue
		if free or trial:
			continue
		# samen racen: de spelers staan vooraan; de host zet de lege plekken vol met
		# tegenstanders van de computer (als dat in de kamer is gekozen) en stuurt ze door
		if Game.mp_active() and (slot < (Game.mp["grid"] as Array).size() or not Game.net().is_host() or int(Game.mp.get("ai", 0)) == 0):
			continue
		var info: Array = RIVALS[rival_i]
		rival_i += 1
		var rc := ArcadeCar.new()
		rc.name = "Rival_%s" % info[0]
		rc.ai = true
		rc.body_color = info[1]
		rc.car_style = info[3]
		rc.stripe_color = info[4]
		# hun vaste nummer, behalve als jij dat nummer hebt gekozen: dan het eerste vrije
		# (samen racen kan een ander nog hetzelfde nummer hebben, dat mag)
		var num: int = info[5]
		while num == Game.race_number() or used_numbers.has(num):
			num = num % 99 + 1
		used_numbers.append(num)
		rc.race_number = num
		_apply_stats(rc, rival_stats)
		rc.transform = xf
		rc.controls_enabled = false
		world.add_child(rc)
		rc.add_child(CarAudio.new())
		var d := RivalDriver.new()
		d.name = "Driver"
		d.driver_name = info[0]
		d.skill = float(info[2]) * DIFF_SKILL[ai_diff()]
		rc.add_child(d)
		# eerste strook = waar hij normaal rijdt. Op een gewone weg is dat altijd rechts;
		# de linkerstrook (tegenrijbaan) is alleen om in te halen.
		var own: Array = [float(lanes[0]), -float(lanes[0])] if lanes.size() == 1 else ([l] + lanes.filter(func(x): return absf(float(x) - l) > 0.5))
		d.setup(self, rc, l, own)
		rivals.append(d)

# Startplek: normaal PLAYER_SLOT; samen racen: op volgorde van spelernummer vooraan.
func _my_slot() -> int:
	if Game.mp_active():
		return maxi(0, (Game.mp["grid"] as Array).find(Game.net().my_id))
	return PLAYER_SLOT

# Slipstream: rij je 3 tot 45 m achter een auto die dezelfde kant op gaat (racer,
# politie of verkeer), dan bouw je slipstream op: dichterbij = sterker. Geldt voor jou en
# de tegenstanders. Bij uitsturen op Moeilijk valt het voordeel snel weg, terwijl
# de opgebouwde snelheid de speler nog tijd geeft om de inhaalactie af te maken.
const SLIP_RANGE := 45.0

# De extra sterke slipstream van Moeilijk is er om de (opgevoerde) tegenstanders bij te
# kunnen houden. Bij samen racen zijn er geen tegenstanders van de computer, en hun
# snelheid werd berekend uit je eigen garage-auto: met gelijke auto's ging de John
# Hatchback (166 km/u) achter iemand aan opeens 260.
func _hard_slip() -> bool:
	return Game.difficulty() == 2 and not free and not trial and not Game.mp_active()
func _slipstream(delta: float) -> void:
	var racers: Array = [car]
	for d in rivals:
		racers.append(d.car)
	if police != null and is_instance_valid(police.car):
		racers.append(police.car)
	var others: Array = obstacles()
	var at := PackedVector3Array()
	for b in others:
		at.append(b.global_position if is_instance_valid(b) else Vector3.INF)
	var hard_race := _hard_slip()
	for a in racers:
		var target := 0.0
		var va: float = absf(a.drive_speed)
		if va > 15.0:
			var fwd: Vector3 = -a.global_transform.basis.z
			var right: Vector3 = a.global_transform.basis.x
			var here: Vector3 = a.global_position
			for i in at.size():
				if here.distance_squared_to(at[i]) > (SLIP_RANGE + 5.0) * (SLIP_RANGE + 5.0):
					continue      # te ver weg, wat hij ook doet
				var b = others[i]
				if b == a:
					continue
				# alleen achter iets dat dezelfde kant op rijdt
				if (-b.global_transform.basis.z).dot(fwd) < 0.8:
					continue
				var rel: Vector3 = at[i] - here
				var ahead: float = rel.dot(fwd)
				if ahead < 3.0 or ahead > SLIP_RANGE or absf(rel.dot(right)) > 2.0:
					continue
				target = maxf(target, 1.0 - (ahead - 3.0) / (SLIP_RANGE - 3.0) * 0.5)
		var fade := HARD_SLIP_EXIT_FADE if a == car and hard_race and target == 0.0 else 0.3
		a.slipstream = move_toward(a.slipstream, target, (1.5 if target > a.slipstream else fade) * delta)

func player_progress() -> float:
	return float(player_lap) * level.route.length + player_s

func catch_up_boost() -> float:
	var k: float = CATCH_UP[ai_diff()]
	if ai_diff() == 2:
		k = maxf(k, float(level.hard_catch_up))
	return k

# Eén lijst per natuurkundestap: elke tegenstander vraagt hem een paar keer per stap op.
var _obst: Array = []
var _obst_tick := -1
func obstacles() -> Array:
	var tick := Engine.get_physics_frames()
	if tick != _obst_tick:
		_obst_tick = tick
		_obst = _all_obstacles()
	return _obst

func _all_obstacles() -> Array:
	var out: Array = [car]
	for d in rivals:
		out.append(d.car)
	out.append_array(traffic)
	if police != null and is_instance_valid(police.car):
		out.append(police.car)
	# samen racen: de andere spelers en de tegenstanders van de host (spookauto's)
	if net_ghosts != null:
		out.append_array(net_ghosts.cars())
	return out

# Waar een tegenstander als gefinisht telt: zijn midden op dezelfde plek als het jouwe op
# het moment dat jouw auto de finishpoort raakt (poort 2,5 m diep, auto 1,9 m voor het midden).
func finish_s() -> float:
	return cp_s[cp_s.size() - 1] - 4.4 if cp_s.size() > 0 else level.route.length

func on_rival_finished(d) -> void:
	finish_order.append(d.driver_name)
	if net_ghosts != null:
		net_ghosts.send_ai_finish(d)

func _gap_record(n: String, prog: float) -> void:
	if not gap_hist.has(n):
		var arr := PackedFloat32Array()
		arr.resize(int(level.route.length * float(laps + 1) / GAP_STEP) + 8)
		arr.fill(-1.0)
		# alles tot de startplek telt als 'gepasseerd bij de start' (startgrid)
		var i0: int = clampi(int(floor(prog / GAP_STEP)), -1, arr.size() - 1)
		for i in range(0, i0 + 1):
			arr[i] = race_clock
		gap_hist[n] = [arr, i0, prog, race_clock]
		return
	var h: Array = gap_hist[n]
	var arr: PackedFloat32Array = h[0]
	var last: int = h[1]
	var p0: float = h[2]
	var t0: float = h[3]
	var idx: int = mini(int(floor(prog / GAP_STEP)), arr.size() - 1)
	if idx > last and prog > p0:
		# precies het moment waarop hij elke grens passeerde (tussen de twee frames in)
		for i in range(maxi(last + 1, 0), idx + 1):
			var b: float = float(i) * GAP_STEP
			var f: float = clampf((b - p0) / (prog - p0), 0.0, 1.0)
			arr[i] = lerpf(t0, race_clock, f)
		h[0] = arr
		h[1] = idx
	h[2] = prog
	h[3] = race_clock

# Hoe laat was coureur n op afstand prog? (-1 = nog niet), tussen twee grenzen in geschat.
func _gap_time(n: String, prog: float) -> float:
	if not gap_hist.has(n):
		return -1.0
	var arr: PackedFloat32Array = gap_hist[n][0]
	var idx: int = int(floor(prog / GAP_STEP))
	if idx < 0 or idx + 1 >= arr.size() or arr[idx] < 0.0:
		return -1.0
	if arr[idx + 1] < 0.0:
		return arr[idx]
	var f: float = prog / GAP_STEP - float(idx)
	return lerpf(arr[idx], arr[idx + 1], f)

# Stand: gefinishte coureurs in volgorde, daarna de rest op afgelegde afstand.
func standings() -> Array:
	var rows: Array = []
	for d in rivals:
		rows.append({"name": d.driver_name, "progress": d.progress(), "finished": d.finished, "time": d.finish_time, "lap": d.lap, "start": d.start_progress})
	var me_done: bool = state == State.FINISHED
	rows.append({"name": PLAYER_NAME, "progress": float(player_lap) * level.route.length + player_s,
		"finished": me_done, "time": elapsed + race_penalty, "lap": player_lap, "start": START_S})
	if net_ghosts != null:
		rows.append_array(net_ghosts.rows())
	# Strafseconden: ben je binnen, dan telt je tijd plus straf. Wie dan nog rijdt, heeft de
	# eindtijd die bij jouw finish is vastgezet (zie _lock_results).
	if me_done:
		for r in rows:
			if locked_times.has(r["name"]):
				r["finished"] = true
				r["time"] = locked_times[r["name"]]
	rows.sort_custom(func(a, b):
		var ta: float = float(a["time"]) if a["finished"] else -1.0
		var tb: float = float(b["time"]) if b["finished"] else -1.0
		if ta >= 0.0 and tb >= 0.0:
			# op tijd (overal dezelfde klok, bij samen racen die van de server); de berichten
			# van wie finishte komen niet altijd in die volgorde binnen
			if ta != tb:
				return ta < tb
			return finish_order.find(a["name"]) < finish_order.find(b["name"])
		if (ta >= 0.0) != (tb >= 0.0):
			return ta >= 0.0
		if a.get("gone", false) != b.get("gone", false):
			return b.get("gone", false)   # wie weg is onderaan
		return a["progress"] > b["progress"])
	return rows

func _traffic() -> void:
	if trial and not twist in ["verkeer", "netjes"]:
		return        # tijdrit: geen verkeer (fietsers op het fietspad blijven)
	var r = level.route
	var end_s: float = level.traffic_end_s()
	var rng := RandomNumberGenerator.new()
	rng.seed = level.seed_value + 99
	# geen bijna-zwarte auto's: die vallen weg tegen het asfalt
	var colors := [Color("2f5d8a"), Color("e8e6e0"), Color("8a1c2b"), Color("8c9196"), Color("a33a2f"), Color("3f6b45"), Color("d9b44a")]
	# met 7 tegenstanders op de weg minder verkeer, anders staat alles vast
	var n: int = int(ceil(float(level.traffic_cars) * (1.0 if free else (2.2 if twist == "verkeer" else (1.0 if twist == "netjes" else 0.5)))))
	if twist == "verkeer":
		n = mini(n, 45)     # spitsuur: druk, maar de Buitenring (30 x 2,2) niet boven wat al soepel liep
	for i in range(n):
		var against: bool = i % 2 == 1
		# meerijdend verkeer pas een eind voor de start, zodat je het inhaalt
		var s: float = lerpf(120.0, end_s - 20.0, (float(i) + rng.randf() * 0.6) / float(n))
		if r.closed:
			# meerijdend verkeer niet vlak achter de startgrid: dat zou tijdens het aftellen
			# door de stilstaande auto's heen rijden. Tegenliggers mogen overal.
			var span: float = r.length - (0.0 if against else 60.0 + GRID_CLEAR)
			s = fposmod(START_S + 60.0 + span * (float(i) + rng.randf() * 0.6) / float(n), r.length)
		var t := TrafficCar.new()
		t.name = "Traffic_%d" % i
		world.add_child(t)
		traffic.append(t)
		t.lane = float(level.traffic_lanes[(i / 2) % level.traffic_lanes.size()])
		# op een gescheiden weg rijdt de linkerstrook duidelijk sneller (18-22 tegen 10-14 m/s),
		# zodat twee verkeersauto's niet lang naast elkaar blijven rijden
		var v: float = rng.randf_range(10.0, 14.0) + (8.0 if t.lane > 5.0 else 0.0)
		t.setup(r, s, end_s, v, against, colors[rng.randi_range(0, colors.size() - 1)], rng.randf() < 0.2, rng.randi_range(0, 99))
	# af en toe een scooter of motor tussen het verkeer (in de bebouwde kom vaker een
	# scooter). Eigen rng, zodat de verkeersauto's hetzelfde blijven.
	var mrng := RandomNumberGenerator.new()
	mrng.seed = level.seed_value + 4242
	var nm: int = maxi(1, int(ceil(float(n) / 4.0)))
	var paints := [Color("e8e6e0"), Color("b8242a"), Color("9fd3bf"), Color("1d1e21"), Color("e0b43a"), Color("6fa8d8"), Color("e06a1e"), Color("2f5d8a"), Color("3f7a3a")]
	for i in range(nm):
		var against: bool = i % 2 == 0
		var s: float = lerpf(160.0, end_s - 30.0, (float(i) + 0.3 + mrng.randf() * 0.4) / float(nm))
		if r.closed:
			var span: float = r.length - (0.0 if against else 60.0 + GRID_CLEAR)
			s = fposmod(START_S + 60.0 + span * (float(i) + 0.3 + mrng.randf() * 0.4) / float(nm), r.length)
		var kind: String = "scooter" if level.is_town(s) and mrng.randf() < 0.7 else "motor"
		var v: float = mrng.randf_range(9.0, 11.5) if kind == "scooter" else mrng.randf_range(13.0, 17.0)
		var m := MotoRider.new()
		world.add_child(m)
		traffic.append(m)
		var l: float = float(level.traffic_lanes[mrng.randi_range(0, level.traffic_lanes.size() - 1)])
		m.setup_road(r, s, end_s, v, against, l, kind, paints[mrng.randi_range(0, paints.size() - 1)], i + int(level.seed_value) * 17)

# ---------------------------------------------------------------- spel
# Ondergrond: naast de weg (gras, heide, plein) minder grip en een lagere topsnelheid.
func _physics_process(_delta: float) -> void:
	if loading or car == null or get_tree().paused:
		return
	if trial and state != State.COUNTDOWN:
		if state == State.RACING:
			_record_tick()
		tick_clock += _delta
	var res: Array = level.route.nearest(car.global_position, near_i)
	near_i = res[1]
	var ns: float = res[2]
	if level.route.closed:
		if ns < player_s - level.route.length * 0.5:
			player_lap += 1
		elif ns > player_s + level.route.length * 0.5:
			player_lap -= 1
	player_s = ns
	if state == State.RACING or state == State.FINISHED:
		_gap_record(PLAYER_NAME, player_progress())
		for d in rivals:
			_gap_record(d.driver_name, d.progress())
		if net_ghosts != null:
			for row in net_ghosts.rows():
				_gap_record(String(row["name"]), float(row["progress"]))
	var off: bool = float(res[0]) > float(level.road_hw) + OFF_ROAD_MARGIN
	_slipstream(_delta)
	car.off_road = off
	# naast de weg: minder grip en topsnelheid, minder voor een terreinauto (offroad)
	car.surface_grip = lerpf(OFF_GRIP, 1.0, car.offroad) if off else 1.0
	car.surface_speed = lerpf(OFF_SPEED, 1.0, car.offroad) if off else 1.0

# De rit opnemen, op de klok van de natuurkunde (tick_clock, vaste stapjes van 1/60 s): daarop
# beweegt de auto. Eerst ging dat per beeldje op race_clock: op 30 onregelmatige beeldjes per
# seconde hoorde de plek dan steeds bij een net ander moment (tot 0,4 m ernaast op
# topsnelheid) en trilde de spookauto. Strafseconden verschuiven niets: die staan in elapsed.
# Dit draait vóór de stap van de auto zelf, dus de plek hoort precies bij tick_clock.
func _record_tick() -> void:
	if absf(tick_clock - race_clock) > 0.25:
		tick_clock = race_clock      # na een lange hapering weer gelijk
	var pos: Vector3 = car.global_position
	var yaw: float = car.global_rotation.y
	while tick_clock >= _rec_next - 0.0001 and ghost_rec.size() < Ghost.MAX_SAMPLES:
		var k := 1.0
		if not _rec_prev.is_empty() and tick_clock - float(_rec_prev[0]) > 0.0001:
			k = clampf((_rec_next - float(_rec_prev[0])) / (tick_clock - float(_rec_prev[0])), 0.0, 1.0)
		if k >= 0.999:
			ghost_rec.append([pos, yaw])
		else:
			ghost_rec.append([(_rec_prev[1] as Vector3).lerp(pos, k), lerp_angle(float(_rec_prev[2]), yaw, k)])
		_rec_next += 1.0 / Ghost.RATE
	_rec_prev = [tick_clock, pos, yaw]

func _process(delta: float) -> void:
	_weather_follow()
	if loading:
		return
	if not snel_cams.is_empty() and state == State.RACING:
		_snel_warn()
	# prestaties voor de statistieken: gemiddelde beeldjes per seconde en haperingen
	if state == State.RACING and not get_tree().paused:
		_ev_frames += 1
		_ev_frame_time += delta
		if delta > 0.05:
			_ev_slow += 1
		if delta > HITCH:
			_hitch(delta)
		_heap_t -= delta
		if _heap_t <= 0.0:
			_heap_t = 1.0
			_heap_last = _heap_mb()
	if car != null:
		speed_gauge.set_speed(car.speed_kmh())
		speed_gauge.visible = not car.cam_inside     # binnenin zit de meter in het dashboard
	if _big_lock > 0.0:
		_big_lock -= delta
	if big_timer > 0.0:
		big_timer -= delta
		if big_timer <= 0.0:
			big_label.text = ""
			if _big_lock <= 0.0 and not _big_next.is_empty():
				var nx: Array = _big_next
				_big_next = []
				_big(nx[0], nx[1], nx[2], nx[3])
	if radio_timer > 0.0:
		radio_timer -= delta
		if radio_timer <= 0.0:
			_radio_next()
	police_cool = maxf(0.0, police_cool - delta)
	if police != null and state == State.RACING:
		_chase_watch(delta)
	if get_tree().paused:
		return
	if ghost != null:
		# op dezelfde klok als jouw auto: anders trilt hij ten opzichte van jou, en reed hij een
		# beeldje achter (0,8 tot 2,5 m op topsnelheid)
		ghost.place(tick_clock if state != State.COUNTDOWN else 0.0)
	match state:
		State.COUNTDOWN:
			if Game.mp_active() and net_ghosts != null:
				# (vroeger gaf "GO al voorbij" hier een negatief getal en bleef een trage
				# lader eeuwig wachten; nu start hij meteen, de klok loopt al sinds GO)
				if not net_ghosts.has_go():
					_big("Wachten op de andere spelers...", 0.0, Color("cfd3d6"), true)
					_update_hud()
					return
				var left: float = net_ghosts.countdown_left()
				late_start = left < -0.5
				countdown = left
				if countdown <= 0.5:
					world.process_mode = Node.PROCESS_MODE_PAUSABLE
			else:
				countdown -= delta
			if countdown > 0.5:
				var n: int = ceili(countdown - 0.5)
				if n != last_beep and n <= 3:
					last_beep = n
					Sfx.play(self, "beep", -4.0)
				_big("%d" % n, 0.0, Color("f3df68"), true)
			else:
				Sfx.play(self, "go", -3.0)
				state = State.RACING
				car.controls_enabled = true
				for d in rivals:
					d.car.controls_enabled = true
				if late_start:
					_big("GO!\nDe anderen zijn al onderweg", 2.0, Color("7be07b"), true)
				else:
					_big("GO!", 0.9, Color("7be07b"), true)
				_race_event_start()
		State.RACING:
			if free:
				_landmarks()
				_update_hud()
				return
			var before: float = elapsed
			elapsed += delta
			race_clock += delta
			# samen racen: de racetijd is precies de klok van de server sinds GO, op elk scherm
			# dezelfde (ook als het spel even stillag of haperde). Eerst mocht hij tot 0,5 s
			# achterlopen; dan klopte de uitslag niet met de tijden van de anderen.
			# Nooit terug in de tijd: loopt de eigen klok voor, dan even stilhouden.
			if Game.mp_active() and net_ghosts != null and net_ghosts.go_at >= 0.0:
				var real: float = (Game.net().server_time_ms() - net_ghosts.go_at) / 1000.0
				var e: float = maxf(before, real)
				race_clock += e - elapsed
				elapsed = e
			_fall_check(delta)
		State.FINISHED:
			race_clock += delta
			result_timer -= delta
			if result_timer <= 0.0:
				result_timer = 0.2
				_refresh_results()
				if flits_box != null and flits_box.visible:
					_refresh_flits()
	_update_hud()

# Vrij rijden: bij het passeren van een bezienswaardigheid de naam in beeld, en R zet
# je vanaf dan daar terug.
func _landmarks() -> void:
	for i in range(cp_s.size()):
		if i == landmark_i:
			continue
		var d: float = player_s - cp_s[i]
		if d > 0.0 and d < 12.0:
			landmark_i = i
			var r = level.route
			car.start_transform = Transform3D(r.basis_at(cp_s[i]), r.pos_at(cp_s[i]) + r.right_at(cp_s[i]) * float(level.traffic_lanes[0]) + Vector3(0, 0.3, 0))
			Sfx.play(self, "checkpoint", -6.0)
			_big(String(level.checkpoints[i]["name"]).to_upper(), 1.8, Color("f3df68"))
			if goals != null:
				goals.on_landmark(i)

# Vrij rijden: de eerstvolgende bezienswaardigheid voor je en hoe ver nog.
func _next_landmark() -> Array:
	var best := -1
	var best_d := INF
	for i in range(cp_s.size()):
		var d: float = cp_s[i] - player_s
		if level.route.closed:
			d = fposmod(d, level.route.length)
		if d > 0.0 and d < best_d:
			best = i
			best_d = d
	return [best, best_d]

# Tijdrit: tegen wie rijd je? De speler direct boven je in de online ranglijst (met zijn
# tussentijden); sta je bovenaan, is er niemand of geen verbinding: je eigen record.
func _load_chase() -> void:
	var id := String(Game.current_level()["id"])
	var total: int = cp_s.size() * maxi(1, laps)
	if not daily.is_empty():
		_load_daily_chase(total)
		return
	var ch: Dictionary = Game.challenge
	if not ch.is_empty() and String(ch["id"]) == id:
		# uitdaging uit een gedeelde link: tegen die tijd (en tussentijden, als ze kloppen)
		chase_time = float(ch["ms"]) / 1000.0
		chase_name = String(ch["name"]) if String(ch["name"]) != "" else "je uitdager"
		chase_ref = ch["splits"] if (ch["splits"] as Array).size() == total else []
		chase_ghost = String(ch.get("ghost", ""))
		ghost_name = chase_name
		chase_num = int(ch.get("num", 0))
		if chase_ghost == "":
			_own_ghost(id)    # zijn rit is er (nog) niet: dan je eigen record op de weg
		_show_ghost()
		return
	var own: Array = Game.trial_splits(id)
	if own.size() == total:
		chase_ref = own
		chase_name = "je record"
		chase_time = Game.best_trial(id)
		_own_ghost(id)
		_show_ghost()
	var c: Dictionary = await Game.account.chase(id)
	if chase_name == "je record" and chase_ghost == "":
		# je record van een ander apparaat: de spookrit staat dan wel online
		var me = c.get("me")
		if typeof(me) == TYPE_DICTIONARY and roundi(chase_time * 1000.0) == int(me.get("ms", 0)) and typeof(me.get("ghost")) == TYPE_STRING:
			chase_ghost = String(me["ghost"])
			_show_ghost()
	_chase_target(c.get("target"), total)

# Uitdaging van de dag: tegen je eigen beste tijd van vandaag, en zodra de ranglijst er is
# tegen de speler direct boven je (met zijn spookauto).
func _load_daily_chase(total: int) -> void:
	var date := String(daily["date"])
	var own: Array = _daily_best()
	if not own.is_empty() and (own[1] as Array).size() == total:
		chase_ref = own[1]
		chase_name = "je record"
		chase_time = float(own[0]) / 1000.0
		chase_ghost = String(own[2])
		ghost_name = "je record"
		chase_num = Game.race_number()
		_show_ghost()
	if testing:
		return
	var c: Dictionary = await Game.account.chase(date, Game.account.DAILY_BOARD)
	if chase_name == "je record" and chase_ghost == "":
		# je record van een ander apparaat (22-12: telefoon -> Mac): de spookrit staat online
		var me = c.get("me")
		if typeof(me) == TYPE_DICTIONARY and roundi(chase_time * 1000.0) == int(me.get("ms", 0)) and typeof(me.get("ghost")) == TYPE_STRING:
			chase_ghost = String(me["ghost"])
			_show_ghost()
	_chase_target(c.get("target"), total)

func _test_key() -> String:
	return "%s/%s/%s/%s" % [daily["date"], daily["city"], daily["car"], twist]

# Je beste rit van deze uitdaging (bij een testrit: alleen van deze sessie).
func _daily_best() -> Array:
	if testing:
		return Game.daily_test.get(_test_key(), [])
	return Game.daily_best(String(daily["date"]))

func _chase_target(t, total: int) -> void:
	if typeof(t) != TYPE_DICTIONARY or (t["splits"] as Array).size() != total:
		return
	if chase_time > 0.0 and float(t["ms"]) / 1000.0 >= chase_time:
		return            # je eigen record is al sneller
	var ref: Array = []
	for x in t["splits"]:
		ref.append(float(x) / 1000.0)
	chase_ref = ref
	chase_time = float(t["ms"]) / 1000.0
	var who := String(t["name"]) if String(t["name"]) != "" else "Anoniem"
	chase_name = "%d. %s" % [int(t["rank"]), who]
	# zonder spookrit van hem (nog niet opnieuw gereden sinds 1.8) blijft je eigen record rijden
	if typeof(t.get("ghost")) == TYPE_STRING and String(t["ghost"]) != "":
		chase_ghost = String(t["ghost"])
		ghost_name = chase_name
		chase_num = int(t.get("num", 0))
		_show_ghost()

func _own_ghost(id: String) -> void:
	var g: Array = Game.trial_ghost(id)
	chase_ghost = String(g[1]) if not g.is_empty() else ""
	ghost_name = "je record"
	chase_num = Game.race_number()

# De spookauto van de rit waar je tegen rijdt (of geen, als die rit er niet is).
func _show_ghost() -> void:
	if ghost != null and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null
	var rec: Array = Ghost.decode(chase_ghost)
	if rec.is_empty() or not Game.ghost_on():
		return
	ghost = Ghost.new()
	ghost.name = "Spookauto"
	world.add_child(ghost)
	ghost.near_car = car
	ghost.setup(rec, ghost_name, [Color("bfe3ff"), Color.WHITE, String(Game.Catalog.car(String(daily.get("car", "john")))["style"]), chase_num])
	ghost.place(tick_clock if state != State.COUNTDOWN else 0.0)

# Tussentijd tegen de tijd waar je tegen rijdt: "-0,84 op 4. Kees" (groen) of "+0,45" (rood).
func _split_text(k: int) -> Array:
	if k >= chase_ref.size():
		return ["", Color("f3df68")]
	var d: float = elapsed - float(chase_ref[k])
	var txt := "%s%.2f op %s" % ["-" if d < 0.0 else "+", absf(d), chase_name]
	return [txt, Color("7be07b") if d < 0.0 else Color("ef5a4f")]

func _on_checkpoint(body: Node3D, idx: int) -> void:
	if body != car or state != State.RACING or idx != next_cp:
		return
	next_cp += 1
	splits.append(elapsed)
	# R zet je vanaf nu hier terug
	car.start_transform = Transform3D(cp_nodes[idx].transform.basis, cp_nodes[idx].position + cp_nodes[idx].transform.basis.x * float(level.traffic_lanes[0]) + Vector3(0, 0.3, 0))
	cp_nodes[idx].visible = false
	if next_cp >= cp_s.size():
		if lap >= laps:
			_finish()
			return
		# nieuwe ronde: alle poorten weer tonen
		lap += 1
		next_cp = 0
		for n in cp_nodes:
			n.visible = true
		Sfx.play(self, "lap", -4.0)
		if trial:
			var sl: Array = _split_text(splits.size() - 1)
			_big("%s\n%s   %s" % ["LAATSTE RONDE!" if lap == laps else "RONDE %d / %d" % [lap, laps], Game.format_time(elapsed), sl[0]], 1.8, sl[1] if sl[0] != "" else Color("7be07b"), false, true)
			return
		_big("LAATSTE RONDE!" if lap == laps else "RONDE %d / %d" % [lap, laps], 1.8, Color("7be07b"))
		return
	Sfx.play(self, "checkpoint", -5.0)
	if trial:
		# tijdrit: geen extra tijd, wel je tussentijd
		var sp: Array = _split_text(splits.size() - 1)
		# belangrijk: een melding vlak erna (22-12: DOOR ROOD! bij het stoplicht net na een
		# checkpoint in Brunssum) wacht tot je je tussentijd hebt gezien
		_big("%s\n%s   %s" % [String(level.checkpoints[idx]["name"]), Game.format_time(elapsed), sp[0]], 1.8, sp[1], false, true)
		return
	_big(String(level.checkpoints[idx]["name"]), 1.6, Color("f3df68"))

# Medaille op plaats: 1e goud, 2e zilver, 3e brons; daarbuiten geen medaille.
func _medal_for(pos: int) -> int:
	return 4 - pos if pos <= 3 else 0

func _finish() -> void:
	if Game.mp_active() and net_ghosts != null:
		_finish_mp()
		return
	if trial:
		_finish_trial()
		return
	# plaats over de streep (zonder straf), dan de eindstand met straf
	var line_pos: int = _player_pos()
	_lock_results()
	state = State.FINISHED
	car.controls_enabled = false
	finish_order.append(PLAYER_NAME)
	var pos: int = _player_pos()
	_clean_bonus()
	_race_event("finish", pos)
	var id: String = String(Game.current_level()["id"])
	var medal: int = _medal_for(pos)
	Sfx.play(self, "finish" if pos <= 3 else "fail", -3.0)
	var total: float = elapsed + race_penalty
	var record: bool = Game.record_finish(id, total, medal)
	var is_final: bool = Game.current_index == Game.LEVELS.size() - 1
	var title: String = ("PARKSTAD KAMPIOEN!" if is_final else "GEWONNEN!") if pos == 1 else "FINISH!  %de PLAATS" % pos
	var lines := [
		[title, 42, Color("f3df68") if pos <= 3 else Color.WHITE],
		["%s   %s%s" % [level.level_title, Game.format_time(total), ("   " + Game.MEDAL_NAMES[medal]) if medal > 0 else ""], 26, Game.MEDAL_COLORS[medal] if medal > 0 else Color.WHITE],
		["%s   -   %s" % [Game.DIFFICULTIES[Game.difficulty()].to_upper(), "NIEUW RECORD!" if record else "record %s" % Game.format_time(Game.best_time(id))], 18, Color("7be07b") if record else Color("cfd3d6")],
	]
	lines.append_array(_penalty_lines(line_pos, pos))
	lines.append_array(_finale_note(pos == 1 and not is_final, false))
	lines.append_array(_payout(pos))
	var buttons := [["Opnieuw", _retry]]
	var nxt: int = Game.next_playable(Game.current_index)
	if nxt >= 0:
		buttons.insert(0, ["Volgende: %s" % Game.LEVELS[nxt]["name"], func(): Game.start_level(nxt)])
	buttons.append(["Garage", Game.garage])
	buttons.append(["Menu", Game.go_menu])
	_show_panel(lines, buttons, _results_tabs())
	_refresh_results()
	_count_race(pos == 1)
	if pos == 1 and _clean() and Game.difficulty() == 2:
		Game.secret_penning("gluckauf")

# Mijnpenningen (pennings.gd): een uitgereden race telt, gewonnen en netjes gereden ook.
func _count_race(won: bool) -> void:
	var ids := ["race"]
	if won:
		ids.append("win")
	if _clean():
		ids.append("netjes")
	Game.count_up(ids)

# De pil van een mijnpenning wacht tot je klaar bent (niet bij vrij rijden).
func pill_wait() -> bool:
	return not Game.free_ride and (state == State.RACING or state == State.COUNTDOWN)

func _player_pos() -> int:
	var rows: Array = standings()
	for i in range(rows.size()):
		if rows[i]["name"] == PLAYER_NAME:
			return i + 1
	return rows.size()

# Strafseconden op het eindscherm: "Over de finish als 2e, met 10 s straf 3e".
func _penalty_lines(line_pos: int, pos: int) -> Array:
	if race_penalty <= 0.0:
		return []
	var t: String
	if pos != line_pos:
		t = "Over de finish als %de, met %d s straf %de" % [line_pos, roundi(race_penalty), pos]
	else:
		t = "Waarvan %d s straf (plaats blijft %de)" % [roundi(race_penalty), pos]
	return [[t, 18, Color("ef5a4f")]]

# Netjes gereden: geen fietser, scooter of motorrijder geraakt en niet aangehouden.
const CLEAN_BONUS := 200
func _clean() -> bool:
	return race_penalty <= 0.0 and rider_hits == 0

func _clean_bonus() -> void:
	if _clean():
		cash_clean = CLEAN_BONUS

# Samen racen: plaats onder de spelers, prijzengeld zoals in de single player, geen
# medailles of records; daarna terug naar de kamer.
func _finish_mp() -> void:
	state = State.FINISHED
	car.controls_enabled = false
	var pos: int = net_ghosts.finish_position()
	finish_order.append(PLAYER_NAME)
	net_ghosts.send_finish(elapsed + race_penalty)
	_clean_bonus()
	_race_event("finish", pos)
	Sfx.play(self, "finish" if pos <= 3 else "fail", -3.0)
	var n: int = standings().size()
	var lines := [
		["GEWONNEN!" if pos == 1 else "FINISH!  %de VAN %d" % [pos, n], 42, Color("f3df68") if pos <= 3 else Color.WHITE],
		["%s   %s   -   samen in kamer %s" % [level.level_title, Game.format_time(elapsed + race_penalty), Game.net().code], 24, Color.WHITE],
		["Multiplayer: prijzengeld wel, medailles en records niet.", 16, Color("cfd3d6")],
	]
	if race_penalty > 0.0:
		lines.append(["waarvan %d s straf" % roundi(race_penalty), 18, Color("ef5a4f")])
	lines.append_array(_payout(pos))
	_show_panel(lines, [["Terug naar de kamer", _back_to_room]], _results_tabs())
	_refresh_results()
	# winnen telt alleen als er iemand anders meereed
	var others: int = net_ghosts.rows().filter(func(r): return not r.get("ai", false)).size()
	_count_race(pos == 1 and others > 0)
	if others > 0:
		Game.secret_penning("koempel")

func _back_to_room() -> void:
	Game.menu_tab = "together"
	Game.go_menu()

# Twee tabjes onder de titel: de uitslag en het flitsklassement.
func _results_tabs() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	results_box = _results_grid()
	flits_box = _flits_grid()
	flits_box.visible = false
	v.add_child(results_box)
	v.add_child(flits_box)
	var group := ButtonGroup.new()
	for t in [["Uitslag", false], ["Flitsklassement", true]]:
		var b := Button.new()
		b.text = String(t[0])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = not t[1]
		b.custom_minimum_size = Vector2(170, 34)
		b.add_theme_font_size_override("font_size", 17)
		var is_flits: bool = t[1]
		b.pressed.connect(func():
			results_box.visible = not is_flits
			flits_box.visible = is_flits
			_refresh_flits())
		tabs.add_child(b)
	return v

# Knoppen onder in het paneel (Volgende, Opnieuw, Garage, Menu, Doorgaan...) die er echt
# als knop uitzien: een gevuld vlak met een gele rand en ronde hoeken; de geselecteerde
# knop (toetsenbord) krijgt een lichtere rand, indrukken maakt hem geel.
func _panel_button_style(b: Button) -> void:
	var gold := Color("f3df68")
	var states := {
		"normal": [Color(0.20, 0.25, 0.32), gold.darkened(0.3)],
		"hover": [Color(0.26, 0.32, 0.40), gold],
		"pressed": [gold, gold],
		"hover_pressed": [gold, gold],
		"focus": [Color(0, 0, 0, 0), Color.WHITE],
	}
	for k in states:
		var sb := StyleBoxFlat.new()
		sb.bg_color = states[k][0]
		sb.border_color = states[k][1]
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(7)
		sb.set_content_margin_all(6)
		sb.draw_center = k != "focus"
		b.add_theme_stylebox_override(k, sb)
	b.add_theme_color_override("font_color", Color("e6e8ea"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("1a1d22"))
	b.add_theme_color_override("font_hover_pressed_color", Color("1a1d22"))
	b.add_theme_color_override("font_focus_color", Color("e6e8ea"))

# Flitsklassement: hoogste geflitste snelheid (met de plek), daarna wie nooit te hard
# langs een paal reed; onderaan welke palen zijn gesloopt en door wie.
func _flits_grid() -> Control:
	flits_cells.clear()
	var v := VBoxContainer.new()
	v.add_child(_two_columns(flits_cells, [36, 110, 250], false))
	var sloop := Label.new()
	sloop.name = "Sloop"
	sloop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sloop.add_theme_font_size_override("font_size", 16)
	sloop.add_theme_color_override("font_color", Color("7be07b"))
	v.add_child(sloop)
	return v

# In het flitsklassement je profielnaam in plaats van "Jij".
func _shown_name(n: String) -> String:
	if n == PLAYER_NAME:
		var p: String = Game.profile_name()
		return p if p != "" else n
	return n

func _refresh_flits() -> void:
	if flits_cells.is_empty():
		return
	var names: Array = [PLAYER_NAME]
	for d in rivals:
		names.append(d.driver_name)
	var fast: Array = []
	var calm: Array = []
	for n in names:
		if flits.has(n):
			fast.append(n)
		else:
			calm.append(n)
	fast.sort_custom(func(a, b): return int(flits[a][0]) > int(flits[b][0]))
	var order: Array = fast + calm
	for i in range(flits_cells.size()):
		var cells: Array = flits_cells[i]
		if i >= order.size():
			for c in cells:
				c.text = ""
			continue
		var n: String = order[i]
		var col: Color = Color("f3df68") if n == PLAYER_NAME else Color("e6e8ea")
		if flits.has(n):
			cells[0].text = "%d." % (i + 1)
			cells[2].text = "%d km/u  bij %s" % [int(flits[n][0]), String(flits[n][1])]
		else:
			cells[0].text = "-"
			cells[2].text = "keurig" if flits_measured.has(n) else "nergens gemeten"
			col = Color("8d96a0") if n != PLAYER_NAME else col
		cells[1].text = _shown_name(n)
		for c in cells:
			c.add_theme_color_override("font_color", col)
	var lines: Array = []
	for e in flits_sloop:
		lines.append("Flitspaal bij %s gesloopt door %s" % [String(e[0]), _shown_name(String(e[1]))])
	var sloop: Label = flits_box.get_node("Sloop")
	sloop.text = "\n".join(lines)
	sloop.visible = not lines.is_empty()

# Uitslag als tabel: positie, naam, tijd (winnaar) of achterstand (+1.234). Wie nog rijdt
# krijgt een geschatte achterstand (~), die wordt vervangen zodra hij finisht.
func _results_grid() -> Control:
	result_cells.clear()
	return _two_columns(result_cells, [36, 120, 120], true)

# Acht regels in twee kolommen naast elkaar (plaats 1-4 links, 5-8 rechts), zodat het
# eindscherm minder hoog is (op de telefoon). Elke regel: nummer, naam, waarde.
func _two_columns(out: Array, widths: Array, value_right: bool) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 44)
	var grids: Array = []
	for g in range(2):
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 2)
		row.add_child(grid)
		grids.append(grid)
	for i in range(8):
		var cells: Array = []
		for c in range(3):
			var l := Label.new()
			l.add_theme_font_size_override("font_size", 18)
			l.custom_minimum_size = Vector2(widths[c], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if c == 0 or (c == 2 and value_right) else HORIZONTAL_ALIGNMENT_LEFT
			l.clip_text = c == 1
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if c == 1 else TextServer.OVERRUN_NO_TRIMMING
			grids[0 if i < 4 else 1].add_child(l)
			cells.append(l)
		out.append(cells)
	return row

# Finish je met strafseconden, dan kunnen anderen nog voor je eindigen terwijl ze nog rijden.
# Hun eindtijd wordt daarom op dat moment berekend en ligt dan vast: plaats, medaille, prijzengeld
# en de tabel zeggen zo altijd hetzelfde (24-12: bovenaan stond 2e, in de tabel even later 4e).
var locked_times := {}         # naam -> eindtijd
func _lock_results() -> void:
	locked_times.clear()
	if race_penalty <= 0.0 or Game.mp_active():
		return
	for row in standings():
		if row["name"] != PLAYER_NAME and not row["finished"] and not row.get("gone", false):
			locked_times[row["name"]] = _est_finish(row)

# Geschatte eindtijd van wie nog rijdt: de huidige klok plus de tijd die hij over het laatste
# stuk doet. Dat is zijn eigen tijd over hetzelfde stuk in de vorige ronde; is die er niet, dan
# de resterende afstand met zijn gemiddelde snelheid tot nu toe.
func _est_finish(row: Dictionary) -> float:
	var length: float = level.route.length
	var target: float = float(laps) * length
	var prog: float = float(row["progress"])
	if prog - length > float(row["start"]) + 50.0:   # niet het optrekken bij de start
		var from: float = _gap_time(String(row["name"]), prog - length)
		var to: float = _gap_time(String(row["name"]), target - length)
		if from >= 0.0 and to > from:
			return race_clock + to - from
	var avg: float = maxf(5.0, (prog - float(row["start"])) / maxf(1.0, race_clock))
	return race_clock + maxf(0.0, target - prog) / avg

func _refresh_results() -> void:
	if result_cells.is_empty():
		return
	var rows: Array = standings()
	var leader_time: float = float(rows[0]["time"]) if rows[0]["finished"] else -1.0
	for i in range(mini(rows.size(), result_cells.size())):
		var row: Dictionary = rows[i]
		var me: bool = row["name"] == PLAYER_NAME
		var txt: String
		var grey := false
		if row.get("gone", false):
			txt = "weg"
			grey = true
		elif row["finished"]:
			var t: float = float(row["time"])
			txt = Game.format_time(t) if i == 0 else "+%.3f" % (t - leader_time)
		else:
			if leader_time > 0.0:
				txt = "~+%.1f" % (_est_finish(row) - leader_time)
			else:
				txt = "ronde %d / %d" % [mini(int(row["lap"]) + 1, laps), laps]
			grey = true
		var col: Color = Color("f3df68") if me else (Color("8d96a0") if grey else Color("e6e8ea"))
		var cells: Array = result_cells[i]
		cells[0].text = "%d." % (i + 1)
		cells[1].text = _shown_name(String(row["name"]))
		cells[2].text = txt
		for c in cells:
			c.add_theme_color_override("font_color", col)

func _retry() -> void:
	if trial and not Game.mp_active() and not twist in ["verkeer", "netjes"]:   # met verkeer: alles opnieuw neerzetten
		_restart_trial()
		return
	if not daily.is_empty():
		Game.start_daily(daily)
		return
	Game.start_level(Game.current_index, free, trial)

# Tijdrit opnieuw zonder te laden: de stad is dezelfde en er rijdt niemand anders, dus
# alleen de auto terug naar de start, palen en flitsers overeind, klok en checkpoints op
# nul en opnieuw aftellen.
func _restart_trial() -> void:
	for c in get_children():
		if c is Share:
			c.queue_free()     # ook de onzichtbare deelknop van de browser weg (_exit_tree)
	pause_open = false
	panel.visible = false
	get_tree().paused = false
	if level.get("lamps") != null:
		level.lamps.reset()
	for bw in Breakaway.all:
		bw.reset()
	for cam in SpeedCamera.all:
		cam.reset()
	car.start_transform = start_xf
	car.respawn()
	car.controls_enabled = false
	state = State.COUNTDOWN
	countdown = 3.5
	last_beep = 0
	elapsed = 0.0
	race_clock = 0.0
	tick_clock = 0.0
	penalty = 0.0
	sloop_count = 0
	_last_bump = -10.0
	for e in snel_cams:
		e[3] = false
		e[4] = false
	splits = []
	next_cp = 0
	lap = 1
	player_lap = 0
	near_i = 0
	player_s = level.route.closest_s(start_xf.origin)
	gap_hist = {}
	finish_order = []
	_fall_t = 0.0
	for n in cp_nodes:
		n.visible = true
	big_label.text = ""
	big_timer = 0.0
	_big_lock = 0.0
	_big_next = []
	# statistiek: telt als een nieuwe rit, zonder laadtijd
	_ev_started = false
	_ev_ended = false
	_ev_frames = 0
	_ev_frame_time = 0.0
	_ev_slow = 0
	_hitches = []
	_ev_load_ms = 0
	_ev_prewarm_ms = 0
	_ev_steps = "opnieuw"
	Game.races_opened += 1
	_ev_nth = Game.races_opened
	# misschien is er nu een nieuw record of iemand anders om tegen te rijden
	chase_ref = []
	chase_name = ""
	chase_time = 0.0
	chase_ghost = ""
	if ghost != null and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null
	ghost_rec = []
	_rec_next = 0.0
	_rec_prev = []
	_load_chase()
	_update_hud()

# Tijdrit gefinisht: je tijd, je record en of hij naar de online ranglijst gaat. Geen geld
# en geen medailles (die horen bij de race tegen de anderen).
func _finish_trial() -> void:
	if not daily.is_empty():
		if twist == "snel" and _snel_missed():
			_invalid_run("FLITSER GEMIST!")
			return
		_finish_daily()
		return
	state = State.FINISHED
	car.controls_enabled = false
	_race_event("finish", 1)
	var id: String = String(Game.current_level()["id"])
	var old: float = Game.best_trial(id)
	var record: bool = Game.record_trial(id, elapsed, splits.duplicate())
	if record:
		Game.set_trial_ghost(id, roundi(elapsed * 1000.0), Ghost.encode(ghost_rec))
	Sfx.play(self, "finish", -3.0)
	var lines := [
		["TIJDRIT KLAAR!", 42, Color("f3df68")],
		["%s   %s" % [level.level_title, Game.format_time(elapsed)], 28, Color.WHITE],
	]
	if record and old > 0.0:
		lines.append(["NIEUW RECORD!   %s sneller" % _secs(old - elapsed), 20, Color("7be07b")])
	elif record:
		lines.append(["NIEUW RECORD!", 20, Color("7be07b")])
	else:
		lines.append(["record %s   (%s langzamer)" % [Game.format_time(old), _secs(elapsed - old)], 18, Color("cfd3d6")])
	# tijdritmedaille (zie Game.trial_medal) en hoe snel je voor de volgende moet
	var tm: int = Game.trial_medal(id, elapsed)
	var line := ""
	if tm > 0:
		line = Game.MEDAL_NAMES[tm]
	if tm < 3:
		line += ("   " if line != "" else "") + "%s: %s" % [Game.MEDAL_NAMES[tm + 1].capitalize(), Game.format_time(Game.trial_medal_time(id, tm + 1))]
	lines.append([line, 20, Game.MEDAL_COLORS[tm] if tm > 0 else Color("cfd3d6")])
	var gold_before: bool = old > 0.0 and Game.trial_medal(id, old) >= 3
	lines.append_array(_finale_note(tm >= 3 and not gold_before and Game.current_index < Game.LEVELS.size() - 1, true))
	if chase_name != "" and chase_name != "je record":
		var d: float = elapsed - chase_time
		lines.append(["%s voorbij!   (%.2f s sneller)" % [chase_name, -d] if d < 0.0 else "%s was %.2f s sneller" % [chase_name, d], 18, Color("7be07b") if d < 0.0 else Color("ef5a4f")])
	if Game.account.enabled and not Game.account.is_off():
		lines.append(["Je beste tijd staat %s in de online ranglijst." % ("anoniem" if Game.board_anon() else "met je naam"), 16, Color("8d96a0")])
	else:
		lines.append(["Online opslaan staat uit: deze tijd komt niet in de online ranglijst.", 16, Color("8d96a0")])
	var buttons := [["Opnieuw", _retry], ["Daag uit", func(): pass], ["Ranglijst", func():
		Game.board_index = Game.current_index
		Game.menu_tab = "board"
		Game.go_menu()], ["Menu", Game.go_menu]]
	buttons.insert(3, _corner_button())
	_show_panel(lines, buttons.filter(func(b): return not b.is_empty()))
	# deelkaartje met je beste tijd (en de tussentijden van die rit)
	for b in panel_box.find_children("*", "Button", true, false):
		if (b as Button).text == "Daag uit":
			var sh := Share.new()
			add_child(sh)
			sh.setup(b, id)
	Game.count_up(["tijdrit"])

# Na een gewonnen race of een nieuwe gouden tijdrit: hoe ver je bent met de finale (die
# open gaat bij Game.FINALE_NEED overwinningen of gouden tijdritten), of dat hij nu open is.
func _finale_note(counts: bool, by_trial: bool) -> Array:
	if not counts:
		return []
	var before: bool = bool(Game._cfg.get_value(Game._sec("profile"), "finale_open", false))
	if Game.finale_open() and not before:
		return [["FINALE VRIJGESPEELD!  Rij de Buitenring in het menu.", 20, Color("f3df68")]]
	if before:
		return []
	var n: int = Game.finale_golds() if by_trial else Game.finale_wins()
	return [["%d van %d %s voor de finale" % [n, Game.FINALE_NEED, "gouden tijdritten" if by_trial else "steden gewonnen"], 16, Color("f3df68")]]

# Uitdaging van de dag gefinisht: je tijd (met strafseconden), je beste van vandaag en je plek.
func _finish_daily() -> void:
	state = State.FINISHED
	car.controls_enabled = false
	_race_event("finish", 1)
	var date := String(daily["date"])
	var old: Array = _daily_best()
	var record: bool
	if testing:
		# testrit: alleen in het geheugen, niet opgeslagen en niet naar de ranglijst
		record = old.is_empty() or roundi(elapsed * 1000.0) < int(old[0])
		if record:
			Game.daily_test[_test_key()] = [roundi(elapsed * 1000.0), splits.duplicate(), Ghost.encode(ghost_rec)]
	else:
		record = Game.record_daily(date, elapsed, splits.duplicate(), Ghost.encode(ghost_rec))
	Sfx.play(self, "finish", -3.0)
	var lines := [
		[("TESTRIT  " + date) if testing else "UITDAGING VAN DE DAG", 40, Color("f3df68")],
		["%s   %s" % [String(Game.current_level()["name"]), Game.format_time(elapsed)], 28, Color.WHITE],
	]
	if twist == "sloop":
		lines.append(["%d palen omver: %d s eraf" % [sloop_count, int(round(-penalty))], 18, Color("7be07b")])
	elif penalty > 0.0:
		lines.append(["waarvan %d s straf" % int(round(penalty)), 18, Color("ef5a4f")])
	var tag := "testrit" if testing else "vandaag"
	if record and not old.is_empty():
		lines.append(["BESTE %s!   %s sneller" % [tag.to_upper() if testing else "VAN VANDAAG", _secs(float(old[0]) / 1000.0 - elapsed)], 20, Color("7be07b")])
	elif record:
		lines.append(["Je eerste tijd van %s staat!" % ("deze test" if testing else "vandaag"), 20, Color("7be07b")])
	else:
		lines.append(["beste " + ("testrit" if testing else "van vandaag") + " %s   (%s langzamer)" % [Game.format_time(float(old[0]) / 1000.0), _secs(elapsed - float(old[0]) / 1000.0)], 18, Color("cfd3d6")])
	if chase_name != "" and chase_name != "je record":
		var d: float = elapsed - chase_time
		lines.append(["%s voorbij!   (%.2f s sneller)" % [chase_name, -d] if d < 0.0 else "%s was %.2f s sneller" % [chase_name, d], 18, Color("7be07b") if d < 0.0 else Color("ef5a4f")])
	if testing:
		lines.append(["Testrit: deze tijd telt nergens mee.", 16, Color("8d96a0")])
		var few := [["Opnieuw", _retry], _corner_button(), ["Menu", Game.go_menu]]
		_show_panel(lines, few.filter(func(b): return not b.is_empty()))
		return
	if not (Game.account.enabled and not Game.account.is_off()):
		lines.append(["Online opslaan staat uit: deze tijd komt niet in de ranglijst.", 16, Color("8d96a0")])
	var streak: int = Game.daily_streak_all(date)
	if streak >= 2:
		lines.append(["%d dagen op rij gereden!" % streak, 18, Color("f3df68")])
	var buttons := [["Opnieuw", _retry], ["Delen", func(): pass], ["Ranglijst", func():
		Game.board_daily = true
		Game.menu_tab = "board"
		Game.go_menu()], _corner_button(), ["Menu", Game.go_menu]]
	_show_panel(lines, buttons.filter(func(b): return not b.is_empty()))
	# delen: je beste tijd van vandaag (deze rit of een eerdere), met stad, auto, regel en reeks
	var best_ms: int = roundi(elapsed * 1000.0) if record or old.is_empty() else int(old[0])
	for b in panel_box.find_children("*", "Button", true, false):
		if (b as Button).text == "Delen":
			var sh := Share.new()
			add_child(sh)
			sh.setup_daily(b, {"date": date, "city": String(daily["city"]), "car": String(daily["car"]),
				"twist": twist, "ms": best_ms, "streak": streak})

# Knop "Analyse" na een tijdrit: jouw rit naast die van de spookauto (corner_compare.gd).
# [] als er geen rit is om mee te vergelijken. Werkt ook als de spookauto uit staat.
func _corner_button() -> Array:
	corner_result = CornerCompare.compare(level.route, laps, ghost_rec, Ghost.decode(chase_ghost))
	return [] if corner_result.is_empty() else ["Analyse", _show_corners]

var corner_result := {}
var _corner_stash: Control = null   # de uitslag, zolang de bochten in beeld zijn

func _show_corners() -> void:
	if _corner_stash != null:
		return
	# de uitslag zelf bewaren (verborgen): de deelknop hoort daarbij en vraagt anders opnieuw
	# een code aan de server
	_corner_stash = VBoxContainer.new()
	_corner_stash.visible = false
	add_child(_corner_stash)
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		_corner_stash.add_child(c)
	_draw_analysis(false)

# De analyse zelf: kaartje en tabel per bocht, of de snelheidsgrafiek.
func _draw_analysis(graph: bool) -> void:
	var who: String = ghost_name
	if who != "je record" and who.contains(". "):
		who = who.get_slice(". ", 1)      # "1. Kees" -> "Kees"
	var short_who: String = who if who == "je record" else who.get_slice(" ", 0).left(12)
	var grey := Color("9aa3ab")
	if graph:
		var g := SpeedGraph.new()
		g.setup(corner_result, level.route.length, laps, "record" if who == "je record" else short_who, Vector2(860, 350))
		var legend := HBoxContainer.new()
		legend.alignment = BoxContainer.ALIGNMENT_CENTER
		legend.add_theme_constant_override("separation", 26)
		for e in [["jij", SpeedGraph.ME], [who, SpeedGraph.OTHER], ["tijd: rood = achter, groen = voor", grey]]:
			var l := Label.new()
			l.text = e[0]
			l.add_theme_font_size_override("font_size", 16)
			l.add_theme_color_override("font_color", e[1])
			legend.add_child(l)
		var v := VBoxContainer.new()
		v.add_child(legend)
		v.add_child(g)
		_show_panel([["SNELHEID IN KM/U", 26, Color("f3df68")]], [["Bochten", _draw_analysis.bind(false)], ["Terug", _hide_corners]], v)
		return
	var rows: Array = corner_result["rows"]
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var fs: int = 16 if rows.size() <= 11 else 13
	var map := CornerCompare.new()
	map.setup(level.route, corner_result, Vector2(360, 330))
	box.add_child(map)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	box.add_child(grid)
	var cell := func(t: String, col: Color, w: float, right := true) -> void:
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", fs)
		l.add_theme_color_override("font_color", col)
		l.custom_minimum_size.x = w
		if right:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		else:
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		grid.add_child(l)
	for h in [["bocht", 44.0, true], ["na", 200.0, false], ["jij", 44.0, true], ["record" if who == "je record" else short_who, 84.0, true], ["tijd", 58.0, true]]:
		cell.call(h[0], grey, h[1], h[2])
	for row in rows:
		var nr: int = row["nr"]
		var place := "" if nr == 0 else "START"
		if nr > 0:
			for i in cp_s.size():
				if cp_s[i] < float(row["corner"][0]) and i < level.checkpoints.size():
					place = String(level.checkpoints[i]["name"])
		cell.call("start" if nr == 0 else str(nr), Color.WHITE, 44.0)
		cell.call(place, Color("cfd3d6"), 200.0, false)
		cell.call("" if nr == 0 else str(roundi(row["me"][0])), Color.WHITE, 44.0)
		cell.call("" if nr == 0 else str(roundi(row["other"][0])), Color.WHITE, 84.0)
		cell.call(CornerCompare.dt_text(row["dt"]), CornerCompare.dt_color(row["dt"]), 58.0)
	var tip: Array = CornerCompare.tip(corner_result, short_who)
	_show_panel([["ANALYSE VAN JE RIT", 26, Color("f3df68")],
		["tegen %s   -   laagste snelheid in km/u   -   groen: jij was sneller" % who, 15, grey],
		[tip[0], 17, tip[1]]], [["Grafiek", _draw_analysis.bind(true)], ["Terug", _hide_corners]], box)

func _hide_corners() -> void:
	if _corner_stash == null:
		return
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	var grid: Control = null
	for c in _corner_stash.get_children():
		_corner_stash.remove_child(c)
		panel_box.add_child(c)
		if c is GridContainer:
			grid = c
	_corner_stash.queue_free()
	_corner_stash = null
	panel_box.reset_size()
	panel.reset_size()
	if grid == null:
		return
	_place_panel(grid)
	for b in grid.find_children("*", "Button", true, false):
		if (b as Button).text == "Analyse":
			(b as Button).call_deferred("grab_focus")

func _unhandled_input(event: InputEvent) -> void:
	if loading:
		return
	# camera wisselen tijdens het rijden (C of Y op de controller)
	if event.is_action_pressed("camera") and not pause_open and car != null:
		_next_camera()
		_big(_camera_button_text(), 1.0, Color("f4f6ff"))
		get_viewport().set_input_as_handled()
		return
	# B op de controller is "terug" in een venster; tijdens het rijden mag hij niet pauzeren
	if event is InputEventJoypadButton and not panel.visible and not event.is_action("pause"):
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if _corner_stash != null:
			_hide_corners()
		elif state == State.FINISHED or state == State.TIME_UP:
			Game.go_menu()
		elif pause_open:
			_close_pause()
		else:
			_open_pause()
		get_viewport().set_input_as_handled()

func _open_pause() -> void:
	pause_open = true
	get_tree().paused = true
	if free:
		_show_panel([["PAUZE", 42, Color("f3df68")], ["Vrij rijden  -  %s" % Game.current_level()["name"], 22, Color.WHITE]],
			[["Doorgaan", _close_pause], ["Doelen  (%d / %d)" % [Game.goals_count(String(Game.current_level()["id"])), Game.FREE_GOALS.size()], _show_goals], ["Opnieuw beginnen", _retry],
			["Deze stad racen", func(): Game.start_level(Game.current_index, false)], [_camera_button_text(), _next_camera], ["Menu", Game.go_menu]])
		return
	var buttons := [["Doorgaan", _close_pause], ["Opnieuw", _retry], [_camera_button_text(), _next_camera], ["Menu", Game.go_menu]]
	if trial:
		buttons.insert(3, ["Spookauto: " + ("aan" if Game.ghost_on() else "uit"), _toggle_ghost])
	_show_panel([["PAUZE", 42, Color("f3df68")], [level.level_title, 22, Color.WHITE], [("Uitdaging van de dag: " + String(Game.DAILY_TWISTS[twist][1])) if not daily.is_empty() else ("Tijdrit" if trial else Game.DIFFICULTIES[Game.difficulty()]), 18, Color("9aa3ab")]],
		buttons)

# Vrij rijden: de doelen van deze stad, met wat je al hebt en hoe ver je deze rit bent.
func _show_goals() -> void:
	if goals == null:
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	for g in Game.FREE_GOALS:
		var d: Array = goals.describe(String(g[0]))
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", -2)
		var nm := Label.new()
		nm.text = String(d[0])
		nm.add_theme_font_size_override("font_size", 18)
		nm.add_theme_color_override("font_color", Color("7be07b") if d[3] else Color.WHITE)
		left.add_child(nm)
		var ds := Label.new()
		ds.text = String(d[1])
		ds.add_theme_font_size_override("font_size", 14)
		ds.add_theme_color_override("font_color", Color("9aa3ab"))
		ds.custom_minimum_size = Vector2(560, 0)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(ds)
		grid.add_child(left)
		var st := Label.new()
		st.text = "GEHAALD" if d[3] else String(d[2])
		st.add_theme_font_size_override("font_size", 17)
		st.add_theme_color_override("font_color", Color("7be07b") if d[3] else Color("f3df68"))
		st.custom_minimum_size = Vector2(110, 0)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(st)
	var city := String(Game.current_level()["id"])
	var head := "DOELEN  -  %s   (%d / %d)" % [String(Game.current_level()["name"]), Game.goals_count(city), Game.FREE_GOALS.size()]
	var foot := "Alles gehaald: gouden ster en nieuwe lak in de garage" if not Game.city_starred(city) else "Alles gehaald: de speciale lak staat in de garage"
	_show_panel([[head, 26, Color("f3df68")]], [["Terug", _open_pause]], grid)
	var fl := Label.new()
	fl.text = foot + "   -   elk doel +%s" % Game.format_money(Game.GOAL_MONEY)
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fl.add_theme_font_size_override("font_size", 14)
	fl.add_theme_color_override("font_color", Color("9aa3ab"))
	panel_box.add_child(fl)
	panel_box.move_child(fl, 2)
	panel_box.reset_size()
	panel.reset_size()
	panel.call_deferred("reset_size")

func _toggle_ghost() -> void:
	Game.set_ghost_on(not Game.ghost_on())
	_show_ghost()
	_open_pause()

# Camerastandpunt wisselen vanuit het pauzemenu (de knop toont het huidige standpunt).
func _camera_button_text() -> String:
	return "Camera: " + Game.camera_view_name(Game.camera_view())

func _next_camera() -> void:
	Sfx.note("camera")
	var views: Array = Game.CAMERA_VIEWS
	var cur := 0
	for i in range(views.size()):
		if views[i][0] == Game.camera_view():
			cur = i
	var v: String = String(views[(cur + 1) % views.size()][0])
	if v == "inside" and car != null and not car.has_cockpit():
		v = String(views[(cur + 2) % views.size()][0])
	Game.set_camera_view(v)
	if car != null:
		car.set_camera_view(v)
		car._update_camera(0.016)
	if pause_open:
		_open_pause()

func _close_pause() -> void:
	pause_open = false
	get_tree().paused = false
	panel.visible = false

# ---------------------------------------------------------------- HUD
func _hud() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	# witte schermflits bij een flitser (in plaats van een echte lamp, zie speed_camera.gd)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0.96, 0.97, 1.0)
	flash_rect.modulate.a = 0.0
	flash_rect.visible = false
	layer.add_child(flash_rect)
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	# binnen het veilige gebied (iPhone: niet achter de Dynamic Island of in de ronde hoeken)
	var fit_safe := func():
		var sf: Vector4 = ScreenFit.safe()
		hud.offset_left = sf.x
		hud.offset_right = -sf.z
		hud.offset_bottom = -sf.w
	fit_safe.call()
	get_viewport().size_changed.connect(fit_safe)
	var title: String = ("VRIJ RIJDEN  //  " + String(Game.current_level()["name"])) if free else (("TIJDRIT" if trial else "PARKSTAD RACER") + "  //  " + String(level.level_title))
	if not daily.is_empty():
		title = ("TEST %s  //  " % String(daily["date"]) if testing else "UITDAGING VAN DE DAG  //  ") + String(Game.DAILY_TWISTS[twist][0])
	# linksboven: titel, tijd, racetijd en ronde/checkpoint in één blokje
	info_box = PanelContainer.new()
	info_box.add_theme_stylebox_override("panel", _hud_box())
	info_box.position = Vector2(14, 12)
	info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(info_box)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 0)
	info_box.add_child(iv)
	iv.add_child(_label(title, Vector2.ZERO, 19, Color("f3df68")))
	time_label = _label("", Vector2.ZERO, 36, Color.WHITE)
	iv.add_child(time_label)
	elapsed_label = _label("", Vector2.ZERO, 17, Color("dfe3e6"))
	iv.add_child(elapsed_label)
	cp_label = _label("", Vector2.ZERO, 17, Color("f3df68"))
	iv.add_child(cp_label)
	# rechtsboven: mini-leaderboard (voor je, jij, achter je)
	board = PanelContainer.new()
	board.add_theme_stylebox_override("panel", _hud_box())
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	board.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	board.offset_right = -14.0
	board.offset_top = 12.0
	hud.add_child(board)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	board.add_child(bv)
	for i in range(3):
		var row := PanelContainer.new()
		var rb := StyleBoxFlat.new()
		rb.bg_color = Color(0, 0, 0, 0)
		rb.set_corner_radius_all(6)
		rb.content_margin_left = 6
		rb.content_margin_right = 8
		row.add_theme_stylebox_override("panel", rb)
		bv.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var lp := _label("", Vector2.ZERO, 22, Color.WHITE)
		lp.custom_minimum_size = Vector2(30, 0)
		lp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var ln := _label("", Vector2.ZERO, 20, Color.WHITE)
		ln.custom_minimum_size = Vector2(118, 0)
		ln.clip_text = true
		ln.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var lg := _label("", Vector2.ZERO, 20, Color.WHITE)
		lg.custom_minimum_size = Vector2(86, 0)
		lg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hb.add_child(lp)
		hb.add_child(ln)
		hb.add_child(lg)
		board_rows.append([lp, ln, lg, rb])
	pos_label = null
	var controls := _label("WASD / PIJLTJES: RIJDEN    SPATIE: HANDREM    R: RESET    ESC: PAUZE", Vector2(22, 0), 17, Color.WHITE)
	controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls.position = Vector2(22, -35)
	hud.add_child(controls)
	speed_gauge = SpeedGauge.new()
	speed_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(speed_gauge)
	speed_gauge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_gauge.offset_left = -290.0
	speed_gauge.offset_top = -290.0
	speed_gauge.offset_right = -15.0
	speed_gauge.offset_bottom = -15.0
	speed_gauge.set_top(car.max_forward_speed * (1.0 + car.slipstream_top_bonus) * 3.6)
	if TouchControls.enabled():
		# aanraakknoppen: geen toetsenuitleg, snelheidsmeter kleiner onderin het midden
		controls.visible = false
		speed_gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		speed_gauge.offset_left = -105.0
		speed_gauge.offset_right = 105.0
		speed_gauge.offset_top = -215.0
		speed_gauge.offset_bottom = -5.0
		touch_ui = TouchControls.new()
		add_child(touch_ui)
		# pauzeknop rechtsboven: het klassement schuift er links naast
		board.offset_right = -110.0
		# de auto boven die teller in beeld houden (camera kijkt iets meer omlaag)
		car.cam_raise = true
	if Game.rear_mirror():
		# achteruitkijkspiegel bovenin het midden (de pauzeknop staat rechtsboven)
		mirror = RearMirror.new()
		mirror.setup(car)
		hud.add_child(mirror)
		mirror.set_anchors_preset(Control.PRESET_CENTER_TOP)
		mirror.offset_left = -float(RearMirror.W + 8) * 0.5 + 50.0   # iets rechts: links staat de tijd
		mirror.offset_right = float(RearMirror.W + 8) * 0.5 + 50.0
		mirror.offset_top = 10.0
		mirror.offset_bottom = mirror.offset_top + float(RearMirror.H + 8)
	radio_label = _label("", Vector2(22, 168), 19, Color("9fd0ff"))
	radio_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radio_label.size = Vector2(700, 0)
	radio_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	radio_label.add_theme_constant_override("shadow_offset_x", 2)
	radio_label.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(radio_label)
	big_label = Label.new()
	big_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	big_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	big_label.position.y = 150
	big_label.add_theme_font_size_override("font_size", 54)
	big_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	big_label.add_theme_constant_override("shadow_offset_x", 3)
	big_label.add_theme_constant_override("shadow_offset_y", 3)
	hud.add_child(big_label)
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.1, 0.88)
	sb.border_color = Color("f3df68")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	panel.visible = false
	hud.add_child(panel)
	PadNav.attach(hud, func(): return panel if panel.visible else null)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 10)
	panel.add_child(panel_box)
	if touch_ui != null:
		touch_ui.blocker = panel
	_update_hud()

func _update_hud() -> void:
	if free:
		time_label.visible = false
		var gt: String = goals.hud_text() if goals != null else ""
		elapsed_label.visible = gt != ""
		elapsed_label.text = gt
		board.visible = false
		cp_label.add_theme_font_size_override("font_size", 22)
		var nx: Array = _next_landmark()
		if nx[0] < 0:
			cp_label.text = "EINDE VAN DE ROUTE"
		else:
			cp_label.text = "VOLGENDE:  %s   %s" % [String(level.checkpoints[nx[0]]["name"]),
				("%d m" % (int(nx[1] / 10.0) * 10)) if nx[1] < 1000.0 else ("%.1f km" % (nx[1] / 1000.0)).replace(".", ",")]
		return
	if car != null:
		var rows: Array = standings()
		for i in range(rows.size()):
			if rows[i]["name"] == PLAYER_NAME:
				race_pos = i + 1
		# na de finish (of als de tijd op is) staat de uitslag in beeld: mini-leaderboard weg
		board.visible = state == State.RACING or state == State.COUNTDOWN
		board_timer -= get_process_delta_time()
		if board.visible and board_timer <= 0.0:
			board_timer = 0.25        # vier keer per seconde: rustig te lezen
			_update_board(rows)
	if trial:
		# tijdrit: geen tijdslimiet en geen tegenstanders; je record staat waar anders de klok staat
		board.visible = false
		time_label.text = Game.format_time(elapsed)
		time_label.add_theme_color_override("font_color", Color.WHITE)
	else:
		# race: je racetijd; strafseconden ernaast in rood (komen bij de finish erbij)
		time_label.text = Game.format_time(elapsed)
		time_label.add_theme_color_override("font_color", Color.WHITE)
	if trial:
		var rec: float = Game.best_trial(String(Game.current_level()["id"]))
		if not daily.is_empty():
			var db: Array = _daily_best()
			rec = float(db[0]) / 1000.0 if not db.is_empty() else 0.0
		elapsed_label.text = "RECORD  %s" % (Game.format_time(rec) if rec > 0.0 else "nog geen")
		if chase_name != "" and chase_name != "je record":
			elapsed_label.text += "   ·   TEGEN %s  %s" % [chase_name.to_upper(), Game.format_time(chase_time)]
	else:
		elapsed_label.text = ("STRAF  +%d s" % roundi(race_penalty)) if race_penalty > 0.0 else ""
		elapsed_label.add_theme_color_override("font_color", Color("ef5a4f"))
	var lap_text: String = ("RONDE %d / %d   " % [lap, laps]) if laps > 1 else ""
	if next_cp < cp_s.size():
		cp_label.text = lap_text + "CHECKPOINT %d / %d   >  %s" % [next_cp + 1, cp_s.size(), String(level.checkpoints[next_cp]["name"])]
	else:
		cp_label.text = "GEFINISHT"

func _hud_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.11, 0.62)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	return sb

# Drie regels: de coureur voor je, jij en de coureur achter je (ben je eerste of laatste,
# dan twee achter of twee voor je). Verschil in seconden: + = hij ligt voor, - = jij.
func _update_board(rows: Array) -> void:
	var me: int = race_pos - 1
	var first: int = clampi(me - 1, 0, maxi(rows.size() - 3, 0))
	var my_prog: float = player_progress()
	for k in range(board_rows.size()):
		var cells: Array = board_rows[k]
		var i: int = first + k
		var show: bool = i < rows.size()
		for c in range(3):
			cells[c].visible = show
		if not show:
			continue
		var row: Dictionary = rows[i]
		var is_me: bool = row["name"] == PLAYER_NAME
		cells[0].text = "%d" % (i + 1)
		cells[1].text = _shown_name(String(row["name"]))
		var rb: StyleBoxFlat = cells[3]
		rb.bg_color = Color(0.95, 0.85, 0.36, 0.9) if is_me else Color(0, 0, 0, 0)
		var col: Color = Color("141820") if is_me else Color.WHITE
		cells[0].add_theme_color_override("font_color", col)
		cells[1].add_theme_color_override("font_color", col)
		cells[0].add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0) if is_me else Color.BLACK)
		cells[1].add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0) if is_me else Color.BLACK)
		if is_me:
			cells[2].text = "%d / %d" % [race_pos, rows.size()]
			cells[2].add_theme_color_override("font_color", Color("141820"))
			cells[2].add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
			continue
		cells[2].add_theme_color_override("font_shadow_color", Color.BLACK)
		var gap := -1.0
		if i < me:
			var t: float = _gap_time(String(row["name"]), my_prog)
			if t >= 0.0:
				gap = race_clock - t
			cells[2].add_theme_color_override("font_color", Color("ff9a5a"))
			cells[2].text = ("+%s" % _secs(gap)) if gap >= 0.0 else "-"
		else:
			var t2: float = _gap_time(PLAYER_NAME, float(row["progress"]))
			if t2 >= 0.0:
				gap = race_clock - t2
			cells[2].add_theme_color_override("font_color", Color("7be07b"))
			cells[2].text = ("-%s" % _secs(gap)) if gap >= 0.0 else "-"

func _secs(t: float) -> String:
	if t >= 60.0:
		return "%d:%06.3f" % [int(t / 60.0), fmod(t, 60.0)]
	return "%.3f" % t

# Naam van een racer (jij of een tegenstander); "" voor politie en verkeer.
func racer_name(body: Node) -> String:
	if body == car:
		return PLAYER_NAME
	for d in rivals:
		if d.car == body:
			return d.driver_name
	return ""

# Plek van een flitspaal: het dichtstbijzijnde checkpoint (langs de weg gemeten).
func _camera_place(cam: Node3D) -> String:
	var L: float = level.route.length
	var s: float = level.route.closest_s(cam.global_position)
	var best := ""
	var bd := INF
	for i in range(cp_s.size()):
		var d: float = absf(float(cp_s[i]) - s)
		if level.route.closed:
			d = minf(d, L - d)
		if d < bd:
			bd = d
			best = String(level.checkpoints[i]["name"])
	return "de finish" if best == "START / FINISH" else best

func camera_measured(cam: Node3D, body: Node, kmh: int, over: bool) -> void:
	if free or trial or not (state == State.RACING or state == State.FINISHED):
		return
	var n: String = racer_name(body)
	if n == "":
		return
	flits_measured[n] = maxi(int(flits_measured.get(n, 0)), kmh)
	if over and (not flits.has(n) or kmh > int(flits[n][0])):
		flits[n] = [kmh, _camera_place(cam)]

func camera_destroyed(cam: Node3D, body: Node) -> void:
	if free or trial or not (state == State.RACING or state == State.FINISHED):
		return
	var n: String = racer_name(body)
	if n == "":
		n = "de politie" if police != null and body == police.car else "een verkeersdeelnemer"
	flits_sloop.append([_camera_place(cam), n])

# Samen racen: een flitspaal die hier omver ging, valt bij de anderen ook om.
func camera_net_knock(cam: Node3D, dir: Vector3, body: Node) -> void:
	if net_ghosts == null or not Game.mp_active():
		return
	var who: String = Game.player_name() if body == car else racer_name(body)
	net_ghosts.send_camera(cam.global_position, dir, who)

# Samen racen: een lantaarnpaal die hier omver ging, valt bij de anderen ook om.
func lamp_net_knock(i: int, dir: Vector3) -> void:
	if net_ghosts != null and Game.mp_active():
		net_ghosts.send_lamp(i, dir)

# Samen racen: een handwijzer die hier omver ging, valt bij de anderen ook om.
func breakaway_net_knock(node: Node3D, dir: Vector3) -> void:
	if net_ghosts != null and Game.mp_active():
		net_ghosts.send_breakaway(node.global_position, dir)

# Samen racen: een scooter of motor die hier valt, valt bij de anderen ook.
func rider_net_hit(rider: Node) -> void:
	if net_ghosts != null and Game.mp_active():
		var i: int = traffic.find(rider)
		if i >= 0:
			net_ghosts.send_rider(i)

func rider_remote_fall(i: int) -> void:
	if i >= 0 and i < traffic.size() and traffic[i].has_method("remote_fall"):
		traffic[i].remote_fall()

# Bericht van een ander: die paal valt hier ook om (en komt in het sloopklassement).
func camera_remote_knock(cam: Node3D, dir: Vector3, who: String) -> void:
	if cam.knock_remote(dir) and who != "" and (state == State.RACING or state == State.FINISHED):
		flits_sloop.append([_camera_place(cam), who])

# Melding van een flitspaal.
func flash_message(text: String) -> void:
	_big(text, 1.4, Color("f4f6ff"))

# Flitspaal omvergereden: geld (de tijd erbij verviel met de tijdslimiet, 22-12).
func camera_knocked(_sec: float) -> void:
	if twist == "flits" or twist == "snel":
		Sfx.play(self, "crash", -4.0)
		_invalid_run("FLITSER OMVER!")
		return
	if twist == "sloop":
		Sfx.play(self, "crash", -4.0)
		_penalty(-1.0, "FLITSER OMVER!")
		sloop_count += 1
		return
	if free or trial:
		Sfx.play(self, "crash", -4.0)
		_big("FLITSER OMVER!", 1.4, Color("7be07b"))
		if goals != null:
			goals.on_camera_knocked()
		return
	if state != State.RACING:
		return
	cash_cameras += CAMERA_BONUS
	Sfx.play(self, "crash", -4.0)
	Sfx.play(self, "coin", -5.0)
	_big("FLITSER OMVER!\n+%s" % Game.format_money(CAMERA_BONUS), 1.6, Color("7be07b"))

# Dagelijkse uitdaging: strafseconden erbij (de klok springt vooruit; de spookauto niet).
# Negatief = tijd eraf (sloopkogel).
func _penalty(sec: float, what: String) -> void:
	if state != State.RACING:
		return
	sec = maxf(sec, -elapsed)
	elapsed += sec
	penalty += sec
	_big("%s\n%s%d s" % [what, "+" if sec > 0.0 else "-", absi(roundi(sec))], 1.4, Color("ef5a4f") if sec > 0.0 else Color("7be07b"))

# Paal of handwijzer omvergereden (car.gd, alleen jouw auto).
func prop_knocked() -> void:
	if goals != null:
		goals.on_prop()
	if twist == "palen":
		_penalty(2.0, "PAAL OM!")
	elif twist == "sloop":
		_penalty(-1.0, "PAAL OM!")
		sloop_count += 1

# Netjes rijden: elke botsing kost tijd (een botsing die even duurt telt één keer).
var _last_bump := -10.0
func _daily_bump(_power: float) -> void:
	if twist != "netjes" or state != State.RACING or race_clock - _last_bump < 0.8:
		_last_bump = race_clock if twist == "netjes" else _last_bump
		return
	_last_bump = race_clock
	Sfx.play(self, "crash", -8.0)
	_penalty(3.0, "BOTSING!")

# Flitsen verplicht: minimum per flitser uit het ideale snelheidsprofiel van jouw auto (met
# staande start), SNEL_FACTOR daarvan, naar beneden op 5 km/u, en nooit minder dan de
# limiet + SNEL_ABOVE. Zo is het per stad en per auto haalbaar, maar wel vol gas.
const SNEL_FACTOR := 0.7
const SNEL_ABOVE := 25
const SNEL_WARN := 220.0      # m voor de flitser: minimum groot in beeld

func _snel_setup() -> void:
	var r = level.route
	var prof: PackedFloat32Array = profile_for(car, r)
	for cam in SpeedCamera.all:
		if not is_instance_valid(cam) or not is_ancestor_of(cam):
			continue
		var cs: float = r.closest_s(cam.global_position)
		var v := 0.0
		var d: float = START_S
		while d < cs:
			v = minf(prof[posmod(int(d / PROFILE_STEP), prof.size())], sqrt(v * v + 2.0 * car.accel_at(v) * PROFILE_STEP))
			d += PROFILE_STEP
		var need: int = maxi(int(cam.limit) + SNEL_ABOVE, int(floor(v * 3.6 * SNEL_FACTOR / 5.0)) * 5)
		snel_cams.append([cam, cs, need, false, false])
	snel_cams.sort_custom(func(a, b): return a[1] < b[1])

func _snel_warn() -> void:
	for e in snel_cams:
		if e[3]:
			continue
		var ds: float = float(e[1]) - player_s
		if ds > 0.0 and ds < SNEL_WARN:
			e[3] = true
			_big("FLITSER!  MINIMAAL %d KM/U" % int(e[2]), 2.2, Color("f3df68"))

# Een flitser heeft jouw snelheid gemeten (ook als je niet te hard reed).
func camera_passed(cam: Node3D, kmh: int) -> void:
	if goals != null:
		goals.on_camera(cam, kmh)
	if twist != "snel" or state != State.RACING:
		return
	for e in snel_cams:
		if e[0] == cam and not e[4]:
			e[4] = true
			e[3] = true
			if kmh < int(e[2]):
				_invalid_run("TE LANGZAAM!  %d km/u  (minimaal %d)" % [kmh, int(e[2])])
			else:
				_big("%d KM/U  GOED ZO!" % kmh, 1.2, Color("7be07b"))

# Flitsen verplicht: een flitser niet gepasseerd (eromheen gereden)?
func _snel_missed() -> bool:
	for e in snel_cams:
		if not e[4]:
			return true
	return false

# Niet geflitst worden: de rit is meteen voorbij en telt niet.
func _invalid_run(what: String) -> void:
	if state != State.RACING:
		return
	state = State.FINISHED
	car.controls_enabled = false
	_race_event("quit", 0)
	var why := "Vandaag mag je niet geflitst worden en geen flitser omrijden. Rem op tijd af tot onder de maximumsnelheid."
	if twist == "snel":
		why = "Vandaag moet je bij elke flitser minstens de aangegeven snelheid rijden, en er recht langs. Kom vol gas uit de bocht ervoor."
	_show_panel([["RIT ONGELDIG", 42, Color("ef5a4f")], [what, 24, Color.WHITE],
		[why, 18, Color("cfd3d6")]],
		[["Opnieuw", _retry], ["Menu", Game.go_menu]] if testing else [["Opnieuw", _retry], ["Ranglijst", func():
			Game.board_daily = true
			Game.menu_tab = "board"
			Game.go_menu()], ["Menu", Game.go_menu]])

# Geflitst: geen boete, maar de politie komt eraan (zie spawn_police).
var flash_rect: ColorRect
func _screen_flash() -> void:
	if flash_rect == null:
		return
	flash_rect.visible = true
	flash_rect.modulate.a = 0.6
	var tw := create_tween()
	tw.tween_property(flash_rect, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): flash_rect.visible = false)

func speeding_fine(kmh: int, limit: int) -> void:
	_screen_flash()
	if twist == "snel":
		Sfx.play(self, "flash", -3.0)     # hoort zo: alleen de flits, geen boete
		return
	if twist == "flits":
		Sfx.play(self, "flash", -3.0)
		_invalid_run("GEFLITST!  %d km/u  (max %d)" % [kmh, limit])
		return
	if free or trial:
		Sfx.play(self, "flash", -3.0)
		_big("GEFLITST!  %d km/u  (max %d)" % [kmh, limit], 1.4, Color("f4f6ff"))
		return
	if state != State.RACING:
		return
	Sfx.play(self, "flash", -3.0)
	_big("GEFLITST!  %d km/u  (max %d)" % [kmh, limit], 1.6, Color("ef5a4f"))
	spawn_police(kmh)

# ---------------------------------------------------------------- politie
const POLICE_FINE := 300
const POLICE_TIME := 5.0     # strafseconden bij een aanhouding (plus de boete)
const POLICE_ESCAPE_BONUS := 100
const POLICE_BEHIND := 120.0
# De politie groeit mee met jouw auto (inclusief upgrades): jouw rijwaarden maal deze
# factoren [snelheid, acceleratie, grip, remmen], op Normaal en op Moeilijk.
const POLICE_CAR := [[1.06, 1.15, 1.08, 1.05], [1.1, 1.22, 1.12, 1.08]]

# Na een flitser of een aangereden fietser: een politieauto start een eind achter je en komt achter je aan.
# Na een flitser niet op Makkelijk en niet vlak na een vorige achtervolging; na een fietser
# altijd. Nooit bij vrij rijden of als de politie uit staat, en maar één tegelijk.
func spawn_police(kmh: int, message := "", always := false, voice_kind := "flits") -> void:
	if free or trial or state != State.RACING or not Game.police_enabled():
		return
	if not always and (Game.difficulty() == 0 or police_cool > 0.0):
		return
	if police != null:
		return
	var r = level.route
	var s: float = player_s - POLICE_BEHIND
	if r.closed:
		s = fposmod(s, r.length)
	elif s < 5.0:
		return
	var l: float = float(level.traffic_lanes[0])
	if police_spare == null or not is_instance_valid(police_spare):
		_build_police_spare()
	var pc: ArcadeCar = police_spare
	police_spare = null
	pc.visible = true
	pc.process_mode = Node.PROCESS_MODE_INHERIT
	pc.transform = Transform3D(r.basis_at(s), r.pos_at(s) + r.right_at(s) * l + Vector3(0, 0.3, 0))
	pc.add_child(CarAudio.new())
	pc.drive_speed = absf(car.drive_speed) * 0.9
	pc.controls_enabled = true
	Sfx.note("politie erbij")
	_said = {}
	incidents = 0
	_incident_t = -100.0
	var p = pc.get_node("PoliceDriver")
	p.setup(self, pc, l, Game.difficulty() == 2)
	police = p
	var where: String = place()
	var what: String = message % where if message != "" else "Voertuig geflitst met extreem hoge snelheid %s." % where
	var lid: String = String(Game.current_level()["id"])
	chase_count += 1
	if chase_count == 1:
		police_radio("%s, OC. Spoedmelding met toestemming. %s Het betreft %s. Ik koppel je aan de melding." % [UNIT, what, _betreft()],
			"OC, %s, begrepen. Wij gaan kijken." % UNIT,
			["oc_call", "oc_%s_%s" % [voice_kind, lid], "oc_sig_" + _color_key(), "oc_koppel"], ["u_kijken"])
		return
	# Weer dezelfde auto: een lopend verhaal in plaats van steeds dezelfde oproep. Het OC
	# kent de auto al (geen kleur meer) en zegt hoe het de vorige keer afliep.
	var what_clip: String = "oc_%s_%s" % [voice_kind, lid]
	if message == "":
		what = "Voertuig wederom geflitst met extreem hoge snelheid %s." % where
		what_clip = "oc_wederom_" + lid
	var before: Array = PREVIOUS_CHASE.get(last_chase if chase_count == 2 else "", PREVIOUS_CHASE[""])
	var back: bool = last_chase == "kwijt" and chase_count == 2
	police_radio("%s, OC. Spoedmelding met toestemming. %s %s Ik koppel je opnieuw aan de melding." % [UNIT, what, before[0]],
		"OC, %s, begrepen. Wij gaan kijken." % UNIT if back else "OC, %s, begrepen. Wij pakken 'm opnieuw op." % UNIT,
		["oc_call", what_clip, before[1], "oc_koppel_opnieuw"], ["u_kijken" if back else "u_opnieuw"])

# Hoe de vorige achtervolging in deze race afliep (voor de vervolgoproep); "" = vanaf de
# derde keer of als die niet afliep.
var chase_count := 0
var last_chase := ""
const PREVIOUS_CHASE := {
	"kwijt": ["Het betreft het voertuig dat eerder uit zicht raakte.", "oc_eerder_kwijt"],
	"gestaakt": ["Het betreft het voertuig van de eerder gestaakte achtervolging.", "oc_eerder_gestaakt"],
	"staande": ["Bestuurder is eerder vandaag al staande gehouden.", "oc_eerder_staande"],
	"": ["Het betreft wederom hetzelfde voertuig.", "oc_eerder_weer"],
}

# Portofoon in politiejargon (zoals op C2000): de meldkamer roept de eenheid op, de
# eenheid antwoordt. Berichten wachten op hun beurt, zodat je ze allemaal kunt lezen.
const UNIT := "21-12"
const INCIDENT_WAIT := 6.0
const RADIO_SHOW := 4.2
var _radio_queue: Array = []
var _radio_reply: Array = []     # antwoord op het bericht dat nu klinkt: komt altijd meteen

# voice / reply_voice: de opnames (assets/radio/<naam>.wav) die achter elkaar klinken.
# still: controle vlak voor het uitspreken. Een bericht over hoe de achtervolging er nu
# voor staat ("wij zitten ervoor") moet dan nog kloppen, anders vervalt het, samen met
# het antwoord erop. max_wait > 0: vervalt ook als het langer moest wachten (een melding
# over iets wat je net deed, is na een tijdje geen nieuws meer).
func police_radio(text: String, reply := "", voice: Array = [], reply_voice: Array = [], still := Callable(), max_wait := 0.0) -> void:
	var r: Array = [_over(reply), reply_voice] if reply != "" else []
	_radio_queue.append([_over(text), voice, still, Time.get_ticks_msec() / 1000.0 + (max_wait if max_wait > 0.0 else 1e9), r])
	# te vol: eerst de oudste weg die mag vervallen (afloop en oproep blijven staan)
	while _radio_queue.size() > 4:
		var drop := 0
		for k in _radio_queue.size():
			if not (_radio_queue[k][2] as Callable).is_null():
				drop = k
				break
		Sfx.note("portofoon vol " + ",".join(_radio_queue[drop][1]))
		_radio_queue.remove_at(drop)
	if radio_timer <= 0.0:
		_radio_next()

func _radio_next() -> void:
	var item: Array = []
	if not _radio_reply.is_empty():
		item = _radio_reply
		_radio_reply = []
	while item.is_empty() and not _radio_queue.is_empty():
		item = _radio_queue.pop_front()
		if item.size() < 3 or (item[2] as Callable).is_null():
			break      # geen controle: altijd uitspreken
		var late: bool = Time.get_ticks_msec() / 1000.0 > float(item[3])
		# (de politieauto kan al weg zijn: dan is de controle ongeldig en vervalt het)
		if not late and (item[2] as Callable).is_valid() and bool((item[2] as Callable).call()):
			break
		Sfx.note("portofoon vervallen " + ",".join(item[1]))
		item = []
	if item.is_empty():
		radio_label.text = ""
		return
	# het antwoord komt direct na dit bericht
	if item.size() > 4:
		_radio_reply = item[4]
	var text: String = item[0]
	radio_label.text = "PORTOFOON   " + text
	# staat er nog meer klaar, dan iets sneller door, zodat het nieuws niet achterloopt
	radio_timer = maxf(RADIO_SHOW if _radio_queue.is_empty() else 3.2, text.length() / 26.0)
	# spreektoon, de opnames achter elkaar, en de squelch; het volgende bericht wacht tot
	# het gesprek klaar is
	var seq: Array = [Sfx.get_stream("radio_open")]
	var spoken := 0.3
	for n in item[1]:
		var st: AudioStream = _radio_clip(n)
		if st != null:
			seq.append(st)
			spoken += st.get_length()
	seq.append(Sfx.get_stream("radio_close"))
	spoken += 0.2
	if seq.size() > 2:
		radio_timer = maxf(radio_timer * 0.6, spoken + 0.35)
	Sfx.note("portofoon " + ",".join(item[1]))
	_radio_play(seq)

var _radio_player: AudioStreamPlayer
var _radio_seq: Array = []
var _radio_clips := {}

func _radio_play(seq: Array) -> void:
	if _radio_player == null:
		_radio_player = AudioStreamPlayer.new()
		_radio_player.bus = "SFX"
		_radio_player.volume_db = -4.0
		add_child(_radio_player)
		_radio_player.finished.connect(_radio_step)
	_radio_seq = seq
	_radio_step()

func _radio_step() -> void:
	if _radio_seq.is_empty():
		return
	_radio_player.stream = _radio_seq.pop_front()
	Sfx.hold(_radio_player.stream)     # afgespeeld = blijft geladen (zie Sfx.keep)
	_radio_player.play()

func _radio_clip(n: String) -> AudioStream:
	if not _radio_clips.has(n):
		var path := "res://assets/radio/%s.wav" % n
		_radio_clips[n] = load(path) if ResourceLoader.exists(path) else null
	return _radio_clips[n]

# Alvast laden wat in deze race gezegd kan worden (geen hapering bij de eerste melding).
func _radio_preload() -> void:
	var lid: String = String(Game.current_level()["id"])
	for n in ["oc_call", "oc_koppel", "oc_ack", "oc_ack_sig", "oc_sig_" + _color_key(),
			"oc_flits_" + lid, "oc_fiets_" + lid, "oc_scooter_" + lid, "oc_motor_" + lid,
			"u_kijken", "u_zicht", "u_stop", "u_roekeloos", "u_staande", "u_kwijt", "oc_staken", "u_staken", "oc_veiligheid",
			"oc_wederom_" + lid, "oc_koppel_opnieuw", "oc_eerder_kwijt", "oc_eerder_gestaakt", "oc_eerder_staande",
			"oc_eerder_weer", "u_opnieuw"]:
		_radio_clip(n)
	for sub in ["v", "d"]:
		for k in ["rood", "lamp", "snel", "berm", "spook", "uitzicht"]:
			_radio_clip("u_%s_%s" % [k, sub])
		for w in INCIDENT_WHAT:
			_radio_clip("u_aanr_%s_%s" % [w, sub])
	if not car.bumped.is_connected(_on_player_bump):
		car.bumped.connect(_on_player_bump)

func _color_key() -> String:
	return color_word(car.body_color if car != null else Color.RED)

# Elk bericht over de porto eindigt met "over".
# "een rode personenauto"; roze aan het eind van de zin, anders sprak de stem het uit als "rozen".
func _betreft() -> String:
	var w := _color_key()
	return "een personenauto in de kleur roze" if w == "roze" else "een %s personenauto" % w

static func _over(t: String) -> String:
	return t if t.ends_with("over.") else t + " Over."

# Waar het gebeurt: "in Heerlen", in de finale "op de Buitenring".
func place() -> String:
	var lv: Dictionary = Game.current_level()
	return "op de Buitenring" if String(lv["id"]) == "finale" else "in " + String(lv["name"])

# ---------------------------------------------------------------- meldingen tijdens een achtervolging
# Wat eenheid 21-12 ziet terwijl ze achter je zit: door rood, een aanrijding, een lantaarnpaal,
# heel hard, door de berm, op de verkeerde weghelft, uit zicht. Afwisselend "voertuig" en
# "verdachte". Na de tweede gevaarlijke actie zegt de OC "denk om uw veiligheid", na de derde
# staakt de OC de achtervolging in verband met de veiligheid (geen ontsnapbonus).
const INCIDENT_COOL := 6.0         # s tussen twee meldingen
const INCIDENTS_TO_STOP := 3
const INCIDENT_WHAT := ["personenauto", "bestelbus", "fietser", "scooter", "motorrijder"]
const INCIDENT_ONCE := ["snel", "berm", "spook", "uitzicht"]
const INCIDENT_DANGER := ["rood", "aanrijding", "lamp", "spook"]
var _said := {}
var incidents := 0
var _incident_t := -100.0
var _berm_t := 0.0
var _spook_t := 0.0

func chasing() -> bool:
	return police != null and is_instance_valid(police) and police.mode != 2 and state == State.RACING   # 2 = Mode.LEAVE (police.gd)

func police_report(kind: String, what := "") -> void:
	if not chasing():
		return
	if kind in INCIDENT_ONCE and _said.has(kind):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _incident_t < INCIDENT_COOL or not _radio_queue.is_empty() or not _radio_reply.is_empty():
		return
	_incident_t = now
	_said[kind] = true
	var d := randf() < 0.5
	var who: String = "Verdachte" if d else "Voertuig"
	var sub: String = "d" if d else "v"
	var line := ""
	var clip := ""
	match kind:
		"rood":
			line = "%s negeert het rode verkeerslicht." % who
			clip = "u_rood_" + sub
		"aanrijding":
			if not INCIDENT_WHAT.has(what):
				return
			line = "%s veroorzaakt een aanrijding met een %s." % [who, what]
			clip = "u_aanr_%s_%s" % [what, sub]
		"lamp":
			line = "%s rijdt een lantaarnpaal omver." % who
			clip = "u_lamp_" + sub
		"snel":
			line = "%s rijdt met zeer hoge snelheid." % who
			clip = "u_snel_" + sub
		"berm":
			line = "%s rijdt door de berm." % who
			clip = "u_berm_" + sub
		"spook":
			line = "%s rijdt op de verkeerde weghelft." % who
			clip = "u_spook_" + sub
		"uitzicht":
			line = "%s raakt uit zicht." % who
			clip = "u_uitzicht_" + sub
	if line == "":
		return
	var reply := ""
	var reply_voice: Array = []
	if kind in INCIDENT_DANGER:
		incidents += 1
		if incidents == INCIDENTS_TO_STOP - 1:
			reply = "%s, OC, begrepen. Denk om uw veiligheid." % UNIT
			reply_voice = ["oc_veiligheid"]
	# een melding over wat je net deed: alleen als de achtervolging dan nog loopt en hij
	# niet te lang moest wachten; die vlak voor het staken wacht niet
	if incidents < INCIDENTS_TO_STOP:
		police_radio("OC, %s. %s" % [UNIT, line], reply, [clip], reply_voice, chasing, INCIDENT_WAIT)
	else:
		police_radio("OC, %s. %s" % [UNIT, line], reply, [clip], reply_voice)
	if incidents >= INCIDENTS_TO_STOP:
		police._escaped(false)

# Botsing van jouw auto tijdens een achtervolging: met verkeer of een andere racer.
func _on_player_bump(power: float) -> void:
	if power < 5.0 or not chasing():
		return
	var h = car.last_hit
	if h == null or not is_instance_valid(h) or h == police.car:
		return
	if h is TrafficCar:
		police_report("aanrijding", "bestelbus" if h.is_van else "personenauto")
	elif h is ArcadeCar:
		police_report("aanrijding", "personenauto")

# Elk beeldje tijdens een achtervolging: heel hard, door de berm, verkeerde weghelft.
func _chase_watch(delta: float) -> void:
	if not chasing():
		_berm_t = 0.0
		_spook_t = 0.0
		return
	if car.speed_kmh() > 160:
		police_report("snel")
	_berm_t = _berm_t + delta if car.off_road else 0.0
	if _berm_t > 1.2:
		police_report("berm")
	# verkeerde weghelft: alleen op een gewone weg met verkeer in twee richtingen
	if level.traffic_lanes.size() == 1:
		var r = level.route
		var lat: float = (car.global_position - r.pos_at(player_s)).dot(r.right_at(player_s))
		_spook_t = _spook_t + delta if lat < -1.5 and not car.off_road else 0.0
		if _spook_t > 2.0:
			police_report("spook")

# Signalement van jouw auto voor de portofoon: "een rode personenauto".
func suspect(article := true) -> String:
	var c: Color = car.body_color if car != null else Color.RED
	return ("een " if article else "") + "%s personenauto" % color_word(c)

# Kleur in woorden, verbogen ("rode", "lichtblauwe"), voor de lakkleuren uit de garage.
static func color_word(c: Color) -> String:
	var h: float = c.h * 360.0
	if c.v < 0.18:
		return "zwarte"
	if c.s < 0.18:
		if c.v > 0.75:
			return "witte"
		return "grijze" if c.v > 0.3 else "zwarte"
	if h < 15.0 or h >= 345.0:
		return "donkerrode" if c.v < 0.6 else "rode"
	if h < 38.0:
		return "bruine" if c.v < 0.5 else "oranje"
	if h < 70.0:
		return "gele"
	if h < 165.0:
		return "donkergroene" if c.v < 0.45 else "groene"
	if h < 200.0:
		return "lichtblauwe"
	if h < 255.0:
		return "donkerblauwe" if c.v < 0.4 else "blauwe"
	if h < 300.0:
		return "paarse"
	return "roze"

func police_caught() -> void:
	police_cool = 25.0
	last_chase = "staande"
	police_radio("OC, %s. Voertuig staat stil, bestuurder staande gehouden. Wij gaan over tot aanhouding." % UNIT, "%s, OC, begrepen." % UNIT, ["u_staande"], ["oc_ack"])
	if state != State.RACING:
		return
	var fine: int = _scaled(POLICE_FINE)
	cash_fines += fine
	race_penalty += POLICE_TIME
	Sfx.play(self, "fail", -4.0)
	_big("AANGEHOUDEN!\n+%d s STRAF   BOETE  %s" % [int(POLICE_TIME), Game.format_money(fine)], 2.0, Color("6fa8ff"), false, true)

func police_escaped(earned := true) -> void:
	police_cool = 25.0
	last_chase = "kwijt" if earned else "gestaakt"
	if not earned:
		# hij was nog vlak bij je: geen ontsnapping, de politie heeft een andere melding
		police_radio("%s, OC. In verband met de veiligheid wordt de achtervolging gestaakt." % UNIT, "OC, %s, begrepen. Wij staken de achtervolging." % UNIT, ["oc_staken"], ["u_staken"])
		# niet ontsnapt (hij zat nog vlak bij je of jij reed te roekeloos): geen bonus, wel in beeld
		if state == State.RACING:
			_big("ACHTERVOLGING GESTAAKT", 2.0, Color("6fa8ff"), false, true)
		return
	police_radio("OC, %s. Voertuig uit zicht, wij zijn hem kwijt. Achtervolging gestaakt." % UNIT, "%s, OC, begrepen. Ik geef het signalement door aan de andere eenheden." % UNIT, ["u_kwijt"], ["oc_ack_sig"])
	if state != State.RACING:
		return
	cash_escape += POLICE_ESCAPE_BONUS
	Game.count_up(["politie"])
	Sfx.play(self, "coin", -5.0)
	_big("ONTSNAPT!\n+%s" % Game.format_money(POLICE_ESCAPE_BONUS), 2.0, Color("7be07b"), false, true)

func police_gone(p) -> void:
	if police == p:
		police = null
	# meteen de volgende klaarzetten, nu er toch niets gebeurt
	if police_spare == null:
		_build_police_spare.call_deferred()

# De politieauto wordt tijdens het laden gebouwd en weggezet (onzichtbaar, zonder
# natuurkunde), zodat het flitsen geen hapering geeft. Zijn materialen worden zo ook
# meegenomen in de voorbereiding van het laadscherm.
func _build_police_spare() -> void:
	# ook op Makkelijk: na een aangereden fietser komt de politie altijd
	if free or not Game.police_enabled():
		return
	var pc := ArcadeCar.new()
	pc.name = "Police"
	pc.ai = true
	pc.body_color = Color("f4f4f0")
	pc.car_style = "estate"
	pc.race_number = -1
	_apply_stats(pc, Game.car_stats(Game.selected_car()))
	var pf: Array = POLICE_CAR[1 if Game.difficulty() == 2 else 0]
	pc.max_forward_speed *= float(pf[0])
	pc.acceleration *= float(pf[1])
	pc.grip *= float(pf[2])
	pc.braking *= float(pf[3])
	# zijn snelheidsprofiel over de hele route alvast uitrekenen (dat is het zwaarste deel)
	pc.set_meta("profile", profile_for(pc, level.route))
	pc.process_mode = Node.PROCESS_MODE_DISABLED
	pc.visible = false
	pc.position = Vector3(0, -500, 0)
	world.add_child(pc)
	var p := Police.new()
	p.name = "PoliceDriver"
	pc.add_child(p)
	p.prepare(pc)
	police_spare = pc

# Fietser, scooter of motorrijder aangereden: strafseconden op je eindtijd (de eerste keer
# 5 s, daarna elke keer 10 s, zoals de tijdstraffen in de Formule 1), altijd, ook per
# ongeluk. En de politie komt altijd (ook op Makkelijk), tenzij de politie uit staat.
const RIDER_PENALTY := [5.0, 10.0]

func _rider_penalty() -> float:
	var sec: float = RIDER_PENALTY[mini(rider_hits, RIDER_PENALTY.size() - 1)]
	rider_hits += 1
	race_penalty += sec
	return sec
# scooter of motor aangereden: zelfde straf als bij een fietser
func rider_hit(kind: String) -> void:
	var who: String = "SCOOTER" if kind == "scooter" else "MOTORRIJDER"
	if free or trial:
		_big("PAS OP, %s!" % who, 1.4, Color("ef5a4f"))
		return
	if state != State.RACING:
		return
	police_report("aanrijding", "scooter" if kind == "scooter" else "motorrijder")
	var sec := _rider_penalty()
	Sfx.play(self, "fail", -3.0)
	_big("%s AANGEREDEN!\n+%d s STRAF" % [who, int(sec)], 1.8, Color("ef5a4f"))
	spawn_police(0, "Aanrijding met " + ("een scooter" if kind == "scooter" else "een motorrijder") + " %s, voertuig rijdt door.", true, "scooter" if kind == "scooter" else "motor")

func cyclist_hit() -> void:
	if free or trial:
		_big("PAS OP, FIETSER!", 1.4, Color("ef5a4f"))
		return
	if state != State.RACING:
		return
	police_report("aanrijding", "fietser")
	var sec := _rider_penalty()
	Sfx.play(self, "fail", -3.0)
	_big("FIETSER AANGEREDEN!\n+%d s STRAF" % int(sec), 1.8, Color("ef5a4f"))
	spawn_police(0, "Aanrijding met een fietser %s, voertuig rijdt door.", true, "fiets")

# Door rood gereden: net als een flitser omverrijden levert dat juist iets op (een
# klein bedrag, want of het licht net rood is, is vooral geluk).
const RED_LIGHT_BONUS := 50
func red_light_fine() -> void:
	if free or trial:
		# levert hier niets op: staat je tussentijd nog in beeld, dan laten we hem weg (22-12:
		# later tonen voelt willekeurig, eroverheen haalt je tussentijd weg)
		if _big_lock <= 0.0:
			_big("DOOR ROOD!", 1.2, Color("f4f6ff"))
		return
	if state != State.RACING:
		return
	police_report("rood")
	cash_red += RED_LIGHT_BONUS
	Sfx.play(self, "coin", -5.0)
	_big("DOOR ROOD!\n+%s" % Game.format_money(RED_LIGHT_BONUS), 1.4, Color("7be07b"))

# Boetebedrag voor dit level: 50% in het eerste level, oplopend tot 100% in de finale,
# afgerond op tientallen.
func _scaled(amount: int) -> int:
	var n: int = maxi(1, Game.LEVELS.size() - 1)
	var f: float = 0.5 + 0.5 * float(Game.current_index) / float(n)
	return maxi(10, int(round(float(amount) * f / 10.0)) * 10)

# Prijzengeld voor plaats pos (1-8) in dit level.
func prize_for(pos: int) -> int:
	var base: int = PRIZE_BASE + PRIZE_PER_LEVEL * Game.current_index
	var f: float = PRIZE_DIFF[clampi(Game.difficulty(), 0, 2)]
	return int(round(float(base) * float(PRIZE_SHARE[clampi(pos - 1, 0, 7)]) * f / 10.0)) * 10

# Rekent af aan het eind van de race en geeft de regels voor het eindscherm.
func _payout(pos: int) -> Array:
	var prize: int = prize_for(pos) if pos > 0 else 0
	# boetes gaan alleen van wat je deze race verdient af (nooit van je spaargeld), en
	# hoogstens de helft daarvan: goed rijden levert altijd iets op
	var earned: int = prize + cash_cameras + cash_red + cash_escape + cash_clean
	var charged: int = mini(cash_fines, int(float(earned) * FINE_CAP))
	var total: int = earned - charged
	if not paid:
		paid = true
		Game.add_money(total)
	# kort: "+€ 1.000 prijs   +€ 250 flitsers   -€ 50 boetes   =  +€ 1.200"
	var parts: Array = []
	if prize > 0:
		parts.append("+%s prijs" % Game.format_money(prize))
	if cash_cameras > 0:
		parts.append("+%s flitsers" % Game.format_money(cash_cameras))
	if cash_red > 0:
		parts.append("+%s door rood" % Game.format_money(cash_red))
	if cash_escape > 0:
		parts.append("+%s ontsnapt" % Game.format_money(cash_escape))
	if cash_clean > 0:
		parts.append("+%s netjes gereden" % Game.format_money(cash_clean))
	if cash_fines > 0:
		parts.append("-%s boetes%s" % [Game.format_money(charged), " (max.)" if charged < cash_fines else ""])
	var line: String = ("   ".join(parts) if parts.size() > 0 else "geen inkomsten") + "   =  %s%s" % ["+" if total >= 0 else "", Game.format_money(total)]
	return [[line, 16, Color("7be07b") if total >= 0 else Color("ef5a4f")], ["Saldo: %s" % Game.format_money(Game.money()), 18, Color("f3df68")]]

# Melding midden boven in beeld. Gewone meldingen (checkpoint, flitser, ronde) klein en hoog in
# de lucht, zodat ze de weg en het verkeer niet bedekken; het aftellen (big = true) groot, want
# dan sta je toch stil.
# important: de afloop van een achtervolging (ontsnapt, aangehouden, gestaakt) blijft staan;
# een gewone melding die dan binnenkomt (checkpoint, camera ...) wacht tot hij weg is.
var _big_lock := 0.0
var _big_next: Array = []
func _big(text: String, hold: float, color: Color, big := false, important := false) -> void:
	if _big_lock > 0.0 and not important:
		_big_next = [text, hold, color, big]
		return
	if important:
		_big_lock = hold
	big_label.text = text
	big_label.add_theme_font_size_override("font_size", 54 if big else 32)
	big_label.position.y = 150.0 if big else 92.0
	big_label.add_theme_color_override("font_color", color)
	big_timer = hold if hold > 0.0 else 0.0

const PANEL_TEXT_W := 620.0
func _show_panel(lines: Array, buttons: Array, extra: Control = null) -> void:
	# oude inhoud meteen uit het paneel halen (queue_free alleen gebeurt pas later, en dan
	# telt die nog mee bij de grootte: het paneel werd dan soms twee keer zo lang)
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	for ln in lines:
		var l := Label.new()
		l.text = String(ln[0])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", int(ln[1]))
		l.add_theme_color_override("font_color", ln[2])
		# lange zinnen over meer regels, zodat het paneel niet het hele scherm breed wordt
		# (dan stonden de knoppen er verloren in)
		if l.get_combined_minimum_size().x > PANEL_TEXT_W:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = PANEL_TEXT_W
		panel_box.add_child(l)
	if extra != null:
		panel_box.add_child(extra)
	var first: Button = null
	# Knoppen altijd in twee kolommen, en Opnieuw en Menu altijd op dezelfde plek: Opnieuw
	# rechtsboven, Menu daaronder; de rest vult de vakjes links (en daarna de rijen eronder).
	# Het paneel wordt zo neergezet dat de knoppen steeds op dezelfde hoogte beginnen (zie
	# _place_panel). Zo zit Opnieuw tijdens de rit (pauze) en na de finish op dezelfde plek.
	var cells: Array = _button_cells(buttons)
	var grid := GridContainer.new()
	grid.columns = 2 if cells.size() > 1 else 1
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel_box.add_child(grid)
	var made: Array[Control] = []
	for b in cells:
		if b == null:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(250, 44)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_child(gap)
			made.append(gap)
			continue
		var btn := Button.new()
		btn.text = String(b[0])
		btn.custom_minimum_size = Vector2(250, 44)
		btn.add_theme_font_size_override("font_size", 22)
		btn.pressed.connect(b[1])
		_panel_button_style(btn)
		grid.add_child(btn)
		made.append(btn)
		if b == buttons[0]:
			first = btn   # focus (toetsenbord/controller) blijft op de eerste knop van de lijst
	# alle vakjes even breed (de breedste knop bepaalt), netjes in het midden
	var w := 0.0
	for c in made:
		w = maxf(w, c.get_combined_minimum_size().x)
	for c in made:
		c.custom_minimum_size.x = w
	panel.visible = true
	panel.modulate.a = 0.0
	panel_box.reset_size()
	panel.reset_size()
	panel.call_deferred("reset_size")
	# ook panelen met één knop (Doelen, Terug) opnieuw neerzetten: anders bleef de hoogte van
	# het vorige paneel (pauzemenu) staan en hing een lang paneel onder het scherm uit
	_place_panel(grid, cells.size() > 1)
	if first != null:
		first.call_deferred("grab_focus")

# Vaste vakjes: [links, rechts] per rij. Opnieuw rechts in rij 1, Menu rechts in rij 2.
func _button_cells(buttons: Array) -> Array:
	if buttons.size() <= 1:
		return buttons.duplicate()
	var retry: Variant = null
	var menu: Variant = null
	var rest: Array = []
	for b in buttons:
		var t := String(b[0])
		if retry == null and t.begins_with("Opnieuw"):
			retry = b
		elif menu == null and t == "Menu":
			menu = b
		else:
			rest.append(b)
	if retry == null and menu == null and buttons.size() == 2:
		return buttons.duplicate()      # bijv. Grafiek en Terug: naast elkaar
	var cells: Array = [null, retry, null, menu]
	var i := 0
	for slot in [0, 2]:
		if i < rest.size():
			cells[slot] = rest[i]
			i += 1
	while i < rest.size():
		cells.append(rest[i])
		i += 1
	if cells.size() % 2 == 1:
		cells.append(null)
	# lege rij 2 (geen Menu en niets links): weg
	if cells[2] == null and cells[3] == null and cells.size() == 4:
		cells.resize(2)
	return cells

# Paneel zo neerzetten dat de bovenkant van de knoppen steeds op dezelfde hoogte staat
# (BUTTONS_Y van de schermhoogte); de tekst erboven groeit omhoog. Past het niet, dan
# schuift het paneel zo weinig mogelijk terug binnen beeld.
const BUTTONS_Y := 0.56
func _place_panel(grid: Control, fixed_buttons := true) -> void:
	await get_tree().process_frame
	if not is_instance_valid(grid) or not grid.is_inside_tree() or not panel.visible:
		panel.modulate.a = 1.0
		return
	panel.reset_size()
	var parent_rect: Rect2 = (panel.get_parent() as Control).get_global_rect()
	var gy: float = grid.global_position.y - panel.global_position.y
	var want: float = parent_rect.size.y * BUTTONS_Y - gy
	if not fixed_buttons:
		want = (parent_rect.size.y - panel.size.y) * 0.5
	var top: float = clampf(want, 8.0, maxf(8.0, parent_rect.size.y - panel.size.y - 8.0))
	panel.global_position.y = parent_rect.position.y + top
	# ook horizontaal in het midden (een breder paneel groeide anders alleen naar rechts)
	panel.global_position.x = parent_rect.position.x + maxf(8.0, (parent_rect.size.x - panel.size.x) * 0.5)
	panel.modulate.a = 1.0

func _label(value: String, at: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label
