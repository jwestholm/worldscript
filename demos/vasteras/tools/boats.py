import json, math
d=json.load(open('demos/vasteras/data/vasteras.json'))
W=[a['pts'] for a in d['areas'] if a['c']=='water']
def inside(q,pts):
    c=False
    for i in range(len(pts)):
        a=pts[i];b=pts[i-1]
        if (a[1]>q[1])!=(b[1]>q[1]) and q[0]<(b[0]-a[0])*(q[1]-a[1])/(b[1]-a[1])+a[0]: c=not c
    return c
def wet(q): return any(inside(q,p) for p in W) or q[1]>4971
def ellipse(cx,cz,rx,rz,rot=0,n=24):
    out=[]
    for i in range(n):
        a=2*math.pi*i/n; x=rx*math.cos(a); z=rz*math.sin(a)
        c,s=math.cos(rot),math.sin(rot); out.append([round(cx+x*c-z*s,1),round(cz+x*s+z*c,1)])
    return out
B=[("tur","tour",ellipse(1440,2640,290,70,0.08),5.5,[0.95,0.95,0.93]),
   ("motor1","motor",[[1420,2200],[1400,2260],[1366,2330],[1362,2420],[1335,2520],[1250,2585],[1322,2500],[1350,2420],[1352,2330],[1385,2260]],9,[0.95,0.95,0.95]),
   ("motor2","motor",[[2010,2170],[2062,2300],[2060,2450],[1950,2560],[1800,2620],[1900,2490],[1985,2350],[1965,2230]],10,[0.75,0.1,0.1]),
   ("segel1","sail",ellipse(1500,2900,260,160,0.1),3.5,[0.96,0.96,0.96]),
   ("segel2","sail",ellipse(2000,2800,220,140,-0.4),3.2,[0.15,0.2,0.4]),
   ("segel3","sail",ellipse(900,3000,300,150,0.3),3.8,[0.96,0.96,0.96]),
   ("motor3","motor",ellipse(2150,2900,160,60,0.2),8,[0.95,0.95,0.95])]
out=[]
for bid,t,path,v,col in B:
    # tätare punkter för kontroll
    dry=[]
    for i in range(len(path)):
        a=path[i-1]; b=path[i]
        for k in range(10):
            q=(a[0]+(b[0]-a[0])*k/10,a[1]+(b[1]-a[1])*k/10)
            if not wet(q): dry.append([round(q[0]),round(q[1])])
    print(bid,'torra:',len(dry),dry[:4])
    out.append({"id":"bat_"+bid,"kind":"city_boats","at":path[0],"data":{"type":t,"path":path,"speed_mps":v,"color":col}})
json.dump(out,open('demos/vasteras/tools/out/boats_out.json','w'))
