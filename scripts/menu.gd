extends Control
# Hoofdmenu: één plaatsnaambord per gemeente, de Parkstad Finale als laatste. Een tik op
# een bord vraagt: racen of vrij rijden. Groot genoeg om op een telefoon te tikken.
# Verborgen testmodus: vijf keer snel op T drukken of op de titel PARKSTAD RACER tikken
# zet alle levels vrij (of weer dicht).

const Fit = preload("res://scripts/screen_fit.gd")
const MenuScroll = preload("res://scripts/menu_scroll.gd")
const Sfx = preload("res://scripts/sfx.gd")
const TITLE_RECT := Rect2(50, 14, 420, 70)   # titel in de kop (ontwerpcoördinaten)
const Header = preload("res://scripts/menu_header.gd")
const PadNav = preload("res://scripts/pad_nav.gd")
const PenningPage = preload("res://scripts/penning_page.gd")
const PadKeys = preload("res://scripts/pad_keys.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")

const LIST_X := 60.0
const LIST_W := 1160.0
const ROW_H := 44.0
const SIGN_W := 270.0
const SIGN_H := 126.0
const SIGN_GAP := 62.0     # tussen de twee rijen borden: ruimte voor tijd en niveaus eronder
const DAILY_H := 76.0      # balk met de uitdaging van de dag
# Alles op de pagina Racen past zo op een liggende iPhone (17) zonder te scrollen.
const SIGN_BLUE := Color("1d4f9c")

var t_presses: Array[float] = []
var toast: Label
var tabs: Array = []
var race_page: Control
var help_page: Control
var settings_page: Control
var profile_page: Control
var board_page: Control
var together_page: Control
var penning_page: Control
var together_status: Label
var together_players: Label
var together_code: LineEdit
var together_leave: Button
var lobby_box: Control          # instellingen van de kamer (host kiest, de rest ziet ze)
var lobby_level: OptionButton
var lobby_rule: OptionButton
var lobby_ai: OptionButton
var lobby_start: Button
var lobby_count: Label
var lobby_bump: OptionButton
var lobby_paint: Control          # lakkleur kiezen bij gelijke auto's
var lobby_paint_sw: Array = []    # [knop, kleur]
var lobby_info: Label
var first_level: Button
var help_box: VBoxContainer
var scroll: Node

func _ready() -> void:
    Fit.center(self)
    MenuScroll.attach(self)
    Game.web_stage("menu")
    Game.web_ride({})
    # shaders voor de eerste race alvast voorbereiden, zodra het menu een keer getekend is
    get_tree().create_timer(0.6).timeout.connect(Game.warm_shaders)
    if OS.has_feature("web"):
        _push = PushNotify.new()
        add_child(_push)
        # één keer per keer dat het spel opent: abonnement opnieuw naar de server (profiel, sleutels)
        if not Game.has_meta("push_synced"):
            Game.set_meta("push_synced", true)
            _push.resync()
    scroll = get_node_or_null("MenuScroll")
    tabs = Header.build(self, Game.menu_tab, _on_tab)
    race_page = _race_page()
    add_child(race_page)
    help_page = _help_page()
    add_child(help_page)
    settings_page = _settings_page()
    add_child(settings_page)
    profile_page = _profile_page()
    add_child(profile_page)
    board_page = _board_page()
    add_child(board_page)
    together_page = _together_page()
    add_child(together_page)
    penning_page = PenningPage.build(Vector2(LIST_X, Header.CONTENT_Y), LIST_W)
    add_child(penning_page)
    _check_pennings.call_deferred()
    Game.play_menu_music()
    toast = _label("", 18, Color("f3df68"))
    toast.position = Vector2(LIST_X, 670)
    add_child(toast)
    _show(Game.menu_tab if Game.menu_tab != "garage" else "race")
    # controller: kiezen, LB/RB = ander tabblad, B = terug naar Racen
    var pad := PadNav.attach(self, _pad_scope)
    pad.scroll = scroll
    pad.on_tab = func(step: int):
        if mode_layer == null:
            _on_tab(Header.next_tab(Game.menu_tab, step))
    pad.on_edit = func(f: LineEdit):
        if f == together_code:
            _pad_code()
    pad.on_back = func() -> bool:
        if mode_layer != null or Game.menu_tab == "race":
            return false
        _show("race")
        return true
    # beeld weggevallen en herladen: meteen verder met dezelfde rit
    if Game.resume_ride():
        return
    if not Game.challenge_seen:
        if not Game.challenge.is_empty() or Game.challenge_error != "":
            _on_challenge.call_deferred()
        else:
            Game.challenge_ready.connect(_on_challenge)

func _on_challenge() -> void:
    if Game.challenge_seen or not is_inside_tree():
        return
    Game.challenge_seen = true
    if not Game.challenge.is_empty():
        _show_challenge()
    elif Game.challenge_error != "":
        toast.text = Game.challenge_error

# ---------------------------------------------------------------- uitdaging
# Geopend via een gedeelde link ("Versla mijn tijd!"): meteen die tijdrit rijden.
const Share = preload("res://scripts/share.gd")
var _share: Node = null
const PushNotify = preload("res://scripts/push_notify.gd")
var _push: Node = null

func _show_challenge() -> void:
    _close_mode()
    var ch: Dictionary = Game.challenge
    var info: Dictionary = Game.LEVELS[int(ch["level"])]
    mode_layer = Control.new()
    mode_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(mode_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.05, 0.08, 0.88)
    dim.position = Vector2(-3000, -3000)
    dim.size = Vector2(7280, 6720)
    mode_layer.add_child(dim)
    var box := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("16203a")
    sb.set_corner_radius_all(16)
    sb.set_border_width_all(4)
    sb.border_color = Color("f3df68")
    sb.content_margin_left = 50
    sb.content_margin_right = 50
    sb.content_margin_top = 30
    sb.content_margin_bottom = 30
    box.add_theme_stylebox_override("panel", sb)
    box.position = Vector2(240, 120)
    box.custom_minimum_size = Vector2(700, 0)
    mode_layer.add_child(box)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 12)
    box.add_child(v)
    var who := String(ch["name"]) if String(ch["name"]) != "" else "Iemand"
    if int(ch["num"]) > 0:
        who += " (#%d)" % int(ch["num"])
    for ln in [["UITDAGING", 20, Color("8d96a0")], ["%s daagt je uit!" % who, 40, Color("f3df68")],
            ["Tijdrit %s" % info["name"], 28, Color.WHITE], [Game.format_time(float(ch["ms"]) / 1000.0), 64, Color.WHITE],
            ["Eén ronde tegen de klok, iedereen in dezelfde auto. Ben jij sneller?", 18, Color("cfd3d6")]]:
        var l := _label(String(ln[0]), int(ln[1]), ln[2])
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        l.custom_minimum_size = Vector2(600, 0)
        v.add_child(l)
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 20)
    v.add_child(row)
    var go := Button.new()
    go.text = "Rijden!"
    go.add_theme_font_size_override("font_size", 26)
    go.custom_minimum_size = Vector2(240, 60)
    for st in ["normal", "hover", "pressed", "focus"]:
        var gs := StyleBoxFlat.new()
        gs.bg_color = Color("1d4f9c").lightened(0.1) if st == "hover" else (Color("1d4f9c").darkened(0.15) if st == "pressed" else Color("1d4f9c"))
        gs.set_corner_radius_all(12)
        gs.set_border_width_all(3)
        gs.border_color = Color("f3df68") if st in ["focus", "hover"] else Color(1, 1, 1, 0.6)
        go.add_theme_stylebox_override(st, gs)
    go.pressed.connect(func(): Game.start_level(int(ch["level"]), false, true))
    row.add_child(go)
    var later := Button.new()
    later.text = "Later"
    later.add_theme_font_size_override("font_size", 22)
    later.custom_minimum_size = Vector2(160, 60)
    later.pressed.connect(_close_mode)
    row.add_child(later)
    go.call_deferred("grab_focus")

# Iets invullen met de controller: schermtoetsenbord (done krijgt de tekst; B = annuleren).
func _pad_ask(title: String, kind: String, length: int, start: String, done: Callable, auto := false) -> void:
    _close_mode()
    var keys := PadKeys.new()
    mode_layer = keys
    add_child(keys)
    keys.setup(title, kind, length, start, auto)
    keys.finished.connect(func(t: String):
        _close_mode()
        done.call(t))

func _pad_code() -> void:
    _pad_ask("Code van de kamer (4 letters)", "letters", 4, "", func(t: String):
        together_code.text = t
        if t.length() == 4:
            _join_code(t)
        else:
            toast.text = "Een kamercode heeft 4 letters.", true)

# Waarin de controller kiest: het open venster, anders de pagina van het tabblad. Niets terwijl
# je een nieuwe knop instelt (dan is elke knop het antwoord).
func _pad_scope() -> Control:
    if not _rebind.is_empty():
        return null
    if mode_layer != null:
        return mode_layer
    return {"race": race_page, "settings": settings_page, "profile": profile_page, "together": together_page, "board": board_page, "help": help_page, "penning": penning_page}.get(Game.menu_tab, race_page)

# Mijnpenningen: wat er intussen verdiend is uitreiken, en knop en pagina bijwerken.
func _check_pennings() -> void:
    if Game.check_pennings():
        Header.refresh_cash(self)
    _rebuild_pennings()

func _rebuild_pennings() -> void:
    Header.refresh_pennings(self)
    if penning_page == null:
        return
    var idx := penning_page.get_index()
    penning_page.queue_free()
    penning_page = PenningPage.build(Vector2(LIST_X, Header.CONTENT_Y), LIST_W)
    penning_page.visible = Game.menu_tab == "penning"
    add_child(penning_page)
    move_child(penning_page, idx)

func _on_tab(id: String) -> void:
    if id == "garage":
        Game.garage()
    else:
        _show(id)

func _show(id: String) -> void:
    Game.menu_tab = id
    Header.set_active(tabs, id)
    race_page.visible = id == "race"
    help_page.visible = id == "help"
    settings_page.visible = id == "settings"
    profile_page.visible = id == "profile"
    together_page.visible = id == "together"
    board_page.visible = id == "board"
    penning_page.visible = id == "penning"
    if id == "penning":
        _rebuild_pennings()
    if id == "board":
        _load_board()
    if id == "together":
        _refresh_together()
    if id == "race" and first_level != null:
        first_level.call_deferred("grab_focus")
    if scroll != null:
        scroll.set_content_height(720.0)
        if id == "help":
            _fit_help.call_deferred()
        else:
            _fit_page.call_deferred(id)

# Ook de andere pagina's kunnen langer zijn dan het scherm (Instellingen): dan scrollen ze,
# ook met het muiswiel of de trackpad in de browser op de computer.
func _fit_page(id: String) -> void:
    await get_tree().process_frame
    if Game.menu_tab != id:
        return
    var page: Control = {"race": race_page, "settings": settings_page, "profile": profile_page, "together": together_page, "board": board_page, "penning": penning_page}.get(id, null)
    if page == null:
        return
    var bottom := 0.0
    for c in page.find_children("*", "Control", true, false):
        var ctl := c as Control
        if ctl.is_visible_in_tree():
            bottom = maxf(bottom, ctl.get_global_rect().end.y - page.get_global_rect().position.y + 14.0)
    scroll.set_content_height(bottom)

# De uitleg kan langer zijn dan het scherm: dan scrollt hij (zodra de tekst is opgemaakt).
func _fit_help() -> void:
    await get_tree().process_frame
    if Game.menu_tab == "help":
        scroll.set_content_height(help_box.position.y + help_box.get_combined_minimum_size().y + 30.0)

func _race_page() -> Control:
    var page := Control.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    page.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var gap: float = (LIST_W - 4.0 * SIGN_W) / 3.0
    for i in range(Game.LEVELS.size()):
        var x: float = LIST_X + float(i % 4) * (SIGN_W + gap)
        var y: float = Header.CONTENT_Y + float(i / 4) * (SIGN_H + SIGN_GAP)
        var btn := _city_sign(i, Vector2(x, y))
        page.add_child(btn)
        page.add_child(_sign_status(i, Vector2(x, y + SIGN_H + 8.0)))
        if first_level == null and not btn.disabled:
            first_level = btn
    var below: float = Header.CONTENT_Y + 2.0 * (SIGN_H + SIGN_GAP)
    page.add_child(_daily_banner(Vector2(LIST_X, below + 2.0)))
    var hint := _label("Tik op een stad om te racen, een tijdrit te rijden of vrij te rijden. De finale speel je vrij met 4 overwinningen of 4 gouden tijdritten.", 16, Color("8d96a0"))
    hint.position = Vector2(LIST_X + 4, below + DAILY_H + 6.0)
    page.add_child(hint)
    if Game.test_mode():
        var tag := _label("TESTMODUS", 16, Color("ef5a4f"))
        tag.position = Vector2(LIST_X + LIST_W - 100, hint.position.y)
        page.add_child(tag)
    return page

# ---------------------------------------------------------------- uitdaging van de dag
# Brede balk onder de borden: stad, auto en draai van vandaag, je tijd en hoe lang nog.
# Een tik opent de uitleg met Rijden en Ranglijst.
var daily_btn: Button
var _daily_main: Label
var _daily_right: Label
var _daily_cap: Label
var _test_taps := 0
var _test_tap_at := 0
var _daily_spec := {}
var _daily_end := 0               # Time.get_ticks_msec() waarop de dag om is
var _daily_rank := ""             # "#3 van 12" (vandaag)
var _daily_tick := 0.0
var _streak_badge: Array = []     # [vak, getal, onderschrift]

# Vak met je reeks: oranje als je vandaag al reed, oranje rand als je reeks vandaag nog moet
# (anders is hij morgen weg), grijs zonder reeks.
func _streak_look(n: int, today: bool) -> void:
    if _streak_badge.is_empty():
        return
    var sb := StyleBoxFlat.new()
    sb.set_corner_radius_all(10)
    var orange := Color("e8772e")
    if n <= 0:
        sb.bg_color = Color("3c4450")
    elif today:
        sb.bg_color = orange
    else:
        sb.bg_color = Color("2c240e")
        sb.set_border_width_all(3)
        sb.border_color = orange
    (_streak_badge[0] as Panel).add_theme_stylebox_override("panel", sb)
    (_streak_badge[1] as Label).text = str(n)
    (_streak_badge[2] as Label).text = ("DAG OP RIJ" if n == 1 else "DAGEN OP RIJ")
    (_streak_badge[2] as Label).add_theme_color_override("font_color", Color.WHITE if n <= 0 or today else orange)
    (_streak_badge[1] as Label).add_theme_color_override("font_color", Color("9aa3ad") if n <= 0 else (Color.WHITE if today else orange))

func _daily_banner(at: Vector2) -> Button:
    var b := Button.new()
    b.position = at
    b.size = Vector2(LIST_W, DAILY_H)
    for st in ["normal", "hover", "pressed", "focus"]:
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color("3a2f12") if st == "hover" else (Color("241d0b") if st == "pressed" else Color("2c240e"))
        sb.set_corner_radius_all(12)
        sb.set_border_width_all(3)
        sb.border_color = Color("f3df68") if st in ["focus", "hover"] else Color("b9a64a")
        b.add_theme_stylebox_override(st, sb)
    # reeks: groot vak links in de balk (dagen op rij)
    var badge := Panel.new()
    badge.position = Vector2(8, 7)
    badge.size = Vector2(104, DAILY_H - 14.0)
    badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_child(badge)
    var num := _label("-", 32, Color.WHITE)
    num.position = Vector2(0, -2)
    num.size = Vector2(104, 40)
    num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    num.mouse_filter = Control.MOUSE_FILTER_IGNORE
    badge.add_child(num)
    var sub := _label("OP RIJ", 12, Color.WHITE)
    sub.position = Vector2(0, 38)
    sub.size = Vector2(104, 18)
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
    badge.add_child(sub)
    _streak_badge = [badge, num, sub]
    _streak_look(0, false)
    var cap := _label("UITDAGING VAN DE DAG", 15, Color("f3df68"))
    cap.position = Vector2(126, 7)
    var main := _label("Ophalen...", 26, Color.WHITE)
    main.position = Vector2(126, 27)
    main.size = Vector2(LIST_W - 530, 40)
    main.clip_text = true
    var right := _label("", 17, Color("cfd3d6"))
    right.position = Vector2(LIST_W - 400, 6)
    right.size = Vector2(380, DAILY_H - 12.0)
    right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    for l in [cap, main, right]:
        l.mouse_filter = Control.MOUSE_FILTER_IGNORE
        b.add_child(l)
    daily_btn = b
    _daily_cap = cap
    _daily_main = main
    _daily_right = right
    b.pressed.connect(func():
        Sfx.play(self, "click", -8.0)
        _open_daily())
    _load_daily.call_deferred()
    return b

func _load_daily() -> void:
    var d: Dictionary = await Game.account.daily()
    if not is_instance_valid(daily_btn):
        return
    var spec: Dictionary = Game.parse_daily(d)
    if spec.is_empty():
        _daily_main.text = "Geen verbinding" if Game.account.enabled else "Alleen online"
        _daily_right.text = "Tik om het opnieuw te proberen"
        return
    Game.daily_info = d
    Game.adopt_daily(d)
    _check_pennings()
    Header.refresh_cash(self)
    _daily_spec = spec
    _daily_end = Time.get_ticks_msec() + int(d.get("ends", 0))
    _daily_main.text = _daily_title(spec)
    # lange combinatie (stad, auto en regel): kleiner, zodat hij past
    var font: Font = _daily_main.get_theme_font("font")
    var fs := 26
    while fs > 18 and font.get_string_size(_daily_main.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > _daily_main.size.x:
        fs -= 1
    _daily_main.add_theme_font_size_override("font_size", fs)
    _daily_rank = ""
    _daily_update()
    var b: Dictionary = await Game.account.board(String(spec["date"]), "all", false, Game.account.DAILY_BOARD)
    if is_instance_valid(daily_btn) and typeof(b.get("me")) == TYPE_DICTIONARY:
        _daily_rank = "#%d van %d" % [int(b["me"]["rank"]), int(b.get("total", 0))]
        _daily_update()

func _daily_title(spec: Dictionary) -> String:
    var city := String(Game.LEVELS[Game.level_index(String(spec["city"]))]["name"])
    return "%s  ·  %s  ·  %s" % [city, Game.Catalog.car(String(spec["car"]))["name"], Game.DAILY_TWISTS[String(spec["twist"])][0]]

func _daily_left() -> String:
    var sec: int = maxi(0, (_daily_end - Time.get_ticks_msec()) / 1000)
    return "nog %d u %d min" % [sec / 3600, (sec / 60) % 60] if sec >= 3600 else "nog %d min" % maxi(1, sec / 60)

func _daily_update() -> void:
    if _daily_spec.is_empty() or not is_instance_valid(_daily_right):
        return
    var best: Array = Game.daily_best(String(_daily_spec["date"]))
    var top := ("Jouw tijd %s" % Game.format_time(float(best[0]) / 1000.0)) if not best.is_empty() else "Nog niet gereden"
    if _daily_rank != "":
        top += "  ·  " + _daily_rank
    var month := Game.month_line()
    _daily_cap.text = "UITDAGING VAN DE DAG" + ("" if month == "" else "   ·   Je staat " + month)
    var streak: int = Game.daily_streak_all(String(_daily_spec["date"]))
    var bottom := _daily_left()
    if streak > 0 and best.is_empty():
        bottom = "Rijd vandaag voor dag %d!  ·  %s" % [streak + 1, bottom]
    _daily_right.text = top + "\n" + bottom
    _streak_look(streak, not best.is_empty())

func _daily_process(delta: float) -> void:
    if _daily_spec.is_empty():
        return
    _daily_tick -= delta
    if _daily_tick > 0.0:
        return
    _daily_tick = 20.0
    if Time.get_ticks_msec() >= _daily_end:
        _daily_spec = {}
        _daily_main.text = "Nieuwe uitdaging ophalen..."
        _daily_right.text = ""
        _load_daily()
        return
    _daily_update()

# Uitleg van vandaag, met Rijden en Ranglijst.
func _open_daily() -> void:
    if _daily_spec.is_empty():
        _daily_main.text = "Ophalen..."
        _daily_right.text = ""
        await _load_daily()
        if _daily_spec.is_empty():
            return
    _close_mode()
    var spec := _daily_spec
    var info: Dictionary = Game.LEVELS[Game.level_index(String(spec["city"]))]
    var tw: Array = Game.DAILY_TWISTS[String(spec["twist"])]
    mode_layer = Control.new()
    mode_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(mode_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.05, 0.08, 0.88)
    dim.position = Vector2(-3000, -3000)
    dim.size = Vector2(7280, 6720)
    dim.gui_input.connect(func(e):
        if e is InputEventMouseButton and e.pressed:
            _close_mode())
    mode_layer.add_child(dim)
    var box := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("16203a")
    sb.set_corner_radius_all(16)
    sb.set_border_width_all(4)
    sb.border_color = Color("f3df68")
    sb.content_margin_left = 50
    sb.content_margin_right = 50
    sb.content_margin_top = 24
    sb.content_margin_bottom = 26
    box.add_theme_stylebox_override("panel", sb)
    box.position = Vector2(240, 90)
    box.custom_minimum_size = Vector2(800, 0)
    mode_layer.add_child(box)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 10)
    box.add_child(v)
    var best: Array = Game.daily_best(String(spec["date"]))
    var mine := ("Jouw beste tijd vandaag: %s" % Game.format_time(float(best[0]) / 1000.0)) if not best.is_empty() else "Je hebt vandaag nog niet gereden."
    if _daily_rank != "":
        mine += "   (%s)" % _daily_rank
    var streak: int = Game.daily_streak_all(String(spec["date"]))
    var lines := [["UITDAGING VAN DE DAG", 18, Color("8d96a0")], [String(info["name"]).to_upper(), 46, Color("f3df68")],
        ["In de %s, zonder upgrades" % Game.Catalog.car(String(spec["car"]))["name"], 22, Color.WHITE],
        [String(tw[0]), 30, Color("7be07b")], [String(tw[1]) + " Eén tijdrit, zo vaak als je wilt: je beste tijd van vandaag telt.", 18, Color("cfd3d6")],
        [mine, 20, Color.WHITE]]
    var longest: int = Game.daily_best_streak(String(spec["date"]))
    if streak >= 2:
        lines.append(["%d dagen op rij gereden!" % streak + ("   (langste reeks: %d)" % longest if longest > streak else ""), 18, Color("f3df68")])
    elif longest >= 2:
        lines.append(["Je langste reeks: %d dagen op rij. Begin vandaag een nieuwe!" % longest, 18, Color("f3df68")])
    var month := Game.month_line()
    lines.append([("Je staat %s." % month) if month != "" else "Elke dag telt mee voor de kampioen van de maand: zie Ranglijst > Daguitdaging.", 16, Color("cfd3d6")])
    lines.append(["Nieuwe uitdaging om middernacht (%s)" % _daily_left(), 16, Color("8d96a0")])
    if not Game.account.enabled or Game.account.is_off():
        lines.append(["Online opslaan staat uit: je tijd komt niet in de ranglijst (zet het aan bij Profiel).", 16, Color("ef5a4f")])
    for ln in lines:
        var l := _label(String(ln[0]), int(ln[1]), ln[2])
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        l.custom_minimum_size = Vector2(700, 0)
        v.add_child(l)
        if v.get_child_count() == 1:
            # verborgen: 5 keer snel op de kop tikken = komende uitdagingen testen
            l.mouse_filter = Control.MOUSE_FILTER_STOP
            l.gui_input.connect(func(e):
                if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
                    var t := Time.get_ticks_msec()
                    _test_taps = (_test_taps + 1) if t - _test_tap_at < 700 else 1
                    _test_tap_at = t
                    if _test_taps >= 5:
                        _test_taps = 0
                        _open_daily_test())
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 20)
    v.add_child(row)
    var go := Button.new()
    go.text = "Rijden!"
    go.add_theme_font_size_override("font_size", 26)
    go.custom_minimum_size = Vector2(220, 60)
    for st in ["normal", "hover", "pressed", "focus"]:
        var gs := StyleBoxFlat.new()
        gs.bg_color = Color("2e7d4f").lightened(0.1) if st == "hover" else (Color("2e7d4f").darkened(0.15) if st == "pressed" else Color("2e7d4f"))
        gs.set_corner_radius_all(12)
        gs.set_border_width_all(3)
        gs.border_color = Color("f3df68") if st in ["focus", "hover"] else Color(1, 1, 1, 0.6)
        go.add_theme_stylebox_override(st, gs)
    go.pressed.connect(func(): Game.start_daily(spec))
    row.add_child(go)
    var board := Button.new()
    board.text = "Ranglijst"
    board.add_theme_font_size_override("font_size", 22)
    board.custom_minimum_size = Vector2(180, 60)
    board.pressed.connect(func():
        _close_mode()
        board_daily = true
        board_period = "all"
        _show("board"))
    row.add_child(board)
    var bell := Button.new()
    bell.text = "Meldingen"
    bell.add_theme_font_size_override("font_size", 22)
    bell.custom_minimum_size = Vector2(170, 60)
    bell.pressed.connect(_open_push)
    row.add_child(bell)
    var later := Button.new()
    later.text = "Later"
    later.add_theme_font_size_override("font_size", 22)
    later.custom_minimum_size = Vector2(130, 60)
    later.pressed.connect(_close_mode)
    row.add_child(later)
    go.call_deferred("grab_focus")

# Meldingen (pushmeldingen, zie push_notify.gd): uitleg, keuzes en aan/uit. Op de iPhone
# alleen als het spel op het beginscherm staat.
func _open_push() -> void:
    _close_mode()
    mode_layer = Control.new()
    mode_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(mode_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.05, 0.08, 0.9)
    dim.position = Vector2(-3000, -3000)
    dim.size = Vector2(7280, 6720)
    mode_layer.add_child(dim)
    var box := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("16203a")
    sb.set_corner_radius_all(16)
    sb.set_border_width_all(4)
    sb.border_color = Color("f3df68")
    sb.content_margin_left = 44
    sb.content_margin_right = 44
    sb.content_margin_top = 22
    sb.content_margin_bottom = 24
    box.add_theme_stylebox_override("panel", sb)
    box.position = Vector2(240, 80)
    box.custom_minimum_size = Vector2(800, 0)
    mode_layer.add_child(box)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 12)
    box.add_child(v)
    var title := _label("MELDINGEN", 34, Color("f3df68"))
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(title)
    var msg := _label("", 18, Color("cfd3d6"))
    msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    msg.custom_minimum_size = Vector2(700, 0)
    v.add_child(msg)
    var st: String = _push.state() if _push != null else "web-only"
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 16)
    var close := Button.new()
    close.text = "Sluiten"
    close.add_theme_font_size_override("font_size", 22)
    close.custom_minimum_size = Vector2(160, 56)
    close.pressed.connect(func():
        if _push != null:
            _push.button = null
        _close_mode())
    var why := {
        "web-only": "Meldingen werken alleen in de webversie op cliffwings.nl.",
        "ios-browser": "Op de iPhone en iPad werken meldingen alleen als het spel op je beginscherm staat: tik in Safari op Deel > Zet op beginscherm, en open het spel daarna via het icoon. Daar vind je deze knop terug.",
        "unsupported": "Deze browser kan geen meldingen ontvangen. Probeer Chrome, Edge of Firefox, of op de iPhone het spel op je beginscherm.",
        "denied": "Meldingen zijn geblokkeerd voor Parkstad Racer. Zet ze aan bij de instellingen van je telefoon (iPhone: Instellingen > Meldingen > Parkstad Racer) of van je browser.",
    }
    if why.has(st):
        msg.text = why[st]
        if st == "ios-browser" and _js_true("window.parkstadCanInstall && window.parkstadCanInstall()"):
            var how := _card_button("Zo zet je het op je beginscherm", func():
                JavaScriptBridge.eval("window.parkstadShowInstall && window.parkstadShowInstall()", true))
            how.custom_minimum_size = Vector2(340, 56)
            how.add_theme_font_size_override("font_size", 18)
            row.add_child(how)
        v.add_child(row)
        row.add_child(close)
        close.call_deferred("grab_focus")
        return
    msg.text = "Even kijken..."
    v.add_child(row)
    row.add_child(close)
    # keuzes (per apparaat)
    var checks := VBoxContainer.new()
    checks.add_theme_constant_override("separation", 6)
    v.add_child(checks)
    v.move_child(checks, 2)
    var sub: Dictionary = await _push.subscription()
    if not is_instance_valid(msg):
        return
    var on := not sub.is_empty()
    for k in PushNotify.KINDS:
        var cb := CheckBox.new()
        cb.text = "%s  (%s)" % [String(k[1]), String(k[2])]
        cb.add_theme_font_size_override("font_size", 18)
        _checkbox_look(cb)
        cb.button_pressed = PushNotify.kinds().has(String(k[0]))
        cb.toggled.connect(func(yes: bool):
            var ks: Array = PushNotify.kinds().duplicate()
            ks.erase(String(k[0]))
            if yes:
                ks.append(String(k[0]))
            PushNotify.set_kinds(ks)
            if on:
                var err: String = await _push.send(await _push.subscription())
                if is_instance_valid(msg):
                    msg.text = ("Opgeslagen." if not ks.is_empty() else "Niets aangevinkt: je krijgt geen meldingen.") if err == "" else err)
        checks.add_child(cb)
    if on:
        msg.text = "Meldingen staan aan op dit apparaat. Je krijgt:"
        var test := _card_button("Testmelding", func(): pass)
        test.custom_minimum_size = Vector2(190, 56)
        test.add_theme_font_size_override("font_size", 20)
        test.pressed.connect(func():
            msg.text = "Versturen..."
            var err: String = await _push.test()
            if is_instance_valid(msg):
                msg.text = "Verstuurd: hij komt zo binnen." if err == "" else err)
        row.add_child(test)
        row.move_child(test, 0)
        var off := _card_button("Meldingen uit", func(): pass)
        off.custom_minimum_size = Vector2(210, 56)
        off.add_theme_font_size_override("font_size", 20)
        off.pressed.connect(func():
            await _push.turn_off()
            _open_push())
        row.add_child(off)
        row.move_child(off, 1)
        close.call_deferred("grab_focus")
        return
    msg.text = "Kies wat je wilt krijgen en tik op Meldingen aan. Je telefoon vraagt dan om toestemming."
    var go := _card_button("Meldingen aan", func(): pass)
    go.custom_minimum_size = Vector2(230, 56)
    go.add_theme_font_size_override("font_size", 22)
    row.add_child(go)
    row.move_child(go, 0)
    if not await _push.load_key():
        if is_instance_valid(msg):
            msg.text = "Geen verbinding met de server. Probeer het later nog eens."
            go.disabled = true
        return
    if not is_instance_valid(go):
        return
    _push.button = go           # de knop van de browser ligt erover (toestemming vragen)
    if not _push.changed.is_connected(_on_push_changed):
        _push.changed.connect(_on_push_changed)
    _push_msg = msg
    go.call_deferred("grab_focus")

var _push_msg: Label = null
func _on_push_changed(text: String) -> void:
    if text == "Meldingen staan aan!" and is_instance_valid(_push_msg):
        _open_push()          # opnieuw opbouwen: nu met Testmelding en Meldingen uit
        return
    if is_instance_valid(_push_msg):
        _push_msg.text = text

# Verborgen testmodus: de uitdagingen van vandaag en de komende 13 dagen, om ze vooraf te rijden.
# Testritten worden niet opgeslagen en gaan niet naar de ranglijst.
func _open_daily_test() -> void:
    _close_mode()
    mode_layer = Control.new()
    mode_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(mode_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.05, 0.08, 0.92)
    dim.position = Vector2(-3000, -3000)
    dim.size = Vector2(7280, 6720)
    mode_layer.add_child(dim)
    var box := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("16203a")
    sb.set_corner_radius_all(16)
    sb.set_border_width_all(4)
    sb.border_color = Color("7be07b")
    sb.content_margin_left = 30
    sb.content_margin_right = 30
    sb.content_margin_top = 16
    sb.content_margin_bottom = 18
    box.add_theme_stylebox_override("panel", sb)
    box.position = Vector2(190, 24)
    box.custom_minimum_size = Vector2(900, 0)
    mode_layer.add_child(box)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 8)
    box.add_child(v)
    var head := _label("TESTMODUS  ·  komende uitdagingen (telt nergens mee)", 20, Color("7be07b"))
    head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(head)
    var sc := ScrollContainer.new()
    sc.custom_minimum_size = Vector2(840, 440)
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    v.add_child(sc)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation", 6)
    sc.add_child(list)
    var wait := _label("Ophalen...", 20, Color.WHITE)
    list.add_child(wait)
    # zelf samenstellen: stad, auto en regel (tik om te wisselen)
    var pick := {"city": 0, "car": 0, "twist": 0}
    var cities: Array = ["heerlen", "kerkrade", "landgraaf", "brunssum", "simpelveld", "voerendaal", "beekdaelen", "finale"]
    var cars: Array = ["john", "estate", "gt", "rolduc", "rally", "ranger", "koempel", "super", "special", "buitenring"]
    var twists: Array = Game.DAILY_TWISTS.keys()
    var own := HBoxContainer.new()
    own.alignment = BoxContainer.ALIGNMENT_CENTER
    own.add_theme_constant_override("separation", 8)
    v.add_child(own)
    var pickers := []
    for what in ["city", "car", "twist"]:
        var pb := Button.new()
        pb.add_theme_font_size_override("font_size", 18)
        pb.custom_minimum_size = Vector2(220, 44)
        pb.clip_text = true
        own.add_child(pb)
        pickers.append(pb)
    var show_pick := func():
        pickers[0].text = String(Game.LEVELS[Game.level_index(cities[pick["city"]])]["name"])
        pickers[1].text = String(Game.Catalog.car(cars[pick["car"]])["name"])
        pickers[2].text = String(Game.DAILY_TWISTS[twists[pick["twist"]]][0])
    var lists := [cities, cars, twists]
    for k in 3:
        var key: String = ["city", "car", "twist"][k]
        pickers[k].pressed.connect(func():
            pick[key] = (int(pick[key]) + 1) % (lists[k] as Array).size()
            show_pick.call())
    show_pick.call()
    var drive := Button.new()
    drive.text = "Rijden"
    drive.add_theme_font_size_override("font_size", 18)
    drive.custom_minimum_size = Vector2(110, 44)
    drive.pressed.connect(func():
        var tw: String = twists[pick["twist"]]
        Game.start_daily({"date": "2099-01-01", "city": cities[pick["city"]], "car": cars[pick["car"]], "twist": tw, "test": true}))
    own.add_child(drive)
    var close := Button.new()
    close.text = "Sluiten"
    close.add_theme_font_size_override("font_size", 22)
    close.custom_minimum_size = Vector2(160, 52)
    close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    close.pressed.connect(_close_mode)
    v.add_child(close)
    var layer := mode_layer
    var days: Array = await Game.account.daily_plan(14)
    if not is_instance_valid(layer) or layer != mode_layer:
        return
    wait.text = "Geen verbinding (zelf samenstellen kan wel)" if days.is_empty() else ""
    wait.visible = days.is_empty()
    const WD := ["zo", "ma", "di", "wo", "do", "vr", "za"]
    for d in days:
        var spec: Dictionary = Game.parse_daily(d)
        if spec.is_empty():
            continue
        var date := String(spec["date"])
        var wd: int = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string(date + "T12:00:00"))["weekday"]
        var b := Button.new()
        b.text = "%s %s-%s   %s" % [WD[wd], date.substr(8, 2), date.substr(5, 2), _daily_title(spec)]
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.add_theme_font_size_override("font_size", 21)
        b.custom_minimum_size = Vector2(0, 48)
        spec["test"] = true
        b.pressed.connect(func(): Game.start_daily(spec))
        list.add_child(b)
    close.call_deferred("grab_focus")

# Plaatsnaambord (blauw met witte rand en letters, zoals bij de bebouwde kom).
func _city_sign(i: int, at: Vector2) -> Button:
    var info: Dictionary = Game.LEVELS[i]
    var open: bool = Game.is_built(i) and Game.is_unlocked(i)
    var finale: bool = i == Game.LEVELS.size() - 1
    var btn := Button.new()
    btn.position = at
    btn.size = Vector2(SIGN_W, SIGN_H)
    btn.disabled = not open
    btn.focus_mode = Control.FOCUS_ALL
    var bg: Color = SIGN_BLUE if open else Color("3c4450")
    var states := {"normal": bg, "hover": bg.lightened(0.12), "pressed": bg.darkened(0.15), "disabled": bg, "focus": bg}
    for st in states:
        var sb := StyleBoxFlat.new()
        sb.bg_color = states[st]
        sb.set_corner_radius_all(14)
        sb.set_border_width_all(7 if st != "focus" else 9)
        sb.border_color = Color.WHITE if open else Color("7d8691")
        if st == "focus" or st == "hover":
            sb.border_color = Color("f3df68")
        if st == "focus":
            sb.draw_center = false
        btn.add_theme_stylebox_override(st, sb)
    var box := VBoxContainer.new()
    box.set_anchors_preset(Control.PRESET_FULL_RECT)
    box.alignment = BoxContainer.ALIGNMENT_CENTER
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    btn.add_child(box)
    var name_l := _label("Parkstad" if finale else String(info["name"]), 44, Color.WHITE if open else Color("9aa3ad"))
    name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(name_l)
    if finale:
        var sub := _label("Buitenring  -  finale", 20, Color.WHITE if open else Color("9aa3ad"))
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        box.add_child(sub)
    if open:
        btn.pressed.connect(func():
            Sfx.play(self, "click", -8.0)
            _choose_mode(i))
        _goal_badge(btn, String(info["id"]))
    return btn

func _gold_star(radius: float, border: float) -> Polygon2D:
    var star := Polygon2D.new()
    var pts := PackedVector2Array()
    for k in range(10):
        var a: float = -PI * 0.5 + float(k) * PI / 5.0
        pts.append(Vector2(cos(a), sin(a)) * radius * (1.0 if k % 2 == 0 else 0.425))
    star.polygon = pts
    star.color = Color("f2c94c")
    var edge := Line2D.new()
    pts.append(pts[0])
    edge.points = pts
    edge.width = border
    edge.default_color = Color("7a5a10")
    star.add_child(edge)
    return star

# Kroontje van de kampioen van vorige maand (24 breed).
func _crown() -> Polygon2D:
    var c := Polygon2D.new()
    var pts := PackedVector2Array([Vector2(-10, 8), Vector2(-12, -6), Vector2(-5, 0), Vector2(0, -9), Vector2(5, 0), Vector2(12, -6), Vector2(10, 8)])
    c.polygon = pts
    c.color = Color("f2c94c")
    var edge := Line2D.new()
    pts.append(pts[0])
    edge.points = pts
    edge.width = 1.5
    edge.default_color = Color("7a5a10")
    c.add_child(edge)
    return c

# Rechtsboven op het bord: de doelen van vrij rijden (3/7), of een gouden ster als alles gehaald is.
func _goal_badge(btn: Control, id: String) -> void:
    var g: int = Game.goals_count(id)
    if g <= 0:
        return
    if Game.city_starred(id):
        var star := _gold_star(20.0, 2.0)
        star.position = Vector2(SIGN_W - 14.0, 12.0)
        btn.add_child(star)
        return
    var tag := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("111723")
    sb.set_corner_radius_all(9)
    sb.content_margin_left = 7
    sb.content_margin_right = 7
    sb.border_color = Color("f3df68")
    sb.set_border_width_all(1)
    tag.add_theme_stylebox_override("panel", sb)
    tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var l := _label("%d/%d" % [g, Game.FREE_GOALS.size()], 14, Color("f3df68"))
    tag.add_child(l)
    btn.add_child(tag)
    tag.position = Vector2(SIGN_W - 50.0, -8.0)

# Onder het bord: beste tijd en medaille op de gekozen moeilijkheid (of waarom de stad nog
# dicht is), en daaronder per moeilijkheid in de kleur van de medaille die je daar hebt.
const DIFF_SHORT := ["Makkelijk", "Normaal", "Moeilijk"]
func _sign_status(i: int, at: Vector2) -> Control:
    var box := VBoxContainer.new()
    box.position = at
    box.size = Vector2(SIGN_W, 0)
    box.add_theme_constant_override("separation", 0)
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var text := ""
    var color := Color("8d96a0")
    var open := false
    if not Game.is_built(i):
        text = "binnenkort"
    elif not Game.is_unlocked(i):
        # finale: win in 4 steden of rij er 4 gouden tijdritten (Game.FINALE_NEED)
        text = "win %d steden (%d/%d)\nof %dx tijdritgoud (%d/%d)" % [Game.FINALE_NEED, Game.finale_wins(), Game.FINALE_NEED,
            Game.FINALE_NEED, Game.finale_golds(), Game.FINALE_NEED]
    else:
        open = true
        var id := String(Game.LEVELS[i]["id"])
        var best: float = Game.best_time(id)
        if best > 0.0:
            var medal: int = Game.best_medal(id)
            text = "%s   %s" % [Game.format_time(best), Game.MEDAL_NAMES[medal]]
            color = Game.MEDAL_COLORS[medal]
        # nog geen tijd op dit niveau: geen tekst, de rij met niveaus eronder zegt genoeg
    var l := _label(text, 15 if "\n" in text else 20, color)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.custom_minimum_size = Vector2(SIGN_W, 0)
    box.add_child(l)
    if open:
        var row := HBoxContainer.new()
        row.alignment = BoxContainer.ALIGNMENT_CENTER
        row.add_theme_constant_override("separation", 12)
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var id := String(Game.LEVELS[i]["id"])
        for d in range(3):
            var m: int = Game.best_medal(id, d)
            var dl := _label(DIFF_SHORT[d], 14, Game.MEDAL_COLORS[m] if m > 0 else Color("4f5966"))
            row.add_child(dl)
        box.add_child(row)
    return box

# Keuzescherm na een tik op een stad: racen of vrij rijden.
var mode_layer: Control
func _choose_mode(i: int) -> void:
    _close_mode()
    var info: Dictionary = Game.LEVELS[i]
    mode_layer = Control.new()
    mode_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(mode_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.05, 0.08, 0.82)
    dim.position = Vector2(-3000, -3000)
    dim.size = Vector2(7280, 6720)
    dim.gui_input.connect(func(e):
        if e is InputEventMouseButton and e.pressed:
            _close_mode())
    mode_layer.add_child(dim)
    var title := _label(String(info["name"]).to_upper(), 48, Color("f3df68"))
    title.position = Vector2(0, 180)
    title.size = Vector2(1280, 60)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mode_layer.add_child(title)
    var race := _mode_button("RACEN", "Tegen 7 tegenstanders, met checkpoints, klok en prijzengeld", Vector2(85, 270), Color("b8322c"))
    race.pressed.connect(func(): Game.start_level(i, false))
    mode_layer.add_child(race)
    var trial := _mode_button("TIJDRIT", "Eén ronde tegen de klok, zonder verkeer, iedereen in dezelfde auto. Voor de online ranglijst", Vector2(465, 270), Color("1d4f9c"))
    trial.pressed.connect(func(): Game.start_level(i, false, true))
    mode_layer.add_child(trial)
    var gid := String(info["id"])
    var ride := _mode_button("VRIJ RIJDEN", "Zonder klok of tegenstanders, met %d doelen: vlaaien zoeken, donuts, sprint en meer. Gehaald: %d van %d" % [Game.FREE_GOALS.size(), Game.goals_count(gid), Game.FREE_GOALS.size()], Vector2(845, 270), Color("2e7d4f"))
    ride.pressed.connect(func(): Game.start_level(i, true))
    mode_layer.add_child(ride)
    var back := Button.new()
    back.text = "Terug"
    back.add_theme_font_size_override("font_size", 24)
    back.position = Vector2(540, 520)
    back.size = Vector2(200, 56)
    back.pressed.connect(_close_mode)
    mode_layer.add_child(back)
    race.focus_neighbor_right = trial.get_path()
    trial.focus_neighbor_left = race.get_path()
    trial.focus_neighbor_right = ride.get_path()
    ride.focus_neighbor_left = trial.get_path()
    race.call_deferred("grab_focus")

# Tab Ranglijst: per stad de top 10 aller tijden of van deze week en je eigen plek (met het
# profiel dat nu in gebruik is), opgehaald bij de accountserver. Bovenin kies je de stad,
# daaronder de periode en of je zelf met naam of anoniem in de lijst staat.
var board_level := 0
var board_period := "all"
var board_race := false          # false: tijdritten, true: races tegen de anderen
var board_daily := false         # uitdaging van de dag (periode "all" = vandaag, "week" = gisteren)
var _board_kinds: Array = []     # [knop, race?]
var _board_what: Label
var _board_list: VBoxContainer
var _board_city: Array = []      # [knop, levelnummer]
var _board_tabs: Array = []      # [knop, periode]
var _board_anons: Array = []     # [knop, anoniem?]
var _board_req := 0

func _board_page() -> Control:
    var page := Control.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    page.mouse_filter = Control.MOUSE_FILTER_IGNORE
    if Game.board_index >= 0:
        board_level = Game.board_index      # net een tijdrit gereden: die stad
        Game.board_index = -1
    if Game.board_daily:
        board_daily = true                  # net de uitdaging van de dag gereden
        Game.board_daily = false
    # Elke keuze is een groepje knoppen in een eigen vak met een kopje erboven: STAD,
    # LIJST, PERIODE en JIJ IN DE LIJST. Binnen een vak is er altijd precies één geel.
    var y: float = Header.CONTENT_Y - 6.0
    var cities := _board_group(page, "STAD", Vector2(LIST_X, y))
    for i in range(Game.LEVELS.size()):
        if not Game.is_built(i):
            continue
        var finale: bool = i == Game.LEVELS.size() - 1
        var b := _card_button("Parkstad" if finale else String(Game.LEVELS[i]["name"]), func():
            board_level = i
            _load_board())
        b.custom_minimum_size = Vector2(135, 40)
        _board_toggle_look(b)
        cities.add_child(b)
        _board_city.append([b, i])
    y += 78.0
    var kinds := _board_group(page, "LIJST", Vector2(LIST_X, y))
    for kd in [[false, false, "Tijdrit"], [true, false, "Race"], [false, true, "Daguitdaging"]]:
        var k := _card_button(String(kd[2]), func():
            if board_daily != bool(kd[1]):
                board_period = "all"
            board_race = bool(kd[0])
            board_daily = bool(kd[1])
            _load_board())
        k.custom_minimum_size = Vector2(150 if kd[1] else 120, 40)
        _board_toggle_look(k)
        kinds.add_child(k)
        _board_kinds.append([k, bool(kd[0]), bool(kd[1])])
    var periods := _board_group(page, "PERIODE", Vector2(LIST_X + 450.0, y))
    for pr in [["all", "Aller tijden"], ["week", "Deze week"], ["month", "Maand"]]:
        var t := _card_button(String(pr[1]), func():
            board_period = String(pr[0])
            _load_board())
        t.custom_minimum_size = Vector2(118, 40)
        _board_toggle_look(t)
        periods.add_child(t)
        _board_tabs.append([t, String(pr[0])])
    var mine := _board_group(page, "JIJ IN DE LIJST", Vector2(LIST_X + LIST_W - 330.0, y))
    for an in [[true, "Anoniem"], [false, "Met naam"]]:
        var a := _card_button(String(an[1]), func():
            if Game.board_anon() != bool(an[0]):
                _toggle_board_anon()
            else:
                _update_board_anon())
        a.custom_minimum_size = Vector2(150, 40)
        _board_toggle_look(a)
        mine.add_child(a)
        _board_anons.append([a, bool(an[0])])
    _board_what = _label("", 15, Color("8d96a0"))
    _board_what.position = Vector2(LIST_X, y + 84.0)
    _board_what.size = Vector2(LIST_W, 22)
    _board_what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    page.add_child(_board_what)
    _board_list = VBoxContainer.new()
    _board_list.position = Vector2(LIST_X + 130.0, y + 112.0)
    _board_list.size = Vector2(900, 0)
    _board_list.add_theme_constant_override("separation", 2)
    page.add_child(_board_list)
    return page

# Vak met een kopje erboven; geeft de rij terug waar de knoppen in komen.
func _board_group(page: Control, caption: String, at: Vector2) -> HBoxContainer:
    var cap := _label(caption, 13, Color("8d96a0"))
    cap.position = at + Vector2(6, 0)
    page.add_child(cap)
    var box := PanelContainer.new()
    box.position = at + Vector2(0, 20)
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("1a2230")
    sb.set_corner_radius_all(8)
    sb.set_content_margin_all(4)
    box.add_theme_stylebox_override("panel", sb)
    page.add_child(box)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    box.add_child(row)
    return row

# Gekozen stad of periode: geel met donkere letters, zoals de actieve tab.
func _board_toggle_look(b: Button) -> void:
    b.toggle_mode = true
    for st in ["pressed", "hover_pressed"]:
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color("f3df68")
        sb.set_corner_radius_all(6)
        b.add_theme_stylebox_override(st, sb)
    b.add_theme_color_override("font_pressed_color", Color("101722"))
    b.add_theme_color_override("font_hover_pressed_color", Color("101722"))

func _toggle_board_anon() -> void:
    Game.set_board_anon(not Game.board_anon())
    _update_board_anon()
    # meteen syncen, dan de lijst opnieuw ophalen (met de nieuwe naam)
    Game.account.sync()
    while Game.account.busy:
        if not is_inside_tree():
            return
        await get_tree().process_frame
    if not is_inside_tree():
        return
    if Game.menu_tab == "board":
        _load_board()

func _update_board_anon() -> void:
    for a in _board_anons:
        a[0].button_pressed = a[1] == Game.board_anon()

func _load_board() -> void:
    if board_page == null:
        return
    if not Game.is_built(board_level):
        board_level = 0
    for c in _board_city:
        c[0].button_pressed = c[1] == board_level
    for t in _board_tabs:
        t[0].button_pressed = t[1] == board_period
    for k in _board_kinds:
        k[0].button_pressed = k[2] == board_daily and (board_daily or k[1] == board_race)
    for c in _board_city:
        c[0].disabled = board_daily
        if board_daily:
            c[0].button_pressed = false
    if board_period == "month" and not board_daily:
        board_period = "all"
    for t in _board_tabs:
        t[0].visible = board_daily or t[1] != "month"
        t[0].text = ({"all": "Vandaag", "week": "Gisteren", "month": "Maand"} if board_daily else {"all": "Aller tijden", "week": "Deze week", "month": ""})[t[1]]
    _board_what.text = ("Races tegen de anderen, met je eigen auto, op elk niveau (staat achter de naam)" if board_race
        else "Tijdritten: alleen tegen de klok, zonder verkeer, iedereen in dezelfde auto")
    if board_daily:
        if board_period == "month":
            _load_month_board()
        else:
            _load_daily_board()
        return
    _update_board_anon()
    var list := _board_list
    for c in list.get_children():
        c.queue_free()
    var wait := _board_note("Ranglijst ophalen...")
    list.add_child(wait)
    _board_req += 1
    var req := _board_req
    var period := board_period
    var race := board_race
    var data: Dictionary = await Game.account.board(String(Game.LEVELS[board_level]["id"]), period, race)
    if req != _board_req or not is_instance_valid(list):
        return
    wait.queue_free()
    if data.is_empty():
        list.add_child(_board_note("Geen verbinding met de ranglijst. Probeer het later opnieuw."))
        _board_share(list, race)
        return
    var top: Array = data.get("top", [])
    if top.is_empty():
        list.add_child(_board_note(("Deze week heeft nog niemand gereden." if period == "week" else "Nog niemand gereden.") + " Wie zet de eerste tijd neer?"))
    var mine_shown := false
    for row in top:
        var me: bool = bool(row.get("me", false))
        mine_shown = mine_shown or me
        list.add_child(_board_row(int(row.get("rank", 0)), String(row.get("name", "")), int(row.get("num", 0)), int(row.get("ms", 0)), me, String(row.get("info", "")), bool(row.get("star", false)), bool(row.get("crown", false))))
    var me_data = data.get("me")
    if typeof(me_data) == TYPE_DICTIONARY and not mine_shown:
        var gap := Control.new()
        gap.custom_minimum_size = Vector2(0, 8)
        list.add_child(gap)
        var my_info: String = String(Game.account.best_race(Game.slot, String(Game.LEVELS[board_level]["id"]))[1]) if race else ""
        list.add_child(_board_row(int(me_data["rank"]), Game.account.board_name(Game.slot), Game.race_number(), int(me_data["ms"]), true, my_info, Game.all_starred()))
    var foot := ""
    if typeof(me_data) != TYPE_DICTIONARY:
        foot = ("Jij staat er nog niet in: rijd een race en je beste tijd komt er vanzelf bij." if race
            else "Jij staat er nog niet in: rijd een tijdrit (tik op een stad > Tijdrit) en je tijd komt er vanzelf bij.")
        if not Game.account.enabled or Game.account.is_off():
            foot = "Online opslaan staat uit: zet het aan bij Profiel om in de ranglijst te komen."
    else:
        foot = ("Je staat deze week %de van %d" if period == "week" else "Je staat %de van %d") % [int(me_data["rank"]), int(data.get("total", 0))]
    if not Game.board_anon() and Game.account.name_blocked(Game.slot):
        foot += "   ·   Je naam mag niet in de ranglijst: je staat er anoniem in."
    if top.any(func(x): return bool(x.get("star", false))) or (typeof(me_data) == TYPE_DICTIONARY and Game.all_starred()):
        foot += "   ·   Gouden ster: alle doelen in heel Parkstad gehaald"
    var f := _board_note(foot)
    f.add_theme_font_size_override("font_size", 16)
    list.add_child(f)
    _board_share(list, race)
    if scroll != null and Game.menu_tab == "board":
        _fit_page.call_deferred("board")

# Ranglijst van de uitdaging van vandaag of gisteren.
func _load_daily_board() -> void:
    var list := _board_list
    for c in list.get_children():
        c.queue_free()
    var wait := _board_note("Ranglijst ophalen...")
    list.add_child(wait)
    _board_req += 1
    var req := _board_req
    var yesterday := board_period == "week"
    if Game.daily_info.is_empty():
        Game.daily_info = await Game.account.daily()
        Game.adopt_daily(Game.daily_info)
        if req != _board_req or not is_instance_valid(list):
            return
    var spec: Dictionary = Game.parse_daily(Game.daily_info.get("yesterday", {}) if yesterday else Game.daily_info)
    if spec.is_empty():
        wait.queue_free()
        _board_what.text = "Uitdaging van de dag"
        list.add_child(_board_note("Geen verbinding met de ranglijst. Probeer het later opnieuw."))
        return
    _board_what.text = ("Gisteren: " if yesterday else "Vandaag: ") + _daily_title(spec)
    var data: Dictionary = await Game.account.board(String(spec["date"]), "all", false, Game.account.DAILY_BOARD)
    if req != _board_req or not is_instance_valid(list):
        return
    wait.queue_free()
    if data.is_empty():
        list.add_child(_board_note("Geen verbinding met de ranglijst. Probeer het later opnieuw."))
        return
    var top: Array = data.get("top", [])
    if top.is_empty():
        list.add_child(_board_note("Gisteren heeft niemand gereden." if yesterday else "Nog niemand gereden vandaag. Wie zet de eerste tijd neer?"))
    var mine_shown := false
    for row in top:
        var me: bool = bool(row.get("me", false))
        mine_shown = mine_shown or me
        list.add_child(_board_row(int(row.get("rank", 0)), String(row.get("name", "")), int(row.get("num", 0)), int(row.get("ms", 0)), me, String(row.get("info", "")), bool(row.get("star", false)), bool(row.get("crown", false))))
    var me_data = data.get("me")
    if typeof(me_data) == TYPE_DICTIONARY and not mine_shown:
        var gap := Control.new()
        gap.custom_minimum_size = Vector2(0, 8)
        list.add_child(gap)
        list.add_child(_board_row(int(me_data["rank"]), Game.account.board_name(Game.slot), Game.race_number(), int(me_data["ms"]), true, "", Game.all_starred()))
    var foot := ""
    if typeof(me_data) == TYPE_DICTIONARY:
        foot = ("Je werd gisteren %de van %d" if yesterday else "Je staat vandaag %de van %d") % [int(me_data["rank"]), int(data.get("total", 0))]
    elif not Game.account.enabled or Game.account.is_off():
        foot = "Online opslaan staat uit: zet het aan bij Profiel om in de ranglijst te komen."
    elif not yesterday:
        foot = "Jij staat er nog niet in: tik bij Racen op de uitdaging van de dag."
    if top.any(func(x): return bool(x.get("star", false))) or (typeof(me_data) == TYPE_DICTIONARY and Game.all_starred()):
        foot += "   ·   Gouden ster: alle doelen in heel Parkstad gehaald"
    var f := _board_note(foot)
    f.add_theme_font_size_override("font_size", 16)
    list.add_child(f)
    if scroll != null and Game.menu_tab == "board":
        _fit_page.call_deferred("board")

# Stand van de maand: punten uit de daguitdagingen, met de kampioen van vorige maand.
func _load_month_board() -> void:
    _update_board_anon()
    var list := _board_list
    for c in list.get_children():
        c.queue_free()
    var wait := _board_note("Stand ophalen...")
    list.add_child(wait)
    _board_what.text = "Kampioen van de maand"
    _board_req += 1
    var req := _board_req
    var data: Dictionary = await Game.account.month()
    if req != _board_req or not is_instance_valid(list):
        return
    wait.queue_free()
    if data.is_empty():
        list.add_child(_board_note("Geen verbinding met de ranglijst. Probeer het later opnieuw."))
        return
    _fill_month(list, data)
    if scroll != null and Game.menu_tab == "board":
        _fit_page.call_deferred("board")

func _fill_month(list: Control, data: Dictionary) -> void:
    var rules := "Per dag: 1 punt als je de daguitdaging rijdt, en 1 punt voor elke speler die je verslaat. Je beste %d dagen tellen." % int(data.get("best_of", 20))
    if data.has("starts"):
        var from := String(data["starts"])
        _board_what.text = "Kampioen van %s" % Game.month_name(from)
        list.add_child(_board_note("Begint op %d %s: dan staat iedereen op nul!" % [int(from.substr(8, 2)), Game.month_name(from)]))
        list.add_child(_board_note(rules))
        list.add_child(_board_note("De winnaar krijgt een mijnpenning en een maand lang een kroontje op de ranglijsten."))
        return
    var name := Game.month_name(String(data["month"]))
    _board_what.text = "Kampioen van %s: de stand tot nu toe" % name
    var ch = data.get("champion")
    if typeof(ch) == TYPE_DICTIONARY:
        var who := "jij" if bool(ch.get("me", false)) else (String(ch.get("name", "")) if String(ch.get("name", "")) != "" else "Anoniem")
        _board_what.text += "   ·   Kampioen van %s: %s!" % [Game.month_name(String(ch["month"])), who]
    var top: Array = data.get("top", [])
    if top.is_empty():
        list.add_child(_board_note("Nog niemand gereden in %s. Wie pakt de eerste punten?" % name))
    var mine_shown := false
    for row in top:
        var me: bool = bool(row.get("me", false))
        mine_shown = mine_shown or me
        list.add_child(_board_row(int(row["rank"]), String(row.get("name", "")), int(row.get("num", 0)), 0, me, _month_info(row),
            bool(row.get("star", false)), bool(row.get("crown", false)), _points(int(row["points"]))))
    var md = data.get("me")
    var foot := rules
    if typeof(md) == TYPE_DICTIONARY and not mine_shown:
        list.add_child(_board_row(int(md["rank"]), Game.account.board_name(Game.slot), Game.race_number(), 0, true, _month_info(md),
            Game.all_starred(), false, _points(int(md["points"]))))
    elif typeof(md) != TYPE_DICTIONARY:
        foot = ("Online opslaan staat uit: zet het aan bij Profiel om mee te doen." if not Game.account.enabled or Game.account.is_off()
            else "Jij staat er nog niet in: rijd de daguitdaging van vandaag.") + " " + rules
    var f := _board_note(foot)
    f.add_theme_font_size_override("font_size", 16)
    list.add_child(f)

func _points(n: int) -> String:
    return "%d %s" % [n, "punt" if n == 1 else "punten"]

func _month_info(d: Dictionary) -> String:
    var days: int = int(d.get("days", 0))
    var wins: int = int(d.get("wins", 0))
    var t := "%d %s" % [days, "dag" if days == 1 else "dagen"]
    if wins > 0:
        t += "  ·  %d %s" % [wins, "dagzege" if wins == 1 else "dagzeges"]
    return t

# Je eigen tijdrit delen: "Versla mijn tijd!" met een plaatje en een link (ook zonder verbinding).
func _board_share(list: Control, race: bool) -> void:
    var lid := String(Game.LEVELS[board_level]["id"])
    if not race and Game.best_trial(lid) > 0.0:
        var share_btn := Button.new()
        share_btn.text = "Daag iemand uit met je tijd (%s)" % Game.format_time(Game.best_trial(lid))
        share_btn.add_theme_font_size_override("font_size", 20)
        share_btn.custom_minimum_size = Vector2(460, 48)
        share_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        for st in ["normal", "hover", "pressed", "focus"]:
            var sb := StyleBoxFlat.new()
            sb.bg_color = Color("1d4f9c").lightened(0.1) if st == "hover" else (Color("1d4f9c").darkened(0.15) if st == "pressed" else Color("1d4f9c"))
            sb.set_corner_radius_all(10)
            sb.set_border_width_all(2)
            sb.border_color = Color("f3df68") if st in ["focus", "hover"] else Color(1, 1, 1, 0.5)
            share_btn.add_theme_stylebox_override(st, sb)
        share_btn.add_theme_color_override("font_color", Color.WHITE)
        list.add_child(share_btn)
        if _share == null:
            _share = Share.new()
            add_child(_share)
            _share.done.connect(func(msg): toast.text = msg)
        _share.setup(share_btn, lid)

func _board_note(text: String) -> Label:
    var l := _label(text, 20, Color("8d96a0"))
    l.custom_minimum_size = Vector2(900, 0)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l

# right: tekst rechts in plaats van de tijd (punten). crown: kampioen van vorige maand.
func _board_row(rank: int, name: String, num: int, ms: int, me: bool, info := "", starred := false, crown := false, right := "") -> Control:
    var row := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("f3df68") if me else (Color("1a2230") if rank % 2 == 1 else Color("141b26"))
    sb.set_corner_radius_all(6)
    sb.content_margin_left = 16
    sb.content_margin_right = 16
    row.add_theme_stylebox_override("panel", sb)
    row.custom_minimum_size = Vector2(900, 32)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 14)
    row.add_child(h)
    var ink: Color = Color("101722") if me else Color.WHITE
    var medal := Color("e6c34a") if rank == 1 else (Color("c4ccd4") if rank == 2 else (Color("cd8a4e") if rank == 3 else ink))
    var r := _label("%d." % rank, 20, ink if me else medal)
    r.custom_minimum_size = Vector2(60, 0)
    h.add_child(r)
    var n := _label(("#%d  " % num) + (name if name != "" else "Anoniem"), 20, ink if name != "" or me else Color("8d96a0"))
    n.clip_text = true
    h.add_child(n)
    if starred or crown:       # ster (alle doelen in alle steden) en kroontje direct achter de naam
        var full: float = n.get_theme_font("font").get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
        n.custom_minimum_size.x = minf(ceilf(full) + 4.0, 420.0)
        var hold := Control.new()
        hold.custom_minimum_size = Vector2(22 + 26 * int(starred and crown), 0)
        hold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var x := 10.0
        for sign in ([_crown()] if crown else []) + ([_gold_star(10.0, 1.5)] if starred else []):
            if me:        # je eigen regel is geel: donkerder, anders valt hij weg
                sign.color = Color("c77700")
            sign.position = Vector2(x, 16)
            hold.add_child(sign)
            x += 26.0
        h.add_child(hold)
    else:
        n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if info != "":
        var inf := _label(info, 15, Color("3a3320") if me else Color("8d96a0"))
        inf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        h.add_child(inf)
    var t := _label(right if right != "" else Game.format_time(float(ms) / 1000.0), 20, ink)
    t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    t.custom_minimum_size = Vector2(130, 0)
    h.add_child(t)
    return row

func _mode_button(title: String, text: String, at: Vector2, color: Color) -> Button:
    var b := Button.new()
    b.position = at
    b.size = Vector2(350, 220)
    for st in ["normal", "hover", "pressed", "focus"]:
        var sb := StyleBoxFlat.new()
        sb.bg_color = color.lightened(0.1) if st == "hover" else (color.darkened(0.15) if st == "pressed" else color)
        sb.set_corner_radius_all(14)
        sb.set_border_width_all(6)
        sb.border_color = Color("f3df68") if st in ["focus", "hover"] else Color(1, 1, 1, 0.7)
        if st == "focus":
            sb.draw_center = false
        b.add_theme_stylebox_override(st, sb)
    var pad := MarginContainer.new()
    pad.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right"]:
        pad.add_theme_constant_override("margin_" + side, 30)
    for side in ["top", "bottom"]:
        pad.add_theme_constant_override("margin_" + side, 20)
    pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_child(pad)
    var box := VBoxContainer.new()
    box.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_theme_constant_override("separation", 14)
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    pad.add_child(box)
    var t := _label(title, 42, Color.WHITE)
    t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(t)
    var d := _label(text, 19, Color(1, 1, 1, 0.85))
    d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(d)
    return b

# ---------------------------------------------------------------- toetsen instellen
# Overzicht van alle acties met twee toetsen en een controllerknop. Klik op een vakje en
# druk op de nieuwe toets of knop (Esc = annuleren, Backspace = leegmaken). Een toets of
# knop die al bij een andere actie hoorde, gaat daar weg. Opgeslagen via Game (controls.gd).
const Controls = preload("res://scripts/controls.gd")
var _rebind: Array = []          # [actie, vakje ("k0", "k1", "p"), knop] terwijl we wachten
var _keys_rows := {}             # actie -> [knop k0, knop k1, knop p]
var _keys_note: Label            # melding als een toets ergens anders weggehaald is

func _open_keys() -> void:
    _close_mode()
    mode_layer = Control.new()
    mode_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(mode_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.06, 0.07, 0.09, 1.0)
    dim.position = Vector2(-3000, -3000)
    dim.size = Vector2(7280, 6720)
    mode_layer.add_child(dim)
    var hand: bool = Game.handheld()
    var title := _label("CONTROLLER" if hand else "TOETSEN EN CONTROLLER", 36, Color("f3df68"))
    title.position = Vector2(0, 40)
    title.size = Vector2(1280, 50)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mode_layer.add_child(title)
    var pad_state := "Controller gevonden. In het menu: stick = kiezen, A = tikken, B = terug, LB/RB = ander tabblad." if Controls.has_pad() else "Geen controller gevonden (sluit er een aan en druk op een knop)."
    var how := "Tik op een vakje en druk op de nieuwe knop van de controller." if hand else "Klik op een vakje en druk op de nieuwe toets of knop. Esc = annuleren, Backspace = leegmaken."
    var hint := _label(how + "\n" + pad_state, 16, Color("9aa3ab"))
    hint.position = Vector2(0, 92)
    hint.size = Vector2(1280, 44)
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mode_layer.add_child(hint)
    var cols := [["Actie", 170.0], ["Controller", 940.0]] if hand else [["Actie", 170.0], ["Toets", 500.0], ["Tweede toets", 720.0], ["Controller", 940.0]]
    for c in cols:
        var h := _label(String(c[0]), 18, Color("f3df68"))
        h.position = Vector2(float(c[1]), 148)
        mode_layer.add_child(h)
    _keys_rows.clear()
    var y := 180.0
    var first: Button = null
    for a in Controls.ACTIONS:
        var id: String = a[0]
        var l := _label(String(a[1]), 20, Color("e6e8ea"))
        l.position = Vector2(170, y + 6)
        mode_layer.add_child(l)
        var row: Array = []
        for slot in [["k0", 500.0, 205.0], ["k1", 720.0, 205.0], ["p", 940.0, 200.0]]:
            var b := Button.new()
            b.add_theme_font_size_override("font_size", 17)
            b.position = Vector2(float(slot[1]), y)
            b.size = Vector2(float(slot[2]), 38)
            b.clip_text = true
            b.visible = slot[0] == "p" or not hand
            var sl: String = slot[0]
            b.pressed.connect(func(): _start_rebind(id, sl, b))
            mode_layer.add_child(b)
            row.append(b)
            if first == null and b.visible:
                first = b
        _keys_rows[id] = row
        y += 46.0
    _keys_note = _label("", 17, Color("f3a45a"))
    _keys_note.position = Vector2(0, y - 2)
    _keys_note.size = Vector2(1280, 24)
    _keys_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mode_layer.add_child(_keys_note)
    var reset := Button.new()
    reset.text = "Standaard terug"
    reset.add_theme_font_size_override("font_size", 20)
    reset.position = Vector2(400, y + 28)
    reset.size = Vector2(220, 50)
    reset.pressed.connect(func():
        _rebind = []
        Game.reset_key_bindings()
        _keys_note.text = ""
        _refresh_keys())
    mode_layer.add_child(reset)
    var done := Button.new()
    done.text = "Klaar"
    done.add_theme_font_size_override("font_size", 20)
    done.position = Vector2(660, y + 28)
    done.size = Vector2(220, 50)
    done.pressed.connect(_close_keys)
    mode_layer.add_child(done)
    _refresh_keys()
    if first != null:
        first.call_deferred("grab_focus")

func _close_keys() -> void:
    _rebind = []
    _close_mode()

func _refresh_keys() -> void:
    var keys: Dictionary = Game.key_bindings()
    for id in _keys_rows:
        var k: Array = Controls.key_codes(keys, id)
        var row: Array = _keys_rows[id]
        (row[0] as Button).text = Controls.key_name(int(k[0]))
        (row[1] as Button).text = Controls.key_name(int(k[1]))
        (row[2] as Button).text = Controls.pad_name(Controls.pad_input(keys, id))

func _start_rebind(id: String, slot: String, b: Button) -> void:
    _refresh_keys()
    _rebind = [id, slot, b]
    b.text = "druk op een knop..." if slot == "p" else "druk op een toets..."

# Nieuwe toets of knop vastleggen (aangeroepen vanuit _input zolang _rebind loopt).
func _rebind_input(event: InputEvent) -> bool:
    var id: String = _rebind[0]
    var slot: String = _rebind[1]
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            _rebind = []
            _refresh_keys()
            return true
        if slot == "p":
            if event.keycode in [KEY_BACKSPACE, KEY_DELETE]:
                _save_binding(id, null, "")
            return true
        var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
        if event.keycode in [KEY_BACKSPACE, KEY_DELETE]:
            code = KEY_NONE
        _save_binding(id, code, null)
        return true
    if slot == "p":
        var p := Controls.pad_from_event(event)
        if p != "":
            _save_binding(id, null, p)
            return true
    # een muisklik ernaast of een controllerknop bij een toetsvakje: niets doen
    return event is InputEventJoypadButton or event is InputEventJoypadMotion

func _save_binding(id: String, code, pad) -> void:
    var keys: Dictionary = Game.key_bindings()
    var slot: String = _rebind[1]
    # dezelfde toets of knop weghalen bij andere acties (en dat melden)
    var moved: Array = []
    for a in Controls.ACTIONS:
        var other: String = a[0]
        var k: Array = Controls.key_codes(keys, other)
        var p: String = Controls.pad_input(keys, other)
        var changed := false
        if code != null and int(code) != KEY_NONE:
            for i in 2:
                if int(k[i]) == int(code) and not (other == id and slot == "k%d" % i):
                    k[i] = KEY_NONE
                    changed = true
        if pad != null and pad != "" and p == pad and other != id:
            p = ""
            changed = true
        if changed:
            keys[other] = {"k": k, "p": p}
            if other != id:
                var none_left: bool = int(k[0]) == KEY_NONE and int(k[1]) == KEY_NONE if code != null else p == ""
                moved.append(Controls.label(other) + (" (heeft nu geen %s meer!)" % ("toets" if code != null else "controllerknop") if none_left else ""))
    var mine: Array = Controls.key_codes(keys, id)
    var mine_p: String = Controls.pad_input(keys, id)
    if code != null:
        mine[1 if slot == "k1" else 0] = int(code)
    if pad != null:
        mine_p = String(pad)
    keys[id] = {"k": mine, "p": mine_p}
    for other in keys:
        Game.set_key_binding(other, keys[other]["k"], keys[other]["p"])
    var what: String = (Controls.key_name(int(code)) if code != null else Controls.pad_name(String(pad))) if (code != null and int(code) != KEY_NONE) or (pad != null and pad != "") else ""
    _keys_note.text = ("%s is weggehaald bij: %s" % [what, ", ".join(moved)]) if not moved.is_empty() else ""
    _rebind = []
    _refresh_keys()

func _close_mode() -> void:
    if _push != null:
        _push.button = null
    if mode_layer != null:
        mode_layer.queue_free()
        mode_layer = null
        if first_level != null:
            first_level.grab_focus()

func _profile_page() -> Control:
    var page := Control.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    page.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var y: float = Header.CONTENT_Y
    for i in range(1, Game.SLOTS + 1):
        page.add_child(_slot_card(i, y))
        y += 124.0
    var note := _label("Elk profiel heeft eigen geld, auto's, upgrades, records en medailles. Geluidsinstellingen gelden voor alle profielen.", 15, Color("8d96a0"))
    note.position = Vector2(LIST_X + 4, y + 4)
    page.add_child(note)
    page.add_child(_account_card(y + 44.0))
    return page

# Online account: profielen syncen tussen je apparaten (zie account_sync.gd).
var account_status: Label = null

func _account_card(y: float) -> Control:
    var card := Panel.new()
    card.position = Vector2(LIST_X, y)
    card.size = Vector2(LIST_W, 164)
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("1a2230")
    sb.set_corner_radius_all(8)
    card.add_theme_stylebox_override("panel", sb)
    var head := _label("Online opslaan", 26, Color.WHITE)
    head.position = Vector2(22, 14)
    card.add_child(head)
    account_status = _label("", 18, Color("cfd3d6"))
    account_status.position = Vector2(26, 52)
    card.add_child(account_status)
    var l3 := _label("Al je profielen staan ook online. Op een ander apparaat: log daar ook in met Google, of koppel het met een code.", 15, Color("8d96a0"))
    l3.position = Vector2(26, 80)
    card.add_child(l3)
    var buttons := HBoxContainer.new()
    buttons.position = Vector2(LIST_W - 680, 106)
    buttons.size = Vector2(660, 44)
    buttons.alignment = BoxContainer.ALIGNMENT_END
    buttons.add_theme_constant_override("separation", 10)
    card.add_child(buttons)
    if Game.account.is_off():
        var on := _card_button("Online opslaan aanzetten", func():
            Game.account.turn_on()
            _rebuild_profiles())
        on.custom_minimum_size.x = 270
        buttons.add_child(on)
        _update_account()
        if not Game.account.changed.is_connected(_update_account):
            Game.account.changed.connect(_update_account)
            Game.account.merged.connect(_rebuild_profiles)
        return card
    if not Game.account.google():
        var bg := _card_button("Inloggen met Google", _google_login)
        bg.custom_minimum_size.x = 230
        buttons.add_child(bg)
    var b1 := _card_button("Koppel ander apparaat", _show_link_code)
    b1.custom_minimum_size.x = 230
    buttons.add_child(b1)
    var b2 := _card_button("Code invoeren", _ask_link_code)
    b2.custom_minimum_size.x = 170
    buttons.add_child(b2)
    # links: je eigen gegevens (inzage) en je account wissen
    var own := HBoxContainer.new()
    own.position = Vector2(22, 106)
    own.add_theme_constant_override("separation", 10)
    card.add_child(own)
    var bd := _card_button("Mijn gegevens", _download_data)
    bd.custom_minimum_size.x = 170
    own.add_child(bd)
    var bx := _card_button("Account wissen", _ask_delete_account)
    bx.custom_minimum_size.x = 170
    own.add_child(bx)
    _update_account()
    if not Game.account.changed.is_connected(_update_account):
        Game.account.changed.connect(_update_account)
        Game.account.merged.connect(_rebuild_profiles)
    return card

func _update_account() -> void:
    if account_status == null or not is_instance_valid(account_status):
        return
    var a: Node = Game.account
    if not a.enabled:
        account_status.text = "Uit (testversie)"
        return
    if a.is_off():
        account_status.text = "Staat uit (je online account is gewist)"
        return
    var t: String = a.status if a.status != "" else "Nog niet gesynchroniseerd"
    if a.google():
        t = "Ingelogd met Google   ·   " + t
    if a.account_id() != "":
        t += "   ·   Accountcode: " + a.pretty_id()
    account_status.text = t
    if a.notice != "" and not a.busy and not _dialog_open():
        var n: String = a.notice
        a.notice = ""
        _rebuild_profiles()
        _info("Online opslaan", n)

func _download_data() -> void:
    account_status.text = "Gegevens ophalen..."
    var text: String = await Game.account.export_data()
    _update_account()
    if text == "":
        _info("Mijn gegevens", "Geen verbinding met de server. Probeer het straks opnieuw.")
        return
    var file := "parkstad-racer-gegevens-%s.json" % Game.account.account_id()
    if OS.has_feature("web"):
        JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file, "application/json")
        return
    var path := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(file)
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        _info("Mijn gegevens", "Opslaan mislukt.")
        return
    f.store_string(text)
    f.close()
    _info("Mijn gegevens", "Opgeslagen in:\n" + path)

func _ask_delete_account() -> void:
    var dlg := ConfirmationDialog.new()
    dlg.title = "Online account wissen"
    dlg.dialog_text = "Je online account wordt gewist, op al je gekoppelde apparaten:\nde online voortgang, de koppelingen en de Google-koppeling.\nWat er op dit apparaat staat, blijft hier staan; online opslaan gaat uit.\nDit kan niet ongedaan worden gemaakt."
    dlg.ok_button_text = "Wissen"
    dlg.cancel_button_text = "Annuleren"
    dlg.confirmed.connect(func():
        dlg.queue_free()
        account_status.text = "Wissen..."
        var err: String = await Game.account.delete_account()
        if err != "":
            _update_account()
            _info("Online account wissen", err)
            return
        _info("Online account wissen", "Je online account is gewist. Online opslaan staat uit;\nje kunt het later weer aanzetten."))
    dlg.canceled.connect(dlg.queue_free)
    add_child(dlg)
    dlg.popup_centered()
    dlg.get_cancel_button().grab_focus()

func _google_login() -> void:
    account_status.text = "Naar Google..."
    var err: String = await Game.account.start_google()
    if err != "":
        _update_account()
        _info("Inloggen met Google", err)

# Er kwam iets binnen van een ander apparaat: profielkaarten opnieuw opbouwen.
func _rebuild_profiles() -> void:
    _check_pennings()
    Header.refresh_who(self)
    Header.refresh_cash(self)
    if profile_page == null or _dialog_open():
        return
    # ook de steden: records, medailles en wat vrijgespeeld is kunnen van een ander apparaat komen
    if race_page != null and mode_layer == null:
        var focus := get_viewport().gui_get_focus_owner()
        var had_focus: bool = focus != null and race_page.is_ancestor_of(focus)
        var ridx := race_page.get_index()
        var rvis := race_page.visible
        race_page.queue_free()
        first_level = null
        race_page = _race_page()
        add_child(race_page)
        move_child(race_page, ridx)
        race_page.visible = rvis
        if had_focus and first_level != null:
            first_level.call_deferred("grab_focus")
    var idx := profile_page.get_index()
    var vis := profile_page.visible
    profile_page.queue_free()
    profile_page = _profile_page()
    add_child(profile_page)
    move_child(profile_page, idx)
    profile_page.visible = vis
    if vis and scroll != null:
        _fit_page.call_deferred("profile")

func _dialog_open() -> bool:
    for c in get_children():
        # alleen invulvensters (naam, startnummer, code); een melding mag blijven staan
        if c is ConfirmationDialog and (c as Window).visible:
            return true
    return false

func _info(title: String, text: String) -> void:
    var dlg := AcceptDialog.new()
    dlg.title = title
    dlg.dialog_text = text
    dlg.ok_button_text = "OK"
    dlg.confirmed.connect(dlg.queue_free)
    dlg.canceled.connect(dlg.queue_free)
    add_child(dlg)
    dlg.popup_centered()

func _show_link_code() -> void:
    account_status.text = "Code aanvragen..."
    var code: String = await Game.account.link_code()
    _update_account()
    if code == "":
        _info("Koppelen", "Geen verbinding met de server. Probeer het straks opnieuw.")
        return
    var dlg := AcceptDialog.new()
    dlg.title = "Koppel ander apparaat"
    dlg.ok_button_text = "Klaar"
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 10)
    box.add_child(_label("Kies op je andere apparaat Profiel > Code invoeren en vul in:", 16, Color.WHITE))
    var big := _label("%s %s" % [code.substr(0, 3), code.substr(3)], 54, Color("f3df68"))
    big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(big)
    box.add_child(_label("De code is 10 minuten geldig. Al je profielen komen dan op beide apparaten;\nstaat daar een profiel met dezelfde naam, dan worden ze samengevoegd\n(geld opgeteld, auto's en upgrades blijven).", 15, Color("cfd3d6")))
    dlg.add_child(box)
    dlg.confirmed.connect(dlg.queue_free)
    dlg.canceled.connect(dlg.queue_free)
    add_child(dlg)
    dlg.popup_centered()

func _ask_link_code() -> void:
    var ask := "Koppelcode van je andere apparaat (6 tekens):"
    if PadNav.active:
        _pad_ask(ask, "code", 6, "", func(t: String):
            if t != "":
                _claim(t))
        return
    if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
        var r = JavaScriptBridge.eval("prompt(%s, '')" % JSON.stringify(ask), true)
        if r != null and String(r).strip_edges() != "":
            _claim(String(r))
        return
    var dlg := ConfirmationDialog.new()
    dlg.title = "Code invoeren"
    dlg.ok_button_text = "Koppelen"
    dlg.cancel_button_text = "Annuleren"
    var box := VBoxContainer.new()
    box.add_child(_label(ask, 16, Color.WHITE))
    var edit := LineEdit.new()
    edit.max_length = 7
    edit.custom_minimum_size = Vector2(320, 36)
    box.add_child(edit)
    dlg.add_child(box)
    dlg.register_text_enter(edit)
    dlg.confirmed.connect(func():
        dlg.queue_free()
        _claim(edit.text))
    dlg.canceled.connect(dlg.queue_free)
    add_child(dlg)
    dlg.popup_centered()
    edit.grab_focus()

func _claim(code: String) -> void:
    account_status.text = "Koppelen..."
    var err: String = await Game.account.claim(code)
    if err != "":
        _update_account()
        _info("Koppelen mislukt", err.substr(0, 1).to_upper() + err.substr(1))
        return
    _rebuild_profiles()
    _info("Gekoppeld", "Dit apparaat is gekoppeld. Je profielen zijn samengevoegd.")

func _slot_card(i: int, y: float) -> Control:
    var active: bool = Game.slot_exists(i) and i == Game.slot
    var card := Panel.new()
    card.position = Vector2(LIST_X, y)
    card.size = Vector2(LIST_W, 112)
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color("1a2230")
    sb.set_corner_radius_all(8)
    if active:
        sb.border_color = Color("f3df68")
        sb.set_border_width_all(3)
    card.add_theme_stylebox_override("panel", sb)
    var buttons := HBoxContainer.new()
    buttons.position = Vector2(LIST_W - 820, 34)
    buttons.size = Vector2(800, 44)
    buttons.alignment = BoxContainer.ALIGNMENT_END
    buttons.add_theme_constant_override("separation", 10)
    card.add_child(buttons)
    if not Game.slot_exists(i):
        var empty := _label("%d.  Leeg" % i, 26, Color("6f7880"))
        empty.position = Vector2(22, 36)
        card.add_child(empty)
        buttons.add_child(_card_button("Nieuw profiel", func(): _ask_name(i, true)))
        return card
    var info: Dictionary = Game.slot_info(i)
    var head := HBoxContainer.new()
    head.position = Vector2(22, 14)
    head.add_theme_constant_override("separation", 14)
    card.add_child(head)
    head.add_child(_label("%d.  %s" % [i, info["name"]], 26, Color("f3df68") if active else Color.WHITE))
    # startnummer zoals op de auto: zwart cijfer in een wit rondje
    var num := _label(str(Game.race_number(i)), 18, Color("15181c"))
    var nsb := StyleBoxFlat.new()
    nsb.bg_color = Color("f4f4ee")
    nsb.set_corner_radius_all(16)
    nsb.content_margin_left = 9
    nsb.content_margin_right = 9
    num.add_theme_stylebox_override("normal", nsb)
    num.custom_minimum_size = Vector2(32, 32)
    num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    head.add_child(num)
    if active:
        var tag := _label("IN GEBRUIK", 15, Color("101722"))
        var tsb := StyleBoxFlat.new()
        tsb.bg_color = Color("f3df68")
        tsb.set_corner_radius_all(4)
        tsb.content_margin_left = 8
        tsb.content_margin_right = 8
        tag.add_theme_stylebox_override("normal", tsb)
        tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        head.add_child(tag)
    var line := "%s     %d goud   %d zilver   %d brons" % [Game.format_money(int(info["money"])), info["gold"], info["silver"], info["bronze"]]
    var l2 := _label(line, 18, Color("cfd3d6"))
    l2.position = Vector2(26, 52)
    card.add_child(l2)
    var where := "anoniem" if Game.board_anon(i) else "met naam"
    if not Game.board_anon(i) and Game.account.name_blocked(i):
        where = "anoniem (deze naam mag er niet in)"
    var l3 := _label("Laatst gespeeld: %s     ·     Online ranglijst: %s" % [_date(int(info["last"])), where], 15, Color("8d96a0"))
    l3.position = Vector2(26, 80)
    card.add_child(l3)
    if not active:
        buttons.add_child(_card_button("Kies", func():
            Game.select_slot(i)
            _reload()))
    buttons.add_child(_card_button("Hernoem", func(): _ask_name(i, false)))
    buttons.add_child(_card_button("Startnummer", func(): _ask_number(i)))
    var anon := _card_button("Ranglijst: " + ("anoniem" if Game.board_anon(i) else "met naam"), func():
        Game.set_board_anon(not Game.board_anon(i), i)
        _rebuild_profiles())
    anon.custom_minimum_size.x = 230
    buttons.add_child(anon)
    buttons.add_child(_card_button("Wis", func(): _ask_delete(i)))
    return card

func _card_button(text: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(130, 44)
    b.add_theme_font_size_override("font_size", 18)
    b.pressed.connect(func():
        Sfx.play(self, "click", -8.0)
        action.call())
    return b

func _date(unix: int) -> String:
    if unix <= 0:
        return "-"
    var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
    var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix + bias * 60)
    return "%02d-%02d-%d  %02d:%02d" % [d["day"], d["month"], d["year"], d["hour"], d["minute"]]

func _reload_if_open() -> void:
    if is_inside_tree():
        get_tree().reload_current_scene()

func _reload() -> void:
    if not is_inside_tree():
        return
    Game.menu_tab = "profile"
    get_tree().reload_current_scene()

# Naam vragen voor een nieuw profiel (is_new) of om te hernoemen.
func _ask_name(i: int, is_new: bool) -> void:
    if PadNav.active:
        _pad_ask("Naam voor het nieuwe profiel" if is_new else "Nieuwe naam voor dit profiel", "tekst", 16, "" if is_new else Game.profile_name(i), func(t: String):
            if is_new:
                Game.create_slot(i, t)
            else:
                Game.rename_slot(i, t)
            _reload())
        return
    # Op de telefoon (web) het venstertje van de browser zelf: dan komt het toetsenbord
    # gewoon tevoorschijn (in het spel zelf deed iOS dat niet).
    if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
        var ask: String = "Naam voor het nieuwe profiel (max. 16 tekens):" if is_new else "Nieuwe naam voor dit profiel (max. 16 tekens):"
        var cur: String = "" if is_new else Game.profile_name(i)
        var r = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(ask), JSON.stringify(cur)], true)
        if r == null:
            return
        var nm: String = String(r).strip_edges().left(16)
        if is_new:
            Game.create_slot(i, nm)
        else:
            Game.rename_slot(i, nm)
        _reload()
        return
    var dlg := ConfirmationDialog.new()
    dlg.title = "Nieuw profiel" if is_new else "Profiel hernoemen"
    dlg.ok_button_text = "Maak profiel" if is_new else "Opslaan"
    dlg.cancel_button_text = "Annuleren"
    var box := VBoxContainer.new()
    box.add_child(_label("Naam (max. 16 tekens):", 16, Color.WHITE))
    var edit := LineEdit.new()
    edit.max_length = 16
    edit.custom_minimum_size = Vector2(320, 36)
    edit.text = "" if is_new else Game.profile_name(i)
    edit.placeholder_text = "Speler %d" % i
    box.add_child(edit)
    dlg.add_child(box)
    dlg.register_text_enter(edit)
    var ok := func():
        if is_new:
            Game.create_slot(i, edit.text)
        else:
            Game.rename_slot(i, edit.text)
        _reload()
    dlg.confirmed.connect(ok)
    dlg.canceled.connect(dlg.queue_free)
    add_child(dlg)
    dlg.popup_centered()
    edit.grab_focus()
    edit.select_all()

# Eigen startnummer kiezen (0-99), staat op de deuren en het dak van je auto.
func _ask_number(i: int) -> void:
    var save := func(text: String) -> void:
        var t := text.strip_edges()
        if t.is_valid_int() and int(t) >= 0 and int(t) <= 99:
            Game.set_race_number(int(t), i)
            _reload()
    var ask := "Startnummer op je auto (0 t/m 99):"
    if PadNav.active:
        _pad_ask(ask, "cijfers", 2, str(Game.race_number(i)), save)
        return
    if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
        var r = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(ask), JSON.stringify(str(Game.race_number(i)))], true)
        if r != null:
            save.call(String(r))
        return
    var dlg := ConfirmationDialog.new()
    dlg.title = "Startnummer"
    dlg.ok_button_text = "Opslaan"
    dlg.cancel_button_text = "Annuleren"
    var box := VBoxContainer.new()
    box.add_child(_label(ask, 16, Color.WHITE))
    var edit := LineEdit.new()
    edit.max_length = 2
    edit.custom_minimum_size = Vector2(320, 36)
    edit.text = str(Game.race_number(i))
    edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
    # alleen cijfers
    edit.text_changed.connect(func(t: String):
        var d := ""
        for ch in t:
            if ch >= "0" and ch <= "9":
                d += ch
        if d != t:
            edit.text = d
            edit.caret_column = d.length())
    box.add_child(edit)
    dlg.add_child(box)
    dlg.register_text_enter(edit)
    dlg.confirmed.connect(func(): save.call(edit.text))
    dlg.canceled.connect(dlg.queue_free)
    add_child(dlg)
    dlg.popup_centered()
    edit.grab_focus()
    edit.select_all()

func _ask_delete(i: int) -> void:
    var dlg := ConfirmationDialog.new()
    dlg.title = "Profiel wissen"
    dlg.dialog_text = "Weet je zeker dat je profiel \"%s\" wilt wissen?\nAl het geld, de auto's, records en medailles van dit profiel\nworden verwijderd. Dit kan niet ongedaan worden gemaakt." % Game.profile_name(i)
    dlg.ok_button_text = "Wissen"
    dlg.cancel_button_text = "Annuleren"
    dlg.confirmed.connect(func():
        Game.delete_slot(i)
        _reload())
    dlg.canceled.connect(dlg.queue_free)
    add_child(dlg)
    dlg.popup_centered()
    dlg.get_cancel_button().grab_focus()   # Enter = annuleren, niet per ongeluk wissen

func _settings_page() -> Control:
    var page := Control.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    page.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var head := _label("Geluid", 26, Color("f3df68"))
    head.position = Vector2(LIST_X, Header.CONTENT_Y)
    page.add_child(head)
    var y: float = Header.CONTENT_Y + 56.0
    for bus in Game.AUDIO_BUSES:
        var l := _label(String(Game.AUDIO_BUSES[bus]), 20, Color("cfd3d6"))
        l.position = Vector2(LIST_X, y)
        page.add_child(l)
        var pct := _label("", 20, Color.WHITE)
        pct.position = Vector2(LIST_X + 640, y)
        page.add_child(pct)
        var sl := HSlider.new()
        sl.position = Vector2(LIST_X + 220, y + 4)
        sl.size = Vector2(400, 24)
        sl.min_value = 0.0
        sl.max_value = 1.0
        sl.step = 0.05
        sl.value = Game.volume(bus)
        pct.text = "%d%%" % roundi(sl.value * 100.0)
        var b: String = String(bus)
        sl.value_changed.connect(func(v: float):
            Game.set_volume(b, v)
            pct.text = "%d%%" % roundi(v * 100.0)
            if b == "SFX":
                Sfx.play(self, "click", -4.0))
        page.add_child(sl)
        y += 52.0
    var head2 := _label("Besturing", 26, Color("f3df68"))
    head2.position = Vector2(LIST_X, y + 30.0)
    page.add_child(head2)
    var hand: bool = Game.handheld()
    var keys_btn := Button.new()
    keys_btn.text = "Controller instellen" if hand else "Toetsen en controller instellen"
    # op de telefoon alleen als er een controller is (die kun je ook aan een telefoon koppelen)
    keys_btn.visible = not hand or Controls.has_pad()
    Input.joy_connection_changed.connect(func(_d, _c):
        if is_instance_valid(keys_btn):
            keys_btn.visible = not hand or Controls.has_pad())
    keys_btn.add_theme_font_size_override("font_size", 18)
    keys_btn.position = Vector2(LIST_X + 220, y + 26.0)
    keys_btn.custom_minimum_size = Vector2(520, 40)
    keys_btn.pressed.connect(_open_keys)
    page.add_child(keys_btn)
    var tl := _label("Aanraakknoppen", 20, Color("cfd3d6"))
    tl.position = Vector2(LIST_X, y + 86.0)
    tl.visible = hand
    page.add_child(tl)
    var opt := OptionButton.new()
    opt.visible = hand
    opt.position = Vector2(LIST_X + 220, y + 80.0)
    opt.custom_minimum_size = Vector2(520, 40)
    opt.add_theme_font_size_override("font_size", 18)
    var modes := [["auto", "Automatisch (alleen op touchscreen)"], ["on", "Altijd aan"], ["off", "Uit"]]
    for m in modes:
        opt.add_item(String(m[1]))
        if m[0] == Game.touch_mode():
            opt.select(opt.item_count - 1)
    opt.item_selected.connect(func(idx: int): Game.set_touch_mode(String(modes[idx][0])))
    page.add_child(opt)
    var sl2 := _label("Soort besturing", 20, Color("cfd3d6"))
    sl2.position = Vector2(LIST_X, y + 138.0)
    sl2.visible = hand
    page.add_child(sl2)
    var opt2 := OptionButton.new()
    opt2.visible = hand
    opt2.position = Vector2(LIST_X + 220, y + 132.0)
    opt2.custom_minimum_size = Vector2(520, 40)
    opt2.add_theme_font_size_override("font_size", 18)
    var schemes := [["tap", "Pijltjes: links sturen, rechts remmen (auto-gas)"], ["tilt", "Kantelen: telefoon als stuur (auto-gas)"], ["stick", "Joystick + knoppen"]]
    for m in schemes:
        opt2.add_item(String(m[1]))
        if m[0] == Game.touch_scheme():
            opt2.select(opt2.item_count - 1)
    opt2.item_selected.connect(func(idx: int): Game.set_touch_scheme(String(schemes[idx][0])))
    page.add_child(opt2)
    var inv := CheckBox.new()
    inv.text = "Kantelen omkeren (als sturen de verkeerde kant op gaat)"
    inv.add_theme_font_size_override("font_size", 17)
    inv.position = Vector2(LIST_X + 220, y + 184.0)
    _checkbox_look(inv)
    inv.button_pressed = Game.tilt_inverted()
    inv.toggled.connect(func(on: bool): Game.set_tilt_inverted(on))
    inv.visible = hand
    # pc/Mac: geen schermknoppen, dus Moeilijkheid en Politie schuiven omhoog
    var dy: float = 0.0 if hand else -156.0
    page.add_child(inv)
    var dl := _label("Moeilijkheid", 20, Color("cfd3d6"))
    dl.position = Vector2(LIST_X, y + 242.0 + dy)
    page.add_child(dl)
    var opt3 := OptionButton.new()
    opt3.position = Vector2(LIST_X + 220, y + 236.0 + dy)
    opt3.custom_minimum_size = Vector2(520, 40)
    opt3.add_theme_font_size_override("font_size", 18)
    var diffs := ["Makkelijk: tragere tegenstanders", "Normaal", "Moeilijk: snellere tegenstanders"]
    for d in diffs:
        opt3.add_item(d)
    opt3.select(Game.difficulty())
    opt3.item_selected.connect(func(idx: int):
        Game.set_difficulty(idx)
        Header.refresh_who(self))
    page.add_child(opt3)
    var pol := CheckBox.new()
    pol.text = "Politie inschakelen"
    pol.add_theme_font_size_override("font_size", 17)
    _checkbox_look(pol)
    pol.position = Vector2(LIST_X + 220, y + 284.0 + dy)
    pol.button_pressed = Game.police_enabled()
    pol.toggled.connect(func(on: bool): Game.set_police_enabled(on))
    page.add_child(pol)
    # Beeld: rechts naast Geluid (daar is ruimte)
    var gh := _label("Beeld", 26, Color("f3df68"))
    gh.position = Vector2(860, Header.CONTENT_Y)
    page.add_child(gh)
    var opt4 := OptionButton.new()
    opt4.position = Vector2(860, Header.CONTENT_Y + 50.0)
    opt4.custom_minimum_size = Vector2(360, 40)
    opt4.add_theme_font_size_override("font_size", 18)
    var gfx := [["auto", "Automatisch"], ["high", "Mooi"], ["low", "Gemiddeld"], ["fast", "Snel"]]
    for m in gfx:
        opt4.add_item(String(m[1]))
        if m[0] == Game.graphics_mode():
            opt4.select(opt4.item_count - 1)
    opt4.item_selected.connect(func(idx: int): Game.set_graphics_mode(String(gfx[idx][0])))
    page.add_child(opt4)
    var gt := _label("Snel: soepeler op een eenvoudige telefoon,\nzonder schaduwen.", 15, Color("9aa3ab"))
    gt.position = Vector2(860, Header.CONTENT_Y + 100.0)
    page.add_child(gt)
    # camerastandpunt (ook te wisselen in het pauzemenu)
    var ch := _label("Camera", 20, Color("cfd3d6"))
    ch.position = Vector2(860, Header.CONTENT_Y + 190.0)
    page.add_child(ch)
    var opt5 := OptionButton.new()
    opt5.position = Vector2(860, Header.CONTENT_Y + 222.0)
    opt5.custom_minimum_size = Vector2(360, 40)
    opt5.add_theme_font_size_override("font_size", 18)
    for c in Game.CAMERA_VIEWS:
        opt5.add_item(String(c[1]))
        if c[0] == Game.camera_view():
            opt5.select(opt5.item_count - 1)
    opt5.item_selected.connect(func(idx: int): Game.set_camera_view(String(Game.CAMERA_VIEWS[idx][0])))
    page.add_child(opt5)
    # achteruitkijkspiegel bovenin het scherm
    var mir := CheckBox.new()
    mir.text = "Spiegel"
    mir.add_theme_font_size_override("font_size", 17)
    _checkbox_look(mir)
    mir.position = Vector2(1080, Header.CONTENT_Y + 280.0)
    mir.button_pressed = Game.rear_mirror()
    mir.toggled.connect(func(on: bool): Game.set_rear_mirror(on))
    page.add_child(mir)
    # batterij sparen: 30 beeldjes per seconde en geen schaduwen
    var bat := CheckBox.new()
    bat.text = "Batterij sparen"
    bat.add_theme_font_size_override("font_size", 17)
    _checkbox_look(bat)
    bat.position = Vector2(860, Header.CONTENT_Y + 280.0)
    bat.button_pressed = Game.battery_saver()
    bat.toggled.connect(func(on: bool): Game.set_battery_saver(on))
    page.add_child(bat)
    var bt := _label("30 beeldjes per seconde en geen schaduwen:
de telefoon blijft koeler en gaat langer mee.", 16, Color("9aa3ab"))
    bt.position = Vector2(860, Header.CONTENT_Y + 320.0)
    page.add_child(bt)
    # iPhone/iPad in de browser: uitleg om het spel op het beginscherm te zetten
    # (die komt ook vanzelf, zie html/head_include in export_presets.cfg)
    # Android (Chrome e.d.): de knop opent meteen de installatievraag van de browser
    if _js_true("window.parkstadCanInstallApp && window.parkstadCanInstallApp()"):
        var ih := _label("App", 20, Color("cfd3d6"))
        ih.position = Vector2(860, Header.CONTENT_Y + 390.0)
        page.add_child(ih)
        var ib := _card_button("Installeer Parkstad Racer als app", func():
            JavaScriptBridge.eval("window.parkstadInstallApp && window.parkstadInstallApp()", true))
        ib.position = Vector2(860, Header.CONTENT_Y + 422.0)
        ib.custom_minimum_size = Vector2(360, 44)
        ib.add_theme_font_size_override("font_size", 16)
        page.add_child(ib)
    elif _js_true("window.parkstadCanInstall && window.parkstadCanInstall()"):
        var ah := _label("Beginscherm", 20, Color("cfd3d6"))
        ah.position = Vector2(860, Header.CONTENT_Y + 390.0)
        page.add_child(ah)
        var ab := _card_button("Zo zet je het spel op je beginscherm", func():
            JavaScriptBridge.eval("window.parkstadShowInstall && window.parkstadShowInstall()", true))
        ab.position = Vector2(860, Header.CONTENT_Y + 422.0)
        ab.custom_minimum_size = Vector2(360, 44)
        ab.add_theme_font_size_override("font_size", 16)
        page.add_child(ab)
    # webversie: een probleemrapport sturen (technische gegevens, zie export_presets.cfg)
    if OS.has_feature("web"):
        var rh := _label("Probleem?", 20, Color("cfd3d6"))
        rh.position = Vector2(860, Header.CONTENT_Y + 490.0)
        page.add_child(rh)
        var rb := _card_button("Stuur een probleemrapport", func(): pass)
        rb.pressed.connect(_send_report.bind(rb))
        rb.position = Vector2(860, Header.CONTENT_Y + 522.0)
        rb.custom_minimum_size = Vector2(360, 44)
        rb.add_theme_font_size_override("font_size", 16)
        page.add_child(rb)
        var rt := _label("Stuurt alleen technische gegevens mee (browser,\ngrafische chip, foutmeldingen), geen naam.", 14, Color("9aa3ab"))
        rt.position = Vector2(860, Header.CONTENT_Y + 572.0)
        page.add_child(rt)
    return page

func _send_report(btn: Button) -> void:
    if PadNav.active:
        _pad_ask("Wat ging er mis? (mag ook leeg)", "tekst", 60, "", _report.bind(btn))
        return
    var r = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify("Wat ging er mis? (mag ook leeg)"), JSON.stringify("")], true)
    if r == null:
        return
    _report(String(r), btn)

func _report(t: String, btn: Button) -> void:
    JavaScriptBridge.eval("window.parkstadReport && window.parkstadReport(%s)" % JSON.stringify(t.substr(0, 500)), true)
    btn.text = "Verstuurd, dank je!"
    btn.disabled = true


# Vraag iets aan de webpagina; de browser geeft ja/nee terug als 0/1 (of niets).
func _js_true(expr: String) -> bool:
    if not OS.has_feature("web"):
        return false
    var r = JavaScriptBridge.eval("(%s) ? 1 : 0" % expr, true)
    return r != null and typeof(r) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL] and int(r) == 1

func _help_page() -> Control:
    var page := Control.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    page.mouse_filter = Control.MOUSE_FILTER_IGNORE
    # (de besturing staat bij Instellingen > Toetsen en controller / Besturing)
    var cols := [
        ["De race", "Top 3 = medaille. Finale vrij: win 4 steden of rij 4x tijdritgoud.\n\nRij langs alle checkpoints, op volgorde. Ze staan vlak voor de bezienswaardigheden.\n\nStrafseconden komen bij je eindtijd: een fietser, scooter of motorrijder raken kost de eerste keer 5 s, daarna 10 s; aangehouden worden 5 s.\n\nVlak achter een andere auto rijd je harder (slipstream).\n\nVrij rijden: zonder klok en tegenstanders, met 7 doelen per stad (lijst in het pauzemenu). Alles gehaald: een gouden ster en een speciale lakkleur.\n\nUitdaging van de dag (onder de borden): elke dag een andere stad, auto en draai, met een eigen ranglijst.\n\nNiveau, besturing en camera kies je bij Instellingen. Telefoon warm? Zet daar Batterij sparen aan."],
        ["Politie", "Geflitst (niet op Makkelijk) of een fietser, scooter of motorrijder aangereden? Dan komt de politie achter je aan.\n\nZet hij je klem tot je bijna stilstaat: aangehouden: boete en 5 strafseconden.\n\nRaak je hem kwijt: ontsnapt, bonus.\n\nRijd je te roekeloos (door rood, aanrijdingen), dan staakt de meldkamer de achtervolging: geen bonus.\n\nPolitie uitzetten kan bij Instellingen."],
        ["Tijdrit en ranglijst", "Tik op een stad > Tijdrit: één ronde, alleen jij tegen de klok, zonder tegenstanders, verkeer, fietsers of politie. Iedereen rijdt in dezelfde John Hatchback zonder upgrades, dus alleen je rijden telt.\n\nBij elk checkpoint zie je je tussentijd tegen de speler direct boven je in de ranglijst (of je eigen record): groen is sneller, rood langzamer.\n\nDe online ranglijst (tab Ranglijst) heeft per stad een lijst voor tijdritten en een voor races (met je eigen auto; achter de naam staan niveau en auto), aller tijden en per week. Daar kies je ook of je er anoniem of met je naam in staat.\n\nKampioen van de maand: 1 punt per dag dat je de daguitdaging rijdt, plus 1 voor elke speler die je verslaat. Je beste 20 dagen tellen."],
        ["Geld en garage", "Mijnpenningen: verzamelprijzen voor alles wat je rijdt, met vier rangen. Tik bovenin op Penningen.\n\nPrijzengeld per plaats: meer in latere steden en op Moeilijk.\n\nFlitspaal omver: geld. Door rood: kleine bonus. Niemand geraakt en niet aangehouden: bonus Netjes gereden.\n\nIn de garage: auto's, upgrades en lak. Je startnummer kies je bij Profiel."],
    ]
    help_box = VBoxContainer.new()
    help_box.position = Vector2(LIST_X, Header.CONTENT_Y)
    help_box.size = Vector2(LIST_W, 0)
    help_box.add_theme_constant_override("separation", 36)
    help_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    page.add_child(help_box)
    # twee kolommen, twee rijen: past op het scherm, en naar beneden scrollen kan
    var row := GridContainer.new()
    row.columns = 2
    row.add_theme_constant_override("h_separation", 60)
    row.add_theme_constant_override("v_separation", 36)
    help_box.add_child(row)
    var w := (LIST_W - 60.0) / 2.0
    for c in cols:
        var col := VBoxContainer.new()
        col.custom_minimum_size = Vector2(w, 0)
        col.add_theme_constant_override("separation", 12)
        row.add_child(col)
        col.add_child(_label(String(c[0]), 26, Color("f3df68")))
        var body := _label(String(c[1]), 18, Color("cfd3d6"))
        body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        body.custom_minimum_size = Vector2(w, 0)
        col.add_child(body)
    var credit := _label("Motorgeluid: \"rally car idle loop\" via Pixabay (freesound_community), Pixabay-licentie.\nStoomtrein: \"Steam Train Locomotive\" door MeijstroAudio (freesound.org/s/371885, CC BY 4.0).\nStoomfluit: \"Steam train whistles; pulls out\" door craigsmith (freesound.org/s/675313, CC0).\nAWACS: \"airplane pass\" via Pixabay (freesound_community).\nAuto's in het verkeer: Car Kit door Kenney (kenney.nl, CC0).\nOverige geluiden en muziek zijn in code gemaakt.\n\nIn de browser stuurt het spel anonieme statistieken (welk level, hoe de race afliep, soort apparaat) met een willekeurig apparaatnummer; geen naam. Je voortgang staat ook online (Profiel > Online opslaan), je beste tijden in de online ranglijst (met profielnaam of anoniem).\nPrivacy: cliffwings.nl/parkstad-racer/privacy", 14, Color("8d96a0"))
    credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    credit.custom_minimum_size = Vector2(LIST_W, 0)
    help_box.add_child(credit)
    return page

func _input(event: InputEvent) -> void:
    if not _rebind.is_empty():
        if _rebind_input(event):
            get_viewport().set_input_as_handled()
        return
    if mode_layer != null and event.is_action_pressed("ui_cancel"):
        _close_mode()
        get_viewport().set_input_as_handled()
        return
    # vijf keer snel op T, of (op telefoon/tablet) vijf keer snel op de titel tikken
    var tap := false
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
        tap = true
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        var local: Vector2 = (make_input_local(event) as InputEventMouseButton).position
        tap = TITLE_RECT.has_point(local)
    if tap:
        var now: float = Time.get_ticks_msec() / 1000.0
        t_presses.append(now)
        while t_presses.size() > 0 and now - t_presses[0] > 3.0:
            t_presses.pop_front()
        if t_presses.size() >= 5:
            t_presses.clear()
            var on: bool = not Game.test_mode()
            Game.set_test_mode(on)
            toast.text = "Testmodus aan: alle levels vrij" if on else "Testmodus uit"
            get_viewport().set_input_as_handled()
            await get_tree().create_timer(1.2).timeout
            _reload_if_open()

# Duidelijke vinkjes: uit = lichte rand, aan = geel vlak met donker vinkje.
var _box_off: Texture2D
var _box_on: Texture2D
func _checkbox_look(cb: CheckBox) -> void:
    if _box_off == null:
        _box_off = _box_texture(false)
        _box_on = _box_texture(true)
    for n in ["unchecked", "unchecked_disabled"]:
        cb.add_theme_icon_override(n, _box_off)
    for n in ["checked", "checked_disabled"]:
        cb.add_theme_icon_override(n, _box_on)
    cb.add_theme_constant_override("h_separation", 12)
    cb.add_theme_color_override("font_color", Color("cfd3d6"))
    cb.add_theme_color_override("font_hover_color", Color.WHITE)
    cb.add_theme_color_override("font_pressed_color", Color.WHITE)
    cb.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
    cb.add_theme_color_override("font_focus_color", Color.WHITE)

static func _box_texture(on: bool) -> Texture2D:
    const N := 30
    var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
    img.fill(Color(0, 0, 0, 0))
    var edge := Color("f3df68") if on else Color("cfd3d6")
    var fill := Color("f3df68") if on else Color("1e2938")
    for y in N:
        for x in N:
            var dx: float = maxf(0.0, maxf(5.0 - x, x - (N - 6.0)))
            var dy: float = maxf(0.0, maxf(5.0 - y, y - (N - 6.0)))
            var r: float = sqrt(dx * dx + dy * dy)   # afgeronde hoeken
            if r > 5.5:
                continue
            var border: bool = x < 3 or y < 3 or x >= N - 3 or y >= N - 3 or r > 2.5
            img.set_pixel(x, y, edge if border else fill)
    if on:
        var ink := Color("101722")
        var pts := [Vector2(7, 15), Vector2(12, 21), Vector2(23, 9)]
        for k in range(2):
            var a: Vector2 = pts[k]
            var b: Vector2 = pts[k + 1]
            for t in range(41):
                var p: Vector2 = a.lerp(b, float(t) / 40.0)
                for oy in range(-2, 2):
                    for ox in range(-2, 2):
                        var q := Vector2i(int(p.x) + ox, int(p.y) + oy)
                        if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N:
                            img.set_pixelv(q, ink)
    return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- multiplayer
# Fase 1 van de multiplayer (MULTIPLAYER_PLAN.md): kamer maken of meedoen met een code.
# Daarna kiest iedereen zelf hetzelfde level bij Racen en zie je elkaar als spookauto.
func _together_page() -> Control:
    var page := Control.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    page.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var head := _label("Multiplayer", 26, Color("f3df68"))
    head.position = Vector2(LIST_X, Header.CONTENT_Y)
    page.add_child(head)
    var info := _label("Maak een kamer en geef de code aan je vrienden, of doe mee met hun code. De host " +
        "(wie de kamer maakte) kiest rechts het level, de auto's en of er tegenstanders van de computer " +
        "meedoen, en start de race voor iedereen. De host kiest ook of je tegen elkaar kunt botsen.", 17, Color("cfd3d6"))
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.custom_minimum_size = Vector2(780, 0)
    info.position = Vector2(LIST_X, Header.CONTENT_Y + 46.0)
    info.size = Vector2(780, 0)
    page.add_child(info)
    var y: float = Header.CONTENT_Y + 150.0
    var make := _card_button("Nieuwe kamer", _new_room)
    make.position = Vector2(LIST_X, y)
    make.custom_minimum_size = Vector2(220, 52)
    page.add_child(make)
    together_code = LineEdit.new()
    together_code.placeholder_text = "CODE"
    together_code.max_length = 4
    together_code.custom_minimum_size = Vector2(120, 52)
    together_code.position = Vector2(LIST_X + 250.0, y)
    together_code.add_theme_font_size_override("font_size", 24)
    together_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
    together_code.text_submitted.connect(func(_t): _join_room())
    if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
        # iOS laat bij een tekstveld in het spel geen toetsenbord zien: op het vakje tikken
        # opent het venstertje van de browser (net als bij de profielnaam)
        together_code.focus_mode = Control.FOCUS_NONE
        JavaScriptBridge.eval(CODE_DOM_JS, true)
        _code_dom = true
        together_code.gui_input.connect(func(e: InputEvent):
            # alleen de muisklik (een tik komt ook als muisklik binnen), anders twee keer
            if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
                together_code.accept_event()
                _ask_code())
    page.add_child(together_code)
    var join := _card_button("Meedoen", _join_room)
    join.position = Vector2(LIST_X + 380.0, y)
    join.custom_minimum_size = Vector2(160, 52)
    page.add_child(join)
    together_leave = _card_button("Kamer verlaten", func():
        Game.net().close()
        _refresh_together())
    together_leave.position = Vector2(LIST_X + 570.0, y)
    together_leave.custom_minimum_size = Vector2(190, 52)
    page.add_child(together_leave)
    together_status = _label("", 24, Color.WHITE)
    together_status.position = Vector2(LIST_X, y + 80.0)
    page.add_child(together_status)
    together_players = _label("", 19, Color("cfd3d6"))
    together_players.position = Vector2(LIST_X, y + 124.0)
    page.add_child(together_players)
    # lobby rechts: level, autoregel en starten (alleen de host kan kiezen)
    lobby_box = Control.new()
    lobby_box.position = Vector2(860, Header.CONTENT_Y)
    lobby_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    page.add_child(lobby_box)
    var lh := _label("Race", 26, Color("f3df68"))
    lobby_box.add_child(lh)
    var ll := _label("Level", 18, Color("cfd3d6"))
    ll.position = Vector2(0, 50)
    lobby_box.add_child(ll)
    lobby_level = OptionButton.new()
    lobby_level.position = Vector2(0, 76)
    lobby_level.custom_minimum_size = Vector2(360, 44)
    lobby_level.add_theme_font_size_override("font_size", 18)
    for i in range(Game.LEVELS.size()):
        lobby_level.add_item(String(Game.LEVELS[i]["name"]), i)
        lobby_level.set_item_disabled(i, not Game.is_unlocked(i))
    lobby_level.item_selected.connect(func(idx: int):
        Game.lobby["level"] = lobby_level.get_item_id(idx)
        Game.send_lobby())
    lobby_box.add_child(lobby_level)
    var rl := _label("Auto's", 18, Color("cfd3d6"))
    rl.position = Vector2(0, 132)
    lobby_box.add_child(rl)
    lobby_rule = OptionButton.new()
    lobby_rule.position = Vector2(0, 158)
    lobby_rule.custom_minimum_size = Vector2(360, 44)
    lobby_rule.add_theme_font_size_override("font_size", 18)
    lobby_rule.add_item("Eigen garage (met upgrades)", 0)
    lobby_rule.add_item("Gelijke auto's (John Hatchback)", 1)
    lobby_rule.item_selected.connect(func(idx: int):
        Game.lobby["rule"] = "equal" if idx == 1 else "own"
        Game.send_lobby())
    lobby_box.add_child(lobby_rule)
    var al := _label("Computer-tegenstanders", 18, Color("cfd3d6"))
    al.position = Vector2(0, 214)
    lobby_box.add_child(al)
    lobby_ai = OptionButton.new()
    lobby_ai.position = Vector2(0, 240)
    lobby_ai.custom_minimum_size = Vector2(220, 44)
    lobby_ai.add_theme_font_size_override("font_size", 18)
    for t in ["Geen", "Makkelijk", "Normaal", "Moeilijk"]:
        lobby_ai.add_item(t)
    lobby_ai.item_selected.connect(func(idx: int):
        Game.lobby["ai"] = idx
        Game.send_lobby())
    lobby_box.add_child(lobby_ai)
    # botsen tegen de andere spelers, of door elkaar heen rijden
    var bl := _label("Botsen", 18, Color("cfd3d6"))
    bl.position = Vector2(240, 214)
    lobby_box.add_child(bl)
    lobby_bump = OptionButton.new()
    lobby_bump.position = Vector2(240, 240)
    lobby_bump.custom_minimum_size = Vector2(120, 44)
    lobby_bump.add_theme_font_size_override("font_size", 18)
    lobby_bump.add_item("Aan")
    lobby_bump.add_item("Uit")
    lobby_bump.item_selected.connect(func(idx: int):
        Game.lobby["bump"] = idx == 0
        Game.send_lobby())
    lobby_box.add_child(lobby_bump)
    lobby_start = _card_button("Start de race", func():
        Game.toggle_countdown()
        _refresh_together())
    lobby_start.position = Vector2(0, 312)
    lobby_start.custom_minimum_size = Vector2(360, 56)
    lobby_box.add_child(lobby_start)
    # aftellen voor de start (voor iedereen in de kamer; de host ziet het op de knop)
    lobby_count = _label("", 28, Color("ffd34d"))
    lobby_count.position = Vector2(0, 318)
    lobby_count.custom_minimum_size = Vector2(360, 0)
    lobby_box.add_child(lobby_count)
    # gelijke auto's: iedereen kiest zelf een lakkleur (eigen garage: je eigen auto)
    lobby_paint = Control.new()
    lobby_paint.position = Vector2(0, 380)
    lobby_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lobby_box.add_child(lobby_paint)
    lobby_paint.add_child(_label("Jouw lakkleur", 18, Color("cfd3d6")))
    var row := HBoxContainer.new()
    row.position = Vector2(0, 28)
    row.add_theme_constant_override("separation", 4)
    lobby_paint.add_child(row)
    for c in Game.Catalog.PAINTS:
        var sw := Button.new()
        sw.custom_minimum_size = Vector2(32, 32)
        sw.pressed.connect(func():
            Game.set_mp_paint(c)
            _refresh_paint())
        row.add_child(sw)
        lobby_paint_sw.append([sw, c])
    _refresh_paint()
    lobby_info = _label("", 17, Color("8d96a0"))
    lobby_info.position = Vector2(0, 378)
    lobby_info.custom_minimum_size = Vector2(360, 0)
    lobby_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lobby_box.add_child(lobby_info)
    # bijwerken als er iets verandert in de kamer, en elke seconde (ping)
    var net := Game.net()
    net.welcomed.connect(_refresh_together.unbind(3))
    net.joined.connect(_refresh_together.unbind(2))
    net.left.connect(_refresh_together.unbind(1))
    net.host_changed.connect(_refresh_together.unbind(1))
    net.disconnected.connect(_refresh_together)
    net.message.connect(_on_lobby_message)
    net.room_created.connect(_on_room_created)
    net.failed.connect(_on_net_failed)
    var timer := Timer.new()
    timer.wait_time = 0.25
    timer.autostart = true
    timer.timeout.connect(func():
        if together_page.visible:
            _refresh_together())
    page.add_child(timer)
    return page

# Vakjes van de lakkleur: de gekozen kleur met een witte rand.
func _refresh_paint() -> void:
    var cur: Color = Game.mp_paint()
    for e in lobby_paint_sw:
        var sb := StyleBoxFlat.new()
        sb.bg_color = e[1]
        sb.set_corner_radius_all(4)
        if (e[1] as Color).is_equal_approx(cur):
            sb.border_color = Color.WHITE
            sb.set_border_width_all(3)
        for st in ["normal", "hover", "pressed", "focus"]:
            (e[0] as Button).add_theme_stylebox_override(st, sb)

func _on_lobby_message(_from: int, msg: Dictionary) -> void:
    if String(msg.get("t", "")) == "lobby":
        _refresh_together.call_deferred()

func _on_room_created(code: String) -> void:
    Game.net().join(code, Game.player_name())

func _on_net_failed(reason: String) -> void:
    toast.text = reason
    together_status.text = ""
    _refresh_together()

func _new_room() -> void:
    toast.text = ""
    together_status.text = "Kamer maken..."
    Game.net().new_room()

func _join_room() -> void:
    toast.text = ""
    var code := together_code.text.strip_edges().to_upper()
    # controller: schermtoetsenbord (op de telefoon altijd, daar is het vakje niet te kiezen)
    if PadNav.active and (code.length() != 4 or _code_dom):
        _pad_code()
        return
    # op de telefoon (web) het venstertje van de browser: daar komt het toetsenbord wel
    if code.length() != 4 and OS.has_feature("web") and DisplayServer.is_touchscreen_available():
        _ask_code()
        return
    if code.length() != 4:
        toast.text = "Een kamercode heeft 4 letters."
        return
    _join_code(code)

func _join_code(code: String) -> void:
    together_status.text = "Verbinden met %s..." % code
    Game.net().join(code, Game.player_name())

# Telefoon (web): over het codevakje ligt een onzichtbaar tekstveld van de browser zelf. Tik
# je erop, dan opent iOS/Android meteen het toetsenbord, met hoofdletters aan
# (autocapitalize). Wat je typt komt in het vakje van het spel; bij 4 letters of Enter doe je
# meteen mee. (Een tekstveld van het spel zelf krijgt op iOS geen toetsenbord.)
const CODE_DOM_JS := """(function(){
if (window.parkstadCodeInput) return;
var i = document.createElement('input');
i.type = 'text'; i.setAttribute('autocapitalize', 'characters');
i.setAttribute('autocomplete', 'off'); i.setAttribute('autocorrect', 'off'); i.spellcheck = false;
i.setAttribute('enterkeyhint', 'go');
i.style.cssText = 'position:fixed;display:none;z-index:20;opacity:0.02;font-size:16px;border:0;padding:0;margin:0;background:transparent;color:transparent;caret-color:transparent;outline:none';
window.parkstadCode = {text: '', go: 0, focus: 0};
i.addEventListener('input', function(){
  var v = i.value.toUpperCase().replace(/[^A-Z]/g, '').slice(0, 4);
  i.value = v; window.parkstadCode.text = v;
  if (v.length == 4) { window.parkstadCode.go = 1; i.blur(); }
});
i.addEventListener('keydown', function(e){ if (e.key === 'Enter') { window.parkstadCode.go = 1; i.blur(); } });
// tijdens het typen zichtbaar bovenin (het toetsenbord bedekt het vakje van het spel)
var hidden = i.style.cssText;
var shown = 'position:fixed;display:block;z-index:20;left:50%;top:10px;transform:translateX(-50%);width:220px;height:52px;font-size:30px;font-weight:bold;letter-spacing:8px;text-align:center;border:3px solid #ffd34d;border-radius:10px;background:#111820;color:#ffd34d;caret-color:#ffd34d;outline:none;padding:0;margin:0;box-shadow:0 4px 20px rgba(0,0,0,.6)';
i.placeholder = 'CODE';
i.addEventListener('focus', function(){ window.parkstadCode.focus = 1; window.parkstadCodeBox = [i.style.left, i.style.top, i.style.width, i.style.height]; i.style.cssText = shown; });
i.addEventListener('blur', function(){
  window.parkstadCode.focus = 0;
  var b = window.parkstadCodeBox || ['0px','0px','0px','0px'];
  i.style.cssText = hidden; i.style.left = b[0]; i.style.top = b[1]; i.style.width = b[2]; i.style.height = b[3];
  i.style.display = 'block'; window.scrollTo(0, 0);
});
document.body.appendChild(i);
window.parkstadCodeInput = i;
window.parkstadCodePlace = function(show, fx, fy, fw, fh, text){
  if (!show) { if (document.activeElement === i) i.blur(); i.style.display = 'none'; return; }
  if (document.activeElement === i) return;
  var c = document.querySelector('canvas').getBoundingClientRect();
  i.style.left = (c.left + fx * c.width) + 'px'; i.style.top = (c.top + fy * c.height) + 'px';
  i.style.width = (fw * c.width) + 'px'; i.style.height = (fh * c.height) + 'px';
  if (i.style.display == 'none') { i.value = text; window.parkstadCode.text = text; }
  i.style.display = 'block';
};
})()"""
var _code_dom := false
var _code_place := ""

func _process(_delta: float) -> void:
    _daily_process(_delta)
    if not _code_dom:
        return
    var show: bool = together_page.visible and together_code.is_visible_in_tree() and not Game.in_room() and not _asking_code and mode_layer == null
    var place := "0"
    if show:
        # in schermcoördinaten (ook als de pagina geschaald of gescrold is)
        var xf: Transform2D = together_code.get_global_transform_with_canvas()
        var a: Vector2 = xf * Vector2.ZERO
        var b: Vector2 = xf * together_code.size
        var vs: Vector2 = get_viewport().get_visible_rect().size
        place = "1,%.4f,%.4f,%.4f,%.4f" % [a.x / vs.x, a.y / vs.y, (b.x - a.x) / vs.x, (b.y - a.y) / vs.y]
    if place != _code_place:
        _code_place = place
        if show:
            JavaScriptBridge.eval("window.parkstadCodePlace(true,%s,%s)" % [place.substr(2), JSON.stringify(together_code.text)], true)
        else:
            JavaScriptBridge.eval("window.parkstadCodePlace(false)", true)
    if not show:
        return
    var st = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.parkstadCode)", true)))
    if typeof(st) != TYPE_DICTIONARY:
        return
    var t := String(st.get("text", ""))
    if t != together_code.text:
        together_code.text = t
    if int(st.get("go", 0)) == 1:
        JavaScriptBridge.eval("window.parkstadCode.go = 0", true)
        _join_room()

func _exit_tree() -> void:
    if _code_dom:
        JavaScriptBridge.eval("window.parkstadCodePlace && window.parkstadCodePlace(false)", true)

# Telefoon (web), als het tekstveld van de browser er niet is: code vragen in het venstertje van de browser (daar komt het toetsenbord
# wel) en meteen meedoen.
var _asking_code := false
func _ask_code() -> void:
    if _asking_code:
        return
    _asking_code = true
    var r = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify("Code van de kamer (4 letters):"), JSON.stringify(together_code.text)], true)
    _asking_code = false
    if r == null:
        return
    var code := String(r).strip_edges().to_upper()
    together_code.text = code
    if code.length() == 4:
        _join_room()
    else:
        toast.text = "Een kamercode heeft 4 letters."

func _refresh_together() -> void:
    if together_status == null:
        return
    var net := Game.net()
    together_leave.visible = Game.in_room()
    lobby_box.visible = Game.in_room()
    if Game.in_room():
        var host: bool = net.is_host()
        lobby_level.disabled = not host
        lobby_rule.disabled = not host
        lobby_ai.disabled = not host
        lobby_bump.disabled = not host
        lobby_bump.select(0 if bool(Game.lobby.get("bump", true)) else 1)
        lobby_start.visible = host
        lobby_level.select(lobby_level.get_item_index(int(Game.lobby["level"])))
        lobby_rule.select(1 if String(Game.lobby["rule"]) == "equal" else 0)
        lobby_paint.visible = String(Game.lobby["rule"]) == "equal"
        lobby_info.position.y = 452.0 if lobby_paint.visible else 378.0
        lobby_ai.select(clampi(int(Game.lobby.get("ai", 0)), 0, 3))
        lobby_info.text = ("Iedereen in de kamer start tegelijk. Je verdient prijzengeld, maar geen medailles." if host
            else "De host kiest het level en start de race.")
        var left: float = Game.countdown_left()
        var wait: Array = Game.waiting_for()
        var count := ""
        if left > 0.0:
            count = "Race start over %d..." % ceili(left)
        elif left == 0.0 and not wait.is_empty():
            count = "Wacht op %s..." % ", ".join(wait)
        elif left == 0.0:
            count = "Starten..."
        lobby_start.text = ("Stoppen  (%d)" % ceili(left) if left > 0.0 else "Stoppen") if left >= 0.0 else "Start de race"
        lobby_count.text = count
        lobby_count.visible = not host and count != ""
        if host and count != "":
            lobby_info.text = count
        elif host and left < 0.0 and (not Game.net().away.is_empty() or Game.busy.size() > 0):
            lobby_info.text = "Nog niet iedereen is terug in de kamer. Start je nu, dan wacht de race op wie even weg is (hooguit een minuut) en op wie nog rijdt (hooguit 30 s)."
    if not Game.in_room():
        if not together_status.text.ends_with("..."):
            together_status.text = "Niet in een kamer."
        together_players.text = ""
        return
    together_status.text = "Kamer %s  ·  jij bent speler %d%s  ·  %s" % [net.code, net.my_id,
        " (host)" if net.is_host() else "", "verbinding herstellen..." if net.reconnecting else "ping %d ms" % int(net.rtt_ms)]
    var lines: Array = []
    var ids: Array = net.players.keys()
    ids.sort()
    for id in ids:
        lines.append("%d.  %s%s%s%s" % [id, net.players[id], "  (host)" if id == net.host_id else "",
            "  ·  jij" if id == net.my_id else "", "  ·  even weg" if net.away.has(id) else ("  ·  rijdt nog" if Game.busy.has(id) else "")])
    together_players.text = "\n".join(lines)

func _label(text: String, size: int, color: Color) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l
