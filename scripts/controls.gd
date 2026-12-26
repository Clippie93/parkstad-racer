extends RefCounted
# Toetsen en controller. De standaardindeling staat hier (niet in project.godot), en wat een
# speler zelf instelt (Instellingen > Toetsen instellen) staat in de save, sectie "keys".
# Game.apply_controls() zet alles in de InputMap bij het opstarten en na elke wijziging.
#
# Per actie twee toetsen en één controllerknop. Een controller-ingang is een tekst:
#   "b:<knop>"          knop (Godot JoyButton: 0 = A/kruisje, 1 = B/rondje ...)
#   "a:<as>:<+1|-1>"    stick of trekker (JoyAxis: 0 = linkerstick links/rechts, 4 = LT, 5 = RT)
# Sturen en de trekkers zijn ook nog vast gekoppeld aan de stick en het kruis (zie EXTRA_PAD),
# zodat de auto altijd bestuurbaar blijft, wat je ook instelt.

const ACTIONS := [
	["accelerate", "Gas"],
	["brake", "Remmen / achteruit"],
	["steer_left", "Links sturen"],
	["steer_right", "Rechts sturen"],
	["handbrake", "Handrem"],
	["reset_car", "Terug naar checkpoint"],
	["look_back", "Achteruitkijken"],
	["camera", "Camera wisselen"],
	["pause", "Pauze"],
]

const DEFAULT_KEYS := {
	"accelerate": [KEY_W, KEY_UP],
	"brake": [KEY_S, KEY_DOWN],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"handbrake": [KEY_SPACE, KEY_NONE],
	"reset_car": [KEY_R, KEY_NONE],
	"look_back": [KEY_B, KEY_NONE],
	"camera": [KEY_C, KEY_NONE],
	"pause": [KEY_ESCAPE, KEY_P],
}

# Xbox-indeling (PlayStation: A = kruisje, B = rondje, X = vierkantje, Y = driehoekje)
const DEFAULT_PAD := {
	"accelerate": "a:5:1",      # RT
	"brake": "a:4:1",           # LT
	"steer_left": "a:0:-1",     # linkerstick
	"steer_right": "a:0:1",
	"handbrake": "b:0",         # A
	"reset_car": "b:4",         # Back / View / Share
	"look_back": "b:2",         # X
	"camera": "b:3",            # Y
	"pause": "b:6",             # Start / Menu / Options
}

# altijd erbij, naast de instelbare knop
const EXTRA_PAD := {
	"steer_left": ["b:13"],     # kruis links
	"steer_right": ["b:14"],
	"accelerate": ["b:10"],     # RB, voor controllers zonder analoge trekkers
	"brake": ["b:9"],           # LB
}

const DEADZONE := 0.2

# Zet de InputMap volgens de standaard en de eigen instellingen (keys: actie -> {"k": [..], "p": ".."}).
static func apply(keys: Dictionary) -> void:
	# menu's: A = kiezen, B = terug (vast; Godot 4.7 zet hier zelf geen controllerknop op)
	for m in [["ui_accept", "b:0"], ["ui_cancel", "b:1"]]:
		var me := pad_event(m[1])
		if not InputMap.action_has_event(m[0], me):
			InputMap.action_add_event(m[0], me)
	# een vaste extra knop vervalt als je hem zelf voor iets anders gebruikt
	var taken: Array = []
	for a in ACTIONS:
		taken.append(pad_input(keys, a[0]))
	for a in ACTIONS:
		var id: String = a[0]
		if not InputMap.has_action(id):
			InputMap.add_action(id, DEADZONE)
		InputMap.action_set_deadzone(id, DEADZONE)
		InputMap.action_erase_events(id)
		for code in key_codes(keys, id):
			if int(code) != KEY_NONE:
				var e := InputEventKey.new()
				e.physical_keycode = int(code)
				InputMap.action_add_event(id, e)
		var pads: Array = [pad_input(keys, id)]
		for x in EXTRA_PAD.get(id, []):
			if not taken.has(x):
				pads.append(x)
		for p in pads:
			var ev := pad_event(String(p))
			if ev != null:
				InputMap.action_add_event(id, ev)

static func key_codes(keys: Dictionary, id: String) -> Array:
	var own: Dictionary = keys.get(id, {})
	var k: Array = own.get("k", DEFAULT_KEYS[id])
	return [int(k[0]) if k.size() > 0 else KEY_NONE, int(k[1]) if k.size() > 1 else KEY_NONE]

static func pad_input(keys: Dictionary, id: String) -> String:
	var own: Dictionary = keys.get(id, {})
	return String(own.get("p", DEFAULT_PAD[id]))

static func pad_event(p: String) -> InputEvent:
	var parts := p.split(":")
	if parts.size() >= 2 and parts[0] == "b":
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = int(parts[1]) as JoyButton
		return b
	if parts.size() >= 3 and parts[0] == "a":
		var m := InputEventJoypadMotion.new()
		m.device = -1
		m.axis = int(parts[1]) as JoyAxis
		m.axis_value = 1.0 if float(parts[2]) > 0.0 else -1.0
		return m
	return null

# Een ingedrukte controllerknop of bewogen stick/trekker als tekst (of "" als het niets is).
static func pad_from_event(e: InputEvent) -> String:
	if e is InputEventJoypadButton and e.pressed:
		return "b:%d" % e.button_index
	if e is InputEventJoypadMotion and absf(e.axis_value) > 0.6:
		return "a:%d:%d" % [e.axis, 1 if e.axis_value > 0.0 else -1]
	return ""

static func key_name(code: int) -> String:
	match code:
		KEY_NONE: return "-"
		KEY_SPACE: return "Spatie"
		KEY_ESCAPE: return "Esc"
		KEY_UP: return "Pijl omhoog"
		KEY_DOWN: return "Pijl omlaag"
		KEY_LEFT: return "Pijl links"
		KEY_RIGHT: return "Pijl rechts"
		KEY_SHIFT: return "Shift"
		KEY_CTRL: return "Ctrl"
		KEY_ALT: return "Alt"
		KEY_ENTER: return "Enter"
		KEY_TAB: return "Tab"
		KEY_BACKSPACE: return "Backspace"
	return OS.get_keycode_string(code)

const PAD_BUTTONS := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Home", 6: "Start", 7: "L3 (stick in)",
	8: "R3 (stick in)", 9: "LB", 10: "RB", 11: "Kruis omhoog", 12: "Kruis omlaag", 13: "Kruis links", 14: "Kruis rechts"}
const PAD_AXES := {0: ["Linkerstick links", "Linkerstick rechts"], 1: ["Linkerstick omhoog", "Linkerstick omlaag"],
	2: ["Rechterstick links", "Rechterstick rechts"], 3: ["Rechterstick omhoog", "Rechterstick omlaag"],
	4: ["LT", "LT"], 5: ["RT", "RT"]}

static func pad_name(p: String) -> String:
	var parts := p.split(":")
	if parts.size() >= 2 and parts[0] == "b":
		return String(PAD_BUTTONS.get(int(parts[1]), "Knop %s" % parts[1]))
	if parts.size() >= 3 and parts[0] == "a":
		var names: Array = PAD_AXES.get(int(parts[1]), ["As %s -" % parts[1], "As %s +" % parts[1]])
		return String(names[1 if float(parts[2]) > 0.0 else 0])
	return "-"

static func label(id: String) -> String:
	for a in ACTIONS:
		if a[0] == id:
			return String(a[1])
	return id

static func has_pad() -> bool:
	return not Input.get_connected_joypads().is_empty()
