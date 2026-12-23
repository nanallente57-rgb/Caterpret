"""Draws the pages around the app's windows (paper, document, film). scenes.py <work folder>
Writes <work>/<lang>/scene.html; shoot turns it into pictures. The pages are drawn, the app windows are real."""
import json, subprocess, sys
from pathlib import Path
W = Path(sys.argv[1]); ROOT = Path(__file__).resolve().parents[2]
TEX = r"f(x)=\frac{1}{\sigma\sqrt{2\pi}}\,e^{-\frac{1}{2}\left(\frac{x-\mu}{\sigma}\right)^2}"


def mml(tex):
    p = subprocess.run([W / "convert", ROOT / "Resources/temml.min.js"], input=json.dumps({"raw": tex}), capture_output=True, text=True, check=True)
    return json.loads(p.stdout)["mathml"]


EN = "Repeated measurements never give exactly the same value. The errors are random, and when many small errors add up, they follow a bell-shaped curve. This is why the normal distribution appears in almost every field of science."
ZH = "重複測量同一個量，每次的結果都不會完全相同。這些誤差是隨機的，許多微小的誤差加在一起，就會形成鐘形曲線。因此，幾乎每個科學領域都會用到常態分布。"
# lecture notes in the other language, around the paragraph that gets translated
NOTES = {EN: ("Lecture notes, week 7", "Where do the errors come from? The hand that starts the clock is a little late, the sample is not quite uniform, and the room warms up during the day."),
         ZH: ("第七週講義", "誤差從哪裡來？按下碼錶的手慢了一點，試樣不夠均勻，房間的溫度也隨著白天慢慢升高。")}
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
.sheet{position:absolute;left:60px;top:-40px;width:700px;height:760px;background:#fff;box-shadow:0 2px 30px #0002;box-sizing:border-box;padding:110px 46px;font:19px/1.6 'STIX Two Text','%s';color:#161616}
.sheet h2{font-size:26px;margin:0 24px 10px}.sheet p{margin:8px 24px}
.film{width:1200px;height:675px;background:#000}.film svg{display:block}
.bg{width:1200px;height:600px;background:#F6C932}
"""
import random
random.seed(7)
stars = "".join(f"<circle cx='{random.uniform(0, 1200):.0f}' cy='{random.uniform(90, 330):.0f}' r='{random.choice((.7, .9, 1.3))}' fill='#DDE8F2' opacity='{random.uniform(.25, .8):.2f}'/>" for _ in range(90))
glints = "".join(f"<rect x='{x - w / 2:.0f}' y='{y:.0f}' width='{w:.0f}' height='2' rx='1' fill='#FFE2A6' opacity='{o:.2f}'/>" for x, y, w, o in
                 [(850 + random.uniform(-1, 1) * (8 + k * 1.5), 408 + k * 6, random.uniform(16, 50 + k * 2), .5 - k * .014) for k in range(30)])
waves = "".join(f"<path d='M{random.uniform(-60, 1150):.0f} {y} q 22 -5 44 0 t 44 0' fill='none' stroke='#8FB3C4' stroke-width='1.4' opacity='{random.uniform(.10, .30):.2f}'/>" for y in range(412, 584, 5) for _ in range(3))
person = lambda x, y, h, coat, arm="": f"<g transform='translate({x} {y}) scale({h / 100})' fill='{coat}'><circle cx='0' cy='-91' r='9'/><path d='M-9 -80 Q0 -86 9 -80 L15 -34 L9 -32 L7 0 H1.5 L0 -30 L-1.5 0 H-7 L-9 -32 L-15 -34 Z'/>{arm}</g>"
# a still from a film that does not exist: a lighthouse at night, two people on the pier, black bars above and below
FILM = f"""<svg width=1200 height=675 viewBox='0 0 1200 675'><defs>
<linearGradient id=sky x1=0 y1=0 x2=0 y2=1><stop offset=0 stop-color='#0A1626'/><stop offset=.55 stop-color='#1F3B52'/><stop offset=1 stop-color='#5C6F78'/></linearGradient>
<linearGradient id=sea x1=0 y1=0 x2=0 y2=1><stop offset=0 stop-color='#2C4A5B'/><stop offset=1 stop-color='#08131E'/></linearGradient>
<linearGradient id=beam x1=0 y1=0 x2=1 y2=0><stop offset=0 stop-color='#FFE9B0' stop-opacity='.85'/><stop offset=.35 stop-color='#FFE2A0' stop-opacity='.30'/><stop offset=1 stop-color='#FFE2A0' stop-opacity='0'/></linearGradient>
<linearGradient id=back x1=1 y1=0 x2=0 y2=0><stop offset=0 stop-color='#FFE9B0' stop-opacity='.7'/><stop offset=1 stop-color='#FFE2A0' stop-opacity='0'/></linearGradient>
<radialGradient id=glow><stop offset=0 stop-color='#FFF3CF'/><stop offset=.25 stop-color='#FFE2A0' stop-opacity='.55'/><stop offset=1 stop-color='#FFE2A0' stop-opacity='0'/></radialGradient>
<radialGradient id=halo><stop offset=0 stop-color='#F3E7C4' stop-opacity='.35'/><stop offset=1 stop-color='#F3E7C4' stop-opacity='0'/></radialGradient>
<linearGradient id=tower x1=0 y1=0 x2=1 y2=0><stop offset=0 stop-color='#C9CFD0'/><stop offset=.5 stop-color='#8E9AA0'/><stop offset=1 stop-color='#3E4C57'/></linearGradient>
<clipPath id=wide><rect x=0 y=86 width=1200 height=503 /></clipPath></defs>
<rect width=1200 height=675 fill='#000'/><g clip-path='url(#wide)'><rect y=86 width=1200 height=320 fill='url(#sky)'/>{stars}
<circle cx=850 cy=196 r=120 fill='url(#halo)'/><circle cx=850 cy=196 r=27 fill='#F6ECD0'/>
<path d='M560 406 L690 372 L790 384 L905 352 L1010 376 L1105 360 L1200 380 V406 Z' fill='#2A4456'/><path d='M880 406 L1000 388 L1090 394 L1200 382 V406 Z' fill='#1B3242'/>
<rect y=404 width=1200 height=190 fill='url(#sea)'/>{waves}{glints}
<path d='M390 242 L1200 120 V330 Z' fill='url(#beam)'/><path d='M372 242 L0 196 V262 Z' fill='url(#back)' opacity='.6'/>
<path d='M130 600 L176 470 L236 432 L300 412 L352 404 L420 402 L470 414 L520 446 L560 500 L600 600 Z' fill='#0E1C27'/><path d='M176 470 L236 432 L300 412 L352 404 L420 402 L470 414 L440 420 L380 414 L300 428 L240 452 Z' fill='#223643'/>
<path d='M358 410 L367 264 H397 L406 410 Z' fill='url(#tower)'/><path d='M362 340 L364.5 304 H399.5 L402 340 Z' fill='#8C3B32'/><path d='M362 340 L364.5 304 H382 V340 Z' fill='#B04A3C'/>
<rect x=360 y=258 width=44 height=7 rx=2 fill='#1A2832'/><rect x=369 y=228 width=26 height=30 fill='#FFF0C4'/><path d='M369 228 V258 M378 228 V258 M386 228 V258 M395 228 V258' stroke='#1A2832' stroke-width=2 /><path d='M364 229 L382 211 L400 229 Z' fill='#1A2832'/><rect x=381 y=203 width=2 height=9 fill='#1A2832'/>
<circle cx=382 cy=243 r=74 fill='url(#glow)'/>
<path d='M414 410 V384 L433 370 L452 384 V412 Z' fill='#0B1720'/><rect x=427 y=390 width=10 height=10 fill='#FFCE7A'/>
<path d='M520 486 L772 478 L772 487 L520 497 Z' fill='#0A141C'/><path d='M548 492 V600 M612 490 V600 M676 488 V600 M740 485 V600' stroke='#0A141C' stroke-width=7 /><path d='M520 486 L772 478' stroke='#6E8794' stroke-width=1.4 opacity=.7 />
{person(640, 483, 84, "#0A131B", "<path d='M-8 -78 L-30 -92 L-32 -88 L-11 -66 Z'/>")}{person(686, 482, 76, "#0C1620")}</g></svg>"""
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
                 "notes": f"<div class=s><div class=sheet><h2>{NOTES[clip][0]}</h2><span data-shot=para style='display:inline-block'><span class=clip>{clip}</span></span><p>{NOTES[clip][1]}</p></div></div>",
                 "film": f"<div class=film>{FILM}</div>"}.items():
        html += f"<div data-shot={n} style='display:table;margin-bottom:12px'>{x}</div>"
    (W / lang).mkdir(exist_ok=True); (W / lang / "scene.html").write_text(html)
    (W / lang / "text.json").write_text(json.dumps({"text": clip}, ensure_ascii=False))
