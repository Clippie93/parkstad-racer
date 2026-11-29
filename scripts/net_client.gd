extends Node
# Verbinding met de multiplayer-server (zie MULTIPLAYER_PLAN.md en server/src/index.js).
# Werkt in de browser (ook op de iPhone) en op de computer: WebSocket naar een Cloudflare-
# kamer met een code van 4 letters. De server stuurt alleen door; dit script houdt bij wie
# er in de kamer zit, wie de host is, en hoe de klok van de server loopt.
#
#   var net := NetClient.new(); add_child(net)
#   net.new_room()                 -> signaal room_created(code), of failed(reden)
#   net.join("ABCD", "Cliff")      -> signaal welcomed(id, host, players)
#   net.send_json({"t": "start", ...}) / net.send_state(bytes)
#
# Elke seconde een ping: daarmee schatten we de servertijd (server_time_ms()), zodat
# iedereen op hetzelfde moment kan starten.
#
# Valt de verbinding weg (op de iPhone even naar een andere app, slecht bereik), dan
# verbindt dit script vanzelf opnieuw met dezelfde `key`: de server houdt je plek 60 s vast
# (zelfde nummer, host blijft host). Ondertussen is `reconnecting` waar en blijven my_id en
# players staan; belangrijke berichten wachten tot de verbinding terug is.

signal room_created(code: String)
signal welcomed(id: int, host: int, players: Array)
signal joined(id: int, name: String)
signal left(id: int)
signal host_changed(id: int)
signal message(from: int, msg: Dictionary)
signal state(from: int, data: PackedByteArray)
signal failed(reason: String)
signal disconnected()
var calm_until := 0                # tot dan geen lange haperingen als wegvallen tellen (laden)
signal rejoined()            # terug op je eigen plek na een weggevallen verbinding

const DEFAULT_SERVER := "https://parkstad-racer-mp.cliffwings.workers.dev"
const PING_EVERY := 1.0

var server := DEFAULT_SERVER
var ws: WebSocketPeer = null
var my_id := 0
var host_id := 0
var code := ""
var players := {}            # id -> naam
var rtt_ms := -1.0           # laatste rondetijd van een ping
var _offset_ms := 0.0        # servertijd - eigen klok
var _have_offset := false
var _ping_t := 0.0
var _was_open := false
var key := ""                # willekeurig, per keer dat het spel open is: zo herkent de server je
var player_name := ""
var reconnecting := false
var away := {}               # id -> true: verbinding van die speler is even weg
var _want_room := false      # we horen in een kamer te zitten (niet zelf weggegaan)
var _retry_t := 0.0
var _retry_n := 0
var _lost_at := 0            # ticks (ms) waarop de verbinding wegviel
var _last_pong := 0
var _outbox: Array = []      # tekstberichten die tijdens het opnieuw verbinden wachten
const RETRY_FOR_MS := 60000  # zo lang blijven proberen (even lang als de server je plek bewaart)
const PONG_TIMEOUT_MS := 6000

func _init() -> void:
	var env := OS.get_environment("PARKSTAD_SERVER")
	if env != "":
		server = env
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	key = "%08x%08x" % [rng.randi(), rng.randi()]

func is_host() -> bool:
	return my_id != 0 and my_id == host_id

func is_open() -> bool:
	return ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN

# Servertijd in milliseconden, geschat uit de pings.
func server_time_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + _offset_ms

# Vraag de server om een nieuwe, vrije kamercode.
func new_room() -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(result: int, status: int, _h: PackedStringArray, body: PackedByteArray):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or status != 200:
			failed.emit("Geen verbinding met de server (%d/%d)" % [result, status])
			return
		var data = JSON.parse_string(body.get_string_from_utf8())
		if typeof(data) != TYPE_DICTIONARY or not data.has("code"):
			failed.emit("Onverwacht antwoord van de server")
			return
		room_created.emit(String(data["code"])))
	var err := http.request(server + "/new")
	if err != OK:
		http.queue_free()
		failed.emit("Kan de server niet bereiken (%d)" % err)

func join(room_code: String, name: String) -> void:
	close()
	code = room_code.strip_edges().to_upper()
	player_name = name
	_want_room = true
	_connect()

func _connect() -> void:
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 18
	ws.outbound_buffer_size = 1 << 18
	var url := server.replace("https://", "wss://").replace("http://", "ws://")
	var err := ws.connect_to_url("%s/room/%s?name=%s&key=%s" % [url, code, player_name.uri_encode(), key])
	_was_open = false
	_last_pong = Time.get_ticks_msec()
	if err != OK:
		ws = null
		if not reconnecting:
			failed.emit("Kan niet verbinden (%d)" % err)

func close() -> void:
	if ws != null:
		if is_open():
			ws.send_text(JSON.stringify({"t": "bye"}))   # bewust weg: plek niet bewaren
		ws.close()
	ws = null
	my_id = 0
	host_id = 0
	players.clear()
	away.clear()
	_was_open = false
	_have_offset = false
	_want_room = false
	reconnecting = false
	_outbox.clear()

func send_json(msg: Dictionary) -> void:
	if is_open():
		ws.send_text(JSON.stringify(msg))
	elif reconnecting and String(msg.get("t", "")) != "ping":
		_outbox.append(msg)

func send_state(data: PackedByteArray) -> void:
	if is_open():
		ws.send(data, WebSocketPeer.WRITE_MODE_BINARY)

func _process(delta: float) -> void:
	if reconnecting and ws == null:
		_retry_t -= delta
		if Time.get_ticks_msec() - _lost_at > RETRY_FOR_MS:
			_give_up()
		elif _retry_t <= 0.0:
			_connect()
		return
	if ws == null:
		return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		_was_open = true
		# lang stilgestaan (telefoon in een andere app) of al even geen antwoord op de pings:
		# de verbinding is waarschijnlijk dood, ook al denkt de browser van niet
		if Time.get_ticks_msec() < calm_until:
			_last_pong = maxi(_last_pong, Time.get_ticks_msec() - 2000)
		elif delta > 2.0 or Time.get_ticks_msec() - _last_pong > PONG_TIMEOUT_MS:
			ws.close()
			_lost()
			return
		while ws.get_available_packet_count() > 0:
			var pkt := ws.get_packet()
			if ws.was_string_packet():
				_on_text(pkt.get_string_from_utf8())
			elif pkt.size() > 0:
				state.emit(int(pkt[0]), pkt.slice(1))
		_ping_t -= delta
		if _ping_t <= 0.0:
			_ping_t = PING_EVERY
			send_json({"t": "ping", "c": Time.get_unix_time_from_system() * 1000.0})
	elif st == WebSocketPeer.STATE_CLOSED:
		var was := _was_open
		ws = null
		if _want_room and my_id != 0:
			_lost()
		elif was:
			disconnected.emit()
		else:
			failed.emit("Kamer %s niet bereikbaar" % code)

# Verbinding weg terwijl we in een kamer zitten: opnieuw proberen (1, 2, 3... s).
func _lost() -> void:
	ws = null
	if not reconnecting:
		reconnecting = true
		_lost_at = Time.get_ticks_msec()
		_retry_n = 0
	_retry_n += 1
	_retry_t = minf(float(_retry_n), 4.0) if _retry_n > 1 else 0.2

func _give_up() -> void:
	reconnecting = false
	_want_room = false
	my_id = 0
	host_id = 0
	players.clear()
	away.clear()
	_outbox.clear()
	disconnected.emit()

func _on_text(text: String) -> void:
	var msg = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	match String(msg.get("t", "")):
		"welcome":
			var old_id := my_id
			my_id = int(msg["id"])
			host_id = int(msg["host"])
			players.clear()
			away.clear()
			for p in msg["players"]:
				players[int(p["id"])] = String(p["name"])
				if p.get("away", false):
					away[int(p["id"])] = true
			_last_pong = Time.get_ticks_msec()
			if reconnecting and my_id == old_id:
				reconnecting = false
				for m in _outbox:
					send_json(m)
				_outbox.clear()
				rejoined.emit()
				host_changed.emit(host_id)
			else:
				reconnecting = false
				_outbox.clear()
				welcomed.emit(my_id, host_id, msg["players"])
		"join", "back":
			players[int(msg["id"])] = String(msg["name"])
			away.erase(int(msg["id"]))
			joined.emit(int(msg["id"]), String(msg["name"]))
		"away":
			away[int(msg["id"])] = true
		"leave":
			players.erase(int(msg["id"]))
			away.erase(int(msg["id"]))
			left.emit(int(msg["id"]))
		"host":
			host_id = int(msg["id"])
			host_changed.emit(host_id)
		"pong":
			_last_pong = Time.get_ticks_msec()
			var now := Time.get_unix_time_from_system() * 1000.0
			var rtt: float = now - float(msg["c"])
			rtt_ms = rtt
			# servertijd ligt ongeveer halverwege de ping
			var off: float = float(msg["s"]) + rtt * 0.5 - now
			_offset_ms = off if not _have_offset else lerpf(_offset_ms, off, 0.2)
			_have_offset = true
		"error":
			failed.emit("Kamer vol" if String(msg.get("reason", "")) == "full" else String(msg.get("reason", "fout")))
		_:
			message.emit(int(msg.get("from", 0)), msg)
