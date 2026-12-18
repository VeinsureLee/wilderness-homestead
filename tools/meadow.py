from PIL import Image,ImageDraw
from random import Random
from pathlib import Path
import math
rng=Random(729)
rand=rng.randint
pick=rng.choice
assets={}
def new(name,w=32,h=32):
    global im,d
    im=assets[name]=Image.new("RGBA",(w,h))
    d=ImageDraw.Draw(im)
def box(x,y,w,h,c):
    d.rectangle((x,y,x+w-1,y+h-1),'#'+c)
def oval(x,y,w,h,c):
    d.ellipse((x-w,y-h,x+w,y+h),'#'+c)
def poly(c,*pts):
    d.polygon(pts,'#'+c)
def line(c,*pts):
    d.line(pts,'#'+c)
def shadow(x,y,r):
    oval(x,y,r,max(2,r//4),'25453c52')
    oval(x-1,y,r*2//3,max(1,r//6),'32233850')
def blades(x,y,s,a,b,c):
    for i in range(-2,3):
        h=rand(s//2,s)
        u=x+i*2
        poly(a,u-2,y,u+i,y-h,u+2,y)
        line(b,u,y-2,u+i,y-h)
        line(c,u+i,y-h,u+i,y-h+1)
def flower(x,y,col):
    for u,v in [(0,-1),(1,0),(-1,0),(0,1)]:box(x+u,y+v,1,1,col)
    box(x,y,1,1,'ffb634')
for ground,pal in {
 'grass':'98ca60 8dc258 83b752 b5d966 70a64f d5e97c',
 'savanna_grass':'d5ca64 cdc05b bfb050 ebdb76 af9746 f8e995',
 'forest_floor':'5b9957 548f54 4b8650 77ab58 40764d 95c762',
 'snow':'dfedf5 d4e7f3 c8dfef f5ffff aecce7 ffffff',
 'fall':'dfb659 d8aa53 cb9943 f2c766 b58743 ffdf88'
}.items():
    a,b,c,e,f,g=pal.split()
    for v in range(24):
        new('tile/'+ground+'_'+str(v))
        box(0,0,32,32,a)
        for i in range(rand(1,5)):
            x,y=rand(4,27),rand(4,27)
            oval(x,y,rand(3,7),rand(1,3),b)
            box(x-4,y+2,4,1,c)
            box(x+2,y-2,3,1,e)
        for i in range(rand(0,3)):
            x,y=rand(5,26),rand(6,28)
            box(x-3,y,6,1,c)
            for j in [-2,0,2]:
                h=rand(1,3)
                box(x+j,y-h,1,h,f if j==0 else c)
                box(x+j-1,y-h,1,h,g if j==0 else e)
        if v in (3,13,19) and ground!='snow':
            for i in range(3):
                x,y=rand(4,27),rand(5,26)
                box(x-1,y,3,2,c)
                flower(x,y-1,pick(['fff4d2','ffdf58','fff7b9']))
for v in range(12):
    new('tile/water_'+str(v))
    box(0,0,32,32,'3b9fc1')
    for i in range(5):
        x,y=rand(0,24),rand(0,30)
        box(x,y,rand(4,12),2,'3795ba')
        box(x+2,y,rand(2,7),1,'52b6cc')
        if i==1 and v%2:line('ade7de',x,y,x+3,y,x+4,y-1,x+6,y-1)
ink='492d35'
wood='995035'
honey='e59449'
cream='ffe4a0'
green='214e40 286544 398342 5da43c 89c538 b7db4c e3ec81'
def crown(x,y,r,p,k):
    # irregular overlapping leaf tiers
    for i in range(15):
        t=i*math.tau/15
        u=x+round(r*.76*math.cos(t))
        v=y+round(r*.56*math.sin(t))
        w=rand(r//4,r//2)
        oval(u,v,w,w,p[0])
        oval(u,v-1,w-1,w-1,p[1])
    oval(x,y,r,r*2//3,p[1])
    for i in range(34):
        u=rand(-r,r)
        v=rand(-r*3//4,r*2//3)
        if u*u+v*v*1.4>r*r: continue
        z=max(1,min(4,k-round((u*.42+v)*2/r)))
        a,b=x+u,y+v
        oval(a,b,4,3,p[z])
        oval(a-1,b-1,3,2,p[z+1])
        box(a-2,b-3,3,1,p[z+2])
        box(a+2,b-2,2,1,p[z+1])
for suffix,pal in [('',green),('_summer','18483c 216047 307847 43973f 6eb63a 9aca40 cfe862'),('_autumn','672e37 933b31 bb4927 e16a24 f6992b ffc444 ffe181'),('_winter','394968 416483 52859b 84acbe b1d3ea deeff9 ffffff')]:
    new('prop/tree'+suffix,72,90)
    shadow(38,82,23)
    poly(ink,29,42,43,42,42,71,49,82,42,81,40,85,34,82,24,84,30,73)
    poly(wood,31,50,40,50,40,76,45,80,40,78,39,82,34,80,27,82,32,73)
    line(honey,30,80,34,74,33,67,35,58)
    line('673434',38,80,37,70,39,63)
    for x,y,r,k in [(35,47,18,2),(53,46,12,2),(18,46,13,3),(33,34,16,3),(48,30,12,3),(23,28,13,3),(35,17,13,4)]:
        crown(x,y,r,pal.split(),k)
for fruit in [False,True]:
    new('prop/berry_bush'+('' if fruit else '_empty'),36,32)
    shadow(18,27,15)
    crown(18,17,13,green.split(),3)
    if fruit:
        for x,y in [(8,17),(15,10),(18,21),(26,15),(23,9)]:
            oval(x,y,3,3,'803148')
            oval(x,y-1,2,2,'ed3746')
            box(x-1,y-2,2,1,'ffba84')
for name in ['grass_tuft','wild_flower']:
    new('prop/'+name)
    shadow(16,28,12)
    for x,y in [(10,26),(22,26),(16,29)]:
        blades(x,y,rand(9,16),'377445','65a932','ceea52')
    if name=='wild_flower':
        for x,y,c in [(9,12,'fff2cd'),(15,19,'ff8d8a'),(21,9,'ffcc44'),(24,18,'fffada')]:
            oval(x,y,3,3,'8c5a39')
            oval(x,y-1,3,3,c)
            flower(x,y-1,'fff7ba')
for name,col in [('rock',None),('iron_vein','aed6e0'),('gold_vein','ffc23a'),('copper_vein','f28755'),('diamond_vein','60ffea'),('pebble_pile',None)]:
    new('prop/'+name)
    shadow(16,27,15)
    for x,y,r in ([(8,25,5),(16,20,6),(23,25,4)] if name=='pebble_pile' else [(16,17,13)]):
        def facet(c,*points):
            poly(c,*[round((x if i%2==0 else y)+t*r/13) for i,t in enumerate(points)])
        facet('433849',-13,5,-10,-5,-3,-10,6,-9,12,-3,13,7,6,11,-7,11)
        facet('73647a',-12,4,-9,-5,-3,-9,5,-8,11,-3,11,6,5,9,-6,9)
        facet('a39496',-12,4,-9,-5,3,-5,4,3,-2,8,-7,8)
        facet('cec0af',-9,-5,-3,-9,5,-8,8,-4,2,-2,-6,-2)
        facet('f3ddbb',-9,-5,-3,-9,2,-8,-5,-6,-7,-4)
        facet('52485d',4,4,11,0,10,6,5,9,-4,9)
        if col:
            for u,v in [(10,16),(17,21),(21,13)]:
                poly(ink,u-4,v,u,v-4,u+4,v,u,v+5)
                poly(col,u-3,v,u,v-3,u+3,v,u,v+3)
                box(u-1,v-2,2,2,'fff9ca')
new('prop/twig_pile')
shadow(16,27,12)
for a,b,c,e in [(5,19,26,26),(6,28,22,15),(11,24,25,22)]:
    for i,color in enumerate([ink,wood,honey,ink]):line(color,a,b-i,c,e-i)
def timber(x,y,w,h):
    box(x,y,w,h,ink)
    box(x+1,y+1,w-2,h-2,wood)
    box(x+1,y+1,w-2,1,honey)
    box(x+1,y+1,1,h-2,honey)
    if w>10:
        for i in range(w//7):
            box(rand(x+2,x+w-6),rand(y+2,y+h-2),4,1,pick(['74392d','b96532']))
        for u in [x+2,x+w-3]:box(u,y+2,1,1,cream)
new('prop/shop_stall',64,68)
shadow(32,61,30)
for x in (8,50):timber(x,12,6,47)
for i in range(4):timber(5,39+i*6,54,7)
for x,c in [(15,'fa6141'),(31,'ffbf29'),(47,'8abd39')]:
    for u,v in [(x-4,36),(x+4,36),(x,31)]:
        oval(u,v,5,5,ink)
        oval(u,v,4,4,c)
        box(u-2,v-2,2,1,cream)
        box(u,v-5,3,2,'4a793b')
timber(3,39,58,6)
for i in range(7):
    x=1+9*i
    a,b,c=('af3742','eb5041','ff9060') if i%2==0 else ('d69558','ffdb90','fff5cd')
    poly(ink,7+i*7,4,14+i*7,4,x+8,17,x+8,22,x+6,25,x+2,25,x,22,x,17)
    poly(b,8+i*7,5,13+i*7,5,x+7,18,x+1,18)
    box(x+1,17,7,6,a)
    box(x+2,22,5,2,a)
    box(x,16,9,2,c)
    line(c,8+i*7,6,x+1,15)
timber(6,2,51,5)
timber(22,45,20,14)
for y in [49,54]:box(29,y,6,1,cream)
box(31,48,2,9,'ffda54')
box(29,50,2,2,'ffda54')
box(33,52,2,2,'ffda54')
new('prop/farmhouse',104,106)
shadow(52,98,49)
for y in range(46,96,6):
    timber(7,y,90,7)
    box(10,y+2,84,4,'e59954')
for x in (7,90,38,60):timber(x,49,6,50)
for x in (17,69):
    timber(x,64,18,21)
    box(x+2,66,14,16,'ffbb49')
    box(x+2,68,14,13,'ffe78c')
    box(x+8,66,2,16,wood)
    timber(x-3,81,24,5)
    for i in range(6):
        oval(x+i*3,80,3,2,'45833a')
        flower(x+i*3,78,pick(['ff6547','fff4db']))
timber(43,65,18,34)
for x in range(46,60,4):box(x,67,1,29,honey)
box(55,82,3,3,'ffdc62')
timber(36,96,32,6)
timber(72,4,14,32)
timber(70,2,18,6)
for j in range(8):
    x,y=24-j*3,9+j*5
    box(x,y,104-x*2,9,ink)
    for i in range(x+1,103-x,9):
        w=min(8,103-x-i)
        box(i,y+1,w,6,pick(['c24532','db5230','be3e32']))
        box(i,y+4,w,2,'f47237')
        box(i,y+6,w,1,'943036')
timber(2,52,100,6)
poly(ink,26,56,52,27,78,56)
poly(honey,30,55,52,31,74,55)
for i in range(4):line(wood,26,54+i,52,26+i,78,54+i)
oval(52,47,8,8,ink)
oval(52,47,6,6,'ffdc66')
box(51,40,2,14,wood)
box(45,46,14,2,wood)
for face in ('down','up','right','left'):
    new('face/'+face,16,16)
    rows=[
    '.....kkk..k.....',
    '...kkhhohkkk....',
    '..khhoogghhhk...',
    '.khogghhoohhhk..',
    '.khhhhohhohhbbk.',
    'khhobhhbhhbhbbk.',
    'kbbhbhhbbhbbbk..',
    'kbbbtbbttbttbk..',
    '.kbtstssssssbk..',
    '.kbtseessessbk..',
    '.ktsskksskkstk..',
    '..ktppssssppk...',
    '...ksssssssk....',
    '....ktttttk.....',
    '.....kkkkk......']
    if face=='up':rows[6:]=['kbhhbhhhhbhhbbk.','kbhhhbhhhhbhbbk.','kbbhhbhhbhhbbbk.','.kbbbbbhbbbbbk..','.ktbbbbbbbbbt k.'.replace(' ',''),'..kbbbbbbbbbk...','...kkbbbbkkk....','.....ktttk......','......kkk.......']
    if face in ('right','left'):rows[7:]=['kbbbhbbbttbttk..','kbbbbbbtsssssk..','.kbbttbtssseek..','.kbbtsstssskksk.','..kbbttsssppsk..','...kbbtssssssk..','....kkttttkkk...','......kkkk......']
    for y,row in enumerate(rows):
        for x,key in enumerate(row):
            if key!='.':box(15-x if face=='left' else x,y,1,1,dict(k='382434',b='693234',h='a74729',o='d9672f',g='ffae50',s='ffda9b',t='e69360',p='f48362',e='653844')[key])
new('menu',480,270)
for y in range(148):
    f=(y//7)*7/147
    box(0,y,480,1,''.join('%02x'%round(a+(b-a)*f) for a,b in zip((62,153,199),(255,233,170))))
oval(72,59,21,21,'fff5bb')
for i in range(20):
    x,y=rand(0,480),rand(20,104)
    for j in range(5):
        r=rand(4,14)
        oval(x+10*j,y-r//2,r+4,r//2,'ffefd4')
for j,c in enumerate(['8ab5b5','589797','327e76','96bf4d','78b13d']):
    for x in range(480):
        y=round(117+j*21+math.sin(x*.029+j*4)*15+math.sin(x*.075)*4+rand(-2,2))
        box(x,y,1,270-y,c)
        if j==2 and x%4==0:poly(c,x-4,y,x,y-rand(5,20),x+4,y)
for i in range(500):
    x,y=rand(0,479),rand(175,269)
    box(x,y,rand(2,6),1,pick(['9fcc4a','c4d954','619b38']))
    if i%6==0:flower(x,y,pick(['fff09b','fff4ed','ff9973']))
for key,x,y in [('tree',-23,100),('tree',426,86),('farmhouse',343,112),('tree',-12,143),('berry_bush',29,213),('tree',437,148),('berry_bush',413,220)]:
    im.alpha_composite(assets['prop/'+key],(x,y))
for x in range(0,480,28):
    timber(x,242,30,5)
    timber(x,253,30,5)
    timber(x,237,6,29)
for x in range(0,480,6):
    blades(x,270,rand(6,19),'226143','448a3d','b4d34a')
    if rand(0,2)==0:flower(x,rand(250,266),'ffe69b')
for seed,cid,fruit,shine in [
    ('radish','radish','ef4660','fff7df'),('berry','berry_crop','d82d49','ff9d74'),
    ('wheat','wheat','efa43b','fff193'),('pumpkin','pumpkin','ef6924','ffb72b'),
    ('melon','summer_melon','348540','a2d449'),('cabbage','winter_cabbage','5fc096','d7ffea')]:
    new('item/'+seed+'_seed',24,24)
    box(4,2,16,20,ink)
    box(5,3,14,18,'c98449')
    box(6,4,12,15,'ffe6a1')
    box(5,4,14,2,'f5ab55')
    box(5,6,14,1,'713932')
    box(5,18,14,2,wood)
    oval(12,13,4,4,ink)
    oval(12,13,3,3,fruit)
    box(10,12,3,2,shine)
    line('40723b',9,8,12,10,15,8)
    for stage in range(3):
        new(f'crop/{cid}_{stage}')
        shadow(16,27,6+stage*3)
        if stage==2 and seed=='wheat':
            for x,y in [(8,10),(14,4),(19,8),(24,6)]:
                box(x,y,2,27-y,'8c4b29')
                box(x,y,1,26-y,fruit)
                for j in range(5):
                    a=x+(-1 if j%2 else 1)
                    oval(a,y+j*2,2,2,'b96327')
                    oval(a,y+j*2-1,1,1,shine)
            continue
        for i in range(stage+1):
            y=22-i*5
            box(15,y,2,27-y,'2d5a36')
            for sign in [-1,1]:
                x=16+sign*(4+i*2)
                poly('255637',16,y,x+sign*4,y-7,x+sign*3,y,16,y+3)
                poly('64af36',16,y,x+sign*3,y-5,x+sign*2,y,16,y+1)
                line('bddd49',x+sign*2,y-4,16,y)
        if stage<2:continue
        if seed=='berry':
            for x,y in [(9,18),(17,13),(22,20),(14,23)]:
                oval(x,y,3,3,ink)
                oval(x,y,2,2,fruit)
                box(x-1,y-1,2,1,shine)
        elif seed=='radish':
            oval(16,21,6,6,ink)
            oval(16,21,5,5,fruit)
            oval(16,23,4,3,shine)
            box(13,18,3,1,shine)
        else:
            oval(16,20,10,8,ink)
            oval(16,20,9,7,fruit)
            for x in [11,16,21]:
                oval(x,20,3,6,shine)
                oval(x+1,21,2,5,fruit)
            box(15,10,3,5,'385632')
            box(15,10,1,4,'9bc345')
new('item/berry',24,24)
for x,y in [(12,9),(7,15),(16,16)]:
    oval(x,y,5,5,ink)
    oval(x,y,4,4,'ad2247')
    oval(x-1,y-1,3,3,'ef4145')
    box(x-2,y-3,2,2,'ffbe85')
poly('538639',12,6,4,2,7,6,12,7,19,2,15,2)
for name,pal in [('tilled_dry','bd7041 9f5134 e39550 803f30'),('tilled_wet','80402d 66352c a65632 532834')]:
    for v in range(3):
        new('tile/'+name+'_'+str(v))
        a,b,c,e=pal.split()
        box(0,0,32,32,a)
        for y in (5,13,21,29):
            for x in range(0,32,4):
                h=y+rand(-1,0)
                box(x,h,4,3,b)
                box(x,h-1,4,1,c)
            for i in range(4):
                box(rand(1,29),y+1,2,1,e)
for v in range(4):
    new('bank/'+str(v),32,11)
    for x in range(0,32,2):
        depth=round(4+math.sin(x*.4+v)*1.2)
        box(x,0,2,depth+5,'63d6ca98')
        box(x,0,2,depth+2,'5ab8b6')
        box(x,0,2,depth,'a66038')
        box(x,0,2,depth-2,'f5c361')
        box(x,depth-2,2,1,'db9144')
        if rand(0,4):box(x,depth+1,2,1,'d2fff2')
atlas=Image.new('RGBA',(512,1024))
x=y=row=0
regions=[]
for key,sprite in sorted(assets.items(),key=lambda pair:-pair[1].height):
    w,h=sprite.size
    if x+w>512:x,y,row=0,y+row,0
    atlas.paste(sprite,(x,y))
    regions.append(f'\t"{key}": Rect2({x}, {y}, {w}, {h}),')
    row=max(row,h)
    x+=w
assert y+row<=1024
base=Path(__file__).resolve().parents[1]/'game/assets'
atlas.save(base/'meadow.png')
(base/'meadow.gd').write_text('extends RefCounted\n# Generated by tools/meadow.py\nconst REGIONS := {\n'+'\n'.join(regions)+'\n}\n')

