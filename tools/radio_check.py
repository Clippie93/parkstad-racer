# Alle portofoonstukjes uitschrijven met Whisper en vergelijken met de bedoelde tekst.
import sys, re, glob, os, difflib, json
import numpy as np, soundfile as sf, whisper, torch
src = open(sys.argv[1]).read()
src = src[:src.index("dev = ")]
src = src.replace("out, ref = sys.argv[1], sys.argv[2]", "").replace("os.makedirs(out, exist_ok=True)", "")
env = {}
exec(src, env)
texts = {**env["oc"], **env["unit"]}
folder = sys.argv[2]
names = sys.argv[3].split(",") if len(sys.argv) > 3 and sys.argv[3] else sorted(texts)
m = whisper.load_model("small")
def norm(t):
    t = t.lower().replace("o.c.", "oc").replace("o.c", "oc").replace("21-12", "eenentwintig twaalf").replace("21.12", "eenentwintig twaalf").replace("2112", "eenentwintig twaalf")
    t = re.sub(r"[^a-zà-ÿ0-9 ]", " ", t)
    return t.split()
res = {}
for n in names:
    f = f"{folder}/{n}.wav"
    if not os.path.exists(f):
        continue
    a, sr = sf.read(f, dtype="float32")
    if sr != 16000:
        import torchaudio
        a = torchaudio.functional.resample(torch.from_numpy(a), sr, 16000).numpy()
    r = m.transcribe(a, language="nl", fp16=False, temperature=0.0)
    got = r["text"].strip()
    want, have = norm(texts[n]), norm(got)
    sm = difflib.SequenceMatcher(None, want, have)
    extra_end = len(have) - (sm.get_matching_blocks()[-2].b + sm.get_matching_blocks()[-2].size) if len(sm.get_matching_blocks()) > 1 else len(have)
    res[n] = {"score": round(sm.ratio(), 2), "extra_end": extra_end, "got": got}
    print(f"{sm.ratio():.2f} +{extra_end} {n}: {got}", flush=True)
json.dump(res, open(sys.argv[4] if len(sys.argv) > 4 else "check.json", "w"), indent=1, ensure_ascii=False)
