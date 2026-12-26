extends Control
# Menu's bedienen met een controller (26-12). Stick of kruis = kiezen, A = tikken, B = terug,
# LB/RB = ander tabblad. A en B zelf lopen via ui_accept en ui_cancel (zie controls.gd: Godot
# heeft daar sinds 4.7 geen controllerknop meer op staan). Tekent een gele rand om wat gekozen is.
const NAV := {"ui_up": Vector2.UP, "ui_down": Vector2.DOWN, "ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT}
const RING := Color("f3df68")
const FIRST_REPEAT := 0.4     # vasthouden: na zoveel seconden herhalen
const REPEAT := 0.13
const SCROLL_STEP := 90.0     # niets meer te kiezen die kant op: dan de pagina schuiven

var scope: Callable           # geeft het deel van het scherm waarin je nu kiest (of null)
var on_tab := Callable()      # (stap: -1 of 1)
var on_back := Callable()     # B, als er geen venster open is
var on_edit := Callable()     # A op een tekstveld: schermtoetsenbord
var scroll: Node = null       # MenuScroll van het menu

static var active := false    # laatste invoer kwam van een controller (blijft zo in een volgend scherm)
var _held := ""
var _next := 0.0
var _last_scope: Control = null
var _last_rect := Rect2()
var _rects := {}              # per venster of pagina: wat er het laatst gekozen was
var _ring := Rect2()

static func attach(parent: Node, scope_fn: Callable) -> Control:
	var n = load("res://scripts/pad_nav.gd").new()
	n.name = "PadNav"
	n.scope = scope_fn
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.focus_mode = Control.FOCUS_NONE
	n.z_index = 100
	parent.add_child(n)
	return n

func _scope() -> Control:
	var c = scope.call()
	return c if c != null and is_instance_valid(c) and (c as Control).is_visible_in_tree() else null

func _usable(c: Control) -> bool:
	if c == null or not is_instance_valid(c) or c.is_queued_for_deletion() or c.focus_mode != Control.FOCUS_ALL or not c.is_visible_in_tree():
		return false
	if c is ScrollContainer or c is ScrollBar:
		return false
	return not (c is BaseButton and (c as BaseButton).disabled)

func _items(root: Control) -> Array:
	return root.find_children("*", "Control", true, false).filter(_usable)

func _owner(root: Control) -> Control:
	var f := get_viewport().gui_get_focus_owner()
	return f if f != null and root.is_ancestor_of(f) and _usable(f) else null

func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
			active = false
			_held = ""
		return
	var root := _scope()
	if root == null:
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) < 0.5:
		return
	active = true
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER] and on_tab.is_valid():
			get_viewport().set_input_as_handled()
			on_tab.call(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			return
		if event.button_index == JOY_BUTTON_A and on_edit.is_valid() and _owner(root) is LineEdit:
			get_viewport().set_input_as_handled()
			on_edit.call(_owner(root))
			return
		if event.button_index == JOY_BUTTON_B and on_back.is_valid():
			if on_back.call():
				get_viewport().set_input_as_handled()
			return
	for a in NAV:
		if not event.is_action(a) or not Input.is_action_pressed(a):
			continue
		var f := get_viewport().gui_get_focus_owner()
		if f is Range and a in ["ui_left", "ui_right"] and _owner(root) != null:
			return     # schuifregelaar: links en rechts verzetten hem
		get_viewport().set_input_as_handled()
		if Input.is_action_just_pressed(a) and _held != a:
			_held = a
			_next = FIRST_REPEAT
			_move(root, NAV[a])
		return

func _process(delta: float) -> void:
	if _held != "" and not Input.is_action_pressed(_held):
		_held = ""
	var root := _scope() if active else null
	if root == null:
		_last_scope = null
		_set_ring(Rect2())
		return
	if root != _last_scope:
		_last_scope = root
		_last_rect = _rects.get(root.get_instance_id(), Rect2())
		if _last_rect.size != Vector2.ZERO:
			# terug uit een venster: weer op de knop waar je was
			var back := _nearest(root)
			if back != null:
				back.grab_focus()
	if _held != "":
		_next -= delta
		if _next <= 0.0:
			_next = REPEAT
			_move(root, NAV[_held])
	var f := _owner(root)
	if f == null:
		# de gekozen knop is weg (pagina ververst of ander tabblad): de dichtstbijzijnde pakken
		f = _nearest(root)
		if f != null:
			f.grab_focus()
	if f == null:
		_set_ring(Rect2())
		return
	_last_rect = f.get_global_rect()
	_rects[root.get_instance_id()] = _last_rect
	_set_ring(_last_rect)

func _nearest(root: Control) -> Control:
	var best: Control = null
	var top := INF
	for c: Control in _items(root):
		var r := c.get_global_rect()
		# nog niets gekozen: bovenaan links beginnen
		var d: float = r.position.y * 10.0 + r.position.x if _last_rect.size == Vector2.ZERO else r.get_center().distance_to(_last_rect.get_center())
		if d < top:
			top = d
			best = c
	return best

func _move(root: Control, dir: Vector2) -> void:
	var f := _owner(root)
	if f == null:
		f = _nearest(root)
		if f != null:
			f.grab_focus()
			_show(f)
		else:
			_scroll(dir)
		return
	var best := pick(f.get_global_rect(), dir, _items(root), f)
	if best == null:
		_scroll(dir)
		return
	best.grab_focus()
	_show(best)

# De knop die het best in de gevraagde richting ligt: eerst wat recht ervoor ligt, dan schuin.
static func pick(from: Rect2, dir: Vector2, items: Array, me: Control) -> Control:
	var best: Control = null
	var top := INF
	var side := Vector2(absf(dir.y), absf(dir.x))
	for c: Control in items:
		if c == me:
			continue
		var r := c.get_global_rect()
		if (r.get_center() - from.get_center()).dot(dir) <= 1.0:
			continue
		var gap: float = (r.position - from.end).dot(dir) if dir.x + dir.y > 0.0 else (r.end - from.position).dot(dir)
		if gap < -minf(from.size.dot(dir.abs()), r.size.dot(dir.abs())) * 0.5:
			continue
		var lo: float = maxf(r.position.dot(side), from.position.dot(side))
		var hi: float = minf(r.end.dot(side), from.end.dot(side))
		var off: float = maxf(0.0, lo - hi)      # 0 = recht ervoor
		if dir.x != 0.0 and off > 40.0:
			continue     # links en rechts blijven op dezelfde hoogte
		var mid: float = absf((r.get_center() - from.get_center()).dot(side))
		var score: float = maxf(gap, 0.0) + off * 3.0 + mid * 0.2
		if score < top:
			top = score
			best = c
	return best

func _scroll(dir: Vector2) -> void:
	if scroll != null and dir.y != 0.0:
		scroll.shift -= dir.y * SCROLL_STEP
		scroll._clamp()

# Gekozen knop buiten beeld: erheen schuiven.
func _show(c: Control) -> void:
	var p := c.get_parent()
	while p != null and p != self:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(c)
		p = p.get_parent()
	if scroll == null:
		return
	var r := c.get_global_rect()
	var h: float = get_viewport_rect().size.y
	var room := 24.0
	if r.end.y > h - room:
		scroll.shift -= r.end.y - h + room
	elif r.position.y < room:
		scroll.shift += room - r.position.y
	else:
		return
	scroll._clamp()

func _set_ring(r: Rect2) -> void:
	if r != _ring:
		_ring = r
		queue_redraw()

func _draw() -> void:
	if _ring.size == Vector2.ZERO:
		return
	var inv := get_global_transform().affine_inverse()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = RING
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(12)
	draw_style_box(sb, (inv * _ring).grow(5.0))
