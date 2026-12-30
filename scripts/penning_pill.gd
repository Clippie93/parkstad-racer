extends CanvasLayer
# De pil bovenin beeld als je een mijnpenning haalt. Hangt aan Game en blijft dus staan als je
# van scherm wisselt. Tijdens een race of tijdrit wacht hij tot de finish: daar zit de spiegel
# en heb je je ogen op de weg nodig (zie pill_wait in race.gd).
const P = preload("res://scripts/pennings.gd")
const Disc = preload("res://scripts/penning_disc.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fit = preload("res://scripts/screen_fit.gd")

const HOLD := 3.4
const H := 64.0
const MAX_ROW := 2        # meer tegelijk (eerste keer, of een goede race): één pil met het aantal
const AFTER_RACE := 2.2   # eerst even GEWONNEN! kunnen lezen, dan pas de pil eroverheen

var queue: Array = []     # [rang, geheim, kop, tekst, geld, aantal]; aantal 0 = geen penning (lak)
var pill: PanelContainer = null
var _wait := 0.0

func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS

func add(items: Array) -> void:
	queue.append_array(items)

func _process(delta: float) -> void:
	if queue.is_empty() or pill != null:
		return
	var cs := get_tree().current_scene
	if cs == null:
		return
	if cs.has_method("pill_wait") and cs.pill_wait():
		_wait = AFTER_RACE
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_combine()
	_show(queue.pop_front())

# Gewone penningen die samen wachten worden één pil; geheime en de lak houden hun eigen pil.
func _combine() -> void:
	var plain: Array = queue.filter(func(it): return not it[1] and int(it[5]) > 0)
	if plain.size() <= MAX_ROW:
		return
	var top := 0
	var money := 0
	var n := 0
	for it in plain:
		top = maxi(top, int(it[0]))
		money += int(it[4])
		n += int(it[5])
	queue = queue.filter(func(it): return it[1] or int(it[5]) <= 0)
	queue.push_front([top, false, "%d MIJNPENNINGEN VERDIEND" % n, "Bekijk ze in het menu", money, n])

func _show(it: Array) -> void:
	var rank: int = it[0]
	var secret: bool = it[1]
	var col: Color = P.SECRET_COLOR if secret else P.COLORS[rank]
	pill = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("111723")
	sb.set_corner_radius_all(int(H * 0.5))
	sb.set_border_width_all(3)
	sb.border_color = col
	sb.content_margin_left = 8
	sb.content_margin_right = 30
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	pill.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	pill.add_child(row)
	row.add_child(Disc.make(maxi(rank, 1), str(Game.race_number()), H - 14.0, secret))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -4)
	row.add_child(v)
	var text := String(it[3])
	if int(it[4]) > 0:
		text += "   +" + Game.format_money(int(it[4]))
	for ln in [[it[2], 16, col], [text, 20, Color.WHITE]]:
		var l := Label.new()
		l.text = String(ln[0])
		l.add_theme_font_size_override("font_size", int(ln[1]))
		l.add_theme_color_override("font_color", ln[2])
		v.add_child(l)
	add_child(pill)
	pill.reset_size()
	var y: float = Fit.safe().y + 10.0
	pill.position = Vector2((Fit.full().x - pill.size.x) * 0.5, -H - 20.0)
	Sfx.play(self, "checkpoint", -5.0)
	var tw := create_tween()
	tw.tween_property(pill, "position:y", y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(HOLD)
	tw.tween_property(pill, "position:y", -H - 20.0, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		pill.queue_free()
		pill = null)
