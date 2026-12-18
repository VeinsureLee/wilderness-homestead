"""Native pixel atlas for farm soil, equipment, workstations and meals."""
import json
from math import sin, cos, tau
from random import Random
from pixel_art import ASSETS, new, box, line, oval, poly, shadow, write_atlas, art, Image
from harvest_art import (ramp, ball, leaf, grain, fruit, G, M, L, DARK, CREAM, WHITE, RED,
                         POTATO, GOLD, BLUE, ORANGE, PINK, BERRY, PURPLE, ICE, AQUA, DRY)

WOOD = ramp('4e282a 75322a a5562f d88841 fdc96c')
JAR = ramp('3a2335 623047 9f4440 c76440 ffab60')
STONE = ramp('372a38 574454 817073 b99c86 edd4ad')
IRON = ramp('2b2537 42374c 655870 8b879d cdcad4')
TEAL = ramp('2d3244 354d61 427684 71b49d b4edc1')
BREAD = ramp('6c3826 a65624 d57e2c efad4e ffdf90')
BOWL = ramp('462433 86302b b84a35 e97437 ffc264')
DISH = ramp('423044 6d5569 968998 d0c1b3 fff4d6')
HERB = ramp('344236 476b3c 71a23a aaca4c dbf686')
CANDY = ramp('5a3041 823b56 be4366 ed6782 ffbcaf')

# Three distinct ground textures in each moisture state. Horizontal ridges align at tile edges.
def earth():
    dry = [
        '935338 b2754d cb9160 dea471 f1bf83',
        '793a2b 98502f b7693b c97c40 e19052',
        '47242a 612f2a 77382a 8e4e30 b97541']
    wet = [
        '613d36 7d503b 996444 ad7851 c89166',
        '512a2b 65332a 81402d 924d32 b46c42',
        '2c1e2d 3e2229 4b292c 63372f 89513c']
    for tier in range(3):
        for mode,palette in [('dry',dry),('wet',wet)]:
            c=ramp(palette[tier])
            for v in range(5):
                rng=Random(812+tier*100+v)
                new(f'soil/{mode}_{tier}_{v}')
                box(0,0,32,32,c[2])
                for y in (2,10,18,26):
                    for i in range(4):
                        dy=0 if i in (0,3) else rng.randrange(-1,2)
                        box(8*i,y+dy,8,3,c[1])
                        box(8*i,y+dy,8,1,c[0])
                        box(8*i,y+dy+4,8,1,c[3])
                        box(8*i+rng.randint(0,3),y+dy+4,rng.randint(1,5),1,c[4])
                    for j in range(7):
                        box(rng.randint(0,30),y+rng.randint(0,5),rng.randint(1,4),1,rng.choice(c[1:4]))
                    if mode=='wet':
                        x=rng.randint(2,22)
                        box(x,y+2,7,1,'7a797b')
                        box(x+1,y+2,3,1,'afbac0')
                if tier==0:
                    for i in range(2):
                        x=rng.randint(4,12)+i*13
                        y=rng.randint(5,14)
                        line(c[0],(x-2,y-3),(x+2,y+2),(x-1,y+7),(x,y+10))
                        line(c[0],(x,y+5),(x-4,y+5),(x-6,y+7))
                        line(c[4],(x+2,y+3),(x+1,y+6))
                    for j in range(4):
                        x,y=rng.randrange(2,29),rng.randrange(2,30)
                        box(x-1,y,4,2,c[0])
                        box(x,y-1,2,2,'dab88e' if mode=='dry' else 'baa083')
                elif tier==2:
                    for j in range(12):
                        x,y=rng.randrange(2,30),rng.randrange(1,30)
                        box(x,y,2,2,c[0])
                        box(x,y,1,1,c[4])
                    for j in range(3):
                        x=4+j*10
                        y=rng.randrange(4,28)
                        line('b4833c',(x-1,y),(x+2,y-1))
                        box(x+1,y-1,2,1,'e3af51')


def panel(x,y,w,h,c):
    box(x,y,w,h,c[0])
    box(x+1,y+1,w-2,h-2,c[1])
    box(x+1,y+1,w-3,h-3,c[2])
    box(x+1,y+1,w-2,1,c[4])
    box(x+1,y+1,1,h-2,c[3])


def pail(x,y,w,h,c):
    box(x-w,y,2*w+1,h,c[0])
    oval(x,y+h-1,w,3,c[0])
    box(x-w+1,y,2*w-1,h,c[1])
    oval(x,y+h-2,w-1,3,c[1])
    box(x-w+1,y,2*w-5,h-1,c[2])
    box(x-w+3,y,3,h,c[3])
    box(x-w+3,y+2,1,3,c[4])
    oval(x,y,w,4,c[0])
    oval(x,y-1,w-1,3,c[3])
    oval(x,y-1,w-3,2,c[0])


def plank(x,y,w,h):
    panel(x,y,w,h,WOOD)
    for dx in range(5,w-2,7):
        box(x+dx,y+1,1,h-2,WOOD[1])
        box(x+dx+1,y+2,1,h-3,WOOD[3])


def appliance(name):
    pic=new('prop/'+name,36,44)
    shadow(16,39,15)
    if name=='compost_bin':
        plank(4,13,28,16)
        panel(3,16,30,15,WOOD)
        oval(18,23,13,5,'65312d')
        for x,y in [(7,22),(11,18),(19,21),(17,17),(25,19),(26,22)]:
            ball(x,y,3,2,WOOD)
            leaf(x,y,-4 if x%2 else 4,-4,2,G if x%2 else L)
        for x in [3,29]:
            panel(x,12,4,27,WOOD)
        for y in [25,32]:
            panel(3,y,30,7,WOOD)
            for x in (5,29):
                box(x,y+2,2,2,IRON[0])
                box(x,y+2,1,1,IRON[4])
        panel(12,25,12,12,CREAM)
        leaf(18,34,-4,-4,2,G)
        leaf(18,33,3,-5,2,HERB)
    if name=='grain_mill':
        plank(5,29,26,10)
        for x in [6,26]:
            panel(x,27,4,13,WOOD)
        for y in [24,17]:
            pail(18,y,14,5,STONE)
        oval(18,16,12,3,STONE[3])
        oval(18,16,4,2,STONE[0])
        for x in range(15,21,2):
            box(x,15,1,1,GOLD[4])
        panel(7,7,4,10,WOOD)
        panel(5,5,8,5,WOOD)
        panel(15,30,7,6,STONE)
        pail(18,36,5,3,WOOD)
        oval(18,35,4,2,CREAM[4])
        grain('wheat',26,11,4,GOLD)
    if name=='pickle_crock':
        ball(18,27,13,13,TEAL)
        box(10,37,16,3,TEAL[0])
        box(11,37,13,1,TEAL[2])
        pail(18,14,10,5,TEAL)
        oval(18,13,11,4,WOOD[0])
        oval(18,12,10,3,WOOD[3])
        poly(RED[1],(5,16),(10,12),(26,12),(31,17),(29,22),(23,18),(19,23),(12,18),(6,20))
        oval(18,13,11,4,RED[3])
        box(7,16,22,2,GOLD[2])
        box(8,16,17,1,GOLD[4])
        panel(15,7,7,5,WOOD)
        panel(13,23,10,11,CREAM)
        leaf(16,31,5,-6,3,DARK,1)
        box(7,25,2,4,TEAL[4])
    if name=='kneading_board':
        for x in [4,27]:
            panel(x,26,5,14,WOOD)
        plank(2,17,32,15)
        panel(1,28,34,6,WOOD)
        for y in (31,):
            box(6,y,3,1,WOOD[4])
            box(25,y,3,1,WOOD[4])
        pail(9,14,6,7,TEAL)
        oval(9,13,4,2,CREAM[4])
        ball(20,23,9,4,CREAM)
        line(WOOD[0],(5,26),(31,16),width=3)
        line(WOOD[4],(5,25),(31,15))
        line(WOOD[0],(11,24),(26,18),width=6)
        line(WOOD[3],(11,23),(26,17),width=4)
        line(WOOD[4],(11,22),(26,16))
    if name=='cookpot':
        for x in [5,24]:
            panel(x,25,7,15,WOOD)
        for x,y in [(14,34),(22,34),(18,32)]:
            ball(x,y,4,5,ORANGE)
            ball(x,y+2,2,3,GOLD)
        for x in [2,27]:
            panel(x,19,7,6,IRON)
            box(x+1,21,5,2,WOOD[1])
        ball(18,22,13,11,IRON)
        box(11,29,12,1,IRON[3])
        pail(18,15,12,5,IRON)
        oval(18,14,10,3,BOWL[2])
        for x,y,col in [(12,13,ORANGE),(17,15,CREAM),(22,13,HERB),(24,15,GOLD)]:
            ball(x,y,2,2,col)
        for x in (13,19):
            line(WHITE[3],(x,10),(x-1,8),(x+1,6),(x,3))
        panel(13,21,11,8,GOLD)
        box(15,23,7,4,WOOD[1])
        for x in [16,19]:
            box(x,23,1,4,GOLD[4])
        box(15,24,7,1,GOLD[4])
    if name=='fryer':
        panel(6,29,24,11,STONE)
        panel(10,31,16,8,JAR)
        for x in [12,17,22]:
            poly(ORANGE[3],(x,37),(x+1,32),(x+4,37))
            box(x+1,36,2,2,GOLD[4])
        pail(18,19,13,9,IRON)
        for x in (1,29):
            panel(x,19,6,5,IRON)
        oval(18,18,11,3,GOLD[2])
        for x in range(10,25,3):
            ball(x,17+x%2,2,2,BREAD)
        line(WOOD[0],(21,19),(31,5),width=4)
        line(WOOD[3],(21,18),(30,5),width=2)
        oval(20,17,5,2,IRON[4])
        box(17,16,7,2,IRON[2])
    if name=='bakery':
        panel(23,5,8,16,JAR)
        panel(21,4,12,5,STONE)
        ball(18,25,15,14,BOWL)
        panel(3,26,31,14,BOWL)
        for y in range(16,37,5):
            w=10 if y<20 else 14
            box(18-w,y,2*w,1,JAR[1])
            for x in range(18-w+3+(y%2)*4,18+w,8):
                box(x,y+1,1,4,JAR[1])
        oval(18,28,11,9,STONE[0])
        oval(18,28,10,8,STONE[3])
        oval(18,29,8,7,IRON[0])
        box(10,29,17,7,IRON[0])
        for k in range(3):
            ball(13+k*5,33-k%2,3,3,ORANGE)
            box(13+k*5,31-k%2,2,3,GOLD[4])
        panel(2,35,32,5,STONE)
    tiny=new('item/'+name,24,24)
    thumb=pic.crop((0,4,36,42)).resize((22,23),Image.Resampling.NEAREST)
    tiny.alpha_composite(thumb,(1,1))

def tool():
    for key,y in [('tool_sickle',0),('item/sickle',-2)]:
        new(key,24,27 if key[0]=='t' else 24)
        line(WOOD[0],(11,25+y),(13,13+y),width=5)
        line(WOOD[3],(10,24+y),(12,12+y),width=2)
        poly(IRON[0],(10,15+y),(14,15+y),(20,12+y),(21,7+y),(18,3+y),(13,2+y),
             (7,3+y),(3,7+y),(9,5+y),(15,6+y),(16,9+y),(13,11+y),(10,11+y))
        line(IRON[3],(6,5+y),(11,3+y),(17,4+y),(20,8+y),(18,11+y),(13,14+y),width=2)
        line('e2faf6',(6,5+y),(12,3+y),(17,4+y),(20,7+y))
        line('cebccd',(11,12+y),(15,12+y),(18,9+y))
        panel(9,13+y,7,5,GOLD)


    for metal,col in [('stone',STONE),('copper',BOWL),('iron',IRON),('gold',GOLD),('diamond',ICE)]:
        new('item/'+metal+'_hoe',24,24)
        line(WOOD[0],(4,21),(16,5),width=5)
        line(WOOD[3],(4,20),(16,4),width=2)
        line(WOOD[4],(4,20),(9,13))
        poly(col[0],(7,3),(19,3),(22,8),(21,15),(15,14),(15,10),(8,8))
        poly(col[2],(9,4),(18,4),(21,8),(20,14),(16,13),(16,9),(9,7))
        line(col[4],(9,4),(18,4),(20,7))
        line(col[3],(16,12),(20,13))
        panel(11,3,5,6,WOOD)
    for prefix,col in [('',TEAL),('copper_',BOWL),('gold_',GOLD),('diamond_',ICE)]:
        new('item/'+prefix+'watering_can',24,24)
        oval(13,8,6,6,col[0])
        oval(13,8,5,5,col[3])
        oval(13,8,4,4,col[0])
        oval(13,8,3,3,'00000000')
        line(col[0],(10,17),(3,9),width=5)
        line(col[3],(10,17),(3,9),width=2)
        line(col[0],(1,11),(5,7),width=3)
        line(col[4],(1,11),(5,7))
        pail(15,11,7,8,col)
        oval(15,10,4,1,ICE[2])
        box(12,16,7,1,col[4])


def staples():
    new('item/raw_meat',24,24)
    ball(10,13,9,7,RED)
    ball(15,10,7,7,RED)
    line(PINK[3],(4,14),(7,10),(12,9),(14,6),(17,6),width=2)
    line(CREAM[3],(4,15),(6,17),(11,16),(14,13),(19,13))
    ball(15,9,3,3,CREAM)
    oval(15,9,1,1,RED[1])
    new('item/fiber',24,24)
    for i in range(6):
        x=i*2
        line(DRY[0],(4+x,21),(10+x//2,11),(5+x,4-i%3),width=3)
        line(DRY[3] if i%2 else DRY[4],(4+x,20),(10+x//2,11),(5+x,4-i%3))
    panel(6,10,12,5,BOWL)
    leaf(12,13,7,-5,2,G)
    new('item/wild_flower',24,24)
    for x,y,petals in [(15,6,PINK),(8,9,WHITE)]:
        line(G[1],(12,22),(x,y),width=2)
        for j in range(5):
            ball(x+round(cos(j*tau/5)*4),y+round(sin(j*tau/5)*4),2,2,petals)
        ball(x,y,2,2,GOLD)
    leaf(12,19,-6,-2,2,G)
    leaf(12,19,6,-5,2,M)
    new('item/mushroom',24,24)
    for x,y,w in [(14,9,8),(6,14,5)]:
        ball(x,y+w//2+2,w//2,w//2+2,CREAM)
        ball(x,y,w,w-2,BREAD)
        oval(x,y+2,w-1,2,WOOD[0])
        oval(x,y+1,w-2,1,CREAM[3])
        box(x-2,y-3,2,1,CREAM[4])


def bag(name,col):
    new('item/'+name,24,24)
    ball(12,14,9,8,col)
    poly(col[0],(8,7),(5,2),(10,3),(12,1),(14,3),(19,2),(16,7))
    poly(col[3],(10,6),(7,3),(11,5),(12,2),(14,5),(17,3),(14,7))
    box(7,6,10,3,WOOD[0])
    box(8,6,8,1,GOLD[3])
    panel(7,10,10,10,CREAM)
    if name=='compost':
        leaf(11,18,4,-6,3,DARK,1)
    elif name=='bone_meal':
        line(IRON[0],(9,17),(15,12),width=3)
        line(WHITE[4],(9,17),(15,12))
        for x,y in [(10,16),(14,13)]:
            box(x-1,y-1,3,3,WHITE[4])
    elif name=='salt':
        poly(ICE[3],(8,16),(12,11),(15,16))
        box(12,13,1,2,WHITE[4])
    else:
        flakes={'flour':GOLD,'cornmeal':ORANGE,'rice_flour':AQUA,'sorghum_meal':RED,'chili_powder':BERRY}
        for j in range(3):
            ball(10+j*2,17-2*j,1,2,flakes[name])


def material_icons():
    for name,col in [('flour',POTATO),('cornmeal',GOLD),('sorghum_meal',JAR),('rice_flour',WHITE),
                     ('salt',ICE),('bone_meal',STONE),('compost',G),('chili_powder',RED)]:
        bag(name,col)
    new('item/manure',24,24)
    for x,y,w in [(12,17,9),(12,13,7),(13,10,4),(15,7,2)]:
        ball(x,y,w,max(2,w//2),WOOD)
    box(6,16,3,1,GOLD[3])
    box(14,12,2,1,GOLD[3])
    new('item/cooking_oil',24,24)
    ball(12,14,7,8,GOLD)
    panel(9,3,7,6,GOLD)
    panel(8,1,9,5,WOOD)
    panel(7,12,11,7,CREAM)
    leaf(11,17,5,-4,2,G)
    line(WHITE[4],(8,10),(7,11),(7,14))
    for name,col in [('dough',CREAM),('pumpkin_dough',ORANGE),('rice_dough',WHITE)]:
        new('item/'+name,24,24)
        if name!='rice_dough':
            ball(12,14,10,6,col)
            ball(13,10,7,5,col)
            line(col[2],(7,10),(9,12),(14,13),(17,12))
            line(col[4],(7,9),(10,11),(13,11))
        else:
            for x,y in [(7,10),(16,10),(12,16)]:
                ball(x,y,5,5,col)
    new('item/noodles',24,24)
    for j in range(5):
        x=j*3
        line(WOOD[0],(x+3,19),(x+6,9),(x+4,4),(x+8,3),(x+9,11),(x+7,20),width=3)
        line(CREAM[3],(x+3,19),(x+6,9),(x+4,4),(x+8,3),(x+9,11),(x+7,20))
    panel(5,11,16,5,BOWL)


def garnish(x,y,col,kind):
    if kind==0:
        ball(x,y,2,2,col)
    elif kind==1:
        box(x-2,y-1,5,4,col[0])
        box(x-1,y-1,3,3,col[3])
        box(x-1,y-1,2,1,col[4])
    elif kind==2:
        leaf(x-2,y+2,4,-4,2,col)
    elif kind==3:
        line(col[0],(x-2,y+2),(x+2,y-2),width=3)
        line(col[3],(x-2,y+2),(x+2,y-2))
    else:
        oval(x,y,3,2,col[1])
        oval(x,y,2,1,col[3])
        box(x,y,1,1,col[4])


def plate(col=DISH):
    ball(12,15,11,6,col)
    oval(12,14,9,4,col[2])
    oval(12,13,8,3,col[4])


def snacks():
    pickled={'pickle':DARK,'kimchi':RED,'pickled_radish':WHITE,'pickled_garlic':CREAM,'pickled_beet':PURPLE,'pickled_pepper':ORANGE}
    for name,col in pickled.items():
        new('item/'+name,24,24)
        pail(12,9,8,10,TEAL)
        box(5,9,15,10,col[1])
        for j in range(3):
            garnish(8+4*j,12+j%2,col,j%2)
            garnish(8+4*j,16-j%2,col,(j+3)%5)
        box(6,9,1,6,'fef2ce')
        panel(5,4,15,5,WOOD)
        box(5,5,15,1,col[4])
    for idx,name in enumerate(['fries','fried_eggplant','fish_cutlet','onion_rings','fried_dough','taro_chips','bread','pumpkin_pie','cornbread','roast_yam','berry_tart','rice_cake','roasted_peanuts']):
        new('item/'+name,24,24)
        plate([TEAL,WHITE,DISH][idx%3])
        if name in ['fries','fried_dough']:
            for k in range(6):
                a=4+k*3
                line(BREAD[0],(a,4+k%3),(a+1,16),width=4)
                line(BREAD[3],(a,4+k%3),(a+1,15),width=2 if idx==0 else 3)
                box(a,5+k%3,1,6,BREAD[4])
            if name=='fries':
                panel(4,12,17,8,RED)
                box(9,14,7,3,GOLD[4])
        elif name in ['fried_eggplant','taro_chips','onion_rings']:
            for x,y in [(7,11),(13,8),(17,13),(10,15)]:
                ball(x,y,4,3,BREAD)
                if name=='onion_rings':
                    oval(x,y,2,1,DISH[3])
                else:
                    oval(x,y,3,1,PURPLE[2] if name=='fried_eggplant' else WHITE[3])
        elif name=='fish_cutlet':
            poly(BREAD[1],(2,5),(6,6),(9,11),(3,13))
            ball(14,12,7,5,BREAD)
            for i in range(3):
                line(BREAD[1],(10+i*3,9),(8+i*3,13))
            leaf(14,19,5,-3,2,M)
        elif name in ['bread','cornbread']:
            c=BREAD if name=='bread' else GOLD
            ball(12,11,10,7,c)
            for x in [7,12,17]:
                line(c[2],(x,6),(x-2,10),width=2)
                line(c[4],(x+1,6),(x-1,10))
        elif name in ['berry_tart','pumpkin_pie']:
            ball(12,13,9,6,BREAD)
            oval(12,11,7,4,ORANGE[3] if name=='pumpkin_pie' else CANDY[2])
            for k in [-1,0,1]:
                if name=='berry_tart':
                    ball(12+k*4,10+abs(k),2,2,BERRY)
                else:
                    line(BREAD[4],(9+k*4,8+abs(k)),(13+k*4,13))
        elif name=='roast_yam':
            for x in [8,15]:
                ball(x,11,5,7,PURPLE)
                ball(x,10,4,5,GOLD)
        elif name=='rice_cake':
            for x in (5,11,17):
                panel(x-2,7+x%3,7,9,CREAM)
                box(x,8+x%3,3,4,BREAD[2])
        else:
            for i in range(8):
                ball(7+(i%3)*5+(i//3)%2,7+(i//3)*4,3,2,BREAD)

def meals():
    # Each row pairs the vessel with a broth and three characteristic ingredients.
    designs=[
        (BOWL,RED,RED,CREAM,M), (JAR,ORANGE,WOOD,RED,WHITE), (TEAL,RED,WHITE,BOWL,GOLD),
        (DISH,CREAM,HERB,BREAD,G), (TEAL,WHITE,CREAM,G,WHITE), (WOOD,WHITE,WHITE,STONE,M),
        (JAR,CREAM,WHITE,BREAD,WHITE), (PURPLE,CANDY,PURPLE,ORANGE,WHITE), (DISH,ORANGE,GOLD,M,ORANGE),
        (RED,RED,WHITE,BOWL,G), (IRON,WHITE,BREAD,TEAL,G), (TEAL,CREAM,ORANGE,G,GOLD),
        (BOWL,RED,BREAD,POTATO,RED), (BOWL,PURPLE,RED,PURPLE,G), (TEAL,CREAM,WHITE,IRON,GOLD),
        (WOOD,ORANGE,GOLD,CREAM,ORANGE), (RED,JAR,JAR,CREAM,BREAD), (DISH,M,G,CREAM,WHITE),
        (WOOD,GOLD,CREAM,GOLD,POTATO), (TEAL,AQUA,WOOD,AQUA,GOLD), (DISH,CREAM,PINK,WHITE,G),
        (IRON,HERB,M,ORANGE,CREAM), (WOOD,G,HERB,WOOD,M), (TEAL,G,DARK,M,HERB),
        (IRON,WHITE,CREAM,WHITE,M), (JAR,HERB,HERB,STONE,G), (DISH,PINK,BERRY,M,ORANGE),
        (TEAL,M,DARK,WHITE,RED), (G,M,WHITE,PINK,HERB), (BOWL,CREAM,BREAD,PURPLE,WHITE),
        (ICE,AQUA,BLUE,G,PURPLE), (PURPLE,PINK,RED,BLUE,BERRY), (PINK,BERRY,RED,PURPLE,M),
        (JAR,ORANGE,IRON,RED,GOLD), (TEAL,GOLD,RED,M,HERB), (IRON,GOLD,BREAD,CREAM,GOLD),
        (WOOD,WHITE,PURPLE,BREAD,BOWL), (DISH,AQUA,CREAM,G,RED), (BOWL,GOLD,BREAD,WHITE,CREAM),
        (TEAL,ORANGE,DARK,GOLD,POTATO)]
    data=json.loads((ASSETS.parent/'data/preparations.json').read_text(encoding='utf8'))
    recipes=[r for r in data['preparations'] if r['station']=='cookpot']
    assert len(recipes)==len(designs)
    for i,(r,cols) in enumerate(zip(recipes,designs)):
        new('item/'+r['output'],24,24)
        cup,base,a,b,c=cols
        if i in [30,32]:
            pail(12,9,7,10,cup)
            box(7,10,11,7,base[2])
            for j,col in enumerate([a,b,c]):
                garnish(9+j*3,12+j%2*2,col,0)
            box(7,9,1,5,WHITE[4])
            line(WHITE[4],(14,9),(17,2),(20,2),width=2)
            leaf(10,8,-5,-5,3,G)
            continue
        if i in (4,5,21,25,26,27,28,34,35,37):
            plate(cup)
            oval(12,13,8,4,base[3])
        else:
            oval(12,20,6,2,cup[0])
            ball(12,14,10,7,cup)
            box(6,16,11,1,cup[4])
            oval(12,11,11,5,cup[0])
            oval(12,10,10,4,cup[4])
            oval(12,10,9,3,base[2])
            if i in [0,1,2,3]:
                for dx in range(3):
                    line(CREAM[4],(5+dx*2,11),(7+dx*2,9),(9+dx*2,10),(14+dx*2,8))
                for k in [0,2]:
                    line(WOOD[0],(14+k,10),(19+k,2))
            elif i%3==1:
                line(WHITE[3],(10,6),(9,4),(10,2))
        if i==34:
            for dy,col in [(3,BREAD),(1,M),(-1,RED),(-3,BREAD)]:
                panel(4,10+dy,16,5,col)
            for x in [7,11,14]:
                box(x,8,1,1,WHITE[4])
        elif i in [4,5,6,7]:
            for x,y in [(6,11),(12,8),(17,12)]:
                ball(x,y,4,3,a if i!=7 else b)
                box(x-1,y-3,2,2,c[3])
        else:
            for k,(x,y,col) in enumerate([(6,11,a),(10,7,b),(16,8,c),(13,11,a),(18,12,b)]):
                garnish(x,y,col,(i+2*k)%5)
        if i not in [4,5,6,7,31,34]:
            leaf(6,9,-3,-4,2,HERB)


def classics():
    for name,bowl,broth in [
        ('hunter_feast',GOLD,BREAD),('pumpkin_soup',TEAL,ORANGE),('mushroom_stew',WOOD,STONE),
        ('meatballs',DISH,BOWL),('grain_porridge',TEAL,CREAM),('veggie_medley',IRON,M)]:
        new('item/'+name,24,24)
        if name in ('hunter_feast','meatballs','veggie_medley'):
            plate(bowl)
        else:
            ball(12,14,10,7,bowl)
            oval(12,11,11,5,bowl[0])
            oval(12,10,10,4,bowl[4])
            oval(12,10,9,3,broth[3])
            line(WHITE[3],(12,6),(11,4),(13,2))
        if name=='hunter_feast':
            leaf(9,13,-5,-6,3,G)
            leaf(17,16,5,-6,3,HERB)
            ball(18,4,2,2,CREAM)
            line(CREAM[3],(13,10),(17,5),width=3)
            ball(11,12,6,5,BREAD)
            line(BREAD[1],(11,9),(9,13))
            line(BREAD[1],(14,9),(12,13))
            ball(5,13,2,2,RED)
        if name=='meatballs':
            for x,y in [(7,11),(12,8),(17,12),(11,14)]:
                ball(x,y,4,3,BOWL)
                box(x,y-2,2,1,GOLD[4])
        if name=='veggie_medley':
            for i,c in enumerate([ORANGE,G,PINK,HERB,GOLD,M,RED]):
                garnish(5+i*2,10+i%3*2,c,i%4)
        if name=='mushroom_stew':
            for x,y in [(8,9),(16,8)]:
                panel(x-2,y,5,5,CREAM)
                ball(x,y-1,4,3,WOOD)
        if name=='pumpkin_soup':
            line(CREAM[4],(6,10),(10,8),(17,9),(13,11),(10,10))
            leaf(16,9,3,-5,2,M)
        if name=='grain_porridge':
            for i in range(6):
                box(6+i*2,9+i%3,2,1,WHITE[4])
            grain('wheat',17,7,4,GOLD)
    new('item/berry_jam',24,24)
    pail(12,9,8,10,CANDY)
    panel(5,4,15,5,BREAD)
    panel(7,11,11,8,WHITE)
    ball(12,15,3,3,BERRY)
    leaf(12,14,3,-3,1,G)


if __name__=='__main__':
    earth()
    for key in ('compost_bin','grain_mill','pickle_crock','kneading_board','fryer','bakery','cookpot'):
        appliance(key)
    tool()
    staples()
    material_icons()
    snacks()
    meals()
    classics()
    write_atlas('kitchen',512)
