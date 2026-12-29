#!/usr/bin/env python3
"""Draws the pictures of the scoreboards and packs them into Lua files, because clients only receive Lua from this repository.

    pip install skia-python scipy numpy        (Debian/Ubuntu also: apt-get install libegl1 libgl1)
    python3 tools/make_board_art.py            writes gamemodes/zcity/gamemode/libraries/scoreboards/cl_art_*.lua
    python3 tools/make_board_art.py preview/   also saves every picture as a PNG

Most pictures are white with transparency, the layouts give them their colour. Everything here is generated, no outside artwork.
"""
import base64
import io
import math
import os
import re
import sys

import numpy as np
import skia
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

OUT = os.path.join(os.path.dirname(__file__), "..", "gamemodes", "zcity", "gamemode", "libraries", "scoreboards")
FILE_LIMIT = 40000  # bytes of PNG in one Lua file. Garry's Mod refuses files above 64 KB compressed.
ART = {}


def art(function):
    ART[function.__name__] = function
    return function


def rng(seed):
    return np.random.default_rng(seed)


def noise(w, h, cell, seed, stretch=1.0):
    """Smooth noise between 0 and 1. cell: size of a spot in pixels, stretch: how much longer it is sideways."""
    small = rng(seed).random((max(2, int(h / cell) + 3), max(2, int(w / cell / stretch) + 3)))
    big = zoom(small, (h / (small.shape[0] - 2), w / (small.shape[1] - 2)), order=3)[:h, :w]
    return np.clip(big, 0, 1)


def clouds(w, h, cell, seed):
    total = sum(noise(w, h, max(1.5, cell / 2 ** i), seed + i) / 2 ** i for i in range(4)) / 1.875
    return (total - total.min()) / (total.max() - total.min())


def step(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return (x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1


def white(alpha, levels=48):
    alpha = np.round(np.clip(alpha, 0, 1) * levels) / levels
    out = np.full(alpha.shape + (4,), 255, np.uint8)
    out[..., 3] = np.round(alpha * 255)
    return out


def shaded(value, alpha, levels=24):
    """Gray picture, tinted by the layout like the white ones."""
    out = np.zeros(alpha.shape + (4,), np.uint8)
    out[..., :3] = (np.round(np.clip(value, 0, 1) * levels) / levels * 255)[..., None]
    out[..., 3] = np.round(np.clip(alpha, 0, 1) * 32) / 32 * 255
    return out


class Canvas:
    """Skia canvas in units of the final picture, drawn at twice the size."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.surface = skia.Surface(w * 2, h * 2)
        self.c = self.surface.getCanvas()
        self.c.scale(2, 2)

    @staticmethod
    def paint(color=0xFFFFFFFF, stroke=None, blur=0):
        p = skia.Paint(AntiAlias=True, Color=color)
        if stroke:
            p.setStyle(skia.Paint.kStroke_Style)
            p.setStrokeWidth(stroke)
            p.setStrokeCap(skia.Paint.kRound_Cap)
            p.setStrokeJoin(skia.Paint.kRound_Join)
        if blur:
            p.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, blur))
        return p

    def path(self, points, color=0xFFFFFFFF, stroke=None, blur=0, smooth=False, close=True):
        path = skia.Path()
        n = len(points)
        if smooth:
            mid = lambda a, b: ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            if close:
                path.moveTo(*mid(points[-1], points[0]))
                for i in range(n):
                    path.quadTo(*points[i], *mid(points[i], points[(i + 1) % n]))
            else:
                path.moveTo(*points[0])
                for i in range(1, n - 1):
                    path.quadTo(*points[i], *(mid(points[i], points[i + 1]) if i < n - 2 else points[-1]))
        else:
            path.addPoly([skia.Point(*p) for p in points], close)
        self.c.drawPath(path, self.paint(color, stroke, blur))

    def svg(self, d, color=0xFFFFFFFF, stroke=None, blur=0):
        """The commands M, L, C, Q and Z of an SVG path."""
        path = skia.Path()
        call = {"M": path.moveTo, "L": path.lineTo, "C": path.cubicTo, "Q": path.quadTo}
        for command, numbers in re.findall(r"([MLCQZ])([^MLCQZ]*)", d):
            if command == "Z":
                path.close()
            else:
                call[command](*(float(n) for n in numbers.split()))
        self.c.drawPath(path, self.paint(color, stroke, blur))

    def circle(self, x, y, r, color=0xFFFFFFFF, stroke=None, blur=0):
        self.c.drawCircle(x, y, r, self.paint(color, stroke, blur))

    def oval(self, x, y, rx, ry, color=0xFFFFFFFF, stroke=None, blur=0):
        self.c.drawOval(skia.Rect.MakeLTRB(x - rx, y - ry, x + rx, y + ry), self.paint(color, stroke, blur))

    def rect(self, x, y, w, h, color=0xFFFFFFFF, r=0, stroke=None, blur=0):
        self.c.drawRoundRect(skia.Rect.MakeXYWH(x, y, w, h), r, r, self.paint(color, stroke, blur))

    def pixels(self):
        image = Image.fromarray(skia.Image.toarray(self.surface.makeImageSnapshot(), colorType=skia.kRGBA_8888_ColorType, alphaType=skia.kUnpremul_AlphaType))
        # Shrink with premultiplied colours, or the edges turn dark.
        data = np.asarray(image, np.float32) / 255
        data[..., :3] *= data[..., 3:]
        h, w = self.h, self.w
        data = data.reshape(h, 2, w, 2, 4).mean((1, 3))
        return data

    def alpha(self):
        return self.pixels()[..., 3]

    def colors(self, levels=32):
        data = self.pixels()
        a = data[..., 3]
        rgb = np.where(a[..., None] > 0, data[..., :3] / np.maximum(a[..., None], 1e-6), 0)
        out = np.zeros(a.shape + (4,), np.uint8)
        out[..., :3] = np.round(np.clip(rgb, 0, 1) * levels) / levels * 255
        out[..., 3] = np.round(a * levels) / levels * 255
        return out


# --- light, shadow and basic shapes
@art
def glow():
    x, y = grid(128, 128)
    r = np.sqrt(x * x + y * y)
    return white(np.clip(1 - r, 0, 1) ** 2.2, 160)


@art
def vignette():
    x, y = grid(160, 90)
    return white(step(0.35, 1.45, np.sqrt((x * 0.95) ** 2 + (y * 1.0) ** 2)), 160)


@art
def disc():
    c = Canvas(256, 256)
    c.circle(128, 128, 126)
    return white(c.alpha())


@art
def ring():
    c = Canvas(256, 256)
    c.circle(128, 128, 120, stroke=12)
    return white(c.alpha())


@art
def ringthin():
    c = Canvas(512, 512)
    c.circle(256, 256, 253, stroke=4)
    return white(c.alpha(), 8)


@art
def line():
    """Soft edged stroke for ropes, wires and any other line."""
    y = np.abs(np.linspace(-1, 1, 16))[:, None] * np.ones((1, 16))
    return white(1 - step(0.45, 0.95, y))


@art
def beam():
    """A cone of light that starts at the top."""
    x, y = grid(128, 256)
    down = (y + 1) / 2
    width = 0.08 + 0.86 * down
    return white(np.clip(1 - (np.abs(x) / width) ** 2, 0, 1) ** 1.6 * (1 - down) ** 1.3 * step(0, 0.04, down), 120)


@art
def smoke():
    """Puff of smoke or fog."""
    size = 224
    x, y = grid(size, size)
    puffs, r = np.zeros((size, size)), rng(5)
    for _ in range(26):
        a, far, wide = r.random() * 2 * math.pi, 0.42 * r.random() ** 0.6, 0.16 + 0.2 * r.random()
        puffs += np.exp(-(((x - math.cos(a) * far) ** 2 + (y - math.sin(a) * far * 0.8) ** 2) / wide ** 2)) * (0.4 + 0.6 * r.random())
    cloud = clouds(size, size, 80, 11)
    puffs = puffs / puffs.max() * (0.45 + 0.75 * cloud)
    return white(step(0.05, 0.9, puffs) * (1 - step(0.7, 0.98, np.hypot(x, y))), 40)


@art
def spark():
    x, y = grid(96, 96)
    x, y = np.abs(x), np.abs(y)
    star = np.clip(1 - (x ** 0.5 + y ** 0.5), 0, 1) ** 0.8 * 1.6
    return white(star + np.clip(1 - np.hypot(x, y) * 1.4, 0, 1) ** 3 * 0.5)


# --- paint
def brush(w, h, seed, dry=0.5, wave=0.06):
    r = rng(seed)
    x, y = np.linspace(0, 1, w)[None, :], np.linspace(-1, 1, h)[:, None]
    edge = 0.74 + 0.12 * (noise(w, 1, w / 5, seed)[0] - 0.5) + 0.05 * (noise(w, 1, w / 40, seed + 1)[0] - 0.5)
    bend = wave * np.sin(x * math.pi * 1.2 + r.random() * 3)
    body = 1 - step(-0.05, 0.05, np.abs(y - bend) - edge)
    rows = noise(8, h, 2.2, seed + 2)[:, :1] * 0.6 + noise(8, h, 9, seed + 3)[:, :1] * 0.4  # one value for every bristle
    streak = noise(w, h, 2.0, seed + 4, 60) * 0.65 + noise(w, h, 1.6, seed + 5, 14) * 0.35
    ends = step(0, 0.05, x - 0.015 - 0.05 * rows) * step(0, 0.05, 1 - x - 0.02 - 0.34 * (1 - rows) ** 1.4)
    ink = 1.25 - dry * (0.25 + 1.0 * x ** 1.6) - 0.55 * np.abs(y) ** 3 - (1 - rows) * 0.35
    return white(body * ends * step(0.0, 0.16, ink - (1 - streak) * 0.85), 24)


@art
def brush1():
    return brush(512, 128, 21, 0.45)


@art
def brush2():
    return brush(512, 96, 57, 0.75, 0.1)


@art
def brushwide():
    return brush(512, 256, 83, 0.6, 0.03)


def splat(size, seed, drops, reach, core):
    r = rng(seed)
    c = Canvas(size, size)
    mid = size / 2
    c.path([(mid + math.cos(a) * core * size * (0.85 + 0.3 * r.random()), mid + math.sin(a) * core * size * (0.85 + 0.3 * r.random())) for a in np.linspace(0, 2 * math.pi, 15)[:-1]], smooth=True)
    for _ in range(drops):
        a, far = r.random() * 2 * math.pi, core * size + (reach - core) * size * r.random() ** 1.5
        thick = size * 0.012 + size * 0.03 * r.random()
        ex, ey = mid + math.cos(a) * far, mid + math.sin(a) * far
        side = (math.cos(a + math.pi / 2), math.sin(a + math.pi / 2))
        base = core * size * 0.7
        c.path([(mid + math.cos(a) * base + side[0] * thick * 1.8, mid + math.sin(a) * base + side[1] * thick * 1.8), (ex + side[0] * thick * 0.3, ey + side[1] * thick * 0.3),
                (ex - side[0] * thick * 0.3, ey - side[1] * thick * 0.3), (mid + math.cos(a) * base - side[0] * thick * 1.8, mid + math.sin(a) * base - side[1] * thick * 1.8)])
        c.circle(ex, ey, thick * (0.7 + 0.6 * r.random()))
        if r.random() < 0.7:
            further = far + size * 0.05 * (1 + r.random())
            if further < size * 0.485:
                c.circle(mid + math.cos(a) * further, mid + math.sin(a) * further, thick * 0.45)
    soft = gaussian_filter(c.alpha(), size / 110)
    return white(step(0.38, 0.62, soft), 16)


@art
def splat1():
    return splat(320, 5, 30, 0.45, 0.24)


@art
def splat2():
    return splat(256, 17, 16, 0.44, 0.17)


@art
def spray():
    size = 256
    x, y = grid(size, size)
    r = np.hypot(x, y)
    dots = rng(4).random((size, size))
    mist = np.clip(1.25 - r * 1.45, 0, 1)
    fill = step(0.0, 0.45, mist - gaussian_filter(dots, 0.6) * 0.55 + 0.12)
    return white(np.where(r < 0.99, fill, 0), 12)


@art
def drips():
    """Paint that runs down from the top edge."""
    r = rng(12)
    c = Canvas(512, 160)
    c.path([(0, -10)] + [(x, 14 + 9 * r.random()) for x in range(0, 540, 22)] + [(520, -10)], smooth=False)
    x = 8.0
    while x < 505:
        wide, tall = 3 + 6 * r.random(), 20 + 125 * r.random() ** 2.2
        c.path([(x - wide * 2.2, 8), (x - wide * 0.8, 26), (x - wide * 0.65, tall - wide), (x + wide * 0.65, tall - wide), (x + wide * 0.8, 26), (x + wide * 2.2, 8)])
        c.oval(x, tall - wide * 0.4, wide * 0.95, wide * 1.35)
        x += wide * 2 + 5 + 28 * r.random()
    return white(step(0.3, 0.7, gaussian_filter(c.alpha(), 1.4)), 12)


@art
def scratch():
    """Quick marker circle around something."""
    c = Canvas(256, 256)
    r = rng(8)
    points = []
    for i in range(46):
        a = -2.2 + i / 45 * 2 * math.pi * 1.55
        far = 108 + 9 * math.sin(i * 0.55) - i * 0.25
        points.append((128 + math.cos(a) * far + 2 * r.random(), 128 + math.sin(a) * far * 0.94 + 2 * r.random()))
    c.path(points, stroke=7, smooth=True, close=False)
    rough = noise(256, 256, 2.5, 3)
    return white(c.alpha() * step(0.12, 0.4, rough + 0.22), 12)


# --- paper and things
@art
def paper():
    """Old paper with torn, darker edges."""
    w, h = 224, 288
    x, y = grid(w, h)
    rough = 0.05 * (noise(w, h, 26, 1) - 0.5) + 0.05 * (noise(w, h, 7, 2) - 0.5) + 0.02 * (noise(w, h, 2.5, 3) - 0.5)
    edge = 0.955 - np.maximum(np.abs(x), np.abs(y) ** 1.0) + rough
    stain = clouds(w, h, 90, 5)
    value = 0.97 - 0.16 * stain - 0.42 * np.exp(-np.clip(edge, 0, 1) * 17) - 0.05 * noise(w, h, 3, 9)
    return shaded(value, step(0.0, 0.018, edge), 22)


@art
def photo():
    """Instant photo without the picture."""
    c = Canvas(176, 208)
    c.rect(8, 8, 160, 192, 0xFFF4F1E8, 3)
    c.rect(8, 170, 160, 30, 0xFFEAE6DA, 3)
    c.rect(18, 18, 140, 140, 0xFF1A1716, 1)
    return c.colors(48)


@art
def softbox():
    c = Canvas(96, 96)
    c.rect(20, 20, 56, 56, r=6, blur=8)
    return white(c.alpha(), 64)


@art
def peg():
    c = Canvas(28, 72)
    c.path([(6, 3), (13, 3), (13.5, 40), (15, 69), (8, 69), (4, 30)], 0xFFC9A26B)
    c.path([(15, 3), (22, 3), (24, 30), (20, 69), (15.5, 69), (14.5, 40)], 0xFFB48A52)
    c.rect(3, 26, 22, 5, 0xFF8C8F94, 2)
    c.rect(3, 26, 22, 2, 0xFFD5D8DC, 1)
    return c.colors(24)


@art
def pin():
    """Marker of a map."""
    c = Canvas(160, 208)
    c.svg("M80 6 C36 6 8 38 8 80 C8 124 50 150 80 202 C110 150 152 124 152 80 C152 38 124 6 80 6 Z")
    return white(c.alpha(), 16)


@art
def balloon():
    w, h = 176, 224
    c = Canvas(w, h)
    c.svg("M88 6 C38 6 10 44 10 88 C10 138 54 184 82 194 L74 208 Q88 214 102 208 L94 194 C122 184 166 138 166 88 C166 44 138 6 88 6 Z")
    x, y = grid(w, h)
    shade = 1 - 0.42 * step(0.25, 1.25, np.hypot(x + 0.3, (y + 0.42) * 1.05))
    return shaded(shade, c.alpha(), 40)


@art
def shine():
    """Reflection on round things."""
    c = Canvas(192, 192)
    c.svg("M34 78 C40 46 66 26 98 22 C74 38 56 58 50 88 C46 104 32 98 34 78 Z", blur=2.5)
    c.oval(144, 146, 16, 8, 0x66FFFFFF, blur=5)
    return white(c.alpha() * 0.9, 24)


@art
def bomb():
    c = Canvas(256, 256)
    c.rect(146, 28, 52, 40, 0xFF2B2B33, 8)
    c.c.save()
    c.c.rotate(32, 172, 60)
    c.rect(142, 34, 58, 44, 0xFF34343E, 8)
    c.rect(142, 34, 58, 12, 0xFF50505E, 6)
    c.c.restore()
    p = c.paint()
    p.setShader(skia.GradientShader.MakeRadial(skia.Point(88, 112), 170, [0xFF6A6A7C, 0xFF2A2A33, 0xFF08080B], [0, 0.45, 1]))
    c.c.drawCircle(116, 152, 98, p)
    c.svg("M38 138 C44 106 64 84 94 76 C78 94 64 116 58 146 C54 160 36 156 38 138 Z", 0xB0FFFFFF, blur=3)
    c.circle(116, 152, 97, 0x50FF9A50, stroke=3)
    return c.colors(64)


@art
def potato():
    w, h = 320, 256
    c = Canvas(w, h)
    d = "M56 74 C92 24 158 16 214 34 C276 54 314 98 304 150 C294 206 238 240 170 238 C98 236 36 214 20 162 C10 128 34 102 56 74 Z"
    c.svg(d)
    a = c.alpha()
    x, y = grid(w, h)
    light = np.clip(0.98 - 0.52 * np.hypot(x + 0.28, y + 0.45) ** 1.35, 0.2, 1)
    light = light + 0.10 * (clouds(w, h, 40, 6) - 0.5)
    spots = Canvas(w, h)
    r = rng(3)
    for _ in range(26):
        spots.oval(40 + 240 * r.random(), 45 + 165 * r.random(), 2 + 4 * r.random(), 1.5 + 2 * r.random(), blur=0.8)
    for ex, ey in ((104, 88), (214, 84), (252, 152), (84, 168), (164, 200)):
        spots.svg("M%d %d Q%d %d %d %d" % (ex - 14, ey, ex, ey - 9, ex + 14, ey + 2), stroke=4, blur=0.8)
    light -= spots.alpha() * 0.28
    out = np.zeros((h, w, 4), np.uint8)
    dark, bright = np.array([98, 56, 26]), np.array([238, 190, 112])
    out[..., :3] = np.round((dark + (bright - dark) * (np.round(np.clip(light, 0, 1) * 48) / 48)[..., None]))
    out[..., 3] = np.round(a * 32) / 32 * 255
    return out


@art
def flame():
    c = Canvas(128, 192)
    c.svg("M64 4 C70 40 112 66 116 118 C120 160 96 188 64 188 C32 188 8 160 12 120 C14 92 34 82 36 52 C48 60 54 72 54 86 C66 66 70 34 64 4 Z", blur=4)
    x, y = grid(128, 192)
    return white(c.alpha() * (0.55 + 0.45 * step(-0.9, 0.7, y)), 40)


@art
def cell():
    """Membrane of a germ."""
    c = Canvas(256, 256)
    points = [(128 + math.cos(a) * (108 + 8 * math.sin(3 * a + 1) + 5 * math.sin(5 * a)), 128 + math.sin(a) * (108 + 8 * math.sin(3 * a + 1) + 5 * math.sin(5 * a))) for a in np.linspace(0, 2 * math.pi, 49)[:-1]]
    c.path(points, 0x38FFFFFF, smooth=True)
    c.path(points, stroke=7, smooth=True)
    r = rng(9)
    for i in range(26):
        a = i / 26 * 2 * math.pi + 0.15 * r.random()
        far = 114 + 7 * math.sin(3 * a + 1) + 5 * math.sin(5 * a)
        c.path([(128 + math.cos(a) * far, 128 + math.sin(a) * far), (128 + math.cos(a) * (far + 8), 128 + math.sin(a) * (far + 8))], stroke=4, close=False)
        c.circle(128 + math.cos(a) * 94 + 8 * r.random(), 128 + math.sin(a) * 94 + 8 * r.random(), 2 + 3.5 * r.random(), 0x90FFFFFF)
    return white(c.alpha(), 24)


@art
def shield():
    c = Canvas(192, 232)
    c.svg("M96 6 C70 24 38 30 10 28 C8 110 22 184 96 226 C170 184 184 110 182 28 C154 30 122 24 96 6 Z")
    return white(c.alpha(), 16)


@art
def lambda_():
    c = Canvas(256, 256)
    c.circle(128, 128, 108, stroke=20)
    c.path([(84, 62), (118, 62), (168, 176), (190, 168), (196, 188), (154, 204), (120, 124), (88, 198), (62, 198), (108, 98), (100, 82), (84, 82)])
    a = c.alpha()
    return white(step(0.25, 0.75, a * (0.72 + 0.6 * noise(256, 256, 3, 2)) + 0.12 * (a > 0.5)), 12)


@art
def crown():
    c = Canvas(192, 128)
    c.path([(18, 104), (10, 34), (54, 70), (92, 14), (134, 68), (182, 28), (172, 106), (18, 104)], stroke=10, smooth=False, close=False)
    c.path([(26, 120), (170, 119)], stroke=7, close=False)
    return white(c.alpha() * step(0.1, 0.4, noise(192, 128, 2.5, 6) + 0.2), 12)


@art
def burst():
    size = 512
    x, y = grid(size, size)
    angle, r = np.arctan2(y, x), np.hypot(x, y)
    rays = step(-0.03, 0.03, np.sin(angle * 14) * np.minimum(1, r * 3) * 0.5)
    return white(rays * (1 - step(0.55, 1.0, r)), 20)


@art
def halftone():
    size = 256
    y, x = np.mgrid[0:size, 0:size]
    cell_ = 16
    u, v = (x + y) / math.sqrt(2) / cell_ * math.sqrt(2), (x - y) / math.sqrt(2) / cell_ * math.sqrt(2)
    d = np.hypot(u % 1 - 0.5, v % 1 - 0.5)
    fade = 1 - y / size
    return white(1 - step(-0.05, 0.05, d - 0.62 * fade ** 0.8), 8)


@art
def bricks():
    """Joints of a brick wall. It repeats without a seam."""
    w, h = 256, 256
    a = np.zeros((h, w))
    rough = noise(w, h, 5, 5)
    rows, columns = 8, 4
    y, x = np.mgrid[0:h, 0:w]
    row = y // (h // rows)
    shift = (row % 2) * (w // columns // 2)
    across, down = (x + shift) % (w // columns), y % (h // rows)
    a[(across < 3) | (down < 3)] = 1
    edge = np.minimum(np.minimum(across, w // columns - across), np.minimum(down, h // rows - down))
    tone = rng(6).random((rows, columns))[row, ((x + shift) // (w // columns)) % columns]
    return white(np.maximum(a * 0.9, tone * 0.34 + (edge < 5) * 0.12 * rough + 0.10 * (rough > 0.62)), 10)


@art
def pistol():
    c = Canvas(256, 176)
    c.path([(14, 40), (22, 30), (222, 30), (230, 24), (238, 30), (240, 62), (150, 66), (148, 92), (128, 100), (92, 100), (84, 104), (66, 160), (20, 156), (38, 84), (34, 70), (16, 62)])
    hole = Canvas(256, 176)
    hole.path([(96, 74), (134, 72), (133, 84), (122, 90), (92, 90)])
    hole.rect(150, 38, 40, 7, r=2)
    hole.path([(44, 34), (44, 56)], stroke=3, close=False)
    hole.path([(54, 34), (54, 56)], stroke=3, close=False)
    hole.path([(64, 34), (64, 56)], stroke=3, close=False)
    return white(np.clip(c.alpha() - hole.alpha(), 0, 1), 12)


@art
def topo():
    """Height lines of a map. It repeats without a seam."""
    size = 512
    y, x = np.mgrid[0:size, 0:size] / size * 2 * math.pi
    r = rng(2)
    field = sum(r.normal() / (1 + k * 0.55) * np.sin(kx * x + ky * y + r.random() * 6.28) for k, (kx, ky) in enumerate([(1, 0), (0, 1), (1, 1), (1, -1), (2, 1), (1, 2), (2, -1), (3, 1), (2, 3), (3, -2)]))
    field = field / np.abs(field).max() * 7
    gy, gx = np.gradient(field)
    distance = np.abs((field % 1) - 0.5) / np.maximum(np.hypot(gx, gy), 1e-3)
    bold = np.abs((field / 4 % 1) - 0.625) / np.maximum(np.hypot(gx, gy) / 4, 1e-3)
    return white(np.maximum((1 - step(0.4, 1.2, distance)) * 0.6, 1 - step(0.9, 1.8, bold)), 6)


@art
def stain():
    """Ring of a coffee cup."""
    size = 224
    x, y = grid(size, size)
    r = np.hypot(x, y) + 0.015 * (noise(size, size, 40, 4) - 0.5)
    a = np.exp(-((r - 0.84) / 0.022) ** 2) * (0.5 + 0.6 * noise(size, size, 30, 7)) + np.exp(-((r - 0.78) / 0.05) ** 2) * 0.3 * noise(size, size, 22, 8) + (r < 0.84) * 0.07
    return white(a, 24)


@art
def cloud():
    c = Canvas(256, 128)
    for x, y, r in ((52, 84, 34), (92, 60, 42), (140, 48, 44), (186, 66, 38), (214, 88, 28)):
        c.circle(x, y, r)
    c.rect(34, 78, 196, 40, r=20)
    return white(c.alpha(), 12)


# --- silhouettes along the bottom of the screen
class Strip(Canvas):
    """Everything that crosses the left or right edge continues on the other side, so the picture can repeat."""

    def path(self, points, *args, **kwargs):
        for shift in (-self.w, 0, self.w):
            super().path([(x + shift, y) for x, y in points], *args, **kwargs)

    def oval(self, x, *args, **kwargs):
        for shift in (-self.w, 0, self.w):
            super().oval(x + shift, *args, **kwargs)

    def rect(self, x, *args, **kwargs):
        for shift in (-self.w, 0, self.w):
            super().rect(x + shift, *args, **kwargs)


def ground(c, height, amount, seed):
    line_ = height - amount * noise(c.w, 1, c.w / 7, seed)[0] - amount * 0.25 * noise(c.w, 1, 14, seed + 1)[0]
    fade = np.clip(np.arange(c.w)[::-1] / 90, 0, 1)
    line_ = line_ * fade + line_[0] * (1 - fade)
    c.path([(0, c.h)] + [(x, line_[x]) for x in range(0, c.w, 4)] + [(c.w, line_[-1]), (c.w, c.h)])
    return line_


@art
def desert():
    c = Strip(1024, 224)
    for x, w, h in ((40, 190, 120), (190, 110, 76), (770, 230, 138), (690, 100, 84)):
        c.path([(x, 200), (x + w * 0.16, 200 - h * 0.55), (x + w * 0.2, 200 - h), (x + w * 0.78, 200 - h * 0.97), (x + w * 0.84, 200 - h * 0.5), (x + w, 200)], 0x90FFFFFF)
    top = ground(c, 208, 22, 31)
    for x, s in ((92, 1.0), (330, 0.62), (610, 0.75), (930, 1.12)):
        y = top[x] + 6
        c.path([(x, y), (x, y - 104 * s)], stroke=17 * s, close=False)
        c.path([(x, y - 38 * s), (x - 30 * s, y - 40 * s), (x - 30 * s, y - 74 * s)], stroke=12 * s, close=False, smooth=True)
        c.path([(x, y - 52 * s), (x + 28 * s, y - 54 * s), (x + 28 * s, y - 90 * s)], stroke=12 * s, close=False, smooth=True)
    return white(c.alpha(), 8)


@art
def forest():
    c = Strip(1024, 224)
    r = rng(14)
    for color, low, high, amount in ((0x80FFFFFF, 120, 190, 46), (0xFFFFFFFF, 60, 140, 40)):
        for _ in range(amount):
            x, tall = r.random() * 1024, low + (high - low) * r.random()
            wide = tall * (0.17 + 0.05 * r.random())
            points = [(x, 214 - tall)]
            tiers = 7
            for i in range(1, tiers + 1):
                points += [(x + wide * i / tiers, 214 - tall + tall * i / tiers), (x + wide * i / tiers * 0.55, 214 - tall + tall * (i / tiers) - 1)]
            left = [(2 * x - px, py) for px, py in reversed(points[1:])]
            c.path(points + left, color)
    ground(c, 214, 14, 3)
    return white(c.alpha(), 8)


@art
def city():
    c = Strip(1024, 224)
    r = rng(22)
    for color, low, high in ((0x70FFFFFF, 90, 190), (0xFFFFFFFF, 40, 128)):
        x = 0
        while x < 1024:
            wide, tall = 26 + 56 * r.random(), low + (high - low) * r.random() ** 1.4
            wide = wide if x + wide < 1000 else 1024 - x
            c.rect(x, 224 - tall, wide + 1, tall, color)
            kind = r.random()
            if kind < 0.25:
                c.path([(x + wide * 0.5, 224 - tall), (x + wide * 0.5, 224 - tall - 24)], color, stroke=2, close=False)
            elif kind < 0.45:
                c.rect(x + wide * 0.2, 224 - tall - 9, wide * 0.4, 10, color)
            elif kind < 0.6:
                c.path([(x, 224 - tall), (x + wide * 0.5, 224 - tall - 16), (x + wide, 224 - tall)], color)
            x += wide
    a = c.alpha()
    lights = Canvas(1024, 224)
    for _ in range(120):
        lights.rect(int(r.random() * 256) * 4, 110 + int(r.random() * 18) * 6, 2.6, 3.2)
    return white(np.where(a > 0.95, a - lights.alpha() * 0.6, a), 8)


@art
def crowd():
    """People with raised fists, seen from behind."""
    c = Strip(1024, 224)
    r = rng(41)
    for color, base, scale, count in ((0x70FFFFFF, 206, 0.86, 21), (0xFFFFFFFF, 236, 1.16, 15)):
        for i in range(count):
            s = scale * (0.88 + 0.24 * r.random())
            x, y = (i + 0.5 + 0.55 * (r.random() - 0.5)) * 1024 / count, base + 14 * (r.random() - 0.5)
            at = lambda *points: [(x + px * s, y + py * s) for px, py in points]
            c.path(at((-34, 60), (-35, -28), (-30, -46), (-12, -56), (-7, -66), (7, -66), (12, -56), (30, -46), (35, -28), (34, 60)), color)
            c.oval(x, y - 80 * s, 13.5 * s, 17.5 * s, color)
            if r.random() < 0.45:
                c.path(at((-15, -78), (-15, -92), (-8, -101), (8, -101), (15, -92), (15, -78), (10, -60), (-10, -60)), color, smooth=True)
            if r.random() < 0.68:
                m = 1 if r.random() < 0.5 else -1
                out, up = 40 + 8 * r.random(), 116 + 26 * r.random()
                c.path(at((m * 18, -50), (m * 34, -34), (m * (out + 10), -72), (m * (out - 1), -up), (m * (out - 14), -up), (m * (out - 10), -76)), color)
                hx, hy = out - 7.5, up + 7
                c.path(at((m * (hx - 9), -hy + 8), (m * (hx - 10), -hy - 6), (m * (hx - 5), -hy - 11), (m * (hx + 6), -hy - 11), (m * (hx + 10), -hy - 5), (m * (hx + 9), -hy + 8)), color)
    return white(c.alpha(), 8)


@art
def hills():
    c = Strip(1024, 224)
    for x, rx, ry in ((130, 190, 150), (430, 150, 96), (720, 220, 176), (980, 170, 120)):
        c.oval(x, 226, rx, ry, 0xA0FFFFFF)
    for x, rx, ry in ((20, 170, 76), (300, 200, 96), (590, 180, 72), (860, 220, 92)):
        c.oval(x, 226, rx, ry)
    return white(c.alpha(), 8)


# --- icons
@art
def sound():
    c = Canvas(64, 64)
    c.path([(8, 24), (19, 24), (33, 11), (33, 53), (19, 40), (8, 40)], stroke=3)
    c.path([(8, 24), (19, 24), (33, 11), (33, 53), (19, 40), (8, 40)])
    c.svg("M42 22 Q49 32 42 42", stroke=5)
    c.svg("M49 14 Q61 32 49 50", stroke=5)
    return white(c.alpha(), 16)


@art
def mute():
    c = Canvas(64, 64)
    c.path([(8, 24), (19, 24), (33, 11), (33, 53), (19, 40), (8, 40)], stroke=3)
    c.path([(8, 24), (19, 24), (33, 11), (33, 53), (19, 40), (8, 40)])
    c.path([(42, 24), (58, 40)], stroke=5.5, close=False)
    c.path([(58, 24), (42, 40)], stroke=5.5, close=False)
    return white(c.alpha(), 16)


def png(pixels):
    image = Image.fromarray(pixels, "RGBA")
    buffer = io.BytesIO()
    image.save(buffer, "PNG", optimize=True, compress_level=9)
    return buffer.getvalue()


def main():
    preview = sys.argv[1] if len(sys.argv) > 1 else None
    files, used = [[]], 0
    for name, function in ART.items():
        name = name.rstrip("_")
        pixels = function()
        data = png(pixels)
        if preview:
            os.makedirs(preview, exist_ok=True)
            open(os.path.join(preview, name + ".png"), "wb").write(data)
        assert len(data) <= FILE_LIMIT, name
        if used + len(data) > FILE_LIMIT:
            files.append([])
            used = 0
        used += len(data)
        files[-1].append((name, base64.b64encode(data).decode()))
        print("%-10s %4dx%-4d %6d bytes" % (name, pixels.shape[1], pixels.shape[0], len(data)))
    for old in os.listdir(OUT):
        if old.startswith("cl_art_"):
            os.remove(os.path.join(OUT, old))
    for i, pictures in enumerate(files, 1):
        with open(os.path.join(OUT, "cl_art_%02d.lua" % i), "w", newline="\n") as f:
            f.write("-- Generated by tools/make_board_art.py, do not edit.\n")
            for name, data in pictures:
                f.write('zb.BoardArt.Add("%s", "%s")\n' % (name, data))
    print(len(files), "files,", sum(len(d) for p in files for _, d in p) * 3 // 4, "bytes")


if __name__ == "__main__":
    main()
