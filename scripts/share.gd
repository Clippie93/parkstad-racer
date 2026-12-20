extends Node
# Deelkaartje: "Versla mijn tijd!" met een plaatje (stad, tijdrit, tijd) en een link die in het
# spel een uitdaging opent (zie Game.challenge). Hangt aan een knop van het spel.
# Ook voor de uitdaging van de dag (setup_daily): je beste tijd van vandaag met stad, auto en
# regel, je reeks, en een link naar het spel (de uitdaging van de dag is voor iedereen dezelfde).
#
# Web: over die knop ligt een onzichtbare knop van de browser zelf. Alleen bij een echte tik
# mag de browser het deelmenu openen (iPhone: WhatsApp, Berichten...); een tik die eerst door
# het spel gaat, telt daar niet als tik. Zonder deelmenu (computer) gaan tekst en link naar het
# klembord. Buiten de browser: tekst en link naar het klembord.

signal done(message: String)

const Catalog = preload("res://scripts/cars_catalog.gd")

const SITE := "https://cliffwings.nl/parkstad-racer/"
const CARD := Vector2i(1200, 630)

var button: Button = null
var text := ""
var query := ""
var _png := ""            # base64, voor de browser
var _placed := ""
var _web := OS.has_feature("web")
var _gen := 0

const SHARE_JS := """(function(){
if (window.parkstadShare) return;
var b = document.createElement('button');
b.type = 'button';
b.setAttribute('aria-label', 'Delen');
b.style.cssText = 'position:fixed;display:none;z-index:21;opacity:0.01;border:0;padding:0;margin:0;background:transparent;cursor:pointer;-webkit-tap-highlight-color:transparent';
var S = window.parkstadShare = {file: null, text: '', url: '', result: ''};
S.set = function(b64, text, query){
  S.text = text;
  S.url = location.origin + location.pathname + query;
  S.file = null;
  if (b64) {
    try {
      var bin = atob(b64), a = new Uint8Array(bin.length);
      for (var k = 0; k < bin.length; k++) a[k] = bin.charCodeAt(k);
      S.file = new File([a], 'parkstad-racer.png', {type: 'image/png'});
    } catch (e) { S.file = null; }
  }
};
S.place = function(show, fx, fy, fw, fh){
  if (!show) { b.style.display = 'none'; return; }
  var c = document.querySelector('canvas').getBoundingClientRect();
  b.style.left = (c.left + fx * c.width) + 'px'; b.style.top = (c.top + fy * c.height) + 'px';
  b.style.width = (fw * c.width) + 'px'; b.style.height = (fh * c.height) + 'px';
  b.style.display = 'block';
};
function old(t){
  // zonder klembord-API (of geweigerd): de oude manier, en anders zelf kopiëren
  var ok = false;
  try {
    var ta = document.createElement('textarea');
    ta.value = t; ta.setAttribute('readonly', ''); ta.style.cssText = 'position:fixed;left:-9999px;top:0';
    document.body.appendChild(ta); ta.select(); ok = document.execCommand('copy'); ta.remove();
  } catch (e) { ok = false; }
  if (ok) { S.result = 'copied'; return; }
  window.prompt('Kopieer de uitdaging en stuur hem door:', t);
  S.result = 'shown';
}
function copy(){
  var t = S.text + '\\n' + S.url;
  if (navigator.clipboard && navigator.clipboard.writeText)
    navigator.clipboard.writeText(t).then(function(){ S.result = 'copied'; }, function(){ old(t); });
  else old(t);
}
b.addEventListener('click', function(e){
  e.preventDefault(); e.stopPropagation();
  if (!navigator.share) { copy(); return; }
  var data = {text: S.text + '\\n' + S.url};
  if (S.file && navigator.canShare && navigator.canShare({files: [S.file]})) data.files = [S.file];
  else data = {text: S.text, url: S.url};
  navigator.share(data).then(function(){ S.result = 'shared'; }, function(err){
    if (err && err.name === 'AbortError') S.result = 'cancel'; else copy();
  });
});
document.body.appendChild(b);
})()"""

# Tekst en link voor je tijdrit op level `id`. De link bevat alleen een deelcode: de server
# legt je tijd uit de ranglijst vast (zie AccountSync.share_code). Tot die code er is, staat de
# knop uit.
func setup(btn: Button, id: String) -> void:
	button = btn
	var info: Dictionary = {}
	for lv in Game.LEVELS:
		if String(lv["id"]) == id:
			info = lv
	var city := String(info.get("name", id))
	var label := btn.text if btn != null else ""
	if btn != null:
		if not btn.pressed.is_connected(_pressed):
			btn.pressed.connect(_pressed)
		btn.disabled = true
		btn.text = "Even geduld..."
	_gen += 1
	var gen := _gen
	var r: Dictionary = await Game.account.share_code(id)
	if gen != _gen:
		return
	if r.has("error"):
		var why: String = {"off": "Zet online opslaan aan", "missing": "Nog niet online"}.get(String(r["error"]), "Geen verbinding")
		if btn != null and is_instance_valid(btn):
			btn.text = why
		done.emit({"off": "Uitdagen kan met online opslaan aan (Profiel)",
			"missing": "Je tijd staat nog niet online; probeer het zo opnieuw"}.get(String(r["error"]), "Geen verbinding: uitdagen lukt nu niet"))
		return
	var time: float = float(r["ms"]) / 1000.0
	text = "Versla mijn tijd in Parkstad Racer! Tijdrit %s: %s" % [city, Game.format_time(time)]
	query = "?uitdaging=" + String(r["code"])
	if _web:
		JavaScriptBridge.eval(SHARE_JS, true)
		JavaScriptBridge.eval("window.parkstadShare.set('', %s, %s)" % [JSON.stringify(text), JSON.stringify(query)], true)
	if btn != null and is_instance_valid(btn):
		btn.text = label
		btn.disabled = false
	var img: Image = await card(city, time, String(r.get("name", "")), Game.race_number())
	if gen != _gen or img == null:
		return
	_png = Marshalls.raw_to_base64(img.save_png_to_buffer())
	if _web:
		JavaScriptBridge.eval("window.parkstadShare.set(%s, %s, %s)" % [JSON.stringify(_png), JSON.stringify(text), JSON.stringify(query)], true)

const MONTHS := ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december"]

# "2026-12-20" -> "20 december"
static func nice_date(date: String) -> String:
	var p := date.split("-")
	if p.size() != 3:
		return date
	return "%d %s" % [int(p[2]), MONTHS[clampi(int(p[1]) - 1, 0, 11)]]

# Tekst voor de uitdaging van de dag (ook los te gebruiken, bijv. in tests).
static func daily_text(d: Dictionary) -> String:
	var city := String(d["city"])
	for lv in Game.LEVELS:
		if String(lv["id"]) == city:
			city = String(lv["name"])
	var car := String(Catalog.car(String(d["car"]))["name"])
	var rule := String(Game.DAILY_TWISTS.get(String(d["twist"]), [""])[0])
	var lines := ["Uitdaging van de dag in Parkstad Racer (%s)" % nice_date(String(d["date"])),
		"%s met de %s: %s" % [city, car, rule.to_lower()],
		"Mijn tijd: %s" % Game.format_time(float(d["ms"]) / 1000.0)]
	if int(d.get("streak", 0)) >= 2:
		lines.append("%d dagen op rij gereden" % int(d["streak"]))
	lines.append("Rijd jij sneller?")
	return "\n".join(lines)

# Delen van de uitdaging van de dag: d = {date, city, car, twist, ms, streak}. Geen deelcode
# nodig (iedereen rijdt vandaag dezelfde), dus de knop werkt meteen.
func setup_daily(btn: Button, d: Dictionary) -> void:
	button = btn
	if btn != null and not btn.pressed.is_connected(_pressed):
		btn.pressed.connect(_pressed)
	_gen += 1
	var gen := _gen
	text = daily_text(d)
	query = ""
	if _web:
		JavaScriptBridge.eval(SHARE_JS, true)
		JavaScriptBridge.eval("window.parkstadShare.set('', %s, %s)" % [JSON.stringify(text), JSON.stringify(query)], true)
	var rule := String(Game.DAILY_TWISTS.get(String(d["twist"]), [""])[0])
	var city := String(d["city"])
	for lv in Game.LEVELS:
		if String(lv["id"]) == city:
			city = String(lv["name"])
	var foot := String(Catalog.car(String(d["car"]))["name"])
	if int(d.get("streak", 0)) >= 2:
		foot += "   ·   %d dagen op rij" % int(d["streak"])
	var img: Image = await _card("UITDAGING VAN DE DAG  ·  " + nice_date(String(d["date"])).to_upper(),
		"%s  ·  %s" % [city.to_upper(), rule.to_upper()], float(d["ms"]) / 1000.0, "Rijd jij sneller?", foot)
	if gen != _gen or img == null:
		return
	_png = Marshalls.raw_to_base64(img.save_png_to_buffer())
	if _web:
		JavaScriptBridge.eval("window.parkstadShare.set(%s, %s, %s)" % [JSON.stringify(_png), JSON.stringify(text), JSON.stringify(query)], true)

# Zonder browser (of als de knop van de browser er niet ligt): naar het klembord.
func _pressed() -> void:
	if _web and _placed.begins_with("1"):
		return                    # de browser handelt de tik af
	DisplayServer.clipboard_set(text + "\n" + SITE + query)
	_say("Gekopieerd!", "Gekopieerd: plak het in een berichtje")

func _process(_delta: float) -> void:
	if not _web:
		return
	var show: bool = button != null and is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled
	var place := "0"
	if show:
		var xf: Transform2D = button.get_global_transform_with_canvas()
		var a: Vector2 = xf * Vector2.ZERO
		var b: Vector2 = xf * button.size
		var vs: Vector2 = button.get_viewport().get_visible_rect().size
		place = "1,%.4f,%.4f,%.4f,%.4f" % [a.x / vs.x, a.y / vs.y, (b.x - a.x) / vs.x, (b.y - a.y) / vs.y]
	if place != _placed:
		_placed = place
		JavaScriptBridge.eval("window.parkstadShare && window.parkstadShare.place(%s)" % ("true," + place.substr(2) if show else "false"), true)
	var r = JavaScriptBridge.eval("(window.parkstadShare && window.parkstadShare.result) || ''", true)
	if r != null and String(r) != "":
		JavaScriptBridge.eval("window.parkstadShare.result = ''", true)
		match String(r):
			"copied":
				_say("Gekopieerd!", "Gekopieerd: plak het in een berichtje")
			"shared":
				_say("Verstuurd!", "Verstuurd!")
			"fail":
				_say("Lukte niet", "Delen lukte niet")

# Even op de knop zelf laten zien wat er gebeurd is, en het melden.
func _say(short: String, long: String) -> void:
	done.emit(long)
	if button == null or not is_instance_valid(button):
		return
	var was := button.text
	if was == short:
		return
	button.text = short
	await get_tree().create_timer(2.0, true).timeout
	if is_instance_valid(button) and button.text == short:
		button.text = was

func _exit_tree() -> void:
	if _web:
		JavaScriptBridge.eval("window.parkstadShare && window.parkstadShare.place(false)", true)

# Het plaatje: 1200 x 630 (zo laten WhatsApp en co. het netjes zien).
func card(city: String, time: float, who: String, num: int) -> Image:
	return await _card("TIJDRIT  ·  " + city.to_upper(), "", time, "Versla mijn tijd!", ("#%d  %s" % [num, who]).strip_edges())

# Kaartje: kop (onder de titel), eventueel een tweede regel, grote tijd, oproep en voetregel.
func _card(head: String, sub: String, time: float, call: String, foot: String) -> Image:
	var vp := SubViewport.new()
	vp.size = CARD
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var root := Control.new()
	root.size = Vector2(CARD)
	vp.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("101722")
	bg.size = Vector2(CARD)
	root.add_child(bg)
	# geblokte finishvlag langs de rechterkant
	var sq := 30.0
	for y in range(int(CARD.y / sq) + 1):
		for x in range(4):
			var r := ColorRect.new()
			r.color = Color("e9e7e2") if (x + y) % 2 == 0 else Color("1b2230")
			r.position = Vector2(CARD.x - 4 * sq + x * sq, y * sq)
			r.size = Vector2(sq, sq)
			root.add_child(r)
	var bar := ColorRect.new()
	bar.color = Color("f3df68")
	bar.position = Vector2(0, 0)
	bar.size = Vector2(CARD.x - 4 * sq, 12)
	root.add_child(bar)
	_text(root, "PARKSTAD RACER", 46, Color("f3df68"), Vector2(70, 52))
	if sub == "":
		_text(root, head, 40, Color("cfd3d6"), Vector2(70, 150))
	else:
		_text(root, head, 34, Color("cfd3d6"), Vector2(70, 130))
		_text(root, sub, 34, Color("f3df68"), Vector2(70, 178))
	_text(root, Game.format_time(time), 150, Color.WHITE, Vector2(62, 215))
	_text(root, call, 64, Color("7be07b"), Vector2(70, 410))
	_text(root, foot, 32, Color("cfd3d6"), Vector2(70, 520))
	_text(root, "cliffwings.nl/parkstad-racer", 26, Color("8d96a0"), Vector2(70, 566))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image() if is_instance_valid(vp) else null
	if is_instance_valid(vp):
		vp.queue_free()
	return img

func _text(parent: Control, s: String, size: int, color: Color, at: Vector2) -> void:
	var l := Label.new()
	l.text = s
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
