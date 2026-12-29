"""Makes the pictures of the scoreboards (libraries/scoreboards/cl_art_*.lua) from gamemodes/zcity/backgrounds.

The radial menu (homigrad/hud/cl_radial_menu.lua) uses "hole" and "smear" from here too.

The board looks like a worn out tape, so the pictures are small, soft and nearly without colour. The moving dirt is drawn by the
game (cl_board.lua). Clients of this repository only download Lua, that is why the files are packed into Lua.

    pip install numpy scipy pillow fonttools brotli
    python3 tools/make_board_art.py [directory for a preview]

The lettering is VT323 (tools/board_art, SIL Open Font License). The pictures were made by Z-City players: see CREDITS.
The pictures in tools/board_art were made in Blender for this repository: see SCENES."""
import base64, glob, io, lzma, os, sys
import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = ROOT + "/gamemodes/zcity/backgrounds/"
TARGET = ROOT + "/gamemodes/zcity/gamemode/libraries/scoreboards/"
ART = ROOT + "/tools/board_art/"
W, H = 1920, 1080          # the pictures are composed for this screen
OUT = (800, 450)           # and saved in this size,
OUT_SCENE = (960, 540)     # Blender pictures in this one, they have more details
LIMIT = 40000              # compressed bytes per Lua file, the game allows 64 KB
CREDITS = {"squad": "hillaro", "gunship": "hillaro", "airboat": "hillaro"}
# Blender pictures: tools/board_art/<name>.jpg, 1920x1080. Which layout of cl_board_modes.lua it is for ("left" and "right": the side of
# the list), brightness, how much of the colour stays and how many pixels it moves up.
SCENES = {
    "standard": ("left", 1.1, 0.9, 0),
    "soe": ("left", 1.1, 0.9, 0),
    "suicidelunatic": ("left", 1.1, 0.9, 0),
    "gunfreezone": ("right", 1.1, 0.9, 0),
    "wildwest": ("credits", 1.3, 0.9, 0),
    "cstrike": ("teams", 1.15, 0.9, 110),
    "riot": ("teams", 1.15, 0.9, 60),
    "dm": ("right", 1.1, 0.9, 0),
    "pathowogen": ("right", 1.0, 0.9, 0),
    "funye": ("credits", 1.1, 0.9, 0),
}
yy, xx = np.mgrid[0:H, 0:W].astype("f4")


def ramp(value, start, end):
    """0 at start, 1 at end, soft in between"""
    t = np.clip((value - start) / (end - start), 0, 1)
    return (t * t * (3 - 2 * t))[..., None]


def load(name, hide=(), folder=SOURCE):
    """hide: rectangles that get the colour next to them, for signatures and chat on the screenshots"""
    image = Image.open(folder + name).convert("RGB").resize((W, H), Image.LANCZOS)
    a = np.asarray(image).astype("f4") / 255
    for x0, y0, x1, y1 in hide:
        t = np.linspace(0, 1, x1 - x0)[None, :, None]
        a[y0:y1, x0:x1] = a[y0:y1, x0 - 6:x0].mean(1, keepdims=True) * (1 - t) + a[y0:y1, min(x1, W - 6):min(x1 + 6, W)].mean(1, keepdims=True) * t
    return a


def place(a, zoom, x, y, to_x, to_y):
    """The point x, y of the picture goes to to_x, to_y"""
    at = [(yy - to_y) / zoom + y, (xx - to_x) / zoom + x]
    return np.stack([map_coordinates(a[..., i], at, order=1, mode="constant") for i in range(3)], -1)


def grade(a, gain=1.0, gamma=1.0, color=0.2):
    grey = (a @ np.array([0.3, 0.59, 0.11], "f4"))[..., None]
    return np.clip((grey + (a - grey) * color) * gain, 0, 1) ** gamma


def light(layout):
    """Dark where the names, the buttons and the round time stand"""
    names = {"left": ramp(-xx, -1160, -600), "right": ramp(xx, 700, 1260), "teams": ramp(yy, 430, 690), "credits": ramp(yy, 500, 800)}[layout]
    if layout in ("left", "right"): names = np.maximum(names, ramp(yy, 850, 960))  # spectators and buttons
    across = {"right": ramp(-xx, -590, -360), "teams": ramp(-np.abs(xx - 960), -420, -180)}.get(layout, ramp(xx, 1330, 1560))
    clock = across * ramp(-yy, -330, -210)
    if layout == "teams": clock = np.maximum(clock, ramp(-xx, -620, -420) * ramp(-yy, -190, -120))  # name of the mode
    return (1 - 0.92 * names) * (1 - 0.75 * clock)


def pictures():
    both = load("swatteam.png", [(1730, 1010, 1914, 1074)])
    right = ramp(xx, 930, 960)
    a = grade(both, 1, 1, 0.22)
    a = place(a * (1 - right) * 1.7 + a ** 1.9 * right * 0.42, 1.08, 960, 440, 960, 330)
    yield "squad", np.clip(a, 0, 1) * (1 - 0.96 * ramp(yy, 400, 680))

    cellar = load("20260125163508_1.jpg")
    a = grade(place(cellar, 1.5, 830, 520, 960, 330), 3.1, 1.1, 0.2)
    yield "cellar", a * (1 - 0.96 * ramp(yy, 400, 660)) * (1 - 0.6 * ramp(np.abs(xx - 960), 500, 960))

    sky = load("hl2coop.png")
    a = grade(place(sky, 2.1, 330, 210, 960, 300), 0.62, 2.2, 0.15)
    yield "gunship", a * (1 - 0.97 * ramp(yy, 330, 640)) * ramp(xx, 270, 720) * (1 - 0.7 * ramp(xx, 1300, 1920))

    a = grade(place(sky, 1.0, 1000, 560, 1210, 500), 0.6, 2.3, 0.2)
    yield "airboat", a * (0.05 + 0.95 * ramp(xx, 420, 900)) * (1 - 0.92 * ramp(yy, 720, 960)) * (1 - 0.7 * ramp(xx, 1500, 1920))

    night = load("20E81B1.JPG")
    a = grade(place(night, 2.0, 800, 470, 640, 470), 1.35, 1.1, 0.25)
    yield "block", a * (1 - 0.96 * ramp(xx, 700, 1260)) * (1 - 0.88 * ramp(yy, 720, 960))

    for name, (layout, gain, color, up) in SCENES.items():
        a = np.pad(load(name + ".jpg", folder=ART)[up:], ((0, up), (0, 0), (0, 0)))
        yield name, grade(a, gain, 1.2, color) * light(layout)


def jpeg(a, scene):
    soft, twice, size = (0.6, 0.1, OUT_SCENE) if scene else (1.5, 0.16, OUT)
    a = gaussian_filter1d(a, soft, axis=1)
    a = a * (1 - twice) + np.roll(a, 14, axis=1) * twice  # a tape shows everything twice
    image = Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).resize(size, Image.LANCZOS)
    file = io.BytesIO()
    image.save(file, "JPEG", quality=62, optimize=True)
    return file.getvalue()


def png(image):
    file = io.BytesIO()
    image.save(file, "PNG", optimize=True)
    return file.getvalue()


def noise():
    """Dirt that repeats: short horizontal strokes, only in the alpha channel"""
    random = np.random.default_rng(4)
    a = gaussian_filter1d(random.normal(size=(128, 256)), 0.9, axis=1, mode="wrap")
    a = np.clip(a / a.std() * 0.24 + 0.2, 0, 1)
    a = (np.round(a * 11) / 11 * 255).astype("u1")
    image = Image.fromarray(np.dstack([np.full(a.shape + (3,), 255, "u1"), a]), "RGBA")
    return png(image)


def lines():
    """One dark gap between two lines of the screen, repeats"""
    a = (0.5 + 0.5 * np.cos(np.linspace(0, 2 * np.pi, 32, endpoint=False))) * 255
    a = np.repeat(a.astype("u1")[:, None], 4, 1)
    return png(Image.fromarray(np.dstack([np.zeros(a.shape + (3,), "u1"), a]), "RGBA"))


def mask(a, size, color, steps):
    """A picture in one colour, only the alpha channel changes. Fewer steps make a smaller file."""
    a = np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).resize(size, Image.LANCZOS)) / 255
    a = (np.round(a * steps) / steps * 255).astype("u1")
    return png(Image.fromarray(np.dstack([np.full(a.shape + (3,), color, "u1"), a]), "RGBA"))


def hole():
    """The dark of the radial menu: open in the middle, soft outside"""
    size = 512
    y, x = np.mgrid[0:size, 0:size] / (size - 1) * 2 - 1
    far = np.hypot(x, y) + gaussian_filter(np.random.default_rng(3).normal(size=(size, size)), 26) * 1.6
    return mask((0.18 + 0.82 * ramp(far, 0.22, 0.48)[..., 0]) * 0.9 * (1 - ramp(far, 0.56, 0.97)[..., 0]), (192, 192), 0, 64)


def smear():
    """Wiped blood behind the chosen word of the radial menu: starts wet on the left and dries out to the right. The game colours it."""
    wide, tall = 768, 192
    random = np.random.default_rng(5)
    y, x = np.meshgrid(np.linspace(-1, 1, tall), np.linspace(0, 1, wide), indexing="ij")

    def wave(size, soft): return gaussian_filter1d(random.normal(size=size), soft)

    def even(a): return a / a.std()

    y = y - wave(wide, 120) * 1.2
    upper = 0.60 - 0.16 * x + wave(wide, 7) * 0.22 + wave(wide, 45) * 0.5
    lower = 0.52 - 0.10 * x + wave(wide, 7) * 0.22 + wave(wide, 45) * 0.5
    a = (1 - ramp(y - lower, -0.10, 0.03)[..., 0]) * (1 - ramp(-y - upper, -0.10, 0.03)[..., 0])
    hair = even(gaussian_filter(random.normal(size=(tall, wide)), (0.9, 70), mode="nearest"))
    grain = even(gaussian_filter(random.normal(size=(tall, wide)), 1.1))
    row = even(wave(tall, 1.4))[:, None]
    a *= ramp(x - 0.018 * row, 0.035, 0.06)[..., 0] * (1 - ramp((x - 0.8 - 0.075 * row) / (0.13 - 0.025 * row), 0, 1)[..., 0])
    a *= np.clip(1.22 - 0.75 * x + (0.10 + 0.42 * x) * hair + 0.10 * grain, 0, 1)

    for _ in range(26):  # drops
        at, above, size = random.uniform(0.01, 0.99), random.normal() * 0.55, random.uniform(1.2, 4.2)
        a = np.maximum(a, 0.8 * (1 - ramp(np.hypot((x - at) * wide, (y - above) * tall / 2), size - 1, size + 1)[..., 0]))

    return mask(a, (384, 96), 255, 24)


SPEAKER = ["....#.....", "...##...#.", "..###....#", "#####.#..#", "#####..#.#", "#####..#.#", "#####.#..#", "..###....#", "...##...#.", "....#....."]
MUTED = ["....#.....", "...##.....", "..###.....", "#####.#.#.", "#####.#.#.", "#####..#..", "#####.#.#.", "..###.#.#.", "...##.....", "....#....."]
CELL, TALL, SIZE = 24, 60, 50   # a letter is 20 pixels wide and has 2 pixels of space around it


def letters():
    """The letters of VT323 in one picture and their order"""
    fonts = []
    for part in ("latin", "latin-ext"):
        font = TTFont(ART + "vt323-%s-400-normal.woff2" % part)
        font.flavor = None
        file = io.BytesIO()
        font.save(file)
        file.seek(0)
        fonts.append((ImageFont.truetype(file, SIZE), {c for c, g in font.getBestCmap().items() if font["hmtx"][g][0] and c > 32}))

    codes = sorted(set().union(*(codes for _, codes in fonts)))
    # Western and Turkish letters and some punctuation. The game writes everything else with a normal font.
    codes = [c for c in codes if c < 0x180 and c not in (0xA0, 0xAD) or chr(c) in "–—‘’“”•…€™"]
    sheet = Image.new("L", (1024, 512))
    draw = ImageDraw.Draw(sheet)
    columns = 1024 // CELL
    assert (len(codes) + 2 + columns - 1) // columns * TALL <= 512, len(codes)

    for i, code in enumerate(codes):
        font = next(font for font, known in fonts if code in known)
        x, y = i % columns * CELL + 2, i // columns * TALL + 5
        for bold in (0, 1):  # a little heavier than the original
            draw.text((x + bold, y + SIZE * 0.8), chr(code), font=font, fill=255, anchor="ls")

    for i, icon in enumerate((SPEAKER, MUTED), len(codes)):
        x, y = i % columns * CELL + 2, i // columns * TALL + 5 + 16
        for row, line in enumerate(icon):
            for column, dot in enumerate(line):
                if dot == "#": draw.rectangle((x + column * 2, y + row * 2, x + column * 2 + 1, y + row * 2 + 1), 255)

    white = Image.new("L", sheet.size, 255)
    return png(Image.merge("RGBA", (white, white, white, sheet))), "".join(map(chr, codes)) + "\ue000\ue001"


def main():
    files, preview = [], sys.argv[1] if len(sys.argv) > 1 else None
    for name, a in pictures(): files.append((name + ".jpg", jpeg(a, name in SCENES)))
    sheet, order = letters()
    files += [("noise.png", noise()), ("lines.png", lines()), ("hole.png", hole()), ("smear.png", smear()), ("letters.png", sheet)]

    for old in glob.glob(TARGET + "cl_art_*.lua"): os.remove(old)

    packs, size = [[]], 0
    for name, data in files:
        line = 'zb.BoardArt.Add("%s", "%s")\n' % (name, base64.b64encode(data).decode())
        packed = len(lzma.compress(line.encode()))
        if packs[-1] and size + packed > LIMIT: packs.append([]); size = 0
        packs[-1].append(line); size += packed
        print("%-14s %6d bytes" % (name, len(data)))
        if preview:
            os.makedirs(preview, exist_ok=True)
            open(os.path.join(preview, name), "wb").write(data)

    head = "-- Generated by tools/make_board_art.py, do not edit.\n"
    packs[-1].append('zb.BoardArt.letters = "%s"\n' % order.replace("\\", "\\\\").replace('"', '\\"'))
    for i, pack in enumerate(packs, 1):
        text = head + "".join(pack)
        open(TARGET + "cl_art_%02d.lua" % i, "w", encoding="utf-8", newline="\n").write(text)
        print("cl_art_%02d.lua" % i, len(lzma.compress(text.encode())), "bytes compressed")


if __name__ == "__main__": main()
