#!/bin/sh
# Maakt de webexport en zet hem in de portfoliosite (public/parkstad-racer/).
# index.wasm gaat er gecomprimeerd in (index.wasm.gz) vanwege de 25 MB-limiet van
# Cloudflare; de spelpagina pakt hem in de browser uit (zie html/head_include in
# export_presets.cfg). Met PWA: op de telefoon via Delen > Zet op beginscherm.
# Daarna zelf committen en pushen in de portfolio-repo.
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Users/cliff/Downloads/Godot.app/Contents/MacOS/Godot}"
SITE="${SITE:-$HOME/Documents/SourceCode/portfolio-website-cliffwings/public/parkstad-racer}"
mkdir -p build/web
# lijst met shadersoorten voor het voorbereiden in het menu (zie scripts/shader_warm.gd); de
# save gaat naar een kladbestand, niet naar je echte voortgang
BAKE_SAVE="$(mktemp -t parkstad_bake)"
PARKSTAD_SAVE="$BAKE_SAVE" "$GODOT" --headless --path . -s tools/bake_prewarm.gd 2>&1 | grep "PREWARM" || true
rm -f "$BAKE_SAVE"
grep -q '"multi"' data/prewarm.json
"$GODOT" --headless --path . --export-release "Web" build/web/index.html
gzip -9 -n -k -f build/web/index.wasm
# Geheugen (22-12, Safari herlaadde de pagina): Godot maakt bij elk afspelen, en bij elke
# herhaling van een lus, een volledige kopie van het geluid. Safari ruimt die traag op: zo'n
# 12 MB erbij per rit. Afspelen leest alleen, dus alle spelers mogen dezelfde opname delen.
sed -i '' 's/getAudioBuffer(){return this._duplicateAudioBuffer()}/getAudioBuffer(){return this._audioBuffer}/' build/web/index.js
grep -q 'getAudioBuffer(){return this._audioBuffer}' build/web/index.js
# Shaders tegelijk vertalen (24-12, iPhone wachtte tot 17 s): lijst van alle shaders opnemen uit de
# verse export, in Chrome zonder venster (zie web/shaders.js). Lukt dat niet, dan stopt het hier.
node tools/bake_shaders.mjs build/web
# Over het hele scherm, ook langs de Dynamic Island van de iPhone (anders zwarte balken
# links en rechts); het spel houdt de knoppen zelf binnen het veilige gebied.
sed -i '' 's/initial-scale=1\.0">/initial-scale=1.0, viewport-fit=cover">/' build/web/index.html
grep -q 'viewport-fit=cover' build/web/index.html
# PWA-aanpassingen voor de portfoliosite:
#  - de service worker bewaart de gecomprimeerde wasm (die vraagt de pagina op);
#  - Cloudflare stuurt index.html door naar ./ en geeft geen losse HTML-bestanden, dus
#    de pagina heet ./ (ook als start_url) en de offlinepagina gaat er niet in.
SW=build/web/index.service.worker.js
sed -i '' -e 's/"index\.wasm"/"index.wasm.gz"/' -e 's/"index\.html"/".\/"/' -e 's/"index\.offline\.html",//' "$SW"
sed -i '' 's/"start_url":"\.\/index\.html"/"start_url":".\/"/' build/web/index.manifest.json
# de shaderlijst hoort bij deze versie van het spel, dus samen bewaren
sed -i '' 's/CACHED_FILES = \["\.\/",/&"index.shaders.js",/' "$SW"
grep -q 'CACHED_FILES = \["\./","index.shaders.js"' "$SW"
grep -q '"index.wasm.gz"' "$SW" && grep -q 'CACHED_FILES = \["\./"' "$SW" && ! grep -q '"index.offline.html"' "$SW"
grep -q '"start_url":"\./"' build/web/index.manifest.json
# pushmeldingen: tonen en openen (zie web/sw_push.js en scripts/push_notify.gd)
cat web/sw_push.js >> "$SW"
grep -q 'notificationclick' "$SW"
# Android/Chrome wil voor "App installeren" ook een icoon van 192 px (Godot maakt 144, 180
# en 512); het installatiebalkje toont hem ook. Plus een korte naam onder het icoon.
sips -z 192 192 build/web/index.512x512.png --out build/web/index.192x192.png >/dev/null
python3 - build/web/index.manifest.json <<'PY'
import json, sys
p = sys.argv[1]
m = json.load(open(p))
if not any(i.get("sizes") == "192x192" for i in m["icons"]):
    m["icons"].append({"sizes": "192x192", "src": "index.192x192.png", "type": "image/png", "purpose": "any"})
m["short_name"] = "Parkstad Racer"
m["id"] = "./"
json.dump(m, open(p, "w"), separators=(",", ":"))
PY
grep -q '"192x192"' build/web/index.manifest.json
rm -f build/web/index.offline.html
mkdir -p "$SITE"
for f in build/web/*; do
	[ "$(basename "$f")" = "index.wasm" ] && continue
	cp "$f" "$SITE/"
done
# privacyverklaring (ook nodig voor inloggen met Google): cliffwings.nl/parkstad-racer/privacy/
mkdir -p "$SITE/privacy"
cp web/privacy.html "$SITE/privacy/index.html"
ls -la "$SITE"
