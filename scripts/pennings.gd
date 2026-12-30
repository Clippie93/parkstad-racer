extends RefCounted
# Mijnpenningen (30-12, jouw idee): verzamelprijzen, los van de medailles per rit. Mijnwerkers
# hadden een penning met hun eigen nummer; op die van jou staat je startnummer. Elke penning
# heeft vier rangen, zoals de rangen in de mijn. Daarnaast drie geheime, die je pas ziet als
# je ze hebt.
#
# Opslag per profiel (en in de sync, zie account_sync.gd merge_key):
#   "count"    tellers. ADD telt op over apparaten, de rest is het hoogste van de apparaten.
#   "penning"  hoogste rang die al is uitgereikt (dan niet nog eens melden en betalen).
# Wat het spel al bewaarde (vlaaien, doelen, medailles, daguitdagingen) telt meteen mee.

const RANKS := ["", "Sleper", "Houwer", "Meesterhouwer", "Opzichter"]
const COLORS := [Color("4f5966"), Color("c98a4b"), Color("d7dde2"), Color("f2c94c"), Color("7fd4e8")]
const REWARD := [0, 250, 500, 1000, 2500]
const SECRET_REWARD := 1000
const SECRET_COLOR := Color("d58cff")
# Speciale lak voor je eerste penning als Opzichter (Catalog.SPECIAL_PAINTS).
const PAINT := "opzichter"

# [id, naam, uitleg, [Sleper, Houwer, Meesterhouwer, Opzichter]]
const LIST := [
	["tijdrit", "Tijdritten", "Tijdritten uitgereden", [10, 50, 100, 500]],
	["race", "Races", "Races uitgereden", [10, 50, 100, 250]],
	["win", "Zeges", "Races gewonnen", [1, 10, 50, 100]],
	["goudrace", "Goud in races", "Per gebied en per niveau", [1, 8, 16, 24]],
	["goudrit", "Goud in tijdritten", "Per gebied", [1, 3, 5, 8]],
	["netjes", "Netjes gereden", "Race zonder straf of aanrijding", [1, 10, 25, 50]],
	["politie", "Ontsnapt", "Politie afgeschud in een race", [1, 10, 25, 50]],
	["dagen", "Daguitdagingen", "Dagen gereden", [5, 25, 100, 365]],
	["reeks", "Dagen op rij", "Langste reeks daguitdagingen", [3, 7, 30, 100]],
	["dagzege", "Dagzeges", "Eerste, met minstens 2 spelers", [1, 10, 25, 50]],
	["vlaai", "Vlaaien", "Gevonden bij vrij rijden", [10, 25, 50, 80]],
	["maand", "Maandkampioen", "Meeste punten in een maand", [1, 3, 6, 12]],
	["ster", "Gouden sterren", "Gebieden met alle doelen", [1, 3, 5, 8]],
]
const SECRETS := [
	["koempel", "Koempel", "Samen een race uitgereden"],
	["gluckauf", "Glück auf", "Netjes gewonnen op Moeilijk"],
	["garage", "Verzamelaar", "Alle auto's in je garage"],
]
# Tellers die per rit eentje omhoog gaan: op twee apparaten gereden = bij elkaar opgeteld.
const ADD := ["tijdrit", "race", "win", "netjes", "politie"]

static func total() -> int:
	return LIST.size() * (RANKS.size() - 1) + SECRETS.size()

static func rank_for(steps: Array, value: int) -> int:
	var r := 0
	for s in steps:
		if value >= int(s):
			r += 1
	return r
