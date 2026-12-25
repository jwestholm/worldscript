import json, math
d=json.load(open('demos/vasteras/data/vasteras.json'))
R=[tuple(p) for p in d['route']]
cum=[0]
for i in range(1,len(R)): cum.append(cum[-1]+math.dist(R[i-1],R[i]))
def at(m):
    for i in range(1,len(R)):
        if cum[i]>=m:
            t=(m-cum[i-1])/max(1e-6,cum[i]-cum[i-1]); a,b=R[i-1],R[i]
            L=math.dist(a,b); return (a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t),((b[0]-a[0])/L,(b[1]-a[1])/L)
    return R[-1],(1,0)
def inside(q,pts):
    c=False; n=len(pts)
    for i in range(n):
        a=pts[i];b=pts[i-1]
        if (a[1]>q[1])!=(b[1]>q[1]) and q[0]<(b[0]-a[0])*(q[1]-a[1])/(b[1]-a[1])+a[0]: c=not c
    return c
def segd(q,a,b):
    ab=(b[0]-a[0],b[1]-a[1]); L2=ab[0]**2+ab[1]**2 or 1e-6
    t=max(0,min(1,((q[0]-a[0])*ab[0]+(q[1]-a[1])*ab[1])/L2))
    return math.dist(q,(a[0]+ab[0]*t,a[1]+ab[1]*t))
B=[b['pts'] for b in d['buildings']]
RD=[(r['pts'],r['w']) for r in d['roads'] if r['c'] not in ('tree_row',) and not r['c'].startswith('b_')]
def free(q,w):
    for pts in B:
        if abs(pts[0][0]-q[0])<200 and abs(pts[0][1]-q[1])<200:
            if inside(q,pts): return False
            for i in range(len(pts)):
                if segd(q,pts[i-1],pts[i])<w*0.6+2: return False
    for pts,rw in RD:
        if abs(pts[0][0]-q[0])>1500 and abs(pts[-1][0]-q[0])>1500: continue
        for i in range(1,len(pts)):
            if segd(q,pts[i-1],pts[i])<rw/2+2.5: return False
    return True
import sys
ads=json.load(open(sys.argv[1]))
out=[]
for ad in ads:
    m=ad.pop('m'); side=ad.pop('side',1); w=ad.get('width_m',12)
    ok=None
    for dm in range(0,80,6):
      for off in (14,18,22,27,33,40):
        for mm in (m+dm, m-dm):
            p,t=at(mm); r=(-t[1]*side,t[0]*side)
            q=(p[0]+r[0]*off,p[1]+r[1]*off)
            if free(q,w): ok=(q,mm); break
        if ok: break
      if ok: break
    if not ok: print('miss',ad['text']); continue
    q,mm=ok; f,_=at(max(0,mm-90))
    out.append({"id":"skylt_%d"%len(out),"kind":"billboard","at":[round(q[0],1),round(q[1],1)],"face":[round(f[0],1),round(f[1],1)],"data":ad})
    print(ad['text'],round(mm),q)
json.dump(out,open(sys.argv[2],'w'),ensure_ascii=False)
