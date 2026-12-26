extends Control
# Schermtoetsenbord voor de controller (26-12): namen, startnummer en codes invullen zonder
# toetsenbord. Stick = letter kiezen, A = typen, X = wissen, Y = hoofdletters, Start = klaar,
# B = annuleren (dat doet het menu zelf: dit staat in mode_layer). Een echt toetsenbord en
# tikken werken ook.
signal finished(text: String)

const KEY_W := 84.0
const KEY_H := 56.0
const GAP := 8.0
const YELLOW := Color("f3df68")
const LETTERS := ["qwertyuiop", "asdfghjkl", "zxcvbnm"]

var kind := "tekst"        # tekst, code (letters en cijfers), letters, cijfers
var max_len := 16
var text := ""
var auto_done := false     # klaar zodra alle tekens er staan
var shift := true
var _field: Label
var _count: Label
var _keys: Array = []      # [knop, teken]
var _shift_btn: Button
var _done := false

func setup(title: String, what: String, length: int, start: String, auto := false) -> void:
	kind = what
	max_len = length
	text = start.left(length)
	auto_done = auto
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.1, 0.97)
	dim.position = Vector2(-3000, -3000)
	dim.size = Vector2(7280, 6720)
	add_child(dim)
	_text(title, 24, Color.WHITE, 60.0)
	var box := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("16203a")
	sb.border_color = YELLOW
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	box.add_theme_stylebox_override("panel", sb)
	box.position = Vector2(340, 104)
	box.size = Vector2(600, 68)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_field = _text("", 36, YELLOW, 112.0)
	_count = _text("", 15, Color("8d96a0"), 176.0)
	var rows: Array = []
	if kind != "letters":
		rows.append("1234567890")
	if kind != "cijfers":
		rows.append_array(LETTERS)
	var y := 214.0
	for r: String in rows:
		var x: float = 640.0 - (r.length() * (KEY_W + GAP) - GAP) * 0.5
		for ch in r:
			var b := _key(ch, Vector2(x, y), KEY_W, _type.bind(ch))
			_keys.append([b, ch])
			x += KEY_W + GAP
		y += KEY_H + GAP
	var low: Array = []
	if kind == "tekst":
		low = [["Hoofdletters", 176.0, _toggle], ["-", KEY_W, _type.bind("-")], ["'", KEY_W, _type.bind("'")],
			["Spatie", 268.0, _type.bind(" ")], [".", KEY_W, _type.bind(".")]]
	low.append(["Wissen", 144.0, erase])
	y = _row(low, y)
	_row([["Annuleren", 220.0, _cancel], ["Klaar", 220.0, done]], y + 8.0)
	var hint := "A = kiezen     X = wissen     Start = klaar     B = annuleren"
	if kind == "tekst":
		hint = "A = kiezen     X = wissen     Y = hoofdletters     Start = klaar     B = annuleren"
	_text(hint, 17, Color("9aa3ab"), y + KEY_H + 26.0)
	shift = text == ""
	_refresh()
	(_keys[0 if kind in ["letters", "cijfers"] else 10][0] as Button).call_deferred("grab_focus")

func _row(items: Array, y: float) -> float:
	var w := -GAP
	for it in items:
		w += float(it[1]) + GAP
	var x: float = 640.0 - w * 0.5
	for it in items:
		var b := _key(String(it[0]), Vector2(x, y), float(it[1]), it[2])
		if String(it[0]) == "Hoofdletters":
			_shift_btn = b
		x += float(it[1]) + GAP
	return y + KEY_H + GAP

func _key(label: String, at: Vector2, w: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.position = at
	b.size = Vector2(w, KEY_H)
	b.add_theme_font_size_override("font_size", 26 if label.length() == 1 else 20)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("1d4f9c") if label == "Klaar" else Color("2c3a4e")
		if st == "pressed":
			sb.bg_color = sb.bg_color.lightened(0.2)
		sb.set_corner_radius_all(8)
		if st == "focus":
			sb.draw_center = false
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(action)
	add_child(b)
	return b

func _text(t: String, fs: int, col: Color, y: float) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.position = Vector2(140, y)
	l.size = Vector2(1000, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _type(ch: String) -> void:
	if _done or text.length() >= max_len:
		return
	if kind != "tekst" or shift:
		ch = ch.to_upper()
	text += ch
	# zoals op een telefoon: hoofdletter aan het begin van een woord
	shift = ch == " " or ch == "-"
	_refresh()
	if auto_done and text.length() == max_len:
		done()

func erase() -> void:
	text = text.left(maxi(0, text.length() - 1))
	shift = text == "" or text.ends_with(" ")
	_refresh()

func _toggle() -> void:
	shift = not shift
	_refresh()

func done() -> void:
	if _done:
		return
	_done = true
	finished.emit(text.strip_edges())

func _cancel() -> void:
	var e := InputEventAction.new()     # zelfde weg als B
	e.action = "ui_cancel"
	e.pressed = true
	Input.parse_input_event(e)

func _refresh() -> void:
	_field.text = text + "_" if text.length() < max_len else text
	_count.text = "%d / %d" % [text.length(), max_len]
	for k in _keys:
		(k[0] as Button).text = String(k[1]).to_upper() if shift or kind != "tekst" else String(k[1])
	if _shift_btn != null:
		_shift_btn.add_theme_color_override("font_color", YELLOW if shift else Color("cfd3d6"))
		_shift_btn.add_theme_color_override("font_focus_color", YELLOW if shift else Color("cfd3d6"))

func _allowed(ch: String) -> bool:
	var digit: bool = ch >= "0" and ch <= "9"
	var letter: bool = ch.to_lower() >= "a" and ch.to_lower() <= "z"
	match kind:
		"cijfers": return digit
		"letters": return letter
		"code": return digit or letter
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		if not event.button_index in [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START]:
			return
		get_viewport().set_input_as_handled()     # eerst: na done() bestaat dit venster niet meer
		match event.button_index:
			JOY_BUTTON_X: erase()
			JOY_BUTTON_Y:
				if kind == "tekst":
					_toggle()
			JOY_BUTTON_START: done()
	elif event is InputEventKey and event.pressed:
		if event.keycode in [KEY_BACKSPACE, KEY_ENTER, KEY_KP_ENTER] or event.unicode >= 32:
			get_viewport().set_input_as_handled()
		if event.keycode == KEY_BACKSPACE:
			erase()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			done()
		elif event.unicode >= 32:
			var ch := char(event.unicode)
			if _allowed(ch):
				shift = ch != ch.to_lower()
				_type(ch)
