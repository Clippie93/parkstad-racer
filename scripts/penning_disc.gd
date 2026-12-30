extends Control
# Een mijnpenning: ronde munt met gaatje (hij hing aan een haak in de lampisterie) en je
# startnummer. Zonder rang: donker en leeg.
const P = preload("res://scripts/pennings.gd")

var rank := 0
var secret := false
var text := ""

static func make(r: int, number: String, size_px: float, is_secret := false) -> Control:
	var d: Control = load("res://scripts/penning_disc.gd").new()
	d.rank = r
	d.text = number
	d.secret = is_secret
	d.custom_minimum_size = Vector2(size_px, size_px)
	d.size = Vector2(size_px, size_px)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d

func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var on := rank > 0
	var col: Color = (P.SECRET_COLOR if secret else P.COLORS[rank]) if on else Color("2a3442")
	draw_circle(c, r, col.darkened(0.45), true, -1.0, true)
	draw_circle(c, r * 0.93, col, true, -1.0, true)
	draw_circle(c, r * 0.80, col.darkened(0.18 if on else 0.12), true, -1.0, true)
	draw_circle(c - Vector2(0, r * 0.60), r * 0.13, Color("101722"), true, -1.0, true)
	var font := get_theme_default_font()
	var fs := int(r * 0.82)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := Color("1a1d22") if on else Color("5d6876")
	draw_string(font, Vector2(c.x - w * 0.5, c.y + fs * 0.48), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
