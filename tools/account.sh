#!/bin/sh
# Beheer van online accounts (zie accounts/src/index.js), voor verzoeken van spelers.
#   tools/account.sh inzien  K7QX-3MPA   alles wat er van dat account bewaard is (ook als
#                                        bestand accounts/inzage_<code>.json, om op te sturen)
#   tools/account.sh wissen  K7QX-3MPA   account met voortgang, apparaten en Google-koppeling weg
#   tools/account.sh herstel K7QX-3MPA   koppelcode (10 min) om op een nieuw apparaat in te vullen
# De sleutel staat in accounts/.admin_key (niet in git); op de server als geheim ADMIN_KEY.
set -e
cd "$(dirname "$0")/.."
KEY=$(cat accounts/.admin_key)
SERVER="${ACCOUNTS_SERVER:-https://cliffwings-accounts.cliffwings.workers.dev}"
ID=$(echo "$2" | tr 'a-z' 'A-Z' | tr -cd 'A-Z0-9')
[ -n "$ID" ] || { echo "Gebruik: tools/account.sh inzien|wissen|herstel <accountcode>"; exit 1; }
post() { curl -s -X POST -H "Authorization: Bearer $KEY" -H "Content-Type: application/json" -d "{\"account\":\"$ID\"}" "$SERVER/admin/$1"; }
case "$1" in
	inzien)
		post show > "accounts/inzage_$ID.json"
		python3 - "accounts/inzage_$ID.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
if "error" in d:
    print(d["error"]); sys.exit(1)
print("Account", d["account"], "aangemaakt", d["created"][:10])
print("Apparaten:", len(d["devices"]), " ".join("(laatst %s)" % x["last_seen"][:10] for x in d["devices"]))
print("Google:", "ja, sinds " + d["google"][0]["linked"][:10] if d["google"] else "nee")
for s in d["saves"]:
    print("Spel %s, bijgewerkt %s:" % (s["game"], s["updated"][:16].replace("T", " ")))
    for pid, p in s["data"].get("profiles", {}).items():
        prof = p.get("profile", {})
        print("  profiel %s, geld %s, auto's %s" % (prof.get("name", "?").strip('"'), prof.get("money", "0"), prof.get("owned", "[]")))
print("Volledig bestand:", sys.argv[1], "(dit kun je opsturen; daarna weggooien)")
PY
		;;
	wissen)
		printf "Account %s met alle voortgang wissen? Dit kan niet terug. Typ ja: " "$ID"
		read answer
		[ "$answer" = "ja" ] && post delete && echo || echo "Niet gewist."
		;;
	herstel)
		post link | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("error") or "Koppelcode: %s (10 minuten geldig; in het spel bij Profiel > Code invoeren)" % d["code"])'
		;;
	*)
		echo "Gebruik: tools/account.sh inzien|wissen|herstel <accountcode>"; exit 1 ;;
esac
