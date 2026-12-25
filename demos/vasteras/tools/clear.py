# Kamerabanornas fria höjd: max hushöjd (och 14 m för träd) inom 6 m från varje punkt längs banan.
import json, math, sys
import numpy as np
d=json.load(open('demos/vasteras/data/vasteras.json'))
S=int(d['size_m']); c=4.0; n=int(S/c)+1
H=np.zeros((n,n),np.float32)
def fill(pts,h):
    xs=[p[0] for p in pts]; zs=[p[1] for p in pts]
    x0,x1=int(max(0,min(xs))/c),int(min(S-1,max(xs))/c)+1; z0,z1=int(max(0,min(zs))/c),int(min(S-1,max(zs))/c)+1
    for zi in range(z0,z1+1):
        z=zi*c; xsx=[]
        for i in range(len(pts)):
            a=pts[i-1]; b=pts[i]
            if (a[1]>z)!=(b[1]>z): xsx.append(a[0]+(z-a[1])*(b[0]-a[0])/(b[1]-a[1]))
        xsx.sort()
        for k in range(0,len(xsx)-1,2):
            i0=max(0,int(xsx[k]/c)); i1=min(n-1,int(xsx[k+1]/c))
            H[zi,i0:i1+1]=np.maximum(H[zi,i0:i1+1],h)
for b in d['buildings']: fill(b['pts'],float(b['h'])+3)
for t in d['gen']['trees']:
    xi,zi=int(t[0]/c),int(t[1]/c)
    if 0<=xi<n and 0<=zi<n: H[zi,xi]=max(H[zi,xi],14)
P=np.pad(H,1); H=np.max(np.stack([P[1+dz:1+dz+n,1+dx:1+dx+n] for dz in (-1,0,1) for dx in (-1,0,1)]),axis=0)
specials={(590,1365):95,(911,1823):68}
for (x,z),h in specials.items(): H[int(z/c)-3:int(z/c)+4,int(x/c)-3:int(x/c)+4]=h
import os; os.makedirs('demos/vasteras/tools/out', exist_ok=True)
np.save('demos/vasteras/tools/out/hmap.npy',H)
