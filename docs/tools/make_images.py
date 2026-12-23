"""Puts the README pictures together: make_images.py <work folder> <images folder>. Needs Pillow."""
import json, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
W, OUT = Path(sys.argv[1]), Path(sys.argv[2])
SECONDS = f"{json.loads((W / 'formula.json').read_text())['seconds']:.1f}"
# the calico cat of the icon: dark brown, orange, and a paler orange behind the windows
INK, ORANGE, GROUND = (46, 38, 36), (242, 153, 74), (250, 227, 198)
TOOLS = {"en": ["Formulas", "Translate Screen", "Live Captions"], "zh-TW": ["公式辨識", "截圖翻譯", "聽聲翻譯"], "zh-CN": ["公式识别", "截图翻译", "听声翻译"]}
STEPS = {"en": [["Frame a formula: ⌃⌘M", "Read on your Mac in 0.3 s", "Press ⌘V in Word", "A real equation. Edit it."],
                ["Frame some text: ⌃⌘T", "The text and its translation"],
                ["Turn on captions: ⌃⌘L", "No subtitles? They appear as it plays", "And someone to watch it with"]],
         "zh-TW": [["框選公式：⌃⌘M", "在你的 Mac 上辨識，0.3 秒", "到 Word 按 ⌘V", "貼上的是真的方程式，可以直接改"],
                   ["框選文字：⌃⌘T", "原文和譯文一起出來"],
                   ["開字幕：⌃⌘L", "沒有字幕的電影，邊播邊出字幕", "還有人陪你一起看"]],
         "zh-CN": [["框选公式：⌃⌘M", "在你的 Mac 上识别，0.3 秒", "到 Word 按 ⌘V", "粘贴的是真的公式，可以直接改"],
                   ["框选文字：⌃⌘T", "原文和译文一起出来"],
                   ["开字幕：⌃⌘L", "没有字幕的电影，边播边出字幕", "还有人陪你一起看"]]}


def font(z, lang="en", bold=True):
    if lang == "en":
        f = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", z); f.set_variation_by_name("Semibold" if bold else "Regular"); return f
    return ImageFont.truetype("/System/Library/Fonts/Hiragino Sans GB.ttc", z, index=2 if bold else 0)


def text(d, xy, s, z, lang, fill, anchor="lm"):
    """Key symbols are missing in the Chinese fonts: draw them with the system font"""
    x, y = xy; runs = []
    for c in s:
        k = "en" if c in "⌃⌘⌥VMTL" and lang != "en" else lang
        if runs and runs[-1][0] == k: runs[-1][1] += c
        else: runs.append([k, c])
    for k, t in runs:
        f = font(z, k); d.text((x, y), t, font=f, fill=fill, anchor=anchor); x += d.textlength(t, font=f)
    return x


def rounded(im, r):
    m = Image.new("L", (im.width * 2, im.height * 2), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, m.width - 1, m.height - 1], r * 2, fill=255)
    im = im.convert("RGBA"); im.putalpha(m.resize(im.size, Image.LANCZOS)); return im


def drop(base, im, xy, blur=26, dy=14, dark=70):
    sh = Image.new("RGBA", base.size, (0, 0, 0, 0)); a = Image.new("RGBA", im.size, (60, 36, 12, dark)); a.putalpha(im.getchannel("A").point(lambda v: v * dark // 255))
    sh.paste(a, (xy[0], xy[1] + dy), a); base.alpha_composite(sh.filter(ImageFilter.GaussianBlur(blur))); base.alpha_composite(im, xy)


def lamellae(size, base=GROUND, line=(246, 216, 180), gap=26):
    """Pearlite's layers, very quiet, as a background"""
    import math
    w, h = size; im = Image.new("RGB", (w, h), base); d = ImageDraw.Draw(im)
    for k in range(-h // gap - 30, h // gap + 60):
        pts = [(x, k * gap + 34 * math.sin(x / 210 + k * .05) + x * .32 + 10 * math.sin(x / 67)) for x in range(-20, w + 30, 10)]
        d.line(pts, fill=line, width=7, joint="curve")
    return im.convert("RGBA")


def hero(lang):
    """Three short scenes, one for each tool. The windows, their results and the caption bar are photographs of the app"""
    L = W / lang; load = lambda n: Image.open(L / f"{n}.png").convert("RGB").resize((1200, 600), Image.LANCZOS).convert("RGBA")
    rects = json.loads((L / "rects.json").read_text()); scenes = [[], [], []]
    win = lambda n: (lambda im: rounded(im, 32).resize((round(im.width * 560 / 1160), round(im.height * 560 / 1160)), Image.LANCZOS))(Image.open(L / f"win/{n}.png").convert("RGB"))

    def add(k, im, step, ms):
        c = Image.new("RGBA", (1200, 664), INK + (255,)); c.paste(im, (0, 0)); d = ImageDraw.Draw(c)
        text(d, (34, 632), STEPS[lang][k][step].replace("0.3", SECONDS), 22, lang, (255, 250, 236)); x = 1178
        for i in (2, 1, 0):
            n = TOOLS[lang][i]; f = font(18, lang); w = d.textlength(n, font=f); x -= w + 28
            if i == k: d.rounded_rectangle([x, 614, x + w + 28, 650], 18, fill=ORANGE)
            d.text((x + 14, 632), n, font=f, fill=INK if i == k else (150, 138, 130), anchor="lm"); x -= 6
        scenes[k].append((c.convert("RGB"), ms))

    def cross(im, x, y):
        d = ImageDraw.Draw(im)
        for w, c in ((5, "white"), (2, "black")): d.line([x - 13, y, x + 13, y], fill=c, width=w); d.line([x, y - 13, x, y + 13], fill=c, width=w)
        d.text((x + 10, y + 16), f"{x}\n{y}", font=font(11, bold=False), fill=(70, 70, 70), spacing=0)
        return im

    def frame(k, page, r, p):
        """The pointer comes in and frames the rectangle r of the page p"""
        (px, py), (fx, fy, fw, fh) = rects[p][:2], rects[r]; x0, y0, x1, y1 = [round(v) for v in (fx - px + 2, fy - py + 2, fx - px + fw - 2, fy - py + fh - 2)]
        for i in range(6): t = (i / 5) ** .7; add(k, cross(page.copy(), round(1000 + (x0 - 1000) * t), round(440 + (y0 - 440) * t)), 0, 500 if i == 0 else 45 if i < 5 else 200)
        for i in range(1, 11):
            t = 1 - (1 - i / 10) ** 1.8; x, y = round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t); im = page.copy(); o = Image.new("RGBA", im.size, (0, 0, 0, 0))
            ImageDraw.Draw(o).rectangle([x0, y0, x, y], fill=(60, 60, 70, 46), outline=(255, 255, 255, 230)); im.alpha_composite(o); add(k, cross(im, x, y), 0, 50 if i < 10 else 350)

    def show(k, page, w, at, step, ms, a=1.0):
        im = page.copy(); w = w.copy(); w.putalpha(w.getchannel("A").point(lambda v: int(v * a))); drop(im, w, at, dark=int(90 * a)); add(k, im, step, ms); return im
    # formula: frame, read, paste into Word, change a symbol
    page, docs = load("page"), [load(f"doc{i}") for i in range(4)]; frame(0, page, "formula", "page"); at = (622, 58)
    show(0, page, win("working"), at, 1, 60, .5); show(0, page, win("working"), at, 1, 250); last = show(0, page, win("formula"), at, 1, 1900)
    for a in (.35, .7): add(0, Image.blend(last, docs[0], a), 2, 60)
    key = docs[0].copy(); d = ImageDraw.Draw(key); d.rounded_rectangle([533, 470, 667, 540], 14, fill=(52, 46, 34)); d.text((600, 505), "⌘ V", font=font(32), fill="white", anchor="mm")
    add(0, docs[0], 2, 450); add(0, key, 2, 500); add(0, docs[1], 2, 900); add(0, docs[2], 3, 700); add(0, docs[3], 3, 1700)
    # text: frame, read and translated
    page = load("notes"); frame(1, page, "para", "notes"); w = win("translate"); at = (1200 - w.width - 24, (600 - w.height) // 2)
    show(1, page, w, at, 1, 60, .5); show(1, page, w, at, 1, 3600)
    # sound: the film, the captions, and somebody behind them
    def film(im): c = Image.new("RGB", (1200, 600)); c.paste(im.resize((1067, 600), Image.LANCZOS), (66, 0)); return c.convert("RGBA")
    shot = behind(L / "win/captions.png"); bar, her = film(shot), film(behind(L / "bar-claude/captions.png"))
    # the film before the captions come: as drawn, with the slightly different colours that the photographs have
    import numpy as np
    a, b = (np.asarray(im, float)[14:900:7, ::7].reshape(-1, 3) for im in (Image.open(L / "film.png").convert("RGB"), shot)); one = lambda v: np.c_[v, v ** 2 / 255, np.ones(len(v))]
    fit = np.linalg.lstsq(one(a), b, rcond=None)[0]; raw = np.asarray(Image.open(L / "film.png").convert("RGB"), float); empty = film(Image.fromarray(np.clip(one(raw.reshape(-1, 3)) @ fit, 0, 255).astype("uint8").reshape(raw.shape)))
    print(lang, "film colours differ by", round(float(np.abs(one(a) @ fit - b).mean()), 2))
    add(2, empty, 0, 1400); add(2, Image.blend(empty, bar, .5), 0, 70); add(2, bar, 1, 2800)
    for a in (.35, .7): add(2, Image.blend(bar, her, a), 2, 70)
    add(2, her, 2, 3400)
    # one palette for each scene, taken from its busiest frames, with small coloured parts enlarged so that they keep their place in it
    g, times = [], []
    for k, fr in enumerate(scenes):
        big = sorted(fr, key=lambda f: -f[1])[:3]; mix = Image.new("RGB", (1200, 664 * 4)); [mix.paste(f, (0, 664 * i)) for i, (f, _) in enumerate(big)]
        for i, box in enumerate(([(1034, 518, 1172, 548), (982, 66, 1166, 94), (628, 66, 650, 90)], [(1060, 500, 1170, 530), (1090, 72, 1170, 100), (604, 72, 640, 98)], [(740, 330, 840, 430), (380, 190, 440, 310), (760, 440, 880, 580)])[k]):
            mix.paste(max(fr, key=lambda f: f[1])[0].crop(box).resize((400, 664)), (400 * i, 664 * 3))
        pal = mix.quantize(255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        for f, ms in fr: g.append(f.quantize(palette=pal, dither=Image.Dither.FLOYDSTEINBERG if k == 2 else Image.Dither.NONE)); times.append(ms)      # the film's sky needs it
        fr[-1][0].save(W / lang / f"hero-{k}.png")
    f = OUT / lang / "hero.gif"; g[0].save(f, save_all=True, append_images=g[1:], duration=times, loop=0, optimize=True, disposal=1)
    print(lang, "hero", len(g), "frames", sum(times) / 1000, "s", f.stat().st_size // 1024, "KB")


def behind(f):
    """A photograph of the caption bar over the film, without the light line that the window behind it has at its upper edge"""
    im = Image.open(f).convert("RGB"); ImageDraw.Draw(im).rectangle([0, 0, im.width, 5], fill=(0, 0, 0)); return im


def flat(im, f, w):
    im = im.convert("RGB"); im.resize((w, round(w * im.height / im.width)), Image.LANCZOS).save(f, optimize=True)


def stills(lang):
    L, o = W / lang, OUT / lang
    bg = lamellae((2400, 1240)); t = rounded(Image.open(L / "win/translate.png").convert("RGB"), 32); drop(bg, t, ((2400 - t.width) // 2, (1240 - t.height) // 2 - 6), 40, 24, 110); flat(bg, o / "translate.png", 1600)
    flat(behind(L / "clear/captions.png"), o / "captions.png", 1600)
    s = Image.open(L / "win/status.png").convert("RGB"); flat(s, o / "menu.png", s.width)
    s = rounded(Image.open(L / "win/download.png").convert("RGB"), 52); bg = lamellae((s.width + 280, s.height + 240)); drop(bg, s, (140, 114), 40, 24, 110); flat(bg, o / "download.png", 1280)


def coats(lang):
    """The menu bar panel with nobody there and with each of the three: the cat in the corner changes its coat"""
    ims = [Image.open(W / lang / f"{d}/status.png").convert("RGB") for d in ("win", "with-claude", "with-gpt", "with-gemini")]
    ims = [im.crop((48, 10, 608, im.height - 48)) for im in ims]; bg = lamellae((2400, max(im.height for im in ims) + 120))
    for k, im in enumerate(ims): drop(bg, rounded(im, 32), (32 + k * 592, 56), 34, 20, 100)
    flat(bg, OUT / lang / "coats.png", 1600)


def characters(lang):
    bg = lamellae((2400, 830)); a, b, c = (rounded(Image.open(W / lang / f"with/{n}.png").convert("RGB"), 32) for n in ("formula", "translate", "script"))
    fit = lambda im: im.resize((740, round(740 * im.height / im.width)), Image.LANCZOS)
    for k, im in enumerate(map(fit, (a, b, c))): drop(bg, im, (45 + k * 785, (830 - im.height) // 2 + (-24, 24, -24)[k]), 34, 20, 100)
    flat(bg, OUT / lang / "characters.png", 1600)


def bars(lang):
    """The caption bar at the bottom, at the top and at the side of the film, each with one of them"""
    a, b, c = (behind(W / lang / f"bar-{n}/captions.png") for n in ("claude", "gpt", "gemini"))      # 1200 x 675 points, twice the pixels
    a, b, c = a.crop((390, 720, 2010, 1350)), b.crop((0, 0, 1620, 790)), c.crop((1500, 0, 2400, 1350)); high = 1330
    left = round((high - 50) * a.width / (a.height + b.height)); fit = lambda im, w: rounded(im.resize((w, round(w * im.height / im.width)), Image.LANCZOS), 30)
    a, b = fit(a, left), fit(b, left); c = fit(c, round(high * c.width / c.height)); bg = lamellae((left + c.width + 190, high + 130)); print("bars", bg.size)
    drop(bg, a, (70, 60), 34, 20, 100); drop(bg, b, (70, 60 + high - b.height), 34, 20, 100); drop(bg, c, (120 + left, 60), 34, 20, 100)
    flat(bg, OUT / lang / "bars.png", 1600)


def surprises(lang):
    bg = lamellae((2400, 856)); ims = [Image.open(W / lang / f"with/egg-{e['egg']}.png").convert("RGB") for e in json.loads((W / lang / "snap.json").read_text())["surprises"]]
    for k, im in enumerate(ims):       # the upper part of the window: title, capture and Claude
        im = im.crop((0, 0, im.width, 352)); im = rounded(im.resize((1110, round(1110 * im.height / im.width)), Image.LANCZOS), 30); drop(bg, im, (60 + k % 2 * 1170, 60 + k // 2 * (im.height + 60)), 34, 20, 100)
    flat(bg, OUT / lang / "surprises.png", 1600)


def gallery():
    rows = json.loads((W / "bench/result.json").read_text()); pick = ["Schrodinger", "Rotation matrix", "Fick second law", "Navier-Stokes", "Piecewise", "Butler-Volmer", "Correlation", "Black-Scholes", "Attention"]
    im = Image.new("RGB", (2400, 1050), "white"); d = ImageDraw.Draw(im)
    for k, n in enumerate(pick):
        i = next(i for i, r in enumerate(rows) if r["name"] == n); f = Image.open(W / f"bench/read/{i:02d}.png").convert("RGB"); z = min(1.15, 720 / f.width, 250 / f.height)
        f = f.resize((round(f.width * z), round(f.height * z)), Image.LANCZOS); x, y = k % 3 * 800, k // 3 * 350; im.paste(f, (x + (800 - f.width) // 2, y + (350 - f.height) // 2))
    for v in (800, 1600): d.line([v, 40, v, 1010], fill=(228, 224, 214), width=2)
    for v in (350, 700): d.line([40, v, 2360, v], fill=(228, 224, 214), width=2)
    flat(im, OUT / "gallery.png", 1800)


def social(name="Caterpret"):
    """The picture that goes with a shared link: all three tools"""
    bg = lamellae((2560, 1280)); ic = Image.open(W / "icon.png").convert("RGBA"); d = ImageDraw.Draw(bg); sf = lambda z, v: (lambda f: (f.set_variation_by_name(v), f)[1])(ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", z))
    d.text((170, 560), name, font=sf(180, "Bold"), fill=INK, anchor="ls")
    for k, (a, b) in enumerate((("Formulas", "into Word"), ("Screen text", "translated"), ("Live captions", "in two languages"))):
        y = 680 + k * 104; d.text((178, y), a, font=sf(62, "Bold"), fill=INK, anchor="ls"); x = 178 + d.textlength(a + " ", font=sf(62, "Bold")); d.text((x, y), b, font=sf(62, "Regular"), fill=INK, anchor="ls")
    d.text((180, 1110), "Free, no monthly limit · offline · for Mac", font=sf(42, "Regular"), fill=INK, anchor="ls"); i = ic.resize((270, 270), Image.LANCZOS); bg.paste(i, (148, 104), i)
    w = lambda n, z: (lambda im: im.resize((z, round(z * im.height / im.width)), Image.LANCZOS))(rounded(Image.open(W / f"en/win/{n}.png").convert("RGB"), 32))
    drop(bg, w("translate", 900), (1560, 44), 50, 30, 120); drop(bg, w("formula", 900), (1200, 176), 50, 30, 130)
    c = Image.open(W / "en/win/captions.png").convert("RGB").crop((342, 1000, 2058, 1296)); drop(bg, rounded(c.resize((1330, round(1330 * c.height / c.width)), Image.LANCZOS), 36), (1130, 1012), 50, 30, 150)
    flat(bg, OUT / "social-preview.png", 1280)


for l in STEPS: (OUT / l).mkdir(parents=True, exist_ok=True); hero(l); stills(l); characters(l); bars(l); surprises(l); coats(l)
gallery(); social(); Image.open(W / "icon.png").resize((256, 256), Image.LANCZOS).save(OUT / "icon.png", optimize=True)
