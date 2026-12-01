# Opnieuw inspreken met controle: regen.py <radio_voices.py> <rawmap> <eenheid-ref> <json-opdrachten>
# opdracht: {"name": .., "prompt": pad of null (null = standaardstem OC / eenheid-ref), "must": [woorden], "only_cut": bool}
import sys, re, json, difflib
import soundfile as sf, whisper, torch, torchaudio as ta
src = open(sys.argv[1]).read()
src = src[:src.index("dev = ")].replace("out, ref = sys.argv[1], sys.argv[2]", "").replace("os.makedirs(out, exist_ok=True)", "").replace("from chatterbox.mtl_tts import ChatterboxMultilingualTTS", "")
env = {}; exec(src, env); oc, unit = env["oc"], env["unit"]; texts = {**oc, **unit}
raw, uref, jobs = sys.argv[2], sys.argv[3], json.loads(sys.argv[4])
asr = whisper.load_model("small"); tts = None
NUM = {"21-12": "eenentwintig twaalf", "21.12": "eenentwintig twaalf", "2112": "eenentwintig twaalf"}
def norm(t):
    t = t.lower()
    for k, v in NUM.items(): t = t.replace(k, v)
    return re.sub(r"[^a-zà-ÿ ]", " ", t.replace("o.c.", "oc").replace("o, c", "oc")).split()
def wnorm(w): return re.sub(r"[^a-zà-ÿ0-9]", "", w.lower())
def listen(path):
    a, sr = sf.read(path, dtype="float32")
    r = asr.transcribe(ta.functional.resample(torch.from_numpy(a), sr, 16000).numpy(), language="nl", fp16=False, temperature=0.0, word_timestamps=True)
    return a, sr, [w for s in r["segments"] for w in s["words"]]
def judge(n, words, must):
    have = [wnorm(w["word"]) for w in words]
    want = norm(texts[n])
    sm = difflib.SequenceMatcher(None, want, have)
    last = wnorm(texts[n].split()[-1])
    end_i = None
    for i, w in enumerate(have):
        if difflib.SequenceMatcher(None, w, last).ratio() >= 0.6:
            end_i = i
    ok_must = all(any(m in w for w in have) for m in must)
    return sm.ratio(), end_i, ok_must
def cut(path, a, sr, end):
    c = min(len(a), int((end + 0.18) * sr)); b = a[:c].copy(); f = int(0.04 * sr)
    b[-f:] *= torch.linspace(1, 0, f).numpy(); sf.write(path, b, sr, subtype="PCM_16"); return c / sr
for j in jobs:
    n = j["name"]; path = f"{raw}/{n}.wav"; must = j.get("must", [])
    best = None
    for t in range(0 if j.get("only_cut") else 1, 9):
        if t > 0:
            if tts is None:
                from chatterbox.mtl_tts import ChatterboxMultilingualTTS
                tts = ChatterboxMultilingualTTS.from_pretrained(device="mps" if torch.backends.mps.is_available() else "cpu")
            torch.manual_seed(300 + 13 * t + len(n))
            prompt = j.get("prompt") or (uref if n in unit else None)
            w = tts.generate(texts[n], language_id="nl", audio_prompt_path=prompt, exaggeration=0.45, cfg_weight=0.5)
            ta.save(path, ta.functional.resample(w, tts.sr, 22050), 22050, encoding="PCM_S", bits_per_sample=16)
        a, sr, words = listen(path)
        score, end_i, ok_must = judge(n, words, must)
        heard = " ".join(w["word"].strip() for w in words)
        if end_i is not None and score >= 0.7 and ok_must:
            d = cut(path, a, sr, words[end_i]["end"])
            print(f"OK  {n} poging {t} score {score:.2f} -> {d:.2f} s | {heard}", flush=True)
            break
        print(f"... {n} poging {t} score {score:.2f} must {ok_must} | {heard}", flush=True)
        if j.get("only_cut"):
            break
    else:
        print(f"NEE {n}", flush=True)
