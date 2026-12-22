extends Node
# Samen racen, fase 1 (zie MULTIPLAYER_PLAN.md): je eigen auto gaat ~15 keer per seconde
# naar de andere spelers in de kamer, en hun auto's verschijnen hier als spookauto's
# (nog zonder botsen) met hun naam erboven. Alleen spelers in hetzelfde level zijn te zien.
#
# De spookauto's worden getoond waar ze naar verwachting NU zijn: de laatste positie plus
# snelheid x (servertijd nu - servertijd van het bericht), en daar vloeiend naartoe. Zo
# staan ze ook goed naast het verkeer (dat op elk scherm op dezelfde plek rijdt).
const CarLook = preload("res://scripts/car_look.gd")
const Sfx = preload("res://scripts/sfx.gd")
const GhostCar = preload("res://scripts/net_ghost_car.gd")
const SpeedCamera = preload("res://scripts/speed_camera.gd")
const Breakaway = preload("res://scripts/levels/breakaway.gd")

const SEND_EVERY := 1.0 / 15.0
const LOOK_EVERY := 5.0          # uiterlijk (auto, kleur, naam) af en toe opnieuw sturen
const PREDICT_MAX := 0.35        # hoogstens zo ver vooruit voorspellen (s)
const SNAP_DIST := 12.0          # verder ernaast: meteen naar de juiste plek
const STALE := 2.0               # zo lang niets gehoord: spookauto verbergen
const VERSION := 2               # 2: met afgelegde afstand (voor de stand)
# Tegenstanders van de computer (fase 3): de host rekent ze uit en stuurt ze allemaal in
# één bericht, 10 keer per seconde. De anderen tonen ze als spookauto's.
const AI_VERSION := 3
const AI_SEND_EVERY := 0.1

var race: Node
var net: Node
var ghosts := {}                 # id -> {node, look, p, v, yaw, rx, rz, t, level, lap, got, ...}
var _send_t := 0.0
var _look_t := 0.0
var _stats_t := 0.0
var sent := 0
var status: Label
# ---- gezamenlijke race (fase 2) ----
const GO_DELAY_MS := 3500.0      # tussen het startsein en GO: het aftellen 3-2-1
const LOAD_WAIT := 40.0          # host wacht hoogstens zo lang op trage laders (wie later
                                 # klaar is, rijdt alsnog mee: zie countdown_left)
var go_at := -1.0                # servertijd (ms) van GO; -1 = nog niet bekend
var loaded := {}                 # host: wie is klaar met laden
var _my_loaded_t := -1.0
var finished := {}               # id -> racetijd (s) van andere spelers die binnen zijn
var ai := []                     # spookauto's van de tegenstanders van de host (zelfde velden als ghosts)
var ai_finished := {}            # naam -> racetijd
var _ai_send_t := 0.0
var _ai_look_t := 0.0

func setup(r: Node) -> void:
	race = r
	net = Game.net()
	net.state.connect(_on_state)
	net.message.connect(_on_message)
	net.joined.connect(_on_joined)
	net.left.connect(_on_left)
	net.rejoined.connect(_send_look)
	_send_look()
	# statusregel bovenin: kamer, aantal spelers en ping
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_color_override("font_color", Color("f3df68"))
	status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	status.add_theme_constant_override("outline_size", 4)
	status.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status.position = Vector2(-150, 4)
	status.size = Vector2(300, 20)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(status)

func _exit_tree() -> void:
	for id in ghosts.keys():
		_drop(id)
	for g in ai:
		if g["node"] != null and is_instance_valid(g["node"]):
			g["node"].queue_free()
	ai.clear()
	if net != null:
		for sig in [net.state, net.message, net.left, net.joined, net.rejoined]:
			for c in sig.get_connections():
				if c["callable"].get_object() == self:
					sig.disconnect(c["callable"])

# ---------------------------------------------------------------- versturen
func _send_look() -> void:
	var car = race.car
	if car == null:
		return
	net.send_json({"t": "car", "level": Game.current_index, "style": String(car.car_style),
		"color": (car.body_color as Color).to_html(false), "stripe": (car.stripe_color as Color).to_html(false),
		"name": Game.player_name(), "num": int(car.race_number)})

func _send_state() -> void:
	var car: Node3D = race.car
	if car == null:
		return
	var b := StreamPeerBuffer.new()
	b.put_u8(VERSION)
	b.put_u8(Game.current_index)
	b.put_u8(clampi(int(race.player_lap), 0, 255))
	b.put_double(net.server_time_ms())
	var p: Vector3 = car.global_position
	var v: Vector3 = car.velocity
	for f in [p.x, p.y, p.z, v.x, v.y, v.z, car.global_rotation.y]:
		b.put_float(f)
	var tilt: Node3D = car.get("tilt")
	b.put_float(tilt.rotation.x if tilt != null else 0.0)
	b.put_float(tilt.rotation.z if tilt != null else 0.0)
	b.put_float(race.player_progress())
	net.send_state(b.data_array)
	sent += 1

# Host: uiterlijk en namen van zijn tegenstanders van de computer.
func _send_ai_look() -> void:
	var list := []
	for d in race.rivals:
		var c = d.car
		list.append([String(d.driver_name), String(c.car_style), (c.body_color as Color).to_html(false),
			(c.stripe_color as Color).to_html(false), int(c.race_number)])
	net.send_json({"t": "ai", "level": Game.current_index, "list": list})

# Host: alle tegenstanders in één bericht.
func _send_ai_state() -> void:
	var b := StreamPeerBuffer.new()
	b.put_u8(AI_VERSION)
	b.put_u8(Game.current_index)
	b.put_double(net.server_time_ms())
	b.put_u8(race.rivals.size())
	for d in race.rivals:
		var c: Node3D = d.car
		var p: Vector3 = c.global_position
		var v: Vector3 = c.velocity
		for f in [p.x, p.y, p.z, v.x, v.y, v.z, c.global_rotation.y]:
			b.put_float(f)
		var tilt: Node3D = c.get("tilt")
		b.put_float(tilt.rotation.x if tilt != null else 0.0)
		b.put_float(tilt.rotation.z if tilt != null else 0.0)
		b.put_float(d.progress())
		b.put_u8(clampi(int(d.lap), 0, 255))
	net.send_state(b.data_array)

# Scooter of motor aangereden: bij iedereen laten vallen (nummer in race.traffic, dat is
# overal gelijk opgebouwd).
func send_rider(i: int) -> void:
	net.send_json({"t": "rider", "i": i, "level": Game.current_index})

# Lantaarnpaal omver: bij iedereen omvallen (zelfde level, zelfde nummer).
func send_lamp(i: int, dir: Vector3) -> void:
	net.send_json({"t": "lamp", "i": i, "level": Game.current_index, "dx": dir.x, "dz": dir.z})

# Handwijzer omver: bij iedereen omvallen (op plek teruggevonden).
func send_breakaway(pos: Vector3, dir: Vector3) -> void:
	net.send_json({"t": "knak", "level": Game.current_index, "x": pos.x, "z": pos.z, "dx": dir.x, "dz": dir.z})

# Flitspaal omver: bij iedereen omvallen.
func send_camera(pos: Vector3, dir: Vector3, who: String) -> void:
	net.send_json({"t": "cam", "x": pos.x, "z": pos.z, "dx": dir.x, "dz": dir.z, "who": who})

func _on_camera(msg: Dictionary) -> void:
	var p := Vector3(float(msg.get("x", 0.0)), 0.0, float(msg.get("z", 0.0)))
	var best: Node3D = null
	var bd := 4.0
	for c in SpeedCamera.all:
		if not is_instance_valid(c):
			continue
		var d: float = Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length()
		if d < bd:
			bd = d
			best = c
	if best != null:
		race.camera_remote_knock(best, Vector3(float(msg.get("dx", 0.0)), 0.0, float(msg.get("dz", 0.0))), String(msg.get("who", "")))

# Host: een tegenstander is binnen (de finishvolgorde is bij iedereen gelijk).
func send_ai_finish(d) -> void:
	if mp() and net.is_host():
		net.send_json({"t": "aifin", "name": String(d.driver_name), "time": float(d.finish_time)})

# ---------------------------------------------------------------- ontvangen
func _on_message(from: int, msg: Dictionary) -> void:
	match String(msg.get("t", "")):
		"loaded":
			loaded[from] = true
			# te laat klaar (het startsein is al gegeven, of hij miste het tijdens het laden):
			# hem het startsein nog een keer sturen, dan rijdt hij alsnog mee
			if net.is_host() and go_at >= 0.0:
				net.send_json({"t": "go", "at": go_at, "to": from})
			return
		"go":
			go_at = float(msg.get("at", -1.0))
			return
		"finish":
			if not finished.has(from):
				finished[from] = float(msg.get("time", 0.0))
				race.finish_order.append(name_of(from))
			return
		"ai":
			if not net.is_host():
				_ai_look(msg)
			return
		"cam":
			_on_camera(msg)
			return
		"knak":
			if int(msg.get("level", -1)) == Game.current_index:
				var p := Vector2(float(msg.get("x", 0.0)), float(msg.get("z", 0.0)))
				for b in Breakaway.all:
					if is_instance_valid(b) and Vector2(b.global_position.x, b.global_position.z).distance_to(p) < 1.0:
						b.knock(Vector3(float(msg.get("dx", 0.0)), 0.0, float(msg.get("dz", 0.0))))
						break
			return
		"lamp":
			if int(msg.get("level", -1)) == Game.current_index and race.level.get("lamps") != null:
				race.level.lamps.knock(int(msg.get("i", -1)), Vector3(float(msg.get("dx", 0.0)), 0.0, float(msg.get("dz", 0.0))))
			return
		"rider":
			if int(msg.get("level", -1)) == Game.current_index:
				race.rider_remote_fall(int(msg.get("i", -1)))
			return
		"aifin":
			var nm := String(msg.get("name", ""))
			if not net.is_host() and nm != "" and not ai_finished.has(nm):
				ai_finished[nm] = float(msg.get("time", 0.0))
				race.finish_order.append(nm)
			return
		"car":
			pass
		_:
			return
	var g := _ghost(from)
	var look := [String(msg.get("style", "hatch")), String(msg.get("color", "c72d28")),
		String(msg.get("stripe", "f4f4ee")), String(msg.get("name", "Speler")),
		clampi(int(msg.get("num", from)), 0, 99)]
	g["level"] = int(msg.get("level", -1))
	if g["look"] != look:
		g["look"] = look
		_build(from)

func _on_state(from: int, data: PackedByteArray) -> void:
	if data.size() > 0 and data[0] == AI_VERSION:
		_on_ai_state(from, data)
		return
	if data.size() < 51 or data[0] != VERSION:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.seek(1)
	var g := _ghost(from)
	g["level"] = b.get_u8()
	g["lap"] = b.get_u8()
	var t: float = b.get_double()
	var now: float = net.server_time_ms()
	g["p"] = Vector3(b.get_float(), b.get_float(), b.get_float())
	g["v"] = Vector3(b.get_float(), b.get_float(), b.get_float())
	g["yaw"] = b.get_float()
	g["rx"] = b.get_float()
	g["rz"] = b.get_float()
	g["progress"] = b.get_float()
	# metingen: hoe oud is een bericht als het aankomt, en hoe regelmatig komen ze
	var age: float = now - t
	if g["t"] > 0.0:
		var gap: float = t - float(g["t"])
		g["gaps"].append(gap)
		if g["gaps"].size() > 150:
			g["gaps"].pop_front()
	g["ages"].append(age)
	if g["ages"].size() > 150:
		g["ages"].pop_front()
	g["t"] = t
	g["heard"] = Time.get_ticks_msec()
	g["got"] += 1

# Spookauto's voor de tegenstanders van de host (opnieuw opbouwen als het uiterlijk anders is).
func _ai_look(msg: Dictionary) -> void:
	if int(msg.get("level", -1)) != Game.current_index:
		return
	var list: Array = msg.get("list", [])
	for i in list.size():
		var e: Array = list[i]
		var look := [String(e[1]), String(e[2]), String(e[3]), String(e[0]), int(e[4])]
		if i >= ai.size():
			ai.append({"node": null, "look": [], "p": Vector3.ZERO, "v": Vector3.ZERO, "yaw": 0.0,
				"rx": 0.0, "rz": 0.0, "t": 0.0, "level": Game.current_index, "lap": 0, "got": 0, "heard": 0,
				"placed": false, "progress": 0.0})
		if ai[i]["look"] != look:
			ai[i]["look"] = look
			if ai[i]["node"] != null and is_instance_valid(ai[i]["node"]):
				ai[i]["node"].queue_free()
			ai[i]["node"] = _make_car(look[0], Color(look[1]), Color(look[2]), int(look[4]), look[3], Color("e8ecef"))
			ai[i]["placed"] = false

func _on_ai_state(from: int, data: PackedByteArray) -> void:
	if from != net.host_id or net.is_host() or data.size() < 11:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.seek(1)
	if b.get_u8() != Game.current_index:
		return
	var t: float = b.get_double()
	var n: int = b.get_u8()
	if data.size() < 11 + n * 41:
		return
	for i in n:
		var p := Vector3(b.get_float(), b.get_float(), b.get_float())
		var v := Vector3(b.get_float(), b.get_float(), b.get_float())
		var yaw: float = b.get_float()
		var rx: float = b.get_float()
		var rz: float = b.get_float()
		var prog: float = b.get_float()
		var lap: int = b.get_u8()
		if i >= ai.size():
			continue
		var g: Dictionary = ai[i]
		g["p"] = p
		g["v"] = v
		g["yaw"] = yaw
		g["rx"] = rx
		g["rz"] = rz
		g["progress"] = prog
		g["lap"] = lap
		g["t"] = t
		g["heard"] = Time.get_ticks_msec()
		g["got"] += 1

# Iemand komt erbij, of is terug na een weggevallen verbinding: wat hij gemist kan hebben
# opnieuw sturen (de ontvangers negeren wat ze al weten).
func _on_joined(_id: int, _name: String) -> void:
	_send_look()
	if not mp():
		return
	if race.state == race.State.FINISHED:
		send_finish(race.elapsed)
	if net.is_host():
		if go_at >= 0.0:
			net.send_json({"t": "go", "at": go_at})
		if not race.rivals.is_empty():
			_send_ai_look()
		for d in race.rivals:
			if d.finished:
				send_ai_finish(d)

var gone := {}   # id -> {name, progress, lap}: tijdens deze race uit de kamer verdwenen
func _on_left(id: int) -> void:
	# wie tijdens de race de kamer verlaat (of wiens plek vervalt) blijft in de stand staan
	# als "weg", met hoe ver hij kwam; zo springt de stand niet en zie je wat er gebeurde
	if mp() and (Game.mp["grid"] as Array).has(id) and not finished.has(id):
		var p: float = float(ghosts[id]["progress"]) if ghosts.has(id) else 0.0
		gone[id] = {"name": name_of(id), "progress": p, "lap": int(ghosts[id]["lap"]) if ghosts.has(id) else 0}
	_drop(id)

func _ghost(id: int) -> Dictionary:
	if not ghosts.has(id):
		ghosts[id] = {"node": null, "look": [], "p": Vector3.ZERO, "v": Vector3.ZERO, "yaw": 0.0,
			"rx": 0.0, "rz": 0.0, "t": 0.0, "level": -1, "lap": 0, "got": 0, "heard": 0,
			"gaps": [], "ages": [], "placed": false, "progress": 0.0}
	return ghosts[id]

func _drop(id: int) -> void:
	if ghosts.has(id):
		var n = ghosts[id]["node"]
		if n != null and is_instance_valid(n):
			n.queue_free()
		ghosts.erase(id)

# Spookauto opbouwen in het uiterlijk dat de speler heeft gekozen.
func _build(id: int) -> void:
	var g: Dictionary = ghosts[id]
	if g["node"] != null and is_instance_valid(g["node"]):
		g["node"].queue_free()
	var look: Array = g["look"]
	# zijn eigen startnummer (oudere versies sturen het niet mee: dan zijn spelernummer).
	# Twee spelers met hetzelfde nummer mag, de naam boven de auto maakt het verschil.
	g["node"] = _make_car(look[0], Color(look[1]), Color(look[2]), int(look[4]), look[3], Color("f3df68"))
	g["placed"] = false

# Naambordje boven een spookauto. Ook gebruikt door race.gd _prewarm: dit soort tekst
# (eigen grootte, rand, altijd naar je toe en altijd zichtbaar) komt verder nergens voor,
# dus de browser zette die pas klaar bij de eerste spookauto (soms midden in de race).
static func name_label(text: String, color: Color) -> Label3D:
	var lab := Label3D.new()
	lab.text = text
	lab.font_size = 56
	lab.pixel_size = 0.01
	lab.outline_size = 12
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.fixed_size = false
	lab.modulate = color
	return lab

func _make_car(style: String, color: Color, stripe: Color, number: int, label: String, label_color: Color) -> Node3D:
	Sfx.note("spookauto " + label)   # voor het haperlogboek
	var root := GhostCar.new()
	root.name = "Ghost"
	root.car_style = style
	var tilt := Node3D.new()
	tilt.name = "Tilt"
	root.add_child(tilt)
	CarLook.build(tilt, color, stripe, style, number)
	var lab := name_label(label, label_color)
	lab.position = Vector3(0, 2.6, 0)
	root.add_child(lab)
	root.visible = false
	race.world.add_child(root)
	return root

# ---------------------------------------------------------------- elk beeldje
func _process(delta: float) -> void:
	if net == null or not Game.in_room():
		return
	_host_go()
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t += SEND_EVERY
		if _send_t < 0.0:
			_send_t = SEND_EVERY
		_send_state()
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = LOOK_EVERY
		_send_look()
	if mp() and net.is_host() and not race.rivals.is_empty():
		_ai_send_t -= delta
		if _ai_send_t <= 0.0:
			_ai_send_t = AI_SEND_EVERY
			_send_ai_state()
		_ai_look_t -= delta
		if _ai_look_t <= 0.0:
			_ai_look_t = LOOK_EVERY
			_send_ai_look()
	var now: float = net.server_time_ms()
	var k: float = 1.0 - exp(-14.0 * delta)
	for id in ghosts:
		_place(ghosts[id], in_race(id), now, k)
	for g in ai:
		_place(g, true, now, k)
	_apart_ghosts()
	if status != null:
		var here := 1
		for id in ghosts:
			if int(ghosts[id]["level"]) == Game.current_index:
				here += 1
		status.text = ("Multiplayer  %s  ·  verbinding herstellen..." % net.code) if net.reconnecting else "Multiplayer  %s  ·  %d in dit level  ·  ping %d ms" % [net.code, here, int(net.rtt_ms)]
	_stats_t -= delta
	if _stats_t <= 0.0:
		_stats_t = 5.0
		print(stats_text())

# Spookauto op de voorspelde plek van nu zetten (vloeiend erheen).
func _place(g: Dictionary, racing: bool, now: float, k: float) -> void:
	var n = g["node"]
	if n == null or not is_instance_valid(n):
		return
	var fresh: bool = Time.get_ticks_msec() - int(g["heard"]) < int(STALE * 1000.0)
	n.visible = fresh and int(g["level"]) == Game.current_index and int(g["got"]) > 0 and racing
	if not n.visible:
		n.speed = 0.0
		n.set_solid(false)
		n.set_slide(Vector3.ZERO, 0.0)
		return
	var ahead: float = clampf((now - float(g["t"])) / 1000.0, 0.0, PREDICT_MAX)
	var target: Vector3 = g["p"] + g["v"] * ahead
	if not g["placed"] or n.global_position.distance_to(target) > SNAP_DIST:
		n.global_position = target
		n.rotation.y = g["yaw"]
		g["placed"] = true
		n.jumped()
	else:
		n.global_position = n.global_position.lerp(target, k)
		n.rotation.y = lerp_angle(n.rotation.y, g["yaw"], k)
	n.speed = (g["v"] as Vector3).length()
	n.set_solid(bool(Game.mp.get("bump", false)))
	n.set_slide(g["v"], g["yaw"])
	var tilt: Node3D = n.get_node("Tilt")
	tilt.rotation.x = lerpf(tilt.rotation.x, g["rx"], k)
	tilt.rotation.z = lerpf(tilt.rotation.z, g["rz"], k)

# Twee andere spelers die tegen elkaar botsen doen dat elk op hun eigen scherm; hier zijn
# het allebei spookauto's die iets achterlopen, en dan schoven ze in elkaar. Net als bij
# jouw eigen botsing (car.gd) het beeld van allebei de helft van de overlap opzij zetten.
func _apart_ghosts() -> void:
	var cs: Array = []
	for c in cars():
		if c.solid:
			cs.append(c)
	for i in cs.size():
		for j in range(i + 1, cs.size()):
			var ov: Array = GhostCar.overlap(cs[i], cs[j])
			if float(ov[0]) > 0.0:
				var half: Vector3 = (ov[1] as Vector3) * minf(float(ov[0]), 1.0) * 0.5
				cs[i].show_apart(half)
				cs[j].show_apart(-half)

# Zichtbare spookauto's (spelers en tegenstanders van de host), voor de tegenstanders van
# de computer en de slipstream.
func cars() -> Array:
	var out: Array = []
	for id in ghosts:
		var n = ghosts[id]["node"]
		if n != null and is_instance_valid(n) and n.visible:
			out.append(n)
	for g in ai:
		var n = g["node"]
		if n != null and is_instance_valid(n) and n.visible:
			out.append(n)
	return out

# Metingen voor fase 1: per spookauto hoe oud de berichten bij aankomst zijn en hoe
# regelmatig ze komen (gemiddeld en de grootste gat).
func stats_text() -> String:
	var parts := ["NET ping %d ms, verstuurd %d" % [int(net.rtt_ms), sent]]
	for id in ghosts:
		var g: Dictionary = ghosts[id]
		var ages: Array = g["ages"]
		var gaps: Array = g["gaps"]
		if ages.is_empty():
			continue
		var a := 0.0
		for x in ages:
			a += float(x)
		var gm := 0.0
		var gx := 0.0
		for x in gaps:
			gm += float(x)
			gx = maxf(gx, float(x))
		parts.append("speler %d (%s): ontvangen %d, leeftijd %d ms, tussenpoos %d ms (max %d)" % [id,
			(g["look"] as Array)[3] if not (g["look"] as Array).is_empty() else "?", int(g["got"]),
			int(a / float(ages.size())), int(gm / maxf(1.0, float(gaps.size()))), int(gx)])
	return " | ".join(parts)

# ---------------------------------------------------------------- gezamenlijke race
func mp() -> bool:
	return Game.mp_active()

# Speelt deze speler mee in de race die nu loopt? (Buiten een gezamenlijke race: iedereen.)
func in_race(id: int) -> bool:
	return not mp() or (Game.mp["grid"] as Array).has(id)

func name_of(id: int) -> String:
	if ghosts.has(id) and not (ghosts[id]["look"] as Array).is_empty():
		return String(ghosts[id]["look"][3])
	return String(net.players.get(id, "Speler %d" % id))

# Klaar met laden: de host weet dan dat hij (bijna) kan starten.
func mp_loaded() -> void:
	_my_loaded_t = Time.get_ticks_msec() / 1000.0
	loaded[net.my_id] = true
	net.send_json({"t": "loaded"})

# Host: GO zodra iedereen van de startgrid die nog in de kamer zit geladen is, of na
# LOAD_WAIT seconden (dan beginnen de trage laders iets later).
func _host_go() -> void:
	if not mp() or go_at >= 0.0 or _my_loaded_t < 0.0 or not net.is_host():
		return
	var waiting := false
	for id in Game.mp["grid"]:
		if net.players.has(int(id)) and not loaded.has(int(id)):
			waiting = true
	if waiting and Time.get_ticks_msec() / 1000.0 - _my_loaded_t < LOAD_WAIT:
		return
	go_at = net.server_time_ms() + GO_DELAY_MS
	net.send_json({"t": "go", "at": go_at})

# Seconden tot GO (+0,5 zoals het gewone aftellen); negatief als GO al voorbij is (wie te
# laat klaar was met laden, start dan meteen). Of het startsein er al is: has_go().
func countdown_left() -> float:
	return (go_at - net.server_time_ms()) / 1000.0 + 0.5

func has_go() -> bool:
	return go_at >= 0.0

func send_finish(time: float) -> void:
	net.send_json({"t": "finish", "time": time})

# De andere spelers in de stand (zelfde vorm als bij de tegenstanders van de computer).
func rows() -> Array:
	var out: Array = []
	if not mp():
		return out
	for id in Game.mp["grid"]:
		var i := int(id)
		if i == net.my_id:
			continue
		if gone.has(i):
			var w: Dictionary = gone[i]
			out.append({"name": String(w["name"]), "progress": float(w["progress"]), "finished": false,
				"time": 0.0, "lap": int(w["lap"]), "start": race.START_S, "gone": true})
			continue
		var g: Dictionary = _ghost(i)
		var done: bool = finished.has(i)
		out.append({"name": name_of(i), "progress": float(g["progress"]), "finished": done,
			"time": float(finished.get(i, 0.0)), "lap": int(g["lap"]), "start": race.START_S})
	# tegenstanders van de host (bij de host zelf staan ze al in de stand als gewone tegenstanders)
	if not net.is_host():
		for g in ai:
			if (g["look"] as Array).is_empty():
				continue
			var nm := String(g["look"][3])
			out.append({"name": nm, "progress": float(g["progress"]), "finished": ai_finished.has(nm),
				"time": float(ai_finished.get(nm, 0.0)), "lap": int(g["lap"]), "start": race.START_S, "ai": true})
	return out

# Plaats van wie net binnen is: aantal anderen (spelers en tegenstanders) met een snellere
# tijd + 1 (alle tijden lopen op de klok van de server).
func finish_position() -> int:
	var n := 0
	for row in race.standings():
		if row["finished"] and String(row["name"]) != race.PLAYER_NAME and float(row["time"]) <= race.elapsed + race.race_penalty:
			n += 1
	return n + 1
