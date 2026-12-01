# Staartje wegknippen: Whisper geeft per woord de tijd; knip vlak na het laatste woord dat
# bij de bedoelde tekst hoort. cut_tail.py <radio_voices.py> <rawmap> naam[,naam]
import sys, re, difflib
import soundfile as sf, whisper, torch, torchaudio as ta
src = open(sys.argv[1]).read()
src = src[:src.index("dev = ")].replace("out, ref = sys.argv[1], sys.argv[2]", "").replace("os.makedirs(out, exist_ok=True)", "").replace("from chatterbox.mtl_tts import ChatterboxMultilingualTTS", "")
env = {}; exec(src, env); texts = {**env["oc"], **env["unit"]}
raw = sys.argv[2]
m = whisper.load_model("small")
def norm(w):
    return re.sub(r"[^a-zà-ÿ0-9]", "", w.lower())
for n in sys.argv[3].split(","):
    path = f"{raw}/{n}.wav"
    a, sr = sf.read(path, dtype="float32")
    a16 = ta.functional.resample(torch.from_numpy(a), sr, 16000).numpy()
    r = m.transcribe(a16, language="nl", fp16=False, temperature=0.0, word_timestamps=True)
    words = [w for s in r["segments"] for w in s["words"]]
    want_last = norm(texts[n].split()[-1])
    # het laatste woord dat lijkt op het bedoelde laatste woord
    end = None
    for w in words:
        if difflib.SequenceMatcher(None, norm(w["word"]), want_last).ratio() >= 0.6:
            end = w["end"]
    if end is None:
        print(f"GEEN {n}: {' '.join(w['word'] for w in words)}")
        continue
    cut = min(len(a), int((end + 0.18) * sr))
    fade = int(0.04 * sr)
    b = a[:cut].copy()
    b[-fade:] *= torch.linspace(1, 0, fade).numpy()
    sf.write(path, b, sr, subtype="PCM_16")
    print(f"KNIP {n}: {len(a)/sr:.2f} -> {cut/sr:.2f} s | {' '.join(w['word'] for w in words)}")
