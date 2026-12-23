"""Puts the README pictures together: make_images.py <work folder> <images folder>. Needs Pillow."""
import json, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
W, OUT = Path(sys.argv[1]), Path(sys.argv[2])
SECONDS = f"{json.loads((W / 'formula.json').read_text())['seconds']:.1f}"
# the calico cat of the icon: dark brown, orange, and a paler orange behind the windows
INK, ORANGE, GROUND = (46, 38, 36), (242, 153, 74), (250, 227, 198)
STEPS = {"en": ["Frame the formula: ⌃⌘M", "Read on your Mac in 0.3 s", "Press ⌘V in Word", "It is a real equation. Edit it."],
         "zh-TW": ["框選公式：⌃⌘M", "在你的 Mac 上辨識，0.3 秒", "到 Word 按 ⌘V", "貼上的是真的方程式，可以直接改"],
         "zh-CN": ["框选公式：⌃⌘M", "在你的 Mac 上识别，0.3 秒", "到 Word 按 ⌘V", "粘贴的是真的公式，可以直接改"]}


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
    L = W / lang; load = lambda n: Image.open(L / f"{n}.png").convert("RGB").resize((1200, 600), Image.LANCZOS).convert("RGBA")
    page, docs = load("page"), [load(f"doc{i}") for i in range(4)]
    r = json.loads((L / "rects.json").read_text()); px, py = r["page"][:2]; fx, fy, fw, fh = r["formula"]
    x0, y0, x1, y1 = [round(v) for v in (fx - px + 2, fy - py + 2, fx - px + fw - 2, fy - py + fh - 2)]
    wins = [rounded(Image.open(L / f"win/{n}.png").convert("RGB"), 32).resize((560, 502), Image.LANCZOS) for n in ("working", "formula")]
    frames, times = [], []

    def add(im, step, ms, t=1.0):
        c = Image.new("RGBA", (1200, 664), INK + (255,)); c.paste(im, (0, 0)); d = ImageDraw.Draw(c)
        s = STEPS[lang][step].replace("0.3", SECONDS); d.ellipse([34, 616, 66, 648], fill=ORANGE); d.text((50, 632), str(step + 1), font=font(19), fill=INK, anchor="mm")
        text(d, (82, 632), s, 22, lang, (255, 250, 236))
        for i in range(4): d.rounded_rectangle([1052 + i * 30, 628, 1074 + i * 30, 636], 4, fill=ORANGE if i <= step else (98, 86, 80))
        frames.append(c.convert("RGB")); times.append(ms)

    def cross(im, x, y):
        d = ImageDraw.Draw(im)
        for w, c in ((5, "white"), (2, "black")): d.line([x - 13, y, x + 13, y], fill=c, width=w); d.line([x, y - 13, x, y + 13], fill=c, width=w)
        d.text((x + 10, y + 16), f"{x}\n{y}", font=font(11, bold=False), fill=(70, 70, 70), spacing=0)
        return im

    def select(x, y):
        im = page.copy(); o = Image.new("RGBA", im.size, (0, 0, 0, 0)); ImageDraw.Draw(o).rectangle([x0, y0, x, y], fill=(60, 60, 70, 46), outline=(255, 255, 255, 230)); im.alpha_composite(o); return im
    n = 7
    for i in range(n): k = (i / (n - 1)) ** .7; add(cross(page.copy(), round(1000 + (x0 - 1000) * k), round(440 + (y0 - 440) * k)), 0, 400 if i == 0 else 45 if i < n - 1 else 260)
    for i in range(1, 13): k = 1 - (1 - i / 12) ** 1.8; x, y = round(x0 + (x1 - x0) * k), round(y0 + (y1 - y0) * k); add(cross(select(x, y), x, y), 0, 50 if i < 12 else 420)
    at = (622, 58)
    for a in (.5, 1):
        im = page.copy(); w = wins[0].copy(); w.putalpha(w.getchannel("A").point(lambda v: int(v * a))); drop(im, w, at, dark=int(90 * a)); add(im, 1, 60 if a < 1 else 300)
    im = page.copy(); drop(im, wins[1], at, dark=90); add(im, 1, 2600); last = im
    for a in (.35, .7): add(Image.blend(last, docs[0], a), 2, 60)
    add(docs[0], 2, 700)
    key = docs[0].copy(); d = ImageDraw.Draw(key); d.rounded_rectangle([533, 470, 667, 540], 14, fill=(52, 46, 34)); d.text((600, 505), "⌘ V", font=font(32), fill="white", anchor="mm"); add(key, 2, 550)
    add(docs[1], 2, 1300); add(docs[2], 3, 900); add(docs[3], 3, 2600)
    # one shared palette, taken from the busiest frames
    # (small coloured parts of the window, enlarged, so that blue, green and red keep their place in it)
    mid = next(f for f, t in zip(frames, times) if t == 2600); mix = Image.new("RGB", (1200, 664 * 4)); [mix.paste(f, (0, 664 * i)) for i, f in enumerate((mid, frames[-1], frames[3]))]
    for i, box in enumerate(((1034, 518, 1172, 548), (982, 66, 1166, 94), (628, 66, 650, 90))): mix.paste(mid.crop(box).resize((400, 664)), (400 * i, 664 * 3))
    pal = mix.quantize(255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE); g = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    f = OUT / lang / "hero.gif"; g[0].save(f, save_all=True, append_images=g[1:], duration=times, loop=0, optimize=True, disposal=1)
    print(lang, "hero", len(g), "frames", sum(times) / 1000, "s", f.stat().st_size // 1024, "KB"); frames[-1].save(W / lang / "hero-last.png"); im.convert("RGB").save(W / lang / "hero-mid.png")


def flat(im, f, w):
    im = im.convert("RGB"); im.resize((w, round(w * im.height / im.width)), Image.LANCZOS).save(f, optimize=True)


def stills(lang):
    L, o = W / lang, OUT / lang
    bg = lamellae((2400, 1240)); t = rounded(Image.open(L / "win/translate.png").convert("RGB"), 32); drop(bg, t, ((2400 - t.width) // 2, (1240 - t.height) // 2 - 6), 40, 24, 110); flat(bg, o / "translate.png", 1600)
    flat(rounded(Image.open(L / "win/captions.png").convert("RGB"), 1), o / "captions.png", 1600)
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
    """The caption bar at the bottom, at the top and at the side of the slide, each with one of them"""
    a, b, c = (Image.open(W / lang / f"bar-{n}/captions.png").convert("RGB") for n in ("claude", "gpt", "gemini"))      # 1200 x 675 points, twice the pixels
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


def social(name="Picral"):
    bg = lamellae((2560, 1280)); ic = Image.open(W / "icon.png").convert("RGBA"); d = ImageDraw.Draw(bg)
    big = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", 190); big.set_variation_by_name("Bold"); d.text((170, 590), name, font=big, fill=INK, anchor="ls")
    mid = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", 66); mid.set_variation_by_name("Medium"); d.multiline_text((178, 680), "Formula on your screen.\nEquation in Word.", font=mid, fill=INK, spacing=20)
    sm = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", 42); d.text((180, 1110), "Free, no monthly limit · offline · for Mac", font=sm, fill=INK, anchor="ls")
    i = ic.resize((300, 300), Image.LANCZOS); bg.paste(i, (144, 110), i)
    w = rounded(Image.open(W / "en/win/formula.png").convert("RGB"), 32); w = w.resize((1150, round(1150 * w.height / w.width)), Image.LANCZOS); drop(bg, w, (1280, (1280 - w.height) // 2), 50, 30, 120); flat(bg, OUT / "social-preview.png", 1280)


for l in STEPS: (OUT / l).mkdir(parents=True, exist_ok=True); hero(l); stills(l); characters(l); bars(l); surprises(l); coats(l)
gallery(); social(); Image.open(W / "icon.png").resize((256, 256), Image.LANCZOS).save(OUT / "icon.png", optimize=True)
