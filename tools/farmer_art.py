"""Draw layered pixel sprites on a 24px-wide rig. The feet are the origin in Godot."""
from pixel_art import (art, box, line, new, oval, poly, shadow, write_atlas)

INK = "342135"
BROWN = "71312e"
WHEAT = "ffcf75"
WHITE = "fff3d4"
SKINS = [
    ("ffe0a4","ef9c65","cc663f","ff8c6c"),
    ("ffd1af","f09379","bc6357","ff8a84"),
    ("e79861","b4613d","954632","fb7657"),
    ("a85b40","793a34","582b31","cf5a48")
]
HAIR = [
    ("612f32","a74829","d9672f","ffaf54"),
    ("362138","503047","744250","a96454"),
    ("904322","c67428","f1a938","ffe478"),
    ("23243a","30314c","474668","646798"),
    ("653958","90517b","cd6894","ffa0a6"),
    ("544865","90859a","cec1bd","fff0cf")
]
SHIRTS = {
    "sea": ("244059","226c80","3495a0","a7d6bc"),
    "berry": ("581f41","96344c","d35654","ffb47a"),
    "leaf": ("284533","408348","7aba3a","dae965"),
    "sun": ("8e4024","cb6c2b","f39b34","ffdb70"),
    "linen_tunic": ("245578","378599","5bc3c7","bcf3d7"),
    "leather_vest": ("592c31","8e4d2b","b96937","ffbe68"),
    "winter_coat": ("352d60","5049a0","7476cb","d6e8ff"),
    "diamond_armor": ("2d4170","287e93","38dbc7","ddfffa")
}
DIRECTIONS = ["down","right","up"]


def stamp(rows,palette,x=0,y=0):
    for v,row in enumerate(rows):
        for u,k in enumerate(row):
            if k!=".":
                box(x+u,y+v,1,1,palette[k])


def faces():
    for i,(s,m,d,pink) in enumerate(SKINS):
        for face in DIRECTIONS:
            for blink in [0,1]:
                new(f"face_{face}_{i}_{blink}",24,22)
                oval(11,12,8,8,INK)
                oval(11,12,7,7,m)
                box(6,15,12,5,INK)
                box(7,15,10,4,m)
                if face=="up":
                    box(9,17,6,4,d)
                    continue
                if face=="down":
                    for x in [4,19]:
                        oval(x,14,2,2,INK)
                        oval(x,14,1,1,m)
                    box(5,10,14,7,s)
                    box(6,16,12,2,s)
                    box(8,18,8,1,s)
                    box(5,10,14,2,m)
                    box(5,11,2,4,m)
                    eyes=[8,14]
                    box(6,16,3,1,pink)
                    box(15,16,3,1,pink)
                    box(11,17,2,1,d)
                else:
                    box(11,10,9,8,INK)
                    box(11,11,8,6,s)
                    box(11,16,7,3,s)
                    box(15,18,2,2,INK)
                    box(15,18,2,1,m)
                    box(10,10,9,2,m)
                    box(18,14,3,3,INK)
                    box(18,14,2,2,s)
                    box(14,16,3,1,pink)
                    oval(10,14,2,2,INK)
                    oval(10,14,1,1,m)
                    eyes=[16]
                for x in eyes:
                    if blink:
                        box(x-1,14,3,1,INK)
                    else:
                        box(x,12,2,4,INK)
                        box(x+1,15,1,1,"803738")
                        box(x,12,1,1,"fffcef")
        new("hand_"+str(i),6,6)
        stamp([".kkkk.","kssssk","ksssmk","kmsmmk",".kmmk.","..kk.."],
              dict(k=INK,s=s,m=m))


def hair():
    for index,(b,h,a,g) in enumerate(HAIR):
        colors=dict(k=INK,b=b,h=h,a=a,g=g)
        for style in range(3):
            for face in DIRECTIONS:
                new(f"hair_{face}_{style}_{index}",24,22)
                if style==0:
                    stamp([
                        ".......kk...kk......",
                        ".....kkhhkkkhk......",
                        "...kkhahhhhhhkkk....",
                        "..khhagaahhaaahhk...",
                        ".khagaahhaaahhhbhk..",
                        ".khaaahhhhhaahhhbbk.",
                        "khhahhhbahhbhahhbbk.",
                        "khhhbbhbhbhhbbhhbbbk",
                        ".kbhbbhhbbhhbhhbbbk.",
                        ".kbbbbhbbbhbbhbbbk..",
                        ".kbbk.bb..bk.bbkbk..",
                        "..kbk..........kbk..",
                        "..kb...........bk...",
                    ],colors,2,1)
                elif style==1:
                    oval(11,10,9,8,INK)
                    oval(11,10,8,7,b)
                    oval(11,9,8,6,h)
                    box(3,10,17,9,INK)
                    box(4,10,15,8,b)
                    box(4,10,2,6,h)
                    box(18,8,2,6,b)
                    line(a,4,8,7,5,12,4,17,6,width=2)
                    box(7,5,3,1,g)
                    if face!="up":
                        # Transparent opening below the bangs
                        box(6,11,13,10,"00000000")
                        box(6,10,13,1,b)
                        box(11,9,1,2,h)
                        box(16,11,3,1,b)
                    box(2,13,2,4,b)
                    box(19,13,2,4,b)
                    box(4,18,2,2,INK)
                    box(18,18,3,2,INK)
                else:
                    for x,y,r in [(6,8,4),(11,6,5),(16,8,5),(7,6,4),(4,10,3),(18,10,3)]:
                        oval(x,y,r,r,INK)
                        oval(x,y,r-1,r-1,b)
                        oval(x,y-1,r-1,r-2,h)
                        box(x-1,y-r+1,3,1,a)
                        box(x-2,y-r+2,2,1,g)
                if face=="right":
                    box(3,9,6,7,b)
                    box(4,8,4,5,h)
                    box(3,9,1,8,INK)
                    box(4,15,4,3,b)
                    box(8,15,1,2,INK)
                    box(12,10,2,4,b)
                    box(18,12,4,8,"00000000")
                    box(19,10,2,2,INK)
                if face=="up":
                    box(4,10,16,6,b)
                    box(5,9,12,5,h)
                    box(6,15,12,3,b)
                    box(8,17,8,2,b)
                    for x in [5,9,12,16,18]:
                        box(x,13,1,4,b)
                        box(x,11,1,2,a)
                    if style==1:
                        box(4,16,16,4,b)
                        box(6,20,12,1,INK)
                    if style==2:
                        oval(11,10,5,4,b)
                        oval(11,9,4,3,h)
                        box(8,7,4,1,a)
                        box(8,13,7,2,"ce3c38")


def torsos():
    for key,(deep,mid,main,hi) in SHIRTS.items():
        for face in DIRECTIONS:
            new(f"coat_{key}_{face}",16,15)
            side=face=="right"
            x=2 if side else 1
            w=16-2*x
            box(x,3,w,11,INK)
            box(x+2,1,w-4,14,INK)
            box(x+1,3,w-2,10,deep)
            box(x+2,3,w-4,8,mid)
            box(x+2,4,w-5,5,main)
            box(x+1,4,2,4,hi)
            box(x+1,10,w-2,2,BROWN)
            box(x+1,9,w-2,1,"e8904c")
            if face!="up":
                box(10 if side else 7,10,2,2,"ffd673")
            if key in ("sea","berry","leaf","sun"):
                for u in ([6] if side else [4,10]):
                    box(u,3,2,6,deep)
                    box(u,3,1,4,hi)
                    box(u,7,1,1,"ffdb60")
                box(4,2,8,2,"a72f31")
                box(5,3,7,2,"f84a2c")
                box(5,3,4,1,"ff9764")
                if not side:
                    box(5,5,2,2,"d82a31")
            elif key=="diamond_armor":
                line(hi,3,4,8,8,12,4,width=2)
                box(7,6,2,2,"ffffff")
                box(2,9,12,1,hi)
            elif key=="winter_coat":
                box(x,3,w,3,WHITE)
                for u in [2,6,10]:
                    box(u,5,2,2,"bdd7eb")
            elif key=="leather_vest":
                line("683036",3,4,11,9,width=2)
                box(8,6,2,2,WHEAT)
            else:
                box(x+1,3,w-2,1,hi)
                line(hi,6,4,8,6,10,4)
        new("sleeve_"+key,7,8)
        stamp([".kkkk..","khhmmk.","khmmmkk","kmmmbbk",".kbbbkk",".kwwwwk","..kkkk."],
              dict(k=INK,h=hi,m=main,b=deep,w=WHITE if key!="diamond_armor" else hi))
    for name,col in [("plain","415476"),("work_pants","414255"),("ranger_leggings","386943")]:
        new("leg_"+name,6,8)
        stamp(["kcccck","kcccck","kcccdk","kcccdk","kcdddk","kddddk",".kkkk."],
              dict(k=INK,c=col,d="293249"))
    for name,main,trim in [("plain","844030","dc7a3d"),("straw_sandals","b67235","ffdb87"),("iron_boots","6f7d97","def6fc")]:
        for face in DIRECTIONS:
            new(f"boot_{name}_{face}",9,6)
            stop=8 if face=="right" else 6
            box(0,0,6,5,INK)
            box(1,1,4,3,main)
            box(1,1,4,1,trim)
            box(1,3,stop,3,INK)
            box(1,3,stop-1,2,main)
            box(2,3,3,1,trim)
    for name,base,edge,top in [("traveler_cloak","397952","204335","bbcd63"),("fur_mantle","875043","522e2e","ffdeac")]:
        new("mantle_"+name,20,20)
        poly(INK,4,1,15,1,19,18,13,17,10,19,5,17,0,18)
        poly(base,5,2,14,2,18,16,13,15,10,18,5,15,2,16)
        line(edge,7,6,5,15,10,17,13,15,12,5)
        box(4,2,12,3,top)
        box(6,5,8,1,top)

def hats():
    for face in DIRECTIONS:
        new("straw_hat_"+face,28,15)
        oval(14,10,13,4,INK)
        oval(14,10,12,3,"c4823e")
        oval(14,9,12,3,WHEAT)
        oval(14,7,8,6,INK)
        oval(14,7,7,5,"e79a39")
        oval(13,6,6,4,"ffd967")
        box(7,8,15,3,"9b3132")
        box(8,8,12,1,"f74c32")
        for x in range(4,24,3):
            box(x,11,2,1,"dd8940")
        for x in range(9,19,3):
            box(x,5,2,1,"e8a74b")
        if face!="up":
            box(18,7,3,3,WHITE)
            box(19,8,1,1,"ff9e42")
        new("wool_beanie_"+face,28,15)
        oval(14,7,9,7,INK)
        oval(14,7,8,6,"b82c3d")
        oval(13,6,6,4,"ed4945")
        for x in range(8,21,3):
            box(x,5,1,5,"9a263a")
        box(4,9,20,5,INK)
        box(5,10,18,3,"ffdfac")
        box(5,10,15,1,WHITE)
        oval(11,1,2,2,WHITE)
        new("miner_helmet_"+face,28,15)
        oval(14,8,9,7,INK)
        oval(14,8,8,6,"e5791f")
        oval(13,7,7,5,"ffbc27")
        box(10,4,4,1,"ffe381")
        box(4,10,21,4,INK)
        box(5,11,19,2,"f79920")
        box(6,8,16,2,"603441")
        if face!="up":
            x=20 if face=="right" else 14
            oval(x,8,4,4,INK)
            oval(x,8,3,3,"aa8368")
            oval(x,7,2,2,"fffeac")
            box(x,6,1,2,"ffffff")
        new("gold_crown_"+face,28,15)
        poly(INK,5,4,10,8,14,1,18,8,23,4,21,13,7,13)
        poly("df8627",6,6,11,9,14,3,18,9,22,6,20,12,8,12)
        line("ffe562",7,7,11,10,14,4,17,10,21,7,width=2)
        box(8,11,13,1,"fff488")
        if face!="up":
            x=18 if face=="right" else 14
            oval(x,9,2,2,"144478")
            oval(x,9,1,1,"75fafd")
            box(x-1,8,1,1,"ffffff")


def tools():
    # Long tools share an upright rest pose and a grip at (12, 21).
    for prefix,metal,lit,deep in [
        ("stone","99949e","e6dcd0","625b70"),("copper","ca632e","ffa757","893634"),
        ("iron","85abc1","e3fbff","465173"),("gold","ffac21","fff784","ad5527"),
        ("diamond","31d8d4","cefffc","26719d")]:
        for kind in ["axe","pickaxe","hoe","sword"]:
            key = prefix+"_"+kind
            new("tool_"+key,24,28)
            box(10,5,4,22,INK)
            box(11,5,2,21,"b65c29")
            box(11,7,1,15,"eea953")
            box(11,19,2,4,BROWN)
            if kind=="axe":
                poly(INK,7,4,13,4,20,2,22,7,20,13,12,9,7,9)
                poly(deep,8,5,14,5,20,3,20,11,13,8,8,8)
                poly(metal,8,5,14,5,19,4,19,10,13,7,8,7)
                line(lit,19,4,20,7,19,11,width=2)
                box(10,5,3,1,lit)
            elif kind=="pickaxe":
                poly(INK,1,11,5,5,11,3,17,4,21,6,23,12,17,8,8,8)
                poly(deep,3,9,7,5,13,4,19,6,21,9,17,7,8,7)
                line(lit,4,8,8,5,14,4,19,6)
                box(10,4,4,5,metal)
                box(10,4,3,1,lit)
            elif kind=="hoe":
                box(8,4,13,5,INK)
                box(17,5,5,7,INK)
                box(9,5,11,3,metal)
                box(18,6,3,5,deep)
                line(lit,10,5,20,5,20,10)
            else:
                poly(INK,9,5,12,0,15,5,15,18,9,18)
                poly(metal,10,6,12,2,14,6,14,17,10,17)
                box(10,6,2,11,lit)
                box(14,6,1,11,deep)
                box(6,16,13,4,INK)
                box(7,17,11,2,WHEAT)
                box(11,17,3,2,deep)
                box(11,24,2,2,metal)
        if prefix=="iron":
            continue
        key = "watering_can" if prefix=="stone" else prefix+"_watering_can"
        new("tool_"+key,26,18)
        if prefix=="stone":
            metal,lit,deep = "448dd3","aee6fa","35598f"
        oval(5,10,5,5,INK)
        oval(5,10,4,4,metal)
        oval(5,10,3,3,"00000000")
        poly(INK,14,10,22,4,25,7,18,15,13,16)
        line(metal,16,13,23,6,width=2)
        line(lit,16,11,22,6)
        line(INK,20,3,25,8,width=3)
        line(lit,20,3,25,8)
        box(5,5,13,12,INK)
        box(6,7,11,9,deep)
        box(7,7,8,8,metal)
        box(7,8,2,6,lit)
        box(5,5,13,2,lit)
        box(9,3,6,2,INK)
        box(10,4,4,1,deep)
    new("tool_wood_spear",24,32)
    box(10,5,4,27,INK)
    box(11,5,2,26,"d07838")
    poly(INK,8,8,12,0,16,8,12,11)
    poly("dfcdac",9,8,12,2,14,8,12,9)
    box(9,10,6,2,"da332e")
    new("tool_torch",24,28)
    box(10,7,4,20,INK)
    box(11,10,2,16,"bb6d37")
    box(8,7,8,8,INK)
    for y in [8,10,12]:
        box(9,y,6,1,"d49138")
    for key,col in [("wood_bow","e39950"),("iron_bow","b1deec")]:
        new("tool_"+key,16,30)
        line(INK,2,1,8,4,13,11,13,19,8,26,2,29,width=4)
        line(col,2,1,8,4,13,11,13,19,8,26,2,29,width=2)
        box(12,12,3,6,BROWN)
        box(2,1,1,28,"fff4d3")
    new("tool_fishing_rod",24,32)
    line(INK,10,31,11,15,14,5,18,0,width=3)
    line("f9b554",10,30,11,15,14,5,18,0)
    for x,y in [(10,24),(11,16),(13,8),(16,3)]:
        box(x-1,y,3,1,"b4412d")
    oval(13,25,3,3,INK)
    oval(13,25,2,2,"97afbb")
    box(13,25,1,1,"ffffff")
    new("icon_fishing_rod",24,24)
    line(INK,3,21,13,7,20,4,width=4)
    line("ffc56e",3,21,13,7,20,4,width=2)
    oval(9,16,3,3,INK)
    oval(9,16,2,2,"9accd4")
    line(WHITE,20,4,19,13)
    oval(19,15,2,3,INK)
    box(18,13,3,3,"ff4a33")
    box(18,16,3,2,WHITE)
    new("icon_stream_fish",24,24)
    poly(INK,2,8,8,11,13,6,19,8,23,12,19,17,12,18,8,15,2,18)
    poly("3c859c",3,10,9,12,13,8,18,9,21,12,18,16,12,17,8,14,3,16)
    line("93d5cd",9,13,12,10,17,10,width=2)
    line(WHITE,10,15,15,16,20,14)
    box(17,11,2,2,INK)
    box(16,10,1,1,"ffffff")
    box(12,13,2,3,"dc723f")
    box(12,6,4,2,"ea8b42")
    new("foot_shadow",26,10)
    shadow(12,5,11)


if __name__ == "__main__":
    faces()
    hair()
    torsos()
    hats()
    tools()
    write_atlas("farmer",512)
