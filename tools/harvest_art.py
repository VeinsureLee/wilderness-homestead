"""Draw the field sprites, cutaway roots, harvest icons and seed packets at native resolution."""
import json
from math import cos, sin, tau, hypot
import pixel_art as p
from pixel_art import new, box, line, oval, poly, shadow

CROPS = json.loads((p.ASSETS.parent / 'data/crops.json').read_text(encoding='utf8'))['crops']
# Ramps use a cool ink, warm reflected light and one sun-facing edge.
def ramp(s):
    return tuple(s.split())

GREENS = [ramp(x) for x in [
    '2d4738 42703e 659842 94c345 c9e776', '274940 337653 5aa557 85cc66 c4ef93',
    '36412f 5b7134 91a83b bdd953 e7f896', '243e40 366664 508f71 83ba82 b7dc96',
    '32453d 497857 72a96c a4d480 d4eb9e', '3b3b42 5c5644 889549 b9c05a e6d977',
    '413936 705137 b58732 d9b749 f7e777', '214344 326953 499558 70ba5e a8de77']]
G, M, L, S, F, A, DRY, DARK = GREENS
RED = ramp('602746 9d2941 dc3a40 f76443 ffa96c')
PINK = ramp('732d4e a83458 e2526d fa8791 ffcdb4')
BERRY = ramp('542546 872956 be3461 eb5b72 ffab95')
PURPLE = ramp('40274d 582f72 854599 b674c3 ebb5dd')
BLUE = ramp('323056 453877 6354ad 9182dc ced4ff')
ICE = ramp('324459 557891 7ab4c5 b2e2e2 ecfff1')
CREAM = ramp('6d4745 9e7561 d2ac82 fbe4ad fffddd')
WHITE = ramp('554555 928185 d1c3a4 f7eaca ffffea')
GOLD = ramp('763f2e a15e29 da8b20 f4be34 ffea73')
ORANGE = ramp('752d2b ae4827 de6825 fd9729 ffce5d')
POTATO = ramp('674033 955633 c37b3e e9aa57 f8d788')
AQUA = ramp('214543 32756a 5aa78a 89d19c bcebb7')
BURGUNDY = ramp('572640 772342 af2b55 d04968 f38474')
HERB = ramp('244238 426037 698a3a 90b746 cfe06d')
SOIL = ramp('603628 8a4930 b76a3a d69350 f4c47c')
RICE = ramp('734533 916538 c98d48 ebb657 ffed9e')
PALE = ramp('445945 69855d a4be73 d2df92 f4f6b2')

# Leaf and fruit varieties chosen individually for every species.
COLORS = {
    'radish': (M, PINK), 'potato': (G, POTATO), 'carrot': (DARK, ORANGE),
    'beet': (S, BURGUNDY), 'sweet_potato': (A, BERRY), 'daikon': (M, WHITE),
    'garlic': (S, CREAM), 'onion': (F, POTATO), 'peanut': (L, GOLD),
    'taro': (M, CREAM), 'ginger': (G, RICE), 'turnip': (F, PURPLE),
    'lettuce': (L, L), 'cauliflower': (S, CREAM), 'winter_cabbage': (S, PALE),
    'broccoli': (S, DARK), 'spinach': (DARK, M), 'chives': (G, G),
    'kale': (S, S), 'scallion': (S, AQUA), 'celery': (F, F),
    'wheat': (L, GOLD), 'rice': (G, RICE), 'barley': (F, CREAM),
    'corn': (G, GOLD), 'sorghum': (A, RED),
    'pea': (M, G), 'cucumber': (G, DARK), 'tomato': (DARK, RED),
    'green_bean': (L, HERB), 'grape': (A, PURPLE), 'snow_pea': (F, PALE),
    'berry_crop': (G, RED), 'blueberry': (S, BLUE), 'eggplant': (M, PURPLE),
    'chili': (G, RED), 'strawberry': (DARK, RED), 'cranberry': (A, BERRY),
    'bell_pepper': (G, ORANGE), 'summer_melon': (M, G), 'pumpkin': (G, ORANGE),
    'zucchini': (L, DARK), 'wax_gourd': (G, AQUA), 'sunflower': (L, GOLD),
    'tulip': (M, PINK), 'snow_lotus': (S, ICE), 'lavender': (S, BLUE),
    'chrysanthemum': (A, ORANGE)}
BLOSSOM = {
    'pea': WHITE, 'grape': HERB, 'tomato': GOLD, 'green_bean': PURPLE, 'snow_pea': PINK,
    'eggplant': PURPLE, 'blueberry': ICE, 'potato': PURPLE, 'cranberry': PINK,
    'sweet_potato': PINK, 'peanut': GOLD, 'zucchini': GOLD, 'cucumber': GOLD}


def stalk(x, y, a, b, color=G, thick=1):
    line(color[0], (x, y), (a, b), width=thick+1)
    line(color[2], (x, y), (a, b), width=thick)


def leaf(x, y, dx, dy, w, col, curl=0):
    """A stepped, asymmetric leaf with a fine central vein."""
    length = max(1, hypot(dx, dy))
    def at(t, off=0):
        a = off + curl*4*t*(1-t)
        return (round(x + t*dx - a*dy/length), round(y + t*dy + a*dx/length))
    side = 1 if dx < 0 else -1
    def body(r, offset):
        return [at(0), at(.25, -r*.67), at(.57, -r), at(.8, -r*.65),
                at(1-offset), at(.78, r*.6), at(.47, r), at(.2, r*.7)]
    poly(col[0], *body(w, 0))
    poly(col[2], *body(max(.6, w-1), .075))
    poly(col[3], at(.1), at(.35, side*(w-1)), at(.65, side*(w-.9)), at(.87), at(.52))
    line(col[1], at(.05), at(.45), at(.76))
    line(col[4], at(.34, side*(w-.6)), at(.51, side*(w-.75)))


def ball(x, y, w, h, col, shine=True):
    oval(x, y, w, h, col[0])
    oval(x, y, w-1, h-1, col[1])
    if w >= 3 and h >= 3:
        oval(x, y-1, w-1, h-2, col[2])
        oval(x-1, y-h//3, w-2, max(1, h//2), col[3])
    if shine:
        box(x-w//2, y-h//2, 1 + int(w >= 4), 1 + int(w >= 7), col[4])


def blossom(x, y, col=WHITE, r=2):
    for a, b in [(0,-1),(1,0),(0,1),(-1,0)]:
        box(x+a*r-1, y+b*r-1, 3, 3, col[0])
        box(x+a*r-1, y+b*r-1, 2, 2, col[3 if b > 0 else 4])
    box(x-1, y-1, 2, 2, 'fcb435')
    box(x-1, y-1, 1, 1, 'fff38b')


def calyx(x, y, col=G):
    line(col[0],(x-3,y),(x,y+1),(x+3,y-1))
    box(x-1,y-2,2,3,col[1])
    box(x-2,y-1,4,1,col[3])


def petal_head(name,x,y,r,col):
    if name == 'tulip':
        poly(col[0], (x-r,y-r),(x-2,y-r+2),(x,y-r-1),(x+3,y-r+2),(x+r,y-r),
             (x+r,y+1),(x+2,y+r),(x-2,y+r),(x-r,y+1))
        for dx,dy,k in [(0,-1,2),(2,0,3),(-2,0,2)]:
            poly(col[k], (x+dx,y-r+dy),(x+dx+2,y+dy),(x,y+r-1),(x+dx-2,y+dy))
        line(col[4], (x-r+1,y-r+2),(x-2,y+1),(x+1,y+2))
        return
    count = 12 if name == 'sunflower' else 10
    for i in range(count):
        a = i*tau/count
        dx, dy = round(cos(a)*r), round(sin(a)*r)
        line(col[0], (x,y), (x+dx,y+dy), width=4 if r > 6 else 3)
        line(col[3], (x,y), (x+dx,y+dy), width=2)
        box(x+dx-1,y+dy-1,2,1,col[4])
    if name == 'sunflower':
        ball(x,y,r//2+1,r//2+1,ramp('602d27 713521 8a4127 af5b28 d98038'))
        for dx,dy in [(-2,-1),(0,-2),(2,-1),(-1,1),(1,1)]:
            box(x+dx,y+dy,1,1,'f1aa44')
    else:
        for i in range(7):
            a = i*tau/7
            ball(x+round(cos(a)*r*.5),y+round(sin(a)*r*.5),2,2,col)
        ball(x,y,2,2,GOLD)


def frame(x,y,w,h):
    """Reusable chestnut trellis, planted posts and knotted twine."""
    for a in (x-w//2, x+w//2):
        box(a-1,y-h,3,h+1,'59322c')
        box(a,y-h,1,h,'bb6c34')
        box(a-1,y-h+1,1,h-3,'f0ad50')
        box(a-1,y-h,3,1,'71352d')
    for h2 in (h-3, round(h*.55), round(h*.24)):
        yy = y-h2
        box(x-w//2-2,yy-1,w+5,3,'542e26')
        box(x-w//2-2,yy-1,w+4,1,'e59848')
        box(x-w//2-1,yy,w+1,1,'a65932')
        for k in (x-w//2,x+w//2):
            line('ffda7c',(k-1,yy+1),(k+1,yy-1))
            box(k,yy+2,2,1,'673228')

def cob(x,y,r):
    h = r*2
    ball(x,y,r,h,GOLD)
    for i in range(1-h,h-1,2):
        for j in range(1-r,r,2):
            if i*i + j*j*4 < (h-1)**2:
                box(x+j,y+i,1,1,GOLD[4 if j<1 else 2])
    leaf(x,y+h, r+2,-h-1,2,L,-1)
    leaf(x,y+h,-r-2,-h+1,2,G,1)


def grain(name,x,y,r,col):
    if name=='rice':
        line(col[1],(x-4,y+4),(x-2,y-4),(x+2,y-5),(x+4,y-3),(x+4,y+3))
        for i in range(7):
            ball(x+3+(i%2)*2,y-3+i,1,2,col)
        return
    if name == 'sorghum':
        for i in range(-3,4):
            for j in range(-1,2):
                if abs(i)+abs(j) < 4:
                    ball(x+2*j+i%2, y+i*2, 1, 1, col)
        return
    if name=='barley':
        for i in range(-2,3):
            line(col[3],(x+i,y+1),(x+i*2,y-r-5))
    for i in range(r+1):
        a = 1 if i%2 else -1
        line(col[0],(x,y+i*2-r+2),(x+2*a,y+i*2-r),width=3)
        line(col[3],(x,y+i*2-r+1),(x+2*a,y+i*2-r-1),width=2)
        box(x+2*a,y+i*2-r-1,1,1,col[4])
    box(x,y-r-2,1,3,col[3])


def fruit(name, x, y, r, col):
    if name in ['pea','snow_pea','green_bean','cucumber','zucchini','chili','eggplant']:
        h = r*2
        w = r if name in ['eggplant','zucchini','cucumber'] else max(1,r-1)
        centers=[]
        for i in range(-h,h):
            a = x+round((i/h)**2 * (2 if name in ['chili','green_bean','cucumber'] else -2))
            b = y+i
            taper = 1-abs(i/h)**3
            if name=='eggplant':
                taper *= .85+.35*i/h
            if name=='chili':
                taper = min(taper,(h-i)/h)
            m = max(0,round(taper*w))
            centers.append((a,b,m))
            box(a-m-1,b,2*m+3,1,col[0])
        for a,b,m in centers[1:-1]:
            box(a-m,b,m*2+1,1,col[1])
            box(a-m,b,m+1,1,col[2])
            box(a-m+1,b,m//2,1,col[3])
        if name in ['pea','snow_pea']:
            for (a,b,m) in centers[2:-1:3]:
                oval(a,b,1,1,col[3])
                box(a-1,b,1,1,col[4])
        else:
            box(x-w+1,y-h//2,1,h//2,col[4])
            if name in ['cucumber','zucchini']:
                for i in range(-h+3,h-1,3):
                    box(x+w-1,y+i,1,1,col[3])
        calyx(x,y-h+1)
    elif name in ['grape','blueberry','berry_crop','cranberry']:
        offsets = [(-1,-1),(1,-1),(0,0),(-1,1),(1,1),(0,2)] if name=='grape' else [(-1,-1),(1,-1),(0,1)]
        for dx,dy in offsets:
            a,b = x+dx*(r-1),y+dy*(r-1)
            ball(a,b,r,r,col)
            if name=='blueberry':
                box(a+1,b-1,1,1,col[0])
    elif name == 'strawberry':
        for i in range(-r,r+2):
            w = min(r,r+2+i,max(0,round((r+1-i)*.75)))
            box(x-w-1,y+i,2*w+3,1,col[0])
            box(x-w,y+i,2*w+1,1,col[2 if i<r-1 else 1])
            if i%2:
                for k in range(-w+1,w,3):
                    box(x+k,y+i,1,1,'ffdb7b')
        calyx(x,y-r)
    elif name=='bell_pepper':
        for i in [-1,1,0]:
            ball(x+i*r//2,y,r//2+1,r+int(i==0),col)
        calyx(x,y-r)
    elif name=='pumpkin':
        for i in [-1,1,0]:
            ball(x+i*r//2,y,r//2+1,r-1+int(i==0),col)
        line('4f4327',(x+1,y-r+2),(x,y-r-2),(x+3,y-r-3),width=3)
        line('acc04e',(x,y-r+1),(x,y-r-2),(x+2,y-r-3))
    elif name in ['summer_melon','wax_gourd']:
        h = r-1 if name=='summer_melon' else r-3
        ball(x,y,r+1,h,col)
        for i in [-1,0,1]:
            a=x+i*(r//2)
            line(col[1 if name=='summer_melon' else 3],(a-i*2,y-h+1),(a+i,y-1),(a+i,y+1),(a-i*2,y+h-1),width=2)
        box(x-r//2,y-h//2,4,1,col[4])
    else:
        ball(x,y,r,r-1 if r>3 else r,col)
        if name=='tomato':
            calyx(x,y-r+1)


def sprouts(name,col,idx):
    if name in ('rice','wheat','barley','garlic','onion','corn','scallion','chives','sorghum','ginger','tulip'):
        for k in [-1,1,0]:
            h = 6+(idx+k*2)%4
            leaf(16+k,37, k*(3+idx%2),-h,2,col,k)
    else:
        stalk(16,37,16,32,col)
        w = 5+idx%3
        leaf(16,34,-w,-2-idx%2,2,col)
        leaf(16,33,w,-3-idx%3,2+idx%2,col)
        if idx%3==1:
            box(15,29,2,4,col[3])
    oval(16,38,3,1,SOIL[1])


def rosette(name,x,y,r,col):
    for i in range(8):
        a=(i*3+2)%8*tau/8
        dx,dy=round(cos(a)*r),round(sin(a)*r*.68-2)
        if name in ('kale','lettuce','broccoli','cauliflower'):
            for k in (-1,1):
                ball(x+dx+k,y+dy-1,3,2,col,False)
        leaf(x,y,dx,dy,round(r*.33),col)
    if name=='spinach':
        leaf(x,y+2,2,-r,4,F)
    elif name in ('kale','lettuce','winter_cabbage'):
        ball(x,y-2,r//2,r//2,PALE if name=='winter_cabbage' else col)
        for dx in (-1,1):
            leaf(x,y+3,dx*(r//2+1),-r//2,3,col,dx)
        if name=='winter_cabbage':
            for dx in (-3,0,3):
                line('dff0b1',(x,y+3),(x+dx,y-3))
    elif name in ('broccoli','cauliflower'):
        cc = CREAM if name=='cauliflower' else DARK
        for dx,dy in [(0,-6),(-4,-4),(4,-4),(-2,-1),(2,-1),(0,-3)]:
            ball(x+dx,y+dy,3,3,cc)
            box(x+dx+1,y+dy-1,1,1,cc[4])
    elif name == 'snow_lotus':
        petal_head(name,x,y-4,r//2,ICE)


def tuft(name,x,y,h,col,cut=False):
    for k in (-3,3,-1,1,-2,2,0):
        d = h - (k*k*3+k*7)%max(h//3,1)
        a = x+k
        b = a + k*(1 if cut else 2)
        yy = y-d
        if name in ('garlic','scallion','onion','celery','chives'):
            line(col[0],(a,y),(a+k,y-d//2),(b,yy),width=3)
            line(col[3],(a,y),(a+k,y-d//2),(b,yy))
            line(col[4],(a,y),(a,y-min(d,4)))
            if name=='celery' and not cut:
                for t in [-1,1]:
                    leaf(b,yy+2,t*4,-3,2,col)
            if name=='onion' and h>16:
                line(col[2],(b,yy),(b-3,yy+4))
        else:
            leaf(a,y,b-a,-d,2+(k%2),col,k//2)


def roots(name,x,y,h,col,stage):
    if name in ('garlic','onion'):
        tuft(name,x,y,h,col)
        if stage>=3 and name=='garlic':
            line(col[1],(x,y),(x,y-h-4),(x+4,y-h-5),(x+5,y-h-3),(x+3,y-h-2),width=2)
        return
    if name=='ginger':
        for k in (-1,1,0):
            stalk(x+k*3,y,x+5*k,y-h+abs(k)*3,col)
            for i in range(h//5):
                leaf(x+4*k,y-3-4*i,(-1)**(i+k)*6,-3,2,col)
        return
    if name=='sweet_potato':
        for side in [-1,1]:
            line(A[0],(x,y),(x+side*10,y-1),(x+side*13,y-7))
    for k in (-2,2,-1,1,0):
        a=x+k*(3 if stage==2 else 4)
        b=y-h+abs(k)*3+(k+1)%3
        axis = BERRY if name in ('beet','sweet_potato') else col
        stalk(x,y,a,b,axis)
        if name=='carrot' or name=='daikon':
            for i in range(3 if stage>2 else 2):
                for side in [-1,1]:
                    leaf(a-k*i//2,b+i*3,side*4,-3,1 if name=='carrot' else 2,col)
        elif name in ('potato','peanut','sweet_potato','taro'):
            w=5 if name=='taro' else 3
            for i in range(1 if stage==2 or name=='taro' else 2):
                for side in [-1,1]:
                    leaf(a-k*i,b+i*6,side*(w+1),-4,w-1 if name=='peanut' else w,col,side)
        else:
            leaf(x+k,y-2,a-x-k,b-y,3+(stage>=3),col, k)
            if stage==4:
                line(axis[3],(x+k,y-2),(a,b))
    if stage==3 and name in ['potato','peanut','sweet_potato']:
        for a,b in [(-6,0),(2,-3),(7,2)]:
            blossom(x+a,y-h+b,BLOSSOM[name],1)

def below(name,x,y,r,col):
    if name in ('carrot','daikon'):
        for i in range(r*2+1):
            w=max(0, round((1-i/(r*2))*r*.78))
            box(x-w-1,y+i,w*2+3,1,col[0])
            box(x-w,y+i,w*2+1,1,col[2])
            box(x-w,y+i,max(w,1),1,col[3])
            if i%3==1:
                box(x-w,y+i,2,1,col[1])
        box(x,y+2*r,1,2,col[1])
    elif name in ('turnip','radish','beet','onion','garlic'):
        line(col[1],(x,y+r),(x-1,y+r+2),(x+1,y+r+3))
        if name=='garlic':
            for j in (-1,1,0):
                ball(x+j*(r//2),y,r//2+1,r-1,col)
            box(x-1,y-r-2,3,4,col[3])
        else:
            ball(x,y,r,r,col)
            if name in ('turnip','radish'):
                for j in range(0,r):
                    w=max(0, round((r*r-j*j)**.5)-1)
                    box(x-w,y+j,w*2+1,1,WHITE[3 if j<r-2 else 2])
            if name=='onion':
                for j in [-1,1]:
                    line(col[1],(x,y-r),(x+j*r//2,y),(x,y+r-1))
    elif name=='ginger':
        for i in range(-2,3):
            ball(x+i*r//2,y-(i%2)*r//2,r//2+1,r//2+1,col)
    elif name=='peanut':
        for j in [-1,1]:
            ball(x+j*(r//2),y+j*(r//3),r//2+1,r//2+1,col)
            box(x+j*(r//2),y+j*(r//3),1,1,col[0])
    else:
        ball(x,y,r+1,max(2,r-1),col)
        if name=='taro':
            for i in range(-r+2,r-1,2):
                box(x+i,y-r//2,1,r,SOIL[1])
        else:
            box(x+1,y-1,1,1,col[1])
            box(x-2,y+1,1,1,col[1])


def cutaway(name,stage,col):
    new(f'root/{name}_{stage}',32,14)
    for y,cc in enumerate(['512b2a','65312a','773b2a','87442e']):
        box(0,y*3,32,4,cc)
    box(0,12,32,2,'572b27')
    for k in range(11):
        box((k*7+1)%32, (k*k+3*k+7)%12, 1+k%2,1,SOIL[k%3])
    if stage==0:
        oval(16,2,2,1,SOIL[4])
        return
    for k in [-2,-1,0,1,2]:
        line('d49458',(16,0),(16+k*stage,4),(16+k*stage+1,2*stage+2))
    if stage>1:
        if name in ('potato','peanut','ginger','taro','sweet_potato'):
            if name=='potato':
                col=ramp('421e18 bd6b2e e79938 ffc955 fff099')
            for dx,dy in [(-10,5),(10,4),(0,8)]:
                below(name,16+dx,dy,stage if stage==4 else stage-1,col)
        else:
            below(name,16,1 if name in ['carrot','daikon'] else 3,stage+1,col)


def grains(name,y,s,col,fc):
    h=[0,0,14,24,28,27][s] - int(name=='barley')*2
    if name=='corn':
        h+=6
        stalk(16,y,16,y-h,col,3)
        for k in range(2+min(s-1,3)*2):
            a = (-1)**k
            leaf(16,y-3*k,a*(13-k//2),-7-k%3,3,col,-a*3)
        if s in (3,4):
            for i in (-1,0,1):
                line(GOLD[3],(16,y-h+3),(16+i*4,y-h-2+abs(i)),width=2)
                box(15+i*4,y-h-2+abs(i),2,2,CREAM[3])
        if s==4:
            cob(10,y-17,3)
            cob(22,y-23,3)
        return
    stem = DRY if s==4 else col
    if name == 'rice':
        oval(16,37,11,3,'496b7299')
        box(4,37,6,1,'a2dae0')
        box(17,39,7,1,'73c1c2')
    for i,k in enumerate([-2,2,-1,1,0]):
        a = 16+k*(3 if name=='rice' else 4)
        b = y-h+2*abs(k)+(k%2)*2
        stalk(16+2*k,y,a,b,stem)
        leaf(16+k*2,y-2,5*(-1)**i,-h//2,2,stem)
        if s>=3:
            grain(name,a,b,4 if name=='barley' else 5,fc if s==4 else L)
    for k in (-1,1):
        leaf(16,y,11*k,-h//2,2,stem,-2*k)


def climb(name,y,s,col,fc):
    h=17 if s==2 else 31
    stem=[(16,y),(14,y-6),(18,y-12),(13,y-18),(15,y-24),(20,y-30),(18,y-33)]
    if s==2:
        stem=stem[:4]
    line(col[0],*stem,width=3)
    line(col[3],*stem,width=1)
    for i in range(2 if s==2 else 4):
        a=1 if i%2 else -1
        b=y-4-i*8
        line(col[0],(16,b+2),(16+a*8,b-2),(16+a*10,b-4),(16+a*9,b-6),(16+a*7,b-5))
        for k in [-1,1]:
            w=3+(name in ['grape','cucumber'])
            leaf(16+k*2,b,k*(8+i%3),-4+i%2,w,col,k)
        leaf(16+a*8,b-2,4*a,4,2,col)
        if s==3 or (s==5 and i==3):
            if name=='grape':
                fruit(name,16+a*6,b,2,HERB)
            else:
                blossom(16+a*7,b-1,BLOSSOM[name])
    if s==4:
        if name=='tomato':
            for a,b in [(10,29),(22,24),(11,16),(22,9),(15,33)]:
                fruit(name,a,b,4 if b in [29,16,24] else 3,fc)
        elif name=='grape':
            for a,b in [(9,27),(23,21),(12,12)]:
                fruit(name,a,b,3,fc)
        else:
            for a,b in [(8,26),(23,18),(16,11),(18,30)]:
                fruit(name,a,b,3 if name=='cucumber' or a==8 else 2,fc)


def shrub(name,y,s,col,fc):
    low=name in ['strawberry','cranberry']
    h=(9 if low else 17) + (0 if s==2 else (2 if low else 7))
    if low:
        line(col[0],(3,37),(15,36),(28,38),(30,34),width=2)
        leaf(27,37,4,-5,2,col)
    for k in (-1,1,0):
        a=16+k*7
        b=y-h+abs(k)*5
        stalk(16,y,a,b,col)
        for i in range(2 if low or s==2 else 3):
            for d in [-1,1]:
                leaf(a-k*i,b+6*i,d*(6+i%2),-5,2+int(name in ['eggplant','strawberry']),col,d)
    poses=[(10,30),(20,33),(24,27)] if low else [(8,23),(15,15),(23,21),(17,29)]
    if s in [3,5]:
        for a,b in poses[::1 if s==3 else 3]:
            blossom(a,b,BLOSSOM.get(name,WHITE),2 if s==3 else 1)
    if s==4:
        for i,(a,b) in enumerate(poses):
            r={'eggplant':3,'chili':2,'bell_pepper':4,'strawberry':3}.get(name,2)
            if name=='eggplant' and i==3:
                continue
            fruit(name,a,b,r,fc)


def trailing(name,y,s,col,fc):
    line(col[0],(2,y),(6,y-2),(17,y-1),(25,y-5),(30,y-3),(28,y-1),width=2)
    for dx,dy in [(-6,-8),(0,-12),(6,-8),(-7,-3),(7,-2)]:
        if s==2:
            dx,dy=dx//2,dy//2
        stalk(16,y,16+dx,y+dy,col)
        leaf(16+dx,y+dy,6 if dx>0 else -6,-6,4,col)
    if s>=3:
        blossom(23,25,GOLD,1)
        leaf(12,34,-8,2,3,col)
    if s!=5:
        if s==3 and name=='zucchini':
            petal_head('squash',12,30,4,GOLD)
        elif s==3 or s==4:
            r=4 if s==3 or name=='zucchini' else 9
            fruit(name,16,30,r,fc if s==4 else HERB)

def flowers(name,x,y,s,col,fc,small=False):
    if name=='snow_lotus':
        rosette(name if s==4 else 'spinach',x,y-4,7 if s==2 or small else 11,col)
        if s==3:
            ball(x,y-10,3,4,ICE)
        return
    h=11 if small else (14 if s==2 else (27 if name=='sunflower' else 22))
    for k in ([-1,1,0] if name in ('lavender','chrysanthemum') and not small else [0]):
        a=x+k*8
        b=y-h+abs(k)*4
        stalk(x,y,a,b,col,2 if name=='sunflower' else 1)
        for t in [-1,1]:
            leaf(x+k*2,y-2-(t+1)*2,t*(6 if small else 9),-7,3,col,t)
        if s==4:
            if name=='lavender':
                for i in range(6):
                    ball(a+(-1)**i,b+4-i*2,2,2,fc)
            else:
                r={'tulip':5,'sunflower':7,'chrysanthemum':5}[name]
                petal_head(name,a,b,r,fc)
        elif s==3:
            ball(a,b,3,4,fc)
            leaf(a,b+4,-3,-4,2,col)
        elif s==5:
            leaf(a,b+5,4,-3,2,col)


def crop(c,idx,s):
    name,kind=c['id'],c['growth']
    col,fc=COLORS[name]
    if kind in ('tuber','root','bulb'):
        cutaway(name,s,fc)
    new(f'crop/{name}_{s}',32,44)
    shadow(15,38,6 if s<2 else 12)
    if kind=='trellis':
        frame(16,37,20,34)
    if s==0:
        for j in [-1,1,0]:
            a,b=16+j*6,37+((j+idx)%3)-1
            oval(a,b,4,2,SOIL[0])
            oval(a,b-1,4,1,SOIL[2])
            box(a-2,b-2,3,1,SOIL[3])
            box(a-1,b-1,2+idx%2,2,fc[3 if j==0 else 2])
            box(a-1,b-1,1,1,fc[4])
        return
    if s==1:
        sprouts(name,col,idx)
        return
    if kind in ('root','tuber','bulb'):
        h=10 if s==2 else (15 if s==3 else 19)
        if kind=='tuber' and s==4:
            col=DRY if name in ('potato','ginger') else A
        roots(name,16,36,h,col,s)
        if s>2:
            if kind!='tuber':
                ball(16,37,3 if s==3 else 6,3 if s==3 else 5,fc)
                box(14,33,4,2,col[2])
            for dx in [-8,7,0]:
                b=38+int(dx==0)*2
                oval(16+dx,b,4,2,SOIL[0])
                oval(16+dx,b-1,4,1,SOIL[2])
                box(14+dx,b-2,3,1,SOIL[3])
            if s==4 and kind=='tuber':
                line('6a372c',(11,40),(14,37),(13,35),(16,34),width=1)
                line('643125',(21,40),(19,37),(21,35),width=1)
    elif kind in ('floret','head','cut'):
        if name in ('chives','celery','scallion') or s==5:
            tuft(name,16,37,5 if s==5 else (s*5 + int(name=='scallion')*4),col,s==5)
        else:
            rosette(name if s==4 else 'young',16,31,7 if s==2 else 12,col)
            if s==3:
                ball(16,29,4,3,fc)
    elif kind in ('grain','paddy','stalk'):
        grains(name,37,s,col,fc)
    elif kind=='trellis':
        climb(name,37,s,col,fc)
    elif kind in ('runner','bush'):
        shrub(name,37,s,col,fc)
    elif kind=='vine':
        trailing(name,37,s,col,fc)
    elif kind=='flower':
        flowers(name,16,37,s,col,fc)


def icon(c):
    name,kind=c['id'],c['growth']
    col,fc=COLORS[name]
    pic=new('item/'+c['produce_id'],24,24)
    if kind in ('root','tuber','bulb'):
        if kind in ('root','bulb'):
            for k in [-1,1,0]:
                leaf(12,9,k*6,-7+abs(k)*2,2,col,k)
            below(name,12,8 if name in ('carrot','daikon') else 14,6,fc)
        else:
            for x,y in [(9,10),(15,15)]:
                below(name,x,y,6,fc)
    elif kind in ('floret','head','cut'):
        if name in ('chives','celery','scallion'):
            tuft(name,12,21,15,col)
            box(7,15,11,3,'7c4329')
            box(7,15,11,1,'f2b651')
        else:
            rosette(name,12,14,10,col)
    elif kind=='flower':
        flowers(name,12,20,4,col,fc,True)
    elif kind=='stalk':
        cob(12,12,5)
    elif kind in ('grain','paddy'):
        for k in [1,-1,0]:
            x,y=12+5*k,9+abs(k)*2
            stalk(12,21,x,y,col)
            grain(name,x,y,4 if name=='barley' else 5,fc)
        box(9,17,7,2,'8a472b')
        box(9,17,6,1,'f7ba49')
    else:
        leaf(12,8,7,-6,3,col)
        r={'tomato':8,'grape':4,'berry_crop':4,'blueberry':4,'cranberry':4,
           'pea':4,'snow_pea':4,'green_bean':4,'chili':4,'eggplant':4,'cucumber':4,
           'zucchini':4,'strawberry':6,'summer_melon':9,'wax_gourd':9}.get(name,7)
        fruit(name,12,12 if name in ['grape','pumpkin'] else 13,r,fc)
    bag=new('item/'+c['seed_id'],24,24)
    box(3,2,18,21,'542e2f')
    box(4,3,16,19,'c18246')
    box(5,3,14,17,'f2c275')
    box(5,6,14,13,'ffedba')
    box(4,3,16,3,fc[1])
    box(5,3,14,2,fc[3])
    for k in range(6,20,3):
        box(k,3,1,2,fc[4])
    box(5,20,14,1,fc[2])
    mini=pic.resize((14,14),p.Image.Resampling.NEAREST)
    bag.alpha_composite(mini,(5,5))


if __name__=='__main__':
    assert set(COLORS)=={c['id'] for c in CROPS}
    for i,c in enumerate(CROPS):
        for stage in range(6 if c['regrow_days'] else 5):
            crop(c,i,stage)
        icon(c)
    new('item/trellis',24,24)
    frame(12,21,14,19)
    leaf(5,17,6,-6,2,G)
    leaf(17,8,5,-4,2,G)
    p.write_atlas('harvest', 768)
