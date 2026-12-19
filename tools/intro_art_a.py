"""Generate Route A native handcrafted Python pixel-art intro cards (480x270, matching tools/meadow.py).

Outputs:
  docs/intro-route-a/card_1.png .. card_4.png  (480x270 native pixel art)
  docs/intro-route-a/watch_route_a.html        (self-contained 60fps interactive player with Web Audio SFX)
"""
from __future__ import annotations

import base64
import json
import math
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

W, H = 480, 270
ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "docs" / "intro-route-a"

# Shared warm meadow.py palette constants
INK = "492d35"
DARK_INK = "382434"
WOOD = "995035"
WOOD_DARK = "6e352b"
HONEY = "e59449"
CREAM = "ffe4a0"
GREEN_PAL = "214e40 286544 398342 5da43c 89c538 b7db4c e3ec81".split()

CARDS_META = [
    {
        "chapter": "序章 · 一",
        "title": "告别霓虹",
        "file": "card_1.png",
        "bg": "#141b29",
        "accent": "#90caf9",
        "fx": "harbor",
        "pan_from": [0.0, 0.0],
        "pan_to": [-14.0, -4.0],
        "text": "离开那座永远亮着灯的城市那天，\n你只想乘船去看看一片真正安静的海。",
    },
    {
        "chapter": "序章 · 二",
        "title": "紫汐之夜",
        "file": "card_2.png",
        "bg": "#170d26",
        "accent": "#ce93d8",
        "fx": "vortex",
        "pan_from": [8.0, 4.0],
        "pan_to": [-10.0, -6.0],
        "text": "第三夜，无风的海面骤然裂开一道暗紫色的漩涡。\n船体在星雾中解体，你紧抱一块浮木，坠入了海图之外的迷雾。",
    },
    {
        "chapter": "序章 · 三",
        "title": "翠汐初醒",
        "file": "card_3.png",
        "bg": "#242016",
        "accent": "#ffe082",
        "fx": "dawn",
        "pan_from": [-10.0, 3.0],
        "pan_to": [10.0, -4.0],
        "text": "再睁眼时，潮水温柔地退去。阳光、瀑布、野花与一座奇异的翠绿海岛就在眼前——\n草坪边，竟还立着一座挂满风铃的无人旧货摊。",
    },
    {
        "chapter": "序章 · 四",
        "title": "海平线之外",
        "file": "card_4.png",
        "bg": "#142530",
        "accent": "#a5d6a7",
        "fx": "horizon",
        "pan_from": [0.0, 6.0],
        "pan_to": [0.0, -8.0],
        "text": "“先活过今晚，再想办法回家吧。”\n你拍去衣角沾着的海盐，望了一眼茫茫雾海，转身向岛心走去。",
    },
]


class PixelCanvas:
    def __init__(self, w: int = W, h: int = H, seed: int = 729):
        self.w = w
        self.h = h
        # RGB base + RGBA draw mode gives true Porter-Duff alpha compositing in Pillow!
        self.im = Image.new("RGB", (w, h), (16, 20, 32))
        self.d = ImageDraw.Draw(self.im, "RGBA")
        self.rng = Random(seed)

    def rand(self, a: int, b: int) -> int:
        return self.rng.randint(a, b)

    def pick(self, seq):
        return self.rng.choice(seq)

    @staticmethod
    def col(hex_str: str) -> tuple[int, int, int, int]:
        h = hex_str.lstrip("#")
        if len(h) == 6:
            return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
        if len(h) == 8:
            return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
        raise ValueError(f"Bad color: {hex_str}")

    def box(self, x: int, y: int, w: int, h: int, c: str) -> None:
        if w > 0 and h > 0:
            self.d.rectangle((x, y, x + w - 1, y + h - 1), fill=self.col(c))

    def oval(self, x: int, y: int, rx: int, ry: int, c: str) -> None:
        if rx > 0 and ry > 0:
            self.d.ellipse((x - rx, y - ry, x + rx, y + ry), fill=self.col(c))

    def poly(self, c: str, *pts) -> None:
        self.d.polygon(pts, fill=self.col(c))

    def line(self, c: str, *pts, width: int = 1) -> None:
        self.d.line(pts, fill=self.col(c), width=width)

    def paste_rgba(self, sprite: Image.Image, pos: tuple[int, int]) -> None:
        self.im.paste(sprite, pos, sprite)

    def banded_gradient(self, y0: int, y1: int, stops: list[tuple[float, tuple[int, int, int]]], step: int = 5) -> None:
        span = max(1, y1 - y0 - 1)
        for y in range(y0, y1):
            t = ((y - y0) // step) * step / span
            t = max(0.0, min(1.0, t))
            rgb = stops[-1][1]
            for i in range(len(stops) - 1):
                p0, c0 = stops[i]
                p1, c1 = stops[i + 1]
                if p0 <= t <= p1:
                    f = (t - p0) / max(1e-6, p1 - p0)
                    rgb = tuple(round(a + (b - a) * f) for a, b in zip(c0, c1))
                    break
            self.box(0, y, self.w, 1, "%02x%02x%02x" % rgb)

    def cloud_cluster(self, x: int, y: int, puffs: int, top_c: str, mid_c: str, bot_c: str, scale: float = 1.0) -> None:
        pts = []
        cx = x
        for _ in range(puffs):
            r = max(4, round(self.rand(7, 15) * scale))
            pts.append((cx, y - r // 2 + self.rand(-2, 2), round((r + 5) * scale), max(3, round(r * 0.55))))
            cx += max(6, round(self.rand(9, 14) * scale))
        for px, py, rx, ry in pts:
            self.oval(px, py + 2, rx, ry, bot_c)
        for px, py, rx, ry in pts:
            self.oval(px, py, rx, ry, mid_c)
        for px, py, rx, ry in pts:
            self.oval(px - 1, py - 2, max(2, rx - 3), max(2, ry - 2), top_c)

    def flower(self, x: int, y: int, petal: str, core: str = "ffb634") -> None:
        for u, v in ((0, -1), (1, 0), (-1, 0), (0, 1)):
            self.box(x + u, y + v, 1, 1, petal)
        self.box(x, y, 1, 1, core)

    def blades(self, x: int, y: int, s: int, a: str, b: str, c: str) -> None:
        for i in range(-2, 3):
            h = self.rand(max(3, s // 2), max(4, s))
            u = x + i * 2
            self.poly(a, u - 2, y, u + i, y - h, u + 2, y)
            self.line(b, u, y - 2, u + i, y - h)
            self.box(u + i, y - h, 1, 2, c)

    def foam_cluster(self, cx: int, cy: int, rx: int, ry: int, col_hi: str = "eef8ff", col_mid: str = "9ac4e6") -> None:
        for _ in range(max(7, rx // 2)):
            ox = self.rand(-rx, rx)
            oy = self.rand(-ry, ry)
            if (ox / max(1, rx)) ** 2 + (oy / max(1, ry)) ** 2 <= 1.1:
                w = self.rand(3, max(4, rx // 3))
                h = self.rand(2, max(2, ry // 2))
                self.oval(cx + ox, cy + oy, w, h, col_mid + "b0")
        for _ in range(max(6, rx // 3)):
            ox = self.rand(-rx * 3 // 4, rx * 3 // 4)
            oy = self.rand(-ry * 2 // 3, ry * 2 // 3)
            w = self.rand(2, max(3, rx // 4))
            h = self.rand(1, max(2, ry // 3))
            self.oval(cx + ox, cy + oy - 1, w, h, col_hi)

    def timber(self, x: int, y: int, w: int, h: int) -> None:
        self.box(x, y, w, h, INK)
        if w > 2 and h > 2:
            self.box(x + 1, y + 1, w - 2, h - 2, WOOD)
            self.box(x + 1, y + 1, w - 2, 1, HONEY)
            self.box(x + 1, y + 1, 1, h - 2, HONEY)
            if w > 12:
                for _ in range(w // 9):
                    self.box(self.rand(x + 2, x + w - 6), self.rand(y + 2, max(y + 2, y + h - 2)), 4, 1, self.pick([WOOD_DARK, "b96532"]))
                for u in (x + 2, x + w - 3):
                    self.box(u, y + 2, 1, 1, CREAM)

    def rock(self, x: int, y: int, r: int) -> None:
        self.oval(x + 1, y + round(r * 0.72), r, max(2, r // 3), "1b283366")
        def facet(c: str, *pts) -> None:
            self.poly(c, *[round((x if i % 2 == 0 else y) + t * r / 13.0) for i, t in enumerate(pts)])
        facet("433849", -13, 5, -10, -5, -3, -10, 6, -9, 12, -3, 13, 7, 6, 11, -7, 11)
        facet("73647a", -12, 4, -9, -5, -3, -9, 5, -8, 11, -3, 11, 6, 5, 9, -6, 9)
        facet("a39496", -12, 4, -9, -5, 3, -5, 4, 3, -2, 8, -7, 8)
        facet("cec0af", -9, -5, -3, -9, 5, -8, 8, -4, 2, -2, -6, -2)
        facet("f3ddbb", -9, -5, -3, -9, 2, -8, -5, -6, -7, -4)
        facet("52485d", 4, 4, 11, 0, 10, 6, 5, 9, -4, 9)

    def crown(self, x: int, y: int, r: int, pal: list[str], k: int = 3) -> None:
        for i in range(14):
            t = i * math.tau / 14
            u = x + round(r * 0.76 * math.cos(t))
            v = y + round(r * 0.56 * math.sin(t))
            w = self.rand(max(3, r // 4), max(4, r // 2))
            self.oval(u, v, w, w, pal[0])
            self.oval(u, v - 1, max(2, w - 1), max(2, w - 1), pal[1])
        self.oval(x, y, r, max(3, r * 2 // 3), pal[1])
        for _ in range(max(16, r * 2)):
            u = self.rand(-r, r)
            v = self.rand(-r * 3 // 4, r * 2 // 3)
            if u * u + v * v * 1.4 > r * r:
                continue
            z = max(1, min(4, k - round((u * 0.42 + v) * 2 / max(1, r))))
            a, b = x + u, y + v
            self.oval(a, b, 3, 2, pal[z])
            self.oval(a - 1, b - 1, 2, 2, pal[z + 1])
            self.box(a - 2, b - 2, 3, 1, pal[z + 2])

    def tree(self, x: int, y: int, scale: float = 1.0, pal: list[str] | None = None) -> None:
        pal = pal or GREEN_PAL
        s = scale
        self.oval(x + round(2 * s), y + round(4 * s), round(22 * s), max(3, round(6 * s)), "18332c60")
        tw = max(4, round(6 * s))
        th = round(34 * s)
        self.poly(
            INK,
            x - tw, y - th, x + tw, y - th,
            x + tw, y - round(4 * s), x + round(10 * s), y + round(4 * s),
            x + round(3 * s), y + round(2 * s), x - round(3 * s), y + round(4 * s),
            x - round(10 * s), y + round(3 * s), x - tw, y - round(4 * s),
        )
        self.poly(
            WOOD,
            x - tw + 2, y - th + 3, x + tw - 2, y - th + 3,
            x + tw - 2, y - round(2 * s), x + round(7 * s), y + round(2 * s),
            x, y + round(1 * s), x - round(7 * s), y + round(2 * s),
            x - tw + 2, y - round(2 * s),
        )
        self.line(HONEY, x - round(3 * s), y + round(1 * s), x - round(1 * s), y - round(14 * s), x - round(2 * s), y - round(26 * s))
        self.line(WOOD_DARK, x + round(2 * s), y + round(1 * s), x + round(2 * s), y - round(18 * s))
        for ox, oy, r, k in [
            (0, -35, 18, 2), (16, -36, 12, 2), (-16, -36, 13, 3),
            (-2, -48, 16, 3), (13, -51, 12, 3), (-12, -52, 12, 3), (0, -62, 13, 4),
        ]:
            self.crown(x + round(ox * s), y + round(oy * s), max(5, round(r * s)), pal, k)

    def traveler_back(
        self,
        cx: int,
        foot_y: int,
        scale: float = 1.0,
        wind: float = 1.0,
        step_pose: bool = False,
        lean_left: bool = False,
    ) -> None:
        """Consistent back-view traveler in warm tan coat, short brown hair, and canvas backpack."""
        def sx(dx: float) -> int:
            return cx + round(dx * scale)

        def sy(dy: float) -> int:
            return foot_y + round(dy * scale)

        def sw(v: float) -> int:
            return max(1, round(v * scale))

        # Ground shadow (true dark translucent shadow)
        self.oval(cx, foot_y + sw(1), sw(12), sw(3), "1b17246e")

        if step_pose:
            self.poly(DARK_INK, sx(-8), sy(-24), sx(-1), sy(-24), sx(-2), sy(0), sx(-9), sy(0))
            self.poly("343b4c", sx(-7), sy(-23), sx(-2), sy(-23), sx(-3), sy(-6), sx(-8), sy(-6))
            self.poly("5b3428", sx(-8), sy(-7), sx(-2), sy(-7), sx(-1), sy(-1), sx(-9), sy(-1))
            self.poly("875038", sx(-7), sy(-6), sx(-4), sy(-6), sx(-4), sy(-2), sx(-8), sy(-2))

            self.poly(DARK_INK, sx(1), sy(-24), sx(9), sy(-24), sx(13), sy(-14), sx(12), sy(-4), sx(5), sy(-4), sx(5), sy(-13))
            self.poly("3c4559", sx(2), sy(-23), sx(8), sy(-23), sx(11), sy(-14), sx(10), sy(-9), sx(6), sy(-9), sx(6), sy(-14))
            self.poly("5b3428", sx(6), sy(-10), sx(12), sy(-10), sx(14), sy(-5), sx(6), sy(-5))
            self.poly("875038", sx(7), sy(-9), sx(10), sy(-9), sx(11), sy(-6), sx(7), sy(-6))
        else:
            l_off = -1 if lean_left else 0
            self.poly(DARK_INK, sx(-7 + l_off), sy(-25), sx(-1), sy(-25), sx(-2), sy(0), sx(-8), sy(0))
            self.poly("343b4c", sx(-6 + l_off), sy(-24), sx(-2), sy(-24), sx(-3), sy(-6), sx(-7), sy(-6))
            self.poly("5b3428", sx(-7), sy(-7), sx(-2), sy(-7), sx(-1), sy(-1), sx(-8), sy(-1))

            self.poly(DARK_INK, sx(1), sy(-25), sx(7), sy(-25), sx(8), sy(0), sx(2), sy(0))
            self.poly("3c4559", sx(2), sy(-24), sx(6), sy(-24), sx(7), sy(-6), sx(3), sy(-6))
            self.poly("5b3428", sx(2), sy(-7), sx(7), sy(-7), sx(8), sy(-1), sx(2), sy(-1))

        # Coat body + wind-blown hem
        fl = round(wind * 5 * scale)
        coat_pts = [
            sx(-10), sy(-56),
            sx(10), sy(-56),
            sx(12 + fl * 0.35), sy(-38),
            sx(13 + fl), sy(-21),
            sx(4 + fl * 0.4), sy(-19),
            sx(-10), sy(-20),
            sx(-11), sy(-38),
        ]
        self.poly(DARK_INK, *coat_pts)
        inner_coat = [
            sx(-9), sy(-55),
            sx(9), sy(-55),
            sx(11 + fl * 0.35), sy(-38),
            sx(11 + fl), sy(-22),
            sx(4 + fl * 0.4), sy(-21),
            sx(-9), sy(-21),
            sx(-10), sy(-38),
        ]
        self.poly("b68354", *inner_coat)
        self.poly("8d5d3c", sx(1), sy(-54), sx(9), sy(-54), sx(11 + fl), sy(-22), sx(4 + fl * 0.4), sy(-21), sx(2), sy(-36))
        self.poly("d8aa78", sx(-9), sy(-54), sx(-3), sy(-54), sx(-4), sy(-23), sx(-9), sy(-23))
        self.box(sx(-7), sy(-58), sw(14), sw(4), DARK_INK)
        self.box(sx(-6), sy(-57), sw(12), sw(2), "d8aa78")

        if lean_left:
            self.poly(DARK_INK, sx(-14), sy(-53), sx(-8), sy(-55), sx(-7), sy(-41), sx(-13), sy(-42))
            self.poly("c89767", sx(-13), sy(-52), sx(-9), sy(-54), sx(-8), sy(-42), sx(-12), sy(-43))
        else:
            self.poly(DARK_INK, sx(-13), sy(-53), sx(-9), sy(-55), sx(-9), sy(-36), sx(-13), sy(-37))
            self.poly("c89767", sx(-12), sy(-52), sx(-10), sy(-54), sx(-10), sy(-37), sx(-12), sy(-38))
        self.poly(DARK_INK, sx(8), sy(-55), sx(13), sy(-52), sx(14), sy(-36), sx(9), sy(-36))
        self.poly("9e6d45", sx(9), sy(-54), sx(12), sy(-51), sx(13), sy(-37), sx(10), sy(-37))

        # Canvas Backpack
        self.box(sx(-7), sy(-53), sw(15), sw(19), DARK_INK)
        self.box(sx(-6), sy(-52), sw(13), sw(17), "8e6340")
        self.box(sx(-6), sy(-52), sw(13), sw(6), "b28359")
        self.box(sx(-5), sy(-51), sw(11), sw(2), "cfa173")
        self.box(sx(-6), sy(-46), sw(13), sw(2), "623f2b")
        self.box(sx(-4), sy(-47), sw(2), sw(4), "ffe4a0")
        self.box(sx(3), sy(-47), sw(2), sw(4), "ffe4a0")
        self.box(sx(-4), sy(-41), sw(9), sw(5), "734e33")
        self.box(sx(-3), sy(-40), sw(7), sw(1), "a6784f")

        # Head & short messy brown hair
        hx, hy = sx(0), sy(-65)
        self.oval(hx, hy, sw(8), sw(8), DARK_INK)
        self.box(sx(-3), sy(-59), sw(6), sw(3), "e2a97e")
        if lean_left:
            self.box(sx(-7), sy(-65), sw(2), sw(3), "e2a97e")
        self.oval(hx, hy - sw(1), sw(7), sw(7), "63342a")
        self.oval(hx - sw(1), hy - sw(2), sw(6), sw(5), "8b4b33")
        self.oval(hx - sw(2), hy - sw(4), sw(4), sw(3), "b96d46")
        for tx, ty in ((-6, -63), (-3, -71), (1, -72), (5, -69), (6, -64)):
            self.box(sx(tx), sy(ty), sw(2), sw(2), "63342a")
        self.box(sx(-2), sy(-70), sw(3), sw(1), "d98b58")


def draw_card_1() -> Image.Image:
    """Card 1: 告别霓虹 (Farewell to Neon)."""
    c = PixelCanvas(seed=101)
    horizon = 134

    c.banded_gradient(0, horizon, [
        (0.0, (24, 30, 52)),
        (0.45, (48, 58, 88)),
        (0.82, (92, 86, 108)),
        (1.0, (148, 121, 118)),
    ], step=5)

    for _ in range(28):
        c.box(c.rand(6, W - 6), c.rand(4, 60), 1, 1, c.pick(["c2d4f0", "9db3d9", "ffe9c7"]))

    for x, y, puffs, sc in [(42, 44, 6, 1.0), (165, 36, 5, 0.85), (305, 42, 7, 1.15), (390, 68, 5, 0.9)]:
        c.cloud_cluster(x, y, puffs, "6d7190", "515674", "3b415d", sc)
    for x, y, puffs in [(85, 86, 5), (342, 92, 6)]:
        c.cloud_cluster(x, y, puffs, "99828d", "6e657d", "4a4b68", 0.75)

    # Distant hazy towers
    bx = 0
    while bx < 296:
        bw = c.rand(7, 15)
        bh = c.rand(12, 40) if bx < 220 else c.rand(6, 18)
        c.box(bx, horizon - bh, bw, bh, "2a3550")
        if bh > 26:
            c.box(bx + bw // 2, horizon - bh - c.rand(4, 9), 1, 8, "394563")
        bx += bw + c.rand(0, 3)

    # Front skyline towers with glowing cyan/amber windows
    fx = 4
    win_cols = []
    while fx < 276:
        bw = c.rand(8, 17)
        dist_fade = max(0.25, 1.0 - fx / 300.0)
        bh = round(c.rand(14, 54) * dist_fade) + 6
        top = horizon - bh
        c.box(fx, top, bw, bh, "182034")
        c.box(fx, top, 1, bh, "2c3957")
        if bh > 32 and c.rand(0, 1):
            c.box(fx + bw // 2, top - 8, 1, 8, "4c5c7d")
            c.box(fx + bw // 2, top - 8, 1, 1, "ff7a7a")
        for wy in range(top + 3, horizon - 3, 4):
            for wx in range(fx + 2, fx + bw - 2, 3):
                if c.rand(0, 10) < 5:
                    wc = c.pick(["ffd478", "ffad5c", "8ae3f5", "c7f2ff", "ffe8a6"])
                    c.box(wx, wy, 2, 2, wc)
                    if wy > horizon - 14:
                        win_cols.append((wx, wc))
        fx += bw + c.rand(1, 4)

    # Harbor sea
    c.banded_gradient(horizon, H, [
        (0.0, (46, 62, 86)),
        (0.25, (32, 48, 74)),
        (0.65, (23, 37, 60)),
        (1.0, (16, 28, 47)),
    ], step=4)

    # Subtle ocean wave streaks
    for _ in range(180):
        rx = c.rand(0, W - 14)
        ry = c.rand(horizon + 2, H - 4)
        c.box(rx, ry, c.rand(5, 18), 1, c.pick(["2c4469", "3c577d", "192a45"]))

    # Softly fading city window reflections on the water
    for wx, wc in win_cols:
        max_depth = c.rand(14, 34)
        for step_y in range(3, max_depth, 3):
            fade = max(0x18, round(0x88 * (1.0 - step_y / float(max_depth + 4))))
            if c.rand(0, 2):
                c.box(wx + c.rand(-2, 2), horizon + step_y, c.rand(1, 3), 1, f"{wc}{fade:02x}")

    # Natural feathered ship wake (ragged churning wave ribbons, no hard straight edges!)
    for y in range(horizon + 4, H):
        f = (y - horizon) / float(H - horizon)
        cx_wake = round(140 + f * 66 + math.sin(y * 0.14) * 3)
        half_w = round(3 + (f ** 1.15) * 78)
        # Soft translucent turquoise base
        c.box(cx_wake - half_w, y, half_w * 2, 1, "4d809938")
        c.box(cx_wake - half_w * 2 // 3, y, half_w * 4 // 3, 1, "73adc242")
        # Ragged outer foam wisps
        for side in (-1, 1):
            ex = cx_wake + side * (half_w + c.rand(-6, 5))
            c.box(ex - 2, y, c.rand(3, max(4, round(9 * f))), 1, "ccebf0a8")
        # Swirling inner foam ribs
        for _ in range(max(2, round(f * 10))):
            ux = cx_wake + c.rand(-half_w, half_w)
            lw = c.rand(3, max(4, round(12 * f)))
            c.box(ux, y, lw, 1, c.pick(["88bac9aa", "c2e4ebbb", "e8f7facc"]))

    # Wooden stern deck
    c.poly(DARK_INK, 208, 270, 290, 222, 480, 222, 480, 270)
    c.poly("8c553b", 212, 270, 292, 224, 480, 224, 480, 270)
    c.poly("a66b49", 224, 270, 296, 226, 468, 226, 480, 270)
    for i in range(11):
        x_top = 294 + i * 20
        x_bot = 216 + i * 32
        c.line("5c3329", x_top, 225, x_bot, 270)
        c.line("bf835c", x_top + 1, 225, x_bot + 1, 270)
    c.line("333e54", 206, 270, 290, 222, 480, 222, width=4)
    c.line("9db0c7", 208, 270, 291, 223, 480, 223, width=2)

    # White curved ship railing
    rail_top = [(146, 270), (222, 194), (442, 184), (480, 194)]
    rail_mid1 = [(164, 270), (230, 207), (442, 198), (480, 208)]
    rail_mid2 = [(182, 270), (238, 220), (442, 211), (480, 221)]
    for px, py_t, py_b in [(166, 250, 270), (200, 216, 270), (224, 194, 260), (274, 192, 232), (332, 189, 224), (388, 187, 224), (442, 184, 224)]:
        c.box(px - 2, py_t, 5, py_b - py_t, "303c52")
        c.box(px - 1, py_t, 3, py_b - py_t, "c8d7e6")
        c.box(px - 1, py_t, 1, py_b - py_t, "f2f8fc")
    for pts, w_dark, w_light in [(rail_mid2, 3, 1), (rail_mid1, 3, 1), (rail_top, 6, 3)]:
        c.line("2b374d", *[v for p in pts for v in p], width=w_dark + 2)
        c.line("c3d3e3", *[v for p in pts for v in p], width=w_dark)
        c.line("f5faff", *[v for p in [(p[0], p[1] - 1) for p in pts] for v in p], width=w_light)

    c.traveler_back(340, 248, scale=1.55, wind=1.35, lean_left=True)
    return c.im


def draw_card_2() -> Image.Image:
    """Card 2: 紫汐之夜 (Night of the Violet Tide)."""
    c = PixelCanvas(seed=202)
    horizon = 92

    # Deep starry midnight sky
    c.banded_gradient(0, horizon, [
        (0.0, (10, 9, 26)),
        (0.5, (19, 16, 46)),
        (1.0, (34, 25, 68)),
    ], step=5)

    # Soft translucent violet nebula glow (now true alpha blended!)
    for i in range(180):
        t = i / 180.0
        nx = round(92 + t * 265 + c.rand(-36, 36))
        ny = round(86 - t * 76 + c.rand(-18, 18))
        r = c.rand(5, 14)
        c.oval(nx, ny, r, max(3, r // 2), c.pick(["5b2c9122", "8d49d120", "cf8aff1c"]))

    # Crisp pixel stars & shooting stars
    for _ in range(110):
        sx, sy = c.rand(2, W - 3), c.rand(2, horizon - 4)
        sc = c.pick(["ffffff", "d6e4ff", "f0c7ff", "ffe8b8"])
        c.box(sx, sy, 1, 1, sc)
        if c.rand(0, 14) == 0:
            c.box(sx - 1, sy, 3, 1, sc + "88")
            c.box(sx, sy - 1, 1, 3, sc + "88")
    c.line("8c74b888", 132, 24, 174, 8)
    c.line("f0e8ff", 132, 24, 146, 18)
    c.box(131, 23, 2, 2, "ffffff")
    c.line("8c74b888", 386, 36, 412, 22)
    c.box(385, 35, 2, 2, "ffffff")

    # Stormy midnight ocean with layered undulating wave bands (natural, non-tiled!)
    c.banded_gradient(horizon, H, [
        (0.0, (22, 28, 58)),
        (0.45, (17, 24, 52)),
        (1.0, (12, 18, 40)),
    ], step=5)
    for row_i, wy in enumerate(range(horizon + 6, H + 8, 11)):
        pts = [(0, H)]
        phase = row_i * 1.7
        for x in range(0, W + 8, 8):
            y = round(wy + math.sin(x * 0.045 + phase) * 3.5 + math.sin(x * 0.11 - phase) * 1.8)
            pts.append((x, y))
        pts.append((W, H))
        wave_c = "1a264f" if row_i % 2 == 0 else "223261"
        c.poly(wave_c, *[v for p in pts for v in p])
        # Occasional moonlit/violet wave highlights
        for x in range(12, W - 16, 26):
            if c.rand(0, 2) == 0:
                hy = round(wy + math.sin(x * 0.045 + phase) * 3.5)
                c.box(x, hy, c.rand(6, 14), 1, c.pick(["4b6199aa", "7d78b888", "a5b9e066"]))

    # Colossal glowing violet vortex (center-left)
    vx, vy = 224, 166
    # Outer magical aura glow
    c.oval(vx, vy, 146, 52, "6c32b838")
    c.oval(vx, vy, 132, 46, "4a238a88")
    rings = [
        (118, 42, "341a63"),
        (100, 36, "4f2594"),
        (82, 30, "7436c2"),
        (65, 23, "9a50e8"),
        (48, 17, "c27aff"),
        (33, 12, "e3b0ff"),
        (20, 7, "f7dbff"),
        (10, 4, "ffffff"),
    ]
    for rx, ry, col in rings:
        c.oval(vx, vy, rx, ry, col)

    # Swirling spiral arms
    for arm in range(6):
        base_a = arm * math.tau / 6
        pts = []
        for s in range(30):
            f = s / 29.0
            ang = base_a + f * 3.3
            rx = 14 + f * 108
            ry = 5 + f * 38
            pts.append((round(vx + math.cos(ang) * rx), round(vy + math.sin(ang) * ry)))
        col = "edd0ff" if arm % 2 == 0 else "a864f0"
        for i in range(len(pts) - 1):
            c.line(col, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], width=2 if 10 < i < 24 else 1)

    # Billowing purple-lit storm clouds hugging the vortex edge
    for mx, my, puffs in [(96, 152, 6), (118, 172, 5), (274, 134, 4)]:
        c.cloud_cluster(mx, my, puffs, "dfbaff", "9868c9", "523482", 0.92)

    # Swirling starlight sparkles
    for _ in range(80):
        ang = c.rng.uniform(0, math.tau)
        dist = c.rng.uniform(10, 118)
        px = round(vx + math.cos(ang) * dist)
        py = round(vy + math.sin(ang) * dist * 0.36) + c.rand(-6, 6)
        c.box(px, py, 2 if c.rand(0, 4) == 0 else 1, 1, c.pick(["fff6c4", "ffffff", "f2bdff"]))

    # Crisp forked purple lightning bolts with soft glow halo
    def lightning(pts: list[tuple[int, int]], w_core: int = 1) -> None:
        flat = [v for p in pts for v in p]
        c.line("a34ef744", *flat, width=7)
        c.line("d694ff99", *flat, width=3)
        c.line("ffffff", *flat, width=w_core)

    lightning([(174, 62), (186, 86), (178, 102), (195, 122), (189, 136), (212, 156), (222, 165)])
    lightning([(186, 86), (204, 96), (213, 112)], w_core=1)
    lightning([(294, 28), (276, 58), (286, 74), (260, 104), (267, 118), (242, 144), (228, 164)])
    lightning([(260, 104), (246, 114), (240, 128)], w_core=1)

    # Tilting passenger steamship
    ship = Image.new("RGBA", (150, 96), (0, 0, 0, 0))
    sd = ImageDraw.Draw(ship, "RGBA")
    for sx, sy, sr in [(84, 22, 7), (94, 16, 9), (108, 11, 10), (124, 8, 9), (98, 24, 6)]:
        sd.ellipse((sx - sr, sy - sr // 2, sx + sr, sy + sr // 2), fill=(74, 74, 104, 165))
        sd.ellipse((sx - sr + 2, sy - sr // 2 + 1, sx + sr - 2, sy + sr // 2 - 2), fill=(122, 124, 156, 155))
    sd.line((32, 22, 32, 62), fill=(73, 45, 53, 255), width=2)
    sd.line((108, 24, 108, 60), fill=(73, 45, 53, 255), width=2)
    sd.line((14, 58, 32, 25, 58, 52), fill=(124, 135, 166, 255), width=1)
    for fx in (66, 82):
        sd.rectangle((fx, 26, fx + 9, 48), fill=(50, 56, 79, 255), outline=(29, 32, 48, 255))
        sd.rectangle((fx + 1, 31, fx + 8, 36), fill=(201, 70, 70, 255))
        sd.rectangle((fx + 2, 27, fx + 4, 47), fill=(87, 96, 125, 255))
    sd.rectangle((46, 40, 98, 56), fill=(219, 229, 242, 255), outline=(46, 52, 71, 255))
    sd.rectangle((36, 52, 116, 65), fill=(197, 212, 230, 255), outline=(46, 52, 71, 255))
    for wx in range(42, 112, 7):
        sd.rectangle((wx, 56, wx + 3, 60), fill=(255, 212, 107, 255))
    for wx in range(52, 94, 8):
        sd.rectangle((wx, 44, wx + 4, 48), fill=(255, 230, 148, 255))
    sd.polygon([(14, 58), (126, 58), (118, 76), (26, 76)], fill=(43, 51, 74, 255), outline=(24, 28, 43, 255))
    sd.polygon([(20, 70), (121, 70), (118, 76), (26, 76)], fill=(168, 59, 70, 255))
    sd.line((16, 60, 124, 60), fill=(242, 247, 255, 255), width=2)
    for px in range(34, 112, 12):
        sd.rectangle((px, 64, px + 2, 66), fill=(255, 220, 122, 255))
    ship_rot = ship.rotate(14, resample=Image.Resampling.NEAREST, expand=True)
    c.paste_rgba(ship_rot, (254, 88))

    # Organic ragged sea spray & foam under the tilting ship
    c.foam_cluster(286, 182, 24, 7, "eaf4ff", "8fa6db")
    c.foam_cluster(334, 174, 28, 8, "f2f8ff", "8ca4db")
    c.foam_cluster(378, 164, 18, 6, "eaf4ff", "7f97cf")

    # Floating wooden crates & planks
    for cx_b, cy_b in [(360, 212), (408, 194), (92, 190)]:
        c.timber(cx_b, cy_b, 14, 12)
        c.foam_cluster(cx_b + 7, cy_b + 12, 9, 3, "dceaff", "7b94cc")
    c.poly(INK, 304, 212, 342, 220, 338, 228, 300, 220)
    c.poly(WOOD, 305, 213, 340, 221, 337, 226, 302, 219)
    c.line(HONEY, 306, 214, 339, 221)

    # Foreground dark ocean swells framing left & right bottom
    c.poly("1a2a54", 0, 210, 48, 198, 96, 212, 162, 234, 214, 270, 0, 270)
    c.line("7f9ed4", 0, 208, 48, 197, 96, 211, 152, 230, width=3)
    c.line("eef6ff", 14, 204, 48, 196, 86, 206, width=2)
    c.poly("1a2a54", 342, 270, 392, 226, 444, 204, 480, 208, 480, 270)
    c.line("7f9ed4", 358, 256, 396, 224, 444, 204, 480, 208, width=3)
    c.line("eef6ff", 398, 223, 444, 203, 474, 207, width=1)

    # Traveler clinging to floating wooden timber
    c.poly(DARK_INK, 84, 208, 112, 194, 192, 222, 168, 240)
    c.poly(WOOD, 88, 208, 113, 196, 188, 222, 167, 237)
    c.line(HONEY, 92, 206, 114, 197, 186, 222, width=2)
    c.line(WOOD_DARK, 102, 203, 178, 229, width=2)
    c.line(WOOD_DARK, 94, 208, 170, 234, width=1)

    c.poly(DARK_INK, 96, 232, 118, 218, 130, 226, 108, 244)
    c.poly("343b4c", 99, 232, 117, 220, 126, 226, 109, 241)
    c.box(94, 234, 8, 6, "5b3428")
    c.box(106, 240, 8, 6, "5b3428")
    c.poly(DARK_INK, 108, 214, 128, 198, 148, 206, 134, 228)
    c.poly("b68354", 110, 214, 128, 200, 146, 207, 133, 225)
    c.poly("8d5d3c", 122, 212, 144, 207, 133, 225, 116, 221)
    c.line(DARK_INK, 136, 204, 152, 214, width=5)
    c.line("c89767", 136, 204, 151, 213, width=3)
    c.box(150, 212, 4, 3, "e2a97e")
    c.poly(DARK_INK, 112, 206, 126, 198, 138, 208, 124, 218)
    c.poly("8e6340", 114, 206, 126, 200, 136, 208, 124, 216)
    c.poly("b28359", 116, 205, 126, 200, 133, 205, 123, 210)
    c.box(122, 207, 2, 2, "ffe4a0")
    c.box(128, 209, 2, 2, "ffe4a0")
    c.oval(134, 196, 7, 7, DARK_INK)
    c.oval(134, 195, 6, 6, "63342a")
    c.oval(133, 194, 4, 4, "8b4b33")
    c.box(131, 191, 3, 2, "b96d46")
    c.foam_cluster(90, 218, 10, 3, "e6f2ff", "7f99cf")
    c.foam_cluster(164, 238, 14, 4, "e6f2ff", "7f99cf")

    return c.im


def draw_card_3() -> Image.Image:
    """Card 3: 翠汐初醒 (Awakening on Emerald Tide Isle) — exact meadow.py palette & stall."""
    c = PixelCanvas(seed=303)
    horizon = 114

    c.banded_gradient(0, horizon, [
        (0.0, (92, 174, 206)),
        (0.42, (176, 216, 204)),
        (0.75, (250, 224, 162)),
        (1.0, (255, 245, 200)),
    ], step=5)

    # Warm sunrise sun + gentle translucent golden sunbeams
    c.oval(88, 42, 26, 26, "fff6c444")
    c.oval(88, 42, 16, 16, "fffbe0")
    for x0, x1, w_beam in [(36, 170, 26), (88, 250, 34), (132, 312, 20)]:
        c.poly("fff8cf2a", x0, 0, x0 + w_beam, 0, x1 + w_beam + 24, 134, x1, 134)

    for x, y, puffs, sc in [(16, 36, 6, 1.05), (144, 48, 5, 0.8), (242, 34, 6, 1.15), (344, 52, 5, 0.9)]:
        c.cloud_cluster(x, y, puffs, "fffaf0", "ffefd4", "e8c99b", sc)

    # Distant misty island hills dipping into a bay
    for j, col, base_y, amp in [
        (0, "9bc4bd", 104, 12),
        (1, "6ea692", 114, 14),
        (2, "549460", 124, 10),
    ]:
        pts = [(0, H)]
        for x in range(0, W + 4, 4):
            bay = 20 * math.exp(-((x - 196) / 62.0) ** 2)
            y = round(base_y + bay + math.sin(x * 0.025 + j * 2.4) * amp + math.sin(x * 0.07) * 3)
            pts.append((x, y))
        pts.append((W, H))
        c.poly(col, *[v for p in pts for v in p])

    # Sparkling turquoise cove & river filling midground cleanly
    c.banded_gradient(110, 240, [
        (0.0, (194, 232, 226)),
        (0.28, (112, 198, 212)),
        (0.62, (58, 160, 194)),
        (1.0, (42, 128, 166)),
    ], step=5)
    # Soft translucent morning mist over the distant cove
    c.box(116, 114, 152, 16, "fff6df44")
    c.box(132, 118, 118, 10, "fff9e850")

    # Left green headland & rocky bluff
    c.poly("4f8c49", 0, 100, 72, 110, 140, 126, 152, 146, 0, 158)
    c.poly("78b13d", 0, 108, 66, 116, 126, 128, 110, 140, 0, 144)
    c.poly("8c634a", 72, 126, 144, 130, 152, 146, 86, 150)
    c.poly("b38866", 76, 126, 138, 129, 136, 136, 84, 138)

    # Right sunny meadow clearing (cleanly above the river so river flows uninterrupted below it!)
    c.poly("5da43c", 206, 162, 272, 136, 480, 126, 480, 182, 355, 180, 248, 176)
    c.poly("89c538", 214, 162, 276, 140, 415, 134, 410, 174, 248, 172)
    c.poly("b7db4c", 232, 156, 300, 144, 376, 144, 362, 164, 244, 166)
    # Earthy riverbank edge plunging neatly into the blue river
    c.poly("804c34", 206, 162, 248, 174, 362, 176, 362, 188, 246, 186, 204, 174)
    c.poly("a86b44", 208, 162, 248, 172, 360, 174, 360, 179, 246, 177, 208, 167)
    # Soft water shadow under the riverbank
    c.poly("266c8a66", 204, 174, 246, 186, 362, 188, 362, 195, 242, 193, 200, 180)

    # Background trees behind the stall
    c.tree(266, 142, scale=0.65)
    c.tree(384, 138, scale=0.72)
    c.tree(444, 128, scale=0.95)
    c.tree(28, 164, scale=0.82)

    # Iconic Unmanned Market Stall (meadow.py prop/shop_stall + golden wind chimes!)
    sx, sy = 278, 90
    c.oval(sx + 38, sy + 64, 40, 8, "1b3b2458")
    c.timber(sx + 10, sy + 20, 6, 44)
    c.timber(sx + 60, sy + 20, 6, 44)
    c.box(sx + 16, sy + 24, 44, 22, "4a2a24")
    c.timber(sx + 16, sy + 32, 44, 4)
    c.timber(sx + 16, sy + 42, 44, 4)
    for i in range(4):
        c.timber(sx + 6, sy + 44 + i * 5, 64, 6)
    c.timber(sx + 4, sy + 42, 68, 5)
    c.timber(sx - 2, sy + 50, 12, 12)
    for px, py, col in [(sx + 2, sy + 50, "ef4646"), (sx + 6, sy + 50, "ff8040"), (sx + 22, sy + 40, "8abd39"), (sx + 48, sy + 40, "ffbf29")]:
        c.oval(px, py, 3, 3, INK)
        c.oval(px, py, 2, 2, col)
    for i in range(8):
        ax = sx + 2 + i * 9
        a_col, b_col, hi = ("af3742", "eb5041", "ff9060") if i % 2 == 0 else ("d69558", "ffdb90", "fff5cd")
        c.poly(INK, sx + 9 + i * 7, sy + 4, sx + 16 + i * 7, sy + 4, ax + 9, sy + 18, ax + 9, sy + 24, ax + 6, sy + 27, ax + 2, sy + 27, ax, sy + 24, ax, sy + 18)
        c.poly(b_col, sx + 10 + i * 7, sy + 5, sx + 15 + i * 7, sy + 5, ax + 8, sy + 18, ax + 1, sy + 18)
        c.box(ax + 1, sy + 18, 7, 6, a_col)
        c.box(ax + 2, sy + 23, 5, 2, a_col)
        c.box(ax + 1, sy + 17, 7, 2, hi)
    c.timber(sx + 8, sy + 1, 58, 5)

    # Two glinting golden hanging wind chimes
    for cx_ch, cy_ch in [(sx + 10, sy + 26), (sx + 23, sy + 26)]:
        c.line(DARK_INK, cx_ch, cy_ch, cx_ch, cy_ch + 12)
        c.box(cx_ch - 3, cy_ch + 3, 7, 6, DARK_INK)
        c.box(cx_ch - 2, cy_ch + 4, 5, 4, "d69232")
        c.box(cx_ch - 1, cy_ch + 4, 3, 3, "ffdf66")
        c.box(cx_ch - 1, cy_ch + 4, 1, 2, "fff9d4")
        c.box(cx_ch, cy_ch + 10, 2, 5, "ffdf66")
        c.box(cx_ch + 1, cy_ch + 13, 1, 2, "fff9d4")

    # Stepped rocky waterfall on the right with organic foamy splash pools
    for rx, ry, rr in [(394, 146, 13), (456, 152, 15), (374, 184, 16), (438, 198, 18), (344, 210, 14), (458, 224, 16)]:
        c.rock(rx, ry, rr)
    c.poly("5cc4db", 404, 132, 444, 132, 450, 182, 396, 182)
    for wx in range(406, 444, 5):
        c.box(wx, 134, 2, 46, c.pick(["a9eef2", "e8ffff", "74d6e6"]))
    c.foam_cluster(422, 182, 26, 7, "f5ffff", "9be8f2")
    c.poly("5cc4db", 364, 186, 428, 186, 434, 228, 352, 228)
    for wx in range(366, 426, 6):
        c.box(wx, 188, 3, 36, c.pick(["a9eef2", "e8ffff", "74d6e6"]))
    c.foam_cluster(390, 228, 34, 9, "f5ffff", "98e5f0")

    # Sparkling river ripples across midground
    for _ in range(60):
        rx = c.rand(70, 350)
        ry = c.rand(176, 226)
        c.box(rx, ry, c.rand(5, 16), 1, c.pick(["88dde6", "d9ffff", "328eb3"]))

    # Foreground left sandy beach & gentle surf
    c.poly("e8be78", 0, 178, 76, 184, 144, 212, 190, 232, 0, 248)
    c.poly("f7db9e", 0, 186, 68, 192, 132, 218, 158, 230, 0, 236)
    c.line("e6ffff", 64, 182, 118, 198, 162, 216, 194, 226, width=2)

    # Foreground lush emerald meadow bank + wildflowers
    c.poly("448a3d", 0, 222, 108, 226, 224, 220, 356, 234, 480, 250, 480, 270, 0, 270)
    c.poly("78b13d", 0, 228, 112, 232, 228, 226, 350, 240, 480, 258, 480, 270, 0, 270)
    c.poly("9fcc4a", 24, 236, 132, 240, 238, 234, 336, 246, 320, 260, 20, 262)

    c.rock(176, 238, 12)
    c.rock(346, 248, 16)

    for gx in range(4, W, 8):
        gy = 269 if gx > 350 else c.rand(256, 269)
        c.blades(gx, gy, c.rand(10, 20), "226143", "448a3d", "b7db4c")
    for _ in range(44):
        c.flower(c.rand(10, W - 12), c.rand(234, 264), c.pick(["fff6cf", "ffdf58", "ff8d8a", "ffffff", "9edcff"]))

    c.traveler_back(156, 244, scale=1.42, wind=0.25, step_pose=True)
    return c.im


def draw_card_4() -> Image.Image:
    """Card 4: 海平线之外 (Beyond the Horizon) — broken pier & 4 distant fantasy islands."""
    c = PixelCanvas(seed=404)
    horizon = 112

    c.banded_gradient(0, horizon, [
        (0.0, (74, 158, 212)),
        (0.45, (132, 202, 230)),
        (0.8, (210, 237, 232)),
        (1.0, (255, 240, 198)),
    ], step=5)

    for x, y, puffs, sc in [(16, 46, 6, 1.1), (138, 34, 5, 0.85), (272, 44, 5, 0.9), (382, 54, 6, 1.2)]:
        c.cloud_cluster(x, y, puffs, "fffbf0", "fff0d4", "c8d8eb", sc)

    c.banded_gradient(horizon, H, [
        (0.0, (118, 196, 214)),
        (0.28, (64, 164, 196)),
        (0.65, (42, 134, 174)),
        (1.0, (32, 108, 150)),
    ], step=5)

    # Island 1 (Far Left): 亡灵之园 — lavender isle + ancient dark lighthouse spire
    c.poly("936aa8", 28, 114, 52, 102, 74, 98, 94, 104, 108, 114)
    c.poly("c99ee0", 48, 104, 72, 99, 86, 105, 60, 108)
    lx = 68
    c.poly("2e2238", lx - 5, 102, lx - 3, 76, lx + 3, 76, lx + 5, 102)
    c.poly("4f3b61", lx - 4, 101, lx - 2, 77, lx + 1, 77, lx + 2, 101)
    c.box(lx - 5, 74, 11, 3, "2e2238")
    c.box(lx - 3, 69, 7, 5, "3f2f4f")
    c.box(lx - 1, 70, 3, 3, "e2c2ff")
    c.poly("2e2238", lx - 4, 69, lx, 63, lx + 4, 69)
    c.poly("8c64a3", 36, 114, 42, 108, 49, 114)
    c.poly("8c64a3", 96, 114, 102, 109, 108, 114)

    # Island 2 (Center-Left): 霜冠雪岭 — gleaming snow-capped alpine peak with layered ridges
    c.poly("6c92ad", 122, 113, 154, 94, 168, 96, 192, 66, 214, 88, 228, 86, 254, 113)
    c.poly("94bad4", 156, 94, 192, 66, 212, 88, 194, 104, 162, 106)
    c.poly("eef8ff", 174, 83, 192, 66, 210, 84, 202, 90, 196, 84, 189, 93, 182, 84)
    c.poly("cfe6f5", 174, 83, 192, 66, 188, 86, 180, 84)
    c.poly("d9effa", 218, 92, 228, 86, 236, 94, 226, 94)

    # Island 3 (Center-Right): 沉船泽国 — organic jagged mossy sea stacks & lush canopy spires!
    c.poly("3f7a62", 256, 114, 268, 96, 280, 88, 290, 72, 304, 86, 318, 80, 336, 102, 344, 114)
    c.poly("5b9c75", 268, 102, 282, 90, 290, 74, 298, 92, 282, 106)
    c.poly("5b9c75", 304, 94, 318, 82, 326, 98, 310, 104)
    c.crown(290, 75, 9, GREEN_PAL, 3)
    c.crown(276, 89, 7, GREEN_PAL, 2)
    c.crown(315, 83, 8, GREEN_PAL, 3)
    c.crown(329, 98, 6, GREEN_PAL, 2)

    # Island 4 (Far Right): 炽沙遗屿 — sunlit golden desert dunes & sandstone mesa
    c.poly("cf8e48", 362, 114, 404, 99, 444, 94, 480, 88, 480, 115)
    c.poly("ebb55e", 374, 114, 412, 101, 448, 98, 480, 102, 480, 115)
    c.poly("ffe094", 394, 110, 424, 100, 456, 104, 434, 110)
    c.poly("d99b52", 442, 96, 450, 84, 480, 84, 480, 96)
    c.box(450, 84, 30, 3, "f5c97a")

    # Dreamy translucent pearlescent sea mist hugging the horizon (true alpha!)
    for my, a in [(105, 0x22), (108, 0x38), (111, 0x52), (114, 0x3a), (117, 0x1e)]:
        c.box(0, my, W, 3, f"e8f5f8{a:02x}")

    # Sparkling ocean sun glints
    for _ in range(150):
        gx = c.rand(20, W - 10)
        gy = c.rand(horizon + 6, 212)
        gw = c.rand(3, 12)
        bright = gx > 250 and c.rand(0, 2) == 0
        c.box(gx, gy, gw, 1, "f2fffc" if bright else c.pick(["7cd3e0", "a8e8ed", "3588b0"]))

    for bx, by in [(330, 56), (350, 46), (362, 62), (144, 62)]:
        c.line("fffdf5", bx - 4, by - 2, bx, by, bx + 4, by - 2)

    # Sandy crescent cove & shallow aqua lagoon
    c.poly("5dd1c8", 48, 168, 178, 174, 242, 224, 186, 260, 46, 232)
    c.poly("9cf0e4", 72, 176, 152, 184, 192, 224, 140, 240, 68, 212)
    c.poly("d9aa6a", 0, 166, 98, 166, 134, 184, 118, 206, 168, 224, 230, 248, 0, 270)
    c.poly("f5d594", 12, 176, 92, 174, 124, 190, 108, 206, 160, 226, 210, 246, 12, 254)
    c.line("f0ffff", 98, 174, 130, 188, 116, 206, 162, 222, 218, 238, width=2)

    # Left grassy cliff headland
    c.poly("80553e", 0, 138, 112, 146, 126, 168, 86, 176, 0, 172)
    c.poly("b0805c", 6, 142, 104, 148, 114, 160, 80, 166, 6, 162)
    c.poly("5da43c", 0, 128, 76, 134, 118, 146, 84, 156, 0, 150)
    c.poly("89c538", 0, 132, 68, 138, 106, 146, 78, 151, 0, 146)
    c.crown(24, 130, 14, GREEN_PAL, 3)
    c.crown(46, 134, 11, GREEN_PAL, 3)

    # Broken wooden pier in the sandy cove
    for px, py in [(136, 220), (154, 225), (170, 206), (186, 210)]:
        c.box(px, py - 10, 4, 14, DARK_INK)
        c.box(px + 1, py - 9, 2, 12, WOOD)
        c.oval(px + 2, py + 4, 5, 2, "1c556666")
    for i in range(5):
        py = 204 + i * 3
        px = 132 + i * 4
        c.line(DARK_INK, px - 10, py + 5, px + 14, py - 2, width=4)
        c.line(WOOD, px - 9, py + 5, px + 13, py - 2, width=2)
        c.line(HONEY, px - 9, py + 4, px + 12, py - 3, width=1)
    for i in range(4):
        py = 194 + i * 3
        px = 166 + i * 4
        c.line(DARK_INK, px - 8, py + 5, px + 14, py - 2, width=4)
        c.line(WOOD, px - 7, py + 5, px + 13, py - 2, width=2)
        c.line(HONEY, px - 7, py + 4, px + 12, py - 3, width=1)

    c.rock(148, 166, 10)
    c.rock(114, 178, 7)

    # Right sunlit grassy ridge overlooking the archipelago
    c.poly("6b4638", 214, 270, 246, 208, 304, 198, 480, 206, 480, 270)
    c.poly("9c6d4e", 224, 270, 250, 212, 294, 204, 296, 232, 246, 270)
    c.poly("448a3d", 242, 208, 308, 192, 412, 196, 480, 186, 480, 270, 194, 270)
    c.poly("78b13d", 248, 208, 310, 196, 412, 202, 480, 194, 480, 270, 218, 270)
    c.poly("a8d44f", 262, 208, 320, 200, 410, 210, 466, 236, 360, 254, 254, 238)

    # Starter pebbles & twigs
    c.rock(358, 224, 8)
    c.rock(432, 228, 7)
    for a, b, e, f in [(398, 236, 420, 244), (402, 242, 418, 234)]:
        c.line(DARK_INK, a, b, e, f, width=3)
        c.line(WOOD, a, b, e, f, width=2)
        c.line(HONEY, a, b - 1, e, f - 1, width=1)

    c.crown(24, 256, 24, GREEN_PAL, 2)
    c.crown(466, 204, 22, GREEN_PAL, 3)
    for gx in range(210, W, 9):
        c.blades(gx, 269, c.rand(10, 18), "226143", "448a3d", "b7db4c")
    for _ in range(44):
        c.flower(c.rand(220, W - 8), c.rand(208, 265), c.pick(["fff6cf", "ffdf58", "8ad8ff", "ffffff", "ff9973"]))

    c.traveler_back(318, 214, scale=1.02, wind=1.15)
    return c.im


def build_html_player(out_dir: Path) -> Path:
    cards_payload = []
    for meta in CARDS_META:
        b64 = base64.b64encode((out_dir / meta["file"]).read_bytes()).decode("ascii")
        entry = dict(meta)
        entry["data_uri"] = "data:image/png;base64," + b64
        cards_payload.append(entry)

    html = f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>《裂雾群岛漂流录》序章图文卡 · 路线 A 原生像素画预览</title>
<style>
  * {{ box-sizing: border-box; user-select: none; }}
  html, body {{
    margin: 0; padding: 0; width: 100%; height: 100%;
    background: #141b29; color: #fff4db;
    font-family: "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", sans-serif;
    overflow: hidden;
    transition: background-color 0.9s ease;
    display: flex; align-items: center; justify-content: center;
  }}
  .frame {{
    width: min(94vw, 900px);
    background: rgba(51, 33, 28, 0.96);
    border: 3px solid #e8b25d;
    border-radius: 10px;
    padding: 18px 20px 16px;
    box-shadow: 0 24px 64px rgba(0,0,0,0.65);
    display: flex; flex-direction: column; gap: 12px;
  }}
  .header {{
    display: flex; align-items: center; justify-content: space-between;
  }}
  .chapter {{
    font-size: 18px; font-weight: 700; letter-spacing: 1px; color: #ffe082;
  }}
  .tag {{
    font-size: 12px; color: #d9c3a3; background: rgba(255,255,255,0.08);
    padding: 3px 9px; border-radius: 999px; margin-left: 10px;
  }}
  .btn {{
    background: #3a2b25; color: #fff0d1; border: 2px solid #9e6b3f;
    border-radius: 6px; padding: 6px 14px; font-size: 13px; cursor: pointer;
    transition: transform 0.08s, background-color 0.15s;
  }}
  .btn:hover {{ background: #543d33; }}
  .btn:active {{ transform: translateY(1px); }}
  .btn:disabled {{ opacity: 0.4; cursor: default; }}
  .btn.primary {{ background: #5c3a25; border-color: #e8b25d; font-weight: 600; }}
  .btn.primary:hover {{ background: #7d4f32; }}
  .btn.finish {{ background: #2f6848; border-color: #81c784; font-weight: 600; }}
  .btn.finish:hover {{ background: #438961; }}
  .viewport {{
    position: relative; width: 100%; aspect-ratio: 16 / 9;
    overflow: hidden; border: 2px solid rgba(242, 199, 115, 0.65);
    border-radius: 4px; background: #0d111a; cursor: pointer;
  }}
  canvas {{
    width: 100%; height: 100%; display: block;
    image-rendering: pixelated;
    image-rendering: crisp-edges;
  }}
  .textbox {{
    min-height: 82px;
    background: rgba(31, 21, 18, 0.92);
    border: 2px solid #a87442;
    border-radius: 6px;
    padding: 14px 18px;
    display: flex; align-items: center; justify-content: center;
    text-align: center; font-size: 16px; line-height: 1.65;
    white-space: pre-line; cursor: pointer;
  }}
  .footer {{
    display: flex; align-items: center; justify-content: space-between; gap: 12px;
  }}
  .dots {{
    display: flex; align-items: center; justify-content: center; gap: 12px; flex: 1;
  }}
  .dot {{
    width: 9px; height: 9px; border-radius: 99px; background: #5e473c;
    transition: all 0.25s; cursor: pointer;
  }}
  .dot.done {{ background: #c89852; }}
  .dot.active {{ width: 24px; background: #ffe082; }}
  .curtain {{
    position: fixed; inset: 0; pointer-events: none; opacity: 0;
    background: #faf0d1; transition: opacity 0.55s ease;
    display: flex; align-items: center; justify-content: center;
    flex-direction: column; gap: 14px; color: #3d2520;
  }}
  .curtain.show {{ opacity: 1; pointer-events: auto; }}
  .curtain h2 {{ margin: 0; font-size: 26px; letter-spacing: 3px; }}
  .curtain p {{ margin: 0; font-size: 15px; opacity: 0.8; }}
</style>
</head>
<body>
<div class="frame">
  <div class="header">
    <div><span id="chapter" class="chapter"></span><span class="tag">路线 A · 480×270 原生 Python 像素画</span></div>
    <div style="display:flex;gap:8px;">
      <button id="muteBtn" class="btn">音效：开</button>
      <button id="replayBtn" class="btn">从头播放 [R]</button>
    </div>
  </div>
  <div class="viewport" id="viewport"><canvas id="stage" width="960" height="540"></canvas></div>
  <div class="textbox" id="textbox"></div>
  <div class="footer">
    <button id="prevBtn" class="btn">← 上一页</button>
    <div class="dots" id="dots"></div>
    <button id="nextBtn" class="btn primary">下一页 [空格 / 点击] →</button>
  </div>
</div>
<div class="curtain" id="curtain">
  <h2>翠 汐 初 岛 · 第 1 天 清 晨</h2>
  <p>序章演示结束（路线 A 原生 Python 像素画）</p>
  <button id="againBtn" class="btn finish" style="margin-top:8px;">再看一遍序章</button>
</div>
<script>
const CARDS = {json.dumps(cards_payload, ensure_ascii=False)};
const images = CARDS.map(c => {{ const img = new Image(); img.src = c.data_uri; return img; }});
const canvas = document.getElementById('stage');
const ctx = canvas.getContext('2d');
ctx.imageSmoothingEnabled = false;

const chapterEl = document.getElementById('chapter');
const textboxEl = document.getElementById('textbox');
const prevBtn = document.getElementById('prevBtn');
const nextBtn = document.getElementById('nextBtn');
const dotsEl = document.getElementById('dots');
const curtainEl = document.getElementById('curtain');
const muteBtn = document.getElementById('muteBtn');

let idx = 0, elapsed = 0, reveal = 0, muted = false, particles = [], lastTs = 0;
let audioCtx = null;

function ensureAudio() {{
  if (muted) return null;
  if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
  if (audioCtx.state === 'suspended') audioCtx.resume();
  return audioCtx;
}}

function playCue(fx) {{
  const ac = ensureAudio();
  if (!ac) return;
  const now = ac.currentTime;
  const notes = fx === 'dawn' ? [784, 988, 1175, 1568]
              : fx === 'horizon' ? [392, 494, 587, 784]
              : fx === 'harbor' ? [330, 392, 494]
              : [155, 118, 92];
  notes.forEach((freq, i) => {{
    const osc = ac.createOscillator();
    const gain = ac.createGain();
    osc.type = fx === 'vortex' ? 'triangle' : 'sine';
    osc.frequency.setValueAtTime(freq, now + i * 0.09);
    gain.gain.setValueAtTime(0.0001, now + i * 0.09);
    gain.gain.exponentialRampToValueAtTime(fx === 'vortex' ? 0.09 : 0.06, now + i * 0.09 + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + i * 0.09 + (fx === 'vortex' ? 0.45 : 0.38));
    osc.connect(gain); gain.connect(ac.destination);
    osc.start(now + i * 0.09); osc.stop(now + i * 0.09 + 0.5);
  }});
}}

function seedParticles(fx) {{
  particles = [];
  const count = fx === 'vortex' ? 28 : 18;
  for (let i = 0; i < count; i++) {{
    particles.push({{
      x: Math.random() * 960, y: Math.random() * 540,
      vx: (Math.random() - 0.4) * 28, vy: fx === 'vortex' ? -18 - Math.random() * 14 : (Math.random() - 0.5) * 14,
      s: 2 + Math.floor(Math.random() * 4), p: Math.random() * Math.PI * 2
    }});
  }}
}}

function showCard(i, sound = true) {{
  idx = Math.max(0, Math.min(CARDS.length - 1, i));
  elapsed = 0; reveal = 0;
  curtainEl.classList.remove('show');
  const card = CARDS[idx];
  document.body.style.backgroundColor = card.bg;
  chapterEl.textContent = card.chapter + '   ·   ' + card.title;
  chapterEl.style.color = card.accent;
  textboxEl.textContent = '';
  prevBtn.disabled = idx === 0;
  if (idx === CARDS.length - 1) {{
    nextBtn.textContent = '踏上翠汐初岛 [空格]';
    nextBtn.className = 'btn finish';
  }} else {{
    nextBtn.textContent = '下一页 [空格 / 点击] →';
    nextBtn.className = 'btn primary';
  }}
  dotsEl.innerHTML = '';
  CARDS.forEach((_, j) => {{
    const d = document.createElement('div');
    d.className = 'dot' + (j === idx ? ' active' : (j < idx ? ' done' : ''));
    d.onclick = () => showCard(j, true);
    dotsEl.appendChild(d);
  }});
  seedParticles(card.fx);
  if (sound) playCue(card.fx);
}}

function advance() {{
  if (curtainEl.classList.contains('show')) {{ showCard(0, true); return; }}
  const full = CARDS[idx].text;
  if (reveal < full.length) {{ reveal = full.length; textboxEl.textContent = full; return; }}
  if (idx < CARDS.length - 1) showCard(idx + 1, true);
  else curtainEl.classList.add('show');
}}

function tick(ts) {{
  const dt = Math.min(0.05, (ts - (lastTs || ts)) / 1000);
  lastTs = ts;
  elapsed += dt;
  const card = CARDS[idx];
  const full = card.text;
  if (reveal < full.length) {{
    reveal = Math.min(full.length, reveal + dt * 28);
    textboxEl.textContent = full.slice(0, Math.floor(reveal));
  }}

  ctx.clearRect(0, 0, 960, 540);
  const img = images[idx];
  if (img.complete) {{
    const prog = Math.min(1, elapsed / 12);
    const zoom = 1.03 + 0.06 * prog;
    const dw = 960 * zoom, dh = 540 * zoom;
    const px = (card.pan_from[0] + (card.pan_to[0] - card.pan_from[0]) * prog) * 1.4;
    const py = (card.pan_from[1] + (card.pan_to[1] - card.pan_from[1]) * prog) * 1.4;
    ctx.globalAlpha = Math.min(1, elapsed / 0.42);
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(img, Math.round((960 - dw) / 2 + px), Math.round((540 - dh) / 2 + py), Math.round(dw), Math.round(dh));
    ctx.globalAlpha = 1;
  }}

  particles.forEach(p => {{
    if (card.fx === 'vortex') {{
      const dx = p.x - 450, dy = p.y - 310;
      const ang = Math.atan2(dy, dx) + dt * 0.35;
      const dist = Math.max(24, Math.hypot(dx, dy) - dt * 10);
      p.x = 450 + Math.cos(ang) * dist; p.y = 310 + Math.sin(ang) * dist;
      if (dist <= 28) {{ p.x = Math.random() * 960; p.y = Math.random() * 540; }}
    }} else {{
      p.x = (p.x + p.vx * dt + 960) % 960; p.y = (p.y + p.vy * dt + 540) % 540;
    }}
    const a = 0.25 + 0.45 * (0.5 + 0.5 * Math.sin(elapsed * 2.5 + p.p));
    ctx.fillStyle = card.fx === 'vortex' ? `rgba(218,150,255,${{a}})`
                  : card.fx === 'dawn' ? `rgba(255,235,160,${{a}})`
                  : card.fx === 'harbor' ? `rgba(180,220,255,${{a * 0.7}})`
                  : `rgba(255,250,225,${{a * 0.8}})`;
    ctx.fillRect(Math.round(p.x), Math.round(p.y), p.s, p.s);
  }});

  if (card.fx === 'vortex') {{
    let f = 0;
    if (elapsed > 0.35 && elapsed < 0.70) f = Math.sin((elapsed - 0.35) / 0.35 * Math.PI) * 0.24;
    else if (elapsed > 3.5 && elapsed < 3.82) f = Math.sin((elapsed - 3.5) / 0.32 * Math.PI) * 0.14;
    if (f > 0.005) {{ ctx.fillStyle = `rgba(210,145,255,${{f}})`; ctx.fillRect(0, 0, 960, 540); }}
  }}
  if (card.fx === 'horizon') {{
    ctx.fillStyle = 'rgba(255,253,242,0.85)';
    for (let b = 0; b < 3; b++) {{
      const bx = Math.round(((140 + b * 240 + elapsed * (22 + b * 4)) % 1000) - 20);
      const by = Math.round(82 + b * 22 + Math.sin(elapsed * 2 + b) * 6);
      const w = Math.round(3 + Math.sin(elapsed * 5.5 + b * 1.6) * 3);
      ctx.fillRect(bx - 6, by - w, 4, 2); ctx.fillRect(bx - 2, by, 4, 2); ctx.fillRect(bx + 2, by - w, 4, 2);
    }}
  }}
  requestAnimationFrame(tick);
}}

document.getElementById('viewport').onclick = advance;
textboxEl.onclick = advance;
nextBtn.onclick = advance;
prevBtn.onclick = () => {{ if (idx > 0) showCard(idx - 1, true); }};
document.getElementById('replayBtn').onclick = () => showCard(0, true);
document.getElementById('againBtn').onclick = () => showCard(0, true);
muteBtn.onclick = () => {{ muted = !muted; muteBtn.textContent = muted ? '音效：关' : '音效：开'; }};
window.addEventListener('keydown', e => {{
  if (['Space', 'Enter', 'ArrowRight', 'KeyD'].includes(e.code)) {{ e.preventDefault(); advance(); }}
  else if (['ArrowLeft', 'KeyA'].includes(e.code) && idx > 0) showCard(idx - 1, true);
  else if (e.code === 'KeyR') showCard(0, true);
}});
showCard(0, false);
requestAnimationFrame(tick);
</script>
</body>
</html>
"""
    html_path = out_dir / "watch_route_a.html"
    html_path.write_text(html, encoding="utf-8")
    return html_path


def generate_all() -> Path:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    builders = [draw_card_1, draw_card_2, draw_card_3, draw_card_4]
    for meta, fn in zip(CARDS_META, builders):
        im = fn()
        out = OUT_DIR / meta["file"]
        im.save(out, optimize=True)
        print(f"generated {out.relative_to(ROOT)} ({im.size[0]}x{im.size[1]}, {out.stat().st_size // 1024} KB)")
    html_path = build_html_player(OUT_DIR)
    print(f"generated {html_path.relative_to(ROOT)} ({html_path.stat().st_size // 1024} KB)")
    return OUT_DIR


if __name__ == "__main__":
    generate_all()
