extends Control
# Analyse na een tijdrit: je snelheid langs de route naast die van de spookauto, met de
# bochten als grijze banen en daaronder het opgelopen tijdsverschil. Vinger of muis erop:
# de cijfers op die plek. De gegevens komen uit corner_compare.gd (compare).

const CornerCompare = preload("res://scripts/corner_compare.gd")
const ME := Color("f3df68")
const OTHER := Color("7cc4ff")
const GREY := Color("9aa3ab")
const LEFT := 40.0
const TOP := 26.0
const DELTA_H := 62.0        # hoogte van de strook met het tijdsverschil
const STEP := 4.0            # m tussen twee punten

var res := {}
var length := 0.0
var laps := 1
var who := ""
var cursor := -1.0           # plek van vinger of muis (m), -1 = geen
var _me := PackedFloat32Array()
var _other := PackedFloat32Array()
var _delta := PackedFloat32Array()
var _from := 0.0
var _vmax := 200.0
var _dmax := 0.5

func setup(result: Dictionary, route_length: float, lap_count: int, other_name: String, size_px: Vector2) -> void:
	res = result
	length = route_length
	laps = maxi(1, lap_count)
	who = other_name
	custom_minimum_size = size_px
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		cursor = -1.0
		queue_redraw())
	var pm: PackedFloat32Array = res["pm"]
	var po: PackedFloat32Array = res["po"]
	_from = maxf(pm[0], po[0])
	var vm := _smooth(res["vm"])
	var vo := _smooth(res["vo"])
	var n: int = int((float(res["end"]) - _from) / STEP)
	var top := 0.0
	for i in n + 1:
		var s: float = _from + i * STEP
		var a: float = CornerCompare.time_at(pm, s)
		var b: float = CornerCompare.time_at(po, s)
		_me.append(_at(vm, a))
		_other.append(_at(vo, b))
		_delta.append(a - b)
		top = maxf(top, maxf(_me[i], _other[i]))
		_dmax = maxf(_dmax, absf(a - b))
	_vmax = maxf(100.0, ceilf(top / 50.0) * 50.0)

# Twee keer licht gladstrijken: de plekken zijn per beeldje opgeslagen, daardoor trilt de
# snelheid een paar km/u op rechte stukken.
static func _smooth(v: PackedFloat32Array) -> PackedFloat32Array:
	for _k in 2:
		var o := v.duplicate()
		for i in range(1, v.size() - 1):
			o[i] = (v[i - 1] + 2.0 * v[i] + v[i + 1]) * 0.25
		v = o
	return v

# Snelheid op tijdstip t (s), tussen twee stappen in
static func _at(v: PackedFloat32Array, t: float) -> float:
	var f: float = clampf(t * CornerCompare.Ghost.RATE, 0.0, float(v.size() - 1))
	var i: int = int(f)
	return lerpf(v[i], v[mini(i + 1, v.size() - 1)], f - i)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		var u: float = (event.position.x - LEFT) / maxf(1.0, size.x - LEFT)
		cursor = _from + clampf(u, 0.0, 1.0) * (float(res["end"]) - _from)
		queue_redraw()
		accept_event()

func _x(s: float) -> float:
	return LEFT + (s - _from) / maxf(1.0, float(res["end"]) - _from) * (size.x - LEFT)

func _text(p: Vector2, t: String, col: Color, fs := 13, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = get_theme_default_font()
	var w: float = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw() -> void:
	if _me.size() < 2:
		return
	var bottom: float = size.y - DELTA_H - 14.0
	var h: float = bottom - TOP
	var dmid: float = size.y - DELTA_H * 0.5
	# bochten, met hun nummer (dezelfde als op het kaartje)
	for l in laps:
		for row in res["rows"]:
			if int(row["nr"]) == 0:
				continue
			var a: float = _x(float(row["corner"][0]) + l * length)
			var b: float = maxf(a + 3.0, _x(float(row["corner"][1]) + l * length))
			draw_rect(Rect2(a, TOP, b - a, size.y - TOP), Color(1, 1, 1, 0.07))
			_text(Vector2((a + b) * 0.5, TOP - 8.0), str(int(row["nr"])), Color("cfd3d6"), 13, HORIZONTAL_ALIGNMENT_CENTER)
	for v in range(0, int(_vmax) + 1, 50):
		var y: float = bottom - h * v / _vmax
		draw_line(Vector2(LEFT, y), Vector2(size.x, y), Color(1, 1, 1, 0.12), 1.0)
		_text(Vector2(LEFT - 7.0, y + 4.0), str(v), GREY, 12, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(LEFT, dmid), Vector2(size.x, dmid), Color(1, 1, 1, 0.25), 1.0)
	_text(Vector2(LEFT - 7.0, dmid + 4.0), "tijd", GREY, 12, HORIZONTAL_ALIGNMENT_RIGHT)
	var pm := PackedVector2Array()
	var po := PackedVector2Array()
	var pd := PackedVector2Array()
	for i in _me.size():
		var x: float = _x(_from + i * STEP)
		pm.append(Vector2(x, bottom - h * _me[i] / _vmax))
		po.append(Vector2(x, bottom - h * _other[i] / _vmax))
		pd.append(Vector2(x, _dy(_delta[i], dmid)))
	draw_polyline(po, OTHER, 2.0, true)
	draw_polyline(pm, ME, 2.0, true)
	# rood boven de streep: achter; groen eronder: voor
	for i in pd.size() - 1:
		draw_line(pd[i], pd[i + 1], CornerCompare.dt_color(_delta[i]), 2.5)
	if cursor < 0.0:
		var last: float = _delta[_delta.size() - 1]
		_text(Vector2(size.x - 2.0, dmid + (20.0 if last > 0.0 else -10.0)), CornerCompare.dt_text(last), CornerCompare.dt_color(last), 14, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var k: int = clampi(roundi((cursor - _from) / STEP), 0, _me.size() - 1)
	var cx: float = _x(_from + k * STEP)
	draw_line(Vector2(cx, TOP), Vector2(cx, size.y), Color(1, 1, 1, 0.6), 1.0)
	draw_circle(pm[k], 4.0, ME)
	draw_circle(po[k], 4.0, OTHER)
	var bw := 158.0
	var bx: float = cx + 10.0 if cx + 10.0 + bw < size.x else cx - 10.0 - bw
	draw_rect(Rect2(bx, bottom - 70.0, bw, 66.0), Color(0.05, 0.07, 0.09, 0.92))
	_text(Vector2(bx + 8.0, bottom - 52.0), "jij  %d km/u" % roundi(_me[k]), ME, 14)
	_text(Vector2(bx + 8.0, bottom - 33.0), "%s  %d km/u" % [who, roundi(_other[k])], OTHER, 14)
	_text(Vector2(bx + 8.0, bottom - 14.0), "tot hier  %s s" % CornerCompare.dt_text(_delta[k]), CornerCompare.dt_color(_delta[k]), 14)

func _dy(d: float, mid: float) -> float:
	return mid - d / _dmax * (DELTA_H * 0.5 - 4.0)
