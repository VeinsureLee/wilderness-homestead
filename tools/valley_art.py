"""Build the original seasonal flora, landscape tiles and flipbooks."""
from pixel_art import (art, box, line, new, oval, pick, poly, rand, rng, shadow, write_atlas)
from math import cos, sin, tau, hypot

SEASONS = ("spring", "summer", "autumn", "winter")
INK = "452942"
BARK = "713a32"
HONEY = "eb9253"
LEAVES = {
    "maple": [
        "264336 296342 388141 61a344 a1cc3e cce956 fafa9d",
        "1b3e3c 1c5b44 287646 45983a 6cb33e a1d347 e3ef76",
        "642645 8b2b3a b93331 e84b27 fc7625 ffa741 ffd576",
        "39405a 535373 5885a2 8db2ce b7d5e7 e3eef7 fffcff"],
    "apple": [
        "71334a 924361 b55675 d9798e f19ca5 ffc5b5 ffe8cf",
        "254839 296340 3b8838 69aa31 97c633 bfdc4a edf176",
        "633636 913832 b55627 d9802a f6a323 ffcd38 fff071",
        "374055 485676 5989ac 86b2d2 b4d5ea d9f1f9 ffffff"],
    "pine": [
        "1e3840 235a49 236c50 328750 57a741 89bf49 c5d665",
        "19313e 1c4c49 22634d 2a754a 409644 68ac46 b2cb65",
        "283d3a 485132 636328 8d8429 b0a733 cdbe4c f7db86",
        "263857 355676 457596 7aaac7 b1d7e8 e2f5fe ffffff"]
}


def trunk(x, base, height):
    y = base-height
    shadow(x, base-1, 18)
    poly(INK, x-6,y, x+5,y, x+5,base-11, x+8,base-5, x+13,base,
         x+6,base-1, x+3,base+2, x-2,base, x-12,base+2, x-6,base-8)
    poly(BARK, x-4,y, x+3,y, x+4,base-9, x+9,base-2, x+4,base-4,
         x+2,base, x-1,base-2, x-9,base, x-4,base-9)
    line("b35833", x-8,base-1, x-3,base-7, x-2,base-17, x-3,y, width=3)
    line(HONEY, x-6,base-3, x-3,base-7, x-2,base-16)
    line("50273a", x,base-3, x+2,base-10, x+1,y+7)
    line("cc7442", x+4,base-4, x+2,base-7)
    for i in range(5):
        box(x+rand(-5, 2),base-rand(5, 18),1,rand(1,4),pick([BARK, INK, "aa5932"]))


def bough(x, y, r, pal, shade):
    # Lobes are lit from above left. Small broken clusters make ridges between tiers.
    for j in range(13):
        u = x+round(cos(j*tau/13)*r*.72)
        v = y+round(sin(j*tau/13)*r*.56)
        w = rand(3, max(4,r//2))
        oval(u,v,w,w,pal[0])
        oval(u,v-1,w-1,w-1,pal[1])
    oval(x,y,r,r*2//3,pal[1])
    for i in range(38):
        u,v = rand(-r,r),rand(-r*3//4,r*2//3)
        if u*u+v*v*1.4 > r*r:
            continue
        a,b = x+u,y+v
        z = max(1,min(4,shade-round((u*.42+v)*2/r)))
        oval(a,b,4,3,pal[z])
        oval(a-1,b-1,3,2,pal[z+1])
        box(a-2,b-3,3,1,pal[z+2])
        box(a+2,b-2,2,1,pal[z+1])
        if i%4 == 0:
            box(a-3,b+1,2,2,pal[z])
            box(a-4,b,2,1,pal[z+2])


def trees():
    for i,season in enumerate(SEASONS):
        for species in LEAVES:
            rng.seed({"maple": 94, "pine": 81, "apple": 78}[species])
            pal = LEAVES[species][i].split()
            if species == "pine":
                new("pine_"+season,68,103)
                trunk(34,96,78)
                for j in range(5):
                    y = 70-j*11
                    w = 29-j*5
                    peak = y-23
                    poly(pal[0],34,peak-4,34-w,y,25,y+4,34,y+9,43,y+4,34+w,y)
                    for x in range(34-w+1,34+w,2):
                        k = abs(x-34)/w
                        h = round(21*(1-k))
                        v = y+round((1-k)*7)+rand(-2,1)
                        for step in range(4):
                            a = x+(step if x<34 else -step)
                            b = v-step*(3+j//4)
                            c = min(5,1+step+int(x<32)-int(x>40))
                            if step == 0:
                                line(pal[0],34,peak,x,v+1,width=3)
                            line(pal[c],a,b,a+(4 if x<34 else -4),b-rand(5,9),width=3)
                            if step >= 2 and rand(0,2):
                                box(a,b-2,2,2,pal[c+1])
                    poly(pal[3],33,peak-2,34-w//2,y-10,34,y-6,34+w//2,y-10)
                    if j == 4:
                        line(pal[5],34,peak-1,31,peak+9,width=2)
                continue
            if species == "maple":
                new("maple_"+season,78,86)
                trunk(39,79,47)
                for hand in [-1,1]:
                    line(INK,39,65,39+hand*19,41,width=6)
                    line("995032",39,64,39+hand*19,39,width=3)
                layers = [(39,43,15,2),(21,44,12,2),(61,41,12,2),(45,34,13,3),
                          (15,32,11,3),(27,29,12,3),(54,22,13,3),(34,17,13,4)]
            else:
                new("apple_"+season,64,70)
                trunk(32,63,34)
                layers = [(32,38,12,2),(16,34,11,2),(47,34,11,2),
                          (34,26,13,3),(18,22,10,3),(44,18,10,3),(30,14,10,4)]
            for x,y,r,k in layers:
                bough(x,y,r,pal,k)
            if species == "apple" and season == "spring":
                for x,y in [(15,28),(22,20),(26,33),(35,16),(47,24),(43,38),(51,34),(30,11),(11,33)]:
                    bloom(x,y,"fff1d3","ff926c")
    new("apple_cluster",64,70)
    for x,y in [(11,34),(27,39),(41,33),(22,23),(36,16),(51,28)]:
        fruit(x,y)
    new("item_apple",24,24)
    oval(12,14,8,8,INK)
    oval(12,14,7,7,"af243a")
    oval(11,12,6,5,"fc4934")
    box(8,10,3,2,"ffdb8e")
    line(INK,12,9,11,5,13,2,width=2)
    poly("5c9a30",12,6,16,2,21,2,19,6,14,7)
    line("a2d942",13,6,18,3)
    rng.seed(5242)
    new("dead_tree",52,74)
    shadow(26,69,15)
    for points in [(24,58,18,43,9,40,4,28),(25,41,30,26,26,13,29,6),
                   (27,50,32,39,43,35,46,25),(19,43,16,32,19,25),(29,27,39,18,39,14)]:
        line(INK,*points,width=5)
        line("8d5344",*points,width=3)
        line("d28b56",*points)
    trunk(26,68,26)
    for x,y in [(17,32),(42,35),(30,24),(25,50),(31,61)]:
        box(x-2,y,5,2,INK)
        box(x-1,y-1,4,1,HONEY)
    new("stump",32,32)
    trunk(16,27,14)
    box(8,13,16,11,INK)
    for x in range(9,23):
        box(x,13,1,rand(8,12),pick(["995230","ac6939",BARK]))
    oval(16,13,9,5,INK)
    oval(16,13,8,4,"f8bf70")
    oval(16,13,5,2,"b96939")
    oval(16,13,3,1,"ef9a4c")
    line(INK,24,12,19,14)
    new("tree_sapling")
    shadow(16,28,9)
    line(INK,16,27,15,19,17,12,width=3)
    line(HONEY,15,27,15,17)
    for x,y in [(10,16),(22,12),(14,8)]:
        oval(x,y,5,4,"255736")
        oval(x,y-1,4,3,"72b736")
        box(x-3,y-3,4,2,"c7e866")


def fruit(x,y):
    oval(x,y,3,3,"7b2030")
    oval(x,y-1,2,2,"ef3326")
    box(x-1,y-2,2,1,"ffcd6e")
    box(x,y-5,1,2,INK)
    box(x+1,y-5,3,1,"99d949")


def bloom(x,y,petal,core):
    box(x-2,y-1,5,2,petal)
    box(x-1,y-2,2,5,petal)
    box(x-1,y-1,2,2,core)


def grass(x,y,h,a,b,c):
    lean = rand(-4,4)
    poly(a,x-2,y,x+lean,y-h,x+1,y)
    line(b,x,y-1,x+lean,y-h)
    box(x+lean,y-h,1,2,c)


def undergrowth():
    for i,season in enumerate(SEASONS):
        pal = ["3e7b39 77b83c d1ed5a","2f7636 5aab33 b2dd43",
               "96502c dc8622 ffd365","6a879a 9ab8cf fffff8"][i].split()
        for v in range(4):
            new(f"tuft_{season}_{v}")
            shadow(16,28,12)
            for u in range(20):
                x = rand(6,26)
                grass(x,rand(23,29),rand(6,20)-abs(x-16)//3,*pal)
            new(f"patch_{season}_{v}")
            for j in range(14):
                x,y = rand(3,28),rand(6,30)
                box(x-2,y,5,1,pal[0]+"55")
                if j < 7:
                    for u in (-2,0,2):
                        grass(x+u,y,rand(2,6),pal[0]+"a0",pal[1],pal[2])
                if j > 9 and season == "spring":
                    bloom(x,y-2, pick(["fff8e1","fef5be","ffb3a6"]), "ffb733")
                if j > 6 and season == "autumn":
                    line(pick(["b2572f","ce6233","e77526"]),x-1,y,x+2,y-2,width=2)
                    box(x,y-2,2,1,"ffd156")
        new("ledge_"+season,32,14)
        for x in range(0,32,2):
            k = round(2+sin(x*.42)*1.5)+rand(0,2)
            box(x,0,2,k+6,"5d3936")
            box(x,0,2,k+4,pal[0])
            box(x,0,2,k+1,pal[1])
            box(x,0,2,rand(1,3),pal[2])
            if rand(0,4)==0:
                box(x,k+2,1,6,pal[0])
        for style in range(3):
            new(f"flowers_{season}_{style}")
            shadow(16,28,13)
            for j in range(16):
                grass(rand(6,26),rand(24,28),rand(5,12),*pal)
            for x,y in [(8,16),(19,11),(25,18),(14,21),(11,10)]:
                line(pal[0],x,25,x,y)
                petal = ["fffbd8","ff9783","ffce40"][style]
                if season=="winter":
                    petal="f7faff"
                oval(x,y,3,3,"98434a" if season!="winter" else "7389bc")
                bloom(x,y-1,petal,"ee8b26")
    new("mushroom_patch")
    shadow(16,27,12)
    for x,y,r in [(20,18,6),(9,23,5),(22,26,4)]:
        box(x-2,y-1,5,5,INK)
        box(x-1,y-1,3,4,"fff1c0")
        oval(x,y-3,r,r-2,INK)
        oval(x,y-4,r-1,r-3,"dc3e2d")
        box(x-1,y-5,2,2,"ffefbd")
        box(x+3,y-4,1,1,"fff3d8")
    for i in range(4):
        new("fern_"+str(i))
        for u in range(12):
            x,y=rand(5,27),rand(5,27)
            line("276448",16,26,x,y,width=2)
            line("5ca64a",16,25,x,y)
            for t in [.35,.6,.85]:
                a,b=round(16+(x-16)*t),round(26+(y-26)*t)
                line("83bd44",a-3,b-2,a,b,a+3,b-2)

def river():
    for i in range(8):
        new("stream_"+str(i))
        box(0,0,32,32,"359bb9")
        for j in range(8):
            x,y=rand(0,27),rand(0,31)
            box(x,y,rand(4,11),2,"3391b6")
            box(x,y,rand(2,8),1,"45a8c5")
        new("bank_"+str(i),32,15)
        for x in range(32):
            depth = round(5+sin(x*.24+i)*1.2+sin(x*.55)*.6)
            box(x,0,1,depth+9,"56ccb668")
            box(x,0,1,depth+5,"6ddcc994")
            box(x,0,1,depth+2,"236886")
            box(x,0,1,depth,"a15531")
            box(x,0,1,depth-2,"db8b4a")
            box(x,0,1,2,"ffcf74")
            if (x+i)%7<5:
                box(x,depth+2,1,1,"ccf7de")
            if rand(0,7)==0:
                box(x,2,2,1,"b26740")
        new("fall_"+str(i),32,45)
        box(0,0,32,32,"258dac")
        for x in range(0,32,2):
            # Coherent lanes repeat exactly after eight frames.
            a = ["56b8cb","51bfd3","6fced3","3794b6"][int(x*7/3)%4]
            delta = (x*7+i*4)%32
            box(x,0,2,34,a)
            box(x,1,2,2+(x*3+i)%4,"b7eee4")
            for y in [delta,delta-32]:
                box(x,y,1,7+x%7,"acf4ea")
                box(x,y+7,1,2,"effff6")
        for x in range(1,32,3):
            y = 33+round(sin(i*tau/8+x)*2)
            oval(x,y+2,4,3,"6bd3d8")
            oval(x,y,4,3,"abf0ed")
            oval(x,y-1,3,2,"f0fff4")
            box(x,y-5-(x+i)%4,1,2,"dcfffc")
        new("ripple_"+str(i),28,12)
        for j in range(24):
            a=j*tau/24
            if (i+j*5)%7>1:
                x,y=round(14+(4+i)*cos(a)),round(6+(1+i*.44)*sin(a))
                box(x,y,2,1,"cbfff5"+format(230-i*27,"02x"))
        new("wave_"+str(i),32,9)
        for x in range(2,30):
            y = round(4+1.1*sin(x*.36+i*tau/8))
            if cos(x*.34+i*tau/8)>.03:
                box(x,y,1,1,"abf6e6ab")
                box(x,y+1,1,1,"226fad66")
        new("flash_"+str(i),11,11)
        n = [0,1,2,4,3,2,1,0][i]
        if n:
            box(5-n,5,n*2+1,1,"fffbd1")
            box(5,5-n,1,n*2+1,"e5ffff")
            box(4,4,3,3,"ffffeba5")
            box(5,5,1,1,"ffffff")
    for i in range(4):
        new("reeds_"+str(i),32,36)
        for j in range(12):
            x,y=rand(7,25),rand(24,31)
            box(x-3,y,6,1,"277477")
            box(x-1,y+1,5,1,"9ef1d9")
            grass(x,y,rand(7,17),"225f45","61972a","bad747")
        for j in range(3):
            x,y=rand(9,22),rand(7,16)
            line("405733",x,27,x-2,y)
            box(x-3,y-4,3,8,"6e322c")
            box(x-3,y-4,1,6,"d58139")
            box(x-2,y-6,1,2,"f1d661")
        new("lily_"+str(i))
        for x,y,r in [(11,19,7),(21,10,5),(22,24,4)]:
            oval(x,y+2,r,r//2,"236575")
            oval(x,y,r,r//2,"276f49")
            oval(x,y-1,r-1,r//2,"70b648")
            box(x-r+2,y-3,r,1,"c3df6a")
            line("2a7971",x,y,x+r,y+1)
        if i%2==0:
            oval(11,15,4,3,"d55074")
            bloom(11,14,"fff1df","ffad47")
        new("shore_rock_"+str(i))
        for j in range(5):
            x,y=rand(5,26),rand(8,25)
            oval(x,y,4,2,"275d64")
            oval(x,y-1,3,2,"6a7576")
            box(x-2,y-3,4,1,"c8b69a")
            box(x-3,y+2,8,1,"a0edd5")
    new("fall_edge",6,35)
    box(0,0,4,34,"234f6d")
    box(2,1,2,29,"4fabc7")
    box(3,3,1,26,"82f1ff")


def highlands():
    for i in range(6):
        new("crag_"+str(i))
        box(0,0,32,32,"503445")
        for y in [0,10,19,28]:
            x = -rand(2,10)
            while x < 32:
                w = rand(7,16)
                a,b,c = pick(["915345 b86646 ec995f","854344 a95c43 dc854b",
                              "814542 ac6641 cc8650","6f3c40 9f5941 c97543"]).split()
                box(x,y,w-1,9,a)
                box(x+1,y,w-3,7,b)
                box(x+1,y,w-2,2,c)
                box(x+2,y+2,2,rand(1,4),c)
                box(x+4,y+5,rand(2,4),1,a)
                box(x+w-2,y+6,2,3,"623846")
                if rand(0,4)==1:
                    line("5e3c43",x+6,y,x+5,y+3,x+7,y+5)
                x += w
        box(0,29,32,3,"5b3c37")
        for j in range(12):
            x=rand(0,31)
            box(x,29,rand(2,7),rand(1,3),pick(["986046","c07844","b46941"]))
        new("shale_"+str(i))
        box(0,0,32,32,"a59286")
        for j in range(13):
            x,y=rand(0,30),rand(0,28)
            w=rand(3,10)
            oval(x,y,w,rand(2,4),pick(["ad9b8a","998984","ad9787"]))
            box(x,y+3,rand(2,6),1,"897779")
            box(x-2,y-1,rand(2,6),1,"c9b096")
    for i in range(4):
        new("bridge_"+str(i))
        box(0,0,32,32,"522c34")
        for x in range(0,32,8):
            y = rand(0,1)
            box(x,y,7,32,pick(["b46538","bd7442","ce8246"]))
            box(x,y,1,32,"fbb35e")
            box(x+6,y,1,32,"884136")
            for j in range(6):
                box(x+rand(1,5),rand(0,29),1,rand(2,9),pick(["9e4f31","da9153"]))
            for y in [3,28]:
                box(x+2,y,2,2,"562c34")
                box(x+2,y,1,1,"ffe1a0")
    new("bridge_entry",32,32)
    for j in range(12):
        x=rand(6,28)
        y=rand(5,27)
        oval(x,y,rand(2,5),2,"7c5736aa")
        oval(x,y-1,3,2,"cc9347")
        box(x-2,y-2,3,1,"ffd783")
    for j in range(4):
        grass(rand(9,23),rand(25,31),5,"4f7b2e","79ac35","c4dc6a")
    new("rail",32,18)
    for y in [7,13]:
        box(0,y,32,4,INK)
        box(0,y,32,1,"e49647")
        box(0,y+1,32,2,"955034")
    box(2,3,7,15,INK)
    box(3,4,5,12,"99502a")
    box(3,4,2,12,"e38b41")
    oval(5,3,4,3,INK)
    oval(5,3,3,2,"f6c374")
    box(4,3,3,1,"a95730")
    # Patchy overlapping turf stitches between biomes and the worked field.
    for name,col in [("grass","96c85f"),("savanna_grass","d6c967"),("forest_floor","599355"),
                     ("fall","d9b357"),("snow","dceaf4"),("rock_ground","a79484"),
                     ("tilled_dry","85442e"),("tilled_wet","65382b")]:
        for i in range(3):
            new(f"edge_{name}_{i}",32,10)
            for x in range(0,32,2):
                length=round(4+2*sin(x*.33+i)+rand(-1,2))
                if name.startswith("tilled"):
                    length=max(1,length//2)
                box(x,0,2,length,col)
                box(x,length,2,1,col+"99")
                if rand(0,3)==0:
                    box(x,length+2,2,1,col+"ae")

def trails():
    # Paint once in world coordinates, then pack only the occupied tiles.
    canvas = new("draft", 34*32, 15*32)
    routes = [
        [(-16,-4.2),(-12,-2.5),(-10.4,-1.5),(-6.3,-1.5),(-4,-1.3),(-2,-.7),
         (0,-.5),(1.8,-.7),(3.1,-1.2),(4.8,-1.0),(5.6,-.3),(7,-.4),(7.8,-1.4)],
        [(-2,-.7),(-2.7,.6),(-4.1,1.4),(-4.5,2.3),(-4,3.2)],
        [(6.9,-.3),(8.8,.5),(10.5,.4),(12.8,-.4),(16,1.2)]
    ]
    samples = []
    for route in routes:
        for (x0,y0),(x1,y1) in zip(route,route[1:]):
            n = int(hypot(x1-x0,y1-y0)*22)
            for j in range(n):
                x = round((17.5+x0+(x1-x0)*j/n)*32)
                y = round((7.5+y0+(y1-y0)*j/n)*32)
                taper = min(1, max(0.0,(x-40)/110), max(0.0,(1070-x)/100))
                if y > 296 and x in range(350,460):
                    taper = min(taper,max(0.0,(346-y)/54))
                r = round((8.0+sin(x*.065)*1.1+sin(y*.1)*1.5)*taper)+1
                samples.append((x,y,r))
    for radius,color in [(5,"93603935"),(2,"c09145"),(0,"e5a353"),(-2,"efb965")]:
        for x,y,r in samples:
            if r+radius > 0:
                oval(x+rand(-2,2),y+rand(-2,2),r+radius,r+radius,color)
    for x,y,r in samples[::2]:
        u,v=x+rand(-r,r),y+rand(-r,r)
        box(u,v,rand(1,6),rand(1,2),pick(["e19d4d","ffda88","e9ac56"]))
        if rand(0,8)==0:
            oval(u,v,3,2,"b47839")
            oval(u,v-1,3,1,"ffdd94")
        if rand(0,2)==0:
            v=y+pick([-1,1])*(r+rand(0,5))
            box(x,v,3,1,"936833")
            box(x+1,v-2,1,2,"859d34")
            box(x-1,v-1,1,1,"c0d745")
    for j in range(15):
        for i in range(34):
            cell = canvas.crop((i*32,j*32,i*32+32,j*32+32))
            if cell.getbbox():
                art[f"trail_{i-17}_{j-7}"] = cell
    del art["draft"]


def effects():
    for i in range(8):
        new("fire_"+str(i),22,28)
        for x,h in [(6,14),(15,16),(10,22)]:
            v=24-h+rand(-2,2)
            q=x+round(3*sin(x+i*tau/8))
            poly("c43a24",x-4,22,q,v,x+4,19,x+3,25,x-3,25)
            poly("ff8622",x-3,22,q,v+4,x+3,20,x+1,25,x-2,25)
            oval(x,22,2,3,"ffd93b")
        poly("fffdac",6,24,11,13+i%3,15,24)
        for k in range(2):
            box(rand(4,17),rand(0,10),1,2,"ffbc28")
        new("butterfly_"+str(i),14,10)
        w=[1,2,4,5,5,4,3,2][i]
        for sign in [-1,1]:
            x=6+sign*w
            poly("543257",6,5,x,1,x+sign,5,x,8,6,6)
            poly("ffb42c",6,5,x,2,x,5,6,6)
            box(x,3,1,1,"fffdb4")
            box(x-sign,6,1,2,"ff7843")
        box(6,4,1,4,INK)
    new("puddle",38,14)
    for x,y,w,h in [(16,7,16,4),(26,8,11,4),(11,4,7,3)]:
        oval(x,y+1,w,h,"2648575c")
        oval(x,y,w,h,"8fdce570")
    box(5,7,12,1,"d7ffff90")
    box(20,10,8,1,"e3faff97")
    box(6,4,5,1,"eeffff9b")
    new("track",6,9)
    oval(3,4,2,4,"fcffffda")
    oval(3,3,2,3,"80a2bcae")
    box(2,6,3,2,"728fafa5")
    new("windows",104,106)
    for x in [19,71]:
        for dx in [0,8]:
            box(x+dx,67,6,14,"ffb439")
            box(x+dx,69,6,11,"ffe263")
            box(x+dx,71,4,7,"fff099")
    oval(52,47,6,6,"ffcf4d")
    box(51,40,2,14,"a95534")
    box(45,46,14,2,"a95534")
    new("campfire_out")
    shadow(16,27,14)
    for x,y in [(6,24),(25,23),(14,28),(20,27),(9,28)]:
        oval(x,y,3,2,INK)
        oval(x,y-1,2,1,"ab9590")
    for x,v in [(5,25),(26,7),(9,18)]:
        line(INK,x,24,v,18,width=5)
        line("a75330",x,24,v,18,width=3)
        line("e78836",x,23,v,17)
        oval(x,24,1,1,"ffce7d")


if __name__ == "__main__":
    trees()
    undergrowth()
    river()
    highlands()
    trails()
    effects()
    write_atlas("valley")
