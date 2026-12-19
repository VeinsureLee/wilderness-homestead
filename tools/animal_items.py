"""100% bespoke, unmistakable 24x24 pixel-art icons for all 95 non-building pasture items."""
import pixel_art as P
from animal_sprites import OUT, INK, ell, rect, px, pgon, auto_outline, shade


def _egg(base, hi, sh, size=(6.5, 8.2), speckles=None, stripe=None):
    rx, ry = size
    ell(12, 12.5, rx, ry, base, out=None, sh=sh)
    # slightly tapered egg top highlight
    ell(12, 9.5, rx * 0.72, ry * 0.56, base, out=None, hi=hi, sh=base)
    if stripe:
        rect(12 - int(rx) + 1, 13, int(rx * 2) - 2, 2, stripe)
    if speckles:
        for sx, sy in speckles:
            px(sx, sy, sh)
            if sx < 13:
                px(sx + 1, sy, shade(sh, 0.85))
    rect(9, 7, 2, 3, "ffffff")


def _hide(base, hi, sh, spots=None, fur_rim=None):
    # iconic stretched animal pelt silhouette (4 corners + curved sides)
    pts = [(6, 5), (12, 7), (18, 5), (20, 8), (17, 12), (20, 17), (17, 19), (12, 17), (7, 19), (4, 17), (7, 12), (4, 8)]
    pgon(pts, base, out=None)
    pgon([(7, 7), (12, 8), (17, 7), (16, 12), (17, 17), (12, 16), (7, 17), (8, 12)], hi, out=None)
    if fur_rim:
        for x in (6, 9, 12, 15, 18):
            px(x, 5, fur_rim)
            px(x, 19, fur_rim)
    if spots:
        sc, coords = spots
        for sx, sy in coords:
            rect(sx, sy, 2, 2, sc)
    P.draw.line((12, 8, 12, 16), fill="#" + sh, width=1)


def _bowl(col="b87849", rim="e0a66b", cy=14):
    ell(12, cy + 2, 8.2, 4.6, shade(col, 0.78), out=None, sh=shade(col, 0.58))
    rect(4, cy - 2, 16, 4, col)
    ell(12, cy - 2, 8.5, 3.2, rim, out=None, hi=shade(rim, 1.15), sh=col)
    ell(12, cy - 2, 7.0, 2.2, "3d2824", out=None)


def _plate(base="edf2f7", rim="cbd5e0", cy=15):
    ell(12, cy + 1, 9.2, 4.5, rim, out=None, sh="94a3b8")
    ell(12, cy - 0.5, 8.2, 3.4, base, out=None, hi="ffffff", sh=rim)


def _steak(base, hi, sh, fat=None, bone=False):
    pgon([(4, 14), (7, 8), (15, 6), (20, 10), (19, 16), (12, 19), (5, 18)], base, out=None)
    pgon([(6, 13), (8, 9), (14, 8), (18, 11), (16, 15), (10, 16)], hi, out=None)
    if fat:
        P.draw.line((7, 13, 12, 11, 17, 13), fill="#" + fat, width=2)
    if bone:
        ell(9, 13, 2.4, 2.0, "fff6e0", out=None)
        px(9, 13, sh)


def _spear(tip_c, tip_hi, shaft="8c5a32", gem=None):
    P.draw.line((4, 20, 16, 8), fill="#" + shaft, width=3)
    P.draw.line((4, 20, 16, 8), fill="#bf8856", width=1)
    rect(13, 8, 3, 3, "d9a94e")
    pgon([(14, 7), (21, 3), (17, 10)], tip_c, out=None)
    pgon([(15, 7), (20, 4), (17, 8)], tip_hi, out=None)
    if gem:
        px(19, 5, gem)
        px(19, 7, gem)


def draw_item(iid):
    # ---- Fertilizers ----
    if iid == "wet_dung":
        ell(12, 14, 8.5, 5.2, "4f6e5c", out=None, hi="77a189", sh="344a3d")
        ell(10, 13, 4.8, 3.2, "6e553d", out=None, hi="947556")
        ell(16, 15, 2.8, 1.8, "64b5f6", out=None, hi="e3f2fd")
        px(7, 11, "b3e5fc")
        px(13, 9, "81d4fa")
    elif iid == "cow_dung":
        ell(12, 16, 8.0, 3.6, "5c3c24", out=None, sh="3b2415")
        ell(12, 12.5, 6.2, 3.0, "6e482b", out=None, hi="916441")
        ell(12, 9.5, 3.8, 2.4, "805636", out=None, hi="a8764f")
        for sx in (9, 13, 16):
            P.draw.line((sx, 7, sx + (1 if sx % 2 else -1), 4), fill="#b5a38e", width=1)
    elif iid == "rich_fertilizer":
        # bursting burlap sack with lush emerald/gold sparkle
        pgon([(6, 9), (18, 9), (20, 19), (4, 19)], "b88c56", out=None)
        rect(6, 10, 12, 2, "8a6234")
        ell(12, 9, 5.5, 2.8, "3f8a4c", out=None, hi="72d46e")
        for sx, sy, c in ((9, 8, "ffe066"), (14, 7, "a5f08b"), (12, 5, "fff59d")):
            px(sx, sy, c)
        rect(11, 14, 2, 3, "61c45c")

    # ---- Feathers & Down ----
    elif iid == "feather":
        pgon([(5, 19), (11, 9), (19, 4), (17, 12), (9, 18)], "2f9e9e", out=None)
        pgon([(11, 9), (19, 4), (17, 10)], "e0523d", out=None)
        P.draw.line((4, 20, 18, 5), fill="#fff3cf", width=1)
        px(15, 7, "ffd75e")
    elif iid == "duck_down":
        for cx, cy, r, c in ((9, 13, 4.2, "a8c2bf"), (14, 12, 4.6, "dce8e6"), (12, 16, 4.2, "c2d6d4"), (11, 9, 3.8, "f0faf8")):
            ell(cx, cy, r, r - 0.5, c, out=None, hi="ffffff", sh="799996")
    elif iid == "goose_down":
        for cx, cy, r in ((9, 13, 4.5), (15, 13, 4.5), (12, 9.5, 4.8), (12, 16, 4.2)):
            ell(cx, cy, r, r - 0.4, "fffaf0", out=None, hi="ffffff", sh="d6cdc0")
        px(14, 8, "ffe4a1")
        px(9, 11, "ffffff")

    # ---- Textiles & Soft ----
    elif iid == "wool":
        for cx, cy, r in ((9, 11, 4.2), (15, 11, 4.2), (9, 15, 4.0), (15, 15, 4.0), (12, 13, 4.8)):
            ell(cx, cy, r, r - 0.4, "fff5e0", out=None, hi="ffffff", sh="d4c2a3")
        rect(6, 12, 12, 2, "c95e4f")
        rect(11, 10, 2, 6, "e37866")
    elif iid == "fur":
        pgon([(6, 16), (8, 8), (12, 5), (16, 8), (18, 16), (12, 19)], "f7ebe1", out=None)
        ell(12, 13, 5.2, 4.8, "fffaf5", out=None, hi="ffffff", sh="decbc0")
        rect(10, 7, 4, 2, "f7b5b5")
    elif iid == "silk":
        # gleaming silver-lavender silk spool
        rect(6, 6, 12, 2, "9c6c46")
        rect(6, 17, 12, 2, "9c6c46")
        rect(8, 8, 8, 9, "e6dff7")
        for sy in (9, 11, 13, 15):
            rect(8, sy, 8, 1, "c2b2e6")
        rect(9, 8, 2, 9, "ffffff")

    # ---- Hides (5 totally distinct colors & markings!) ----
    elif iid == "hide":
        _hide("9e5a34", "c9804d", "69371e")
    elif iid == "pig_hide":
        _hide("f29d94", "ffc2ba", "bf6b63")
    elif iid == "goat_hide":
        _hide("e8d9bd", "fff6e3", "b5a282", spots=("b59e7d", ((9, 10), (14, 14))))
    elif iid == "wolf_hide":
        _hide("667085", "8d98b0", "3d4354", fur_rim="cbd2e0")
    elif iid == "deer_hide":
        _hide("cc783d", "eba063", "8f4b20", spots=("fff3d6", ((8, 9), (14, 10), (10, 14), (15, 15))))

    # ---- Horns, Tusks, Fangs, Bones, Antlers, Stings ----
    elif iid == "horn":
        P.draw.line((5, 18, 8, 12, 13, 7, 19, 6), fill="#d9b97c", width=5)
        P.draw.line((7, 17, 10, 12, 14, 8, 18, 6.5), fill="#fff0c9", width=2)
        for rx, ry in ((7, 15), (10, 11), (13, 8)):
            rect(rx, ry, 2, 1, "8c6e42")
    elif iid == "tusk":
        pgon([(5, 17), (10, 17), (17, 12), (20, 4), (15, 10), (9, 13)], "fff5e0", out=None)
        pgon([(5, 17), (9, 13), (10, 17)], "8a6246", out=None)
        px(19, 6, "ffffff")
    elif iid == "fang":
        pgon([(8, 5), (16, 5), (15, 11), (12, 20), (9, 11)], "fff8ed", out=None)
        pgon([(8, 5), (16, 5), (16, 8), (8, 8)], "e8d4bc", out=None)
        P.draw.line((10, 9, 12, 18), fill="#ffffff", width=1)
    elif iid == "bone":
        P.draw.line((7, 17, 17, 7), fill="#f5ede0", width=5)
        for cx, cy in ((6, 15), (8, 18), (16, 6), (18, 9)):
            ell(cx, cy, 2.4, 2.2, "f5ede0", out=None, hi="ffffff", sh="ccbda8")
    elif iid == "antler":
        P.draw.line((12, 20, 12, 12), fill="#c79e69", width=3)
        P.draw.line((12, 14, 6, 9, 4, 4), fill="#e3c18d", width=2)
        P.draw.line((12, 14, 18, 9, 20, 4), fill="#e3c18d", width=2)
        P.draw.line((8, 11, 9, 5), fill="#fff0cc", width=2)
        P.draw.line((16, 11, 15, 5), fill="#fff0cc", width=2)
    elif iid == "sting":
        pgon([(6, 18), (18, 5), (15, 12), (10, 18)], "3d2633", out=None)
        ell(7, 18, 3.0, 2.4, "f0b937", out=None)
        px(19, 4, "80ff72")
        px(17, 8, "4cd964")

    # ---- Bee & Monster Curios ----
    elif iid == "wax":
        pgon([(6, 9), (12, 5), (18, 9), (18, 16), (12, 20), (6, 16)], "f5c13b", out=None)
        for hx, hy in ((10, 10), (14, 10), (12, 13), (10, 15), (14, 15)):
            rect(hx, hy, 2, 2, "c48416")
        px(9, 8, "fff2a8")
    elif iid == "queen":
        ell(12, 14, 6.2, 4.8, "f7bf3b", out=None, hi="ffe57a", sh="bf8019")
        for sx in (9, 13):
            rect(sx, 10, 2, 8, "33202d")
        ell(8, 9, 4.0, 2.6, "e3f5f2", out=None)
        ell(16, 9, 4.0, 2.6, "e3f5f2", out=None)
        # tiny golden crown!
        pgon([(9, 7), (10, 4), (12, 6), (14, 4), (15, 7)], "ffe066", out=None)
    elif iid == "venom":
        rect(10, 4, 4, 3, "a67246")
        rect(9, 7, 6, 2, "cfe8e4")
        ell(12, 14, 6.0, 6.2, "d9f5f0", out=None, hi="ffffff", sh="91c4ba")
        ell(12, 15.5, 4.8, 4.5, "59d94e", out=None, hi="b3ff8a", sh="2a8a2b")
        px(9, 12, "ffffff")
    elif iid == "glow_dust":
        pgon([(7, 10), (17, 10), (19, 19), (5, 19)], "47697a", out=None)
        ell(12, 10, 5.2, 3.0, "66ffea", out=None, hi="e6fffc")
        for sx, sy in ((8, 6), (15, 5), (12, 4), (17, 8)):
            px(sx, sy, "d6fff9")
    elif iid == "carapace":
        ell(12, 12.5, 7.2, 7.6, "1da894", out=None, hi="7affea", sh="0f5c52")
        P.draw.line((12, 5, 12, 20), fill="#0d4a44", width=1)
        for gx, gy in ((8, 10), (15, 10), (9, 15), (14, 15)):
            px(gx, gy, "d9fff8")
    elif iid == "rock_shell":
        pgon([(5, 16), (7, 8), (13, 5), (19, 9), (18, 17), (11, 20)], "726e82", out=None)
        pgon([(8, 10), (13, 7), (17, 10), (12, 14)], "a6a2ba", out=None)
        rect(11, 11, 4, 3, "e6a965")
        px(12, 11, "fff2cc")
    elif iid == "shadow":
        pgon([(6, 17), (5, 11), (10, 5), (15, 4), (19, 10), (17, 18), (11, 20)], "38204d", out=None)
        ell(12, 12.5, 5.6, 5.6, "61308a", out=None, hi="b469f0", sh="221033")
        rect(10, 11, 2, 2, "ffd966")
        rect(14, 11, 2, 2, "ffd966")
    elif iid == "bat_wing":
        pgon([(4, 16), (8, 7), (19, 5), (16, 15), (12, 13), (9, 18)], "643c80", out=None)
        P.draw.line((4, 16, 8, 7, 19, 5), fill="#9b6cbf", width=2)
        P.draw.line((8, 7, 12, 13), fill="#331d45", width=1)
        P.draw.line((8, 7, 16, 15), fill="#331d45", width=1)
    elif iid == "worm":
        P.draw.line((5, 16, 7, 11, 12, 14, 16, 9, 19, 13), fill="#eb8a99", width=4)
        for sx, sy in ((8, 12), (12, 14), (15, 11)):
            px(sx, sy, "b55b6c")
        px(19, 12, "ffc4cd")

    # ---- Pantry & Misc ----
    elif iid == "sugar":
        pgon([(5, 18), (9, 8), (15, 8), (19, 18)], "eef5fa", out=None)
        pgon([(10, 9), (14, 9), (16, 16), (8, 16)], "ffffff", out=None)
        rect(4, 18, 16, 2, "cbd9e6")
        px(10, 12, "d9f0ff")
        px(14, 14, "d9f0ff")
    elif iid == "salt_block":
        pgon([(5, 9), (12, 6), (19, 9), (19, 16), (12, 19), (5, 16)], "dcebf2", out=None)
        pgon([(5, 9), (12, 6), (19, 9), (12, 12)], "ffffff", out=None)
        pgon([(12, 12), (19, 9), (19, 16), (12, 19)], "b8d1de", out=None)
        px(8, 13, "eef9ff")
    elif iid == "spoiled":
        ell(12, 16, 7.6, 4.2, "5f6b47", out=None, hi="829164", sh="3d452e")
        ell(10, 13, 4.2, 3.2, "6e5547", out=None, sh="47352b")
        ell(15, 14, 3.2, 2.6, "4c5c3d", out=None)
        for sx in (9, 13, 16):
            P.draw.line((sx, 10, sx + (1 if sx % 2 else -1), 5), fill="#b866d6", width=1)

    # ---- Wild Eggs & Live Babies ----
    elif iid == "owl_egg":
        _egg("c99e75", "ebd0b0", "8c623d", speckles=((10, 11), (14, 12), (11, 15), (15, 16)))
    elif iid == "falcon_egg":
        _egg("7897bf", "b8d4f5", "455f82", stripe="dceaff", speckles=((11, 10), (14, 16)))
    elif iid == "wild_egg":
        _egg("e6ac7c", "ffd9b8", "a86a42", speckles=((9, 13), (14, 10), (13, 15)))
    elif iid == "water_egg":
        _egg("9ad9cc", "d9fff5", "5ba193", speckles=((11, 12), (15, 14)))
    elif iid == "live_bunny":
        ell(12, 15.5, 6.2, 5.2, "fff7ea", out=None, hi="ffffff", sh="d6c7b4")
        for ex in (9, 15):
            ell(ex, 8, 2.2, 4.8, "fff7ea", out=None, hi="ffffff", sh="d6c7b4")
            ell(ex, 8.5, 1.0, 3.0, "f5b0b5", out=None)
        rect(9, 14, 2, 2, INK)
        rect(13, 14, 2, 2, INK)
        px(12, 16, "f28a8a")
    elif iid == "piglet":
        ell(12, 14, 6.8, 5.8, "faa59c", out=None, hi="ffd0ca", sh="d4756e")
        pgon([(7, 10), (5, 5), (10, 8)], "d4756e", out=None)
        pgon([(17, 10), (19, 5), (14, 8)], "faa59c", out=None)
        ell(12, 16, 3.4, 2.4, "eb7f7f", out=None, hi="ffb3b3")
        px(11, 16, "66292e")
        px(13, 16, "66292e")
        rect(9, 12, 2, 2, INK)
        rect(14, 12, 2, 2, INK)

    # ---- Taming & Mount Gear ----
    elif iid == "lead":
        P.draw.arc((5, 5, 19, 18), 0, 360, fill="#c99b5d", width=3)
        P.draw.arc((8, 9, 17, 19), 0, 360, fill="#a37842", width=2)
        rect(16, 15, 4, 4, "d9aa64")
    elif iid == "bandage":
        rect(5, 7, 14, 10, "fff8eb")
        rect(5, 15, 14, 2, "d6c7b0")
        rect(11, 9, 2, 6, "e0423f")
        rect(9, 11, 6, 2, "e0423f")
        ell(18, 12, 2.2, 5.0, "e8dac3", out=None)
    elif iid == "whistle":
        P.draw.line((4, 5, 9, 10), fill="#c74238", width=2)
        ell(13, 14, 5.5, 5.0, "f2c94c", out=None, hi="fff2a8", sh="b3831b")
        rect(5, 10, 8, 5, "f2c94c")
        rect(6, 11, 6, 2, "fff2a8")
        rect(11, 13, 3, 2, "594012")
    elif iid == "ox_saddle":
        pgon([(5, 10), (19, 10), (20, 17), (4, 17)], "8f542d", out=None)
        rect(6, 11, 12, 3, "bd7b48")
        rect(5, 16, 14, 2, "376775")
        rect(10, 7, 4, 4, "a86d3b")
    elif iid == "horse_saddle":
        pgon([(4, 12), (8, 8), (12, 11), (16, 7), (20, 11), (18, 17), (6, 17)], "9e352e", out=None)
        rect(6, 15, 12, 2, "e9c46a")
        P.draw.line((12, 12, 12, 20), fill="#59351e", width=2)
        rect(10, 19, 4, 2, "d9dee3")
    elif iid == "falcon_saddle":
        pgon([(5, 11), (12, 8), (19, 11), (17, 17), (7, 17)], "526c9c", out=None)
        pgon([(4, 12), (8, 9), (7, 16)], "fff4dc", out=None)
        pgon([(20, 12), (16, 9), (17, 16)], "fff4dc", out=None)
        rect(10, 12, 4, 4, "e9c46a")
    elif iid == "icebag":
        rect(6, 8, 12, 11, "4fc3f7")
        rect(6, 8, 12, 3, "e1f5fe")
        rect(5, 11, 14, 2, "593722")
        # snowflake mark
        rect(11, 14, 2, 4, "e1f5fe")
        rect(10, 15, 4, 2, "e1f5fe")
    elif iid == "plow":
        P.draw.line((4, 11, 17, 13), fill="#9c6438", width=3)
        P.draw.line((8, 6, 11, 12), fill="#c78d56", width=2)
        pgon([(11, 12), (20, 12), (19, 19), (10, 19)], "9ea9b2", out=None)
        rect(12, 13, 6, 2, "e3ebf0")
    elif iid == "shoes":
        P.draw.arc((5, 5, 19, 19), 150, 30, fill="#b0bec5", width=4)
        P.draw.arc((6, 6, 18, 18), 150, 30, fill="#eceff1", width=2)
        for nx, ny in ((7, 10), (16, 10), (10, 6), (13, 6)):
            px(nx, ny, "37474f")
    elif iid == "harness":
        pgon([(3, 9), (10, 11), (10, 15), (4, 17)], "66d4cf", out=None)
        pgon([(21, 9), (14, 11), (14, 15), (20, 17)], "66d4cf", out=None)
        ell(12, 13, 4.0, 4.0, "e9c46a", out=None, hi="fff2a8", sh="a37a24")
        rect(11, 12, 2, 2, "33202d")

    # ---- Fats & Monster Meat ----
    elif iid == "lard":
        ell(12, 14.5, 6.8, 5.5, "cfd8dc", out=None, hi="ffffff", sh="90a4ae")
        ell(12, 9.5, 5.8, 2.8, "fffdf5", out=None, hi="ffffff", sh="e6dec8")
        rect(8, 13, 8, 2, "90a4ae")
    elif iid == "monster_meat":
        pgon([(4, 13), (8, 6), (16, 6), (20, 12), (17, 19), (8, 19)], "6e3063", out=None)
        pgon([(7, 12), (10, 8), (15, 9), (17, 14), (11, 16)], "9e4a8f", out=None)
        ell(11, 12, 2.5, 2.0, "3d1a38", out=None)
        px(15, 10, "e6d9e8")

    # ---- Eggs & Dairy ----
    elif iid == "egg":
        _egg("fff4dc", "ffffff", "d9c5a0", (6.0, 7.6))
    elif iid == "duck_egg":
        _egg("b8e0d8", "edfffb", "76ab9f", (6.4, 8.0))
    elif iid == "goose_egg":
        _egg("fffaf0", "ffffff", "cfc5b4", (7.4, 9.0))
    elif iid == "milk":
        rect(9, 4, 6, 3, "e05248")
        pgon([(9, 7), (15, 7), (17, 12), (17, 20), (7, 20), (7, 12)], "eaf4f7", out=None)
        rect(8, 10, 8, 9, "ffffff")
        rect(8, 12, 8, 3, "66a8e0")
    elif iid == "goat_milk":
        rect(9, 4, 6, 2, "b38554")
        ell(12, 14, 5.8, 6.2, "d9a973", out=None, hi="f2cf9e", sh="9c6c3d")
        rect(9, 6, 6, 4, "d9a973")
        rect(8, 12, 8, 3, "fff8eb")
        px(11, 13, "6aa696")

    # ---- Truffle & Honey ----
    elif iid == "truffle":
        ell(12, 13, 6.8, 6.0, "4d3228", out=None, hi="7d5646", sh="2e1d18")
        for tx, ty in ((8, 11), (13, 9), (15, 14), (10, 16), (12, 13)):
            ell(tx, ty, 1.8, 1.4, "694739", out=None, hi="946956")
    elif iid == "honey":
        ell(12, 14.5, 6.2, 5.6, "f5ad27", out=None, hi="ffe066", sh="b56d0f")
        rect(7, 6, 10, 3, "e8dcc8")
        rect(8, 5, 8, 2, "d94e41")
        # dripping golden honey
        rect(9, 9, 2, 4, "ffd43b")
        rect(14, 9, 2, 3, "ffd43b")

    # ---- Raw & Processed Meats ----
    elif iid == "poultry":
        # plump chicken drumstick!
        P.draw.line((5, 18, 11, 13), fill="#f5ede0", width=4)
        ell(4.5, 17, 2.0, 2.0, "fff6e6", out=None)
        ell(5.5, 19.5, 2.0, 2.0, "f0e2c9", out=None)
        ell(14.5, 10.5, 5.8, 5.0, "f0a5a5", out=None, hi="ffd6d6", sh="bf6c6c")
    elif iid == "rabbit_meat":
        ell(12, 13, 6.5, 4.4, "f7c6c6", out=None, hi="ffebeb", sh="cf8e8e")
        ell(10, 12, 3.2, 2.0, "fff0f0", out=None)
        px(15, 14, "e0a2a2")
    elif iid == "beef":
        _steak("b82e35", "e05259", "731920", fat="ffdcdc", bone=True)
    elif iid == "pork":
        _steak("ed8c8c", "ffbdbd", "bd5959", fat="fff2e0", bone=False)
        rect(6, 14, 12, 2, "fff5e6")
    elif iid == "mutton":
        _steak("9e2f38", "cf515a", "631a21", fat="fff0d9", bone=True)
        P.draw.line((8, 18, 6, 21), fill="#fff5e0", width=2)
    elif iid == "venison":
        _steak("7d222f", "ad3947", "4d111a", fat="e8b3ba", bone=False)
    elif iid == "crab_meat":
        # bright red-orange crab claw + pearly white meat!
        ell(10, 14, 5.5, 4.0, "fff8f0", out=None, hi="ffffff", sh="d9cfc5")
        pgon([(13, 12), (17, 6), (21, 9), (19, 15), (14, 15)], "e34f3b", out=None)
        px(17, 8, "ff9885")
        px(19, 11, "fff8f0")

    # ---- Dairy Processed & Jerky ----
    elif iid == "butter":
        _plate("dce8ed", "9eb3bd", 15)
        pgon([(6, 11), (15, 8), (19, 11), (19, 16), (10, 18), (6, 15)], "ffd952", out=None)
        pgon([(6, 11), (15, 8), (19, 11), (10, 14)], "fff2a3", out=None)
        rect(11, 13, 7, 2, "e6b422")
    elif iid == "cheese":
        pgon([(4, 15), (16, 6), (20, 11), (20, 18), (4, 18)], "f5c13b", out=None)
        pgon([(4, 15), (16, 6), (20, 11)], "ffe484", out=None)
        for hx, hy, r in ((10, 15, 1.5), (15, 13, 1.3), (17, 16, 1.1)):
            ell(hx, hy, r, r, "c48414", out=None)
    elif iid == "goat_cheese":
        ell(12, 15, 7.8, 3.8, "d9ceb8", out=None, sh="aba08c")
        rect(4, 10, 16, 5, "ede4d1")
        ell(12, 10, 7.8, 3.5, "fffcf2", out=None, hi="ffffff", sh="ded5c1")
        for gx, gy in ((9, 10), (14, 9), (12, 11)):
            px(gx, gy, "6bb05b")
    elif iid == "jerky":
        for ox, oy in ((7, 6), (11, 5), (15, 6)):
            rect(ox, oy, 3, 13, "7d3b29")
            rect(ox, oy + 2, 1, 8, "b35e46")
        rect(6, 11, 13, 2, "e8cfa0")

    # ---- 7 Weapons & Armors ----
    elif iid == "down_coat":
        pgon([(4, 9), (8, 5), (16, 5), (20, 9), (19, 14), (16, 13), (16, 20), (8, 20), (8, 13), (5, 14)], "3a8fa3", out=None)
        rect(8, 5, 8, 3, "fff8eb")
        for qy in (10, 14, 17):
            rect(8, qy, 8, 1, "235f6e")
        rect(11, 8, 2, 12, "f7f2e4")
    elif iid == "boar_vest":
        pgon([(6, 6), (10, 5), (12, 8), (14, 5), (18, 6), (18, 19), (6, 19)], "8a5233", out=None)
        rect(7, 9, 10, 2, "59321e")
        rect(7, 14, 10, 2, "59321e")
        # ivory tusk shoulder studs!
        for sx in (6, 16):
            px(sx, 7, "fff5e0")
            px(sx + 1, 8, "fff5e0")
    elif iid == "wolf_cloak":
        pgon([(7, 6), (17, 6), (20, 20), (4, 20)], "5c667a", out=None)
        pgon([(6, 6), (18, 6), (19, 10), (5, 10)], "cbd2e0", out=None)
        rect(10, 8, 4, 2, "ffd75e")
        P.draw.line((12, 10, 12, 19), fill="#3c4352", width=1)
    elif iid == "crab_mail":
        pgon([(5, 6), (9, 5), (12, 7), (15, 5), (19, 6), (19, 13), (16, 19), (8, 19), (5, 13)], "6e6a7d", out=None)
        rect(7, 8, 10, 4, "9e9ab3")
        rect(8, 13, 8, 4, "d15843")
        rect(11, 8, 2, 10, "e9c46a")
    elif iid == "fang_spear":
        _spear("fff8ed", "ffffff", gem="ffd966")
    elif iid == "night_cap":
        ell(12, 14, 7.6, 5.2, "6e4a30", out=None, hi="9e704c", sh="452d1c")
        rect(4, 16, 16, 3, "4a301e")
        # glowing cyan headlamp!
        ell(12, 11, 3.2, 3.0, "d9a94e", out=None)
        ell(12, 11, 2.0, 2.0, "80fff5", out=None, hi="ffffff")
    elif iid == "venom_spear":
        _spear("59d94e", "b3ff8a", shaft="452c36", gem="e6ff66")

    # ---- 20 Distinct Pasture Cooked Dishes ----
    elif iid == "egg_rice":
        _bowl("c48a54", "e8bd84", 15)
        ell(12, 12, 6.2, 3.0, "f7d959", out=None, hi="fff2a8")
        for gx, gy in ((9, 12), (14, 11), (11, 13)):
            px(gx, gy, "5cb85c")
            px(gx + 1, gy, "ed6a5a")
    elif iid == "duck_soup":
        _bowl("4f7d82", "85b8bd", 15)
        ell(12, 12, 6.2, 2.8, "f7f2e4", out=None, hi="ffffff")
        ell(12, 11.5, 2.6, 2.0, "f59322", out=None, hi="ffd166")
    elif iid == "goose_roll":
        _plate()
        ell(12, 13, 7.0, 3.6, "ffd94d", out=None, hi="fff2a3", sh="cc9918")
        ell(17, 13, 2.0, 3.0, "fff0b3", out=None)
        px(17, 13, "e05248")
    elif iid == "truffle_egg":
        _plate()
        ell(12, 13, 6.8, 3.8, "ffffff", out=None, sh="dce3e8")
        ell(12, 12.2, 3.0, 2.2, "ffbe2e", out=None, hi="ffe980")
        for tx, ty in ((8, 13), (15, 12), (11, 15)):
            rect(tx, ty, 2, 2, "4a3026")
    elif iid == "milk_bread":
        ell(12, 15, 7.5, 4.6, "e3a359", out=None, hi="ffd494", sh="a86b32")
        for bx in (8, 12, 16):
            ell(bx, 11.5, 3.0, 2.8, "f7c882", out=None, hi="fff6e6")
    elif iid == "honey_cake":
        rect(5, 11, 14, 7, "e09b38")
        rect(5, 14, 14, 2, "fff5d6")
        rect(5, 9, 14, 3, "ffd43b")
        rect(8, 12, 2, 3, "ffd43b")
        rect(14, 12, 2, 2, "ffd43b")
        ell(12, 8, 2.0, 1.5, "e0423f", out=None)
    elif iid == "chicken_stew":
        _bowl("8a4d32", "ba7754", 15)
        ell(12, 12, 6.2, 2.8, "ebd49e", out=None, hi="fff6d9")
        ell(10, 11.5, 2.2, 1.6, "9c6644", out=None)
        rect(14, 11, 2, 2, "5eb858")
    elif iid == "rabbit_hotpot":
        _bowl("b8513b", "de7a63", 15)
        ell(12, 12, 6.2, 2.8, "e67e3e", out=None, hi="ffb375")
        rect(8, 11, 3, 2, "ff9f2e")
        rect(13, 11, 3, 2, "fff2e6")
    elif iid == "beef_pie":
        _plate()
        ell(12, 13, 7.6, 4.4, "cf873c", out=None, hi="f2b86d", sh="8f5222")
        for dx in (8, 12, 16):
            P.draw.line((dx - 2, 10, dx + 2, 15), fill="#8f5222", width=1)
            P.draw.line((dx + 2, 10, dx - 2, 15), fill="#8f5222", width=1)
    elif iid == "pork_bowl":
        _bowl("a83e38", "d6665f", 15)
        ell(12, 12, 6.2, 2.8, "fff7ea", out=None)
        for bx in (7, 11, 14):
            rect(bx, 10, 3, 3, "8c4228")
        ell(15, 13, 2.0, 1.5, "ffd166", out=None)
    elif iid == "mutton_soup":
        _bowl("486e56", "79ab8c", 15)
        ell(12, 12, 6.2, 2.8, "f2e2b8", out=None, hi="fff8e3")
        rect(8, 11, 4, 2, "a6423d")
        rect(13, 11, 3, 1, "ffe066")
    elif iid == "deer_wrap":
        pgon([(5, 17), (10, 6), (19, 10), (13, 20)], "f2d494", out=None)
        ell(13.5, 10.5, 4.0, 2.5, "59b359", out=None)
        rect(12, 9, 3, 2, "a83e3b")
        rect(14, 11, 2, 2, "ffd166")
    elif iid == "crab_bisque":
        _bowl("e0e4e8", "ffffff", 15)
        ell(12, 12, 6.2, 2.8, "f58551", out=None, hi="ffb38a")
        rect(14, 9, 4, 3, "d93f32")
    elif iid == "potato_gratin":
        rect(4, 11, 16, 7, "b55d42")
        rect(5, 9, 14, 4, "f5c94d")
        for gx, gy in ((7, 10), (12, 9), (16, 11)):
            rect(gx, gy, 2, 2, "c76b1a")
    elif iid == "goat_salad":
        _bowl("b8c9d1", "eef5f7", 15)
        for sx, sy, c in ((9, 12, "5cb85c"), (14, 12, "4a9e4a"), (11, 10, "7dd468")):
            ell(sx, sy, 3.0, 2.2, c, out=None)
        rect(10, 11, 2, 2, "fffcf2")
        rect(14, 10, 2, 2, "fffcf2")
        px(12, 13, "e0423f")
    elif iid == "berry_shake":
        P.draw.line((13, 3, 12, 10), fill="#ff7aa2", width=2)
        pgon([(7, 8), (17, 8), (15, 20), (9, 20)], "f0a6d4", out=None)
        ell(12, 8, 5.2, 2.6, "fff7fc", out=None, hi="ffffff")
        ell(10, 6.5, 2.0, 1.8, "6e3fa3", out=None)
    elif iid == "lard_noodles":
        _bowl("d98c4a", "ffd29c", 15)
        for ny in (11, 12, 13):
            P.draw.line((6, ny, 18, ny), fill="#ffdf80", width=1)
        px(10, 11, "52b356")
        px(14, 12, "52b356")
        P.draw.line((14, 5, 19, 11), fill="#5c3824", width=1)
    elif iid == "garlic_roast":
        _plate()
        _steak("9c4a2e", "cf6d4a", "5c2414", fat="f7e4c6")
        ell(11, 9, 2.4, 2.0, "fff6e0", out=None)
        px(10, 8, "e6cfa3")
    elif iid == "goat_pudding":
        _plate()
        pgon([(6, 16), (8, 9), (16, 9), (18, 16)], "fff9e6", out=None)
        rect(8, 8, 8, 3, "b3621d")
        rect(9, 10, 2, 3, "b3621d")
    elif iid == "cheese_burger":
        # stacked sesame burger!
        ell(12, 17, 7.2, 2.4, "d99748", out=None)
        rect(5, 14, 14, 3, "6b3324")
        rect(5, 12.5, 14, 2, "ffd43b")
        rect(5, 11, 14, 2, "5cb85c")
        ell(12, 9.5, 7.4, 3.6, "e3a359", out=None, hi="ffd494")
        for sx, sy in ((9, 8), (12, 7.5), (15, 8.5)):
            px(sx, sy, "fff5d6")
    else:
        raise ValueError(f"Missing bespoke item icon drawer for: {iid}")


def build_all_items(pasture_items):
    for item in pasture_items:
        if item["category"] == "structure":
            continue
        iid = item["id"]
        img = P.new("item/" + iid, 24, 24)
        draw_item(iid)
        auto_outline(img, OUT)
