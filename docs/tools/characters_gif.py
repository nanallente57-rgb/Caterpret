"""The three of them coming up behind the caption bar: characters_gif.py <films folder> <out.gif>. Needs Pillow and numpy.
A film is a folder per character with slow-<pose>-<number>.png, her window photographed about 25 times a second."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
W, OUT = Path(sys.argv[1]), Path(sys.argv[2])
WHO = {"claude": ("boba", "notebook", "peek"), "gpt": ("shy", "think", "peek"), "gemini": ("tea", "cheer", "peek")}
NIGHT, GROUND, SIZE, GAP, STEP = np.array([53, 58, 80]), (250, 227, 198), (352, 237), 22, 48      # frames per pose, 80 ms each
BOX = (4, 60, 468, 372)                      # without the caption text below the rail


def film(who):
    """Her poses one after the other, on one plain colour instead of the picture behind the bar"""
    shots = {n: [np.asarray(Image.open(f).convert("RGB").crop(BOX)).astype(int) for f in sorted((W / who).glob(f"slow-{n}-*.png"))] for n in WHO[who]}
    one = shots[WHO[who][0]][0]; t = np.linspace(0, 1, one.shape[1])[None, :, None]      # what is behind her, from the left and right edge
    empty = (one[:, 3:6].mean(1)[:, None] * (1 - t) + one[:, -6:-3].mean(1)[:, None] * t).round().astype(int); out = []
    for n in WHO[who]:
        for k in range(STEP):
            a = shots[n][round(k * (len(shots[n]) - 1) / (STEP - 1))].copy(); top = a[:290] - empty[:290]
            moved = a[:290] + (NIGHT - empty[:290]); moved[np.abs(top).max(-1) <= 5] = NIGHT; a[:290] = moved.clip(0, 255)
            out.append(Image.fromarray(a.astype("uint8")).resize(SIZE, Image.LANCZOS))
    return out


films = [film(w) for w in WHO]; N = len(films[0]); w, h = SIZE
mask = Image.new("L", (w * 3, h * 3), 0); ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * 3 - 1, h * 3 - 1), 42, fill=255); mask = mask.resize(SIZE, Image.LANCZOS)
frames = []
for k in range(N):
    im = Image.new("RGB", (3 * w + 4 * GAP, h + 2 * GAP), GROUND)
    for j, f in enumerate(films): im.paste(f[(k - j * STEP // 3) % N], (GAP + j * (w + GAP), GAP), mask)       # not all at the same moment
    frames.append(im)
# 255 colours for all of them: chosen from the figures alone, the two plain ones are added
px = np.concatenate([np.asarray(f)[::2, ::2].reshape(-1, 3) for film_ in films for f in film_[12:N:12]]); px = px[np.abs(px.astype(int) - NIGHT).max(-1) > 12]
vivid = px[(px.max(-1).astype(int) - px.min(-1) > 110)]; px = np.concatenate([px, vivid, vivid]); px = px[: len(px) // 500 * 500].reshape(-1, 500, 3)
few = Image.fromarray(px.astype("uint8")).quantize(250, method=Image.Quantize.MEDIANCUT, kmeans=4).getpalette()[:750]
palette = Image.new("P", (1, 1)); palette.putpalette(few + list(NIGHT) + list(GROUND))
frames = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
frames[0].save(OUT, save_all=True, append_images=frames[1:], duration=80, loop=0, optimize=False, disposal=1)
print(OUT, frames[0].size, N, "frames", OUT.stat().st_size // 1000, "KB")
