"""Draws the pages around the app's windows (paper, document, lecture slide). scenes.py <work folder>
Writes <work>/<lang>/scene.html; shoot turns it into pictures. The pages are drawn, the app windows are real."""
import json, subprocess, sys
from pathlib import Path
W = Path(sys.argv[1]); ROOT = Path(__file__).resolve().parents[3]
TEX = r"f(x)=\frac{1}{\sigma\sqrt{2\pi}}\,e^{-\frac{1}{2}\left(\frac{x-\mu}{\sigma}\right)^2}"


def mml(tex):
    p = subprocess.run([W / "convert", ROOT / "Resources/temml.min.js"], input=json.dumps({"raw": tex}), capture_output=True, text=True, check=True)
    return json.loads(p.stdout)["mathml"]


EN = "Repeated measurements never give exactly the same value. The errors are random, and when many small errors add up, they follow a bell-shaped curve. This is why the normal distribution appears in almost every field of science."
ZH = "重複測量同一個量，每次的結果都不會完全相同。這些誤差是隨機的，許多微小的誤差加在一起，就會形成鐘形曲線。因此，幾乎每個科學領域都會用到常態分布。"
DOC = {"en": ("2.3&ensp;Data analysis", "Each sample was measured 30 times. The scatter of the results was described by a normal distribution:", "where <i>σ</i> is the standard deviation of the 30 results."),
       "zh-TW": ("2.3&ensp;數據分析", "每個試樣測量 30 次，結果的離散程度以常態分布描述：", "其中 <i>σ</i> 為 30 次結果的標準差。"),
       "zh-CN": ("2.3&ensp;数据分析", "每个试样测量 30 次，结果的离散程度以正态分布描述：", "其中 <i>σ</i> 为 30 次结果的标准差。")}
CSS = """
body{margin:0;-webkit-font-smoothing:antialiased}
.s{position:relative;width:1200px;height:600px;overflow:hidden;background:#F3EFE4}
.pdf{position:absolute;left:0;top:-52px;width:900px;height:760px;background:#fff;box-shadow:0 2px 30px #0002;box-sizing:border-box;padding:84px 96px;font:21px/1.62 'STIX Two Text';color:#161616}
.pdf p{margin:0 0 18px;text-align:justify}.pdf h2{font:600 25px 'STIX Two Text';margin:0 0 16px}
.eq{display:flex;align-items:center;justify-content:center;position:relative;margin:26px 0 28px}.eq .n{position:absolute;right:0}
math{font-family:'STIX Two Math';font-size:1.16em}
.doc{position:absolute;left:130px;top:34px;width:940px;height:760px;background:#fff;box-shadow:0 2px 30px #0002;box-sizing:border-box;padding:54px 100px;font:23px/1.75 Cambria,'STIX Two Text','%s';color:#161616}
.doc h2{font-size:25px;margin:0 0 14px}.doc p{margin:0 0 10px}
.box{height:190px;display:flex;align-items:center;justify-content:center;margin:6px 0 10px;font-size:33px}
.on{display:inline-flex;align-items:center;border:1.5px solid #9DB7DE;border-radius:3px;background:#F2F7FE;padding:16px 28px 16px 38px;position:relative}
.on:before{content:'⋮';position:absolute;left:4px;top:0;bottom:0;width:14px;display:flex;align-items:center;justify-content:center;color:#6F8FBF;background:#DDE8F8;font:700 18px -apple-system}
.caret{display:inline-block;width:2px;height:40px;background:#111}
mark{background:#B4D5FE}
.clip{display:inline-block;background:#fff;padding:16px 24px;width:560px;font:19px/1.6 'STIX Two Text','%s';color:#161616}
.slide{position:relative;width:1200px;height:675px;background:#13211F;color:#EAF1EC;overflow:hidden;font-family:'STIX Two Text'}
.slide h1{position:absolute;left:78px;top:58px;font:600 40px 'STIX Two Text';margin:0}.slide .k{position:absolute;left:80px;top:32px;font:500 15px -apple-system;letter-spacing:.02em;color:#F4C430}
.slide svg{position:absolute;left:80px;top:120px}.slide .f{position:absolute;right:84px;top:178px;font-size:27px}
.bg{width:1200px;height:600px;background:#F6C932}
"""
import math
bell = " ".join(f"{'M' if i == 0 else 'L'}{20 + i * 5.6:.1f} {300 - 240 * math.exp(-((i - 50) / 16) ** 2 / 2):.1f}" for i in range(101))
bars = "".join(f"<rect x='{20 + i * 28:.0f}' y='{300 - h:.1f}' width='24' height='{h:.1f}' fill='#F4C430' opacity='.34'/>" for i in range(20)
               for h in [240 * math.exp(-(((i + .45) * 5 - 50) / 16) ** 2 / 2) * (1 + .13 * math.sin(i * 2.3))])
full, edited, hot = mml(TEX), mml(TEX.replace(r"\mu", r"\bar{x}")), mml(TEX).replace("<mi>μ</mi>", "<mi style='background:#B4D5FE'>μ</mi>")
assert hot != full
for lang in ("en", "zh-TW", "zh-CN"):
    han = {"en": "Songti TC", "zh-TW": "Songti TC", "zh-CN": "Songti SC"}[lang]
    h, a, b = DOC[lang]
    doc = lambda eq: f"<div class=s><div class=doc><h2>{h}</h2><p>{a}</p><div class=box>{eq}</div><p>{b}</p></div></div>"
    clip = ZH if lang == "en" else EN
    page = f"""<div class=s><div class=pdf><h2>4.2&ensp;The normal distribution</h2><p>{EN}</p><p>A normal distribution is fixed by two numbers: the mean <i>μ</i>, which places the center of the curve, and the standard deviation <i>σ</i>, which sets its width. Its density is</p>
<div class=eq><span data-shot=formula style='padding:16px 26px'>{full}</span><span class=n>(4.7)</span></div><p>About 68% of all values lie within one standard deviation of the mean, and about 95% within two. The curve never reaches zero, but values beyond three standard deviations are rare.</p></div></div>"""
    html = f"<!doctype html><meta charset=utf-8><style>{CSS.replace('%s', han)}mover>mo[class*=wbk]{{height:.25em;display:block math}}</style>"
    for n, x in {"page": page, "doc0": doc("<span class=caret></span>"), "doc1": doc(f"<span class=on>{full}</span>"), "doc2": doc(f"<span class=on>{hot}</span>"), "doc3": doc(f"<span class=on>{edited}</span>"),
                 "clip": f"<div class=clip>{clip}</div>",
                 "slide": f"<div class=slide><div class=k>Statistics for the laboratory · Lecture 7</div><h1>Where the bell curve comes from</h1><svg width=600 height=320>{bars}<path d='{bell}' fill='none' stroke='#F4C430' stroke-width='4'/><path d='M14 300H594' stroke='#EAF1EC' stroke-width='1.5' opacity='.6'/></svg><div class=f>{full}</div></div>"}.items():
        html += f"<div data-shot={n} style='display:table;margin-bottom:12px'>{x}</div>"
    (W / lang).mkdir(exist_ok=True); (W / lang / "scene.html").write_text(html)
    (W / lang / "text.json").write_text(json.dumps({"text": clip}, ensure_ascii=False))
