"""Reads every formula in formulas.json from a rendered screenshot with the app's local model, checks the result.
bench.py <tools folder with shoot, convert> <work folder>
Needs the model (download it in the app) and build.noindex/python (made by build.sh). Build the two helpers first, in the project folder:
  swiftc -o <tools folder>/shoot docs/tools/shoot.swift
  swiftc -o <tools folder>/convert docs/tools/convert.swift Sources/MathML.swift Sources/L10n.swift
- same: the formula that came back has the same structure and symbols as the original (spacing and bracket size are ignored)
- word: Word's own mathml2omml.xsl (inside Microsoft Word.app) turns the pasted MathML into an equation"""
import json, os, re, statistics, subprocess, sys, time, urllib.request
from pathlib import Path
import xml.etree.ElementTree as ET
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[1]; BIN, W = Path(sys.argv[1]), Path(sys.argv[2]); W.mkdir(parents=True, exist_ok=True)
F = json.loads((HERE / "formulas.json").read_text())
SUP = Path.home() / "Library/Application Support/PaddleOCR-VL"
XSL = "/Applications/Microsoft Word.app/Contents/Resources/mathml2omml.xsl"
STYLE = "body{margin:0;background:#fff}div{display:inline-block;padding:14px 22px;background:#fff;color:#111;font-size:20px}math{font-family:'STIX Two Math'}span{display:block}mover>mo[class*=wbk]{height:.25em;display:block math}"   # last rule: WebKit draws accents too high


def convert(raws):
    p = subprocess.run([BIN / "convert", ROOT / "Resources/temml.min.js"], input="".join(json.dumps({"raw": r}) + "\n" for r in raws), capture_output=True, text=True, check=True)
    return [json.loads(l) for l in p.stdout.splitlines()]


def shoot(mathml, name):
    h = W / f"{name}.html"
    h.write_text(f"<!doctype html><meta charset=utf-8><style>{STYLE}</style>" + "".join(f"<span><div data-shot='{i:02d}'>{m}</div></span>" for i, m in enumerate(mathml)))
    subprocess.run([BIN / "shoot", h, W / name], check=True, stdout=subprocess.DEVNULL)


src = convert([t for _, t in F]); shoot([r["mathml"] for r in src], "original")
env = {**os.environ, "CATERPRET_TOKEN": "bench", "CATERPRET_PARENT_PID": str(os.getpid()), "HF_HUB_OFFLINE": "1", "TRANSFORMERS_OFFLINE": "1", "HF_HOME": str(W / "hf")}
srv = subprocess.Popen([ROOT / "build.noindex/python/bin/CaterpretEngine", "-I", "-B", ROOT / "engine/ocr_server.py", "--model", SUP / "models/PaddleOCR-VL-1.6-5bit"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=env, text=True)
try:
    port = srv.stdout.readline().split()[1]

    def ocr(i):
        q = urllib.request.Request(f"http://127.0.0.1:{port}/ocr", json.dumps({"image": str(W / "original" / f"{i:02d}.png"), "task": "formula"}).encode(), {"X-Token": "bench"})
        t = time.time()
        with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(q, timeout=60) as r:
            return json.load(r)["latex"], time.time() - t
    ocr(0)                                  # the first one also warms the model up
    got = [ocr(i) for i in range(len(F))]
finally:
    srv.terminate()
res = convert([g[0] for g in got]); shoot([r["mathml"] for r in res], "read")


def tree(el):
    """MathML as nested lists: grouping rows dissolve, spaces and sizes go"""
    tag = el.tag.split("}")[-1]
    if tag == "mspace": return []
    kids = [tree(c) for c in el]
    if tag in ("math", "mrow", "mstyle", "mpadded"): return [x for k in kids for x in k]
    text = re.sub(r"\s|[\u2061-\u2064]", "", el.text or "")
    if not kids: return [text] if text else []
    if tag in ("mover", "munder", "munderover"): tag = tag.replace("munder", "msub").replace("subover", "subsup")
    return [[tag] + kids]


def flat(mml):
    return json.dumps(tree(ET.fromstring(mml)), ensure_ascii=False) if mml else ""


rows = []
for i, ((name, tex), g, r) in enumerate(zip(F, got, res)):
    same = flat(src[i]["word"]) == flat(r["word"])
    (W / "m.xml").write_text(r["word"])
    x = subprocess.run(["xsltproc", "--nonet", XSL, W / "m.xml"], capture_output=True, text=True)
    word = x.returncode == 0 and "oMath" in x.stdout and bool(re.search(r"<m:t[^>]*>", x.stdout))
    rows.append({"name": name, "source": tex, "read": r["latex"], "same": same, "word": word, "seconds": round(g[1], 3)})
(W / "result.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1))
print(f"identical {sum(r['same'] for r in rows)}/{len(rows)} · Word accepts {sum(r['word'] for r in rows)}/{len(rows)} · median {statistics.median(r['seconds'] for r in rows):.2f}s · slowest {max(r['seconds'] for r in rows):.2f}s")
for i, r in enumerate(rows):
    if not (r["same"] and r["word"]): print(f"{i:02d} {r['name']} same={r['same']} word={r['word']}\n   {r['source']}\n   {r['read']}")
