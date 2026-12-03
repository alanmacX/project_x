"""Add original low-poly miniature environments to the native pet GLB (no external assets)."""
import json, math, random, struct, io
from pet_world_lightmaps import atmosphere, bake, beach_prop_bake, lamp_pool, path_lights, SOURCE, shore, X_KNOTS, Z_KNOTS, U_KNOTS, V_KNOTS
import numpy as np
from pathlib import Path
from collections import defaultdict

PATH = Path(__file__).resolve().parents[1] / 'entry/src/main/resources/rawfile/pet3d/xiaotie_space.glb'
raw = PATH.read_bytes()
length = struct.unpack_from('<I', raw, 12)[0]
doc = json.loads(raw[20:20+length])
binary = bytearray(raw[28+length:])
tables = ['nodes','meshes','materials','accessors','bufferViews','images','textures','samplers']
for name in tables:doc.setdefault(name,[])
root = doc['nodes'][0]
extras = doc.setdefault('extras', {})
source = extras.get('petWorldSource')
if source:
    for table in tables:source.setdefault(table,len(doc[table]))
    for table in tables:
        del doc[table][source[table]:]
    del binary[source['size']:]
    root['children'] = source['children'][:]
else:
    source = {k: len(doc[k]) for k in tables}
    source.update(size=len(binary), children=root['children'][:])
    extras['petWorldSource'] = source

ext='KHR_materials_unlit'
if ext not in doc.setdefault('extensionsUsed',[]):doc['extensionsUsed'].append(ext)
UNLIT={ext:{}}

def lin(x):
    x /= 255
    return x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4

def color(hex_code):
    return [lin(int(hex_code[i:i+2], 16)) for i in (0, 2, 4)]

def put(table, value):
    idx = len(doc[table]); doc[table].append(value); return idx

def buffer(values, width):
    flat = [x for row in values for x in row]
    payload = struct.pack('<%sf' % len(flat), *flat)
    offset = len(binary)
    binary.extend(payload)
    view = put('bufferViews', dict(buffer=0, byteOffset=offset, byteLength=len(payload), target=34962))
    vals = dict(bufferView=view, componentType=5126, count=len(values), type='VEC'+str(width))
    if values and width == 3:
        vals.update(min=[min(row[i] for row in values) for i in range(3)], max=[max(row[i] for row in values) for i in range(3)])
    return put('accessors', vals)

def color_attr(values):
    offset=len(binary)
    payload=bytes(max(0,min(255,round(c*255))) for row in values for c in row)
    binary.extend(payload)
    view=put('bufferViews',dict(buffer=0,byteOffset=offset,byteLength=len(payload),target=34962))
    return put('accessors',dict(bufferView=view,componentType=5121,normalized=True,count=len(values),type='VEC4'))

def painted_vertex(p,n,night,kind,emit,alpha,tint):
    if emit:
        return (*[min(1,c*(1+emit)) for c in tint],1.)
    hemi=.5+.5*n[1]
    key=unit((-.47,.85,.23) if night else (-.63,.77,-.15))
    lambert=max(0,sum(a*b for a,b in zip(n,key)))
    ambient=(.26+.19*hemi if night else .43+.28*hemi)
    direct=(.46 if night else .78)*lambert
    shade=[ambient+direct*k for k in ((.68,.86,1.17) if night else (1.04,.95,.84))]
    if night and kind=='Glasshouse':
        for lx,lz in [(-.78,-.82),(.78,-.91)]:
            d=(lx-p[0],1.10-p[1],lz-p[2])
            d2=sum(t*t for t in d)
            fac=max(0,sum(a*b for a,b in zip(n,unit(d))))*max(0,1-abs(p[1]-.61)/.65)
            fac*=max(0,1-d2/.78)*1.7
            for i,k in enumerate((1.,.72,.40)): shade[i]+=fac*k
    return (*[min(1,c*k) for c,k in zip(tint,shade)],1.)

def indices(values):
    count=len(values); maximum=max(values)
    assert maximum < 65536
    offset=len(binary)
    data=struct.pack('<%sH'%count,*values);binary.extend(data)
    view=put('bufferViews',dict(buffer=0,byteOffset=offset,byteLength=len(data),target=34963))
    binary.extend(b'\0'*((-len(binary))%4))
    return put('accessors',dict(bufferView=view,componentType=5123,count=count,type='SCALAR',min=[0],max=[maximum]))

def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(p):
    n=math.sqrt(sum(x*x for x in p)) or 1
    return tuple(x/n for x in p)
def plus(a,b):return tuple(x+y for x,y in zip(a,b))
def times(a,k):return tuple(x*k for x in a)

class World:
    def __init__(self, night):
        self.night=night; self.groups=defaultdict(lambda:defaultdict(lambda:([],[])))
        self.group='base'; self.centers={}
    @property
    def s(self): return self.groups[self.group]
    def smooth_tri(self,m,a,b,c,na,nb,nc):
        ps,ns=self.s[m]; ps.extend((a,b,c)); ns.extend((na,nb,nc))
    def crown(self,m,x,y,z,rx,ry,rz,seed):
        rng=random.Random(seed); rows=[]; nr,nt=8,12
        for r in range(nr+1):
            phi=math.pi*r/nr
            row=[]
            for t in range(nt):
                ang=math.tau*t/nt
                f=1+rng.uniform(-.12,.15)*math.sin(phi)
                n=(math.sin(phi)*math.cos(ang),math.cos(phi),math.sin(phi)*math.sin(ang))
                row.append(((x+rx*n[0]*f,y+ry*n[1]*f,z+rz*n[2]*f),unit((n[0]/rx,n[1]/ry,n[2]/rz))))
            rows.append(row)
        for r in range(nr):
            for t in range(nt):
                q=(t+1)%nt
                a,na=rows[r][t]; b,nb=rows[r][q]; c,nc=rows[r+1][q]; d,nd=rows[r+1][t]
                if r>0:self.smooth_tri(m,a,b,c,na,nb,nc)
                if r<nr-1:self.smooth_tri(m,a,c,d,na,nc,nd)
    def star(self,m,x,y,z,r,depth,angle):
        def pt(theta,r,side):
            return (x+math.cos(theta)*r*math.cos(angle)+side*depth*math.sin(angle),
                y+math.sin(theta)*r,z+math.cos(theta)*r*math.sin(angle)-side*depth*math.cos(angle))
        for i in range(10):
            a=math.pi/2+i*math.tau/10; b=a+math.tau/10
            ra=r if i%2==0 else r*.50; rb=r if i%2 else r*.50
            self.tri(m,pt(0,0,-1),pt(a,ra,-1),pt(b,rb,-1))
            self.tri(m,pt(0,0,1),pt(b,rb,1),pt(a,ra,1))
            self.quad(m,pt(b,rb,-1),pt(a,ra,-1),pt(a,ra,1),pt(b,rb,1))
    def path_fixtures(self,kind):
        support=self.material('fixture','706956','555C60')
        shell=self.material('lanternOff','DDD2AA','948A75')
        light=self.material('pathLight','DDD2AA','FFD17E',.34,1.45)
        for index,(x,z,r) in enumerate(path_lights(kind)):
            y=.22 if kind=='glasshouse' else .157
            self.group='Fixture'+str(index)
            self.centers[self.group]=(x,y,z)
            self.tube(support,(x,.023,z),(x,y-.03,z),.012,.008,8)
            if kind=='glasshouse':
                self.star(shell,x,y,z,r,.015,.17)
                self.group='Glow'
                self.star(light,x,y,z,r*.94,.019,.17)
            else:
                self.tube(support,(x,.055,z),(x,.077,z),.043,.035,12)
                self.tube(shell,(x,.079,z),(x,y,z),.026,.027,12)
                self.tube(support,(x,y,z),(x,y+.032,z),.036,.025,12)
                self.group='Glow'
                self.tube(light,(x,.082,z),(x,y-.002,z),.027,.028,12)
        self.group='base'

    def material(self,name,day,dark,rough=.82,emission=0,alpha=1):
        return (name,dark if self.night else day,rough,emission if self.night else 0,alpha)
    def tri(self,m,a,b,c):
        n=unit(cross(sub(b,a),sub(c,a)))
        if not any(n): return
        ps,ns=self.s[m];ps.extend((a,b,c));ns.extend((n,n,n))
    def quad(self,m,a,b,c,d):
        self.tri(m,a,b,c);self.tri(m,a,c,d)
    def box(self,m,x,y,z,wx,hy,dz):
        x-=wx/2;y-=hy/2;z-=dz/2
        a,b,c,d=[(x,y,z),(x+wx,y,z),(x+wx,y,z+dz),(x,y,z+dz)]
        e,f,g,h=[(i,j+hy,k) for i,j,k in (a,b,c,d)]
        for row in [(e,h,g,f),(a,b,c,d),(d,c,g,h),(b,a,e,f),(a,d,h,e),(c,b,f,g)]: self.quad(m,*row)
    def tube(self,m,a,b,r1,r2=None,steps=8):
        if r2 is None:r2=r1
        axis=unit(sub(b,a));side=unit(cross(axis,(0,0,1) if abs(axis[2])<.9 else (1,0,0)));up=cross(axis,side)
        ring=[plus(times(side,math.cos(2*math.pi*i/steps)),times(up,math.sin(2*math.pi*i/steps))) for i in range(steps)]
        for i in range(steps):
            j=(i+1)%steps
            p,q=plus(a,times(ring[i],r1)),plus(a,times(ring[j],r1))
            t,u=plus(b,times(ring[i],r2)),plus(b,times(ring[j],r2))
            self.quad(m,p,q,u,t); self.tri(m,a,q,p);self.tri(m,b,t,u)
    def rock(self,m,x,y,z,rx,ry,rz,seed=1):
        rng=random.Random(seed); rings=[]
        for height,r in [(-.35, .76),(.08,1),(.70,.55)]:
            rings.append([(x+rx*math.cos(i*math.tau/7)*r*rng.uniform(.85,1.15),y+ry*(height+rng.uniform(-.18,.18)),z+rz*math.sin(i*math.tau/7)*r) for i in range(7)])
        for i in range(7):
            j=(i+1)%7
            for k in range(2):self.quad(m,rings[k][i],rings[k+1][i],rings[k+1][j],rings[k][j])
            self.tri(m,rings[2][i],(x,y+ry*.82,z),rings[2][j])
    def glass(self,m,a,b,c,d):self.quad(m,a,b,c,d)
    def build(self,name,kind):
        groups=[(key[0],mesh[0]) for key,mesh in self.groups['base'].items()]
        plane=bake(kind,self.night,groups)
        tex=embedded(plane,'image/jpeg',name+'_ground_bake')
        material=put('materials',dict(name='Mat_PetWorldBake_'+name,pbrMetallicRoughness=dict(
            baseColorFactor=[1,1,1,1],baseColorTexture=dict(index=tex),metallicFactor=0,roughnessFactor=.92),extensions=UNLIT))
        terrain=grid(material,X_KNOTS,Z_KNOTS,U_KNOTS,V_KNOTS,.019)
        if kind=='glasshouse':
            # Fade the remote soil before the clip plane rather than drawing a
            # dead-straight artificial horizon behind the forest.
            terrain=grid(material,X_KNOTS,Z_KNOTS[1:],U_KNOTS,V_KNOTS[1:],.019)
            z=(-115.,-50.,-28.,-16.)
            v=tuple(np.interp(z,Z_KNOTS,V_KNOTS))
            haze_mat=put('materials',dict(doc['materials'][material],name='Mat_PetWorldHaze_'+name,alphaMode='BLEND'))
            haze=grid(haze_mat,X_KNOTS,z,U_KNOTS,v,.019,(0.,0.,.62,1.))
            base=[terrain]+self.parts(name,'base')+[haze]
        else:
            base=[terrain]+self.parts(name,'base')
        children=[]
        fixtures=[]
        for group in self.groups:
            if group.startswith('Fixture'):
                node=name+'_'+group
                fixtures.append(put('nodes',dict(name=node,translation=self.centers[group],
                    mesh=put('meshes',dict(name=node,primitives=self.parts(name,group))))))
        children.append(put('nodes',dict(name=name+'_Lights',children=fixtures)))
        for group in ('Prop','Detail','Glow'):
            parts=self.parts(name,group)
            if group=='Glow':
                if not self.night: continue
                img,bounds=lamp_pool(kind)
                parts+=[overlay(name+'_path_pool',img,bounds)]
            node=name+'_'+group
            children.append(put('nodes',dict(name=node,mesh=put('meshes',dict(name=node,primitives=parts)))))
        if kind=='beach':
            for group in ('Castle','CastleFlag','Chest','ChestLid'):
                node=name+'_'+group
                payload=dict(name=node,mesh=put('meshes',dict(name=node,primitives=self.parts(name,group))))
                if group in self.centers:payload['translation']=self.centers[group]
                children.append(put('nodes',payload))
            label=name+('_DetailGlow' if self.night else '_PropShade')
            plate,bounds=beach_prop_bake(not self.night)
            children.append(put('nodes',dict(name=label,mesh=put('meshes',dict(name=label,
                primitives=[overlay(label,plate,bounds,shade=not self.night)])))))
            for i,(x,z,wx,hy,dz,a) in enumerate([(-6.8,-9.8,4.8,.95,2.2,.3),(-8.7,-12.4,4.4,1.45,3.4,.5),(-4.7,-10.2,2.9,.58,2.0,-.3)]):
                children.append(put('nodes',dict(name=name+'_ScannedCliff'+str(i),mesh=rock_mesh(self.night),
                    translation=[x,-.16,z],scale=[wx,hy,dz],rotation=[0,math.sin(a/2),0,math.cos(a/2)])))
        mesh=put('meshes',dict(name=name,primitives=base))
        return put('nodes',dict(name=name,mesh=mesh,children=children))

    def parts(self,name,group):
        # All opaque pieces share one unlit draw; COLOR_0 already carries the
        # painted shade. Keep glass and luminous bulbs in their own batches.
        batches=defaultdict(list)
        kind=name.split('_')[1]
        for (label,rgb,rough,emit,alpha),(p,n) in self.groups[group].items():
            batches[(alpha,bool(emit))].append((p,n,color(rgb),emit))
        primitives=[]
        for (alpha,glow),sources in sorted(batches.items(),key=lambda e:e[0][0]<1):
            mat={'name':('Mat_PetWorldGlow_' if glow else 'Mat_PetWorld_')+name+'_'+group,
                 'pbrMetallicRoughness':dict(baseColorFactor=[1,1,1,alpha],metallicFactor=0,roughnessFactor=.84),
                 'extensions':UNLIT}
            if alpha<1:mat.update(alphaMode='BLEND',doubleSided=True)
            material=put('materials',mat)
            lookup={}; points=[]; normals=[]; ix=[]; painted=[]
            center=self.centers.get(group)
            for p,n,tint,emit in sources:
                source_key=(tuple(tint),emit)
                for pos, normal in zip(p,n):
                    vertex=(pos,*(round(v,6) for v in normal),source_key)
                    key=lookup.get(vertex)
                    if key is None:
                        key=len(points); lookup[vertex]=key
                        points.append(sub(pos,center) if center is not None else pos); normals.append(normal)
                        painted.append(painted_vertex(pos,normal,self.night,kind,emit,alpha,tint))
                    ix.append(key)
            primitives.append(dict(attributes=dict(POSITION=buffer(points,3),NORMAL=buffer(normals,3),
                TEXCOORD_0=buffer([(0.,0.)]*len(points),2),COLOR_0=color_attr(painted)),indices=indices(ix),material=material,mode=4))
        return primitives

def embedded(img,mime,label):
    dat=io.BytesIO()
    if mime=='image/jpeg': img.save(dat,'JPEG',quality=87,optimize=True,subsampling=1)
    else: img.save(dat,'PNG',optimize=True)
    payload=dat.getvalue();offset=len(binary);binary.extend(payload);binary.extend(b'\0'*((-len(binary))%4))
    v=put('bufferViews',dict(buffer=0,byteOffset=offset,byteLength=len(payload)))
    img=put('images',dict(bufferView=v,mimeType=mime,name=label))
    sampler=put('samplers',dict(magFilter=9729,minFilter=9987,wrapS=33071,wrapT=33071))
    return put('textures',dict(sampler=sampler,source=img))

def grid(mat,x,z,u,v,y,alpha=None):
    p=[(xx,y,zz) for zz in z for xx in x]
    uv=[(uu,vv) for vv in v for uu in u]
    ix=[]
    for zi in range(len(z)-1):
        for xi in range(len(x)-1):
            a=zi*len(x)+xi;b=a+1;d=a+len(x);c=d+1
            ix.extend((d,c,b,d,b,a))
    attrs=dict(POSITION=buffer(p,3),NORMAL=buffer([(0,1,0)]*len(p),3),TEXCOORD_0=buffer(uv,2))
    if alpha is not None:attrs['COLOR_0']=color_attr([(1,1,1,a) for a in alpha for _ in x])
    return dict(attributes=attrs,indices=indices(ix),material=mat,mode=4)

def overlay(label,img,bounds,shade=False):
    tex=embedded(img,'image/png',label)
    mat=put('materials',dict(name='Mat_PetWorldPool_'+label,alphaMode='BLEND',
        pbrMetallicRoughness=dict(baseColorTexture=dict(index=tex),baseColorFactor=[1,1,1,1],metallicFactor=0,roughnessFactor=1),
        extensions=UNLIT))
    x0,x1,z0,z1=bounds
    return grid(mat,(x0,x1),(z0,z1),(0.,1.),(0.,1.),.0202 if shade else .022)

# The headland is far away in either framing. A dedicated coarse mesh
# shares its vertex/index buffers across instances and day/night packs.
scan_attrs=None
scan_indices=None
scan_mesh=None
scan_models={}
def coast_distance_lod(p,n,f):
    key=np.floor((p-p.min(0))/.076).astype(np.int32)
    _,remap,count=np.unique(key,axis=0,return_inverse=True,return_counts=True)
    def mean(a):
        return np.stack([np.bincount(remap,weights=a[:,i])/count for i in range(3)],axis=-1)
    p,n=mean(p),mean(n)
    n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-5)
    f=remap[f]
    f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,2]!=f[:,0])]
    _,ix=np.unique(np.sort(f,axis=1),axis=0,return_index=True)
    return p,n,f[np.sort(ix)]

def rock_mesh(night):
    global scan_attrs,scan_indices,scan_mesh
    if night in scan_models: return scan_models[night]
    if scan_mesh is None:
        with np.load(SOURCE/'coastal_boulder.npz') as data:
            scan_mesh=coast_distance_lod(data['p'],data['n'],data['i'])
        p,n,ix=scan_mesh
        scan_attrs=dict(POSITION=buffer(p.tolist(),3),NORMAL=buffer(n.tolist(),3),TEXCOORD_0=buffer([(0.,0.)]*len(p),2))
        scan_indices=indices(ix.flatten().tolist())
    mat=put('materials',dict(name='Mat_CoastalScan',pbrMetallicRoughness=dict(
        baseColorFactor=[1,1,1,1],metallicFactor=0,roughnessFactor=.9),extensions=UNLIT))
    tint=color('56677A' if night else '9FAFAE')
    p,n,_=scan_mesh
    v=color_attr([painted_vertex(point,normal,night,'Beach',0,1,tint) for point,normal in zip(p,n)])
    attrs=dict(scan_attrs,COLOR_0=v)
    label='CoastalBoulderScan'+('Night' if night else 'Day')
    scan_models[night]=put('meshes',dict(name=label,primitives=[dict(attributes=attrs,
        indices=scan_indices,material=mat,mode=4)]))
    return scan_models[night]

def beach_play(w):
    m=w.material
    sand=m('formed_sand','D5AA75','8B8190'); ledge=m('damp_sand','BB8C61','6E6980')
    linen=m('sea_bunting','CC6A54','AE5960'); brass=m('latch','BD9D5C','968062')
    wood=m('box_weathered','A5714D','705B62'); trim=m('box_joinery','785137','514B57')
    ivory=m('shell_pearl','E5C6A4','B6A6A1'); rose=m('shell_rose','C87263','9B7381')
    sage=m('pail','69928A','596E79')
    x,z=-.79,1.30
    w.group='Castle';w.centers['Castle']=(x,.20,z)
    w.tube(ledge,(x,.023,z),(x,.062,z),.286,.257,14)
    w.box(sand,x,.10,z,.35,.14,.29)
    for dx,dz in [(-.166,-.10),(.166,-.10),(-.166,.10),(.166,.10)]:
        cx,cz=x+dx,z+dz
        w.tube(sand,(cx,.032,cz),(cx,.24,cz),.085,.069,12)
        for i in range(5):
            a=i*math.tau/5
            w.box(sand,cx+.050*math.cos(a),.257,cz+.050*math.sin(a),.038,.045,.038)
    w.tube(sand,(x,.13,z),(x,.34,z),.094,.071,14)
    w.tube(ledge,(x,.331,z),(x,.352,z),.074,.074,14)
    # Recessed front arch and a little sand ramp.
    w.box(ledge,x,.085,z+.147,.087,.085,.009)
    w.tube(ledge,(x,.125,z+.146),(x,.125,z+.153),.043,.043,14)
    w.box(sand,x,.031,z+.214,.095,.025,.18)
    w.tube(sage,(x-.30,.023,z+.13),(x-.30,.134,z+.13),.056,.068,14)
    w.tube(ledge,(x-.30,.13,z+.13),(x-.30,.135,z+.13),.054,steps=12)
    w.tube(wood,(x,.339,z),(x,.508,z),.006,steps=5)
    w.group='CastleFlag'; w.centers['CastleFlag']=(x,.427,z)
    w.quad(linen,(x,.498,z),(x+.15,.472,z+.009),(x+.102,.414,z+.009),(x,.427,z))
    w.quad(linen,(x,.427,z),(x+.102,.414,z+.009),(x+.15,.472,z+.009),(x,.498,z))
    x,z=1.05,1.35
    w.group='Chest'; w.centers['Chest']=(x,.165,z)
    w.box(trim,x,.073,z,.45,.093,.323)
    for zz in (z-.142,z+.142):w.box(wood,x,.125,zz,.43,.101,.027)
    for xx in (x-.197,x+.197):w.box(wood,xx,.125,z,.025,.101,.284)
    for xx in (x-.125,x+.125):
        w.box(brass,xx,.135,z+.158,.030,.091,.008)
    w.box(brass,x,.155,z+.162,.071,.05,.020)
    for i,(dx,dz,shape) in enumerate([(-.11,-.02,ivory),(.08,.05,rose),(0,-.08,ivory),(.01,.12,sage)]):
        w.rock(shape,x+dx,.132,z+dz,.049,.066,.044,550+i)
    w.group='ChestLid'; w.centers['ChestLid']=(x,.176,z-.15)
    def lid(xp,yp,zp): return (xp,.176+yp,z-.15+zp)
    # A bowed lid, with thin brass straps following its wooden arc.
    rings=[]
    for i in range(9):
        t=i/8
        rings.append((.30*t,.015+.066*math.sin(math.pi*t)))
    for (z1,y1),(z2,y2) in zip(rings,rings[1:]):
        w.quad(wood,lid(x-.229,y2,z2),lid(x+.229,y2,z2),lid(x+.229,y1,z1),lid(x-.229,y1,z1))
        for xx in (x-.133,x+.133):
            w.quad(brass,lid(xx-.013,y2+.004,z2),lid(xx+.013,y2+.004,z2),
                lid(xx+.013,y1+.004,z1),lid(xx-.013,y1+.004,z1))
        w.quad(trim,lid(x-.229,0,z1),lid(x-.229,y1,z1),lid(x-.229,y2,z2),lid(x-.229,0,z2))
        w.quad(trim,lid(x+.229,0,z2),lid(x+.229,y2,z2),lid(x+.229,y1,z1),lid(x+.229,0,z1))
    w.quad(trim,lid(x+.229,0,0),lid(x+.229,0,.3),lid(x-.229,0,.3),lid(x-.229,0,0))
    w.quad(wood,lid(x+.229,0,.30),lid(x+.229,.015,.30),lid(x-.229,.015,.30),lid(x-.229,0,.30))
    w.group='base'

def beach(night):
    w=World(night);m=w.material; rng=random.Random(17)
    rock=m('granite','9D8D7E','52536B'); dune=m('dune','DBAE83','776B7C')
    wood=m('cedar','A67758','5D4853'); post=m('woodEdge','785840','514151')
    red=m('canvasOrange','C3634D','944658'); ivory=m('canvasCream','F2D7A8','998DA2')
    foliage=m('grass','74805B','586064'); gold=m('lantern','DFB866','FFAE54',.6,.82)
    for i in range(21):
        x=rng.uniform(-1.59,1.59);z=rng.uniform(shore(x)+.1,1.27)
        if abs(x)<.59 and z<.71:continue
        w.rock(dune,x,.021,z,rng.uniform(.015,.045),.026,.031,i)
    for i,(x,z) in enumerate([(-1.39,-.9),(-1.25,-1.01),(-1.44,-1.20),(-1.12,-1.18),(.39,-1.51)]):
        w.rock(rock,x,.09,z,.16,.18,.11,i)
    w.group='Detail'
    for z in [-.37-i*.102 for i in range(12)]:
        w.box(wood,1.01,.105,z,.46,.049,.094)
    for z in [-.35,-.84,-1.47]:
        for x in [.79,1.23]:w.tube(post,(x,-.035,z),(x,.25,z),.027,.023)
        if z<-.4:w.tube(post,(.79,.217,z),(1.23,.217,z),.013)
    w.tube(post,(1.23,.22,-1.48),(1.23,.52,-1.48),.022)
    w.box(post,1.23,.52,-1.48,.14,.038,.14)
    w.box(gold,1.23,.59,-1.48,.087,.108,.087)
    w.box(post,1.23,.655,-1.48,.14,.033,.14)
    w.group='Prop'
    x,z=-1.04,.34
    w.tube(post,(x,.018,z),(x,1.22,z),.019)
    for i in range(48):
        a=i*math.tau/48;b=(i+1)*math.tau/48
        def rib(theta,r,y):return (x+r*math.cos(theta),y,z+r*math.sin(theta))
        col=red if i//4%2==0 else ivory
        rings=[(.59,1.005),(.51,1.067),(.39,1.134),(.24,1.188),(.11,1.215)]
        for (outer,y1),(inner,y2) in zip(rings,rings[1:]):
            w.quad(col,rib(b,outer,y1),rib(a,outer,y1),rib(a,inner,y2),rib(b,inner,y2))
        w.tri(col,rib(b,.11,1.215),rib(a,.11,1.215),(x,1.225,z))
        drip=.969+.012*math.sin(i*math.pi/4)**2
        w.quad(col,rib(b,.59,drip),rib(a,.59,drip),rib(a,.59,1.005),rib(b,.59,1.005))
    w.box(ivory,-.97,.038,.66,.32,.027,.49)
    for i in range(4):w.box(red,-.97,.054,.484+i*.115,.30,.006,.023)
    w.group='base'
    for x,z in [(-1.41,.93),(1.49,.88),(1.37,1.07),(.68,.94)]:
        for j in range(6):w.tube(foliage,(x,.02,z),(x+rng.uniform(-.06,.05),rng.uniform(.10,.235),z+rng.uniform(-.05,.05)),.008,.001,4)
    beach_play(w)
    w.path_fixtures('beach')
    return w

def greenhouse(night):
    w=World(night);m=w.material;rng=random.Random(29)
    soil=m('soil','7B5C4C','383442')
    stone=m('stone','BEAE94','696579')
    frame=m('iron','416764','395F69',.62); brass=m('brass','BA8D55','9D795E',.65)
    terracotta=m('terracotta','B97053','764E50'); pottery=m('pottery','9CAF9E','506A70')
    leaf=m('fern','50815E','587E70'); pale=m('shoot','8DA45E','7A9567')
    bloom=m('bloom','E6BB85','DCA76D',.8,.20)
    glass=m('glass','9ED2BD','4D7682',.33,0,.27)
    lamp=m('amber','EAD5A0','FFB863',.5,.85)
    wood=m('bench','9A7258','6C5358')
    X=1.35; za=-.44;zb=-1.57;yh=1.38;peak=1.90
    for x in (-X,X):
        for z in (za,(za+zb)/2,zb):
            w.tube(frame,(x,.025,z),(x,yh,z),.031,steps=4)
        for y in (.15,.82,yh):
            w.tube(frame,(x,y,za),(x,y,zb),.022,steps=4)
        w.glass(glass,(x,.18,za),(x,.18,zb),(x,yh,zb),(x,yh,za))
        w.tube(frame,(x,.15,zb),(0,.15,zb),.022,steps=4)
    for z in (za,(za+zb)/2,zb):
        for x in (-X,X):w.tube(frame,(x,yh,z),(0,peak,z),.028,steps=4)
    w.tube(frame,(0,peak,za),(0,peak,zb),.026,steps=5)
    for x in [-.70,0,.70]:w.tube(frame,(x,.024,zb),(x,peak-abs(x)*.385,zb),.02,steps=4)
    for y in (.81,1.37):w.tube(frame,(-X,y,zb),(X,y,zb),.022,steps=4)
    w.glass(glass,(-X,.16,zb),(X,.16,zb),(X,yh,zb),(-X,yh,zb))
    for x in (-X,X):w.glass(glass,(x,yh,za),(x,yh,zb),(0,peak,zb),(0,peak,za))
    w.group='Detail'
    for x in (-.78,.79):
        w.box(wood,x,.34,-1.29,.88,.065,.36)
        for dx in (-.34,.34):
            for z in (-1.42,-1.16):w.tube(frame,(x+dx,.026,z),(x+dx,.32,z),.021,steps=4)
    def plant(x,y,z,r,h,seed,pot):
        rgen=random.Random(seed)
        w.tube(pot,(x,y,z),(x,y+.20,z),r*.72,r,10)
        w.tube(soil,(x,y+.199,z),(x,y+.203,z),r*.86,steps=10)
        for i in range(7):
            a=i*math.tau/7+rgen.random()*.5;c,s=math.cos(a),math.sin(a)
            tip=(x+c*r*1.9,y+.2+h*rgen.uniform(.55,1.0),z+s*r*1.8)
            stem=(x,y+.203,z);bend=plus(times(stem,.33),times(tip,.67))
            w.tube(leaf,stem,bend,.006,steps=4)
            w.quad(pale if i%3==0 else leaf,stem,plus(bend,(-s*r*.44,.02,c*r*.44)),tip,plus(bend,(s*r*.44,-.01,-c*r*.44)))
        if seed%2:
            for i in range(3):w.rock(bloom,x+(i-1)*.06,y+.25+h*.82,z,.043,.054,.04,seed+i)
    for i,(x,y,z,r,h) in enumerate([(-1.19,.022,.36,.19,.49),(-1.23,.022,.89,.135,.28),(1.19,.022,.55,.23,.61),(1.31,.022,1.02,.14,.31),
                                     (-1.06,.375,-1.27,.115,.31),(-.66,.375,-1.24,.12,.45),(.51,.375,-1.24,.11,.30),(.92,.375,-1.31,.15,.48)]):
        w.group='Prop' if y<.3 else 'Detail'
        plant(x,y,z,r,h,i+1,terracotta if i%3 else pottery)
    w.group='base' 
    for x,z in [(-.78,-.82),(.78,-.91)]:
        w.tube(frame,(x,1.60,z),(x,1.21,z),.009,steps=5)
        w.tube(brass,(x,1.22,z),(x,1.12,z),.05,.13,10)
        w.tube(lamp,(x,1.079,z),(x,1.135,z),.057,.082,10)
    bark=m('bark','746350','514653')
    for x,z,h,seed in [(-1.52,-1.31,1.14,51),(1.53,-1.45,1.33,58)]:
        w.tube(bark,(x,.02,z),(x,.80*h,z),.028,.012,6)
        for j,(dx,dz) in enumerate([(-.11,.06),(.11,-.04),(.00,.02)]):
            y=h*(.72+j*.10)
            w.crown(leaf if j<2 else pale,x+dx,y,z+dz,.145,.19,.14,seed+j)
    for x in (-1.56,1.54):
        for z in (.84,1.18,.30):
            w.rock(stone,x,.035,z,.066,.082,.075,int((z+2)*40))
    # A rear stand of rounded, overlapping crowns, with forked trunks and nearer shrubs.
    leaf_dark=m('forestShade','597160','31494C')
    leaf_mid=m('forest','74947A','455D5A')
    leaf_tip=m('forestTips','97AE87','596F63')
    for j in range(13):
        x=(j-6)*.81+rng.uniform(-.21,.21); z=-3.15-rng.uniform(.1,2.95)
        h=rng.uniform(.89,2.46); r=rng.uniform(.24,.38)
        w.tube(bark,(x,.02,z),(x-.04,h*.78,z),.042,.019,7)
        for k,(dx,dy,dz) in enumerate([(-.34,.63,.08),(.25,.73,.02),(-.03,.91,-.10)]):
            cx,cy,cz=x+dx*h*.50,h*dy,z+dz
            w.tube(bark,(x,h*.45,z),(cx,cy,cz),.016,.007,5)
            w.crown((leaf_dark,leaf_mid,leaf_tip)[k],cx,cy,cz,r,r*(1.10+k*.13),r*.86,640+j*3+k)
        if j%2==0:
            w.crown(leaf_dark,x-.16,.20,z+.43,.49,.31,.34,112+j)
    w.path_fixtures('glasshouse')
    return w

shadow=next(i for i in source['children'] if doc['nodes'][i]['name']=='Shadow_Pet')
classic = put('nodes',dict(name='Room_Classic',children=[i for i in source['children'] if i!=shadow]))
root['children']=[classic]
for name, author in [('Beach',beach),('Glasshouse',greenhouse)]:
    for night in (False,True):
        world='beach' if name=='Beach' else 'glasshouse'
        mode='night' if night else 'day'
        root['children'].append(author(night).build('Room_'+name+('_Night' if night else '_Day'),world))
        atmosphere(world,night).save(PATH.parent/('sky_'+world+'_'+mode+'.jpg'),'JPEG',quality=86,optimize=True)
root['children'].append(shadow)
doc['buffers'][0]['byteLength']=len(binary)
while len(binary)%4:binary.append(0)
encoded=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode();encoded+=b' '*((-len(encoded))%4)
PATH.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(encoded)+len(binary))+struct.pack('<I4s',len(encoded),b'JSON')+encoded+
                 struct.pack('<I4s',len(binary),b'BIN\0')+binary)
print(PATH, len(binary), 'bytes')
