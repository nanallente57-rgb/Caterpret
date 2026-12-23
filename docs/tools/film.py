"""Three lines of a film that does not exist, spoken by two macOS voices; the app listens and translates. film.py <work folder>
Writes <work>/film.wav and <work>/film.json: {"zh-Hant": [[heard, translated], ...], "zh-Hans": [...]}"""
import json, re, subprocess, sys, wave
from pathlib import Path
W = Path(sys.argv[1]); APP = W / "Caterpret.app/Contents/MacOS/Caterpret"
LINES = [("Daniel", "The light went out at midnight."), ("Samantha", "Nobody has lived up there for thirty years."), ("Daniel", "Then who just turned it back on?")]
sound = b""
for i, (voice, line) in enumerate(LINES):
    subprocess.run(["say", "-v", voice, "-r", "165", "-o", W / "line.aiff", line], check=True)
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@24000", "-c", "1", W / "line.aiff", W / "line.wav"], check=True)
    with wave.open(str(W / "line.wav")) as w: sound += w.readframes(w.getnframes()) + bytes(2 * 26400)
with wave.open(str(W / "film.wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(24000); w.writeframes(sound)
runs = {h: subprocess.Popen([APP, "--transcribe", W / "film.wav", "en-US", h], stdout=subprocess.PIPE, text=True) for h in ("zh-Hant", "zh-Hans")}
out = {h: [[o["final"], o["translation"]] for o in map(json.loads, re.findall(r"\{.*?\n\}", p.communicate(timeout=60)[0], re.S)) if "final" in o] for h, p in runs.items()}
(W / "film.json").write_text(json.dumps(out, ensure_ascii=False, indent=1)); print(json.dumps(out, ensure_ascii=False))
