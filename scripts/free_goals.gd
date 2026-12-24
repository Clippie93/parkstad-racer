extends Node3D
# Doelen bij vrij rijden: per stad 7 opdrachten (Game.FREE_GOALS), zodat vrij rijden ook iets
# te doen heeft. race.gd meldt wat er gebeurt (bezienswaardigheid gepasseerd, flitser, paal
# omver); vlaaien, topsnelheid, donuts en de sprint houdt dit script zelf bij. Een gehaald
# doel staat in het profiel (Game.set_goal_done) en levert geld op; alle 7 samen een gouden
# ster bij de stad en een speciale lakkleur in de garage.
const Sfx = preload("res://scripts/sfx.gd")
const SpeedCamera = preload("res://scripts/speed_camera.gd")
const PROFILE_STEP := 2.0       # zelfde stap als race.gd (profile_for)

const VLAAI_RADIUS := 3.4      # m (horizontaal) om een vlaai op te pakken
const DONUT_TURNS := 3
const DONUT_NEAR := 90.0       # m van een bezienswaardigheid (was 70; 22-12: zichtbaar = erbij)
const SPRINT_FACTOR := 1.25    # sprinttijd: ideale tijd van jouw auto + 25% (er rijdt verkeer)
const TOP_FACTOR := 0.95       # topsnelheid: 95% van wat de startauto hier ideaal haalt
const NOTE_T := 3.0
const GOLD := Color("f3df68")
const VLAAI_FILLS := [Color("8e1b2a"), Color("e69a3a"), Color("f1e4c0"), Color("4a2340")]   # kers, abrikoos, rijst, pruim

var race
var city := ""
var top_kmh := 0
var best_kmh := 0
var vlaaien: Array = []        # [nummer, node]
var toured := {}               # bezienswaardigheden deze rit
var cams: Array = []
var flits_ok := {}             # flitser -> true: deze rit netjes gepasseerd
var flits_broken := false      # een flitser ligt om: pas weer na opnieuw beginnen
var sloop := 0
var overtaken := 0             # finale: ingehaald zonder te botsen
var _gaps := {}                # verkeer -> afstand voor je (m, over de route) vorige keer
var _passed := {}              # al meegeteld: pas weer als hij ver weg is geweest
var donut_acc := 0.0
var donut_idle := 0.0
var donut_shown := 0
var last_yaw := 0.0
var sprint_a := 0
var sprint_b := 1
var sprint_limit := 0.0
var sprint_t := -1.0           # < 0: niet bezig
var note := ""
var note_t := 0.0
var _crust: StandardMaterial3D
var _fills: Array = []

func setup(r) -> void:
	race = r
	city = String(Game.current_level()["id"])
	for cam in SpeedCamera.all:
		if is_instance_valid(cam) and cam.is_inside_tree():
			cams.append(cam)
	_top_target()
	_sprint_setup()
	_place_vlaaien()
	if city == Game.OVERTAKE_CITY:
		race.car.bumped.connect(_on_bump)
	last_yaw = race.car.global_rotation.y
	var n: int = Game.goals_count(city)
	if n < Game.FREE_GOALS.size():
		_note("Doelen: %d van %d gehaald  (lijst: pauze > Doelen)" % [n, Game.FREE_GOALS.size()], 8.0)
	else:
		_note("Alle doelen gehaald in %s!" % String(Game.current_level()["name"]), 5.0)

# ------------------------------------------------------------------ meldingen van race.gd
func on_landmark(i: int) -> void:
	toured[i] = true
	var count: int = race.cp_s.size()
	if not Game.goal_done(city, "tour"):
		if toured.size() >= count:
			_done("tour")
		else:
			_note("Rondleiding: %d / %d" % [toured.size(), count])
	if i == sprint_b and sprint_t >= 0.0:
		if sprint_t <= sprint_limit:
			_done("sprint")
			if Game.goal_done(city, "sprint"):
				_note("Sprint: %s s" % _sec(sprint_t))
		else:
			_note("Sprint: te laat (%s s)" % _sec(sprint_t))
		sprint_t = -1.0
	if i == sprint_a:
		sprint_t = 0.0

func on_camera(cam: Node3D, kmh: int) -> void:
	if not cams.has(cam) or Game.goal_done(city, "flits"):
		return
	if flits_broken:
		_note("Flitserkoning: er ligt een flitser om, begin opnieuw (pauze)")
		return
	if kmh > int(cam.limit) + 10:
		flits_ok.clear()
		_note("Flitserkoning: geflitst, de teller begint opnieuw")
		return
	flits_ok[cam] = true
	if flits_ok.size() >= cams.size():
		_done("flits")
	else:
		_note("Flitserkoning: %d / %d netjes" % [flits_ok.size(), cams.size()])

func on_camera_knocked() -> void:
	if not Game.goal_done(city, "flits"):
		flits_broken = true
	on_prop()

func on_prop() -> void:
	if city == Game.OVERTAKE_CITY:
		return
	sloop += 1
	if Game.goal_done(city, "sloop"):
		return
	if sloop >= Game.SLOOP_GOAL:
		_done("sloop")
	else:
		_note("Sloopkogel: %d / %d" % [sloop, Game.SLOOP_GOAL])

# Finale: verkeer op jouw rijbaan inhalen. Telt als het van voor je naar achter je gaat terwijl
# je in de rijrichting rijdt; dezelfde auto pas opnieuw als hij PASS_AGAIN m weg is geweest.
const PASS_NEAR := 20.0
const PASS_AGAIN := 150.0
func _overtakes() -> void:
	var r = race.level.route
	var fwd: bool = race.car.velocity.dot(r.dir_at(race.player_s)) > 5.0
	for t in race.traffic:
		if not is_instance_valid(t) or t.oncoming:
			continue
		var gap: float = fposmod(t.s - race.player_s + r.length * 0.5, r.length) - r.length * 0.5
		var was: float = _gaps.get(t, gap)
		_gaps[t] = gap
		if absf(gap) > PASS_AGAIN:
			_passed.erase(t)
		if fwd and was > 0.0 and was < PASS_NEAR and gap <= 0.0 and gap > -PASS_NEAR and not _passed.has(t):
			_passed[t] = true
			overtaken += 1
			if overtaken >= Game.OVERTAKE_GOAL:
				_done("sloop")
				return
			_note("Inhaalkoning: %d / %d" % [overtaken, Game.OVERTAKE_GOAL])

func _on_bump(_power: float) -> void:
	if overtaken > 0 and not Game.goal_done(city, "sloop"):
		overtaken = 0
		_note("Inhaalkoning: gebotst, de teller begint opnieuw")

# ------------------------------------------------------------------ zelf bijhouden
func _process(delta: float) -> void:
	if race == null or race.car == null:
		return
	note_t -= delta
	var car: Node3D = race.car
	var t: float = Time.get_ticks_msec() / 1000.0
	for i in range(vlaaien.size() - 1, -1, -1):
		var v: Node3D = vlaaien[i][1]
		v.rotation.y = t * 1.4 + float(vlaaien[i][0])
		v.position.y = float(v.get_meta("y")) + sin(t * 2.4 + float(vlaaien[i][0])) * 0.15
		var d: Vector3 = car.global_position - v.global_position
		if Vector2(d.x, d.z).length() < VLAAI_RADIUS and absf(d.y) < 4.0:
			_pick_vlaai(i)
	var kmh: int = car.speed_kmh()
	best_kmh = maxi(best_kmh, kmh)
	if kmh >= top_kmh and not Game.goal_done(city, "top"):
		_done("top")
	if sprint_t >= 0.0:
		sprint_t += delta
		if sprint_t > sprint_limit + 0.05:
			_note("Sprint: te laat. Probeer het opnieuw vanaf %s" % _cp_name(sprint_a))
			sprint_t = -1.0

func _physics_process(delta: float) -> void:
	if race == null or race.car == null:
		return
	if city == Game.OVERTAKE_CITY and not Game.goal_done(city, "sloop"):
		_overtakes()
	var car = race.car
	var yaw: float = car.global_rotation.y
	var d: float = wrapf(yaw - last_yaw, -PI, PI)
	last_yaw = yaw
	if car.donut_now:
		donut_idle = 0.0
		if absf(donut_acc) > 0.5 and signf(d) != signf(donut_acc) and absf(d) > 0.001:
			donut_acc = 0.0        # de andere kant op: opnieuw tellen
			donut_shown = 0
		donut_acc += d
		var turns: int = int(absf(donut_acc) / TAU)
		if turns > donut_shown:
			donut_shown = turns
			if turns >= DONUT_TURNS and not Game.goal_done(city, "donut"):
				if _near_landmark(car.global_position):
					_done("donut")
				else:
					_note("%d donuts! Nu nog bij een bezienswaardigheid" % turns)
	else:
		donut_idle += delta
		if donut_idle > 0.8:
			donut_acc = 0.0
			donut_shown = 0

# Regel onder "VOLGENDE" in de HUD (leeg = niets te melden).
func hud_text() -> String:
	if sprint_t >= 0.0:
		return "SPRINT naar %s:  %s / %d s" % [_cp_name(sprint_b), _sec(sprint_t), int(sprint_limit)]
	if race.car.donut_now and donut_acc != 0.0 and not Game.goal_done(city, "donut"):
		return "DONUTS: %d / %d" % [int(absf(donut_acc) / TAU), DONUT_TURNS]
	if note_t > 0.0:
		return note
	return ""

# [naam, uitleg, stand, gehaald]
func describe(id: String) -> Array:
	var done: bool = Game.goal_done(city, id)
	var name: String = Game.goal_name(city, id)
	match id:
		"tour":
			return [name, "Kom langs alle %d bezienswaardigheden" % race.cp_s.size(), "%d / %d" % [toured.size(), race.cp_s.size()], done]
		"vlaai":
			var where := "langs de weg, ook tussen de vangrails" if race.level.dual else "langs de weg en op het fietspad"
			return [name, "Vind de %d vlaaien, %s" % [Game.VLAAI_COUNT, where], "%d / %d" % [Game.vlaai_count(city), Game.VLAAI_COUNT], done]
		"flits":
			return [name, "Langs alle %d flitsers zonder geflitst te worden, in één rit" % cams.size(),
				"ligt om" if flits_broken else "%d / %d" % [flits_ok.size(), cams.size()], done]
		"sloop":
			if city == Game.OVERTAKE_CITY:
				return [name, "Haal %d auto's of motoren in zonder te botsen" % Game.OVERTAKE_GOAL, "%d / %d" % [mini(overtaken, Game.OVERTAKE_GOAL), Game.OVERTAKE_GOAL], done]
			return [name, "Rij %d palen, borden of flitsers omver, in één rit" % Game.SLOOP_GOAL, "%d / %d" % [mini(sloop, Game.SLOOP_GOAL), Game.SLOOP_GOAL], done]
		"top":
			return [name, "Haal %d km/u" % top_kmh, "%d km/u" % best_kmh, done]
		"donut":
			return [name, "Draai %d donuts achter elkaar bij een bezienswaardigheid (handrem + gas + sturen)" % DONUT_TURNS, "", done]
		"sprint":
			return [name, "Van %s naar %s in %d s (met deze auto)" % [_cp_name(sprint_a), _cp_name(sprint_b), int(sprint_limit)], "", done]
	return [name, "", "", done]

# ------------------------------------------------------------------ intern
func _done(id: String) -> void:
	if not Game.set_goal_done(city, id):
		return
	var name: String = describe(id)[0]
	Sfx.play(race, "coin", -4.0)
	race._big("DOEL GEHAALD: %s\n+%s" % [name.to_upper(), Game.format_money(Game.GOAL_MONEY)], 2.4, GOLD)
	if Game.city_starred(city):
		var paint := ""
		for sp in Game.Catalog.SPECIAL_PAINTS:
			if String(sp[0]) == city:
				paint = String(sp[1])
		await get_tree().create_timer(2.6, false).timeout
		if not is_inside_tree():   # intussen terug naar het menu
			return
		Sfx.play(race, "checkpoint", -2.0)
		race._big("ALLE DOELEN IN %s!\nGouden ster + nieuwe lak: %s" % [String(Game.current_level()["name"]).to_upper(), paint], 4.0, GOLD)
		if Game.all_starred():
			await get_tree().create_timer(4.4, false).timeout
			Sfx.play(race, "checkpoint", -2.0)
			race._big("HEEL PARKSTAD UITGESPEELD!\nGouden ster bij je naam op de ranglijsten", 5.0, GOLD)
	else:
		_note("Doelen: %d van %d gehaald" % [Game.goals_count(city), Game.FREE_GOALS.size()], 4.0)

func _note(text: String, hold: float = NOTE_T) -> void:
	note = text
	note_t = hold

func _sec(t: float) -> String:
	return ("%.1f" % t).replace(".", ",")

func _cp_name(i: int) -> String:
	if i >= 0 and i < race.level.checkpoints.size() and String(race.level.checkpoints[i]["name"]) == "START / FINISH":
		return "DE START"
	return String(race.level.checkpoints[i]["name"]) if i >= 0 and i < race.level.checkpoints.size() else ""

# Bij een bezienswaardigheid: dichtbij het punt van de bezienswaardigheid zelf, of bij zijn
# checkpointpoort. Die staat 70 m ervoor op de route (22-12: een collega draaide donuts vlak
# voor de poort van Kasteel Strijthagen, "VOLGENDE ... 10 m", en dat telde niet).
const DONUT_NEAR_GATE := 60.0
func _near_landmark(p: Vector3) -> bool:
	for i in range(race.level.checkpoints.size()):
		var a: Vector3 = race.level.checkpoints[i]["at"]
		if Vector2(p.x - a.x, p.z - a.z).length() < DONUT_NEAR:
			return true
		if i < race.cp_s.size():
			var gate: Vector3 = race.level.route.pos_at(race.cp_s[i])
			if Vector2(p.x - gate.x, p.z - gate.z).length() < DONUT_NEAR_GATE:
				return true
	return false

# Topsnelheid: wat de startauto (zonder upgrades) hier op het snelste stuk ideaal haalt,
# maal TOP_FACTOR, naar beneden op 5 km/u. Zo is het met elke auto te halen.
func _top_target() -> void:
	var ref = race.car.get_script().new()
	race._apply_stats(ref, Game.Catalog.CARS[0])
	var prof: PackedFloat32Array = race.profile_for(ref, race.level.route)
	ref.free()
	var vmax := 0.0
	for v in prof:
		vmax = maxf(vmax, v)
	top_kmh = int(floor(vmax * 3.6 * TOP_FACTOR / 5.0)) * 5

# Sprint: het langste stuk tussen twee bezienswaardigheden die na elkaar komen; de tijd uit
# het ideale profiel van jouw eigen auto (vliegende start) plus SPRINT_FACTOR.
func _sprint_setup() -> void:
	var r = race.level.route
	var cps: Array = race.cp_s
	var n: int = cps.size()
	var best := -1.0
	for i in range(n):
		var j: int = (i + 1) % n
		var d: float = fposmod(float(cps[j]) - float(cps[i]), r.length)
		if d > best:
			best = d
			sprint_a = i
			sprint_b = j
	var prof: PackedFloat32Array = race.profile_for(race.car, r)
	var t := 0.0
	var s: float = cps[sprint_a]
	var m: int = prof.size()
	var walked := 0.0
	while walked < best:
		t += PROFILE_STEP / maxf(prof[posmod(int((s + walked) / PROFILE_STEP), m)], 1.0)
		walked += PROFILE_STEP
	sprint_limit = ceilf(t * SPRINT_FACTOR)

# Vaste plekken per stad (zelfde zaad = zelfde plekken, ook na een update): verspreid over
# de route, afwisselend aan de stoeprand en op het fietspad, links of rechts. Op de
# gescheiden Buitenring alleen op jouw rijbaan.
func vlaai_spots() -> Array:
	var lv = race.level
	var r = lv.route
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lv.seed_value) * 31 + 7
	var out: Array = []
	for k in range(Game.VLAAI_COUNT):
		var s: float = fposmod(r.length * (float(k) + rng.randf_range(0.25, 0.75)) / float(Game.VLAAI_COUNT), r.length)
		var side := 1.0
		var off: float
		if lv.dual:
			off = rng.randf_range(1.8, float(lv.road_hw) - 1.4)
		else:
			side = -1.0 if rng.randf() < 0.5 else 1.0
			off = (float(lv.road_hw) - 1.3) if rng.randf() < 0.5 else (float(lv.road_hw) + lv.CURB_W + lv.BIKE_W * 0.5)
		out.append(r.pos_at(s) + r.right_at(s) * side * off)
	return out

func _place_vlaaien() -> void:
	_crust = StandardMaterial3D.new()
	_crust.albedo_color = Color("c98a4b")
	_crust.emission_enabled = true
	_crust.emission = Color("5a3a1a")
	for c in VLAAI_FILLS:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c * 0.35
		_fills.append(m)
	var spots: Array = vlaai_spots()
	for k in range(spots.size()):
		if Game.vlaai_found(city, k):
			continue
		var node := _vlaai_mesh(_fills[k % _fills.size()])
		node.position = spots[k] + Vector3(0, 1.3, 0)
		node.set_meta("y", node.position.y)
		add_child(node)
		vlaaien.append([k, node])

func _vlaai_mesh(fill: Material) -> Node3D:
	var root := Node3D.new()
	root.name = "Vlaai"
	var tilt := Node3D.new()
	tilt.rotation.x = deg_to_rad(62.0)     # bijna rechtop, als een munt: van voren goed te zien
	tilt.scale = Vector3.ONE * 1.6
	root.add_child(tilt)
	var crust := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.62
	cm.bottom_radius = 0.55
	cm.height = 0.16
	cm.radial_segments = 20
	cm.rings = 1
	crust.mesh = cm
	crust.material_override = _crust
	tilt.add_child(crust)
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.53
	tm.bottom_radius = 0.53
	tm.height = 0.04
	tm.radial_segments = 20
	tm.rings = 1
	top.mesh = tm
	top.position.y = 0.08
	top.material_override = fill
	tilt.add_child(top)
	# traliewerk van deeg
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.03, 0.07)
	for a in [0.0, PI * 0.5]:
		for x in [-0.25, 0.0, 0.25]:
			var bar := MeshInstance3D.new()
			bar.mesh = bm
			bar.material_override = _crust
			var b := Basis(Vector3.UP, a)
			bar.transform = Transform3D(b, b * Vector3(0, 0.11, x))
			bar.scale.x = sqrt(maxf(0.0, 1.0 - 4.0 * x * x))
			tilt.add_child(bar)
	return root

func _pick_vlaai(i: int) -> void:
	var k: int = vlaaien[i][0]
	var node: Node3D = vlaaien[i][1]
	vlaaien.remove_at(i)
	node.queue_free()
	Game.set_vlaai_found(city, k)
	var n: int = Game.vlaai_count(city)
	Sfx.play(race, "coin", -6.0)
	if n >= Game.VLAAI_COUNT:
		_done("vlaai")
	else:
		race._big("VLAAI!  %d / %d" % [n, Game.VLAAI_COUNT], 1.4, GOLD)
