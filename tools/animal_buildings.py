"""Distinct pixel-art ranch buildings (42x50) and nest (32x24), plus matching 24x24 icons."""
import pixel_art as P
from pixel_art import Image
from animal_sprites import OUT, ell, rect, px, pgon, seg, auto_outline, shade


def _sh(cx=21, cy=45, rx=18):
    P.shadow(cx, cy, rx)


def _plank_wall(x, y, w, h, base="b87849", sh="854f2d", hi="d99f6b"):
    rect(x, y, w, h, base)
    for yy in range(y, y + h, 4):
        rect(x, yy, w, 1, sh)
        rect(x, yy + 1, w, 1, hi)
    rect(x, y, 2, h, sh)
    rect(x + w - 2, y, 2, h, sh)


def _roof(cx, top_y, base_w, h, col, hi, sh):
    for row in range(0, h, 3):
        frac = row / max(1, h - 3)
        half = int(6 + (base_w / 2.0 - 6) * frac)
        rect(cx - half, top_y + row, half * 2, 3, col)
        rect(cx - half, top_y + row, half * 2, 1, hi)
        rect(cx - half, top_y + row + 2, half * 2, 1, sh)


def draw_coop():
    _sh()
    _plank_wall(7, 23, 28, 20, "d49e66", "946238", "ecc08c")
    _roof(21, 9, 36, 16, "4f8564", "76b38b", "2f5940")
    # red crest & cute round vent
    rect(18, 17, 6, 4, "fff4d6")
    px(20, 18, "d94136")
    # little chicken hatch + wooden ramp
    rect(15, 29, 12, 14, "4d2e1f")
    rect(17, 31, 8, 12, "2e1b13")
    pgon([(17, 42), (25, 42), (27, 47), (15, 47)], "c99153", out=OUT)
    for ry in (43, 45):
        rect(17, ry, 8, 1, "8a582d")
    # side nest box
    rect(3, 33, 6, 10, "b87c49")
    rect(4, 34, 4, 3, "ffe8a3")
    ell(5, 36, 1.2, 1.5, "fff8e1", out=None)
    ell(7, 36, 1.2, 1.5, "fff8e1", out=None)


def draw_barn():
    _sh(21, 45, 19)
    _plank_wall(5, 22, 32, 22, "ba4138", "7d2522", "de6457")
    # gambrel barn roof
    pgon([(3, 23), (9, 11), (21, 5), (33, 11), (39, 23)], "59423e", out=None)
    pgon([(5, 22), (10, 12), (21, 7), (32, 12), (37, 22)], "755852", out=None)
    P.draw.line((3, 23, 9, 11, 21, 5, 33, 11, 39, 23), fill="#fff4e0", width=2)
    # white hayloft window
    rect(17, 13, 8, 7, "fff5e0")
    rect(18, 14, 6, 5, "332024")
    rect(19, 16, 4, 3, "e8b954")
    # classic white X double doors
    rect(12, 27, 18, 17, "fff5e0")
    rect(14, 29, 14, 15, "9c3028")
    rect(20, 29, 2, 15, "fff5e0")
    P.draw.line((14, 29, 20, 43), fill="#fff5e0", width=2)
    P.draw.line((20, 29, 14, 43), fill="#fff5e0", width=2)
    P.draw.line((22, 29, 28, 43), fill="#fff5e0", width=2)
    P.draw.line((28, 29, 22, 43), fill="#fff5e0", width=2)


def draw_pigpen():
    _sh(21, 43, 19)
    # muddy ground patch inside wooden pen
    ell(21, 36, 17, 8, "7d563c", out=None, sh="5c3c27", hi="996d4e")
    ell(27, 37, 6, 3, "8a6548", out=None)
    # back fence rails
    for x in (5, 13, 21, 29, 36):
        rect(x, 22, 3, 14, "8a5934")
        rect(x, 22, 3, 2, "c28c59")
    rect(5, 25, 34, 3, "ab7243")
    rect(5, 30, 34, 3, "946037")
    # side rails & front open trough
    for x in (5, 36):
        rect(x, 30, 3, 13, "734728")
    rect(5, 38, 34, 3, "ab7243")
    rect(11, 36, 12, 6, "593722")
    rect(12, 37, 10, 3, "d9a959")
    # tiny pink snout sign on corner post
    ell(22, 22, 3.2, 2.5, "f7a399", out=None)
    px(21, 22, "692f32")
    px(23, 22, "692f32")


def draw_hutch():
    _sh(21, 45, 17)
    # 4 raised wooden legs
    for lx in (7, 33):
        rect(lx, 31, 3, 14, "7a4e2e")
        rect(lx, 31, 1, 14, "b07b4c")
    # main hutch box
    _plank_wall(6, 18, 30, 15, "c78f58", "8a5a32", "e8b882")
    # wire mesh screen on right side
    rect(21, 21, 12, 10, "3b2a26")
    for wx in range(23, 33, 3):
        rect(wx, 21, 1, 10, "9aa4ad")
    for wy in range(23, 31, 3):
        rect(21, wy, 12, 1, "9aa4ad")
    # tiny wooden door + carrot charm on left
    rect(9, 21, 9, 10, "9e693c")
    rect(16, 25, 1, 2, "ffd75e")
    rect(11, 24, 4, 4, "f08c2e")
    rect(12, 22, 2, 2, "52a856")
    # slanted shingled green roof
    pgon([(3, 19), (9, 12), (34, 12), (39, 19)], "4d8a57", out=None)
    rect(4, 16, 34, 2, "6bb574")


def draw_kennel():
    _sh(21, 45, 16)
    _plank_wall(8, 25, 26, 18, "d9aa73", "966a3d", "f2cf9e")
    _roof(21, 13, 34, 14, "4274a3", "6ba0cf", "284b6e")
    # arched dark doorway
    ell(21, 34, 6.2, 6.2, "331f1b", out=None)
    rect(15, 34, 12, 9, "331f1b")
    # cream wooden frame + paw badge above door
    rect(17, 20, 8, 5, "fff4dc")
    px(20, 22, "8f4b26")
    px(22, 22, "8f4b26")
    px(21, 23, "8f4b26")
    rect(20, 23, 3, 2, "8f4b26")
    # small food bowl outside
    ell(34, 42, 4.2, 2.2, "d94e41", out=None, hi="ff7a6b")
    ell(34, 41.2, 2.8, 1.0, "a6673d", out=None)


def draw_stable():
    _sh(21, 45, 19)
    # deep warm timber posts & dark stall interior
    rect(6, 22, 30, 21, "40281f")
    _plank_wall(6, 22, 30, 6, "b87c49", "7d4d27", "d99f6b")
    for px_x in (5, 34):
        rect(px_x, 22, 4, 22, "8a5630")
        rect(px_x + 1, 22, 1, 22, "bd8352")
    # pitched warm cedar roof
    _roof(21, 8, 38, 16, "a64c33", "cf6d4e", "6e2f1f")
    # golden hay bales inside stall
    rect(9, 34, 11, 8, "e6b94c")
    rect(10, 35, 9, 2, "ffdf7d")
    rect(11, 38, 7, 1, "b5892a")
    # wooden half-gate
    rect(21, 34, 13, 2, "b87c49")
    rect(21, 39, 13, 2, "9c6438")
    # golden horseshoe emblem above arch
    P.draw.arc((17, 19, 25, 27), 160, 20, fill="#ffd75e", width=2)


def draw_trap():
    _sh(21, 42, 15)
    # dark tray base
    rect(6, 35, 30, 6, "6b4830")
    rect(7, 36, 28, 3, "8c6142")
    # iron wire cage box
    rect(7, 19, 28, 17, "2c2b33")
    rect(9, 21, 24, 13, "4a4f54")
    # tiny bait carrot inside cage
    rect(18, 31, 6, 3, "f2912e")
    rect(16, 30, 3, 2, "52b356")
    # crisp iron grid bars
    for bx in range(7, 36, 4):
        rect(bx, 19, 2, 17, "8f9ba6")
        rect(bx, 19, 1, 17, "cbd6de")
    rect(6, 18, 30, 3, "6e7985")
    rect(6, 26, 30, 2, "7c8894")
    # lifted trigger latch handle on top
    rect(16, 13, 10, 2, "cf984e")
    rect(16, 13, 2, 6, "cf984e")
    rect(24, 13, 2, 6, "cf984e")


def draw_silo():
    _sh(21, 45, 16)
    # tall cylindrical grain silo
    rect(10, 17, 22, 26, "a69e94")
    rect(11, 17, 6, 26, "ccc5ba")
    rect(27, 17, 4, 26, "787169")
    for hy in (22, 29, 36):
        rect(9, hy, 24, 2, "6b5a4d")
    # dome copper-teal roof
    ell(21, 17, 12.2, 8.5, "3c7c8a", out=None, hi="6fb5c4", sh="24515c")
    rect(19, 6, 4, 4, "d9a94e")
    # ladder rungs + golden hay gauge window
    rect(19, 24, 5, 12, "3d2e26")
    rect(20, 27, 3, 8, "f2c952")
    for ly in range(21, 41, 4):
        rect(28, ly, 4, 1, "e8cfa0")
    rect(28, 19, 1, 24, "5c4a3d")
    rect(31, 19, 1, 24, "5c4a3d")


def draw_trough():
    _sh(21, 42, 18)
    # trestle legs
    for lx in (8, 31):
        rect(lx, 30, 4, 12, "6b4125")
        rect(lx + 1, 30, 1, 12, "9e673e")
    # long timber manger
    pgon([(4, 24), (38, 24), (35, 34), (7, 34)], "8f5932", out=None)
    rect(5, 25, 32, 3, "c48b56")
    rect(6, 29, 30, 2, "6b4125")
    # overflowing golden hay pile
    for hx, hy, rx, ry in ((11, 23, 5, 3.5), (18, 22, 6, 4.2), (25, 22.5, 6, 4.0), (31, 23, 5, 3.2)):
        ell(hx, hy, rx, ry, "e8b941", out=None, hi="ffe484", sh="b58421")
    for sx in (9, 15, 22, 28, 33):
        P.draw.line((sx, 20, sx + 2, 25), fill="#fff0a6", width=1)


def draw_collector():
    _sh(21, 44, 17)
    # sturdy brass-bound crate
    _plank_wall(7, 23, 28, 20, "a66e3d", "6e4522", "c98f58")
    # brass corner brackets
    for cx in (7, 31):
        for cy in (23, 39):
            rect(cx, cy, 4, 4, "e6b84c")
    # angled wood hopper funnel on top
    pgon([(6, 15), (36, 15), (28, 24), (14, 24)], "8a5832", out=None)
    rect(7, 15, 28, 3, "3a2518")
    rect(9, 16, 24, 1, "5c3b26")
    # glowing cyan pickup emblem / gear on front
    ell(21, 33, 5.2, 5.2, "3d7d8a", out=None, hi="72d4e3", sh="214a54")
    rect(19, 31, 4, 4, "f2cf66")
    px(20, 32, "3d7d8a")


def draw_hive():
    _sh(21, 44, 14)
    # wooden stand legs
    for lx in (11, 28):
        rect(lx, 36, 3, 8, "6e4626")
    rect(9, 34, 24, 3, "9e693c")
    # stacked golden wooden beehive boxes
    for box_y, c in ((26, "d99938"), (19, "eba942")):
        rect(11, box_y, 20, 8, c)
        rect(11, box_y, 20, 2, "ffcf6b")
        rect(11, box_y + 7, 20, 1, "9e631c")
    # dark entrance slot + honey drip!
    rect(16, 32, 10, 2, "382018")
    rect(13, 21, 3, 4, "f7c93e")
    px(14, 25, "ffe680")
    rect(26, 28, 2, 3, "f7c93e")
    # sloped dark-amber lid
    rect(8, 15, 26, 4, "8a4e26")
    rect(9, 14, 24, 2, "bd753c")
    # cute tiny buzzing bee accent
    ell(33, 13, 2.2, 1.5, "ffd147", out=None)
    px(33, 13, "33202d")
    px(32, 11, "d9f5f0")


def draw_dairy():
    _sh(21, 44, 15)
    # oak barrel butter/cheese churn
    ell(21, 39, 10.5, 3.8, "6e4323", out=None)
    rect(11, 20, 20, 20, "a86d3b")
    rect(12, 20, 5, 20, "cf9159")
    rect(26, 20, 4, 20, "784824")
    # iron barrel hoops
    for hy in (24, 33):
        rect(10, hy, 22, 2, "4a525c")
        rect(11, hy, 20, 1, "8693a1")
    # creamy lid & tall wooden churn handle
    ell(21, 20, 11, 3.6, "fff4d6", out=None, hi="ffffff", sh="d6c49e")
    rect(19, 8, 4, 13, "c99153")
    rect(19, 8, 2, 13, "ebbc82")
    rect(16, 7, 10, 3, "8a5630")
    # tiny milk badge on barrel front
    ell(21, 29, 3.5, 2.6, "fff8e6", out=None)
    px(21, 29, "72b7cf")


def draw_nest():
    img = P.new("nest", 32, 24)
    # cozy woven twig nest
    ell(16, 16, 12.5, 5.2, "784d27", out=None, sh="4d2f18", hi="ab723d")
    ell(16, 14, 9.8, 3.4, "4a2e19", out=None)
    # 3 speckled eggs nestled inside
    for ex, ey, ec, sp in ((11, 11, "fff2cc", "cfb88c"), (16.5, 9.5, "c5e8dc", "87b8a8"), (21.5, 11.5, "fae3b9", "bf9f73")):
        ell(ex, ey, 3.6, 4.4, ec, out=None, hi="ffffff", sh=sp)
        px(ex + 1, ey + 1, sp)
    # front woven twig rim
    for ty, tc in ((14, "b88148"), (16, "946032"), (18, "734723")):
        P.draw.arc((4, ty - 4, 28, ty + 4), 10, 170, fill="#" + tc, width=2)
    auto_outline(img, OUT)


BUILDING_DRAWERS = {
    "coop": draw_coop,
    "barn": draw_barn,
    "pigpen": draw_pigpen,
    "hutch": draw_hutch,
    "kennel": draw_kennel,
    "stable": draw_stable,
    "trap": draw_trap,
    "silo": draw_silo,
    "trough": draw_trough,
    "collector": draw_collector,
    "hive": draw_hive,
    "dairy": draw_dairy,
}


def build_all_buildings():
    draw_nest()
    for bid, fn in BUILDING_DRAWERS.items():
        img = P.new("prop/" + bid, 42, 50)
        fn()
        auto_outline(img, OUT)
        icon = P.new("item/" + bid, 24, 24)
        crop = img.crop(img.getbbox()) if img.getbbox() else img
        scale = min(22.0 / crop.width, 22.0 / crop.height)
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        resized = crop.resize((nw, nh), Image.Resampling.NEAREST)
        icon.alpha_composite(resized, ((24 - nw) // 2, (24 - nh) // 2))
