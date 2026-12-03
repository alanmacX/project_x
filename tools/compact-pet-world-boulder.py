"""Offline vertex-cluster reduction of Poly Haven's CC0 Boulder 01 glTF.
Usage: python3 tools/compact-pet-world-boulder.py /path/to/boulder_01_1k.gltf
"""
import json,sys
from pathlib import Path
import numpy as np

src=Path(sys.argv[1])
j=json.loads(src.read_text())
data=(src.parent/j['buffers'][0]['uri']).read_bytes()
def arr(i,ty,n):
    a=j['accessors'][i]
    v=j['bufferViews'][a['bufferView']]
    return np.frombuffer(data,dtype=ty,offset=v.get('byteOffset',0)+a.get('byteOffset',0),
        count=a['count']*n).reshape(-1,n)
p,n,f=arr(0,'<f4',3),arr(1,'<f4',3),arr(3,'<u4',1).reshape(-1,3)
key=np.floor((p-p.min(0))/.048).astype(np.int32)
_, remap, count=np.unique(key,axis=0,return_inverse=True,return_counts=True)
def average(values):
    return np.stack([np.bincount(remap,weights=values[:,axis])/count for axis in range(3)],axis=-1)
p,n=average(p),average(n)
n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-5)
f=remap[f]
f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,2]!=f[:,0])]
_,unique=np.unique(np.sort(f,axis=1),axis=0,return_index=True)
f=f[np.sort(unique)]
dst=Path(__file__).parent/'pet-world-source'/'coastal_boulder.npz'
np.savez_compressed(dst,p=p.astype('<f4'),n=n.astype('<f4'),i=f.astype('<u2'))
print(f'{len(p)} vertices, {len(f)} triangles')
