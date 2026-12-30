extends RefCounted
# Pagina Mijnpenningen in het menu: elke penning met je rang, de stand en wat er voor de
# volgende nodig is. Geheime penningen staan er als ??? tot je ze hebt.
const P = preload("res://scripts/pennings.gd")
const Disc = preload("res://scripts/penning_disc.gd")

const COLS := 4
const GAP := 10.0
const CELL_H := 118.0

static func build(at: Vector2, width: float) -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := _label("MIJNPENNINGEN   %d van %d" % [Game.penning_total(), P.total()], 24, Color("f3df68"))
	head.position = at + Vector2(4, -10)
	page.add_child(head)
	var x: float = at.x + width - 4.0
	for r in range(P.RANKS.size() - 1, 0, -1):
		var l := _label(P.RANKS[r], 16, P.COLORS[r])
		x -= l.get_combined_minimum_size().x
		l.position = Vector2(x, at.y - 3)
		page.add_child(l)
		x -= 16.0
		if r > 1:
			var a := _label(">", 16, Color("8d96a0"))
			a.position = Vector2(x - 2.0, at.y - 3)
			page.add_child(a)
			x -= 10.0
	var w: float = (width - GAP * (COLS - 1)) / COLS
	var i := 0
	for d in P.LIST:
		page.add_child(_cell(d, _pos(at, i, w), w))
		i += 1
	for s in P.SECRETS:
		page.add_child(_secret(s, _pos(at, i, w), w))
		i += 1
	# onderaan: waarvoor je het doet
	var tip := _label("Elke rang geeft geld: € 250, € 500, € 1.000 en € 2.500. Je eerste keer Opzichter: een speciale lak in de garage.", 15, Color("8d96a0"))
	tip.position = _pos(at, i, w) + Vector2(4, -4)
	page.add_child(tip)
	return page

static func _pos(at: Vector2, i: int, w: float) -> Vector2:
	return at + Vector2(float(i % COLS) * (w + GAP), 28.0 + float(i / COLS) * (CELL_H + GAP))

static func _card(pos: Vector2, w: float, col: Color, on: bool) -> Panel:
	var c := Panel.new()
	c.position = pos
	c.size = Vector2(w, CELL_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1a2230")
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = col.darkened(0.25) if on else Color("2a3442")
	c.add_theme_stylebox_override("panel", sb)
	return c

static func _cell(d: Array, pos: Vector2, w: float) -> Control:
	var id := String(d[0])
	var steps: Array = d[3]
	var value: int = Game.penning_value(id)
	var rank: int = Game.penning_rank(id)
	var col: Color = P.COLORS[rank]
	var c := _card(pos, w, col, rank > 0)
	var disc := Disc.make(rank, str(Game.race_number()), 62.0)
	disc.position = Vector2(10, 10)
	c.add_child(disc)
	_text(c, String(d[1]), 19, Color.WHITE if rank > 0 else Color("cfd3d6"), Vector2(82, 5), w - 88)
	_text(c, P.RANKS[rank] if rank > 0 else "Nog geen rang", 15, col if rank > 0 else Color("8d96a0"), Vector2(82, 30), w - 88)
	_text(c, String(d[2]), 13, Color("8d96a0"), Vector2(82, 51), w - 86)
	# balk tot de volgende rang
	var full: bool = rank >= steps.size()
	var goal: int = int(steps[mini(rank, steps.size() - 1)])
	var back := ColorRect.new()
	back.color = Color("2a3442")
	back.position = Vector2(12, 81)
	back.size = Vector2(w - 24, 6)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(back)
	var bar := ColorRect.new()
	bar.color = P.COLORS[mini(rank + 1, 4)]
	bar.size = Vector2((w - 24) * clampf(float(value) / float(goal), 0.0, 1.0), 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(bar)
	_text(c, ("%d   -   hoogste rang!" % value) if full else "%d van %d voor %s" % [value, goal, P.RANKS[rank + 1]], 14, Color("cfd3d6"), Vector2(12, 90), w - 24)
	return c

static func _secret(s: Array, pos: Vector2, w: float) -> Control:
	var on: bool = Game.penning_rank(String(s[0])) > 0
	var c := _card(pos, w, P.SECRET_COLOR, on)
	var disc := Disc.make(1 if on else 0, str(Game.race_number()) if on else "?", 62.0, true)
	disc.position = Vector2(10, 28)
	c.add_child(disc)
	_text(c, String(s[1]) if on else "???", 19, Color.WHITE if on else Color("cfd3d6"), Vector2(82, 14), w - 88)
	_text(c, "Geheime penning", 15, P.SECRET_COLOR if on else Color("8d96a0"), Vector2(82, 39), w - 88)
	_text(c, String(s[2]) if on else "Ontdek zelf hoe je hem krijgt", 13, Color("8d96a0"), Vector2(82, 61), w - 90)
	return c

static func _text(parent: Control, text: String, size: int, color: Color, pos: Vector2, w: float) -> Label:
	var l := _label(text, size, color)
	l.position = pos
	l.clip_text = true
	l.size.x = w
	parent.add_child(l)
	return l

static func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
