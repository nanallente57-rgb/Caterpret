"""Reads the demo formula with the local model, twice: the first call loads it, the second shows the everyday speed."""
import json, os, subprocess, sys, time, urllib.request
from pathlib import Path
W = Path(sys.argv[1]).resolve(); ROOT = Path(__file__).resolve().parents[2]; SUP = Path.home() / "Library/Application Support/PaddleOCR-VL"
env = {**os.environ, "CATERPRET_TOKEN": "demo", "CATERPRET_PARENT_PID": str(os.getpid()), "HF_HUB_OFFLINE": "1", "TRANSFORMERS_OFFLINE": "1", "HF_HOME": str(W / "hf")}
t0 = time.time()
srv = subprocess.Popen([ROOT / "build.noindex/python/bin/CaterpretEngine", "-I", "-B", ROOT / "engine/ocr_server.py", "--model", SUP / "models/PaddleOCR-VL-1.6-5bit"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=env, text=True)
try:
    port, times = srv.stdout.readline().split()[1], []
    for _ in range(4):
        t = time.time()
        q = urllib.request.Request(f"http://127.0.0.1:{port}/ocr", json.dumps({"image": str(W / "en/formula.png"), "task": "formula"}).encode(), {"X-Token": "demo"})
        latex = json.load(urllib.request.build_opener(urllib.request.ProxyHandler({})).open(q, timeout=60))["latex"]
        times.append(time.time() - (t if times else t0))
finally:
    srv.terminate()
tex = json.loads(subprocess.run([W / "convert", ROOT / "Resources/temml.min.js"], input=json.dumps({"raw": latex}), capture_output=True, text=True, check=True).stdout)["latex"]
print(json.dumps({"latex": tex, "seconds": sorted(times[1:])[1], "first": times[0]}))
