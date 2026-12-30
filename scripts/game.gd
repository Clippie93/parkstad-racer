extends Node
# Autoload "Game": lijst met levels, voortgang (beste tijden, medailles) en scènewissels.

const SAVE_PATH := "user://parkstad_progress.cfg"
# Automatische tests zetten PARKSTAD_SAVE naar een eigen bestand, zodat ze nooit aan je
# echte records komen.
var save_path: String = OS.get_environment("PARKSTAD_SAVE") if OS.get_environment("PARKSTAD_SAVE") != "" else SAVE_PATH
const MENU_SCENE := "res://scenes/menu.tscn"
const RACE_SCENE := "res://scenes/race.tscn"
const GARAGE_SCENE := "res://scenes/garage.tscn"
const Catalog = preload("res://scripts/cars_catalog.gd")
const Xmas = preload("res://scripts/xmas.gd")

# Eén level per gemeente, met de Buitenring als finale. Levels zonder script zijn nog niet gebouwd.
const LEVELS := [
    {"id": "heerlen", "name": "Heerlen", "sub": "Mijnmuseum ON I  >  Pancratiusplein", "script": "res://scripts/levels/level_heerlen.gd"},
    {"id": "kerkrade", "name": "Kerkrade", "sub": "Nieuwstraat  >  Rolduc  >  Parkstad Limburg Stadion", "script": "res://scripts/levels/level_kerkrade.gd"},
    {"id": "landgraaf", "name": "Landgraaf", "sub": "Megaland / Pinkpop  >  SnowWorld", "script": "res://scripts/levels/level_landgraaf.gd"},
    {"id": "brunssum", "name": "Brunssum", "sub": "Brunssummerheide  >  Schachtwiel  >  Gregoriuskerk", "script": "res://scripts/levels/level_brunssum.gd"},
    {"id": "simpelveld", "name": "Simpelveld", "sub": "Miljoenenlijn  >  Huize Loreto  >  Station Simpelveld", "script": "res://scripts/levels/level_simpelveld.gd"},
    {"id": "voerendaal", "name": "Voerendaal", "sub": "Kasteel Puth  >  Kasteel Cortenbach", "script": "res://scripts/levels/level_voerendaal.gd"},
    {"id": "beekdaelen", "name": "Beekdaelen", "sub": "Schinveldse bossen  >  Kasteel Terborgh", "script": "res://scripts/levels/level_beekdaelen.gd"},
    {"id": "finale", "name": "Parkstad Finale", "sub": "De Buitenring: 3 ronden langs alle gemeenten", "script": "res://scripts/levels/level_finale.gd"},
]

const MEDAL_NAMES := ["", "BRONS", "ZILVER", "GOUD"]
const MEDAL_COLORS := [Color.WHITE, Color("c98a4b"), Color("d7dde2"), Color("f2c94c")]

var current_index := 0

# Versie van het spel (Project > Instellingen > application/config/version); staat klein
# naast de titel in het menu, zodat je ziet welke versie er live staat.
# Webversie: meld de pagina waar het spel is ("menu", "laden: verkeer", "race: Heerlen"),
# voor de probleemrapporten (zie html/head_include in export_presets.cfg).
static func web_stage(stage: String) -> void:
    if OS.has_feature("web"):
        JavaScriptBridge.eval("window.parkstadVersion = %s; window.parkstadStage && window.parkstadStage(%s)" % [JSON.stringify(version()), JSON.stringify(stage)], true)

# Webversie: welke rit er nu loopt ({} = geen). Valt het beeld weg (webglcontextlost), dan
# herlaadt de pagina en opent het menu deze rit weer (resume_ride; zie export_presets.cfg).
static func web_ride(ride: Dictionary) -> void:
    if OS.has_feature("web"):
        JavaScriptBridge.eval("window.parkstadRide = %s" % JSON.stringify("" if ride.is_empty() else JSON.stringify(ride)), true)

func current_ride() -> Dictionary:
    if mp_active():
        return {}          # samen racen: de kamer is na herladen weg
    var ride := {"city": String(current_level()["id"]), "free": free_ride, "trial": time_trial}
    if not daily.is_empty():
        ride["daily"] = daily
    elif time_trial and not challenge.is_empty() and int(challenge["level"]) == current_index:
        ride["challenge"] = challenge
    return ride

# Vanuit het menu, één keer: na "Het beeld viel weg" verder met dezelfde rit. True = gestart.
var _resume_done := false
func resume_ride() -> bool:
    if _resume_done:
        return false
    _resume_done = true
    if not OS.has_feature("web"):
        return false
    var v = JavaScriptBridge.eval("(function(){try{var r=sessionStorage.getItem('pr-verder')||'';sessionStorage.removeItem('pr-verder');if(r)window.parkstadResumed=true;return r}catch(e){return ''}})()", true)
    return start_ride(JSON.parse_string(String(v))) if v != null and String(v) != "" else false

func start_ride(ride) -> bool:
    if typeof(ride) != TYPE_DICTIONARY:
        return false
    var day = ride.get("daily")
    if typeof(day) == TYPE_DICTIONARY:
        var spec := parse_daily(day)
        if spec.is_empty():
            return false
        if day.has("test"):
            spec["test"] = true
        start_daily(spec)
        return true
    var i := level_index(String(ride.get("city", "")))
    if i < 0:
        return false
    var ch = ride.get("challenge")
    if typeof(ch) == TYPE_DICTIONARY and int(ch.get("level", -1)) == i:
        ch["level"] = i          # JSON maakt er kommagetallen van
        ch["ms"] = int(ch.get("ms", 0))
        ch["num"] = int(ch.get("num", 0))
        challenge = ch
        challenge_seen = true
    start_level(i, bool(ride.get("free", false)), bool(ride.get("trial", false)))
    return true

# Webversie: anonieme gebeurtenis voor de statistieken (zie /event in server/src/index.js):
# geen naam, alleen een willekeurig apparaatnummer, het soort apparaat en wat er gebeurt.
static func web_event(kind: String, data: Dictionary = {}) -> void:
    if OS.has_feature("web"):
        JavaScriptBridge.eval("window.parkstadEvent && window.parkstadEvent(%s, %s)" % [JSON.stringify(kind), JSON.stringify(data)], true)

static func version() -> String:
    return String(ProjectSettings.get_setting("application/config/version", ""))
var _cfg := ConfigFile.new()
# online account: profielen syncen tussen apparaten (zie account_sync.gd)
const AccountSync = preload("res://scripts/account_sync.gd")
var account: Node = null
var races_opened := 0   # races geladen sinds het spel open is (statistiek: eerste keer laden is koud)

# Shaders al in het menu voorbereiden (zie shader_warm.gd). Blijft daarna bestaan (houdt de
# vertaalde shaders vast). Per beeldstand een eigen reeks (23-12): Mooi, Gemiddeld en Snel
# gebruiken andere shadervarianten, dus na een wissel (Automatisch na een race die haperde, of
# zelf gekozen bij Instellingen) bereidt het menu de nieuwe stand voor. Zonder dit laadde de
# volgende race op trage apparaten 18 tot 20 s. PARKSTAD_NOWARM=1 voor tests.
var shader_warm: Node = null
var _warmed := {}            # beeldstand -> ShaderWarm (klaar, of gestopt en later weer verder)
func warm_shaders() -> void:
    if OS.get_environment("PARKSTAD_NOWARM") == "1":
        return
    var low := low_graphics()
    var weak := weak_device()
    var no_shadow := battery_saver() or weak
    var key := "%s|%s|%s" % [low, weak, no_shadow]
    # web: de browser alvast alle shaders van deze beeldstand tegelijk laten vertalen (web/shaders.js)
    var web_set := "" if no_shadow else "high"
    if low:
        web_set = "" if RaceEnv.scale_3d(low, weak) > 0.999 else ("fast" if no_shadow else "low")
    if web_set != "" and OS.has_feature("web"):
        JavaScriptBridge.eval("window.pkShaders && window.pkShaders.start('%s')" % web_set, true)
    var skip := 0
    if shader_warm != null:
        if shader_warm.key == key:
            shader_warm.resume()   # was hij nog niet klaar toen de race begon? dan nu verder
            return
        skip = shader_warm.texts_done()
        shader_warm.stop()
    if _warmed.has(key):
        shader_warm = _warmed[key]
        shader_warm.resume()
        return
    shader_warm = ShaderWarm.new()
    shader_warm.name = "ShaderWarm"
    shader_warm.key = key
    shader_warm.skip = skip
    shader_warm.low = low
    shader_warm.no_shadow = no_shadow
    shader_warm.weak = weak
    _warmed[key] = shader_warm
    add_child(shader_warm)

# Beeldstand gewijzigd in het menu: meteen de nieuwe stand voorbereiden (tijdens een race niet,
# dan doet het menu het straks).
func _rewarm_in_menu() -> void:
    var sc := get_tree().current_scene
    if shader_warm != null and sc != null and sc.scene_file_path == MENU_SCENE:
        warm_shaders()

func _ready() -> void:
    _cfg.load(save_path)
    _migrate_slots()
    _migrate()
    account = AccountSync.new()
    account.name = "Account"
    add_child(account)
    account.setup(self)
    _read_challenge()
    apply_controls()
    _setup_audio()
    _set_tab_icon()
    process_mode = Node.PROCESS_MODE_ALWAYS
    web_stage("start")
    # opstarttijd: van het openen van de pagina tot het spel draait (download + opstarten)
    var boot_ms = JavaScriptBridge.eval("Math.round(performance.now())", true) if OS.has_feature("web") else 0
    web_event("open", {"boot_ms": int(boot_ms) if boot_ms != null else 0, "gpu": RenderingServer.get_video_adapter_name().substr(0, 60)})
    # voor tests: meteen een kamer in (PARKSTAD_ROOM=ABCD)
    if OS.get_environment("PARKSTAD_ROOM") != "":
        net().join(OS.get_environment("PARKSTAD_ROOM"), player_name())

# ---------------------------------------------------------------- samen racen
# De verbinding met de multiplayer-server hangt aan Game, zodat hij blijft bestaan als
# het menu de race opstart en terug (zie MULTIPLAYER_PLAN.md, fase 1).
const NetClient = preload("res://scripts/net_client.gd")
var _net: Node = null

func net() -> Node:
    if _net == null:
        _net = NetClient.new()
        _net.name = "Net"
        add_child(_net)
        _net.message.connect(_on_net_message)
        _net.joined.connect(func(_id, _n):
            if _net.is_host():
                send_lobby()
            if _busy_sent:
                _send_busy()
            _send_name())
        _net.rejoined.connect(func():
            _send_busy()
            _send_name())
        _net.welcomed.connect(func(_id, _h, _p): _send_name())
        _net.left.connect(func(id): busy.erase(id))
        _net.welcomed.connect(func(_id, _h, _p):
            busy.clear()
            mp = {})
    return _net

# Instellingen van de kamer (kiest de host, fase 2): level en autoregel
# ("own" = ieder zijn eigen auto uit de garage, "equal" = iedereen de John Hatchback
# zonder upgrades, in de eigen kleur).
# "ai": tegenstanders van de computer op de lege startplekken (0 = uit, 1 = makkelijk,
# 2 = normaal, 3 = moeilijk); de host rekent ze uit en stuurt hun posities door.
# "at": servertijd (ms) waarop de host de race start; 0 = niet aan het aftellen. Iedereen
# in de kamer ziet zo dezelfde aftelling, en een nieuwe host neemt hem over.
# "bump": botsen tegen de andere spelers (aan) of door elkaar heen rijden (uit).
var lobby := {"level": 0, "rule": "own", "ai": 2, "at": 0.0, "bump": true}
const COUNTDOWN_MS := 5000.0
const Sfx = preload("res://scripts/sfx.gd")
var _cd_last := -1
var _started_ms := -100000
var _cd_label: Label = null
# Wie in de kamer nog aan het rijden is (id -> true): de volgende race wacht daarop, tot
# RACER_WAIT_MS na het aftellen; daarna start hij zonder hen (zij rijden gewoon hun race uit).
var busy := {}
var _busy_sent := false
var _calm_frames := 0
const RACER_WAIT_MS := 30000.0
# De multiplayer-race die nu loopt (leeg = gewone race): level, regel en de startvolgorde.
var mp := {}

func mp_active() -> bool:
    return not mp.is_empty() and in_room()

func send_lobby() -> void:
    net().send_json({"t": "lobby", "level": int(lobby["level"]), "rule": String(lobby["rule"]), "ai": int(lobby.get("ai", 2)), "at": float(lobby.get("at", 0.0)), "bump": bool(lobby.get("bump", true))})

# Host: aftellen starten (of stoppen). Na COUNTDOWN_MS start de race vanzelf (zie _process).
func toggle_countdown() -> void:
    # niet vlak na een start (de race laadt nog): anders telt de volgende al af tijdens het rijden
    if not net().is_host() or not _in_menu() or Time.get_ticks_msec() - _started_ms < 3000:
        return
    lobby["at"] = 0.0 if countdown_left() >= 0.0 else net().server_time_ms() + COUNTDOWN_MS
    send_lobby()

# Seconden tot de start, of -1 als er niet wordt afgeteld.
func countdown_left() -> float:
    var at: float = float(lobby.get("at", 0.0))
    if at <= 0.0 or not in_room():
        return -1.0
    return maxf((at - net().server_time_ms()) / 1000.0, 0.0)

# Spelers waar de start op wacht: wie even weg is (verbinding kwijt; tot hij terug is of zijn
# plek vervalt) en wie de vorige race nog rijdt (hooguit RACER_WAIT_MS na het aftellen).
# Elk als "naam (even weg)" / "naam (rijdt nog)".
func waiting_for() -> Array:
    var names: Array = []
    if not in_room():
        return names
    for id in net().away:
        names.append("%s (even weg)" % String(net().players.get(id, "speler %d" % id)))
    if _racer_wait_left() > 0.0:
        for id in busy:
            if id != net().my_id and not net().away.has(id) and net().players.has(id):
                names.append("%s (rijdt nog)" % String(net().players[id]))
    return names

# Hoe lang de start nog op rijders wacht (ms), gerekend vanaf het einde van het aftellen.
func _racer_wait_left() -> float:
    var at: float = float(lobby.get("at", 0.0))
    if at <= 0.0:
        return 0.0
    return maxf(at + RACER_WAIT_MS - net().server_time_ms(), 0.0)

# Zelf in een multiplayer-race aan het rijden (laden, aftellen of racen)?
func _driving_mp() -> bool:
    var sc := get_tree().current_scene
    return mp_active() and sc != null and sc.get("state") != null and sc.get("level") != null and int(sc.get("state")) <= 1

# Je naam in de kamer. De server kent alleen de naam van toen je binnenkwam; wie zijn naam
# daarna verandert (profiel hernoemd of gewisseld) stuurt hem zelf door, en ook opnieuw als
# er iemand bijkomt (die kreeg van de server nog de oude naam).
func _send_name() -> void:
    if _net == null or _net.my_id == 0:
        return
    var n := player_name()
    _net.player_name = n                       # ook bij opnieuw verbinden
    _net.players[_net.my_id] = n
    _net.send_json({"t": "name", "name": n})

func _name_changed() -> void:
    if in_room():
        _send_name()

func _send_busy() -> void:
    if in_room():
        net().send_json({"t": "busy", "on": _busy_sent})

# Aftellen in de kamer: een deuntje bij het begin en piepjes bij 3, 2, 1, zodat je het hoort
# als je even iets anders doet. Op het uitslagscherm van de vorige race staat het aftellen
# ook in beeld. Tijdens het rijden zelf niet (geen piepjes en tekst door je race heen).
func _countdown_feedback() -> void:
    var left := countdown_left()
    var sc := get_tree().current_scene
    var driving: bool = sc != null and sc.get("state") != null and sc.get("level") != null and int(sc.get("state")) <= 1
    var n: int = ceili(left) if left > 0.0 else (0 if left == 0.0 else -1)
    if n != _cd_last:
        if not driving:
            if n > 3 and (_cd_last < 0 or _cd_last == 0):
                Sfx.play(self, "lap", -2.0)
            elif n >= 1 and n <= 3:
                Sfx.play(self, "beep", -4.0)
        _cd_last = n
    var show: bool = left >= 0.0 and not driving and not _in_menu()
    if show and _cd_label == null:
        var layer := CanvasLayer.new()
        layer.layer = 50
        add_child(layer)
        _cd_label = Label.new()
        _cd_label.add_theme_font_size_override("font_size", 26)
        _cd_label.add_theme_color_override("font_color", Color("ffd34d"))
        var bg := StyleBoxFlat.new()
        bg.bg_color = Color(0.06, 0.08, 0.1, 0.85)
        bg.set_corner_radius_all(8)
        bg.content_margin_left = 18
        bg.content_margin_right = 18
        bg.content_margin_top = 6
        bg.content_margin_bottom = 6
        _cd_label.add_theme_stylebox_override("normal", bg)
        _cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _cd_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
        _cd_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
        _cd_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
        _cd_label.offset_bottom = -28
        layer.add_child(_cd_label)
    if _cd_label != null:
        _cd_label.visible = show
        if show:
            var wait := waiting_for()
            _cd_label.text = ("Volgende race start over %d..." % n if n > 0
                else ("Wacht op %s..." % ", ".join(wait) if not wait.is_empty() else "Volgende race start..."))

func _in_menu() -> bool:
    var sc := get_tree().current_scene
    return sc == null or sc.get("level") == null

# Host: iedereen in de kamer start dit level (ook de host zelf).
func start_mp_race() -> void:
    if not net().is_host():
        return
    # wie nog rijdt (de wachttijd is om) doet niet mee; die rijdt zijn race gewoon uit
    var ids: Array = []
    for id in net().players.keys():
        if id == net().my_id or not busy.has(id) or net().away.has(id):
            ids.append(id)
    ids.sort()
    var msg := {"t": "start", "level": int(lobby["level"]), "rule": String(lobby["rule"]), "ai": int(lobby.get("ai", 2)), "bump": bool(lobby.get("bump", true)), "grid": ids}
    net().send_json(msg)
    _begin_mp(msg)

func _begin_mp(msg: Dictionary) -> void:
    var grid: Array = []
    for x in msg.get("grid", []):
        grid.append(int(x))
    lobby["at"] = 0.0
    _started_ms = Time.get_ticks_msec()
    mp = {"level": int(msg["level"]), "rule": String(msg.get("rule", "own")), "ai": int(msg.get("ai", 0)), "bump": bool(msg.get("bump", false)), "grid": grid}
    start_level(int(msg["level"]))

func _on_net_message(_from: int, msg: Dictionary) -> void:
    match String(msg.get("t", "")):
        "lobby":
            lobby = {"level": int(msg.get("level", 0)), "rule": String(msg.get("rule", "own")), "ai": int(msg.get("ai", 0)), "at": float(msg.get("at", 0.0)), "bump": bool(msg.get("bump", false))}
        "name":
            var nm := String(msg.get("name", "")).strip_edges().left(20)
            if nm != "" and net().players.has(_from):
                net().players[_from] = nm
        "busy":
            if bool(msg.get("on", false)):
                busy[_from] = true
            else:
                busy.erase(_from)
        "start":
            lobby["at"] = 0.0   # aftellen voorbij, ook voor wie niet meedoet
            if _driving_mp():
                return          # nog midden in je race: niet eruit trekken
            # alleen als je bij het startsein in de kamer zat
            if (msg.get("grid", []) as Array).has(float(net().my_id)) or (msg.get("grid", []) as Array).has(net().my_id):
                _begin_mp(msg)

func in_room() -> bool:
    # tijdens het opnieuw verbinden (even weg op de telefoon) zit je nog gewoon in de kamer
    return _net != null and _net.my_id != 0 and (_net.is_open() or _net.reconnecting)

# Naam van het actieve profiel, voor de andere spelers.
func player_name() -> String:
    var n := profile_name()
    return n if n != "" else "Speler"

# Eigen startnummer van het profiel (Profiel > Startnummer), 0-99. Standaard 1.
func race_number(i: int = -1) -> int:
    return clampi(int(_cfg.get_value(_sec("profile", i), "number", 1)), 0, 99)

# In de online ranglijst met profielnaam of anoniem (per profiel, synct mee). Standaard
# anoniem: een (kinder)naam komt pas in de openbare lijst als de speler dat zelf kiest.
func board_anon(i: int = -1) -> bool:
    return bool(_cfg.get_value(_sec("profile", i), "board_anon", true))

func set_board_anon(v: bool, i: int = -1) -> void:
    if slot_exists(slot if i == -1 else i):
        _cfg.set_value(_sec("profile", i), "board_anon", v)
        _cfg.save(save_path)
        _sync_soon()

func set_race_number(n: int, i: int = -1) -> void:
    if slot_exists(slot if i == -1 else i):
        _cfg.set_value(_sec("profile", i), "number", clampi(n, 0, 99))
        _cfg.save(save_path)
        _sync_soon()

# ---------------------------------------------------------------- batterij
# Beeldjes per seconde: tijdens het racen 60 (of 30 met Batterij sparen); in menu's, de
# garage, het laadscherm, het pauzemenu en het eindscherm is 30 ruim genoeg. Telefoons met
# een 120 Hz-scherm zouden anders twee keer zoveel tekenen. Minder beeldjes = minder werk
# voor de grafische chip = koeler en zuiniger.
const RACE_FPS := 60
const SAVER_FPS := 30
const CALM_FPS := 30
var _fps_t := 0.0

func _process(delta: float) -> void:
    _countdown_feedback()
    # zelf aan het rijden of niet: doorgeven (de host wacht met starten op wie nog rijdt)
    if _net != null and in_room():
        var d := _driving_mp()
        if d != _busy_sent:
            _busy_sent = d
            _send_busy()
        # laden van een level (en de eerste seconden erna) hapert soms lang: dat is geen
        # weggevallen verbinding
        var sc := get_tree().current_scene
        if sc != null and sc.get("loading") == true:
            _calm_frames = 30
        if _calm_frames > 0:
            _calm_frames -= 1
            _net.calm_until = Time.get_ticks_msec() + 3000
    # host: aftellen voorbij en niemand meer even weg -> iedereen start
    if _net != null and _net.is_host() and countdown_left() == 0.0 and waiting_for().is_empty() and _in_menu():
        start_mp_race()
    var fps: int = CALM_FPS
    var sc := get_tree().current_scene
    if sc != null and not get_tree().paused and "state" in sc and int(sc.get("state")) <= 1:
        var pn = sc.get("panel")
        if pn == null or not (pn as CanvasItem).visible:
            fps = SAVER_FPS if battery_saver() else RACE_FPS
    if Engine.max_fps != fps:
        Engine.max_fps = fps
    # in de browser het gemeten aantal beeldjes per seconde bijhouden (voor tests)
    _fps_t -= delta
    if _fps_t <= 0.0 and OS.has_feature("web"):
        _fps_t = 1.0
        JavaScriptBridge.eval("window.parkstadFps = %d" % Engine.get_frames_per_second(), true)

# Achteruitkijkspiegel bovenin het scherm (Instellingen).
func rear_mirror() -> bool:
    return bool(_cfg.get_value("settings", "rear_mirror", true))

func set_rear_mirror(on: bool) -> void:
    _cfg.set_value("settings", "rear_mirror", on)
    _cfg.save(save_path)

# Tijdrit: spookauto van de rit waar je tegen rijdt (aan/uit in het pauzemenu).
func ghost_on() -> bool:
    return bool(_cfg.get_value("settings", "ghost", true))

func set_ghost_on(on: bool) -> void:
    _cfg.set_value("settings", "ghost", on)
    _cfg.save(save_path)

func battery_saver() -> bool:
    return bool(_cfg.get_value("settings", "battery_saver", false))

func set_battery_saver(on: bool) -> void:
    _cfg.set_value("settings", "battery_saver", on)
    _cfg.save(save_path)
    _rewarm_in_menu()

# Icoon in het browsertabblad: Godot zet bij het opstarten zijn eigen logo neer (het
# projecticoon zit alleen als geïmporteerde textuur in het spel), dus zetten we hier
# zelf het Parkstad Racer-icoon terug.
func _set_tab_icon() -> void:
    if not OS.has_feature("web"):
        return
    var tex: Texture2D = load("res://assets/icon/icon_144.png")
    if tex == null:
        return
    var img: Image = tex.get_image()
    if img == null:
        return
    if img.is_compressed():
        img.decompress()
    img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
    DisplayServer.set_icon(img)

# ---------------------------------------------------------------- geluid
# Drie geluidskanalen met eigen volume (instelbaar in het menu): muziek, effecten, motor.
# Ze staan vast in default_bus_layout.tres: in de webversie worden kanalen die pas tijdens
# het spelen worden aangemaakt niet doorgegeven aan de browser, en dan blijft het stil.
# Het aanmaken hieronder is alleen nog een vangnet.
# "Master" is het hoofdkanaal waar alle andere op uitkomen: de hoofdvolume-slider.
const AUDIO_BUSES := {"Master": "Hoofdvolume", "Music": "Muziek", "SFX": "Effecten", "Motor": "Motor en banden"}
const AUDIO_DEFAULTS := {"Master": 1.0, "Music": 0.6, "SFX": 0.8, "Motor": 0.6}
const MENU_MUSIC := "res://assets/menu_music.wav"
const XMAS_MUSIC := "res://assets/xmas_music.wav"   # Jingle Bells, zie tools/xmas_music.py en xmas.gd
var music: AudioStreamPlayer

func _setup_audio() -> void:
    for bus in AUDIO_BUSES:
        if AudioServer.get_bus_index(bus) < 0:
            AudioServer.add_bus()
            var i: int = AudioServer.bus_count - 1
            AudioServer.set_bus_name(i, bus)
            AudioServer.set_bus_send(i, "Master")
        _apply_volume(bus)
    music = AudioStreamPlayer.new()
    music.bus = "Music"
    music.process_mode = Node.PROCESS_MODE_ALWAYS
    music.stream = load(XMAS_MUSIC if Xmas.active() else MENU_MUSIC)   # loopt via de importinstelling (edit/loop_mode)
    add_child(music)

func volume(bus: String) -> float:
    return float(_cfg.get_value("settings", "volume_" + bus, AUDIO_DEFAULTS[bus]))

func set_volume(bus: String, v: float) -> void:
    _cfg.set_value("settings", "volume_" + bus, clampf(v, 0.0, 1.0))
    _cfg.save(save_path)
    _apply_volume(bus)

func _apply_volume(bus: String) -> void:
    var i: int = AudioServer.get_bus_index(bus)
    var v: float = volume(bus)
    AudioServer.set_bus_mute(i, v <= 0.001)
    AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))

# Aanraakknoppen in de race: "auto" (alleen met touchscreen), "on" of "off".
func touch_mode() -> String:
    return String(_cfg.get_value("settings", "touch", "auto"))

func set_touch_mode(mode: String) -> void:
    _cfg.set_value("settings", "touch", mode)
    _cfg.save(save_path)

# Soort aanraakbesturing: "stick" (joystick + knoppen, standaard sinds 20-11), "tap" (tikken) of "tilt" (kantelen).
# Moeilijkheid (Instellingen): 0 = Makkelijk, 1 = Normaal, 2 = Moeilijk. Geldt voor alle profielen.
const DIFFICULTIES := ["Makkelijk", "Normaal", "Moeilijk"]
func difficulty() -> int:
    return clampi(int(_cfg.get_value("settings", "difficulty", 1)), 0, 2)

func set_difficulty(d: int) -> void:
    _cfg.set_value("settings", "difficulty", clampi(d, 0, 2))
    _cfg.save(save_path)

# Grafische kwaliteit (Instellingen): "auto" (gemeten, zie gfx_level), "high" (Mooi),
# "low" (Gemiddeld) of "fast" (Snel: ook zonder schaduwen, zie weak_device).
func graphics_mode() -> String:
    return String(_cfg.get_value("settings", "graphics", "auto"))

func set_graphics_mode(mode: String) -> void:
    _cfg.set_value("settings", "graphics", mode)
    _cfg.save(save_path)
    _rewarm_in_menu()

# Telefoon of tablet (ook een iPad die zich in Safari als Mac voordoet): dan tonen de
# instellingen de schermknoppen; op pc/Mac de toetsen en de controller.
func handheld() -> bool:
    if OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android"):
        return true
    return OS.has_feature("web") and DisplayServer.is_touchscreen_available()

func low_graphics() -> bool:
    return gfx_level() != "high"

# Wat er echt gebruikt wordt: de keuze bij Instellingen, of bij Automatisch het niveau dat bij
# dit apparaat past. Automatisch meet na elke race hoe soepel het liep (auto_gfx_feedback):
# haperde het, dan een stap lager (Mooi > Gemiddeld > Snel); liep het drie races op rij
# soepel, dan weer een stap hoger, tot Gemiddeld op een telefoon of tablet en Mooi op een
# computer. De eerste gok: computer Mooi, telefoon Gemiddeld, een zwakke grafische chip
# (Mali, PowerVR) meteen Snel. Uit de statistieken (21-12): zo'n chip haalt 17-27 beeldjes
# per seconde met tot de helft haperende beeldjes. PARKSTAD_WEAK=1 alleen voor tests.
const GFX_STEPS := ["fast", "low", "high"]
var _bake_gfx: String = String(JavaScriptBridge.eval("window.pkBake || ''", true)) if OS.has_feature("web") else ""   # alleen voor tools/bake_shaders.mjs
func gfx_level() -> String:
    if OS.get_environment("PARKSTAD_WEAK") == "1":
        return "fast"
    if _bake_gfx != "":
        return _bake_gfx
    var m := graphics_mode()
    if m != "auto":
        return m
    return String(_cfg.get_value("settings", "auto_gfx", _auto_gfx_guess()))

func _auto_gfx_ceiling() -> String:
    return "low" if handheld() else "high"

func _auto_gfx_guess() -> String:
    if not handheld():
        return "high"
    var gpu := RenderingServer.get_video_adapter_name().to_lower()
    if gpu.contains("mali") or gpu.contains("powervr"):
        return "fast"
    return "low"

# Na een race: slow = procent beeldjes trager dan 50 ms. Hangt niet af van 30 of 60
# beeldjes per seconde (Batterij sparen), alleen van echt haperen.
const AUTO_GFX_BAD := 3.0
const AUTO_GFX_GOOD := 0.3
func auto_gfx_feedback(frames: int, slow: float) -> void:
    if graphics_mode() != "auto" or frames < 300 or OS.get_environment("PARKSTAD_WEAK") == "1":
        return
    var lv := gfx_level()
    var i: int = GFX_STEPS.find(lv)
    var good: int = int(_cfg.get_value("settings", "auto_gfx_good", 0))
    if slow > AUTO_GFX_BAD:
        if i > 0:
            lv = GFX_STEPS[i - 1]
        good = 0
    elif slow < AUTO_GFX_GOOD:
        good += 1
        if good >= 3 and i < GFX_STEPS.find(_auto_gfx_ceiling()):
            lv = GFX_STEPS[i + 1]
            good = 0
    else:
        good = 0
    _cfg.set_value("settings", "auto_gfx", lv)
    _cfg.set_value("settings", "auto_gfx_good", good)
    _cfg.save(save_path)

# Snel: ook zonder schaduwen en met minder details (race.gd _sun en _cull_details).
func weak_device() -> bool:
    return gfx_level() == "fast"

# Politie (Instellingen): aan of uit. Op Makkelijk komt er nooit politie.
func police_enabled() -> bool:
    return bool(_cfg.get_value("settings", "police", true))

func set_police_enabled(on: bool) -> void:
    _cfg.set_value("settings", "police", on)
    _cfg.save(save_path)

# ---------------------------------------------------------------- toetsen en controller
# Eigen indeling (Instellingen > Toetsen instellen), voor alle profielen samen; zie controls.gd.
const Controls = preload("res://scripts/controls.gd")

func key_bindings() -> Dictionary:
    return _cfg.get_value("keys", "map", {})

func set_key_binding(action: String, keys: Array, pad: String) -> void:
    var all: Dictionary = key_bindings()
    all[action] = {"k": keys, "p": pad}
    _cfg.set_value("keys", "map", all)
    _cfg.save(save_path)
    apply_controls()

func reset_key_bindings() -> void:
    if _cfg.has_section("keys"):
        _cfg.erase_section("keys")
    _cfg.save(save_path)
    apply_controls()

func apply_controls() -> void:
    Controls.apply(key_bindings())

# Camerastandpunt in de race (Instellingen en pauzemenu).
const CAMERA_VIEWS := [["normal", "Achter"], ["far", "Achter, hoger en verder"], ["drone", "Drone (hoog, schuin achter)"], ["close", "Achter, dichtbij"], ["hood", "Bumper (geen auto in beeld)"], ["inside", "Binnenin"]]

func camera_view() -> String:
    var v := String(_cfg.get_value("settings", "camera", "normal"))
    for c in CAMERA_VIEWS:
        if c[0] == v:
            return v
    return "normal"

func set_camera_view(v: String) -> void:
    _cfg.set_value("settings", "camera", v)
    _cfg.save(save_path)

func camera_view_name(v: String) -> String:
    for c in CAMERA_VIEWS:
        if c[0] == v:
            return String(c[1])
    return v

func touch_scheme() -> String:
    return String(_cfg.get_value("settings", "touch_scheme", "stick"))

func set_touch_scheme(mode: String) -> void:
    _cfg.set_value("settings", "touch_scheme", mode)
    _cfg.save(save_path)

func tilt_inverted() -> bool:
    return bool(_cfg.get_value("settings", "tilt_invert", false))

func set_tilt_inverted(on: bool) -> void:
    _cfg.set_value("settings", "tilt_invert", on)
    _cfg.save(save_path)

func play_menu_music() -> void:
    if music.stream != null and not music.playing:
        music.play()

func stop_music() -> void:
    music.stop()

# Oude opslag: de startauto heette eerst "sjeng", nu "john". Zet bezit, keuze, upgrades
# en lak één keer om, zodat er niets verloren gaat.
func _migrate() -> void:
    var changed := false
    var owned: Array = _cfg.get_value(_sec("profile"), "owned", [])
    if owned.has("sjeng"):
        owned.erase("sjeng")
        if not owned.has("john"):
            owned.insert(0, "john")
        _cfg.set_value(_sec("profile"), "owned", owned)
        changed = true
    if String(_cfg.get_value(_sec("profile"), "selected", "")) == "sjeng":
        _cfg.set_value(_sec("profile"), "selected", "john")
        changed = true
    if _cfg.has_section(_sec("upgrades")):
        for k in _cfg.get_section_keys(_sec("upgrades")):
            if String(k).begins_with("sjeng_"):
                _cfg.set_value(_sec("upgrades"), "john_" + String(k).substr(6), _cfg.get_value(_sec("upgrades"), k))
                _cfg.erase_section_key(_sec("upgrades"), k)
                changed = true
    if _cfg.has_section_key(_sec("paint"), "sjeng"):
        _cfg.set_value(_sec("paint"), "john", _cfg.get_value(_sec("paint"), "sjeng"))
        _cfg.erase_section_key(_sec("paint"), "sjeng")
        changed = true
    # Records van vóór de bochtfysica (19-11) zijn niet meer te halen: één keer alle beste
    # tijden wissen, in alle profielen. Medailles blijven staan (die spelen levels vrij).
    if int(_cfg.get_value("settings", "records_reset", 0)) < 1:
        for i in range(1, SLOTS + 1):
            if _cfg.has_section(_sec("best", i)):
                _cfg.erase_section(_sec("best", i))
        _cfg.set_value("settings", "records_reset", 1)
        changed = true
    # elk profiel een vaste code, zodat het op andere apparaten hetzelfde profiel blijft
    for i in range(1, SLOTS + 1):
        if slot_exists(i) and String(_cfg.get_value(_sec("profile", i), "pid", "")) == "":
            _cfg.set_value(_sec("profile", i), "pid", new_pid())
            changed = true
    if changed:
        _cfg.save(save_path)

func new_pid() -> String:
    var b := PackedByteArray()
    for _i in 6:
        b.append(randi() % 256)
    return b.hex_encode()

func _sync_soon() -> void:
    if account != null:
        account.soon()

# Profiel op plek i is weg (gewist of overschreven): ook op de andere apparaten wissen.
func _mark_deleted(i: int) -> void:
    var p := String(_cfg.get_value(_sec("profile", i), "pid", ""))
    if p != "":
        var list: Array = _cfg.get_value("account", "deleted", [])
        if not list.has(p):
            list.append(p)
        _cfg.set_value("account", "deleted", list)

# ---------------------------------------------------------------- profielen
# Er zijn 3 opslagplekken. Alles van een speler (geld, auto's, upgrades, lak, records,
# medailles, testmodus) staat in secties met het voorvoegsel "p<nr>_", bv. "p1_profile".
# Geluidsinstellingen en het actieve profiel staan in "settings" en gelden voor iedereen.
# In de browser (webexport) schrijft Godot user:// naar de IndexedDB van de site, dus dit
# bestand blijft daar ook gewoon bewaard.
const SLOTS := 3
const PROFILE_SECTIONS := ["profile", "best", "medal", "upgrades", "paint", "settings", "trial", "trialsplit", "bestinfo", "trial1", "trialsplit1", "goals", "count", "penning"]
var slot := 1

func _sec(name: String, i: int = -1) -> String:
    return "p%d_%s" % [slot if i < 0 else i, name]

func _save() -> void:
    _cfg.set_value(_sec("profile"), "last", int(Time.get_unix_time_from_system()))
    _cfg.save(save_path)
    _sync_soon()

# Oude opslag (zonder profielen) wordt profiel 1, zodat er niets verloren gaat.
func _migrate_slots() -> void:
    var changed := false
    for name in PROFILE_SECTIONS:
        if not _cfg.has_section(name):
            continue
        for k in _cfg.get_section_keys(name):
            if name == "settings" and k != "test_mode":
                continue
            _cfg.set_value("p1_" + name, k, _cfg.get_value(name, k))
            _cfg.erase_section_key(name, k)
            changed = true
    if changed and not _cfg.has_section_key("p1_profile", "name"):
        _cfg.set_value("p1_profile", "name", "Speler 1")
    slot = int(_cfg.get_value("settings", "slot", 1))
    if not slot_exists(slot):
        for i in range(1, SLOTS + 1):
            if slot_exists(i):
                slot = i
                break
    if not slot_exists(slot):
        create_slot(1, "Speler 1")
        return
    if changed:
        _cfg.save(save_path)

func slot_exists(i: int) -> bool:
    return _cfg.has_section_key(_sec("profile", i), "name")

func profile_name(i: int = -1) -> String:
    return String(_cfg.get_value(_sec("profile", i), "name", ""))

# Samenvatting voor het profielscherm.
func slot_info(i: int) -> Dictionary:
    # alle medailles: per stad en per niveau telt elke medaille mee (jouw keuze, 25-11)
    var medals := [0, 0, 0, 0]
    for lv in LEVELS:
        for d in range(DIFFICULTIES.size()):
            medals[best_medal(String(lv["id"]), d, i)] += 1
    return {"name": profile_name(i), "money": int(_cfg.get_value(_sec("profile", i), "money", 0)),
        "gold": medals[3], "silver": medals[2], "bronze": medals[1],
        "last": int(_cfg.get_value(_sec("profile", i), "last", 0))}

func select_slot(i: int) -> void:
    if not slot_exists(i):
        return
    slot = i
    _cfg.set_value("settings", "slot", i)
    _cfg.save(save_path)
    _name_changed()

func _erase_slot(i: int) -> void:
    for name in PROFILE_SECTIONS:
        if _cfg.has_section(_sec(name, i)):
            _cfg.erase_section(_sec(name, i))

# Nieuw (leeg) profiel op plek i en meteen kiezen.
func create_slot(i: int, name: String) -> void:
    if slot_exists(i):
        _mark_deleted(i)
        _forget_ghosts(i)
        _forget_daily(i)
    _erase_slot(i)
    _cfg.set_value(_sec("profile", i), "name", _clean_name(name, i))
    _cfg.set_value(_sec("profile", i), "pid", new_pid())
    _cfg.set_value(_sec("profile", i), "owned", ["john"])
    _cfg.set_value(_sec("profile", i), "selected", "john")
    slot = i
    _cfg.set_value("settings", "slot", i)
    _save()
    _name_changed()

func rename_slot(i: int, name: String) -> void:
    if slot_exists(i):
        _cfg.set_value(_sec("profile", i), "name", _clean_name(name, i))
        _cfg.save(save_path)
        _sync_soon()
        if i == slot:
            _name_changed()

# Wist een profiel. Was het het actieve profiel, dan wordt een ander gekozen (of een nieuw
# leeg profiel gemaakt als er geen meer over is).
func delete_slot(i: int) -> void:
    _mark_deleted(i)
    _forget_ghosts(i)
    _forget_daily(i)
    _erase_slot(i)
    if i == slot:
        for j in range(1, SLOTS + 1):
            if slot_exists(j):
                select_slot(j)
                _sync_soon()
                return
        create_slot(1, "Speler 1")
        return
    _cfg.save(save_path)
    _sync_soon()

func _clean_name(name: String, i: int) -> String:
    var n: String = name.strip_edges().substr(0, 16)
    return n if n != "" else "Speler %d" % i

func current_level() -> Dictionary:
    return LEVELS[current_index]

func is_built(i: int) -> bool:
    return String(LEVELS[i]["script"]) != ""

# Testmodus: alle gebouwde levels zijn speelbaar zonder eerst de vorige te halen.
func test_mode() -> bool:
    return bool(_cfg.get_value(_sec("settings"), "test_mode", false))

func set_test_mode(on: bool) -> void:
    _cfg.set_value(_sec("settings"), "test_mode", on)
    _save()

# Vrijspelen (21-12, jouw idee): alle steden meteen open, zodat je direct in je eigen stad
# kunt rijden. Alleen de finale verdien je: win in FINALE_NEED verschillende steden, of rij
# in FINALE_NEED steden een gouden tijdrit. Eerst moest je in elke stad in de top 3 eindigen
# om de volgende te openen; wie de finale zo al open had, houdt hem.
const FINALE_NEED := 4
func is_unlocked(i: int) -> bool:
    if i < LEVELS.size() - 1 or test_mode():
        return true
    return finale_open()

func finale_open() -> bool:
    var sec := _sec("profile")
    if bool(_cfg.get_value(sec, "finale_open", false)):
        return true
    # eenmalig: open volgens de oude regel (top 3 in Beekdaelen)? Dan blijft hij open.
    if not bool(_cfg.get_value(sec, "finale_rule2", false)):
        _cfg.set_value(sec, "finale_rule2", true)
        if best_medal_any(String(LEVELS[LEVELS.size() - 2]["id"])) > 0:
            _cfg.set_value(sec, "finale_open", true)
        _save()
        if bool(_cfg.get_value(sec, "finale_open", false)):
            return true
    if finale_wins() >= FINALE_NEED or finale_golds() >= FINALE_NEED:
        _cfg.set_value(sec, "finale_open", true)
        _save()
        return true
    return false

# In hoeveel steden (zonder de finale) je een race gewonnen hebt (goud = eerste plaats).
func finale_wins() -> int:
    var n := 0
    for i in LEVELS.size() - 1:
        if best_medal_any(String(LEVELS[i]["id"])) >= 3:
            n += 1
    return n

# In hoeveel steden (zonder de finale) je een gouden tijdrit hebt.
func finale_golds() -> int:
    var n := 0
    for i in LEVELS.size() - 1:
        if trial_medal(String(LEVELS[i]["id"])) >= 3:
            n += 1
    return n

# Tijdritmedailles (21-12): ten opzichte van de ideale rit met de tijdritauto (John Hatchback
# zonder upgrades; race.gd profile_for). Goede spelers rijden 2-5% sneller dan die ideale rit
# (ze snijden bochten aan), dus goud = binnen 1%, zilver 8%, brons 18%. De ideale tijden zijn
# één keer uitgerekend; verandert een route, dan hier opnieuw (zie race.gd trial_ideal).
const TRIAL_IDEAL := {"heerlen": 93.2, "kerkrade": 83.1, "landgraaf": 69.7, "brunssum": 61.1,
    "simpelveld": 74.6, "voerendaal": 60.3, "beekdaelen": 60.2, "finale": 55.7}
const TRIAL_MEDAL_F := [0.0, 1.18, 1.08, 1.01]
func trial_medal_time(id: String, medal: int) -> float:
    return snappedf(float(TRIAL_IDEAL.get(id, 0.0)) * TRIAL_MEDAL_F[medal], 0.1)

func trial_medal(id: String, time: float = -1.0) -> int:
    if time < 0.0:
        time = best_trial(id)
    if time <= 0.0 or not TRIAL_IDEAL.has(id):
        return 0
    for m in [3, 2, 1]:
        if time <= trial_medal_time(id, m):
            return m
    return 0

# Tijden en medailles worden per moeilijkheid bewaard (sleutel "stad@0/1/2"). Resultaten
# van vóór die tijd (sleutel zonder @) tellen als Makkelijk: op welke moeilijkheid ze
# gereden zijn, weten we niet.
func _dkey(id: String, d: int) -> String:
    return "%s@%d" % [id, d]

func best_time(id: String, d: int = -1, i: int = -1) -> float:
    if d < 0:
        d = difficulty()
    var t := float(_cfg.get_value(_sec("best", i), _dkey(id, d), 0.0))
    if d == 0:
        var old := float(_cfg.get_value(_sec("best", i), id, 0.0))
        if old > 0.0 and (t <= 0.0 or old < t):
            t = old
    return t

func best_medal(id: String, d: int = -1, i: int = -1) -> int:
    if d < 0:
        d = difficulty()
    var m := int(_cfg.get_value(_sec("medal", i), _dkey(id, d), 0))
    if d == 0:
        m = maxi(m, int(_cfg.get_value(_sec("medal", i), id, 0)))
    return clampi(m, 0, 3)

func best_medal_any(id: String, i: int = -1) -> int:
    var m := 0
    for d in range(DIFFICULTIES.size()):
        m = maxi(m, best_medal(id, d, i))
    return m

# Tijdrit: beste tijd per level (los van de moeilijkheid: er zijn geen tegenstanders). Gaat
# naar de online ranglijst. Geeft true terug als dit een nieuw record is.
func best_trial(id: String, i: int = -1) -> float:
    return float(_cfg.get_value(_sec("trial1", i), id, 0.0))

# splits: tussentijden (s) bij elk checkpoint van die rit, om later tegen te rijden.
func record_trial(id: String, time: float, splits: Array = []) -> bool:
    var old: float = best_trial(id)
    var record: bool = old <= 0.0 or time < old
    if record:
        _cfg.set_value(_sec("trial1"), id, time)
        _cfg.set_value(_sec("trialsplit1"), id, splits)
    _save()
    return record

# Spookrit van je record (Ghost.encode), per profiel-id en level: alleen op dit apparaat
# (niet in de profielsync, die zou te groot worden), en naar de server bij je online tijd.
# Geldt alleen zolang ms gelijk is aan je record.
const GHOST_SEC := "ghost1"

func set_trial_ghost(id: String, ms: int, text: String) -> void:
    var p := String(_cfg.get_value(_sec("profile"), "pid", ""))
    if p == "" or text == "":
        return
    _cfg.set_value(GHOST_SEC, p + "/" + id, [ms, text])
    _cfg.save(save_path)

# [ms, tekst] van profiel i, of [] als er geen spookrit bij het huidige record hoort.
func trial_ghost(id: String, i: int = -1) -> Array:
    var p := String(_cfg.get_value(_sec("profile", i), "pid", ""))
    var g = _cfg.get_value(GHOST_SEC, p + "/" + id, [])
    if p == "" or typeof(g) != TYPE_ARRAY or (g as Array).size() != 2:
        return []
    if int(g[0]) != roundi(best_trial(id, i) * 1000.0):
        return []
    return g

func _forget_ghosts(i: int) -> void:
    var p := String(_cfg.get_value(_sec("profile", i), "pid", ""))
    if p == "" or not _cfg.has_section(GHOST_SEC):
        return
    for k in _cfg.get_section_keys(GHOST_SEC):
        if String(k).begins_with(p + "/"):
            _cfg.erase_section_key(GHOST_SEC, k)

func trial_splits(id: String, i: int = -1) -> Array:
    var a = _cfg.get_value(_sec("trialsplit1", i), id, [])
    return a if typeof(a) == TYPE_ARRAY else []

# Hoe de beste racetijd (over alle niveaus) gereden is: "<niveau>|<auto-id>" (voor de ranglijst).
func best_race_info(id: String, i: int = -1) -> String:
    return String(_cfg.get_value(_sec("bestinfo", i), id, ""))

# Geeft true terug als dit een nieuw record is (op de huidige moeilijkheid).
func record_finish(id: String, time: float, medal: int) -> bool:
    var d: int = difficulty()
    var old: float = best_time(id, d)
    var record: bool = old <= 0.0 or time < old
    var overall := 0.0
    for dd in range(DIFFICULTIES.size()):
        var t: float = best_time(id, dd)
        if t > 0.0 and (overall <= 0.0 or t < overall):
            overall = t
    if overall <= 0.0 or time < overall:
        _cfg.set_value(_sec("bestinfo"), id, "%d|%s" % [d, selected_car()])
    if record:
        _cfg.set_value(_sec("best"), _dkey(id, d), time)
    if medal > best_medal(id, d):
        _cfg.set_value(_sec("medal"), _dkey(id, d), medal)
    _save()
    return record

var free_ride := false   # vrij rijden: geen tegenstanders, checkpoints, klok of geld
var time_trial := false  # tijdrit: alleen jij (John Hatchback, voor iedereen gelijk), wel checkpoints en klok
var board_index := -1    # menu: de ranglijst opent op dit level (na een tijdrit)
# Uitdaging uit een gedeelde link (?uitdaging=K7QX3MPA): de tijd, tussentijden en naam komen
# van de server (de link zelf bevat alleen de code, dus er valt niet mee te knoeien).
# {level (index), id, ms, name, num, splits (s)}; leeg als er (nog) geen is.
signal challenge_ready
var challenge := {}
var challenge_seen := false
var challenge_error := ""

func _read_challenge() -> void:
    var q := OS.get_environment("PARKSTAD_CHALLENGE")
    if q == "" and OS.has_feature("web"):
        var v = JavaScriptBridge.eval("location.search || ''", true)
        q = String(v) if v != null else ""
        if q.contains("uitdaging="):
            # uit de adresbalk halen: herladen of zelf weer delen opent hem niet opnieuw
            JavaScriptBridge.eval("try{history.replaceState(null,'',location.pathname+location.hash)}catch(e){}", true)
    var code := ""
    for part in q.trim_prefix("?").split("&", false):
        if part.begins_with("uitdaging="):
            for ch in part.substr(10).to_upper():
                if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
                    code += ch
    if code.length() < 6 or code.length() > 12:
        return
    var d: Dictionary = await account.get_share(code)
    challenge = parse_challenge(d)
    if challenge.is_empty():
        challenge_error = "Deze uitdaging bestaat niet (meer) of er is geen verbinding."
    challenge_ready.emit()

static func parse_challenge(d: Dictionary) -> Dictionary:
    if String(d.get("game", "")) != "parkstad-tijdrit":
        return {}
    var id := String(d.get("level", ""))
    var idx := -1
    for i in range(LEVELS.size()):
        if String(LEVELS[i]["id"]) == id and String(LEVELS[i]["script"]) != "":
            idx = i
    var ms := int(d.get("ms", 0))
    if idx < 0 or ms < 10000 or ms > 3600000:
        return {}
    var name := ""
    for ch in String(d.get("name", "")).strip_edges():
        if ch.unicode_at(0) >= 32:
            name += ch
    var splits: Array = []
    var raw = d.get("splits", [])
    if typeof(raw) == TYPE_ARRAY:
        for x in raw:
            splits.append(float(x) / 1000.0)
    var ghost := String(d.get("ghost", "")) if typeof(d.get("ghost", "")) == TYPE_STRING else ""
    return {"level": idx, "id": id, "ms": ms, "name": name.substr(0, 16), "num": clampi(int(d.get("num", 0)), 0, 99), "splits": splits, "ghost": ghost}

# ---------------------------------------------------------------- doelen bij vrij rijden
# Per stad 7 doelen (zie free_goals.gd). Gehaald = sleutel "<stad>_<doel>" = 1 in de sectie
# "goals" van het profiel; elke gevonden vlaai is "<stad>_vlaai<nr>" = 1. Alles samen: een
# gouden ster bij de stad en een speciale lakkleur (Catalog.SPECIAL_PAINTS).
const FREE_GOALS := [
    ["tour", "Rondleiding"],
    ["vlaai", "Verstopte vlaaien"],
    ["flits", "Flitserkoning"],
    ["sloop", "Sloopkogel"],
    ["top", "Topsnelheid"],
    ["donut", "Donutkoning"],
    ["sprint", "Sprint"],
]
const VLAAI_COUNT := 10
const SLOOP_GOAL := 15
# Finale (22-12): op de Buitenring staat bijna alles achter de vangrail, 15 palen omrijden kan
# daar niet. Daarom is het daar een ander doel (zelfde sleutel "sloop", dus de ster klopt).
const OVERTAKE_CITY := "finale"
const OVERTAKE_GOAL := 10

func goal_name(city: String, goal: String) -> String:
    if goal == "sloop" and city == OVERTAKE_CITY:
        return "Inhaalkoning"
    for g in FREE_GOALS:
        if String(g[0]) == goal:
            return String(g[1])
    return ""
const GOAL_MONEY := 250

func goal_done(city: String, goal: String, i: int = -1) -> bool:
    return int(_cfg.get_value(_sec("goals", i), city + "_" + goal, 0)) > 0

# Doel gehaald: true als het nieuw is (dan ook geld erbij).
func set_goal_done(city: String, goal: String) -> bool:
    if goal_done(city, goal):
        return false
    _cfg.set_value(_sec("goals"), city + "_" + goal, 1)
    add_money(GOAL_MONEY)     # slaat ook op
    check_pennings()
    return true

func vlaai_found(city: String, k: int) -> bool:
    return goal_done(city, "vlaai%d" % k)

func set_vlaai_found(city: String, k: int) -> void:
    _cfg.set_value(_sec("goals"), city + "_vlaai%d" % k, 1)
    _save()
    check_pennings()

func vlaai_count(city: String) -> int:
    var n := 0
    for k in range(VLAAI_COUNT):
        if vlaai_found(city, k):
            n += 1
    return n

func goals_count(city: String, i: int = -1) -> int:
    var n := 0
    for g in FREE_GOALS:
        if goal_done(city, String(g[0]), i):
            n += 1
    return n

func city_starred(city: String, i: int = -1) -> bool:
    return goals_count(city, i) == FREE_GOALS.size()

# Alle doelen in alle steden: ster achter je naam op de ranglijsten.
func all_starred(i: int = -1) -> bool:
    for lv in LEVELS:
        if String(lv["script"]) != "" and not city_starred(String(lv["id"]), i):
            return false
    return true

# Speciale lak: vrijgespeeld met alle doelen van die stad.
func special_paint_unlocked(city: String) -> bool:
    if city == Pennings.PAINT:
        return penning_overseer() or test_mode()
    return city_starred(city) or test_mode()

func start_level(i: int, free: bool = false, trial: bool = false) -> void:
    daily = {}            # start_daily zet hem hierna weer
    current_index = i
    free_ride = free
    time_trial = trial and not free
    stop_music()
    get_tree().paused = false
    get_tree().change_scene_to_file(RACE_SCENE)

# ---------------------------------------------------------------- dagelijkse uitdaging
# Elke dag een stad, een auto (zonder upgrades) en een draai eraan, voor iedereen gelijk (de
# server kiest: GET /daily). Rijden gaat als een tijdrit, met een eigen ranglijst per dag.
# daily = de uitdaging die nu gereden wordt ({date, city, car, twist}), anders {}.
const DAILY_TWISTS := {
    "": ["Zo snel mogelijk", "Gewoon zo snel mogelijk rond."],
    "palen": ["Palen kosten tijd", "Elke omgereden lantaarnpaal of handwijzer: +2 s."],
    "flits": ["Niet geflitst worden", "Word je geflitst of rijd je een flitser om, dan is je rit ongeldig. Rem op tijd af!"],
    "handrem": ["Zonder handrem", "De handrem doet het vandaag niet."],
    "rem": ["Zonder remmen", "Rem en handrem doen het niet: alleen gas loslaten."],
    "verkeer": ["Spitsuur", "Heel veel verkeer op de weg."],
    "rondes": ["Twee rondes", "Twee rondes in plaats van één."],
    "snel": ["Flitsen verplicht", "Bij elke flitser moet je minstens de snelheid halen die in beeld komt. Te langzaam, eromheen of omver: rit ongeldig."],
    "netjes": ["Netjes rijden", "Elke botsing of schampen (muur, vangrail, paal, auto): +3 s. Met verkeer op de weg."],
    "sloop": ["Sloopkogel", "Elke omgereden paal, handwijzer of flitser: -1 s. Maar elke klap remt je af..."],
    "regen": ["Regen", "Het regent: de weg is nat en je hebt wat minder grip."],
    "sneeuw": ["Sneeuw", "Het sneeuwt: de weg is glad."],
    "avond": ["Avond", "De zon gaat onder."],
    "nacht": ["Nacht", "Het is donker: alleen de lantaarnpalen en je koplampen geven licht."],
    "omgekeerd": ["Omgekeerd sturen", "Links is rechts en rechts is links."],
}
const DAILY_SEC := "daily1"
var daily := {}
var daily_test := {}      # testritten (verborgen testmodus): datum -> [ms, tussentijden, spookrit], alleen in het geheugen
var daily_info := {}      # laatste antwoord van GET /daily (met "yesterday" en "ends")
var board_daily := false  # menu: de ranglijst opent op de uitdaging van de dag

func level_index(id: String) -> int:
    for i in range(LEVELS.size()):
        if String(LEVELS[i]["id"]) == id and is_built(i):
            return i
    return -1

# Geldig antwoord van de server? Dan de uitdaging, anders {}.
func parse_daily(d) -> Dictionary:
    if typeof(d) != TYPE_DICTIONARY:
        return {}
    var date := String(d.get("date", ""))
    var twist := String(d.get("twist", ""))
    var car := String(d.get("car", ""))
    if date.length() != 10 or level_index(String(d.get("city", ""))) < 0 or not DAILY_TWISTS.has(twist) or String(Catalog.car(car)["id"]) != car:
        return {}
    return {"date": date, "city": String(d["city"]), "car": car, "twist": twist}

func start_daily(spec: Dictionary) -> void:
    start_level(level_index(String(spec["city"])), false, true)
    daily = spec

func _daily_key(date: String, i: int = -1) -> String:
    var p := String(_cfg.get_value(_sec("profile", i), "pid", ""))
    return "" if p == "" else p + "/" + date

# [ms, tussentijden (s), spookrit] van je beste rit op die dag, of [].
func daily_best(date: String, i: int = -1) -> Array:
    var k := _daily_key(date, i)
    var v = _cfg.get_value(DAILY_SEC, k, []) if k != "" else []
    return v if typeof(v) == TYPE_ARRAY and (v as Array).size() == 3 else []

func record_daily(date: String, time: float, splits: Array, ghost: String) -> bool:
    var k := _daily_key(date)
    if k == "":
        return false
    var ms: int = roundi(time * 1000.0)
    var old: Array = daily_best(date)
    if not old.is_empty() and int(old[0]) <= ms:
        return false
    _cfg.set_value(DAILY_SEC, k, [ms, splits, ghost])
    _penning_daily(daily_runs(slot).size(), daily_streak_all(date), 0)
    # oude dagen opruimen (alleen de spookrit; de dag zelf telt mee voor je reeks)
    for key in _cfg.get_section_keys(DAILY_SEC):
        var v = _cfg.get_value(DAILY_SEC, key)
        if String(key).get_slice("/", 1) < _days_ago(date, 3) and typeof(v) == TYPE_ARRAY and (v as Array).size() == 3 and String(v[2]) != "":
            _cfg.set_value(DAILY_SEC, key, [v[0], v[1], ""])
    _save()
    return true

# Antwoord van GET /daily: reed je vandaag op een ander apparaat (zelfde account) sneller of
# hier nog niet, dan komt die tijd hier ook te staan (zonder spookrit), zodat het startscherm
# niet "Nog niet gereden" zegt en je reeks klopt.
func adopt_daily(info: Dictionary) -> void:
    var me = info.get("me")
    if typeof(me) == TYPE_DICTIONARY:
        _penning_daily(int(me.get("days", 0)), int(me.get("best_streak", 0)), int(me.get("wins", 0)), int(me.get("champ", 0)))
    if typeof(me) != TYPE_DICTIONARY or int(me.get("ms", 0)) <= 0:
        return
    var date := String(info.get("date", ""))
    var k := _daily_key(date)
    if date == "" or k == "":
        return
    var ms: int = int(me["ms"])
    var old: Array = daily_best(date)
    if not old.is_empty() and int(old[0]) <= ms:
        return
    var splits: Array = []
    var sp = me.get("splits", [])
    if typeof(sp) == TYPE_ARRAY:
        for t in sp:
            splits.append(float(t) / 1000.0)
    _cfg.set_value(DAILY_SEC, k, [ms, splits, ""])
    _save()

# Datum n dagen voor date ("2026-12-08").
static func _days_ago(date: String, n: int) -> String:
    var u: int = Time.get_unix_time_from_datetime_string(date + "T12:00:00") - n * 86400
    return Time.get_date_string_from_unix_time(u)

# Hoeveel dagen op rij (tot en met vandaag, of tot gisteren als je vandaag nog niet reed).
func daily_streak(today: String, i: int = -1) -> int:
    var d := today if not daily_best(today, i).is_empty() else _days_ago(today, 1)
    var n := 0
    while not daily_best(d, i).is_empty() and n < 3650:
        n += 1
        d = _days_ago(d, 1)
    return n

# Reeks volgens dit apparaat en volgens de server (ritten op andere apparaten): de hoogste.
func daily_streak_all(today: String) -> int:
    var n: int = daily_streak(today)
    var me = daily_info.get("me")
    if typeof(me) == TYPE_DICTIONARY and String(daily_info.get("date", "")) == today:
        var s: int = int(me.get("streak", 0))
        if not bool(me.get("today", false)) and not daily_best(today).is_empty():
            s += 1          # vandaag net gereden, de server weet het nog niet
        n = maxi(n, s)
    return n

# ---------------------------------------------------------------- mijnpenningen (pennings.gd)
const Pennings = preload("res://scripts/pennings.gd")
var _pill: CanvasLayer = null

func _count(id: String) -> int:
    return int(_cfg.get_value(_sec("count"), id, 0))

# Een gereden race, tijdrit, ontsnapping ... erbij. Meer tegelijk mag: ["race", "win"].
func count_up(ids: Array) -> void:
    for id in ids:
        _cfg.set_value(_sec("count"), id, _count(id) + 1)
    _save()
    check_pennings()

# Tellers die niet optellen maar een stand zijn (geheime penning, dagen, reeks, dagzeges).
func _count_max(id: String, n: int) -> bool:
    if n <= _count(id):
        return false
    _cfg.set_value(_sec("count"), id, n)
    return true

func secret_penning(id: String) -> void:
    if _count_max(id, 1):
        _save()
        check_pennings()

func _penning_daily(days: int, streak: int, wins: int, champ: int = 0) -> void:
    var a := _count_max("dagen", days)
    var b := _count_max("reeks", streak)
    var c := _count_max("dagzege", wins)
    var e := _count_max("maand", champ)
    if a or b or c or e:
        _save()
        check_pennings()

func penning_value(id: String) -> int:
    var n := 0
    match id:
        "vlaai":
            for lv in LEVELS:
                n += vlaai_count(String(lv["id"]))
        "ster":
            for lv in LEVELS:
                n += int(city_starred(String(lv["id"])))
        "goudrit":
            for lv in LEVELS:
                n += int(trial_medal(String(lv["id"])) >= 3)
        "goudrace":
            for lv in LEVELS:
                for d in range(DIFFICULTIES.size()):
                    n += int(best_medal(String(lv["id"]), d) >= 3)
        "garage":
            n = 1
            for c in Catalog.CARS:
                if not owns(String(c["id"])):
                    n = 0
        "dagen":
            n = maxi(_count(id), daily_runs(slot).size())
        _:
            n = _count(id)
    return n

# Hoogste rang die is uitgereikt (0 = nog geen). Een geheime penning heeft alleen rang 1.
func penning_rank(id: String) -> int:
    return clampi(int(_cfg.get_value(_sec("penning"), id, 0)), 0, Pennings.RANKS.size() - 1)

func penning_total() -> int:
    var n := 0
    for d in Pennings.LIST:
        n += penning_rank(String(d[0]))
    for s in Pennings.SECRETS:
        n += mini(penning_rank(String(s[0])), 1)
    return n

func penning_overseer() -> bool:
    for d in Pennings.LIST:
        if penning_rank(String(d[0])) >= 4:
            return true
    return false

# Nieuwe rangen uitreiken: opslaan, geld erbij en de pil bovenin beeld.
func check_pennings() -> bool:
    var fresh: Array = []     # [rang, geheim, kop, tekst, geld, aantal]
    var paid := 0
    var first := not penning_overseer()
    for d in Pennings.LIST:
        var id := String(d[0])
        var had: int = penning_rank(id)
        var rank: int = Pennings.rank_for(d[3], penning_value(id))
        if rank <= had:
            continue
        var money := 0
        for r in range(had + 1, rank + 1):
            money += int(Pennings.REWARD[r])
        _cfg.set_value(_sec("penning"), id, rank)
        paid += money
        fresh.append([rank, false, "MIJNPENNING  ·  %s" % String(Pennings.RANKS[rank]).to_upper(),
            "%s: %d" % [String(d[1]), int(d[3][rank - 1])], money, rank - had])
    for s in Pennings.SECRETS:
        var id := String(s[0])
        # testmodus: auto's zijn dan gratis, dus dan geen Verzamelaar
        if penning_rank(id) > 0 or penning_value(id) <= 0 or (id == "garage" and test_mode()):
            continue
        _cfg.set_value(_sec("penning"), id, 1)
        paid += Pennings.SECRET_REWARD
        fresh.append([1, true, "GEHEIME MIJNPENNING  ·  %s" % String(s[1]).to_upper(), String(s[2]), Pennings.SECRET_REWARD, 1])
    if fresh.is_empty():
        return false
    add_money(paid)           # slaat ook op
    if _pill == null:
        _pill = load("res://scripts/penning_pill.gd").new()
        add_child(_pill)
    _pill.add(fresh)
    if first and penning_overseer():
        _pill.queue.append([4, false, "NIEUWE LAK VRIJGESPEELD", "Steenkoolzwart, in de garage", 0, 0])
    return true

const MONTHS := ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december"]
# "2027-01" of "2027-01-15" -> "januari"
static func month_name(date: String) -> String:
    return MONTHS[clampi(int(date.substr(5, 2)) - 1, 0, 11)]

# Je plek deze maand: "2e in januari met 14 punten, 3 achter Joost", of "" als er niets is.
func month_line() -> String:
    var me = daily_info.get("me")
    if typeof(me) != TYPE_DICTIONARY or typeof(me.get("month")) != TYPE_DICTIONARY:
        return ""
    var m: Dictionary = me["month"]
    var p: int = int(m.get("points", 0))
    var t := "%de in %s met %d %s" % [int(m.get("rank", 0)), month_name(String(daily_info.get("date", ""))), p, "punt" if p == 1 else "punten"]
    if int(m.get("rank", 0)) > 1:
        var who := String(m.get("behind_name", ""))
        if who == "":
            who = "nummer %d" % (int(m["rank"]) - 1)
        t += (", gelijk met " if int(m.get("behind", 0)) == 0 else ", %d achter " % int(m.get("behind", 0))) + who
    return t

# Langste reeks ooit (volgens de server, of de huidige als die langer is).
func daily_best_streak(today: String) -> int:
    var me = daily_info.get("me")
    var b: int = int(me.get("best_streak", 0)) if typeof(me) == TYPE_DICTIONARY else 0
    return maxi(b, daily_streak_all(today))

# Dagtijden van profiel i die nog naar de server moeten: [[datum, ms, tussentijden, spookrit], ...]
func daily_runs(i: int) -> Array:
    var p := String(_cfg.get_value(_sec("profile", i), "pid", ""))
    var out: Array = []
    if p == "" or not _cfg.has_section(DAILY_SEC):
        return out
    for key in _cfg.get_section_keys(DAILY_SEC):
        if String(key).begins_with(p + "/"):
            var v = _cfg.get_value(DAILY_SEC, key)
            if typeof(v) == TYPE_ARRAY and (v as Array).size() == 3:
                out.append([String(key).get_slice("/", 1), int(v[0]), v[1], String(v[2])])
    return out

func _forget_daily(i: int) -> void:
    var p := String(_cfg.get_value(_sec("profile", i), "pid", ""))
    if p == "" or not _cfg.has_section(DAILY_SEC):
        return
    for k in _cfg.get_section_keys(DAILY_SEC):
        if String(k).begins_with(p + "/"):
            _cfg.erase_section_key(DAILY_SEC, k)

func next_playable(i: int) -> int:
    var n: int = i + 1
    if n < LEVELS.size() and is_built(n) and is_unlocked(n):
        return n
    return -1

var menu_tab := "race"   # laatst gekozen tab in het menu

func go_menu() -> void:
    get_tree().paused = false
    mp = {}
    get_tree().change_scene_to_file(MENU_SCENE)


func garage() -> void:
    web_ride({})
    get_tree().paused = false
    get_tree().change_scene_to_file(GARAGE_SCENE)

# ---------------------------------------------------------------- profiel: geld en auto's
# Alles van de speler staat in de sectie "p<nr>_profile" van het actieve profiel.
func money() -> int:
    return int(_cfg.get_value(_sec("profile"), "money", 0))

func add_money(amount: int) -> void:
    _cfg.set_value(_sec("profile"), "money", maxi(0, money() + amount))
    _save()

func owned_cars() -> Array:
    return _cfg.get_value(_sec("profile"), "owned", ["john"])

func owns(car_id: String) -> bool:
    return owned_cars().has(car_id)

func selected_car() -> String:
    var c: String = String(_cfg.get_value(_sec("profile"), "selected", "john"))
    return c if owns(c) else "john"

func select_car(car_id: String) -> void:
    if owns(car_id):
        _cfg.set_value(_sec("profile"), "selected", car_id)
        _save()

# Prijs in de garage: in testmodus is alles gratis, zodat je elke auto en upgrade kunt
# uitproberen (tegenstanders, beloningen); je geld blijft dan gewoon staan.
func shop_price(price: int) -> int:
    return 0 if test_mode() else price

# Testmodus: alle upgrades van een auto weer op nul.
func reset_upgrades(car_id: String) -> void:
    for u in Catalog.UPGRADES:
        var k: String = "%s_%s" % [car_id, u["id"]]
        if _cfg.has_section_key(_sec("upgrades"), k):
            _cfg.erase_section_key(_sec("upgrades"), k)
    _save()

# Koopt een auto als er genoeg geld is; geeft true terug als het gelukt is.
func buy_car(car_id: String) -> bool:
    var price: int = shop_price(int(Catalog.car(car_id)["price"]))
    if owns(car_id) or money() < price:
        return false
    var list: Array = owned_cars().duplicate()
    list.append(car_id)
    _cfg.set_value(_sec("profile"), "owned", list)
    _cfg.set_value(_sec("profile"), "money", money() - price)
    _cfg.set_value(_sec("profile"), "selected", car_id)
    _save()
    return true

func upgrade_level(car_id: String, kind: String) -> int:
    return int(_cfg.get_value(_sec("upgrades"), "%s_%s" % [car_id, kind], 0))

func buy_upgrade(car_id: String, kind: String) -> bool:
    var lvl: int = upgrade_level(car_id, kind)
    if not owns(car_id) or lvl >= Catalog.UPGRADE_LEVELS:
        return false
    var price: int = shop_price(Catalog.upgrade_price(car_id, lvl))
    if money() < price:
        return false
    _cfg.set_value(_sec("upgrades"), "%s_%s" % [car_id, kind], lvl + 1)
    _cfg.set_value(_sec("profile"), "money", money() - price)
    _save()
    return true

func car_paint(car_id: String) -> Color:
    var c: Color = _cfg.get_value(_sec("paint"), car_id, Catalog.car(car_id)["color"])
    # de bijna-zwarte lak leek te veel op het asfalt en is uit de garage gehaald
    if c.is_equal_approx(Color("2b2b2e")):
        return Catalog.car(car_id)["color"]
    return c

# Samen racen met gelijke auto's: je eigen lakkleur voor de John Hatchback (gekozen in de
# kamer). Nog niets gekozen: de kleur van je auto uit de garage.
func mp_paint() -> Color:
    return _cfg.get_value(_sec("profile"), "mp_paint", car_paint(selected_car()))

func set_mp_paint(c: Color) -> void:
    _cfg.set_value(_sec("profile"), "mp_paint", c)
    _cfg.save(save_path)
    _sync_soon()

func set_car_paint(car_id: String, c: Color) -> void:
    _cfg.set_value(_sec("paint"), car_id, c)
    _save()

# Rijwaarden van een auto inclusief upgrades.
func car_stats(car_id: String) -> Dictionary:
    var c: Dictionary = Catalog.car(car_id)
    var out := {"speed": float(c["speed"]), "accel": float(c["accel"]), "grip": float(c["grip"]), "brake": float(c["brake"])}
    for u in Catalog.UPGRADES:
        var lvl: int = upgrade_level(car_id, String(u["id"]))
        out[u["stat"]] = float(out[u["stat"]]) * (1.0 + float(u["step"]) * float(lvl))
    return out

static func format_money(n: int) -> String:
    var s := str(absi(n))
    var out := ""
    while s.length() > 3:
        out = "." + s.substr(s.length() - 3) + out
        s = s.substr(0, s.length() - 3)
    return ("-" if n < 0 else "") + "€ " + s + out

static func format_time(t: float) -> String:
    return "%02d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]
