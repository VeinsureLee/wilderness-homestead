"""Generate native pixel sprites for the pasture and the three wildlife zones."""
import json,csv
from pixel_art import ASSETS, new, box, line, oval, poly, shadow, write_atlas, Image
from kitchen_art import panel, plank, pail, WOOD, IRON, BREAD, TEAL, JAR, GOLD, CREAM, G, WHITE, RED, PURPLE, ball, leaf
D='38222e'
ink='221c2a'
colors={
'hen':'fff2c2','silkie':'fdad56','duck':'327c65','goose':'fff9dc','cow':'fff1cc','sheep':'fff3db',
'pig':'fb9d89','goat':'e9c7a2','bunny':'fff6dc','wild_rabbit':'b08a68','dog':'c67636','cat':'e7a047',
'badger':'766b67','owl':'a67762','ox':'ab6338','horse':'b96639','falcon':'6079a9',
'pheasant':'ad522a','bison':'764337','wolf':'6f7488','deer':'d67d3c','oak_boar':'834738',
'bee':'f6b83d','spider':'69416f','beetle':'34d6c5','wild_goat':'b59173','crab':'766181','bat':'714b86'}
def shade(c,a):
    return ''.join('%02x'%min(255,int(int(c[i:i+2],16)*a)) for i in (0,2,4))
def blob(x,y,w,h,c):
    oval(x,y,w,h,D)
    oval(x,y,w-1,h-1,shade(c,.68))
    oval(x-1,y-1,w-2,h-2,c)
    if w>=5: box(x-w//2,y-h+2,w//2,1,shade(c,1.28))
def eye(x,y):
    box(x,y,2,3,ink)
    box(x,y,1,1,'ffffda')
for id,c in colors.items():
    for frame in range(2):
        new(id+str(frame),48,40)
        x,y=24,25-frame
        if id in ('bee','spider','crab','beetle','bat'):
            if id=='bat':
                for s in [-1,1]:
                    poly(D,(x,y),(x+s*10,y-10),(x+s*21,y-13+frame*14),(x+s*17,y+5),(x+s*12,y+2),(x+s*8,y+6))
                    poly(c,(x,y),(x+s*10,y-8),(x+s*19,y-10+frame*12),(x+s*16,y+2),(x+s*11,y))
                    poly(D,(x+s*2,y),(x+s*6,y-11),(x+s*6,y))
            else:
                for s in [-1,1]:
                    for k in range(3):
                        line(D,(x+s*4,y+k),(x+s*(10+k*2),y-6+k*4),(x+s*(15+k),y+3+k*3-frame),width=2)
                    if id=='crab':blob(x+s*14,y-6+frame*3,5,5,'d35a46')
                    if id=='bee':blob(x+s*6,y-7-frame*4,6,5,'c5e7d5')
            blob(x,y,10,8,c)
            if id=='bee':box(21,y-6,4,13,D)
            if id=='crab':poly('afa4bf',(16,y),(21,y-7),(27,y-5),(30,y))
            if id=='beetle':line('e6ffc1',(19,y-4),(22,y-6),(27,y-4),width=2)
            for t in [-3,3]:box(x+t,y+1,2,2,'ffcd67' if id!='beetle' else D)
            continue
        bird=id in ('hen','silkie','duck','goose','pheasant','falcon','owl')
        if bird:
            for s in [-1,1]:
                box(x+4*s+frame*s,30,2,6,'9c4926')
                box(x+4*s+frame*s,35,4,1,'fac54e')
            poly(D,(18,y),(6,y-8),(9,y+1),(19,y+5))
            poly(shade(c,.75),(17,y),(8,y-6),(11,y+1),(18,y+3))
            blob(22,y,11,8,'fff2cc' if id=='duck' else c)
            if id=='goose':box(27,y-13,5,14,c)
            h=y-(12 if id=='goose' else 7)
            if id in ('silkie','hen','pheasant'):
                for k in range(3):blob(27+3*k,h-6-k%2,2,3,'e44334')
            blob(30,h,7,6,c if id!='pheasant' else '2f7867')
            if id in ('owl','falcon'):
                for side in [-1,1]:
                    poly(D,(25,y),(24+side*22,y-13+frame*18),(24+side*19,y+3+frame*10),(23,y+6))
                    poly(c,(25,y),(24+side*20,y-10+frame*18),(24+side*17,y+1+frame*10),(23,y+4))
                blob(25,y-8,8,7,'edd89f')
                for i in [21,27]:eye(i,y-10)
                box(24,y-7,3,3,'e88636')
            else:
                eye(32,h-2)
                box(36,h,5,3,'aa5425')
                box(36,h,5,2,'ffbd44')
                blob(20,y,7,5,shade(c,.87))
                if id in ('silkie','pheasant'):line('26818d',(17,y),(5,y-5),(1,y-7),width=3)
            continue
        small=id in ('bunny','wild_rabbit','cat','badger')
        large=id in ('horse','ox','bison','cow')
        r=7 if small else (14 if large else 11)
        h=5 if small else (9 if large else 7)
        y=34-h-(5 if large else 2)-frame
        for side in [-1,1]:
            for j in range(2):
                foot=22+side*(r-4)+j*3+side*frame*(2 if j else -2)
                box(foot-2,y+2,4,35-y,D)
                box(foot-1,y+2,2,33-y,shade(c,.75 if j else .55))
        line(D,(23-r,y),(17-r,y-6),(15-r,y+1-frame*3),width=3)
        line(c,(23-r,y),(17-r,y-6),(15-r,y-frame*3))
        blob(22,y,r,h,c)
        if id=='sheep':
            for k in range(4):blob(14+k*5,y-4-k%2,5,5,c)
        if id=='cow':
            oval(18,y-4,5,4,D)
            oval(26,y+2,3,4,D)
        if id=='deer':
            for k in range(4):box(15+k*3,y-4+k%2*3,2,2,'fff3cd')
        u=22+r-1
        v=y-(10 if id in ['horse','deer','goat','wild_goat'] else 4)
        if v<y-5:
            line(D,(u-4,y),(u-2,v),width=10)
            line(c,(u-3,y),(u-1,v),width=7)
        if id in ['ox','bison','oak_boar','horse']:blob(u-6,v+1,7,7,shade(c,.6))
        for side in [-1,1]:
            e=u+4*side
            if id in ['bunny','wild_rabbit']:
                blob(e,v-7,3,8,c)
                box(e-1,v-12,2,7,'eb957a')
            elif id in ['ox','bison','cow','goat','wild_goat','deer']:
                line(D,(e,v-2),(e+4*side,v-6),(e+4*side,v-10),width=4)
                line('ffdb92',(e,v-2),(e+4*side,v-6),(e+4*side,v-10),width=2)
                if id=='deer':line('f0b664',(e+3*side,v-6),(e+side,v-11),width=2)
            else:
                poly(D,(e-4,v),(e,v-10),(e+4,v))
                poly(c,(e-2,v),(e,v-8),(e+2,v))
        blob(u,v,7,7,c if id!='sheep' else '815143')
        if id in ['cat','badger']:
            for i in [-3,0,3]:box(u+i,v-6,2,4,D)
        if id=='dog':blob(u-5,v-1,4,6,'743d2e')
        if id in ['cow','pig','ox','oak_boar','bison']:
            blob(u+4,v+3,5,3,'f79783' if id in ['cow','pig'] else 'ac7255')
            for i in [3,6]:box(u+i,v+3,1,2,D)
        else:
            box(u+5,v+1,3,2,D)
        eye(u+1,v-2)
        if id=='oak_boar':box(u+6,v+1,2,4,'fff5ea')
        if id in ['goat','wild_goat']:box(u+2,v+6,3,4,'f6ddbe')
new("nest",32,24)
oval(16,17,13,5,D)
for i in range(3):blob(10+6*i,12-i%2*3,4,5,'ffeac4')
for i in range(3):line(WOOD[i+1],(4,13+i),(12,18+i),(22,17+i),(29,13+i),width=2)
data=json.loads((ASSETS.parent/'data/pasture.json').read_text(encoding='utf8'))
for i,item in enumerate(data['items']):
    id=item['id']
    if item['category']=='structure':
        img=new('prop/'+id,42,50)
        shadow(21,45,18)
        plank(5,22,32,22)
        panel(13,26,16,18,WOOD)
        box(16,29,10,14,WOOD[0])
        if id in ['trough','trap','collector','pigpen']:
            pail(21,31,18,10,WOOD)
            if id=='trap':
                for k in range(8):box(7+k*4,19,2,21,IRON[2])
            else:
                for k in range(5):ball(9+6*k,30,4,3,[G,GOLD,CREAM][i%3])
        else:
            roof=[JAR,TEAL,GOLD,PURPLE][i%4]
            for k in range(7):
                width=8+k*2
                panel(21-width,5+k*3,2*width,5,roof)
            panel(14,16,14,11,CREAM)
            box(18,19,6,6,roof[2])
            box(20,19,2,6,CREAM[4])
            box(18,21,6,2,CREAM[4])
        tiny=new('item/'+id,24,24)
        tiny.alpha_composite(img.resize((21,24),Image.Resampling.NEAREST),(1,0))
        continue
    new('item/'+id,24,24)
    col=[CREAM,TEAL,RED,BREAD,GOLD,PURPLE][i%6]
    if id.endswith('egg'):
        blob(12,12,7,9,['fff1ca','acdacc','e6a668','dfdfea'][i%4])
        box(9,7,2,3,'ffffff')
    elif id.endswith('milk'):
        pail(12,9,8,10,TEAL if id=='milk' else JAR)
        oval(12,8,6,2,'fffbdf')
    elif id.endswith('dung') or id=='rich_fertilizer':
        pail(12,9,9,10,WOOD)
        ball(12,7,6,4,WOOD)
        leaf(13,16,4,-4,2,col)
    elif id.endswith('down') or id in ['feather','bat_wing','harness']:
        leaf(5,19,13,-15,5,col)
        line('ffdf91',(4,21),(17,6))
    elif item['category']=='food':
        pail(12,12,10,6,col)
        for k in range(3):ball(7+5*k,10-k%2*3,4,3,[GOLD,RED,CREAM,G][(i+k)%4])
        leaf(15,10,5,-5,2,G)
    elif id in ('horn','tusk','fang','bone','antler','sting'):
        line(D,(4,18),(14,14),(19,5),width=6)
        line(CREAM[3],(4,18),(14,14),(19,5),width=4)
    elif id in ('wool','fur','silk','icebag','bandage'):
        for k in range(4):ball(7+k%2*8,8+k//2*7,6,5,WHITE)
        box(10,4,3,16,col[2])
    elif id.endswith('saddle') or id in ['lead','whistle','shoes']:
        pail(12,9,9,8,WOOD)
        panel(8,10,8,8,GOLD)
    else:
        ball(12,12,9,8,col)
        panel(8,6,8,11,WOOD if i%2 else IRON)
        box(10,8,4,6,col[4])
write_atlas('animals',512)
