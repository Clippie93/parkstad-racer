#!/usr/bin/env python3
# Kerstmuziek voor het menu (zie scripts/xmas.gd): het refrein van Jingle Bells (James Lord
# Pierpont, 1857, vrij van auteursrecht), helemaal zelf opgebouwd uit klokjes, een zachte
# baslijn, akkoorden op de tweede en vierde tel en arrensleebellen. 16 maten op 120 tellen
# per minuut: 32 s (net als de gewone menumuziek), en de staart van de laatste noten loopt
# door in het begin, zodat de lus naadloos is.
# Gebruik: python3 tools/xmas_music.py assets/xmas_music.wav
import array, math, random, sys, wave

SR = 22050
BPM = 120.0
BEAT = 60.0 / BPM
BARS = 16
LOOP = BARS * 4 * BEAT              # het hele refrein: 32 s
N = int(LOOP * SR)

def midi(n): return 440.0 * 2 ** ((n - 69) / 12.0)
C4, D4, E4, F4, G4, A4, B4 = 60, 62, 64, 65, 67, 69, 71
C5 = 72

# melodie: (noot, lengte in tellen); None = rust
MEL1 = [(E4,1),(E4,1),(E4,2), (E4,1),(E4,1),(E4,2), (E4,1),(G4,1),(C4,1.5),(D4,0.5), (E4,4),
        (F4,1),(F4,1),(F4,1.5),(F4,0.5), (F4,1),(E4,1),(E4,1),(E4,0.5),(E4,0.5), (E4,1),(D4,1),(D4,1),(E4,1), (D4,2),(G4,2)]
MEL2 = [(E4,1),(E4,1),(E4,2), (E4,1),(E4,1),(E4,2), (E4,1),(G4,1),(C4,1.5),(D4,0.5), (E4,4),
        (F4,1),(F4,1),(F4,1),(F4,1), (F4,1),(E4,1),(E4,1),(E4,0.5),(E4,0.5), (G4,1),(G4,1),(F4,1),(D4,1), (C4,4)]
# akkoord per maat (grondtoon, soort)
CH1 = ["C","C","C","C","F","C","D7","G"]
CH2 = ["C","C","C","C","F","C","G7","C"]
CHORDS = {"C": [48, 52, 55], "F": [53, 57, 60], "G": [43, 47, 50], "G7": [43, 47, 53], "D7": [50, 54, 60]}

L = array.array("f", [0.0]) * N
R = array.array("f", [0.0]) * N

def add(t0, samples, pan=0.0, gain=1.0):
    i0 = int(t0 * SR)
    gl = gain * math.cos((pan + 1) * math.pi / 4)
    gr = gain * math.sin((pan + 1) * math.pi / 4)
    for k, v in enumerate(samples):
        i = (i0 + k) % N           # naadloze lus: de staart loopt door in het begin
        L[i] += v * gl
        R[i] += v * gr

def bell(f, dur, bright=1.0):
    # klokje/celesta: grondtoon met een paar niet-harmonische boventonen, snel uitstervend
    n = int(min(dur + 1.2, 2.5) * SR)
    parts = [(1.0, 1.0, 2.2), (2.0, 0.45 * bright, 3.5), (3.0, 0.18 * bright, 5.0), (4.2, 0.12 * bright, 7.0)]
    out = []
    for k in range(n):
        t = k / SR
        a = min(1.0, t / 0.004)
        v = 0.0
        for m, g, d in parts:
            v += g * math.sin(2 * math.pi * f * m * t) * math.exp(-d * t)
        out.append(v * a * 0.33)
    return out

def bass(f, dur):
    n = int(dur * SR)
    out = []
    for k in range(n):
        t = k / SR
        env = min(1.0, t / 0.01) * math.exp(-2.0 * t) * min(1.0, (dur - t) / 0.05)
        out.append((math.sin(2 * math.pi * f * t) + 0.25 * math.sin(4 * math.pi * f * t)) * env * 0.42)
    return out

def stab(notes, dur):
    # zachte akkoordtik (driehoeksgolf) op de tweede en vierde tel
    n = int(dur * SR)
    out = []
    for k in range(n):
        t = k / SR
        env = min(1.0, t / 0.008) * math.exp(-6.0 * t)
        v = 0.0
        for no in notes:
            ph = (midi(no) * t) % 1.0
            v += (4 * abs(ph - 0.5) - 1)
        out.append(v * env * 0.07)
    return out

rng = random.Random(1857)
def jingle(gain):
    # arrensleebellen: kort ruisje, hoog gefilterd, met een metalige klank
    n = int(0.16 * SR)
    out = []
    prev = 0.0
    for k in range(n):
        t = k / SR
        w = rng.uniform(-1, 1)
        hp = w - prev
        prev = w
        ring = math.sin(2 * math.pi * 5200 * t) * 0.5 + math.sin(2 * math.pi * 7300 * t) * 0.3
        out.append((hp * 0.6 + ring * 0.4) * math.exp(-28 * t) * gain)
    return out

def render_chorus(t0, mel, chords, octave_up=False):
    t = t0
    for note, beats in mel:
        if note is not None:
            add(t, bell(midi(note + (12 if octave_up else 0)), beats * BEAT, 1.0), pan=0.15, gain=1.0)
        t += beats * BEAT
    for b, ch in enumerate(chords):
        tb = t0 + b * 4 * BEAT
        notes = CHORDS[ch]
        root = notes[0] - 12
        add(tb, bass(midi(root), 1.8 * BEAT), pan=-0.1)
        add(tb + 2 * BEAT, bass(midi(root + 7), 1.8 * BEAT), pan=-0.1)
        for off in (1, 3):
            add(tb + off * BEAT, stab([x + 12 for x in notes], 0.9 * BEAT), pan=-0.35)

# het refrein: twee helften van 8 maten, de tweede een octaaf hoger (helderder)
half = 8 * 4 * BEAT
render_chorus(0.0, MEL1, CH1)
render_chorus(half, MEL2, CH2, octave_up=True)
# arrensleebellen op elke achtste, accent op de tellen
for k in range(int(LOOP / (BEAT / 2))):
    add(k * BEAT / 2, jingle(0.22 if k % 2 == 0 else 0.12), pan=0.45 if k % 4 < 2 else 0.3)

# een beetje galm (twee terugkoppelende vertragingen), ook naadloos
for buf, d1, d2 in ((L, 0.137, 0.211), (R, 0.149, 0.193)):
    for d in (d1, d2):
        k = int(d * SR)
        for _ in range(2):
            for i in range(N):
                buf[i] += buf[(i - k) % N] * 0.22

peak = max(max(abs(x) for x in L), max(abs(x) for x in R))
g = 0.85 / peak
out = array.array("h")
for i in range(N):
    out.append(int(L[i] * g * 32767))
    out.append(int(R[i] * g * 32767))
w = wave.open(sys.argv[1], "wb")
w.setnchannels(2)
w.setsampwidth(2)
w.setframerate(SR)
w.writeframes(out.tobytes())
w.close()
print("klaar: %.1f s" % (N / SR))
