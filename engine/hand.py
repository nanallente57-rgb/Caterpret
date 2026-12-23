"""Reads one handwritten formula with screen2tex-student-104m, only when that model has been downloaded. Used by ocr_server.py.
The model comes as two ONNX files. They are read and run here with MLX, which is in the app anyway, so nothing else is needed.
The steps follow the model card: https://huggingface.co/wei2hu0/screen2tex-student-104m"""
import json
import math
import mmap
import struct
from pathlib import Path

import mlx.core as mx
import mlx.nn as nn
import numpy as np
from PIL import Image

BOS, EOS, LAYERS, HEADS, WIDTH, GROUPS = 1, 2, 8, 10, 64, 8
AREA, MAX_SCALE, MIN_HEIGHT, MAX_WIDTH, STRIDE = 80000, 3.0, 32, 1600, 16
KINDS = {1: np.float32, 3: np.int8, 7: np.int64}


# ---- the ONNX file: only the constants, and which step uses which

def varint(b, i):
    n = shift = 0
    while True:
        c = b[i]
        i, n, shift = i + 1, n | (c & 127) << shift, shift + 7
        if c < 128:
            return n, i


def fields(b, span):
    i, end = span
    while i < end:
        key, i = varint(b, i)
        size = {1: 8, 5: 4}.get(key & 7)
        if key & 7 == 0:
            value, i = varint(b, i)
        else:
            if size is None:
                size, i = varint(b, i)
            value, i = (i, i + size), i + size
        yield key >> 3, value


def constant(b, span):
    name, shape, kind, data, one = "", [], 1, None, None
    for n, v in fields(b, span):
        if n == 1: shape.append(v)
        elif n == 2: kind = v
        elif n == 4: one = v
        elif n == 8: name = b[slice(*v)].decode()
        elif n == 9: data = v
    data = data or one
    return name, np.frombuffer(b[slice(*data)], KINDS[kind]).reshape(shape) if data and kind in KINDS else None


def weights(path):
    """{step: its weight}, the 8-bit ones turned back into numbers"""
    with open(path, "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as b:
        graph = next(v for n, v in fields(b, (0, len(b))) if n == 7)
        const, steps = {}, []
        for n, v in fields(b, graph):
            if n == 5:
                k, a = constant(b, v)
                const[k] = a
            elif n == 1:
                node = list(fields(b, v))
                steps.append(([b[slice(*x)].decode() for m, x in node if m == 1], next(b[slice(*x)].decode() for m, x in node if m == 2)))
        out = {k.removeprefix("m."): mx.array(a) for k, a in const.items() if k.startswith("m.")}
        for used, made in steps:
            for k in used:
                step = made.split("_output_0")[0].strip("/")
                if k.endswith("_quantized") and k in const:
                    out[step] = mx.array(const[k].astype(np.float32) * const[k.replace("_quantized", "_scale")])
                elif k.startswith(("onnx::Mul_", "onnx::Add_")) and const.get(k) is not None:
                    out[step] = mx.array(const[k].reshape(-1))
        return out


# ---- the picture

def grey(im):
    if im.mode in ("P", "LA", "RGBA"):          # on white, like the screen
        im = im.convert("RGBA")
        im = Image.alpha_composite(Image.new("RGBA", im.size, "white"), im)
    return np.asarray(im.convert("L"))


def crop(g):
    """Cut away the empty border: only 4 x 4 blocks that differ from the paper count as ink."""
    h, w = g.shape
    paper = float(np.median(np.concatenate([g[0], g[-1], g[:, 0], g[:, -1]])))
    down, right = -h % 4, -w % 4
    b = np.pad(g.astype(np.float32), ((0, down), (0, right)), constant_values=paper)
    b = b.reshape((h + down) // 4, 4, (w + right) // 4, 4).transpose(0, 2, 1, 3).reshape((h + down) // 4, (w + right) // 4, 16)
    ys, xs = np.where((abs(b.mean(2) - paper) > 16) | (abs(b - paper) > 48).any(2))
    if len(ys):
        y0, y1, x0, x1 = ys.min() * 4, min(h, (ys.max() + 1) * 4), xs.min() * 4, min(w, (xs.max() + 1) * 4)
        m = int(0.1 * min(y1 - y0, x1 - x0) + 2)
        g = g[max(0, y0 - m):y1 + m, max(0, x0 - m):x1 + m]
    return g, round(paper)


def prepare(im):
    g, paper = crop(grey(im))
    h, w = g.shape
    s = min(max(min((AREA / (w * h)) ** 0.5, MAX_SCALE), MIN_HEIGHT / h), MAX_WIDTH / w)
    w, h = max(1, round(w * s)), max(1, round(h * s))
    g = np.asarray(Image.fromarray(g).resize((w, h), Image.BILINEAR))
    return np.pad(g, ((0, -h % STRIDE), (0, -w % STRIDE)), constant_values=paper).astype(np.float32)[None, None] / 127.5 - 1


# ---- the model

def heads(x):
    return x.reshape(1, -1, HEADS, WIDTH).transpose(0, 2, 1, 3)


def attend(q, k, v, mask=None):
    return mx.fast.scaled_dot_product_attention(q, k, v, scale=WIDTH ** -0.5, mask=mask).transpose(0, 2, 1, 3).reshape(1, -1, HEADS * WIDTH)


class HandReader:
    def __init__(self, folder):
        folder = Path(folder)
        self.enc, self.dec = (weights(folder / f"{n}.int8.onnx") for n in ("encoder", "decoder"))
        for k in [k for k in self.enc if k.startswith("encoder.cnn") or k == "encoder.proj.weight"]:
            self.enc[k] = self.enc[k].transpose(0, 2, 3, 1)         # MLX keeps the channels last
        self.enc, self.dec = ({k: v.astype(mx.float16) for k, v in w.items()} for w in (self.enc, self.dec))
        mx.eval(self.enc, self.dec)
        self.tokens = json.loads((folder / "vocab.json").read_text(encoding="utf-8"))["tokens"]

    # w: the weights, at: the step in the ONNX file, name: where its bias is
    @staticmethod
    def linear(w, x, at, name):
        return x @ w[at + "/MatMul"] + w[name + ".bias"]

    @staticmethod
    def norm(w, x, name):
        return mx.fast.layer_norm(x, w[name + ".weight"], w[name + ".bias"], 1e-5)

    def forward(self, w, x, at, name):
        return self.linear(w, nn.gelu(self.linear(w, x, f"{at}/ff/ff.0", f"{name}.ff.0")), f"{at}/ff/ff.3", f"{name}.ff.3")

    def conv(self, x, name, at, stride=1):
        w = self.enc
        x = mx.conv2d(x, w[name + ".weight"], stride=stride, padding=1)
        n, h, wide, c = x.shape
        g = x.reshape(n, h * wide, GROUPS, c // GROUPS).transpose(0, 2, 1, 3).reshape(n, GROUPS, -1)
        g = mx.fast.layer_norm(g, None, None, 1e-5).reshape(n, GROUPS, h * wide, c // GROUPS).transpose(0, 2, 1, 3).reshape(n, h, wide, c)
        return g * w[at + "/Mul"] + w[at + "/Add"]

    def encode(self, img):
        w, x = self.enc, mx.array(img, mx.float16).transpose(0, 2, 3, 1)
        for i in range(13):
            name, at = f"encoder.cnn.{i}", f"encoder/cnn/cnn.{i}"
            if f"{name}.0.weight" in w:                             # half the size
                x = nn.relu(self.conv(x, f"{name}.0", f"{at}/cnn.{i}.1", 2))
            else:
                y = nn.relu(self.conv(x, f"{name}.c1", f"{at}/b1"))
                x = nn.relu(x + self.conv(y, f"{name}.c2", f"{at}/b2"))
        x = mx.conv2d(x, w["encoder.proj.weight"]) + w["encoder.proj.bias"]
        _, h, wide, c = x.shape
        f = mx.exp(mx.arange(0, c // 2, 2) * (-math.log(10000) / (c // 2)))
        row, col = (mx.concatenate([mx.sin(p), mx.cos(p)], -1) for p in (mx.arange(h)[:, None] * f, mx.arange(wide)[:, None] * f))
        x = x + mx.concatenate([mx.broadcast_to(row[:, None], (h, wide, c // 2)), mx.broadcast_to(col[None], (h, wide, c // 2))], -1)
        x = x.reshape(1, h * wide, c)
        for i in range(6):
            name, at = f"encoder.layers.{i}", f"encoder/layers.{i}"
            y = self.norm(w, x, f"{name}.n1")
            q, k, v = (heads(self.linear(w, y, f"{at}/{n}", f"{name}.att.{n}")) for n in "qkv")
            x = x + self.linear(w, attend(q, k, v), f"{at}/o", f"{name}.att.o")
            x = x + self.forward(w, self.norm(w, x, f"{name}.n2"), at, name)
        x = self.norm(w, x, "encoder.norm")
        seen = [[heads(self.linear(w, x, n + (f"_{i}" if i else ""), f"layers.{i}.ca.{n}")) for n in "kv"] for i in range(LAYERS)]
        mx.eval(seen)
        return seen

    def step(self, token, place, past, seen):
        w = self.dec
        x = (w["emb.weight"][token] * math.sqrt(HEADS * WIDTH) + w["pos.weight"][place])[None, None]
        for i in range(LAYERS):
            name, at = f"layers.{i}", f"layers.{i}"
            y = self.norm(w, x, f"{name}.n1")
            q, k, v = (heads(self.linear(w, y, f"{at}/{n}", f"{name}.sa.{n}")) for n in "qkv")
            if past[i]:
                k, v = mx.concatenate([past[i][0], k], 2), mx.concatenate([past[i][1], v], 2)
            past[i] = (k, v)
            x = x + self.linear(w, attend(q, k, v), f"{at}/o", f"{name}.sa.o")
            q = heads(self.linear(w, self.norm(w, x, f"{name}.n2"), f"{at}/q_1", f"{name}.ca.q"))
            x = x + self.linear(w, attend(q, *seen[i]), f"{at}/o_1", f"{name}.ca.o")
            x = x + self.forward(w, self.norm(w, x, f"{name}.n3"), at, name)
        return self.norm(w, x, "norm")[0, 0] @ w["logits_output_quantized"]

    def read(self, path, limit=1023):
        seen, past, ids = self.encode(prepare(Image.open(path))), [None] * LAYERS, [BOS]
        while len(ids) <= limit:
            best = int(self.step(ids[-1], len(ids) - 1, past, seen).argmax())
            if best == EOS or self.stuck(ids):
                break
            ids.append(best)
        mx.clear_cache()            # every picture has another size: what is kept would add up to gigabytes
        return self.text(ids[1:])

    @staticmethod
    def stuck(ids):
        """The same up to 32 symbols, over and over"""
        return len(ids) % 32 == 0 and len(ids) >= 256 and any(ids[-256:] == (ids[-n:] * (256 // n + 1))[-256:] for n in range(1, 33))

    def text(self, ids):
        out, raw = "", bytearray()
        for t in [self.tokens[i] for i in ids] + [""]:
            if t.startswith("<0x") and t.endswith(">"):         # a byte of a character that is not in the list
                raw.append(int(t[1:-1], 16))
                continue
            if raw:
                out, raw = out + raw.decode("utf-8", "replace"), bytearray()
            word = out[out.rfind("\\") + 1:]
            if t[:1].isalpha() and "\\" in out and word.isalpha() and word.isascii():
                out += " "
            out += " " if t == "<sp>" else t
        return out.strip()
