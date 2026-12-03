"""Offline texture bake for the miniature sets. Nothing in this module runs on device."""
from PIL import Image, ImageFilter, ImageDraw
from pathlib import Path
from functools import lru_cache
import numpy as np

SIZE=1536
BOUNDS=(-110.,110.,-115.,12.) # Greater than the full diagonal of the outdoor camera frustum.

# Allocate most texels to the playable part of the continuous surface.
X_KNOTS=(BOUNDS[0],-9.,-2.15,2.15,9.,BOUNDS[1])
Z_KNOTS=(BOUNDS[2],-16.,-2.7,2.8,7.,BOUNDS[3])
U_KNOTS=(0.,.032,.13,.87,.968,1.)
V_KNOTS=(0.,.036,.13,.87,.97,1.)
SOURCE=Path(__file__).parent/'pet-world-source'

def path_lights(kind):
    if kind=='beach':
        return [(x,float(shore(x))+.19,.064) for x in (-1.38,-.77,.61,1.40)]
    return [(-.94,1.04,.101),(.99,.72,.101),(-.85,.31,.084),(.86,-.11,.084),(-.78,-.47,.075)]

@lru_cache(maxsize=2)
def material(name):
    data=np.asarray(Image.open(SOURCE/(name+'.jpg')).convert('L'),dtype=np.float32)
    data-=np.average(data)
    return data/max(18,float(data.std()))

def detail(name,x,z,size):
    tex=material(name)
    return np.clip(tex[(z/size*tex.shape[0]).astype(np.int32)%tex.shape[0],
        (x/size*tex.shape[1]).astype(np.int32)%tex.shape[1]],-2.2,2.2)

def lamp_pool(kind):
    x0,x1,z0,z1=-1.85,1.85,-1.35,1.55
    x,z=np.meshgrid(np.linspace(x0,x1,384),np.linspace(z0,z1,288))
    mask=np.zeros_like(x)
    for cx,cz,_ in path_lights(kind):
        mask+=np.exp(-(((x-cx)/.18)**2+((z-cz)/.21)**2))
    mask*=np.clip(np.minimum((x-x0)/.07,(x1-x)/.07),0,1)*np.clip(np.minimum((z-z0)/.07,(z1-z)/.07),0,1)
    rgba=np.zeros((*mask.shape,4),np.uint8)
    rgba[:,:,:3]=[255,197,112] if kind=='beach' else [255,210,128]
    rgba[:,:,3]=np.uint8(np.clip(mask*.53,0,.58)*255)
    return Image.fromarray(rgba),(x0,x1,z0,z1)

def beach_prop_bake(shade):
    """An independent plate avoids leaving the umbrella or dock light on the ground when hidden."""
    bounds=(-1.26,.30,-.05,1.22) if shade else (.67,1.82,-2.16,-.77)
    x0,x1,z0,z1=bounds
    x,z=np.meshgrid(np.linspace(x0,x1,168),np.linspace(z0,z1,168))
    if shade:
        dist=((x+.53)/.61)**2+((z-.61)/.51)**2
        mask=np.clip((1.05-dist)/.57,0,1)*.25
        color=(43,30,25)
    else:
        mask=np.exp(-(((x-1.24)/.23)**2+((z+1.41)/.35)**2))*.20
        color=(247,179,95)
    rgba=np.zeros((*mask.shape,4),np.uint8)
    rgba[:,:,:3]=color
    rgba[:,:,3]=np.uint8(mask*255)
    return Image.fromarray(rgba),bounds

def atmosphere(kind, night):
    """Paint a softly layered sky plate; the 3D horizon can move across it."""
    width,height=960,720
    x,y=np.meshgrid(np.linspace(0,1,width,dtype=np.float32),np.linspace(0,1,height,dtype=np.float32))
    beach=kind=='beach'
    zenith,horizon=(
        ((28,41,68),(135,137,155)) if night else ((168,204,211),(226,218,195))
    ) if beach else (
        ((28,40,46),(110,135,130)) if night else ((178,207,199),(223,228,193))
    )
    t=np.clip(y/.57,0,1)**.8
    sky=np.array(zenith)*(1-t[...,None])+np.array(horizon)*t[...,None]
    def cloud(cx,cy,rx,ry,amp,seed):
        wav=.006*np.sin(x*25+seed)+.003*np.sin(x*48+seed)
        field=np.exp(-(((x-cx)/rx)**2+((y-cy-wav)/ry)**2))
        return field*amp
    if beach:
        streaks=(cloud(.21,.235,.34,.019,.65,1)+cloud(.83,.308,.25,.013,.48,3)
            +cloud(.58,.378,.46,.016,.35,7)+cloud(.06,.425,.23,.011,.30,9))
        light=np.array([23,25,32] if night else [45,34,22])
    else:
        streaks=(cloud(.29,.40,.31,.075,.50,4)+cloud(.82,.47,.27,.045,.75,7)
            +cloud(.53,.25,.42,.037,.25,6))
        light=np.array([16,22,23] if night else [33,28,22])
    sky+=streaks[...,None]*light
    # Subtle dithering keeps the long colour ramp from banding.
    sky+=np.random.default_rng(73).normal(0,.46,(height,width,1))
    plate=Image.fromarray(np.uint8(np.clip(sky,0,255)))
    if beach and night:
        draw=ImageDraw.Draw(plate)
        rng=np.random.default_rng(199)
        for sx,sy,tone in zip(rng.uniform(.05,.95,47),rng.uniform(.055,.27,47),rng.uniform(.12,.49,47)):
            i,j=int(sx*width),int(sy*height)
            old=np.asarray(plate.getpixel((i,j)))
            draw.point((i,j),fill=tuple(np.int32(old*(1-tone)+np.array([226,222,209])*tone)))
    return plate

def shore(x):
    # The local curve is continued as a gentle diagonal instead of wrapping a plinth.
    return -.64+.16*x+.14*np.sin(x*2.4)+.12*np.sin(x*.87)

def bake(kind,night,groups):
    x0,x1,z0,z1=BOUNDS
    def px(x,z):
        return (float(np.interp(x,X_KNOTS,U_KNOTS))*(SIZE-1),float(np.interp(z,Z_KNOTS,V_KNOTS))*(SIZE-1))
    rng=np.random.default_rng(21 if kind=='beach' else 37)
    x,z=np.meshgrid(np.interp(np.linspace(0,1,SIZE),U_KNOTS,X_KNOTS).astype(np.float32),np.interp(np.linspace(0,1,SIZE),V_KNOTS,Z_KNOTS).astype(np.float32))
    def rgb(value):
        return np.array([int(value[i:i+2],16) for i in (0,2,4)],dtype=np.float32)
    def mix(a,b,t):
        t=np.clip(t,0,1)[...,None]
        return (1-t)*rgb(a)+t*rgb(b)
    grain=rng.normal(0,.9,(SIZE,SIZE)).astype(np.float32)
    tide=shore(x)
    if kind=='beach':
        dz=z-tide
        sand=mix('C9AE87' if not night else '60667B','E4C59A' if not night else '797C8A',np.clip(dz+.17,0,1)*.54+.23)
        depth=np.maximum(-dz,0)
        sea=mix('79B8AC' if not night else '3F6988','718D9A' if not night else '374F71',np.sqrt(depth/13))
        wave=np.sin(depth*(27/(1+.3*depth))+.7*np.sin(x*1.37)+.29*np.sin(x*7.1))
        ripple=np.maximum(0,wave-.86)**2*39/(1+.2*depth)
        foam=np.exp(-((dz+.043)/(.031+.023*np.sin(x*3.1)**2))**2)*.88
        sea=sea+ripple[...,None]
        ground=np.where((dz>0)[...,None],sand,sea)
        ground=ground*(1-foam[...,None])+rgb('F4F1D5' if not night else '9EB8C9')*foam[...,None]
        grain+=np.where(dz>0,detail('sand',x,z,2.1)*(3.8 if night else 6.5), .65*np.sin(x*19+z*50))
        ground-=np.exp(-np.maximum(dz,0)*11)[...,None]*np.array([9,8,5])* (dz>0)[...,None]
    else:
        planted=mix('717C65' if not night else '3B5150','90A27B' if not night else '54625B',.62+.22*np.sin(x*1.7)*np.cos(z*1.15))
        path=np.abs(x)<(.71+.16*np.clip(z,0,6))
        tile_x=x+.012*np.sin(z*12)
        tile_z=z+.012*np.sin(x*8)
        brick=(np.floor(tile_x/.49)+3*np.floor(tile_z/.305))%7
        seam=np.minimum(np.mod(tile_x,.49),np.mod(tile_z,.305))
        stone=mix('BCAC8C' if not night else '6A7081','D0C0A3' if not night else '827788',brick/6)
        stone=np.where((seam<.008)[...,None],rgb('A39277' if not night else '545667'),stone)
        ground=np.where(path[...,None],stone,planted)
        grain+=np.where(path,detail('paving',x,z,1.7)*6.0,detail('sand',x,z,2.8)*3.0)
    # Render occluders to plane on a shared light direction. Blurred masks give
    # hard contacts under props and a softer penumbra under lifted geometry.
    shadow=Image.new('L',(SIZE,SIZE)); contact=Image.new('L',(SIZE,SIZE))
    sd,cd=ImageDraw.Draw(shadow),ImageDraw.Draw(contact)
    for label,positions in groups:
        for i in range(0,len(positions),3):
            tri=positions[i:i+3]
            if max(p[1] for p in tri)<.026 or min(p[1] for p in tri)>2.1:continue
            cx=sum(p[0] for p in tri)/3; cz=sum(p[2] for p in tri)/3
            if abs(cx)>4 or not -4<cz<2.8:continue
            sd.polygon([px(p[0]+p[1]*.53,p[2]+p[1]*.30) for p in tri],fill=185 if label!='glass' else 44)
            if min(p[1] for p in tri)<.20:
                cd.polygon([px(p[0]+p[1]*.12,p[2]-p[1]*.10) for p in tri],fill=185)
    mask=np.array(shadow.filter(ImageFilter.GaussianBlur(3.6)),dtype=np.float32)/255
    occlusion=np.array(contact.filter(ImageFilter.GaussianBlur(2.1)),dtype=np.float32)/255
    ground*=1-((.24 if not night else .17)*mask+.17*occlusion)[...,None]
    if kind=='glasshouse':
        glow=sum(np.exp(-((x-cx)**2/ax+(z-cz)**2/az)) for cx,cz,ax,az in [(-.78,-.77,.21,.37),(.79,-.9,.21,.37)])
        if night:
            ground+=np.clip(glow,0,1)[...,None]*np.array([47,25,8],dtype=np.float32)
        else:
            glint=np.exp(-((x+.12-.44*z)**2/.44+(z+.05)**2/1.9))
            ground+=glint[...,None]*np.array([10,10,4],dtype=np.float32)
    # Distant projection is deliberately lower-frequency. Hide changes in
    # texel density and join the back of the forest to a soft band of haze.
    distance=np.hypot(np.maximum(np.abs(x)-4,0),np.maximum(-z-4,0))
    haze=np.clip((distance-5)/36,0,1)
    far=rgb(('617E8E' if not night else '46546C') if kind=='beach'
        else ('A7B7A0' if not night else '506566'))
    ground=ground*(1-haze[...,None])+far*haze[...,None]
    grain*=1-haze
    return Image.fromarray(np.uint8(np.clip(ground+grain[...,None],0,255)))
