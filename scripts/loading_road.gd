extends Control
class_name LoadingRoad
# De laadbalk als weg (23-12): je eigen auto rijdt van de start naar de finishvlag, langs de
# bezienswaardigheden van die stad. Plat getekend, zonder 3D: er mag hier geen enkele nieuwe
# shader bij komen, want juist daarop staat de speler te wachten. De auto loopt vloeiend naar
# de echte voortgang toe; staat de browser even stil, dan staat de auto dat ook.
const ROAD := Color("2a3344")
const EDGE := Color("4a5568")
const GOLD := Color("f3df68")
const ROAD_Y := 62.0
const ROAD_H := 26.0

var progress := 0.0          # echte voortgang (0..1), gezet door race.gd
var shown := 0.0             # waar de auto nu getekend is
var body := Color("c72d28")
var stripe := Color("f4f4ee")
var style := "hatch"
var number := 0
var stops: Array = []        # namen langs de weg
var wheel := 0.0
var xmas := false            # kerstmuts op het dak en sneeuw
var clock := 0.0

# omtrek per carrosserie, in pixels: neus rechts, y omhoog negatief, wielen op y = 0
const SHAPES := {
	"hatch": [[-30, -6], [-31, -18], [-25, -31], [6, -31], [17, -19], [30, -16], [32, -6]],
	"estate": [[-34, -6], [-35, -19], [-31, -30], [8, -30], [18, -19], [32, -16], [34, -6]],
	"coupe": [[-34, -6], [-35, -18], [-22, -20], [-10, -27], [4, -27], [16, -17], [34, -13], [36, -6]],
	"retro": [[-28, -6], [-29, -16], [-21, -29], [-8, -33], [6, -30], [14, -19], [26, -17], [29, -6]],
	"sedan": [[-35, -6], [-36, -19], [-24, -20], [-15, -31], [6, -31], [17, -19], [33, -16], [35, -6]],
	"pickup": [[-36, -8], [-36, -22], [-8, -22], [-6, -35], [10, -35], [18, -23], [34, -20], [35, -8]],
	"van": [[-34, -6], [-34, -37], [14, -37], [24, -21], [33, -17], [34, -6]],
	"proto": [[-38, -5], [-38, -24], [-32, -24], [-31, -16], [-12, -17], [-4, -24], [6, -24], [16, -14], [38, -9], [39, -5]],
}
const WINDOWS := {
	"hatch": [[-23, -20], [-20, -28], [4, -28], [12, -20]],
	"estate": [[-30, -20], [-28, -27], [6, -27], [13, -20]],
	"coupe": [[-14, -19], [-8, -24.5], [3, -24.5], [11, -18]],
	"retro": [[-19, -20], [-16, -27], [-7, -30], [4, -27], [9, -20]],
	"sedan": [[-19, -20], [-13, -28], [4, -28], [12, -20]],
	"pickup": [[-4, -24], [-3, -32], [8, -32], [13, -24]],
	"van": [[2, -23], [2, -33], [12, -33], [19, -23]],
	"proto": [[-6, -17], [-3, -21.5], [5, -21.5], [10, -16]],
}

const HAT := {"hatch": [-8, -31], "estate": [-8, -30], "coupe": [-3, -27], "retro": [-4, -32], "sedan": [-5, -31],
	"pickup": [2, -35], "van": [-6, -37], "proto": [1, -24]}

func _init() -> void:
	custom_minimum_size = Vector2(620, 118)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var to := move_toward(shown, progress, maxf(0.25, (progress - shown) * 6.0) * minf(delta, 0.1))
	wheel += (to - shown) * _track() / 6.0
	shown = to
	clock += minf(delta, 0.1)
	queue_redraw()

func _track() -> float:
	return size.x - 120.0

func _x(f: float) -> float:
	return 46.0 + f * _track()

func _draw() -> void:
	var w := size.x
	if xmas:
		# sneeuw over het hele laadscherm (dit vak wordt niet afgeknipt)
		for i in 60:
			var h1: float = fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
			var h2: float = fposmod(sin(float(i) * 78.233) * 12543.123, 1.0)
			var fy: float = fposmod(h2 * 760.0 + clock * (28.0 + h1 * 34.0), 760.0) - 420.0
			var fxx: float = h1 * 1700.0 - 540.0 + sin(clock * 0.8 + h2 * 6.0) * 14.0
			draw_rect(Rect2(fxx, fy, 2.0 + h2 * 2.0, 2.0 + h2 * 2.0), Color(1, 1, 1, 0.16 + h1 * 0.2))
	draw_rect(Rect2(0, ROAD_Y, w, ROAD_H), ROAD)
	draw_rect(Rect2(0, ROAD_Y, w, 2), EDGE)
	draw_rect(Rect2(0, ROAD_Y + ROAD_H - 2, w, 2), EDGE)
	# middenstreep: goud waar je al geweest bent
	var x := 8.0
	var here := _x(shown)
	while x < w - 14.0:
		draw_rect(Rect2(x, ROAD_Y + ROAD_H * 0.5 - 1.5, 14, 3), GOLD if x + 14.0 < here else Color("8a94a3"))
		x += 24.0
	# finish: geblokte lijn en vlag
	var fx := _x(1.0) + 40.0
	for i in 2:
		for j in 4:
			draw_rect(Rect2(fx + i * 6, ROAD_Y + 1 + j * 6, 6, 6), Color.WHITE if (i + j) % 2 == 0 else Color("14181f"))
	draw_rect(Rect2(fx + 5, ROAD_Y - 40, 2, 41), Color("9aa0a4"))
	for i in 4:
		for j in 3:
			draw_rect(Rect2(fx + 7 + i * 5, ROAD_Y - 40 + j * 5, 5, 5), Color.WHITE if (i + j) % 2 == 0 else Color("14181f"))
	# bezienswaardigheden: een paaltje met de naam; goud zodra je er voorbij bent
	var font := get_theme_default_font()
	for i in stops.size():
		var f: float = (float(i) + 0.5) / float(stops.size())
		var sx := _x(f)
		var past := shown >= f
		var col := GOLD if past else Color("6b7687")
		draw_circle(Vector2(sx, ROAD_Y + ROAD_H + 9), 4.0, col)
		var room: float = _track() / float(stops.size()) + (90.0 if stops.size() == 1 else 10.0)
		draw_string(font, Vector2(sx - room * 0.5, ROAD_Y + ROAD_H + 29), String(stops[i]), HORIZONTAL_ALIGNMENT_CENTER, room, 14, col if past else Color("9aa3ab"))
	_draw_car(Vector2(here, ROAD_Y + 14))

func _draw_car(at: Vector2) -> void:
	var key: String = style if SHAPES.has(style) else "hatch"
	draw_colored_polygon(_poly(SHAPES[key], at), body)
	draw_colored_polygon(_poly(WINDOWS[key], at), Color("1b2430"))
	draw_rect(Rect2(at + Vector2(-29, -12), Vector2(58, 3)), stripe)
	draw_rect(Rect2(at + Vector2(29, -13), Vector2(4, 4)), Color("fff3c0"))
	draw_rect(Rect2(at + Vector2(-34, -14), Vector2(3, 5)), Color("d2322a"))
	if xmas:
		var top := at + Vector2(HAT[key][0], HAT[key][1])
		draw_colored_polygon(PackedVector2Array([top + Vector2(-8, -3), top + Vector2(8, -3), top + Vector2(-2, -17), top + Vector2(-13, -13)]), Color("d62828"))
		draw_rect(Rect2(top + Vector2(-10, -5), Vector2(20, 5)), Color("f4f4f4"))
		draw_circle(top + Vector2(-13, -12), 3.5, Color("f4f4f4"))
	if number > 0:
		draw_circle(at + Vector2(-2, -12), 7.0, Color.WHITE)
		draw_string(get_theme_default_font(), at + Vector2(-12, -8), str(number), HORIZONTAL_ALIGNMENT_CENTER, 20, 10, Color("14181f"))
	var r: float = 8.5 if key == "pickup" else 7.0
	for wx in [-20.0, 20.0]:
		var c := at + Vector2(wx, -r + 2.0)
		draw_circle(c, r, Color("111317"))
		draw_circle(c, r * 0.55, Color("b8bcc0"))
		var d := Vector2.from_angle(wheel) * r * 0.55
		draw_line(c - d, c + d, Color("4a4f57"), 1.5)

func _poly(pts: Array, at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(at + Vector2(p[0], p[1]))
	return out
