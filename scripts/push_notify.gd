extends Node
# Pushmeldingen in de webversie (zie accounts/src/push.js en web/sw_push.js): een herinnering
# voor je reeks (19:00) en/of de uitdaging van de dag (8:00).
#
# Toestemming vragen mag de browser alleen bij een echte tik. Net als bij delen (share.gd)
# ligt er daarom een onzichtbare knop van de browser over de knop "Meldingen aan" van het spel.
# iPhone/iPad: alleen als het spel op het beginscherm staat (iOS 16.4 of nieuwer).
#
# Welke meldingen je wilt, staat per apparaat in de instellingen (settings/push_kinds); het
# abonnement zelf bewaart de browser. Bij het openen van het menu sturen we het opnieuw naar
# de server, met het profiel dat nu speelt (voor de reeks).

signal changed(message: String)

const KINDS := [["reeks", "Herinnering voor je reeks", "om 19:00, alleen als je die dag nog niet gereden hebt"],
	["voorbij", "Iemand is je voorbij", "in een tijdrit of de daguitdaging, hooguit 1 per dag"],
	["dag", "Uitdaging van de dag", "om 8:00: welke stad, auto en regel"]]

var button: Button = null      # "Meldingen aan": daar ligt de knop van de browser overheen
var _placed := ""
var _web := OS.has_feature("web")
var busy := false

const PUSH_JS := """(function(){
if (window.parkstadPush) return;
var P = window.parkstadPush = {key: '', result: '', sub: '', checked: false, busy: false};
function bytes(u){ var s = String(u).replace(/-/g, '+').replace(/_/g, '/'); s += '==='.slice((s.length + 3) % 4);
  var bin = atob(s), a = new Uint8Array(bin.length); for (var i = 0; i < bin.length; i++) a[i] = bin.charCodeAt(i); return a; }
P.supported = function(){ return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window; };
P.ios = function(){ return /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1); };
P.standalone = function(){ return navigator.standalone === true || !!(window.matchMedia && matchMedia('(display-mode: standalone)').matches); };
P.state = function(){
  if (P.ios() && !P.standalone()) return 'ios-browser';
  if (!P.supported()) return 'unsupported';
  return Notification.permission;      // default, granted of denied
};
function ready(){
  return Promise.race([navigator.serviceWorker.ready, new Promise(function(_, no){ setTimeout(function(){ no(new Error('geen service worker')); }, 6000); })]);
}
P.refresh = function(){
  P.checked = false;
  if (!P.supported()) { P.sub = ''; P.checked = true; return; }
  ready().then(function(r){ return r.pushManager.getSubscription(); })
    .then(function(s){ P.sub = s ? JSON.stringify(s) : ''; P.checked = true; }, function(){ P.sub = ''; P.checked = true; });
};
P.on = function(){
  if (P.busy || !P.key) return;
  P.busy = true; P.result = '';
  var ask = Notification.permission === 'granted' ? Promise.resolve('granted') : Notification.requestPermission();
  Promise.resolve(ask).then(function(p){
    if (p !== 'granted') { P.result = p === 'denied' ? 'denied' : 'dismissed'; P.busy = false; return; }
    return ready().then(function(r){
      return r.pushManager.getSubscription().then(function(s){
        return s || r.pushManager.subscribe({userVisibleOnly: true, applicationServerKey: bytes(P.key)});
      });
    }).then(function(s){ P.sub = JSON.stringify(s); P.result = 'on'; P.busy = false; });
  }).catch(function(e){ P.result = 'error:' + ((e && e.message) || e); P.busy = false; });
};
P.off = function(){
  P.result = '';
  if (!P.supported()) { P.sub = ''; P.result = 'off'; return; }
  ready().then(function(r){ return r.pushManager.getSubscription(); })
    .then(function(s){ return s ? s.unsubscribe() : true; })
    .then(function(){ P.sub = ''; P.result = 'off'; }, function(){ P.sub = ''; P.result = 'off'; });
};
var b = document.createElement('button');
b.type = 'button';
b.setAttribute('aria-label', 'Meldingen aan');
b.style.cssText = 'position:fixed;display:none;z-index:21;opacity:0.01;border:0;padding:0;margin:0;background:transparent;cursor:pointer;-webkit-tap-highlight-color:transparent';
b.addEventListener('click', function(e){ e.preventDefault(); e.stopPropagation(); P.on(); });
P.place = function(show, fx, fy, fw, fh){
  if (!show) { b.style.display = 'none'; return; }
  var c = document.querySelector('canvas').getBoundingClientRect();
  b.style.left = (c.left + fx * c.width) + 'px'; b.style.top = (c.top + fy * c.height) + 'px';
  b.style.width = (fw * c.width) + 'px'; b.style.height = (fh * c.height) + 'px';
  b.style.display = 'block';
};
document.body.appendChild(b);
P.refresh();
})()"""

static func kinds() -> Array:
	return Game._cfg.get_value("settings", "push_kinds", ["reeks"])

static func set_kinds(k: Array) -> void:
	Game._cfg.set_value("settings", "push_kinds", k)
	Game._cfg.save(Game.save_path)

func _ready() -> void:
	if _web:
		JavaScriptBridge.eval(PUSH_JS, true)

func _js(expr: String):
	return JavaScriptBridge.eval(expr, true) if _web else null

# "web-only", "ios-browser", "unsupported", "default", "granted" of "denied"
func state() -> String:
	if not _web:
		return "web-only"
	var s = _js("window.parkstadPush.state()")
	return String(s) if s != null else "unsupported"

# Staat er (al) een abonnement in deze browser? Wacht even tot de browser het weet.
func subscription() -> Dictionary:
	if not _web:
		return {}
	for i in range(80):
		if bool(_js("window.parkstadPush.checked")):
			break
		# al weggereden uit het menu? Dan is er geen boom meer, en get_tree() op niets laat de
		# webversie bevriezen (24-12)
		if not is_inside_tree():
			return {}
		await get_tree().create_timer(0.1, true).timeout
	var raw = _js("window.parkstadPush.sub")
	var d = JSON.parse_string(String(raw)) if raw != null and String(raw) != "" else null
	return d if typeof(d) == TYPE_DICTIONARY else {}

# Sleutel van de server ophalen (nodig voor "Meldingen aan").
func load_key() -> bool:
	if not _web:
		return false
	if String(_js("window.parkstadPush.key")) != "":
		return true
	var key: String = await Game.account.push_key()
	if key == "":
		return false
	_js("window.parkstadPush.key = %s" % JSON.stringify(key))
	return true

# Abonnement en keuzes naar de server (na "Meldingen aan", een andere keuze, of bij het openen).
func send(sub: Dictionary) -> String:
	if sub.is_empty():
		return "Geen abonnement"
	var r: Dictionary = await Game.account.push_set(sub, kinds())
	if r.has("error"):
		return String(r["error"])
	return ""

# Menu geopend: abonnement opnieuw doorgeven (ander profiel, nieuwe sleutels van de browser).
func resync() -> void:
	var sub: Dictionary = await subscription()
	if not sub.is_empty():
		await send(sub)

func turn_off() -> void:
	var sub: Dictionary = await subscription()
	_js("window.parkstadPush.off()")
	if not sub.is_empty():
		await Game.account.push_off(String(sub.get("endpoint", "")))

func test() -> String:
	var sub: Dictionary = await subscription()
	if sub.is_empty():
		return "Meldingen staan niet aan"
	var r: Dictionary = await Game.account.push_test(String(sub.get("endpoint", "")))
	return String(r.get("error", ""))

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
		_js("window.parkstadPush.place(%s)" % ("true," + place.substr(2) if show else "false"))
	var r = _js("window.parkstadPush.result")
	if r == null or String(r) == "" or busy:
		return
	_js("window.parkstadPush.result = ''")
	var res := String(r)
	if res == "on":
		busy = true
		var err: String = await send(await subscription())
		busy = false
		changed.emit("Meldingen staan aan!" if err == "" else "Aangezet, maar de server gaf: " + err)
	elif res == "denied":
		changed.emit("Meldingen zijn geblokkeerd. Zet ze aan bij de instellingen van je telefoon of browser.")
	elif res == "dismissed":
		changed.emit("Geen toestemming gegeven.")
	elif res == "off":
		changed.emit("Meldingen staan uit.")
	elif res.begins_with("error:"):
		changed.emit("Aanzetten lukte niet (%s)" % res.substr(6))

func _exit_tree() -> void:
	if _web:
		_js("window.parkstadPush && window.parkstadPush.place(false)")
