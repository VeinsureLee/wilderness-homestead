"""Bespoke charming pixel-art sprites (48x40, 2 frames) for all 28 animals."""
from math import sin, cos, tau
import pixel_art as P

OUT = "33202d"
INK = "201824"


def _rgb(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _hex(r, g, b):
    return "%02x%02x%02x" % (max(0, min(255, int(r))), max(0, min(255, int(g))), max(0, min(255, int(b))))


def shade(h, f):
    r, g, b = _rgb(h)
    return _hex(r * f, g * f, b * f)


def mix(h1, h2, t):
    r1, g1, b1 = _rgb(h1)
    r2, g2, b2 = _rgb(h2)
    return _hex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)


def px(x, y, c):
    if 0 <= int(x) < P.im.width and 0 <= int(y) < P.im.height:
        P.draw.point((int(x), int(y)), fill="#" + c)


def rect(x, y, w, h, c):
    if w > 0 and h > 0:
        P.draw.rectangle((int(x), int(y), int(x + w - 1), int(y + h - 1)), fill="#" + c)


def ell(cx, cy, rx, ry, c, out=OUT, hi=None, sh=None):
    if out:
        P.draw.ellipse((cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1), fill="#" + out)
    P.draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill="#" + (sh or shade(c, 0.78)))
    P.draw.ellipse((cx - rx + 0.2, cy - ry + 0.2, cx + rx - 0.8, cy + ry - 1.2), fill="#" + c)
    if hi:
        P.draw.ellipse((cx - rx * 0.55, cy - ry * 0.72, cx + rx * 0.3, cy - ry * 0.15), fill="#" + hi)


def seg(x1, y1, x2, y2, w, c, out=OUT):
    if out:
        P.draw.line((x1, y1, x2, y2), fill="#" + out, width=w + 2)
    P.draw.line((x1, y1, x2, y2), fill="#" + c, width=w)


def pgon(pts, c, out=OUT):
    if out:
        P.draw.polygon(pts, fill="#" + c, outline="#" + out)
    else:
        P.draw.polygon(pts, fill="#" + c)


def outlined_poly(pts, fill_c, out_c=OUT, width=2):
    P.draw.line(list(pts) + [pts[0]], fill="#" + out_c, width=width, joint="curve")
    P.draw.polygon(pts, fill="#" + fill_c)


def eye(x, y, col=INK, glint="fffdf0", big=False):
    if big:
        rect(x, y, 3, 3, col)
        px(x, y, glint)
        px(x + 2, y + 2, mix(col, glint, 0.22))
    else:
        rect(x, y, 2, 2, col)
        px(x, y, glint)


def auto_outline(img, out_hex=OUT):
    w, h = img.size
    src = img.load()
    oc = (*_rgb(out_hex), 255)
    todo = []
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        todo.append((x, y))
                        break
    for x, y in todo:
        src[x, y] = oc


def foot(cx, cy, w, col, web=False):
    rect(cx - w // 2, cy, w, 2, col)
    if web:
        px(cx - w // 2 - 1, cy + 1, col)
        px(cx + w // 2 + 1, cy + 1, col)


def q_leg(tx, ty, bx, by, w, col, hoof_c, far=False):
    lc = shade(col, 0.68) if far else col
    hc = shade(hoof_c, 0.72) if far else hoof_c
    mx = (tx + bx) / 2.0 + (1 if bx > tx else -0.5)
    my = (ty + by) / 2.0
    P.draw.line((tx, ty, mx, my, bx, by), fill="#" + lc, width=w)
    rect(bx - w // 2, by - 1, w + (1 if w <= 2 else 0), 2, hc)


# ==================== 1. 家禽与鸟类 (hen, silkie, duck, goose, pheasant) ====================

def draw_chicken(frame, silkie=False):
    bob = frame
    body = "e89b4b" if silkie else "fff4dc"
    b_sh = "c4732e" if silkie else "e3cba3"
    b_hi = "ffc882" if silkie else "ffffff"
    wing = "c77a32" if silkie else "e8d4b5"
    comb = "d93a32" if silkie else "e8463e"
    leg = "c98d2f" if silkie else "e69b35"
    # feet
    s = 2 if frame else -1
    seg(20, 29, 20 + s, 35, 2, shade(leg, 0.8), out=None)
    foot(20 + s, 35, 4, shade(leg, 0.8))
    seg(26, 29, 26 - s, 35, 2, leg, out=None)
    foot(26 - s, 35, 4, leg)
    # tail feathers
    if silkie:
        outlined_poly([(15, 22 - bob), (6, 15 - bob), (9, 20 - bob), (5, 21 - bob), (11, 25 - bob), (16, 26 - bob)], "267c8a", out_c=OUT, width=1)
        pgon([(15, 22 - bob), (7, 16 - bob), (11, 21 - bob), (16, 24 - bob)], "3fa9a8", out=None)
        pgon([(14, 24 - bob), (6, 21 - bob), (12, 25 - bob)], "1d5c69", out=None)
    else:
        pgon([(15, 22 - bob), (8, 16 - bob), (11, 22 - bob), (7, 24 - bob), (15, 26 - bob)], shade(b_sh, 0.9), out=None)
        pgon([(14, 21 - bob), (9, 17 - bob), (12, 22 - bob)], body, out=None)
    # plump round body
    ell(22, 25 - bob, 9, 6, body, out=None, hi=b_hi, sh=b_sh)
    # breast & neck up to head
    ell(28, 21 - bob, 5.5, 5.5, body, out=None, hi=b_hi, sh=b_sh)
    ell(31, 16 - bob, 4.8, 4.6, body, out=None, hi=b_hi, sh=b_sh)
    # comb (3 plump lobes) & wattle
    for i, h_off in enumerate((0, -1, 0)):
        ell(29 + i * 2.2, 11 + h_off - bob, 1.8, 2.2, comb, out=None, hi="ff7a6b", sh="a62621")
    ell(34, 20 - bob, 1.6, 2.2, comb, out=None, sh="a62621")
    # beak & glossy eye
    pgon([(35, 16 - bob), (40, 17.5 - bob), (35, 19 - bob)], "f7b538", out=None)
    px(37, 17 - bob, "ffe58f")
    eye(32, 15 - bob)
    px(30, 18 - bob, "f5b0a4")
    # layered scalloped wing
    ell(21, 25 - bob + (1 if frame else 0), 5.8, 3.6, wing, out=None, hi=mix(wing, b_hi, 0.45), sh=shade(wing, 0.78))
    for k in range(3):
        px(18 + k * 2.5, 27 - bob + (1 if frame else 0), shade(wing, 0.62))


def draw_duck(frame):
    bob = frame
    s = 2 if frame else -1
    leg = "e0822b"
    seg(19, 29, 19 + s, 35, 2, shade(leg, 0.8), out=None)
    foot(19 + s, 35, 5, shade(leg, 0.8), web=True)
    seg(25, 29, 25 - s, 35, 2, leg, out=None)
    foot(25 - s, 35, 5, leg, web=True)
    # short upturned tail
    pgon([(13, 24 - bob), (7, 19 - bob), (11, 26 - bob), (15, 27 - bob)], "e6e1d3", out=None)
    # oval body
    ell(22, 26 - bob, 10.5, 6.2, "d9d4c7", out=None, hi="f7f5ee", sh="a69f92")
    # scalloped wing with teal speculum bar
    ell(21, 25.5 - bob, 6.5, 3.8, "9c8f7d", out=None, hi="bfb29e", sh="73685a")
    rect(19, 25 - bob, 4, 2, "2f8fa8")
    px(19, 25 - bob, "69d4eb")
    # neck + white collar + mallard emerald head
    rect(28, 17 - bob, 5, 7, "d9d4c7")
    rect(28, 19 - bob, 5, 2, "ffffff")
    ell(31, 14 - bob, 5.2, 4.6, "277a58", out=None, hi="48ba83", sh="174f38")
    # flat golden duck bill
    ell(37.5, 15.5 - bob, 4.0, 1.8, "f2a93b", out=None, hi="ffd770", sh="c7771e")
    px(38, 15 - bob, "9c5814")
    eye(32, 13 - bob)


def draw_goose(frame):
    bob = frame
    s = 2 if frame else -1
    leg = "de7326"
    seg(19, 29, 19 + s, 35, 2, shade(leg, 0.8), out=None)
    foot(19 + s, 35, 6, shade(leg, 0.8), web=True)
    seg(25, 29, 25 - s, 35, 2, leg, out=None)
    foot(25 - s, 35, 6, leg, web=True)
    # tail
    pgon([(12, 24 - bob), (6, 20 - bob), (11, 28 - bob)], "ebe5d6", out=None)
    # large pear body
    ell(21, 26 - bob, 11.2, 6.8, "fffaf0", out=None, hi="ffffff", sh="cfc5b4")
    # wing
    ell(20, 25 - bob, 6.8, 3.8, "e6dfd1", out=None, hi="ffffff", sh="bfb5a3")
    # graceful curved S-neck
    P.draw.line((28, 25 - bob, 30, 17 - bob, 31, 10 - bob), fill="#fffaf0", width=6)
    P.draw.line((28, 24 - bob, 29, 16 - bob, 30, 10 - bob), fill="#e6dfd1", width=2)
    ell(31.5, 9.5 - bob, 4.8, 4.2, "fffaf0", out=None, hi="ffffff", sh="d6cdc0")
    # orange knob + beak
    ell(35, 7.8 - bob, 1.8, 1.5, "e66a22", out=None, hi="ff9955")
    pgon([(35, 9.0 - bob), (42, 11.0 - bob), (35, 12.2 - bob)], "f08c2e", out=None)
    px(37, 10 - bob, "ffd275")
    eye(32, 8.5 - bob)


def draw_pheasant(frame):
    bob = frame
    s = 2 if frame else -1
    leg = "b56835"
    seg(22, 29, 22 + s, 35, 2, shade(leg, 0.8), out=None)
    foot(22 + s, 35, 4, shade(leg, 0.8))
    seg(27, 29, 27 - s, 35, 2, leg, out=None)
    foot(27 - s, 35, 4, leg)
    # long sweeping barred tail
    lift = -3 if frame else 0
    pgon([(17, 24 - bob), (2, 15 + lift), (5, 21 + lift), (1, 20 + lift), (12, 26 - bob)], "b87236", out=None)
    for k in range(4):
        px(5 + k * 3, 18 + lift + k, "402920")
    pgon([(16, 25 - bob), (3, 22 + lift), (15, 27 - bob)], "d99b52", out=None)
    # rich copper breast body
    ell(24, 25 - bob, 8.8, 5.8, "b34b2b", out=None, hi="e07843", sh="752d19")
    ell(23, 25 - bob, 5.5, 3.4, "8f603b", out=None, hi="c4955e", sh="5c3b22")
    # white neck ring + emerald iridescent head
    ell(31, 18 - bob, 4.5, 4.8, "1d6e5d", out=None, hi="38a88d", sh="12453b")
    rect(28, 21 - bob, 6, 2, "f7f2e4")
    ell(33, 14 - bob, 4.2, 3.8, "247561", out=None, hi="48bd9c", sh="14473a")
    # crimson eye patch + crest + beak
    ell(34, 14 - bob, 2.2, 1.8, "db3e35", out=None)
    pgon([(30, 10 - bob), (27, 8 - bob), (32, 11 - bob)], "1f594c", out=None)
    pgon([(36.5, 13.5 - bob), (41.5, 15.0 - bob), (36.5, 16.5 - bob)], "e8b85a", out=None)
    eye(33.5, 13.0 - bob)


# ==================== 2. 猛禽 (owl, falcon) — 舒展对称真飞翼！ ====================

def draw_owl(frame):
    # frame 0: wings raised/open gently; frame 1: wings arched downward in graceful flap
    bob = -1 if frame else 0
    w_tip_y = 26 if frame else 10
    w_mid_y = 22 if frame else 16
    base = "996c54"
    hi = "c99b7b"
    dark = "634234"
    belly = "f0dec0"
    for side in (-1, 1):
        cx = 24
        pts = [(cx + side * 6, 18 + bob), (cx + side * 14, w_mid_y + bob),
               (cx + side * 22, w_tip_y + bob), (cx + side * 19, w_tip_y + (5 if not frame else 3) + bob),
               (cx + side * 12, w_mid_y + 7 + bob), (cx + side * 5, 27 + bob)]
        pgon(pts, base, out=None)
        # layered wing coverts
        pgon([(cx + side * 6, 19 + bob), (cx + side * 14, w_mid_y + 1 + bob),
              (cx + side * 18, w_tip_y + 2 + bob), (cx + side * 12, w_mid_y + 5 + bob)], hi, out=None)
        for k in range(3):
            px(cx + side * (11 + k * 3), (w_mid_y + w_tip_y) // 2 + 2 + bob, dark)
    # feathered tail
    pgon([(19, 28 + bob), (24, 34 + bob), (29, 28 + bob)], dark, out=None)
    # plump spotted body
    ell(24, 24 + bob, 8.2, 7.6, base, out=None, hi=hi, sh=dark)
    ell(24, 25.5 + bob, 5.8, 5.2, belly, out=None, hi="fff6e6", sh="d1bc9a")
    for sx, sy in ((21, 24), (24, 26), (27, 24), (22.5, 28), (25.5, 28)):
        rect(sx, sy + bob, 2, 1, "8c614b")
    # head with cute ear tufts
    for side in (-1, 1):
        pgon([(24 + side * 4, 12 + bob), (24 + side * 9, 5 + bob), (24 + side * 7, 13 + bob)], dark, out=None)
    ell(24, 14 + bob, 7.5, 6.2, base, out=None, hi=hi, sh=dark)
    # heart-shaped cream facial disc
    ell(21, 14.5 + bob, 3.6, 3.4, belly, out=None, hi="fff8eb")
    ell(27, 14.5 + bob, 3.6, 3.4, belly, out=None, hi="fff8eb")
    # big golden night-owl eyes
    for ex in (19.5, 25.5):
        rect(ex, 13 + bob, 3, 3, "ffbe3b")
        rect(ex + 1, 14 + bob, 2, 2, INK)
        px(ex + 1, 13 + bob, "fffdf0")
    # tiny beak & talons
    pgon([(22.5, 16 + bob), (25.5, 16 + bob), (24, 19 + bob)], "de8e2d", out=None)
    for tx in (20, 26):
        rect(tx, 31 + bob, 3, 2, "e3a040")


def draw_falcon(frame):
    bob = -1 if frame else 0
    w_tip_y = 25 if frame else 7
    w_mid_y = 20 if frame else 13
    slate = "4f6ea3"
    hi = "7c9cd1"
    dark = "2f446b"
    cream = "f0dcb0"
    for side in (-1, 1):
        cx = 24
        pts = [(cx + side * 6, 19 + bob), (cx + side * 15, w_mid_y + bob),
               (cx + side * 23, w_tip_y + bob), (cx + side * 20, w_tip_y + (6 if not frame else 4) + bob),
               (cx + side * 13, w_mid_y + 8 + bob), (cx + side * 6, 26 + bob)]
        pgon(pts, slate, out=None)
        pgon([(cx + side * 7, 19 + bob), (cx + side * 15, w_mid_y + 1 + bob),
              (cx + side * 20, w_tip_y + 2 + bob), (cx + side * 12, w_mid_y + 4 + bob)], hi, out=None)
        for k in range(3):
            P.draw.line((cx + side * (11 + k * 3), w_mid_y + 5 + bob, cx + side * (13 + k * 3), w_tip_y + 5 + bob), fill="#" + dark, width=1)
    # broad barred tail
    pgon([(18, 27 + bob), (16, 34 + bob), (24, 36 + bob), (32, 34 + bob), (30, 27 + bob)], dark, out=None)
    rect(18, 31 + bob, 12, 2, slate)
    # athletic torso & speckled golden breast
    ell(24, 23 + bob, 7.6, 7.2, slate, out=None, hi=hi, sh=dark)
    ell(24, 25 + bob, 5.2, 5.2, cream, out=None, hi="fff6de", sh="cbb483")
    for sx, sy in ((21, 24), (26, 24), (23, 27)):
        px(sx, sy + bob, "82593a")
    # proud fierce head & brow
    ell(24, 14 + bob, 6.2, 5.4, slate, out=None, hi=hi, sh=dark)
    ell(24, 15.5 + bob, 4.4, 3.6, cream, out=None, hi="fff7e4")
    for side in (-1, 1):
        P.draw.line((24 + side * 1.5, 12 + bob, 24 + side * 5, 13.5 + bob), fill="#" + dark, width=1)
    eye(20, 13.5 + bob, col=INK)
    eye(26, 13.5 + bob, col=INK)
    # hooked golden beak & talons
    pgon([(22, 15 + bob), (26, 15 + bob), (24, 19.5 + bob)], "eba034", out=None)
    px(23.5, 16 + bob, "ffe082")
    for tx in (20, 26):
        rect(tx, 30 + bob, 3, 2, "f0aa38")


# ==================== 3. 家畜与大型四足 ====================

def draw_cow(frame):
    s = 2 if frame else 0
    bob = frame
    # far legs
    q_leg(14, 25, 13 + s, 35, 3, "fff6e8", "4d3838", far=True)
    q_leg(27, 25, 28 - s, 35, 3, "fff6e8", "4d3838", far=True)
    # tail
    seg(10, 21 - bob, 5, 27 + frame, 2, "4a3438", out=None)
    ell(4.5, 28 + frame, 2, 2.5, "4a3438", out=None)
    # plump spotted body
    ell(21, 22 - bob, 12, 7.8, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
    # dairy udder
    ell(18, 29 - bob, 3.8, 2.2, "f5b3b8", out=None, sh="cf888f")
    # cow spots
    ell(16, 19 - bob, 4.0, 3.0, "3d2e35", out=None)
    ell(24, 24 - bob, 3.4, 2.6, "3d2e35", out=None)
    ell(28, 17 - bob, 2.4, 1.8, "3d2e35", out=None)
    # near legs
    q_leg(16, 26, 16 - s, 36, 3, "fff7ea", "4d3838")
    q_leg(29, 26, 28 + s, 36, 3, "fff7ea", "4d3838")
    # head + ears + horns + pink muzzle + brass bell
    ell(33, 18 - bob, 6.2, 5.8, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
    ell(30, 14 - bob, 2.4, 1.8, "3d2e35", out=None)
    # cute curved cream horns
    P.draw.line((30, 13 - bob, 28, 9 - bob, 30, 7 - bob), fill="#f2d699", width=2)
    P.draw.line((36, 13 - bob, 38, 9 - bob, 36, 7 - bob), fill="#f2d699", width=2)
    # floppy ears
    ell(28, 16 - bob, 2.4, 1.3, "3d2e35", out=None)
    ell(38, 16 - bob, 2.4, 1.3, "fff7ea", out=None)
    # muzzle & nostrils
    ell(35.5, 21.5 - bob, 4.2, 2.6, "f7b5b5", out=None, hi="ffd6d6", sh="d48a8e")
    px(34, 21.5 - bob, "5c353a")
    px(37, 21.5 - bob, "5c353a")
    eye(32, 16.5 - bob)
    # tiny golden neck bell
    rect(30, 24 - bob, 5, 2, "c74038")
    ell(32.5, 26.5 - bob, 1.6, 1.6, "f5c94d", out=None)


def draw_sheep(frame):
    s = 2 if frame else 0
    bob = frame
    # dark legs
    q_leg(14, 25, 13 + s, 35, 3, "5c423b", "382927", far=True)
    q_leg(26, 25, 27 - s, 35, 3, "5c423b", "382927", far=True)
    q_leg(17, 26, 16 - s, 36, 3, "694c44", "382927")
    q_leg(29, 26, 28 + s, 36, 3, "694c44", "382927")
    # fluffy scalloped wool cloud
    for cx, cy, rx, ry in ((12, 22, 5.2, 5.0), (17, 17, 5.6, 5.2), (24, 16.5, 6.0, 5.2),
                           (29, 21, 5.2, 4.8), (22, 23, 7.6, 5.5), (15, 25, 5.5, 4.6), (26, 25, 5.4, 4.5)):
        ell(cx, cy - bob, rx, ry, "fff8e8", out=None, hi="ffffff", sh="ded0ba")
    # face + floppy dark ears + wool forelock
    ell(34, 19.5 - bob, 5.0, 4.6, "634840", out=None, hi="826257", sh="45322d")
    ell(29.5, 18.5 - bob, 2.2, 3.0, "4d3630", out=None)
    ell(34, 15.0 - bob, 3.5, 2.2, "fff8e8", out=None, hi="ffffff")
    eye(34.5, 18.5 - bob, glint="fffdf0")
    px(37.5, 21 - bob, "3b2824")
    px(32.5, 21.5 - bob, "d99a91")


def draw_pig(frame):
    s = 2 if frame else 0
    bob = frame
    c = "f7a399"
    hi = "ffc7bf"
    sh = "d4756e"
    q_leg(14, 26, 13 + s, 35, 3, c, "8c5454", far=True)
    q_leg(27, 26, 28 - s, 35, 3, c, "8c5454", far=True)
    # curly tail
    P.draw.arc((5, 19 - bob, 12, 26 - bob), 20, 300, fill="#" + sh, width=2)
    ell(21, 24 - bob, 11.5, 7.6, c, out=None, hi=hi, sh=sh)
    q_leg(16, 27, 15 - s, 36, 3, c, "8c5454")
    q_leg(29, 27, 29 + s, 36, 3, c, "8c5454")
    # round head + floppy pink ears + big snout
    ell(32, 20 - bob, 6.4, 5.8, c, out=None, hi=hi, sh=sh)
    pgon([(29, 16 - bob), (27, 11 - bob), (32, 14 - bob)], sh, out=None)
    pgon([(34, 15 - bob), (35, 10 - bob), (38, 15 - bob)], c, out=None)
    ell(38.5, 21.5 - bob, 3.6, 2.8, "ed8582", out=None, hi="ffb3b0", sh="bd5959")
    px(37.5, 21 - bob, "692f32")
    px(40, 21 - bob, "692f32")
    eye(33.5, 18.5 - bob)
    px(31, 22 - bob, "f57c7c")


def draw_goat(frame, wild=False):
    s = 2 if frame else 0
    bob = frame
    c = "b5957a" if wild else "f0dec2"
    hi = "d6baa0" if wild else "fffaf0"
    sh = "8a6d56" if wild else "ccb493"
    leg_c = "695241" if wild else "b89e82"
    q_leg(15, 25, 14 + s, 35, 3, leg_c, "3d2e2b", far=True)
    q_leg(26, 25, 27 - s, 35, 3, leg_c, "3d2e2b", far=True)
    # pert upturned tail
    pgon([(11, 20 - bob), (8, 14 - bob), (14, 18 - bob)], c, out=None)
    ell(21, 23 - bob, 9.8, 6.0, c, out=None, hi=hi, sh=sh)
    q_leg(17, 26, 16 - s, 36, 3, c, "3d2e2b")
    q_leg(28, 26, 28 + s, 36, 3, c, "3d2e2b")
    # arched neck + slender head
    P.draw.line((28, 21 - bob, 31, 14 - bob), fill="#" + c, width=7)
    ell(33.5, 15 - bob, 5.2, 4.4, c, out=None, hi=hi, sh=sh)
    ell(38.5, 16.5 - bob, 2.8, 2.2, c, out=None, sh=sh)
    # sweeping backward horns
    h_col = "80654e" if wild else "dbc59c"
    P.draw.line((31, 11 - bob, 28, 6 - bob, 23, 8 - bob), fill="#" + h_col, width=2)
    P.draw.line((33, 10.5 - bob, 31, 5 - bob, 26, 6 - bob), fill="#" + shade(h_col, 0.85), width=2)
    # beard
    pgon([(35, 19 - bob), (37, 24 - bob), (33, 21 - bob)], "fff3dc" if not wild else "7d6352", out=None)
    ell(29, 14.5 - bob, 2.6, 1.3, sh, out=None)
    eye(34.5, 13.8 - bob)
    px(40.5, 16.5 - bob, "382824")


def draw_rabbit(frame, wild=False):
    hop = -2 if frame else 0
    c = "ad8664" if wild else "fff8ea"
    hi = "d1ad88" if wild else "ffffff"
    sh = "7d5d44" if wild else "dfd0ba"
    ear_in = "c98c79" if wild else "f7b5b5"
    # big fluffy cotton tail
    ell(13, 26 + hop, 3.6, 3.4, "f5ede0" if not wild else "ded2be", out=None, hi="ffffff")
    # hunched cute body
    ell(21, 26 + hop, 8.2, 6.2, c, out=None, hi=hi, sh=sh)
    # thumper hind foot
    ell(18, 32 + (hop if frame else 0), 4.8, 2.4, sh, out=None, hi=c)
    # tiny front paw
    ell(28, 32 + (hop if frame else 0), 2.6, 1.8, c, out=None)
    # round cheek head
    ell(28.5, 21 + hop, 5.8, 5.2, c, out=None, hi=hi, sh=sh)
    # tall expressive ears
    for ex, tilt in ((25.5, -2), (29.5, 1)):
        ell(ex + tilt * 0.5, 11.5 + hop, 2.2, 5.8, c, out=None, hi=hi, sh=sh)
        ell(ex + tilt * 0.5, 12.2 + hop, 1.1, 3.8, ear_in, out=None)
    eye(30.5, 19.5 + hop)
    px(33.5, 21.8 + hop, "f28a8a")
    px(28.5, 23 + hop, "f7b2a6")


# ==================== 4. 伙伴 (dog, cat, badger) ====================

def draw_dog(frame):
    s = 2 if frame else 0
    bob = frame
    c = "cc7a38"
    hi = "eb9f5b"
    sh = "965122"
    chest = "fae4c0"
    q_leg(14, 25, 12 + s, 35, 3, c, "fae4c0", far=True)
    q_leg(27, 25, 28 - s, 35, 3, c, "fae4c0", far=True)
    # happy wagging plume tail
    tw = -3 if frame else 0
    seg(11, 21 - bob, 5, 13 + tw, 3, c, out=None)
    seg(9, 19 - bob, 6, 13 + tw, 1, chest, out=None)
    # body + cream chest
    ell(21, 23 - bob, 10.2, 5.8, c, out=None, hi=hi, sh=sh)
    ell(28, 23 - bob, 4.4, 4.4, chest, out=None, hi="fff8eb")
    q_leg(16, 26, 15 - s, 36, 3, c, "fae4c0")
    q_leg(29, 26, 29 + s, 36, 3, c, "fae4c0")
    # red collar
    rect(28, 19 - bob, 6, 2, "db3e35")
    px(31, 21 - bob, "ffd75e")
    # head + floppy dark ear + snout + friendly eye
    ell(32.5, 16 - bob, 5.8, 5.2, c, out=None, hi=hi, sh=sh)
    ell(29, 17 - bob, 2.5, 4.2, "6b3b22", out=None)
    ell(37.5, 17.8 - bob, 3.2, 2.4, chest, out=None, hi="fffaf0")
    rect(39, 16.5 - bob, 2, 2, INK)
    eye(33.5, 14.5 - bob)


def draw_cat(frame):
    s = 2 if frame else 0
    bob = frame
    c = "ed9d42"
    hi = "ffc670"
    sh = "bf7327"
    st = "8f4919"
    # long graceful upright tail
    sw = 2 if frame else -1
    P.draw.line((13, 24 - bob, 8, 19 - bob, 9 + sw, 11 - bob, 12 + sw, 9 - bob), fill="#" + c, width=3)
    px(9 + sw, 12 - bob, st)
    px(8, 17 - bob, st)
    q_leg(15, 27, 14 + s, 35, 2, c, "fff0d9", far=True)
    q_leg(26, 27, 27 - s, 35, 2, c, "fff0d9", far=True)
    # compact tabby body + cream belly + tabby stripes
    ell(21, 25.5 - bob, 8.8, 5.2, c, out=None, hi=hi, sh=sh)
    ell(21, 28.5 - bob, 6.2, 2.0, "fff1d6", out=None)
    for sx in (16, 20, 24):
        rect(sx, 21 - bob, 2, 4, st)
    q_leg(17, 28, 16 - s, 36, 2, c, "fff0d9")
    q_leg(28, 28, 28 + s, 36, 2, c, "fff0d9")
    # round cute head + pointed tabby ears + whiskers
    ell(30.5, 19 - bob, 5.8, 5.0, c, out=None, hi=hi, sh=sh)
    for ex in (26, 32.5):
        pgon([(ex, 16 - bob), (ex + 1.5, 10.5 - bob), (ex + 4, 15.5 - bob)], c, out=None)
        px(ex + 1.5, 13 - bob, "f5aba6")
    # forehead M-stripe
    px(29, 15.5 - bob, st)
    px(31, 15 - bob, st)
    px(33, 15.5 - bob, st)
    # emerald cat eyes & pink nose
    rect(29, 18.5 - bob, 2, 2, "4ea854")
    px(30, 18.5 - bob, INK)
    px(29, 18.5 - bob, "f7fff0")
    rect(33, 18.5 - bob, 2, 2, "4ea854")
    px(34, 18.5 - bob, INK)
    px(32.5, 20.8 - bob, "eb8181")


def draw_badger(frame):
    s = 2 if frame else 0
    bob = frame
    body = "666163"
    hi = "8f8a8c"
    dark = "3b3438"
    q_leg(14, 28, 13 + s, 35, 3, dark, "292226", far=True)
    q_leg(26, 28, 27 - s, 35, 3, dark, "292226", far=True)
    ell(21, 26 - bob, 10.2, 5.8, body, out=None, hi=hi, sh=dark)
    ell(21, 29 - bob, 8.8, 2.8, dark, out=None)
    q_leg(16, 28, 15 - s, 36, 3, dark, "292226")
    q_leg(28, 28, 28 + s, 36, 3, dark, "292226")
    # head with iconic black-and-white mask stripes
    ell(31, 23 - bob, 5.8, 4.6, "f7f2eb", out=None, hi="ffffff", sh="d6cec3")
    rect(27, 20 - bob, 9, 2, dark)
    rect(28, 22 - bob, 6, 3, dark)
    ell(28.5, 19 - bob, 1.8, 1.5, dark, out=None)
    ell(35, 19 - bob, 1.8, 1.5, dark, out=None)
    ell(36.5, 24.5 - bob, 2.4, 1.8, "f7f2eb", out=None)
    px(38.5, 24.5 - bob, INK)
    eye(32.5, 22.5 - bob, glint="fffdf0")


# ==================== 5. 坐骑 (ox, horse) 与大型野兽 (bison, wolf, deer, oak_boar, wild_goat) ====================

def draw_ox(frame):
    s = 2 if frame else 0
    bob = frame
    c = "ad6438"
    hi = "cf8656"
    sh = "7d4324"
    q_leg(13, 25, 12 + s, 35, 4, c, "382824", far=True)
    q_leg(27, 25, 29 - s, 35, 4, c, "382824", far=True)
    seg(9, 21 - bob, 5, 28 + frame, 2, "59321c", out=None)
    ell(4.5, 29 + frame, 2, 2.5, "4a2818", out=None)
    ell(20, 22 - bob, 12.6, 8.2, c, out=None, hi=hi, sh=sh)
    ell(28, 18 - bob, 6.6, 6.2, c, out=None, hi=hi, sh=sh)
    q_leg(15, 26, 14 - s, 36, 4, c, "382824")
    q_leg(29, 26, 28 + s, 36, 4, c, "382824")
    # sturdy head + golden curved horns + brass nose ring
    ell(34, 19 - bob, 6.2, 5.6, c, out=None, hi=hi, sh=sh)
    P.draw.line((31, 14 - bob, 29, 8 - bob, 32, 6 - bob), fill="#f5d58c", width=3)
    P.draw.line((36, 14 - bob, 39, 8 - bob, 37, 6 - bob), fill="#f5d58c", width=3)
    ell(38.5, 21.8 - bob, 3.8, 2.6, "c99272", out=None, hi="e0ad8d")
    P.draw.arc((38, 22 - bob, 43, 27 - bob), 0, 360, fill="#f2ca52", width=1)
    eye(33.5, 17.5 - bob)


def draw_horse(frame):
    s = 3 if frame else 0
    bob = frame
    c = "c26f3c"
    hi = "e3925c"
    sh = "8f4b26"
    mane = "4d2b1f"
    q_leg(13, 24, 11 + s, 35, 3, c, "362622", far=True)
    q_leg(26, 24, 28 - s, 35, 3, c, "362622", far=True)
    # flowing tail
    pgon([(11, 20 - bob), (4, 22 - bob), (2, 30 + frame), (6, 28 + frame), (10, 22 - bob)], mane, out=None)
    # sleek equine body + muscular chest
    ell(20, 21.5 - bob, 11.4, 6.4, c, out=None, hi=hi, sh=sh)
    ell(27, 20 - bob, 5.6, 5.6, c, out=None, hi=hi, sh=sh)
    q_leg(15, 25, 14 - s, 36, 3, c, "362622")
    q_leg(28, 25, 27 + s, 36, 3, c, "362622")
    # white socks
    rect(13 - s, 32, 3, 2, "f7ecdc")
    rect(26 + s, 32, 3, 2, "f7ecdc")
    # arched neck + flowing mane
    pgon([(26, 21 - bob), (30, 8 - bob), (35, 10 - bob), (32, 22 - bob)], c, out=None)
    pgon([(25, 19 - bob), (27, 10 - bob), (30, 7 - bob), (31, 13 - bob), (28, 20 - bob)], mane, out=None)
    # noble head + blaze + pointed ears
    ell(35, 11 - bob, 5.2, 4.0, c, out=None, hi=hi, sh=sh)
    ell(39.5, 13 - bob, 3.4, 2.5, shade(c, 0.92), out=None, sh=sh)
    rect(37.5, 10.5 - bob, 3, 1, "f7ecdc")
    pgon([(32, 8 - bob), (33, 2.5 - bob), (35.5, 7.5 - bob)], c, out=None)
    eye(34.5, 9.5 - bob)


def draw_bison(frame):
    s = 2 if frame else 0
    bob = frame
    c = "693c32"
    hi = "8f5948"
    sh = "452520"
    mane = "3d231f"
    q_leg(13, 25, 12 + s, 35, 4, sh, "291b18", far=True)
    q_leg(27, 25, 28 - s, 35, 4, sh, "291b18", far=True)
    seg(9, 22 - bob, 5, 28 + frame, 2, mane, out=None)
    # big shaggy hump & flank
    ell(18, 23 - bob, 10.0, 6.8, c, out=None, hi=hi, sh=sh)
    ell(26, 18.5 - bob, 9.0, 8.6, mane, out=None, hi="59352f", sh="291714")
    q_leg(15, 26, 14 - s, 36, 4, sh, "291b18")
    q_leg(29, 26, 28 + s, 36, 4, mane, "291b18")
    # massive lowered head + thick cream horns
    ell(34.5, 21.5 - bob, 5.8, 5.6, mane, out=None, hi="5c362e")
    P.draw.line((32, 16 - bob, 30, 11 - bob, 33, 9 - bob), fill="#e8cfa0", width=2)
    P.draw.line((37, 16 - bob, 39, 11 - bob, 36, 9 - bob), fill="#e8cfa0", width=2)
    ell(39, 23.5 - bob, 2.8, 2.2, "785249", out=None)
    eye(35.5, 20 - bob, col="ffcc66", glint="fff7d6")


def draw_wolf(frame):
    s = 3 if frame else 0
    bob = frame
    c = "717a8f"
    hi = "9aa4ba"
    sh = "495061"
    belly = "cbd2e0"
    q_leg(14, 24, 12 + s, 35, 3, c, "3c414f", far=True)
    q_leg(27, 24, 29 - s, 35, 3, c, "3c414f", far=True)
    # bushy sweeping tail
    pgon([(13, 21 - bob), (5, 19 - bob), (3, 25 + frame), (8, 26 + frame), (14, 23 - bob)], sh, out=None)
    pgon([(12, 22 - bob), (6, 21 - bob), (5, 24 + frame)], belly, out=None)
    # sleek body + ruffled shoulder mane
    ell(21, 22 - bob, 10.6, 5.8, c, out=None, hi=hi, sh=sh)
    ell(28, 20 - bob, 5.4, 5.2, belly, out=None, hi="eef2fa", sh=c)
    q_leg(16, 25, 15 - s, 36, 3, c, "3c414f")
    q_leg(29, 25, 28 + s, 36, 3, c, "3c414f")
    # wolf head + pointed ears + muzzle + amber eye
    ell(33, 15.5 - bob, 5.4, 4.6, c, out=None, hi=hi, sh=sh)
    pgon([(29, 13 - bob), (29, 6.5 - bob), (33, 11.5 - bob)], c, out=None)
    pgon([(34, 12 - bob), (35.5, 6 - bob), (38, 12 - bob)], c, out=None)
    ell(38.5, 16.5 - bob, 3.6, 2.2, belly, out=None, hi="f0f4fc")
    rect(40.5, 15 - bob, 2, 2, INK)
    rect(34.5, 14 - bob, 2, 2, "ffd152")
    px(35.5, 14 - bob, INK)


def draw_deer(frame):
    s = 3 if frame else 0
    bob = frame
    c = "d98041"
    hi = "f2a463"
    sh = "9e5224"
    belly = "f7e4c6"
    q_leg(15, 24, 13 + s, 35, 2, c, "3d2820", far=True)
    q_leg(26, 24, 28 - s, 35, 2, c, "3d2820", far=True)
    # white bobtail
    ell(11, 20 - bob, 2.6, 2.2, "fff6e6", out=None)
    ell(21, 21.5 - bob, 10.0, 5.4, c, out=None, hi=hi, sh=sh)
    ell(21, 24.5 - bob, 7.2, 2.2, belly, out=None)
    # classic white fawn spots
    for fx, fy in ((15, 19), (19, 20), (22, 18.5), (17.5, 22), (24.5, 21)):
        rect(fx, fy - bob, 2, 2, "fff2d6")
    q_leg(17, 25, 16 - s, 36, 2, c, "3d2820")
    q_leg(27, 25, 27 + s, 36, 2, c, "3d2820")
    # slender neck + head + branching antlers
    pgon([(27, 20 - bob), (30, 11 - bob), (34, 12 - bob), (31, 21 - bob)], c, out=None)
    ell(34.5, 12 - bob, 4.6, 3.8, c, out=None, hi=hi, sh=sh)
    ell(38.5, 13.5 - bob, 2.6, 1.8, belly, out=None)
    px(40.5, 12.8 - bob, INK)
    # branching antlers
    ant = "edd4a1"
    for ax, dir_s in ((31, -1), (34.5, 1)):
        P.draw.line((ax, 9 - bob, ax + dir_s * 3, 4 - bob, ax + dir_s * 6, 2 - bob), fill="#" + ant, width=2)
        P.draw.line((ax + dir_s * 2, 6 - bob, ax + dir_s * 1, 2 - bob), fill="#" + ant, width=1)
    eye(35, 11 - bob)


def draw_boar(frame):
    s = 2 if frame else 0
    bob = frame
    c = "7a4235"
    hi = "a3614d"
    sh = "4d2720"
    bristle = "3b1f1c"
    q_leg(14, 25, 13 + s, 35, 3, sh, "291918", far=True)
    q_leg(27, 25, 28 - s, 35, 3, sh, "291918", far=True)
    seg(10, 22 - bob, 6, 26 + frame, 2, bristle, out=None)
    ell(21, 23 - bob, 11.4, 7.6, c, out=None, hi=hi, sh=sh)
    # spiky ridge crest along back
    for k in range(5):
        pgon([(14 + k * 4, 16 - bob), (16 + k * 4, 12 - bob), (18 + k * 4, 16 - bob)], bristle, out=None)
    q_leg(16, 26, 15 - s, 36, 3, c, "291918")
    q_leg(29, 26, 29 + s, 36, 3, c, "291918")
    ell(33, 21 - bob, 6.2, 5.4, c, out=None, hi=hi, sh=sh)
    ell(39, 22.5 - bob, 3.2, 2.4, "a8695e", out=None, hi="c9877b")
    # menacing curved white tusks
    pgon([(36, 24 - bob), (42, 20 - bob), (39, 25 - bob)], "fff5e0", out=None)
    px(41, 20 - bob, "ffffff")
    rect(34, 18.5 - bob, 2, 2, "ff8052")
    px(34, 18.5 - bob, "fff3cf")


# ==================== 6. 昆虫、节肢与幽影蝠 ====================

def draw_bee(frame):
    bob = -2 if frame else 0
    # translucent fluttering wings
    wy = 12 if frame else 16
    for side in (-1, 1):
        ell(24 + side * 7, wy + bob, 6.8, 4.2, "d9f5f0", out=None, hi="ffffff", sh="9ec9c4")
    # plump golden-and-dark striped body
    ell(24, 24 + bob, 9.8, 6.6, "f7bf3b", out=None, hi="ffe57a", sh="cc8d1f")
    for sx in (18, 23, 28):
        rect(sx, 18 + bob, 3, 12, "33222b")
    # fuzzy dark head + antennae + stinger
    ell(33, 22 + bob, 4.8, 4.5, "3d2833", out=None, hi="634454")
    pgon([(14, 24 + bob), (9, 26 + bob), (14, 26 + bob)], "2b1c24", out=None)
    P.draw.line((34, 18 + bob, 37, 13 + bob), fill="#2b1c24", width=1)
    P.draw.line((36, 18 + bob, 40, 14 + bob), fill="#2b1c24", width=1)
    eye(34, 21 + bob, col="ffe58f", glint="ffffff")


def draw_spider(frame):
    lift = -2 if frame else 1
    leg_c = "42284a"
    for side in (-1, 1):
        for k, (ox, oy) in enumerate(((-6, -4), (-9, 0), (-7, 5))):
            up = lift if k % 2 else -lift
            P.draw.line((24 + side * 5, 22, 24 + side * 12, 16 + oy + up, 24 + side * (17 + k), 28 + oy), fill="#" + leg_c, width=2)
    ell(18, 22, 7.6, 6.8, "6e3f78", out=None, hi="9e68a8", sh="47264f")
    # crimson hourglass marking
    pgon([(16, 19), (20, 19), (18, 22), (20, 25), (16, 25), (18, 22)], "e63946", out=None)
    ell(29, 22, 5.2, 4.8, "4d2a57", out=None, hi="734382", sh="331a3b")
    for ex in (28, 31):
        rect(ex, 20, 2, 2, "ff5252")
        px(ex, 20, "ffebee")
    px(32, 24, "e8fae8")
    px(30, 24, "e8fae8")


def draw_beetle(frame):
    lift = -1 if frame else 1
    for side in (-1, 1):
        for k in range(3):
            P.draw.line((24 + side * 6, 22 + k * 2, 24 + side * (13 + k), 20 + k * 3 + (lift if k % 2 else -lift),
                         24 + side * (15 + k), 28 + k * 2), fill="#1b4d4a", width=2)
    # iridescent glowing crystal elytra shell
    ell(22, 22, 9.8, 7.2, "20bfa9", out=None, hi="7efce8", sh="107a6d")
    P.draw.line((13, 22, 30, 22), fill="#0e544d", width=1)
    # glowing cyan runes
    for gx, gy in ((17, 19), (22, 18), (26, 20), (19, 24), (24, 25)):
        rect(gx, gy, 2, 2, "d9fff5")
    # bronze head + little curved pincer horns
    ell(32, 22, 4.4, 3.8, "2a5c5c", out=None, hi="489999")
    P.draw.line((35, 20, 40, 17), fill="#d4ffe8", width=2)
    P.draw.line((35, 24, 40, 27), fill="#d4ffe8", width=2)
    eye(33, 20.5, col="fff59d", glint="ffffff")


def draw_crab(frame):
    bob = frame
    rock = "767387"
    hi = "9f9db5"
    sh = "4d495e"
    for side in (-1, 1):
        for k in range(2):
            P.draw.line((24 + side * 8, 25 - bob, 24 + side * (15 + k * 2), 28 + k * 2 - bob,
                         24 + side * (17 + k * 2), 34), fill="#4a4659", width=2)
    # oversized asymmetrical rocky pincers
    for side, ox, oy in ((-1, 10, 15 + bob), (1, 38, 16 - bob)):
        P.draw.line((24 + side * 8, 22, ox, oy + 4), fill="#6b5c6e", width=3)
        ell(ox, oy, 4.8, 4.2, "c95240", out=None, hi="f07f67", sh="8a3228")
        pgon([(ox - side * 2, oy - 3), (ox + side * 3, oy - 7), (ox + side * 4, oy - 1)], "38202d", out=None)
    # chunky iron-vein armored carapace
    pgon([(13, 25 - bob), (17, 15 - bob), (24, 13 - bob), (31, 15 - bob), (35, 25 - bob), (24, 29 - bob)], rock, out=None)
    pgon([(17, 16 - bob), (24, 14 - bob), (29, 17 - bob), (23, 20 - bob)], hi, out=None)
    # glinting ore crystal embedded in shell
    pgon([(22, 16 - bob), (26, 15 - bob), (25, 20 - bob), (21, 19 - bob)], "e6b375", out=None)
    px(23, 16 - bob, "fff2cc")
    for ex in (19.5, 26.5):
        rect(ex, 22 - bob, 2, 2, "ffbe3b")
        px(ex, 22 - bob, "fffdf0")


def draw_bat(frame):
    # frame 0: wide soaring upstroke; frame 1: dramatic swooping downstroke
    bob = -1 if frame else 0
    mem = "5c3c73"
    mem_hi = "855aa3"
    bone = "2f1f3d"
    body = "473059"
    for side in (-1, 1):
        cx = 24
        if frame == 0:
            pts = [(cx + side * 5, 19 + bob), (cx + side * 14, 10 + bob), (cx + side * 22, 12 + bob),
                   (cx + side * 18, 22 + bob), (cx + side * 13, 19 + bob), (cx + side * 9, 25 + bob), (cx + side * 5, 24 + bob)]
            P.draw.polygon(pts, fill="#" + mem)
            P.draw.line((cx + side * 5, 19 + bob, cx + side * 14, 10 + bob, cx + side * 22, 12 + bob), fill="#" + mem_hi, width=2)
        else:
            pts = [(cx + side * 5, 20 + bob), (cx + side * 13, 24 + bob), (cx + side * 21, 30 + bob),
                   (cx + side * 15, 31 + bob), (cx + side * 11, 27 + bob), (cx + side * 6, 26 + bob)]
            P.draw.polygon(pts, fill="#" + mem)
            P.draw.line((cx + side * 5, 20 + bob, cx + side * 13, 24 + bob, cx + side * 21, 30 + bob), fill="#" + mem_hi, width=2)
    # furry body + pointy bat ears
    ell(24, 21 + bob, 6.2, 6.4, body, out=None, hi=mem_hi, sh=bone)
    for side in (-1, 1):
        pgon([(24 + side * 2, 16 + bob), (24 + side * 7, 8 + bob), (24 + side * 6, 17 + bob)], body, out=None)
        pgon([(24 + side * 3, 15 + bob), (24 + side * 5.8, 10.5 + bob), (24 + side * 5.2, 15.5 + bob)], "a8618a", out=None)
    # glowing amber eyes & tiny white fangs
    for ex in (20.5, 25.5):
        rect(ex, 19 + bob, 2, 2, "ffcc4d")
        px(ex, 19 + bob, "fffdf0")
    px(22, 23 + bob, "ffffff")
    px(25, 23 + bob, "ffffff")


DRAWERS = {
    "hen": lambda f: draw_chicken(f, False),
    "silkie": lambda f: draw_chicken(f, True),
    "duck": draw_duck,
    "goose": draw_goose,
    "pheasant": draw_pheasant,
    "owl": draw_owl,
    "falcon": draw_falcon,
    "cow": draw_cow,
    "sheep": draw_sheep,
    "pig": draw_pig,
    "goat": lambda f: draw_goat(f, False),
    "wild_goat": lambda f: draw_goat(f, True),
    "bunny": lambda f: draw_rabbit(f, False),
    "wild_rabbit": lambda f: draw_rabbit(f, True),
    "dog": draw_dog,
    "cat": draw_cat,
    "badger": draw_badger,
    "ox": draw_ox,
    "horse": draw_horse,
    "bison": draw_bison,
    "wolf": draw_wolf,
    "deer": draw_deer,
    "oak_boar": draw_boar,
    "bee": draw_bee,
    "spider": draw_spider,
    "beetle": draw_beetle,
    "crab": draw_crab,
    "bat": draw_bat,
}


def build_all_animals():
    for aid, fn in DRAWERS.items():
        for frame in (0, 1):
            img = P.new(aid + str(frame), 48, 40)
            fn(frame)
            auto_outline(img, OUT)
