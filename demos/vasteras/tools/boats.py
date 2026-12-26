# Båtarnas banor på Mälaren: skriver tools/out/boats_out.json (rekvisita) och listar punkter på land.
import json, math, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..', '..', 'tools'))
from osm_tour import City, dry_points
CITY = City('demos/vasteras/data/vasteras.json')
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
    dry=[q for q in dry_points(CITY, path) if q[1] <= CITY.size]  # söder om kartan är det sjö
    print(bid,'torra:',len(dry),dry[:4])
    out.append({"id":"bat_"+bid,"kind":"city_boats","at":path[0],"data":{"type":t,"path":path,"speed_mps":v,"color":col}})
os.makedirs('demos/vasteras/tools/out', exist_ok=True)
json.dump(out,open('demos/vasteras/tools/out/boats_out.json','w'))
