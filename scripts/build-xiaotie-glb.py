#!/usr/bin/env python3
"""Build or validate the self-contained Xiaotie glTF 2.0 scene.

The default scene shows Orb + Sprout. The other named rig children are
scale-zero variants; Pet_Rig.extras records the default and attachment poses
for consumers that implement variant switching. No glTF extensions are needed.
"""
import argparse
import io
import json
import math
from pathlib import Path
import struct
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1] / "entry/src/main/resources/rawfile/pet3d"
TEXTURES = tuple(f"{prefix}_{surface}.jpg" for surface in ("clay",)
                 for prefix in ("tex", "norm"))
CLIPS = (("Idle_Alive", 4.8), ("Idle_LookAround", 4.2), ("Idle_VinylVibe", 5.8),
         ("Happy_Spin", 1.6), ("Peek_Shy", 1.9), ("Vibe_Groove", 2.1))
VINYL_PROPS = ("Decor_MusicNote", "Decor_AlbumFloat")
RIG = [0, .55, .08]
FORM_NAMES = ("Body_Orb", "Body_Pebble", "Body_Star")
HAT_NAMES = ("Hat_Sprout", "Hat_Beret", "Hat_Headphones", "Hat_Crown", "Hat_Ribbon", "Hat_Halo", "Hat_Bunny")
EYEWEAR_NAMES = ("Wear_Round", "Wear_Shades", "Wear_Stars")
FACE_NAMES = ("Face_Arch_L", "Face_Arch_R", "Face_Doze_L", "Face_Doze_R", "Face_Round_L", "Face_Round_R")
DECOR_NAMES = ("Decor_Lamp", "Decor_Plant", "Decor_Vinyl")
COMPONENTS = {5123: "<u2", 5126: "<f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unit(a):
    return a / np.linalg.norm(a, axis=-1, keepdims=True)


def rotation(axis, degrees):
    half = math.radians(degrees) / 2
    return [*(np.asarray(axis) * math.sin(half)), math.cos(half)]


def multiply(a, b):
    av, bv = np.array(a[:3]), np.array(b[:3])
    return np.r_[a[3] * bv + b[3] * av + np.cross(av, bv),
                 a[3] * b[3] - av @ bv]


def rotate_points(q, points):
    axis = np.asarray(q[:3])
    return points + 2 * np.cross(axis, np.cross(axis, points) + q[3] * points)


def srgb(hex_color):
    colors = [int(hex_color[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return [c / 12.92 if c <= .04045 else ((c + .055) / 1.055)**2.4 for c in colors]


def grid(positions, normals, uv, rows, cols, poles=False):
    """Triangulate a rectangular UV patch, orienting it by its normal field."""
    p, n, uv = np.asarray(positions), np.asarray(normals), np.asarray(uv)
    a = (np.arange(rows)[:, None] * (cols + 1) + np.arange(cols)).ravel()
    b, c, d = a + 1, a + cols + 1, a + cols + 2
    first, second = np.stack((a, c, b), 1), np.stack((b, c, d), 1)
    if poles:
        first, second = first[cols:], second[:-cols]
    tris = np.concatenate((first, second))
    face = p[tris]
    cross = np.cross(face[:, 1] - face[:, 0], face[:, 2] - face[:, 0])
    if np.sum(cross * n[tris].mean(axis=1)) < 0:
        tris = tris[:, [0, 2, 1]]
    return p, n, uv, tris


def lathe(rx, ry, rz, straight=0, flatten=False, cols=48, rings_per_half=16, seam_angle=0):
    """Ellipsoid or a capsule made from exact hemispheres and a cylinder."""
    rings = [(math.sin(t), -ry * math.cos(t) - straight / 2,
              math.sin(t), -math.cos(t)) for t in np.linspace(0, math.pi/2, rings_per_half+1)]
    if straight:
        rings.append((1, straight / 2, 1, 0))
    rings += [(math.sin(t), -ry * math.cos(t) + straight / 2,
               math.sin(t), -math.cos(t)) for t in np.linspace(math.pi/2, math.pi, rings_per_half+1)[1:]]
    p, n, uv = [], [], []
    for i, (r, y, nr, ny) in enumerate(rings):
        if i == 0 or i == len(rings)-1:
            r = nr = 0
        derivative = 1
        if flatten and y < -.24:
            # Monotonic C1 compression of the lower dome into a soft foot.
            t = (-y - .24) / (ry - .24)
            y += .65 * (ry - .24) * t*t / 2
            derivative -= .65 * t
        for j in range(cols + 1):
            angle = seam_angle + 2 * math.pi * (j % cols) / cols
            x, z = math.cos(angle), math.sin(angle)
            p.append((rx * r * x, y, rz * r * z))
            n.append((nr * x / rx, ny / (ry * derivative), nr * z / rz))
            uv.append((j / cols, 1 - i / (len(rings) - 1)))
    return grid(p, unit(n), uv, len(rings)-1, cols, poles=True)


def star_body():
    p, base_normals, uv, triangles = lathe(.52,.52,.465, cols=80, rings_per_half=24, seam_angle=-math.pi/2)
    angle = np.arctan2(p[:,1],p[:,0]) - math.pi/2
    radius = np.hypot(p[:,0],p[:,1])
    ridge = np.cos(5 * angle)
    scale = 1 + (.25 * ridge + .025 * (ridge * ridge - .5)) * np.minimum(1, (radius/.33)**2)
    p[:,0] *= scale
    p[:,1] *= scale
    p[:,1] += -.52 - p[:,1].min()
    _, weld = np.unique(p, axis=0, return_inverse=True)
    cross = np.cross(p[triangles[:,1]] - p[triangles[:,0]], p[triangles[:,2]] - p[triangles[:,0]])
    smooth = np.zeros((weld.max()+1,3))
    for corner in triangles.T:
        np.add.at(smooth,weld[corner],cross)
    normals = smooth[weld]
    missing = np.linalg.norm(normals, axis=1) < 1e-12
    normals[missing] = base_normals[missing]
    return p, unit(normals), uv, triangles


def rounded_box(dim, radius, steps=3):
    """Six UV islands with coincident edges and analytic bevel normals."""
    half = np.asarray(dim) / 2
    core = half - radius
    patches = []
    for axis in range(3):
        b, c = (axis + 1) % 3, (axis + 2) % 3
        for sign in (-1, 1):
            p, n, uv = [], [], []
            def samples(k):
                e = half[k]
                h = core[k]
                return np.unique(np.r_[np.linspace(-e, -h, steps),
                                        np.linspace(-h, h, 3), np.linspace(h, e, steps)])
            bs, cs = samples(b), samples(c)
            for v in cs:
                for u in bs:
                    q = np.zeros(3)
                    q[axis], q[b], q[c] = sign * half[axis], u, v
                    inner = np.clip(q, -core, core)
                    normal = unit(q - inner)
                    p.append(inner + radius * normal)
                    n.append(normal)
                    # Map by physical extent rather than bevel sample density.
                    uv.append(((u / half[b] + 1) / 2, (1 - v / half[c]) / 2))
            patches.append(grid(p, n, uv, len(cs)-1, len(bs)-1))
    return combine(patches)


def combine(parts):
    base = 0
    p, n, uv, tris = [], [], [], []
    for xyz, normal, st, ind in parts:
        p.append(xyz)
        n.append(normal)
        uv.append(st)
        tris.append(ind + base)
        base += len(xyz)
    return tuple(np.concatenate(arr) for arr in (p, n, uv, tris))


def tube(curve, tangent, radius, rows=32, cols=24):
    """Sweep an XY curve with a frame pinned to +Z; ends are buried in fittings."""
    p, n, uv = [], [], []
    for i in range(rows + 1):
        t = i / rows
        xy = unit(np.cross(tangent(t), (0, 0, 1)))
        for j in range(cols + 1):
            a = 2 * math.pi * (j % cols) / cols
            normal = xy * math.cos(a) + np.array([0, 0, math.sin(a)])
            p.append(np.asarray(curve(t)) + radius * normal)
            n.append(normal)
            uv.append((j / cols, 1 - t))
    return grid(p, n, uv, rows, cols)


def rug_surface(rx, rz, top, base, segments=64):
    # An upholstered bevel around a flat top keeps weave consistently sized in
    # screen space; a spherical UV map pinches it into concentric moiré.
    p, n, uv, tris = [(0,top,0)], [(0,1,0)], [(.5,.5)], []
    rings = ((.94, top, 0), (.981, top-.005, .32), (1, base, .95))
    for k, (r,y,tilt) in enumerate(rings):
        for j in range(segments):
            a = 2*math.pi*j/segments
            x,z = math.cos(a),math.sin(a)
            p.append((rx*r*x,y,rz*r*z))
            n.append((tilt*x,math.sqrt(1-tilt*tilt),tilt*z))
            uv.append((.5+.5*r*x,.5+.5*r*z))
            i = 1+k*segments+j
            nxt = 1+k*segments+(j+1)%segments
            if k == 0:
                tris.append((0,nxt,i))
            else:
                tris.extend(((i-segments,nxt,i),(i-segments,nxt-segments,nxt)))
    return tuple(np.array(values) for values in (p,n,uv,tris))


def tangent_frame(p, n, uv, ind):
    """Accumulate UV derivatives on each island, then orthogonalize against N."""
    dp1, dp2 = p[ind[:, 1]] - p[ind[:, 0]], p[ind[:, 2]] - p[ind[:, 0]]
    du1, du2 = uv[ind[:, 1]] - uv[ind[:, 0]], uv[ind[:, 2]] - uv[ind[:, 0]]
    det = du1[:, 0] * du2[:, 1] - du1[:, 1] * du2[:, 0]
    require(np.all(np.abs(det) > 1e-12), "degenerate normal-map UV triangle")
    t, b = np.zeros_like(p), np.zeros_like(p)
    weight = (np.linalg.norm(np.cross(dp1, dp2), axis=1) / det)[:, None]
    dt = weight * (dp1 * du2[:, 1:2] - dp2 * du1[:, 1:2])
    db = weight * (dp2 * du1[:, 0:1] - dp1 * du2[:, 0:1])
    for corner in ind.T:
        np.add.at(t, corner, dt)
        np.add.at(b, corner, db)
    t -= n * np.sum(n * t, axis=1, keepdims=True)
    # The duplicated end of a UV seam can be unused at a lathe pole.
    unused = np.linalg.norm(t, axis=1) < 1e-12
    t[unused] = np.cross(n[unused], np.eye(3)[np.argmin(abs(n[unused]), axis=1)])
    t = unit(t)
    return np.column_stack((t, np.where(np.sum(np.cross(n, t) * b, axis=1) < 0, -1, 1)))


class Scene:
    def __init__(self, textures):
        self.bin = bytearray()
        self.doc = dict(asset=dict(version="2.0", generator="FridgeMemo Xiaotie Builder"),
                        scene=0, scenes=[], nodes=[], meshes=[], materials=[],
                        accessors=[], bufferViews=[], animations=[], images=[], textures=[],
                        samplers=[dict(magFilter=9729, minFilter=9987, wrapS=10497, wrapT=10497)])
        self.texture_ids = {}
        for filename, data in textures.items():
            name = Path(filename).stem
            source = self.push("images", dict(name=name, mimeType="image/png" if filename.endswith(".png") else "image/jpeg",
                                              bufferView=self.view(data)))
            self.texture_ids[name] = self.push("textures", dict(source=source, sampler=0))

    def push(self, key, value):
        self.doc[key].append(value)
        return len(self.doc[key]) - 1

    def view(self, data, target=None):
        self.bin.extend(b"\0" * (-len(self.bin) % 4))
        view = dict(buffer=0, byteOffset=len(self.bin), byteLength=len(data))
        if target is not None:
            view["target"] = target
        self.bin.extend(data)
        return self.push("bufferViews", view)

    def accessor(self, data, kind, component=5126, target=None):
        data = np.asarray(data, dtype=COMPONENTS[component]).reshape(-1, WIDTH[kind])
        return self.push("accessors", dict(
            bufferView=self.view(data.tobytes(), target), componentType=component,
            count=len(data), type=kind, min=data.min(axis=0).tolist(),
            max=data.max(axis=0).tolist()))

    def material(self, name, color, surface=None, rough=.92, metal=0, relief=1, emissive=None):
        pbr = dict(baseColorFactor=srgb(color) + [1],
                   roughnessFactor=rough, metallicFactor=metal)
        mat = dict(name=name, pbrMetallicRoughness=pbr)
        if surface:
            pbr["baseColorTexture"] = dict(index=self.texture_ids[f"tex_{surface}"])
            mat["normalTexture"] = dict(index=self.texture_ids[f"norm_{surface}"], scale=relief)
        if emissive:
            mat["emissiveFactor"] = emissive
        return self.push("materials", mat)

    def node(self, name, parent=None, **values):
        idx = self.push("nodes", dict(name=name, **values))
        if parent is not None:
            self.doc["nodes"][parent].setdefault("children", []).append(idx)
        return idx

    def mesh(self, name, geometry, material, parent, at=None, **pose):
        p, n, uv, ind = geometry
        require(len(p) <= 65536, name + ": indices exceed uint16")
        primitive = dict(attributes={
            attr: self.accessor(data, kind, target=34962)
            for attr, data, kind in (("POSITION", p, "VEC3"), ("NORMAL", n, "VEC3"),
                                     ("TEXCOORD_0", uv, "VEC2"))},
            indices=self.accessor(ind, "SCALAR", 5123, 34963), material=material)
        if "normalTexture" in self.doc["materials"][material]:
            primitive["attributes"]["TANGENT"] = self.accessor(
                tangent_frame(p, n, uv, ind), "VEC4", target=34962)
        idx = self.push("meshes", dict(name=name, primitives=[primitive]))
        if at is not None:
            pose["translation"] = list(at)
        return self.node(name, parent, mesh=idx, **pose)

    def animation(self, name, duration, tracks):
        count = math.ceil(duration * 60)
        t = np.linspace(0, duration, count + 1)
        times = self.accessor(t, "SCALAR")
        samplers, channels = [], []
        for node, path, evaluate in tracks:
            values = np.asarray([evaluate(x) for x in t], dtype=np.float64)
            kind = "VEC4" if path == "rotation" else "VEC3"
            if path == "rotation":
                for i in range(1, len(values)):
                    if np.dot(values[i], values[i - 1]) < 0:
                        values[i] = -values[i]
            output = self.accessor(values, kind)
            channels.append(dict(sampler=len(samplers), target=dict(node=node, path=path)))
            samplers.append(dict(input=times, output=output, interpolation="LINEAR"))
        self.push("animations", dict(name=name, samplers=samplers, channels=channels))

    def glb(self):
        self.doc["buffers"] = [dict(byteLength=len(self.bin))]
        data = json.dumps(self.doc, separators=(",", ":"), allow_nan=False).encode()
        data += b" " * (-len(data) % 4)
        binary = self.bin + b"\0" * (-len(self.bin) % 4)
        length = 12 + 8 + len(data) + 8 + len(binary)
        return (struct.pack("<4sII", b"glTF", 2, length)
                + struct.pack("<I4s", len(data), b"JSON") + data
                + struct.pack("<I4s", len(binary), b"BIN\0") + binary)


def ease(x):
    x = min(1., max(0., x))
    return x*x*(3-2*x)


def envelope(t, duration, attack, release):
    return ease(t/attack) * ease((duration-t)/release)


def choreograph(keys):
    # Each authored hold, anticipation and landing is joined by a cubic ease.
    def evaluate(t):
        for left, right in zip(keys, keys[1:]):
            if t <= right[0]:
                u = ease((t-left[0])/(right[0]-left[0]))
                return [(1-u)*a + u*b for a, b in zip(left[1:], right[1:])]
        return keys[-1][1:]
    return evaluate


def attitude(yaw, pitch, roll):
    return multiply(multiply(rotation((0,1,0), yaw), rotation((1,0,0), pitch)),
                    rotation((0,0,1), roll))


def surface_textures():
    """Tileable texture maps for stylized solid wood, plaster and basket weave."""
    size = 512
    y, x = np.mgrid[0:size, 0:size] / size
    tau = math.tau
    rng = np.random.default_rng(2911)
    def field(width, height):
        source = Image.fromarray((rng.random((height,width))*255).astype(np.uint8))
        return np.asarray(source.resize((size,size), Image.Resampling.BICUBIC), dtype=float)/127.5-1

    micro = rng.normal(0, .11, x.shape)
    grain = .54*field(69,5) + .30*field(122,13) + .25*field(12,4) + .09*micro
    wood = 228 + 14*grain
    plaster = .42*field(37,39) + .28*field(123,117) + .24*micro
    weave = .41*np.cos(tau*x*82)*(.78+.22*np.sin(tau*y*82)) + \
        .42*np.cos(tau*y*82)*(.78-.22*np.sin(tau*x*82)) + .19*micro

    def jpeg(rgb):
        data = io.BytesIO()
        Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(
            data, format="JPEG", quality=86, subsampling=0)
        return data.getvalue()

    def color(level, ratios):
        return jpeg(np.stack([level*k for k in ratios], -1))

    def normal(h, depth):
        dx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*depth
        dy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))*depth
        return jpeg((unit(np.stack([-dx, dy, np.ones_like(dx)], -1))+1)*127.5)

    return {
        "tex_oak.jpg": color(wood, (1,.97,.91)), "norm_oak.jpg": normal(grain, .29),
        "tex_plaster.jpg": color(245 + 5*plaster, (1,.99,.98)), "norm_plaster.jpg": normal(plaster, .18),
        "tex_weave.jpg": color(226 + 19*weave, (1,.99,.97)), "norm_weave.jpg": normal(weave, .65),
    }


def abstract_print():
    # Original cut-paper still life: offset planes and a freehand ink sweep.
    paper = Image.new("RGB", (512,512), "#e8d6b6")
    draw = ImageDraw.Draw(paper)
    draw.polygon([(0,265),(215,94),(282,512),(0,512)], fill="#4c6f73")
    draw.polygon([(0,340),(96,275),(341,512),(0,512)], fill="#293b48")
    draw.polygon([(186,0),(451,0),(389,171),(249,226)], fill="#bd8850")
    draw.polygon([(417,136),(512,112),(512,512),(334,512),(305,352)], fill="#76917b")
    draw.polygon([(283,287),(390,237),(446,364),(364,407)], fill="#c16d51")
    curve = [(57,246),(92,222),(122,203),(167,183),(199,175),(224,184),(233,205),
             (227,250),(223,287),(237,316),(263,326),(295,318),(334,293),(382,270),(442,257)]
    draw.line(curve,fill="#f3e7cd",width=11,joint="curve")
    data = io.BytesIO()
    paper.save(data, format="JPEG", quality=90, subsampling=0)
    return data.getvalue()


def room_light_assets():
    sky = Image.new("RGB",(512,512))
    draw = ImageDraw.Draw(sky)
    for y in range(512):
        f=y/511
        draw.line((0,y,512,y),fill=tuple(round(a+(b-a)*f) for a,b in zip((110,169,201),(245,227,187))))
    draw.polygon([(0,434),(122,386),(210,409),(355,349),(512,379),(512,512),(0,512)],fill="#a5b7a6")
    draw.polygon([(0,464),(91,445),(232,470),(381,421),(512,435),(512,512),(0,512)],fill="#839e91")
    # Window lattice projected along parallel sun rays, baked in local window UVs.
    mask=Image.new("L",(512,512))
    d=ImageDraw.Draw(mask)
    d.ellipse((24,26,488,464),fill=133)
    d.rectangle((24,230,488,490),fill=133)
    d.rectangle((249,27,263,490),fill=0)
    d.rectangle((25,226,487,242),fill=0)
    sun=Image.new("RGBA",(512,512),(255,230,159,0))
    sun.putalpha(mask.filter(ImageFilter.GaussianBlur(12)))
    xy=np.linspace(-1,1,128)
    x,y=np.meshgrid(xy,xy)
    alpha=(np.maximum(0,1-x*x-y*y)**2 * 157).astype(np.uint8)
    pool=Image.new("RGBA",(128,128),(255,190,104,0))
    pool.putalpha(Image.fromarray(alpha))
    # Bake soft, down-cast spill once. Both fixtures use this same tiny atlas.
    spread=.47+.36*(1-y)*.5
    lobe=np.maximum(0,1-(x/spread)**6)
    falloff=np.clip((1+y)/1.7,0,1)**2*np.clip((1-y)*15,0,1)
    led=Image.new("RGBA",(128,128),(255,200,125,0))
    led.putalpha(Image.fromarray(np.uint8(lobe*falloff*131)).filter(ImageFilter.GaussianBlur(2.2)))
    assets={}
    for name, value, kind in [("window_day.jpg",sky,"JPEG"),("baked_sun.png",sun,"PNG"),("baked_lamp.png",pool,"PNG"),("baked_accent.png",led,"PNG")]:
        out=io.BytesIO()
        value.save(out,format=kind)
        assets[name]=out.getvalue()
    return assets


def pet_outfit_maps():
    size=512
    rng=np.random.default_rng(1683)
    yy,xx=np.mgrid[0:size,0:size]/size
    face=np.exp(-(((xx-.5)/.19)**2 + ((yy-.48)/.20)**2)*1.48)
    detail=1-.96*face
    nap=Image.fromarray((rng.random((216,139))*255).astype(np.uint8))
    nap=(np.asarray(nap.resize((size,size),Image.Resampling.BICUBIC),dtype=float)-127.5)/127.5
    nap=(nap + .28*np.cos(xx*231*math.pi+yy*9))*detail
    grain=np.zeros((size,size))
    for _ in range(320):
        x=rng.integers(size)
        y=rng.integers(size)
        opacity=rng.uniform(.22,.70)*detail[y,x]
        grain[y,x]=opacity
    grain=np.asarray(Image.fromarray(np.uint8(grain*255)).filter(ImageFilter.GaussianBlur(.65)),dtype=float)/255
    def encode(rgb):
        buf=io.BytesIO()
        Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(buf,format="JPEG",quality=88,subsampling=0)
        return buf.getvalue()
    def albedo(tone):
        return encode(np.stack((tone,tone,tone),-1))
    def coat(height, amplitude):
        dx=np.roll(height,-1,1)-np.roll(height,1,1)
        dy=np.roll(height,-1,0)-np.roll(height,1,0)
        return encode((unit(np.stack((-dx*amplitude,dy*amplitude,np.ones_like(height)),-1))+1)*127.5)
    return {"tex_felt.jpg":albedo(244+7*nap),"norm_felt.jpg":coat(nap,.44),
            "tex_ceramic.jpg":albedo(249-45*grain),"norm_ceramic.jpg":coat(grain,.35)}


def pet_outfit_sprites():
    def png(im):
        out=io.BytesIO()
        im.resize((192,192),Image.Resampling.LANCZOS).save(out,format="PNG",optimize=True)
        return out.getvalue()
    mask=Image.new("L",(384,384))
    draw=ImageDraw.Draw(mask)
    silhouette=[]
    for i in range(200):
        angle=math.tau*i/200
        length=132*(1+.20*math.cos(5*(angle+math.pi/2)))
        silhouette.append((192+length*math.cos(angle),193+length*math.sin(angle)))
    draw.polygon(silhouette,fill=255)
    y,x=np.mgrid[0:384,0:384]
    shade=.71+.37*np.exp(-((x-135)**2+(y-86)**2)/45500)
    sprites={}
    for name,color in {"cream-apricot":(242,230,208),"taro-milk":(173,188,210),"matcha-oat":(173,184,146),
                       "sesame-latte":(113,108,119),"cocoa-toast":(205,150,123)}.items():
        rgb=np.clip(shade[...,None]*np.asarray(color),0,255).astype(np.uint8)
        out=Image.fromarray(rgb).convert("RGBA")
        out.putalpha(mask)
        sprites["star_"+name+".png"]=png(out)
    halo=Image.new("RGBA",(384,384))
    draw=ImageDraw.Draw(halo)
    draw.ellipse((34,118,350,250),outline="#946136",width=29)
    draw.ellipse((37,118,347,246),outline="#e7b967",width=22)
    draw.arc((42,122,342,240),202,320,fill="#fff0bd",width=5)
    sprites["hat_halo.png"]=png(halo)
    ears=Image.new("RGBA",(384,384))
    draw=ImageDraw.Draw(ears)
    for x in (42,204):
        draw.rounded_rectangle((x,28,x+137,356),radius=64,fill="#e8d7bf",outline="#9e7768",width=8)
        draw.rounded_rectangle((x+31,61,x+106,302),radius=39,fill="#d49b9c")
    sprites["hat_bunny.png"]=png(ears)
    return sprites


def asset_textures():
    textures = {name: (ROOT / name).read_bytes() for name in TEXTURES}
    cover = Image.new("RGB", (1024, 1024), "#233752")
    art = ImageDraw.Draw(cover)
    art.rectangle((55,55,969,969), outline="#ddad6e", width=8)
    for r, color in ((345,"#d88c62"), (315,"#d69769"), (271,"#33435a"),
                     (232,"#577475"), (161,"#d9b287"), (77,"#f1d6a7"), (15,"#233752")):
        art.ellipse((512-r, 486-r, 512+r, 486+r), fill=color)
    art.rectangle((148,871,430,890), fill="#f1d6a7")
    art.rectangle((784,871,875,890), fill="#ddad6e")
    data = io.BytesIO()
    cover.save(data, format="JPEG", quality=92, subsampling=0)
    textures["album_art.jpg"] = data.getvalue()
    textures.update(surface_textures())
    textures.update(room_light_assets())
    textures["art_cut_paper.jpg"] = abstract_print()
    y, x = np.mgrid[-1:1:128j,-1:1:128j]
    alpha = np.clip((1 - (x*x + y*y)) * 1.38, 0, 1) ** 3 * 98
    rgb = np.full_like(alpha, 35)
    shade = Image.fromarray(np.stack([rgb, rgb*.72, rgb*.56, alpha], -1).astype(np.uint8))
    data = io.BytesIO()
    shade.save(data, format="PNG", optimize=True)
    textures["contact.png"] = data.getvalue()
    return textures


def make_scene(textures):
    s = Scene(textures)
    body = s.material("Mat_PetBody", "FFF2DE", "clay", rough=.72, relief=.38)
    floor = s.material("Mat_RoomFloor", "D1B08B", "oak", rough=.55, relief=.42)
    wall = s.material("Mat_RoomWall", "EBDED0", "plaster", rough=.91, relief=.22)
    side_wall = s.material("Mat_RoomSideWall", "AFAD94", "plaster", rough=.90, relief=.30)
    shelf = s.material("Mat_RoomShelf", "A9754F", "oak", rough=.44, relief=.60)
    eye = s.material("Mat_Eye", "262421", rough=.53)
    stem = s.material("Mat_SproutStem", "718263")
    leaf = s.material("Mat_SageLeaf", "899C74")
    leaf_light = s.material("Mat_LightLeaf", "A4AA79")
    beige = s.material("Mat_Beret", "C7A680")
    terra = s.material("Mat_Terracotta", "A54C32", "clay", rough=.86, relief=.38)
    pad = s.material("Mat_Earpads", "D99C7C", "weave", rough=.91, relief=.40)
    brass = s.material("Mat_Lamp", "C58E48", rough=.32, metal=.52)
    bulb = s.material("Mat_Bulb", "FFE0A5", emissive=[1, .62, .27])
    soil = s.material("Mat_Soil", "63483B")
    cream = s.material("Mat_Sleeve", "EEE0BE")
    charcoal = s.material("Mat_Vinyl", "201D24", rough=.79)

    room = s.node("Room_Base")
    rig = s.node("Pet_Rig", translation=RIG)
    s.doc["scenes"].append(dict(name="Xiaotie_Space", nodes=[room, rig]))
    s.doc["cameras"] = [dict(name="Isometric Camera", type="orthographic",
                             orthographic=dict(xmag=2.7324, ymag=2.7324, znear=.1, zfar=30))]
    camera = s.node("Camera_Isometric", camera=0, translation=[3.77, 3.65, 6.25],
                    rotation=multiply(rotation((0,1,0), 31),
                                      rotation((1,0,0), -21)).tolist())
    s.doc["scenes"][0]["nodes"].append(camera)

    def box(name, dim, bevel, mat, parent, at, **pose):
        return s.mesh(name, rounded_box(dim, bevel), mat, parent, at, **pose)

    def ball(name, dim, mat, parent, at, straight=0, cols=32, **pose):
        return s.mesh(name, lathe(*dim, straight=straight, cols=cols, rings_per_half=8), mat, parent, at, **pose)

    # Full-height set: the same geometry is hidden at the gallery rest pose.
    # Individual board geometry preserves the grooves; one material batch submits them together.
    floor_base = s.node("Room_Floor", room)
    planks = []
    for i in range(14):
        p, n, uv, indices = rounded_box((.60,.10,6.55), .011)
        # Run fibers along each plank, with alternating grain orientation.
        top = n[:,1] > .4
        uv[top] = uv[top][:, ::-1]
        if i % 2:
            uv = 1-uv
        planks.append((p+[-1.655+i*.604,-.05,2.10],n,uv,indices))
    s.mesh("Floor_Board_Set", combine(planks), floor, floor_base)
    box("Room_Wall_R", (9.1,5.8,.16), .035, wall, room, (2.21,2.86,-1.08))
    box("Room_Wall_L", (.16,5.8,6.6), .035, side_wall, room, (-1.33,2.86,2.18))
    box("Room_Trim_Back", (8.0,.108,.046), .013, shelf, room, (2.71,.055,-.975))
    box("Room_Trim_Left", (.046,.108,6.5), .013, shelf, room, (-1.229,.055,2.19))
    box("Room_Shelf", (.82,.10,.39), .043, shelf, room, (.81,1.26,-.83))

    box("Shelf_FrontLip",(.79,.035,.037),.013,shelf,room,(.81,1.271,-.624))
    for i,x in enumerate((.53,1.09)):
        box(f"Shelf_Bracket_{i}",(.043,.23,.061),.014,brass,room,(x,1.123,-.827),
            rotation=rotation((1,0,0),-28))

    hidden = dict(scale=[0, 0, 0])
    # Keep all parts parented to the same rig; switches require no reparenting.
    s.mesh("Body_Orb", lathe(.52,.52,.52, cols=56, seam_angle=-math.pi/2), body, rig)
    pebble_bottom = -.46 + .65 * (.46 - .24) / 2
    pebble_y = -.52 - pebble_bottom
    s.mesh("Body_Pebble", lathe(.58,.46,.52, flatten=True, cols=56, seam_angle=-math.pi/2), body, rig,
           (0,pebble_y,0), **hidden)

    def eyes(rx, ry, rz, center, straight):
        poses = {}
        for name, x in (("Eye_L", -.16), ("Eye_R", .16)):
            y = .077
            ellipsoid_y = math.copysign(max(0, abs(y-center)-straight/2), y-center)
            z = rz * math.sqrt(1 - (x/rx)**2 - (ellipsoid_y/ry)**2)
            normal = unit(np.array([x/rx**2, ellipsoid_y/ry**2, z/rz**2]))
            yaw, pitch = math.degrees(math.atan2(normal[0], normal[2])), -math.degrees(math.asin(normal[1]))
            poses[name] = dict(translation=[x, y, z-.005],
                               rotation=multiply(rotation((0,1,0), yaw),
                                                 rotation((1,0,0), pitch)).tolist())
        return poses

    s.mesh("Body_Star", star_body(), body, rig, scale=[0,0,0])

    form_eyes = dict(zip(FORM_NAMES, (eyes(.52,.52,.52,0,0),
                                     eyes(.58,.46,.52,pebble_y,0), eyes(.52,.52,.465,.025,0))))
    for name, pose in form_eyes["Body_Orb"].items():
        ball(name, (.039,.039,.024), eye, rig, pose["translation"], straight=.073,
             rotation=pose["rotation"])

    # Small inset face marks share the eye material, not a floating 2D decal.
    def face_curve(name, half, bend, radius, at, **transform):
        def curve(t):
            u = 2*t-1
            return (half*u, bend*(1-u*u), -.005*u*u)
        def tangent(t):
            u = 2*t-1
            return (2*half, -4*bend*u, -.020*u)
        mesh = tube(curve, tangent, radius, rows=10, cols=8)
        caps = [lathe(radius,radius,radius,cols=8,rings_per_half=4) for _ in range(2)]
        for i, cap in enumerate(caps):
            caps[i] = (cap[0]+curve(i), *cap[1:])
        s.mesh(name, combine([mesh,*caps]), eye, rig, at, **transform, **hidden)

    for side in ("L", "R"):
        mount = form_eyes["Body_Orb"]["Eye_"+side]
        face_curve("Face_Arch_"+side, .056, .035, .0125, mount["translation"], rotation=mount["rotation"])
        face_curve("Face_Doze_"+side, .057, -.013, .010, mount["translation"], rotation=mount["rotation"])
        ball("Face_Round_"+side, (.058,.061,.026), eye, rig, mount["translation"], cols=14, rotation=mount["rotation"], **hidden)

    sprout = s.node("Hat_Sprout", rig)
    s.mesh("Sprout_Stem", tube(lambda t: (.062*t*t,.488+.219*t,0),
                              lambda t: (.124*t,.219,0), .021), stem, sprout)
    ball("Sprout_Leaf_L", (.122,.042,.061), leaf, sprout, (-.037,.707,0),
         rotation=rotation((0,0,1), -24))
    ball("Sprout_Leaf_R", (.136,.047,.066), leaf_light, sprout, (.153,.747,0),
         rotation=rotation((0,0,1), 29))

    # Tilt the cap and nub as a unit, around the contact point on the head.
    beret = s.node("Hat_Beret", rig, translation=[.018,.472,0],
                   rotation=rotation((0,0,1), -13), **hidden)
    ball("Beret_Crown", (.318,.087,.285), beige, beret, (0,.067,0))
    ball("Beret_Band", (.247,.043,.228), beige, beret, (0,.022,0))
    ball("Beret_Nub", (.038,.028,.035), beige, beret, (0,.154,0))

    headphones = s.node("Hat_Headphones", rig, **hidden)
    s.mesh("Headphones_Arch",
           tube(lambda t: (.559*math.cos(math.pi*t), .102+.489*math.sin(math.pi*t), 0),
                lambda t: (-.559*math.sin(math.pi*t), .489*math.cos(math.pi*t), 0),
                .037, rows=48), terra, headphones)
    for suffix, sign in (("L",-1), ("R",1)):
        ball("Headphones_Cup_"+suffix, (.072,.127,.112), terra, headphones,
             (sign*.555,.065,0))
        ball("Headphones_Pad_"+suffix, (.056,.114,.105), pad, headphones,
             (sign*.503,.065,0))

    gold = s.material("Mat_Crown", "E8AD59", rough=.46, metal=.32)
    berry = s.material("Mat_Ribbon", "A64156", rough=.86)
    teal = s.material("Mat_Pane", "91ADB0", rough=.78)
    linen = s.material("Mat_Rug", "6D806A", "weave", rough=.96, relief=.19)
    tea_ink = s.material("Mat_Book", "35545B", rough=.91)

    crown = s.node("Hat_Crown", rig, **hidden)
    ball("Crown_Band", (.19,.049,.16), gold, crown, (0,.018,0), cols=24)
    for i in range(6):
        angle = i * math.tau / 6
        x, z = math.sin(angle) * .137, math.cos(angle) * .104
        ball(f"Crown_Point_{i}", (.040,.081,.038), gold, crown, (x,.079,z), cols=12)
    ball("Crown_Jewel", (.028,.031,.017), berry, crown, (0,.064,.151), cols=16)

    ribbon = s.node("Hat_Ribbon", rig, **hidden)
    for side in (-1, 1):
        ball(f"Ribbon_Loop_{side}", (.102,.070,.041), berry, ribbon, (side*.083,.042,0),
             cols=18, rotation=rotation((0,0,1), side*23))
    ball("Ribbon_Knot", (.046,.042,.049), berry, ribbon, (0,.030,.023), cols=16)

    glasses = s.node("Wear_Round", rig, **hidden)
    shades = s.node("Wear_Shades", rig, **hidden)
    acetate = s.material("Mat_ShadesAcetate", "352A2B", rough=.43)
    smoke = s.material("Mat_ShadesSmoke", "27232F", rough=.28)
    def wayfarer(dim, radius, sign):
        p, n, uv, tri = rounded_box(dim, radius)
        y = p[:,1] / dim[1] + .5
        p[:,0] *= .72 + .28*y
        p[:,1] += p[:,0]*sign*.07
        return p, n, uv, tri
    stars = s.node("Wear_Stars", rig, **hidden)
    for sign in (-1, 1):
        s.mesh(f"Glasses_Rim_{sign}",
               tube(lambda t: (sign*.156+.117*math.cos(math.tau*t),.101*math.sin(math.tau*t),0),
                    lambda t: (-math.sin(math.tau*t),math.cos(math.tau*t),0), .011, rows=28),
               gold, glasses)
        s.mesh(f"Shades_Lens_{sign}", wayfarer((.282,.169,.043), .021, sign), acetate, shades, (sign*.152,0,0))
        s.mesh(f"Shades_Tint_{sign}", wayfarer((.244,.129,.032), .016, sign), smoke, shades, (sign*.152,-.001,.018))
        box(f"Shades_Hinge_{sign}", (.023,.013,.018), .005, gold, shades, (sign*.275,.036,.021))
        box(f"Shades_Temple_{sign}", (.026,.029,.172), .010, acetate, shades, (sign*.279,.028,-.075))
        for n, roll in enumerate((0,60,120)):
            ball(f"Star_{sign}_{n}", (.042,.012,.010), gold, stars, (sign*.256,0,0),
                 cols=12, rotation=rotation((0,0,1), roll))
    box("Glasses_Bridge", (.091,.023,.025), .008, gold, glasses, (0,.018,0))
    box("Shades_Bridge", (.080,.027,.033), .009, acetate, shades, (0,.033,.003))

    halo = s.node("Hat_Halo",rig,scale=[0,0,0])
    s.mesh("Halo_Ring",tube(lambda t:(.225*math.cos(math.tau*t),.225*math.sin(math.tau*t),0),
                           lambda t:(-math.sin(math.tau*t),math.cos(math.tau*t),0),.024,rows=36),brass,halo,
                           (0,.062,0),rotation=rotation((1,0,0),90))
    ears = s.node("Hat_Bunny",rig,scale=[0,0,0])
    ear_inner=s.material("Mat_EarLining","C88C91",rough=.78)
    for side in (-1,1):
        turn=rotation((0,0,1),-side*15)
        ball("Bunny_Ear_"+str(side),(.090,.204,.077),cream,ears,(side*.119,.115,.01),cols=18,rotation=turn)
        ball("Bunny_Lining_"+str(side),(.046,.138,.022),ear_inner,ears,(side*.127,.136,.072),cols=16,rotation=turn)

    forms = {}
    for name, top, width in zip(FORM_NAMES, (.52,pebble_y+.46,.62), (1,1.11,1.16)):
        delta = top-.52
        forms[name] = dict(eyes=form_eyes[name], hats={
            "Hat_Sprout": dict(translation=[0,delta,0], scale=[1,1,1]),
            "Hat_Beret": dict(translation=[.018,.472+delta,0], scale=[1,1,1]),
            "Hat_Headphones": dict(translation=[0,0,0], scale=[width,(.591+delta)/.591,1]),
            "Hat_Crown": dict(translation=[0,.490+delta,0], scale=[1,1,1]),
            "Hat_Ribbon": dict(translation=[.18,.432+delta,.17], scale=[1,1,1]),
            "Hat_Halo": dict(translation=[0,.59+delta,0],scale=[1,1,1]),
            "Hat_Bunny": dict(translation=[0,.47+delta,.018],scale=[1,1,1])})
    s.doc["nodes"][rig]["extras"] = dict(defaultBody=FORM_NAMES[0], defaultHat=HAT_NAMES[0],
                                        hiddenScale=[0,0,0], forms=forms)

    lamp = s.node("Decor_Lamp", room, translation=[-1.035,0,.52])
    ball("Lamp_Foot", (.161,.039,.135), brass, lamp, (0,.036,0))
    s.mesh("Lamp_Stem",
           tube(lambda t: (.15*t**4,.039+.56*t,0),
                lambda t: (.60*t**3,.56,0), .019), brass, lamp)
    shade = s.node("Lamp_Head", lamp, translation=[.166,.583,0],
                   rotation=rotation((0,0,1), 17))
    ball("Lamp_Shade", (.143,.085,.12), brass, shade, (0,0,0))
    ball("Lamp_Bulb", (.089,.038,.077), bulb, shade, (0,-.066,0))

    plant = s.node("Decor_Plant", room, translation=[.92,0,-.25])
    ball("Plant_Pot", (.154,.123,.149), terra, plant, (0,.119,0))
    ball("Plant_Rim", (.158,.037,.153), terra, plant, (0,.202,0))
    ball("Plant_Soil", (.129,.017,.125), soil, plant, (0,.226,0))
    for i in range(5):
        az = i*72 + 13
        a = math.radians(az)
        tilt = 38 + (i % 3)*8
        length = .135 + (i % 2)*.027
        ball(f"Plant_Leaf_{i+1}", (.059,length,.042), leaf if i % 2 else leaf_light,
             plant, (.083*math.cos(a), .317+(i%2)*.018, -.083*math.sin(a)),
             rotation=multiply(rotation((0,1,0),az), rotation((0,0,1),-tilt)).tolist())

    vinyl = s.node("Decor_Vinyl", room, translation=[.74,1.31,-.84],
                   rotation=rotation((1,0,0), -8))
    box("Vinyl_Sleeve", (.318,.319,.041), .013, cream, vinyl, (0,.16,0))
    box("Vinyl_Sleeve_Label", (.128,.094,.009), .004, beige, vinyl, (-.035,.169,.024))
    disk = dict(rotation=rotation((1,0,0),90))
    ball("Vinyl_Disc", (.143,.010,.143), charcoal, vinyl, (.136,.163,-.017), **disk)
    ball("Vinyl_Disc_Label", (.042,.005,.042), terra, vinyl, (.166,.163,-.007), **disk)

    details = s.node("Room_Details", room)
    # Wall grouping and rug use actual occlusion and bevels, rather than overlay art.
    window = s.node("Room_Window", details, translation=[-.74,1.58,-.985])
    enamel = s.material("Mat_WindowEnamel","EEE4CB",rough=.43)
    glass = s.material("Mat_WindowGlass","FFFFFF",rough=.32)
    s.doc["materials"][glass]["pbrMetallicRoughness"]["baseColorTexture"] = dict(index=s.texture_ids["window_day"])
    s.doc["materials"][glass]["emissiveTexture"] = dict(index=s.texture_ids["window_day"])
    s.doc["materials"][glass]["emissiveFactor"] = [.21,.20,.18]
    # Arched timber casing with an inset illustrated exterior and real reveal depth.
    box("Window_LowerCasing",(.94,.65,.087),.023,shelf,window,(0,-.235,0))
    box("Window_Sill", (1.04,.075,.245), .024, shelf, window, (0,-.55,.081))
    box("Window_SillLip",(.94,.032,.19),.013,enamel,window,(0,-.51,.09))
    for side in (-1,1):
        box("Window_Jamb_"+str(side),(.062,.66,.093),.018,enamel,window,(side*.422,-.226,.049))
    s.mesh("Window_RoundCasing",tube(lambda t:(.423*math.cos(math.pi*t),.095+.428*math.sin(math.pi*t),.045),
                             lambda t:(-math.sin(math.pi*t),math.cos(math.pi*t),0),.045,rows=40),enamel,window)
    pane=[(-.406,-.51,.076),(.406,-.51,.076)] + [
        (.406*math.cos(math.pi*i/32),.095+.411*math.sin(math.pi*i/32),.076) for i in range(33)]
    pane=np.asarray([(0,-.06,.076),*pane])
    uv=np.column_stack(((pane[:,0]+.406)/.812,(.506-pane[:,1])/1.016))
    ind=np.asarray([(0,i,i+1) for i in range(1,len(pane)-1)]+[(0,len(pane)-1,1)])
    s.mesh("Window_Pane", (pane,np.tile((0,0,1),(len(pane),1)),uv,ind),glass,window)
    box("Window_Mullion", (.034,1.005,.045), .012, enamel, window, (0,-.002,.094))
    box("Window_Transom", (.817,.033,.042), .011, enamel, window, (0,.116,.091))
    ball("Window_Latch",(.028,.039,.023),brass,window,(.044,-.205,.123),cols=14)
    s.mesh("Room_Rug", rug_surface(.79,.57,.023,.004), linen, details, (.20,0,.46))
    rug_face = s.material("Mat_RugFace", "9AA482", "weave", rough=.98, relief=.14)
    s.mesh("Room_Rug_Inset", rug_surface(.736,.52,.029,.022), rug_face, details, (.20,0,.46))
    for i, mat in enumerate((tea_ink, terra, beige)):
        box(f"Shelf_Book_{i}", (.088,.226+i*.025,.18), .014, mat, details,
            (.45+i*.085,1.39+i*.0125,-.93))
    print_frame = s.node("Room_FramedPrint", details, translation=[-1.244,1.20,-.01],
                         rotation=rotation((0,1,0), 90))
    frame_oak = s.material("Mat_FrameOak", "724B31", "oak", rough=.66, relief=.19)
    frame_matte = s.material("Mat_Passepartout", "EEE0C7", rough=.97)
    frame_reveal = s.material("Mat_FrameReveal", "B99164", rough=.58, metal=.17)
    # A thin timber rim, recessed museum board and visible inner cut bevel.
    box("Room_Wood_Print", (.618,.752,.047), .017, frame_oak, print_frame, (0,0,.008))
    box("Room_Print", (.541,.671,.019), .011, frame_matte, print_frame, (0,0,.034))
    for sign in (-1,1):
        box("Frame_Bevel_H_"+str(sign), (.417,.015,.010), .004, frame_reveal,
            print_frame, (0,sign*.256,.045))
        box("Frame_Bevel_V_"+str(sign), (.015,.522,.010), .004, frame_reveal,
            print_frame, (sign*.207,0,.045))
    framed = s.material("Mat_FramedPhoto", "FFFFFF", rough=.92)
    s.doc["materials"][framed]["pbrMetallicRoughness"]["baseColorTexture"] = dict(index=s.texture_ids["art_cut_paper"])
    s.mesh("Room_FramePhoto", grid(
        [(-.201,-.251,.050), (.201,-.251,.050), (-.201,.251,.050), (.201,.251,.050)],
        [(0,0,1)]*4, [(0,1),(1,1),(0,0),(1,0)], 1, 1), framed, print_frame)

    contact = s.material("Mat_Contact", "FFFFFF", rough=1)
    occlusion = s.doc["materials"][contact]
    occlusion["alphaMode"] = "BLEND"
    occlusion["doubleSided"] = True
    occlusion["pbrMetallicRoughness"]["baseColorTexture"] = dict(index=s.texture_ids["contact"])

    def shadow(name, center, width, height, floor=False, parent=room, opacity=1):
        mat = contact
        if opacity < 1:
            pbr = dict(occlusion["pbrMetallicRoughness"])
            pbr["baseColorFactor"] = [1,1,1,opacity]
            mat = s.push("materials", dict(occlusion, name="Mat_Contact_" + name, pbrMetallicRoughness=pbr))
        shape = grid([(-width,-height,0), (width,-height,0), (-width,height,0), (width,height,0)],
                     [(0,0,1)]*4, [(0,1),(1,1),(0,0),(1,0)], 1, 1)
        pose = dict(rotation=rotation((1,0,0), -90)) if floor else {}
        return s.mesh("Shadow_" + name, shape, mat, parent, center, **pose)

    shadow("Pet", (0,.0305,.12), .65,.53, floor=True)
    shadow("Lamp", (.035,.002,.006), .235,.188, floor=True, parent=lamp)
    shadow("Plant", (.03,.002,-.01), .23,.197, floor=True, parent=plant)
    shadow("Frame", (.035,-.035,.0005), .40,.49, parent=print_frame, opacity=.69)
    shadow("Shelf", (.79,1.13,-.994), .60,.21, opacity=.70)
    shadow("Window", (-.73,1.18,-.994), .60,.35, parent=details, opacity=.70)

    def baked_light(name, texture, color, points, parent=room, normal=(0,1,0), power=(.54,.43,.30)):
        mat=s.material(name,color,rough=1,emissive=list(power))
        props=s.doc["materials"][mat]
        props["alphaMode"]="BLEND"
        props["doubleSided"]=True
        ref=dict(index=s.texture_ids[texture])
        props["pbrMetallicRoughness"]["baseColorTexture"]=ref
        props["emissiveTexture"]=ref
        s.mesh(name,grid(points,[normal]*4,[(0,1),(1,1),(0,0),(1,0)],1,1),mat,parent)
    baked_light("Baked_Daylight","baked_sun","FFFFFF",
        [(-.34,.034,.24),(.52,.034,.24),(.62,.034,1.52),(1.48,.034,1.52)])
    baked_light("Baked_LampPool","baked_lamp","FFFFFF",
        [(-1.20,.036,.27),(.49,.036,.27),(-1.20,.036,1.43),(.49,.036,1.43)])

    photo_night=s.node("Night_PhotoLight",print_frame)
    shelf_night=s.node("Night_RecordLight",room)
    filament=s.material("Mat_AccentFilament","FFE2AC",rough=.63,emissive=[.92,.69,.39])
    box("Frame_PictureLight",(.35,.036,.062),.009,brass,print_frame,(0,.381,.043))
    box("Frame_AccentBar",(.296,.014,.016),.004,filament,photo_night,(0,.365,.069))
    box("Shelf_AccentBar",(.69,.013,.014),.004,filament,shelf_night,(.81,1.210,-.657))
    baked_light("Baked_PhotoSpill","baked_accent","FFF7E5",
        [(-.267,.355,.071),(.267,.355,.071),(-.267,-.36,.071),(.267,-.36,.071)],
        photo_night,(0,0,1),(.18,.13,.08))
    baked_light("Baked_RecordSpill","baked_accent","FFF8E9",
        [(.19,1.21,-.988),(1.43,1.21,-.988),(.19,.57,-.988),(1.43,.57,-.988)],
        shelf_night,(0,0,1),(.42,.29,.15))
    baked_light("Baked_RecordUpperSpill","baked_accent","FFF8E9",
        [(.19,1.22,-.986),(1.43,1.22,-.986),(.19,1.88,-.986),(1.43,1.88,-.986)],
        shelf_night,(0,0,1),(.86,.66,.40))

    amber = s.material("Mat_MusicNote", "E9B153", rough=.78)
    album_art = s.material("Mat_AlbumArt", "FFFFFF", rough=.88, metal=0.0)
    album_pbr = s.doc["materials"][album_art]["pbrMetallicRoughness"]
    album_pbr["baseColorFactor"] = [0.92, 0.92, 0.92, 1.0]
    album_pbr["baseColorTexture"] = dict(index=s.texture_ids["album_art"])
    note_home = np.array([1.10, 1.53, -.57])
    album_home = np.array([.74, 1.47, -.815])
    note = s.node("Decor_MusicNote", room, translation=note_home.tolist(), **hidden)
    for i, (x, y) in enumerate(((-.053, -.068), (.06, -.035))):
        ball(f"MusicNote_Head_{i}", (.047,.032,.030), amber, note, (x,y,0),
             cols=16, rotation=rotation((0,0,1), 20))
        box(f"MusicNote_Stem_{i}", (.026,.151,.032), .010, amber, note, (x+.029,y+.082,0))
    box("MusicNote_Beam", (.145,.044,.038), .014, amber, note, (.034,.10,0),
        rotation=rotation((0,0,1), 16))
    # The front is a single planar UV island; the sleeve has real bevelled thickness.
    edge, front = .158, .023
    album = s.mesh("Decor_AlbumFloat", grid(
        [(-edge,-edge,front), (edge,-edge,front), (-edge,edge,front), (edge,edge,front)],
        [(0,0,1)]*4, [(0,1),(1,1),(0,0),(1,0)], 1, 1),
        album_art, room, album_home, **hidden)
    box("Album_Sleeve", (.326,.326,.044), .009, cream, album, (0,0,0))

    neutral = (0,0,0,0,0)
    def alive(t):
        phase = math.tau*t/4.8
        w = envelope(t, 4.8, .65, .65)
        return (.022*(1-math.cos(phase))/2 + .004*w*math.sin(2*phase),
                7*w*math.sin(phase), 3*w*math.sin(2*phase),
                2*w*math.sin(phase), .016*w*math.sin(phase))

    def vinyl_vibe(t):
        w = envelope(t, 5.8, .75, .85)
        beat = math.tau*t/1.45
        return (w*(.022-.022*math.cos(beat)), 8*w*math.sin(beat/2),
                -4*w*math.cos(beat), 6*w*math.sin(beat/2), .042*w*math.sin(beat/2))

    def groove(t):
        w = envelope(t, 2.1, .32, .38)
        phase = math.tau*t/1.05
        return (w*(.020-.028*math.cos(phase)), 13*w*math.sin(phase),
                5*w*math.cos(phase), -10*w*math.sin(phase), .075*w*math.sin(phase))

    # Ease spin progression as a single arc, without pausing at intermediate yaw angles.
    spin_hop = choreograph([(0,0,0,0,0), (.22,-.033,10,-6,0), (.63,.37,-8,7,.06),
                             (1.09,0,5,-4,0), (1.20,-.022,3,2,0),
                             (1.34,.026,-3,-1,0), (1.6,0,0,0,0)])
    def spin(t):
        rise, pitch, roll, sway = spin_hop(t)
        return rise, 360*ease((t-.20)/.92), pitch, roll, sway

    motions = [
        alive,
        choreograph([(0,*neutral), (.62,.013,-24,4,-6,-.027), (1.25,.016,-24,2,-5,-.027),
                     (2.05,.022,23,-3,5,.028), (2.57,.018,23,-3,5,.028),
                     (3.12,-.033,8,11,3,.012), (3.54,.042,0,-5,0,0), (4.2,*neutral)]),
        vinyl_vibe,
        spin,
        choreograph([(0,*neutral), (.29,-.025,-12,10,-18,-.055),
                     (.59,-.024,18,6,-20,-.076), (.86,-.017,12,4,-13,-.047),
                     (1.08,-.019,17,7,-17,-.055), (1.38,.10,-4,-7,5,.024), (1.9,*neutral)]),
        groove,
    ]

    def prop_tracks(node, home, travel, is_note, enabled):
        def weight(t):
            return envelope(t, 5.8, .84, .88) if enabled else 0.
        def sat(t):
            # Let the sleeve travel at full size after emerging from the shelf.
            return weight(t) if is_note or not enabled else envelope(t, 5.8, .36, .36)
        def position(t):
            w = weight(t)
            bob = .025*math.sin(math.tau*t/.87)
            rise = .29*ease(t/5.8) if is_note else 0.
            return home + w*(travel + np.array([0, bob+rise, 0]))
        def orient(t):
            w = weight(t)
            return attitude(w*(17+9*math.sin(math.tau*t/2.8)), w*-9,
                            w*(10 if is_note else -11)*math.sin(math.tau*t/1.74))
        return [(node, "translation", position), (node, "rotation", orient),
                (node, "scale", lambda t: [sat(t)]*3)]

    for (name, duration), motion in zip(CLIPS, motions):
        def pet_position(t):
            rise, _, _, _, sway = motion(t)
            return np.asarray(RIG) + [sway, rise, 0]
        def pet_rotation(t):
            if t == duration and name == "Happy_Spin":
                # -identity is the exact same rest orientation after one full turn.
                return [0,0,0,-1]
            return attitude(*motion(t)[1:4])
        enabled = name == "Idle_VinylVibe"
        s.animation(name, duration, [(rig, "translation", pet_position), (rig, "rotation", pet_rotation)]
                    + prop_tracks(note, note_home, np.array([.13,.04,.10]), True, enabled)
                    + prop_tracks(album, album_home, np.array([.30,-.39,.78]), False, enabled))
    return s.glb()


def jpeg_size(data):
    with Image.open(io.BytesIO(data)) as im:
        require(im.format == "JPEG" and im.size in ((512,512), (1024, 1024)) and im.mode == "RGB",
                "expected a square 512 or 1024 RGB JPEG")
        im.load()
    return len(data)


def validate(payload, textures):
    """Parse the serialized GLB (never validate the in-memory source arrays)."""
    require(len(payload) >= 28, "GLB is truncated")
    require(struct.unpack_from("<4sII", payload) == (b"glTF", 2, len(payload)),
            "incorrect GLB magic, version or length")
    chunks = {}
    cursor = 12
    for expected in (b"JSON", b"BIN\0"):
        require(cursor + 8 <= len(payload), "missing chunk header")
        length, tag = struct.unpack_from("<I4s", payload, cursor)
        cursor += 8
        require(tag == expected and length % 4 == 0 and cursor + length <= len(payload),
                f"invalid {expected!r} chunk")
        chunks[tag] = payload[cursor:cursor + length]
        cursor += length
    require(cursor == len(payload), "unexpected trailing chunks")
    doc = json.loads(chunks[b"JSON"])
    binary = chunks[b"BIN\0"]
    require(doc["asset"]["version"] == "2.0", "invalid asset version")
    buffers = doc["buffers"]
    require(len(buffers) == 1 and "uri" not in buffers[0], "expected one embedded buffer")
    limit = buffers[0]["byteLength"]
    require(0 <= len(binary) - limit <= 3 and not any(binary[limit:]), "incorrect BIN padding")

    views = []
    previous_end = 0
    for v in doc["bufferViews"]:
        start, size = v.get("byteOffset", 0), v["byteLength"]
        require(v["buffer"] == 0 and start % 4 == 0 and size > 0
                and previous_end <= start <= start+size <= limit, "invalid bufferView range")
        views.append(memoryview(binary)[start:start+size])
        previous_end = start+size

    arrays = []
    for i, a in enumerate(doc["accessors"]):
        view = views[a["bufferView"]]
        dtype = np.dtype(COMPONENTS[a["componentType"]])
        width = WIDTH[a["type"]]
        offset, count = a.get("byteOffset", 0), a["count"]
        require(count > 0 and offset >= 0 and offset % dtype.itemsize == 0
                and offset+count*width*dtype.itemsize <= len(view), f"accessor {i}: bad range")
        data = np.frombuffer(view, dtype, count=count*width, offset=offset).reshape(count,width)
        require(np.isfinite(data).all() and np.array_equal(data.min(0), a["min"])
                and np.array_equal(data.max(0), a["max"]), f"accessor {i}: incorrect min/max")
        arrays.append(data)

    images = doc["images"]
    require(len(images) == len(textures), "wrong number of embedded images")
    for image, (filename, data) in zip(images, textures.items()):
        mime = "image/png" if filename.endswith(".png") else "image/jpeg"
        require(image["name"] == Path(filename).stem and image["mimeType"] == mime
                and views[image["bufferView"]] == data, f"{filename}: embedded image mismatch")
        if mime == "image/jpeg":
            jpeg_size(data)
        else:
            with Image.open(io.BytesIO(data)) as alpha:
                require(alpha.mode == "RGBA" and alpha.size in ((128,128),(512,512)), "invalid contact shadow mask")

    names = {n["name"]: i for i, n in enumerate(doc["nodes"])}
    require(len(names) == len(doc["nodes"]), "duplicate node names")
    require("Body_Capsule" not in names, "retired capsule must not be packaged")
    rig, room = names["Pet_Rig"], names["Room_Base"]
    require(doc["nodes"][rig]["translation"] == RIG, "incorrect rig origin")
    for variants in (FORM_NAMES, HAT_NAMES):
        for k, name in enumerate(variants):
            expected_scale = [0,0,0] if k else [1,1,1]
            require(doc["nodes"][names[name]].get("scale", [1,1,1]) == expected_scale,
                    f"{name}: incorrect initial variant visibility")
    roots = doc["scenes"][doc["scene"]]["nodes"]
    require(rig in roots and room in roots, "missing room or pet scene root")
    visited = set()

    def walk(i):
        require(0 <= i < len(doc["nodes"]) and i not in visited,
                "invalid child, cycle or multiple parents")
        visited.add(i)
        for child in doc["nodes"][i].get("children", []):
            walk(child)

    for i in roots:
        walk(i)
    require(len(visited) == len(names), "unreachable nodes")
    for parent, expected in ((rig, (*FORM_NAMES, *HAT_NAMES, *EYEWEAR_NAMES, *FACE_NAMES, "Eye_L", "Eye_R")),
                             (room, (*DECOR_NAMES, *VINYL_PROPS, "Room_Floor", "Room_Wall_R",
                                     "Room_Wall_L", "Room_Shelf", "Room_Details"))):
        require(all(names[n] in doc["nodes"][parent]["children"] for n in expected),
                "unexpected scene hierarchy")

    triangle_count = 0
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            attr = primitive["attributes"]
            p, n, uv = (arrays[attr[k]] for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
            ind = arrays[primitive["indices"]].reshape(-1,3)
            require(len(p) == len(n) == len(uv) and ind.max() < len(p)
                    and np.all((uv >= 0) & (uv <= 1))
                    and np.allclose(np.linalg.norm(n, axis=1), 1, atol=1e-6),
                    mesh["name"] + ": invalid index, UV or unit normal")
            if "normalTexture" in doc["materials"][primitive["material"]]:
                frame = arrays[attr["TANGENT"]]
                require(frame.shape == (len(p), 4)
                        and np.allclose(np.linalg.norm(frame[:, :3], axis=1), 1, atol=1e-6)
                        and np.allclose(np.sum(n * frame[:, :3], axis=1), 0, atol=1e-6)
                        and np.all(abs(frame[:, 3]) == 1), mesh["name"] + ": invalid tangent frame")
            face = p[ind]
            cross = np.cross(face[:,1]-face[:,0], face[:,2]-face[:,0])
            require(np.all(np.sum(cross * n[ind].mean(axis=1), axis=1) > 0),
                    mesh["name"] + ": inward or degenerate face")
            if mesh["name"] in FORM_NAMES:
                # UV islands duplicate edge vertices; after welding positions, each
                # edge must have two faces and the copies must shade identically.
                _, first, weld = np.unique(p, axis=0, return_index=True, return_inverse=True)
                edges = weld[ind[:, [0, 1, 1, 2, 2, 0]]].reshape(-1, 2)
                _, counts = np.unique(np.sort(edges, axis=1), axis=0, return_counts=True)
                require(np.all(counts == 2) and np.allclose(n, n[first][weld], atol=1e-6),
                        mesh["name"] + ": open mesh or discontinuous seam normals")
                t0, t1, t2 = uv[ind].transpose(1, 0, 2)
                u, v = t1 - t0, t2 - t0
                require(np.all(abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]) > 1e-6),
                        mesh["name"] + ": collapsed UV triangle")
            triangle_count += len(ind)

    camera = doc["nodes"][names["Camera_Isometric"]]
    require(names["Camera_Isometric"] in roots, "camera must be a scene root")
    ortho = doc["cameras"][camera["camera"]]["orthographic"]
    inverse = np.asarray(camera["rotation"]) * [-1, -1, -1, 1]
    magnitudes = np.array([ortho["xmag"], ortho["ymag"]])

    def project(points):
        return rotate_points(inverse, points - camera["translation"])

    def visible_vertices(i, transform):
        node = doc["nodes"][i]
        if node["name"].startswith("Shadow_"):
            return
        scale = np.asarray(node.get("scale", [1, 1, 1]))
        if not np.any(scale):
            return

        def local(points):
            return transform(rotate_points(node.get("rotation", [0, 0, 0, 1]), points * scale)
                             + node.get("translation", [0, 0, 0]))

        if "mesh" in node:
            for primitive in doc["meshes"][node["mesh"]]["primitives"]:
                yield local(arrays[primitive["attributes"]["POSITION"]])
        for child in node.get("children", []):
            yield from visible_vertices(child, local)

    # Check the central arrangement against the embedded reference camera;
    # the surrounding full-bleed set is intentionally larger than this frame.
    prop_roots = [names[name] for name in (*DECOR_NAMES, "Room_Details", "Room_Shelf")]
    visible = np.concatenate([v for root in [*prop_roots, rig] for v in visible_vertices(root, project)])
    projected = visible[:, :2] / magnitudes
    require(np.max(abs(projected)) < .75 and ortho["znear"] < -visible[:, 2].max()
            and -visible[:, 2].min() < ortho["zfar"], "embedded camera has insufficient room clearance")
    hero = project(np.asarray(RIG))[:2] / magnitudes
    require(abs(hero[0]) < .05 and -.2 < hero[1] < -.05, "pet is outside the camera hero zone")

    # The reading lamp must remain clear of the widest accessory at rest in the native camera.
    yaw = math.atan2(2.4, 5.1)
    pitch = -math.atan2(2.35, math.hypot(2.4, 5.1))
    camera_q = attitude(math.degrees(yaw), math.degrees(pitch), 0)
    backward = rotate_points(camera_q, np.array([0, 0, 1]))
    eye = np.array([0, .55, 0]) + 6.1 * backward
    camera_inverse = camera_q * [-1, -1, -1, 1]

    def perspective_x(positions):
        p = rotate_points(camera_inverse, positions - eye)
        return p[:, 0] / -p[:, 2]

    lamp_x = perspective_x(np.concatenate(list(visible_vertices(names["Decor_Lamp"], lambda p: p))))
    # Give the rig the full headphone width, including the depth of the head.
    widest = np.array([(x, y, z) for x in (-.70,.70) for y in (.20,1.20) for z in (-.09,.33)])
    require(lamp_x.max() + .004 < perspective_x(widest).min(),
            "lamp crosses the pet and headphone silhouette")

    body = next(m for m in doc["materials"] if m["name"] == "Mat_PetBody")
    for slot, expected in ((body["pbrMetallicRoughness"]["baseColorTexture"], "tex_clay"),
                           (body["normalTexture"], "norm_clay")):
        require(images[doc["textures"][slot["index"]]["source"]]["name"] == expected,
                f"Mat_PetBody: expected {expected}")
    require(body["normalTexture"]["scale"] == .38, "wrong body relief strength")
    for name in FORM_NAMES:
        mesh = doc["meshes"][doc["nodes"][names[name]]["mesh"]]
        mat = doc["materials"][mesh["primitives"][0]["material"]]
        require(mat["name"] == "Mat_PetBody", name + ": wrong body material")

    frame = doc["nodes"][names["Room_FramedPrint"]]
    photo = doc["nodes"][names["Room_FramePhoto"]]
    require(names["Room_FramePhoto"] in frame["children"], "photo surface must be inside its frame")
    picture = doc["meshes"][photo["mesh"]]["primitives"][0]
    photo_mat = doc["materials"][picture["material"]]
    photo_slot = photo_mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    require(photo_mat["name"] == "Mat_FramedPhoto"
            and images[doc["textures"][photo_slot]["source"]]["name"] == "art_cut_paper"
            and np.array_equal(arrays[picture["attributes"]["TEXCOORD_0"]], [[0,1],[1,1],[0,0],[1,0]]),
            "invalid photo surface material or UV layout")

    album = doc["nodes"][names["Decor_AlbumFloat"]]
    front = doc["meshes"][album["mesh"]]["primitives"][0]
    art = doc["materials"][front["material"]]
    slot = art["pbrMetallicRoughness"]["baseColorTexture"]
    require(art["name"] == "Mat_AlbumArt" and images[doc["textures"][slot["index"]]["source"]]["name"] == "album_art"
            and np.array_equal(arrays[front["attributes"]["TEXCOORD_0"]], [[0,1],[1,1],[0,0],[1,0]]),
            "invalid album front material or UVs")

    animations = doc["animations"]
    require([a["name"] for a in animations] == [name for name, _ in CLIPS],
            "incorrect animation names/order")
    expected = {(rig, "translation"), (rig, "rotation")} | {
        (names[prop], path) for prop in VINYL_PROPS for path in ("translation", "rotation", "scale")}
    for clip, (_, duration) in zip(animations, CLIPS):
        channels = clip["channels"]
        require(len(channels) == len(expected) and
                {(c["target"]["node"], c["target"]["path"]) for c in channels} == expected,
                "wrong animation targets")
        for channel in channels:
            target = channel["target"]
            node, path = target["node"], target["path"]
            sampler = clip["samplers"][channel["sampler"]]
            t = arrays[sampler["input"]].ravel()
            values = arrays[sampler["output"]]
            require(t[0] == 0 and np.isclose(t[-1], duration)
                    and np.all((np.diff(t) > 0) & (np.diff(t) <= 1/60+1e-6)), "wrong sample cadence")
            rotation_track = path == "rotation"
            require(sampler["interpolation"] == "LINEAR" and values.shape ==
                    (len(t), 4 if rotation_track else 3), "invalid linear sampler")
            keys = values
            rest = np.asarray(doc["nodes"][node].get(path, [0,0,0,1]), dtype=np.float32)
            if rotation_track:
                require(np.allclose(np.linalg.norm(keys, axis=1), 1, atol=1e-6)
                        and np.all(np.sum(keys[:-1]*keys[1:], axis=1) > 0)
                        and np.array_equal(keys[0], rest) and
                        (np.array_equal(keys[-1], rest) or np.array_equal(keys[-1], -rest)),
                        "invalid quaternion keys")
                if node == rig and clip["name"] == "Happy_Spin":
                    yaw = np.unwrap(2 * np.arctan2(keys[:, 1], keys[:, 3]))
                    require(np.isclose(yaw[-1] - yaw[0], math.tau), "spin is not a full Y turn")
            else:
                require(np.array_equal(keys[0], rest) and np.array_equal(keys[-1], rest),
                        "animation does not return to exact rest")
            if node != rig and path == "scale":
                require(rest.max() == 0 and (np.isclose(keys.max(), 1) if clip["name"] == "Idle_VinylVibe"
                        else not values.any()), "incorrect vinyl prop visibility")

    rows = [
        ("GLB header", f"glTF 2.0 · {len(payload):,} bytes"),
        ("Chunks", f"JSON {len(chunks[b'JSON']):,} / BIN {len(binary):,} bytes"),
        ("Buffer layout", f"{limit:,} payload bytes · {len(views)} aligned views"),
        ("Accessor min/max", f"{len(arrays)} checked against binary"),
        ("Meshes", f"{len(doc['meshes'])} · {triangle_count:,} triangles"),
        ("Named rig nodes", ", ".join((*FORM_NAMES, "Eye_L", "Eye_R", *HAT_NAMES))),
        ("Named room decor", ", ".join(DECOR_NAMES)),
        ("Node hierarchy", f"{len(names)} unique reachable nodes · Room_Base + Pet_Rig + camera"),
        ("Camera framing", f"{np.max(abs(projected[:, 0])):.0%} horizontal / "
                           f"{np.max(abs(projected[:, 1])):.0%} vertical of embedded half-frame"),
        ("Animations", ", ".join(f"{name} ({duration:.1f} s)" for name, duration in CLIPS)),
        *[(name, f"{len(data):,} bytes") for name, data in textures.items()],
    ]
    print(f"{'Check':<21} Result\n{'-'*21} {'-'*60}")
    for key, value in rows:
        print(f"{key:<21} {value}")


def write_changed(path, data):
    if path.exists() and path.read_bytes() == data:
        return
    # Replace only after writing a complete file, in the same directory/volume.
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=f".{path.name}.",
                                     delete=False) as handle:
        temporary = Path(handle.name)
        try:
            handle.write(data)
            handle.close()
            temporary.chmod(0o644)
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="validate existing assets without writing")
    args = parser.parse_args()
    output = ROOT / "xiaotie_space.glb"
    materials = pet_outfit_maps()
    sprites = pet_outfit_sprites()
    if args.check:
        validate(output.read_bytes(), asset_textures())
        for name, payload in materials.items():
            require((ROOT / name).read_bytes() == payload, name + ": outfit map is stale")
        for name, payload in sprites.items():
            require((ROOT.parent / "pet" / name).read_bytes() == payload, name + ": outfit sprite is stale")
        return
    for name, payload in materials.items():
        write_changed(ROOT / name, payload)
    for name, payload in sprites.items():
        write_changed(ROOT.parent / "pet" / name, payload)
    textures = asset_textures()
    payload = make_scene(textures)
    validate(payload, textures)
    write_changed(output, payload)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        raise SystemExit(f"Xiaotie asset pipeline: {error}") from error
