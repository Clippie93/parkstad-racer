extends Node
# Online account: je profielen staan ook op de server (cliffwings-accounts, zie
# accounts/src/index.js), zodat je op elk gekoppeld apparaat verder speelt.
#
# Het account wordt vanzelf aangemaakt; een ander apparaat koppel je met een code van 6
# tekens. De server bewaart alleen; samenvoegen gebeurt hier:
#   - geld: wat er op elk apparaat bij (of af) is gekomen sinds de vorige sync wordt opgeteld
#   - auto's: alle auto's van beide kanten; upgrades en medailles: het hoogste niveau
#   - records: de snelste tijd; "laatst gespeeld": de nieuwste
#   - de rest (naam, startnummer, lak, gekozen auto): wat hier veranderd is, anders de server
# Instellingen van het apparaat (besturing, geluid, moeilijkheid) gaan niet mee.
#
# "base" is de save van de server zoals die het laatst in dit apparaat is verwerkt. Het
# verschil tussen hier en base is wat hier gebeurd is; dat komt bovenop de server. Zo telt
# geld nooit dubbel, ook niet als een sync halverwege afbreekt.
#
# In de save (sectie "account", alleen voor dit apparaat): id, token, base (JSON) en
# deleted (profielen die hier gewist zijn). Elk profiel heeft een vaste "pid".

signal changed   # status veranderd (menu)
const Pennings = preload("res://scripts/pennings.gd")
signal merged    # er kwam iets binnen: profielen hier zijn veranderd

const GAME := "parkstad"
const BOARD := "parkstad-tijdrit"   # ranglijst: tijdritten (iedereen dezelfde auto)
const RACE_BOARD := "parkstad-race"  # ranglijst: races tegen de anderen (eigen auto, elk niveau)
const DAILY_BOARD := "parkstad-dag"  # dagelijkse uitdaging: level = datum
const DEFAULT_URL := "https://cliffwings-accounts.cliffwings.workers.dev"
const SEC := "account"
const DELAY := 3.0        # na een opslag even wachten (meerdere opslagen achter elkaar)
const RETRY := 60.0       # geen verbinding: zo lang later opnieuw
const TIMEOUT := 15.0

var game: Node
var url := ""
var enabled := false
var busy := false
var status := ""
var last_ok := 0          # unix-tijd van de laatste gelukte sync
var _again := false
var _wait := -1.0
var _claiming := false
var notice := ""          # melding voor het menu (bv. na inloggen met Google)
var _poll := -1.0         # inloggen in een ander venster (computer): zo vaak kijken
const LOGIN_MAX := 15 * 60

func setup(g: Node) -> void:
	game = g
	var env := OS.get_environment("PARKSTAD_ACCOUNTS")
	# webversie lokaal testen: http://localhost:8060/?accounts=http://localhost:8790
	if OS.has_feature("web") and env == "":
		var local = JavaScriptBridge.eval("(['localhost','127.0.0.1'].includes(location.hostname) && new URLSearchParams(location.search).get('accounts')) || ''", true)
		env = String(local) if local != null else ""
	url = env if env != "" else DEFAULT_URL
	# Automatische tests (eigen PARKSTAD_SAVE, of zonder scherm) maken geen accounts aan op
	# de echte server, tenzij ze er zelf om vragen met PARKSTAD_ACCOUNTS.
	var test := OS.get_environment("PARKSTAD_SAVE") != "" or DisplayServer.get_name() == "headless"
	enabled = env != "" or not test
	process_mode = Node.PROCESS_MODE_ALWAYS
	if enabled:
		_wait = 0.5

func _process(delta: float) -> void:
	if _poll >= 0.0:
		_poll -= delta
		if _poll < 0.0 and _login_id() != "":
			_poll = 3.0
			if not busy:
				sync()
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			sync()

# Na een opslag: straks syncen.
func soon() -> void:
	if not enabled:
		return
	if busy:
		_again = true
	else:
		_wait = DELAY

func account_id() -> String:
	return String(game._cfg.get_value(SEC, "id", ""))

# Accountcode zoals in het menu: K7QX-3MPA (voor herstel door Cliff).
func pretty_id() -> String:
	var a := account_id()
	return a.substr(0, 4) + "-" + a.substr(4) if a.length() == 8 else a

func _token() -> String:
	return String(game._cfg.get_value(SEC, "token", ""))

func _store() -> void:
	game._cfg.save(game.save_path)

# ---------------------------------------------------------------- verbinding

# Eén verzoek; geeft {status, body} terug (status 0: geen verbinding).
func _call(method: int, path: String, data = null) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if _token() != "":
		headers.append("Authorization: Bearer " + _token())
	var err := http.request(url + path, headers, method, "" if data == null else JSON.stringify(data))
	if err != OK:
		http.queue_free()
		return {"status": 0, "body": null}
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0, "body": null}
	return {"status": int(res[1]), "body": JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())}

func _set_status(text: String) -> void:
	status = text
	changed.emit()

func _fail(text: String) -> void:
	busy = false
	_set_status(text)
	_wait = RETRY

# Online opslaan uit op dit apparaat (het account is op verzoek gewist): niet stilletjes een
# nieuw account maken en alles weer uploaden; de speler zet het zelf weer aan.
func is_off() -> bool:
	return bool(game._cfg.get_value(SEC, "off", false))

func turn_on() -> void:
	game._cfg.set_value(SEC, "off", false)
	game._cfg.set_value(SEC, "sent", {})
	game._cfg.set_value(SEC, "token", "")
	game._cfg.set_value(SEC, "id", "")
	game._cfg.set_value(SEC, "google", false)
	game._cfg.set_value(SEC, "base", "")
	_store()
	sync()

func sync() -> void:
	if not enabled or _claiming or is_off():
		return
	if busy:
		_again = true
		return
	busy = true
	_set_status("Synchroniseren...")
	if _token() == "":
		var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/account")
		if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
			_fail("Geen verbinding, probeert het later opnieuw")
			return
		game._cfg.set_value(SEC, "id", String(r["body"]["account"]))
		game._cfg.set_value(SEC, "token", String(r["body"]["token"]))
		game._cfg.set_value(SEC, "base", "")
		game._cfg.set_value(SEC, "google", false)
		_store()
	await _poll_login()
	for _attempt in 4:
		var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/save/" + GAME)
		if r["status"] == 401:
			# account gewist (op verzoek): online opslaan hier uit
			game._cfg.set_value(SEC, "off", true)
			game._cfg.set_value(SEC, "token", "")
			_store()
			busy = false
			_set_status("Online account gewist; online opslaan staat uit")
			merged.emit()            # menu: kaart opnieuw opbouwen
			return
		if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
			_fail("Geen verbinding, probeert het later opnieuw")
			return
		var rev := int(r["body"].get("rev", 0))
		var server_doc := _clean_doc(r["body"].get("data"))
		var merged := merge(server_doc)
		if rev > 0 and _same(merged, server_doc):
			await _send_scores(merged["deleted"])
			_done(merged)
			return
		var p: Dictionary = await _call(HTTPClient.METHOD_PUT, "/save/" + GAME, {"rev": rev, "data": merged})
		if p["status"] == 200:
			await _send_scores(merged["deleted"])
			_done(merged)
			return
		if p["status"] != 409:
			_fail("Opslaan op de server mislukt, probeert het later opnieuw")
			return
		# iemand anders was net eerder: opnieuw ophalen en samenvoegen
	_fail("Synchroniseren mislukt, probeert het later opnieuw")

func _done(doc: Dictionary) -> void:
	game._cfg.set_value(SEC, "base", JSON.stringify(doc, "", true))
	_store()
	busy = false
	last_ok = int(Time.get_unix_time_from_system())
	var t := Time.get_time_dict_from_system()
	_set_status("Gesynchroniseerd om %02d:%02d" % [t["hour"], t["minute"]])
	if _again:
		_again = false
		_wait = DELAY

# ---------------------------------------------------------------- ranglijst

# Naam waarmee profiel i in de ranglijst staat ("" = anoniem).
func board_name(i: int) -> String:
	return "" if game.board_anon(i) else game.profile_name(i)

# Beste tijdrit van profiel i op een level in ms (0: nog niet gereden).
func best_ms(i: int, id: String) -> int:
	return roundi(game.best_trial(id, i) * 1000.0)

# Beste racetijd van profiel i over alle niveaus: [ms, "Moeilijk · Mergelland GT"].
func best_race(i: int, id: String) -> Array:
	var best := 0.0
	var bd := -1
	for d in range(game.DIFFICULTIES.size()):
		var t: float = game.best_time(id, d, i)
		if t > 0.0 and (best <= 0.0 or t < best):
			best = t
			bd = d
	if bd < 0:
		return [0, ""]
	var info: String = game.DIFFICULTIES[bd]
	var parts: PackedStringArray = game.best_race_info(id, i).split("|")
	if parts.size() == 2 and int(parts[0]) == bd:
		info += " · " + String(game.Catalog.car(parts[1])["name"])
	return [roundi(best * 1000.0), info]

# Stond de naam van dit profiel op de bloklijst (dan staat het er anoniem in)?
func name_blocked(i: int) -> bool:
	return (game._cfg.get_value(SEC, "blocked", {}) as Dictionary).has(pid(i))

# Stuurt beste tijden (en naam/startnummer) die de server nog niet zo heeft; wist de tijden
# van gewiste profielen. Wat lukt, onthoudt dit apparaat in "sent".
func _send_scores(deleted: Array) -> void:
	var sent: Dictionary = game._cfg.get_value(SEC, "sent", {})
	if int(game._cfg.get_value(SEC, "sent_v", 0)) < 3:
		sent = {}            # v1.5 stuurde racetijden naar "parkstad"; vanaf 1.6 tijdrit en race apart
		game._cfg.set_value(SEC, "sent_v", 3)
	var blocked: Dictionary = game._cfg.get_value(SEC, "blocked", {})
	var before := JSON.stringify([sent, blocked])
	for i in range(1, game.SLOTS + 1):
		if not game.slot_exists(i) or pid(i) == "":
			continue
		var p := pid(i)
		var name := board_name(i)
		var num: int = game.race_number(i)
		var star: bool = game.all_starred(i)   # alleen dan in de sleutel, zodat niet iedereen alles opnieuw stuurt
		for lv in game.LEVELS:
			if String(lv["script"]) == "":
				continue
			var id := String(lv["id"])
			var race: Array = best_race(i, id)
			var splits: Array = []
			for t in game.trial_splits(id, i):
				splits.append(roundi(float(t) * 1000.0))
			# [ranglijst, sleutel in sent, ms, info, tussentijden]
			for b in [[BOARD, p + "/" + id, best_ms(i, id), "", splits], [RACE_BOARD, "r:" + p + "/" + id, int(race[0]), String(race[1]), []]]:
				var ms: int = b[2]
				var key := "%d|%s|%d|%s" % [ms, name, num, b[3]] + ("|ster" if star else "")
				if ms <= 0 or String(sent.get(b[1], "")) == key:
					continue
				var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/score/" + String(b[0]),
					{"pid": p, "level": id, "ms": ms, "name": name, "num": num, "star": star, "info": b[3], "splits": b[4]})
				if r["status"] == 0 or r["status"] == 429 or r["status"] >= 500:
					break                      # later opnieuw
				sent[b[1]] = key               # ook bij 400/404: zinloos om steeds opnieuw te sturen
				if r["status"] == 200 and typeof(r["body"]) == TYPE_DICTIONARY:
					if bool(r["body"].get("blocked", false)):
						blocked[p] = true
					else:
						blocked.erase(p)
	# spookritten bij je online tijdritrecord (pas na de tijd zelf: de server bewaart ze bij die tijd)
	for i in range(1, game.SLOTS + 1):
		if not game.slot_exists(i) or pid(i) == "":
			continue
		for lv in game.LEVELS:
			var id := String(lv["id"])
			var g: Array = game.trial_ghost(id, i)
			var key := "g:" + pid(i) + "/" + id
			if g.is_empty() or int(sent.get(key, 0)) == int(g[0]) or not String(sent.get(pid(i) + "/" + id, "")).begins_with("%d|" % int(g[0])):
				continue
			var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/ghost/" + BOARD,
				{"pid": pid(i), "level": id, "ms": int(g[0]), "data": String(g[1])})
			if r["status"] == 0 or r["status"] == 429 or r["status"] >= 500:
				break
			sent[key] = int(g[0])
	# dagelijkse uitdaging: je beste tijd van de dag, daarna de spookrit erbij
	for i in range(1, game.SLOTS + 1):
		if not game.slot_exists(i) or pid(i) == "":
			continue
		var p := pid(i)
		var name := board_name(i)
		var num: int = game.race_number(i)
		var star: bool = game.all_starred(i)   # alleen dan in de sleutel, zodat niet iedereen alles opnieuw stuurt
		for run in game.daily_runs(i):
			var k: String = "d:" + p + "/" + String(run[0])
			var key := "%d|%s|%d" % [int(run[1]), name, num] + ("|ster" if star else "")
			if String(sent.get(k, "")) != key:
				var splits: Array = []
				for t in run[2]:
					splits.append(roundi(float(t) * 1000.0))
				var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/score/" + DAILY_BOARD,
					{"pid": p, "level": String(run[0]), "ms": int(run[1]), "name": name, "num": num, "star": star, "splits": splits})
				if r["status"] == 0 or r["status"] == 429 or r["status"] >= 500:
					break
				sent[k] = key                  # ook als de dag al voorbij is (404)
				if r["status"] != 200:
					continue
			var gk: String = "dg:" + p + "/" + String(run[0])
			if String(run[3]) == "" or int(sent.get(gk, 0)) == int(run[1]):
				continue
			var r2: Dictionary = await _call(HTTPClient.METHOD_POST, "/ghost/" + DAILY_BOARD,
				{"pid": p, "level": String(run[0]), "ms": int(run[1]), "data": String(run[3])})
			if r2["status"] == 0 or r2["status"] == 429 or r2["status"] >= 500:
				break
			sent[gk] = int(run[1])
	for p in deleted:
		if sent.has("-" + String(p)):
			continue
		var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/score/" + BOARD + "/forget", {"pid": String(p)})
		var r2: Dictionary = await _call(HTTPClient.METHOD_POST, "/score/" + RACE_BOARD + "/forget", {"pid": String(p)})
		var r3: Dictionary = await _call(HTTPClient.METHOD_POST, "/score/" + DAILY_BOARD + "/forget", {"pid": String(p)})
		if (r["status"] == 200 or r["status"] == 400) and (r2["status"] == 200 or r2["status"] == 400) and (r3["status"] == 200 or r3["status"] == 400):
			sent["-" + String(p)] = true
	if JSON.stringify([sent, blocked]) != before:
		game._cfg.set_value(SEC, "sent", sent)
		game._cfg.set_value(SEC, "blocked", blocked)
		_store()

# Ranglijst van een level: period "all" of "week". Geeft de JSON van de server ({total, week,
# top, me}) of {} zonder verbinding.
func board(level_id: String, period: String, race := false, board_id := "") -> Dictionary:
	await _flush()
	if board_id == "":
		board_id = RACE_BOARD if race else BOARD
	var path := "/board/%s/%s?period=%s&pid=%s" % [board_id, level_id, period, pid(game.slot).uri_encode()]
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, path)
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		return {}
	return r["body"]

# "Versla mijn tijd!": deelcode voor je tijdrit op dit level. De server legt de tijd (en
# tussentijden) uit de ranglijst vast; de link bevat alleen de code. Geeft {code, ms} of
# {error: "off" (online opslaan uit), "missing" (tijd staat nog niet online) of "net"}.
func share_code(level_id: String) -> Dictionary:
	if not enabled or is_off():
		return {"error": "off"}
	await _flush()
	var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/share/" + BOARD,
		{"pid": pid(game.slot), "level": level_id, "name": game.player_name(), "num": game.race_number()})
	if r["status"] == 200 and typeof(r["body"]) == TYPE_DICTIONARY:
		return {"code": String(r["body"].get("code", "")), "ms": int(r["body"].get("ms", 0)), "name": String(r["body"].get("name", ""))}
	if r["status"] == 404:
		return {"error": "missing"}
	return {"error": "net"}

# Dagelijkse uitdaging van vandaag ({date, city, car, twist, ends, yesterday}) of {} zonder
# verbinding. Kan ook met online opslaan uit (je tijd komt dan alleen niet in de ranglijst).
func daily() -> Dictionary:
	if not enabled:
		return {}
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/daily/%s?pid=%s" % [DAILY_BOARD, pid(game.slot).uri_encode()])
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		return {}
	return r["body"]

# Stand van de maand (punten uit de daguitdagingen), of {} zonder verbinding.
func month() -> Dictionary:
	await _flush()
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/month/%s?pid=%s" % [DAILY_BOARD, pid(game.slot).uri_encode()])
	return r["body"] if r["status"] == 200 and typeof(r["body"]) == TYPE_DICTIONARY else {}

# Uitdagingen van vandaag en de komende dagen (om vooraf te testen): lijst van {date, city, car, twist}.
func daily_plan(days: int = 14) -> Array:
	if not enabled:
		return []
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/daily/%s/plan?days=%d" % [DAILY_BOARD, days])
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY or typeof(r["body"].get("days")) != TYPE_ARRAY:
		return []
	return r["body"]["days"]

# Pushmeldingen (zie push_notify.gd): publieke sleutel van de server, of "".
func push_key() -> String:
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/push/key")
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		return ""
	return String(r["body"].get("key", ""))

# Abonnement (zoals de browser het geeft: {endpoint, keys: {p256dh, auth}}) en keuzes aan de
# server doorgeven, met het profiel dat nu speelt (voor de reeks). {} of {"error": tekst}.
func push_set(sub: Dictionary, kinds: Array) -> Dictionary:
	if not enabled or is_off() or _token() == "":
		return {"error": "Zet eerst online opslaan aan (bij Profiel)"}
	var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/push/" + GAME, {"endpoint": sub.get("endpoint", ""),
		"keys": sub.get("keys", {}), "pid": pid(game.slot), "kinds": kinds})
	if r["status"] != 200:
		return {"error": _push_error(r)}
	return {}

func push_off(endpoint: String) -> void:
	if enabled and _token() != "":
		await _call(HTTPClient.METHOD_POST, "/push/%s/off" % GAME, {"endpoint": endpoint})

func push_test(endpoint: String) -> Dictionary:
	if not enabled or _token() == "":
		return {"error": "Zet eerst online opslaan aan (bij Profiel)"}
	var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/push/%s/test" % GAME, {"endpoint": endpoint})
	return {} if r["status"] == 200 else {"error": _push_error(r)}

func _push_error(r: Dictionary) -> String:
	if int(r["status"]) == 0:
		return "Geen verbinding"
	if typeof(r["body"]) == TYPE_DICTIONARY and r["body"].has("error"):
		return String(r["body"]["error"])
	return "Fout %d" % int(r["status"])

# Uitdaging bij een deelcode: {game, level, ms, splits, name, num} of {} (onbekend, geen verbinding).
func get_share(code: String) -> Dictionary:
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/share/" + code.uri_encode())
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		return {}
	return r["body"]

# Wacht (hooguit 10 s) tot nieuwe tijden verstuurd zijn, zodat een net gereden tijd er al in staat.
func _flush() -> void:
	if not enabled or is_off():
		return
	var t0 := Time.get_ticks_msec()
	var tries := 0
	while Time.get_ticks_msec() - t0 < 10000:
		if not busy and _wait >= 0.0:
			if tries >= 2:
				return                # geen verbinding: niet blijven proberen
			tries += 1
			_wait = -1.0
			sync()
		if not busy and _wait < 0.0:
			return
		await get_tree().process_frame

# Tijdrit: tegen wie rijd je ({target: {rank, name, num, ms, splits}, me: {ms, splits}}), of
# {} zonder verbinding (of als online opslaan uit staat).
func chase(level_id: String, board_id := BOARD) -> Dictionary:
	if not enabled or is_off():
		return {}
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/chase/%s/%s?pid=%s" % [board_id, level_id, pid(game.slot).uri_encode()])
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		return {}
	return r["body"]

# ---------------------------------------------------------------- koppelen

# Koppelcode voor een ander apparaat; geeft "" terug zonder verbinding.
func link_code() -> String:
	if _token() == "":
		await sync()
	if _token() == "":
		return ""
	var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/link")
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		return ""
	return String(r["body"].get("code", ""))

# Dit apparaat aan een ander account koppelen met de code van dat account. De profielen
# van hier worden daarna samengevoegd met die van het account. Geeft "" of een foutmelding.
func claim(code: String) -> String:
	while busy:
		await get_tree().process_frame
	_claiming = true
	# met de token van het huidige account erbij: de server ruimt dat account op als geen
	# ander apparaat het nog gebruikt
	var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/claim", {"code": code})
	_claiming = false
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		if r["status"] == 0:
			return "Geen verbinding met de server"
		return String((r["body"] as Dictionary).get("error", "Koppelen mislukt")) if typeof(r["body"]) == TYPE_DICTIONARY else "Koppelen mislukt"
	_switch(r["body"])
	var me: Dictionary = await _call(HTTPClient.METHOD_GET, "/me")
	if me["status"] == 200 and typeof(me["body"]) == TYPE_DICTIONARY:
		game._cfg.set_value(SEC, "google", bool(me["body"].get("google", false)))
	await sync()
	return ""

# Dit apparaat gaat naar een ander account (koppelcode of Google).
func _switch(body: Dictionary) -> void:
	game._cfg.set_value(SEC, "id", String(body["account"]))
	game._cfg.set_value(SEC, "token", String(body["token"]))
	game._cfg.set_value(SEC, "base", "")    # nieuw account: alles van hier komt erbij
	game._cfg.set_value(SEC, "sent", {})    # en alle tijden opnieuw naar de ranglijst
	_store()

# ---------------------------------------------------------------- zelf inzien en wissen

# Alles wat er online van je bewaard is, als nette JSON-tekst ("" zonder verbinding).
func export_data() -> String:
	if _token() == "":
		return ""
	var r: Dictionary = await _call(HTTPClient.METHOD_GET, "/export")
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		return ""
	return JSON.stringify(r["body"], "  ")

# Wist het online account (op alle apparaten); online opslaan gaat hier uit. De voortgang
# op dit apparaat zelf blijft staan. Geeft "" of een foutmelding.
func delete_account() -> String:
	while busy:
		await get_tree().process_frame
	if _token() == "":
		return "Er is nog geen online account"
	_claiming = true                 # tijdens het wissen niet syncen
	var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/delete")
	_claiming = false
	if r["status"] != 200:
		return "Geen verbinding met de server" if r["status"] == 0 else "Wissen mislukt"
	game._cfg.set_value(SEC, "off", true)
	game._cfg.set_value(SEC, "token", "")
	game._cfg.set_value(SEC, "google", false)
	game._cfg.set_value(SEC, "base", "")
	_store()
	_set_status("Online account gewist; online opslaan staat uit")
	merged.emit()
	return ""

# ---------------------------------------------------------------- inloggen met Google
# De pagina gaat naar Google en daarna terug naar het spel (dat dan opnieuw laadt); geen
# pop-up, die blokkeert Safari vaak. Na terugkomst vraagt sync() aan de server hoe het afliep.

func google() -> bool:
	return bool(game._cfg.get_value(SEC, "google", false))

func _login_id() -> String:
	var id := String(game._cfg.get_value(SEC, "login", ""))
	var t := int(game._cfg.get_value(SEC, "login_t", 0))
	if id == "" and OS.has_feature("web"):
		# webversie: de id staat in localStorage (zie start_google)
		var v = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('parkstad_login')||''}catch(e){return ''}})()", true)
		var parts := String(v if v != null else "").split("|")
		if parts.size() == 2:
			id = parts[0]
			t = int(parts[1])
	if int(Time.get_unix_time_from_system()) - t > LOGIN_MAX:
		return ""
	return id

func _clear_login() -> void:
	game._cfg.set_value(SEC, "login", "")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){try{localStorage.removeItem('parkstad_login')}catch(e){}})()", true)

# Geeft "" of een foutmelding.
func start_google() -> String:
	if _token() == "":
		await sync()
	if _token() == "":
		return "Geen verbinding met de server"
	var chars := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	var id := ""
	for _i in 32:
		id += chars[randi() % chars.length()]
	game._cfg.set_value(SEC, "login", id)
	game._cfg.set_value(SEC, "login_t", int(Time.get_unix_time_from_system()))
	_store()
	var back := ""
	if OS.has_feature("web"):
		# de save gaat in de browser pas iets later naar de opslag; de pagina gaat zo meteen
		# weg, dus de id ook in localStorage (dat schrijft meteen)
		JavaScriptBridge.eval("(function(){try{localStorage.setItem('parkstad_login', %s)}catch(e){}})()" % JSON.stringify("%s|%d" % [id, int(Time.get_unix_time_from_system())]), true)
		back = String(JavaScriptBridge.eval("location.href.split('#')[0]", true))
	var u := "%s/auth/google/start?login=%s&back=%s" % [url, id, back.uri_encode()]
	if OS.get_environment("PARKSTAD_NO_BROWSER") != "":
		print("LOGIN_URL=", u)       # tests: de test volgt de link zelf
		_poll = 3.0
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("location.href = %s" % JSON.stringify(u), true)
	else:
		OS.shell_open(u)             # computer: inloggen in de browser, het spel kijkt mee
		_poll = 3.0
	return ""

func _poll_login() -> void:
	var id := _login_id()
	if id == "":
		return
	var r: Dictionary = await _call(HTTPClient.METHOD_POST, "/auth/poll", {"login": id})
	if r["status"] == 0 or (r["status"] == 200 and typeof(r["body"]) == TYPE_DICTIONARY and r["body"].get("pending", false)):
		return                       # nog niet klaar: volgende keer
	_clear_login()
	_poll = -1.0
	if r["status"] != 200 or typeof(r["body"]) != TYPE_DICTIONARY:
		var err := String((r["body"] as Dictionary).get("error", "inloggen mislukt")) if typeof(r["body"]) == TYPE_DICTIONARY else "inloggen mislukt"
		notice = err.substr(0, 1).to_upper() + err.substr(1) + "."
		_store()
		return
	game._cfg.set_value(SEC, "google", true)
	if r["body"].has("token"):
		_switch(r["body"])
		notice = "Ingelogd met Google. Je had al een account: je profielen van hier zijn daarmee samengevoegd."
	else:
		notice = "Ingelogd met Google. Log op je andere apparaten ook in met Google, dan komen je profielen daar ook."
		_store()
	changed.emit()

# ---------------------------------------------------------------- samenvoegen

func _clean_doc(d) -> Dictionary:
	var out := {"profiles": {}, "deleted": []}
	if typeof(d) == TYPE_DICTIONARY:
		if typeof(d.get("profiles")) == TYPE_DICTIONARY:
			out["profiles"] = d["profiles"]
		if typeof(d.get("deleted")) == TYPE_ARRAY:
			out["deleted"] = d["deleted"]
	return out

func _same(a: Dictionary, b: Dictionary) -> bool:
	return JSON.stringify(a, "", true) == JSON.stringify(b, "", true)

func _base() -> Dictionary:
	return _clean_doc(JSON.parse_string(String(game._cfg.get_value(SEC, "base", ""))) if String(game._cfg.get_value(SEC, "base", "")) != "" else null)

func pid(i: int) -> String:
	return String(game._cfg.get_value(game._sec("profile", i), "pid", ""))

# Profiel op plek i als {sectie: {sleutel: waarde als tekst}}.
func read_profile(i: int) -> Dictionary:
	var out := {}
	for name in game.PROFILE_SECTIONS:
		var sec: String = game._sec(name, i)
		if not game._cfg.has_section(sec):
			continue
		var d := {}
		for k in game._cfg.get_section_keys(sec):
			d[k] = var_to_str(game._cfg.get_value(sec, k))
		out[name] = d
	return out

func _write_profile(i: int, prof: Dictionary) -> void:
	game._erase_slot(i)
	for name in prof:
		if not game.PROFILE_SECTIONS.has(name) or typeof(prof[name]) != TYPE_DICTIONARY:
			continue
		for k in prof[name]:
			var v = _value(prof[name][k])
			if v != null:
				game._cfg.set_value(game._sec(name, i), String(k), v)

# Alleen gewone waarden terug uit tekst (geen objecten).
static func _value(s):
	if typeof(s) != TYPE_STRING:
		return null
	var v = str_to_var(s)
	return v if typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_COLOR, TYPE_ARRAY, TYPE_DICTIONARY] else null

static func _num(s, fallback: float = 0.0) -> float:
	var v = _value(s)
	return float(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else fallback

# Eén sleutel samenvoegen: l = hier, s = server, b = base (tekst of null).
static func merge_key(sec: String, key: String, l, s, b):
	if l == null and s == null:
		return null
	if sec == "profile" and key == "money":
		var bv := _num(b)
		var lv := _num(l, bv)    # niet hier: hier niets veranderd
		return var_to_str(maxi(0, int(_num(s) + lv - bv)))
	# mijnpenningen: ritten van beide apparaten bij elkaar
	if sec == "count" and Pennings.ADD.has(key):
		var bc := _num(b)
		return var_to_str(maxi(0, int(_num(s) + _num(l, bc) - bc)))
	if sec == "profile" and key == "owned":
		var out: Array = []
		for side in [s, l]:
			var a = _value(side)
			if typeof(a) == TYPE_ARRAY:
				for c in a:
					if not out.has(c):
						out.append(c)
		return var_to_str(out)
	if (sec == "profile" and key == "last") or sec == "medal" or sec == "upgrades" or sec == "goals" or sec == "penning" \
			or (sec == "count" and not Pennings.ADD.has(key)):
		return l if s == null or (l != null and _num(l) > _num(s)) else s
	if sec == "best" or sec == "trial" or sec == "trial1":
		var lt := _num(l)
		var st := _num(s)
		if lt <= 0.0:
			return s if s != null else l
		return l if st <= 0.0 or lt < st else s
	# de rest: wat hier veranderd is, anders de server
	if l != null and l != b:
		return l
	return s if s != null else l

static func merge_profile(l: Dictionary, s: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	var secs := {}
	for d in [l, s]:
		for k in d:
			secs[k] = true
	for sec in secs:
		var ls: Dictionary = l.get(sec, {})
		var ss: Dictionary = s.get(sec, {})
		var bs: Dictionary = b.get(sec, {})
		var keys := {}
		for d in [ls, ss]:
			for k in d:
				keys[k] = true
		var m := {}
		for k in keys:
			var v = merge_key(String(sec), String(k), ls.get(k), ss.get(k), bs.get(k))
			if v != null:
				m[k] = v
		out[sec] = m
	return out

static func _name_of(prof: Dictionary) -> String:
	var v = _value((prof.get("profile", {}) as Dictionary).get("name"))
	return String(v).strip_edges().to_lower() if typeof(v) == TYPE_STRING else ""

# Voegt de save van de server samen met de profielen hier, zet het resultaat hier neer en
# geeft het terug (om naar de server te sturen).
func merge(server_doc: Dictionary) -> Dictionary:
	var base := _base()
	var before := _snapshot()
	var deleted: Array = (server_doc["deleted"] as Array).duplicate()
	for p in game._cfg.get_value(SEC, "deleted", []):
		if not deleted.has(p):
			deleted.append(p)
	var sp: Dictionary = server_doc["profiles"]
	var bp: Dictionary = base["profiles"]
	var local := {}    # pid -> plek
	for i in range(1, game.SLOTS + 1):
		if game.slot_exists(i):
			if pid(i) == "":
				game._cfg.set_value(game._sec("profile", i), "pid", game.new_pid())
			local[pid(i)] = i
	# Een profiel van hier met dezelfde naam als een profiel op de server dat hier nog niet
	# staat (bv. op twee apparaten "Cliff" gespeeld vóór het koppelen): dat is hetzelfde profiel.
	for p in sp:
		if deleted.has(p) or local.has(p):
			continue
		for q in local.keys():
			if not sp.has(q) and _name_of(sp[p]) != "" and _name_of(read_profile(local[q])) == _name_of(sp[p]):
				var i: int = local[q]
				local.erase(q)
				local[p] = i
				game._cfg.set_value(game._sec("profile", i), "pid", p)
				break
	var out := {"profiles": {}, "deleted": deleted}
	for p in sp:
		if deleted.has(p):
			continue
		var l: Dictionary = read_profile(local[p]) if local.has(p) else {}
		out["profiles"][p] = merge_profile(l, sp[p], bp.get(p, {}))
	for p in local:
		if deleted.has(p) or out["profiles"].has(p):
			continue
		if out["profiles"].size() < game.SLOTS:
			out["profiles"][p] = read_profile(local[p])
	# hier neerzetten
	for p in local.keys():
		if deleted.has(p):
			game._erase_slot(local[p])
			local.erase(p)
	for p in out["profiles"]:
		var i: int = local.get(p, -1)
		if i < 0:
			for j in range(1, game.SLOTS + 1):
				if not game.slot_exists(j):
					i = j
					break
		if i < 0:
			continue
		_write_profile(i, out["profiles"][p])
	if not game.slot_exists(game.slot):
		for j in range(1, game.SLOTS + 1):
			if game.slot_exists(j):
				game.slot = j
				game._cfg.set_value("settings", "slot", j)
				break
		if not game.slot_exists(game.slot):
			game.create_slot(1, "Speler 1")
	# vanaf nu is dit de server zoals hier verwerkt (zie "base" bovenaan)
	game._cfg.set_value(SEC, "base", JSON.stringify(server_doc, "", true))
	_store()
	if _snapshot() != before:
		game._name_changed()
		merged.emit()
	return out

func _snapshot() -> String:
	var all := {}
	for i in range(1, game.SLOTS + 1):
		all[str(i)] = read_profile(i)
	return JSON.stringify(all, "", true)
