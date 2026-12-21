# Alle portofoonstukjes (assets/radio) met Chatterbox Multilingual (MIT, draait lokaal).
# Gebruik: radio_voices.py <uitmap> <stemvoorbeeld eenheid.wav> [alleen,deze,namen]
# Daarna per bestand: python3 tools/radio_clip.py <uitmap>/x.wav assets/radio/x.wav
# Meldkamer (OC) = standaardstem; eenheid 21-12 = stem nagedaan van een voorbeeld
# (wij gebruikten de Mac-stem: say -v Xander -o ref.wav --data-format=LEI16@24000 "...").
# Setuptools < 81 nodig (het watermerk van Chatterbox gebruikt pkg_resources).
# SEED=<getal> geeft een andere uitspraak als een stukje mislukt is.
import sys, os, torch, torchaudio as ta
from chatterbox.mtl_tts import ChatterboxMultilingualTTS
out, ref = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
RN = "Eenentwintig twaalf"
places = {"heerlen": "in Heerlen", "kerkrade": "in Kerkrade", "landgraaf": "in Landgraaf", "brunssum": "in Brunssum",
          "simpelveld": "in Simpelveld", "voerendaal": "in Voerendaal", "beekdaelen": "in Beekdaelen", "finale": "op de Buitenring"}
colours = ["zwarte", "witte", "grijze", "donkerrode", "rode", "bruine", "oranje", "gele", "donkergroene", "groene",
           "lichtblauwe", "donkerblauwe", "blauwe", "paarse", "roze"]
oc = {
    "oc_call": f"{RN}, O.C. Spoedmelding met toestemming.",
    "oc_koppel": "Ik koppel je aan de melding. Over.",
    "oc_ack": f"{RN}, O.C., begrepen. Over.",
    "oc_ack_sig": f"{RN}, O.C., begrepen. Ik geef het signalement door aan de andere eenheden. Over.",
}
for k, p in places.items():
    oc[f"oc_flits_{k}"] = f"Voertuig geflitst met extreem hoge snelheid {p}."
    if k != "finale":  # op de Buitenring rijden geen fietsers en scooters
        oc[f"oc_fiets_{k}"] = f"Aanrijding met een fietser {p}, voertuig rijdt door."
        oc[f"oc_scooter_{k}"] = f"Aanrijding met een scooter {p}, voertuig rijdt door."
    oc[f"oc_motor_{k}"] = f"Aanrijding met een motorrijder {p}, voertuig rijdt door."
    # tweede of volgende achtervolging in dezelfde race
    oc[f"oc_wederom_{k}"] = f"Voertuig wederom geflitst met extreem hoge snelheid {p}."
for c in colours:
    oc[f"oc_sig_{c}"] = f"Het betreft een {c} personenauto."
# roze aan het eind: anders werd het "rozen personenauto"
oc["oc_sig_roze"] = "Het betreft een personenauto in de kleur roze."
oc["oc_veiligheid"] = f"{RN}, O.C., begrepen. Denk om uw veiligheid. Over."
oc["oc_staken"] = f"{RN}, O.C. In verband met de veiligheid wordt de achtervolging gestaakt. Over."
# vervolg: wat er de vorige keer gebeurde (race.gd spawn_police)
oc["oc_eerder_kwijt"] = "Het betreft het voertuig dat eerder uit zicht raakte."
oc["oc_eerder_gestaakt"] = "Het betreft het voertuig van de eerder gestaakte achtervolging."
oc["oc_eerder_staande"] = "Bestuurder is eerder vandaag al staande gehouden."
oc["oc_eerder_weer"] = "Het betreft wederom hetzelfde voertuig."
oc["oc_koppel_opnieuw"] = "Ik koppel je opnieuw aan de melding. Over."
unit = {
    "u_opnieuw": f"O.C., {RN}, begrepen. Wij pakken 'm opnieuw op. Over.",
    "u_kijken": f"O.C., {RN}, begrepen. Wij gaan kijken. Over.",
    "u_zicht": f"O.C., {RN}. Verdachte in zicht, wij zetten de achtervolging in. Over.",
    "u_stop": f"O.C., {RN}. Wij zitten ervoor en geven een stopteken. Over.",
    "u_roekeloos": f"O.C., {RN}. Voertuig blijft doorrijden en vertoont roekeloos rijgedrag. Over.",
    "u_staande": f"O.C., {RN}. Voertuig staat stil, bestuurder staande gehouden. Wij gaan over tot aanhouding. Over.",
    "u_kwijt": f"O.C., {RN}. Voertuig uit zicht, wij zijn hem kwijt. Achtervolging gestaakt. Over.",
    "u_staken": f"O.C., {RN}, begrepen. Wij staken de achtervolging. Over.",
}
# meldingen tijdens de achtervolging, afwisselend "voertuig" (v) en "verdachte" (d)
for sub, who in (("v", "Voertuig"), ("d", "Verdachte")):
    unit[f"u_rood_{sub}"] = f"O.C., {RN}. {who} negeert het rode verkeerslicht. Over."
    unit[f"u_lamp_{sub}"] = f"O.C., {RN}. {who} rijdt een lantaarnpaal omver. Over."
    unit[f"u_snel_{sub}"] = f"O.C., {RN}. {who} rijdt met zeer hoge snelheid. Over."
    unit[f"u_berm_{sub}"] = f"O.C., {RN}. {who} rijdt door de berm. Over."
    unit[f"u_spook_{sub}"] = f"O.C., {RN}. {who} rijdt op de verkeerde weghelft. Over."
    unit[f"u_uitzicht_{sub}"] = f"O.C., {RN}. {who} raakt uit zicht. Over."
    for w in ("personenauto", "bestelbus", "fietser", "scooter", "motorrijder"):
        unit[f"u_aanr_{w}_{sub}"] = f"O.C., {RN}. {who} veroorzaakt een aanrijding met een {w}. Over."
# Na jouw luisterronde (21-12): bij deze twee klonk "O.C." als "oh sie"; "O-C" geeft "oh see".
for k in ("oc_staken", "u_aanr_motorrijder_v"):
    for g in (oc, unit):
        if k in g:
            g[k] = g[k].replace("O.C.", "O-C")
# Gekozen opnames met een andere seed dan 1 (21-12, door jou gekozen uit varianten).
SEEDS = {"oc_fiets_beekdaelen": 13, "oc_fiets_landgraaf": 11, "oc_motor_finale": 12, "oc_scooter_brunssum": 11,
         "oc_sig_gele": 13, "u_lamp_v": 13, "u_opnieuw": 13, "u_stop": 13, "oc_sig_roze": 11, "oc_staken": 11,
         "u_aanr_motorrijder_v": 11, "oc_motor_simpelveld": 11, "u_aanr_personenauto_d": 16}
# Met de hand afgemaakt (21-12):
# - oc_call: los ingesproken "Eenentwintig twaalf, O-C." (seed 13) en "Spoedmelding met toestemming."
#   (seed 11), elk tot de eerste stilte, met 0,35 s stilte ertussen; als één zin sloeg de stem
#   de komma en de punt over.
# - oc_motor_simpelveld: na "rijdt door." afgeknipt (er kwam nog een brabbelwoord achteraan).
dev = "mps" if torch.backends.mps.is_available() else "cpu"
m = ChatterboxMultilingualTTS.from_pretrained(device=dev)
only = set(sys.argv[3].split(",")) if len(sys.argv) > 3 else None
for group, voice in ((oc, None), (unit, ref)):
    for k, t in group.items():
        if only and k not in only:
            continue
        torch.manual_seed(int(os.environ.get("SEED", SEEDS.get(k, 1))))
        w = m.generate(t, language_id="nl", audio_prompt_path=voice, exaggeration=0.45, cfg_weight=0.5)
        w = ta.functional.resample(w, m.sr, 22050)
        ta.save(f"{out}/{k}.wav", w, 22050, encoding="PCM_S", bits_per_sample=16)
        print("klaar", k, flush=True)
