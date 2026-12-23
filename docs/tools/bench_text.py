"""Reads every text in texts.json from a rendered screenshot, with the model the app uses for screen translation, and counts wrong characters.
bench_text.py <tools folder with shoot> <work folder>     needs Pillow, the model and build.noindex/python, see bench.py
column = narrow and hyphenated like a journal, slide = light on dark, small = 13 px on a normal display, scan = grey paper, tilted, blurred, with noise.
Line breaks, spaces and the style of quotes and dashes do not count; everything else does, a hyphen left over from the end of a line too."""
import json, os, random, re, statistics, subprocess, sys, time, unicodedata, urllib.request
from pathlib import Path
from PIL import Image, ImageFilter
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[1]; BIN, W = Path(sys.argv[1]), Path(sys.argv[2]); W.mkdir(parents=True, exist_ok=True)
T = json.loads((HERE / "texts.json").read_text()); SUP = Path.home() / "Library/Application Support/PaddleOCR-VL"
CSS = """body{margin:0}div{display:table;background:#fff;color:#161616;font-family:'STIX Two Text','Songti TC';line-height:1.5}
.column{width:300px;padding:14px 18px;font-size:16px;text-align:justify;hyphens:auto;-webkit-hyphens:auto}.slide{width:760px;padding:30px 40px;font:28px/1.45 -apple-system;background:#13211F;color:#EAF1EC}
.small{width:520px;padding:10px 14px;font:13px/1.5 -apple-system}.scan{width:560px;padding:26px 34px;font-size:19px}"""
(W / "text.html").write_text(f"<!doctype html><meta charset=utf-8><style>{CSS}</style>" + "".join(f"<div class={k} lang={l} data-shot='{i:02d}'>{t}</div>" for i, (l, k, t) in enumerate(T)))
subprocess.run([BIN / "shoot", W / "text.html", W / "text"], check=True, stdout=subprocess.DEVNULL)
random.seed(1)
for i, (_, k, _) in enumerate(T):
    f = W / "text" / f"{i:02d}.png"; im = Image.open(f).convert("RGBA"); im = Image.alpha_composite(Image.new("RGBA", im.size, "white"), im).convert("RGB")
    if k == "small": im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    if k == "scan":
        im = im.convert("L").rotate(.8, Image.BICUBIC, expand=True, fillcolor=255).filter(ImageFilter.GaussianBlur(1.6)).point(lambda v: 45 + v * 175 // 255)
        noise = Image.effect_noise(im.size, 34); im = Image.blend(im, noise, .22).convert("RGB")
    im.save(f)

env = {**os.environ, "CATERPRET_TOKEN": "bench", "CATERPRET_PARENT_PID": str(os.getpid()), "HF_HUB_OFFLINE": "1", "TRANSFORMERS_OFFLINE": "1", "HF_HOME": str(W / "hf")}
srv = subprocess.Popen([ROOT / "build.noindex/python/bin/CaterpretEngine", "-I", "-B", ROOT / "engine/ocr_server.py", "--model", SUP / "models/PaddleOCR-VL-1.6-5bit"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=env, text=True)
try:
    port = srv.stdout.readline().split()[1]

    def ocr(i):
        q = urllib.request.Request(f"http://127.0.0.1:{port}/ocr", json.dumps({"image": str(W / "text" / f"{i:02d}.png"), "task": "text"}).encode(), {"X-Token": "bench"}); t = time.time()
        with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(q, timeout=60) as r: return json.load(r)["latex"].strip(), time.time() - t
    ocr(0); got = [ocr(i) for i in range(len(T))]
finally:
    srv.terminate()


def plain(s):
    s = unicodedata.normalize("NFKC", s); s = re.sub("[‐‑–—−]", "-", s); s = re.sub("[’‘`]", "'", s); return re.sub(r"\s", "", s)


def wrong(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        last, row[0] = row[0], i
        for j, y in enumerate(b, 1): last, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, last + (x != y))
    return row[-1]


out = [{"language": l, "kind": k, "characters": len(plain(t)), "wrong": wrong(plain(t), plain(g)), "seconds": round(s, 2), "text": t, "read": g} for (l, k, t), (g, s) in zip(T, got)]
(W / "result_text.json").write_text(json.dumps(out, ensure_ascii=False, indent=1))
for r in out: print(r["language"], r["kind"], f"{r['wrong']}/{r['characters']}", r["seconds"], "" if not r["wrong"] else r["read"])
n, bad = sum(r["characters"] for r in out), sum(r["wrong"] for r in out)
print(f"{sum(not r['wrong'] for r in out)} of {len(out)} without a mistake; {bad} of {n} characters wrong; median {statistics.median(r['seconds'] for r in out):.1f} s")
