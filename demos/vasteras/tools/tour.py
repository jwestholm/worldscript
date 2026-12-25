# Drönarfilmen över Västerås: skriver demos/vasteras/demo.json:s tour och kontrollerar banorna mot höjdkartan.
import json, math, sys
import numpy as np
H=np.load('demos/vasteras/tools/out/hmap.npy'); C=4.0; N=H.shape[0]
def hat(x,z):
    xi,zi=int(x/C),int(z/C)
    return float(H[zi,xi]) if 0<=xi<N and 0<=zi<N else 0.0
def cr(keys,e):
    n=len(keys); V=lambda a:np.array(a,float)
    cum=[0.0]
    for i in range(1,n):
        cum.append(cum[-1]+max(0.01,np.linalg.norm(V(keys[i][0])-V(keys[i-1][0]))+0.1*np.linalg.norm(V(keys[i][1])-V(keys[i-1][1]))))
    t0=e*cum[-1]; i=1
    while i<n-1 and cum[i]<t0: i+=1
    t=min(1,max(0,(t0-cum[i-1])/max(1e-6,cum[i]-cum[i-1])))
    out=[]
    for k in range(2):
        p1=V(keys[i-1][k]); p2=V(keys[i][k])
        p0=V(keys[i-2][k]) if i-2>=0 else p1-(p2-p1)
        p3=V(keys[i+1][k]) if i+1<n else p2+(p2-p1)
        out.append(0.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3))
    return out, cum[-1]
def check(name,seg):
    worst=(1e9,None)
    if 'keys' in seg:
        for j in range(201):
            (p,l),L=cr(seg['keys'],j/200)
            cl=p[1]-hat(p[0],p[2])
            if cl<worst[0]: worst=(cl,[round(v) for v in p])
        sp=L/seg['s']
    elif seg.get('do')=='orbit':
        c=seg['center']; r=seg['radius_m']
        for j in range(101):
            a=math.radians(seg['start_deg']+seg['sweep_deg']*j/100)
            p=[c[0]+math.sin(a)*r,c[1]+seg['height'],c[2]+math.cos(a)*r]
            cl=p[1]-hat(p[0],p[2])
            if cl<worst[0]: worst=(cl,[round(v) for v in p])
        sp=math.radians(seg['sweep_deg'])*r/seg['s']
    else: return
    flag='  <<< FÖR LÅGT' if worst[0]<4 else ''
    print('%-12s fri höjd %6.1f m vid %s, fart %.1f m/s%s'%(name,worst[0],worst[1],sp,flag))
K=lambda p,l:[list(p),list(l)]
L=5664
segs=[]
def add(name,seg):
    check(name,seg); segs.append(seg)
add('titel',{"do":"card","s":4.5,"text":"VÄSTERÅS","sub":"en sommarkväll · drönarflygning","size":72,"fade_s":1.2,"fade_in":False,"pos":[4470,40,830],"look_at":[4476,1,737]})
# 1. Brandthovda: lågt längs gatan förbi Volvon, stiger och vänder mot stan i väster
add('öppning',{"do":"shot","s":13,"cut":True,"ease":True,"keys":[
  K([4484,17,778],[4476,1.0,737]),K([4481,22,745],[4474,1,712]),K([4470,32,712],[4440,4,650]),K([4430,60,700],[3800,20,900]),K([4400,90,760],[2500,40,1100])],
  "captions":[{"at":0.8,"s":4.5,"text":"Brandthovda, östra Västerås."},{"at":6,"s":5,"text":"En vit Volvo väntar på Lerkärlsgatan."}]})
add('jakt1',{"do":"drive","route":"drive","entity":"volvon","cam":"chase","height":[16,26],"behind_m":26,"lead_m":20,"from_m":4,"to_m":1100,"ease":[0.25,0.0],"side_m":1.3,"s":15,"cut":True,"cam_smooth_m":14,
  "captions":[{"at":2,"s":4.5,"text":"Fredag kväll. Destination: Stora torget."}]})
add('e18 topp',{"do":"drive","route":"drive","entity":"volvon","cam":"top","height":[30,85],"tilt":0.45,"lead_m":40,"from_m":1100,"to_m":2500,"ease":[0.0,0.0],"side_m":1.3,"s":16,"blend":0.3,"cam_smooth_m":40,
  "captions":[{"at":2,"s":4.5,"text":"E18 västerut. 5,7 kilometer från dörr till torg."},{"at":9,"s":4.5,"text":"Längs vägen: reklam för stadens stolthet."}]})
add('e18 sida',{"do":"drive","route":"drive","entity":"volvon","cam":"chase","height":[12,18],"behind_m":34,"lead_m":30,"from_m":2500,"to_m":4100,"ease":[0.0,0.0],"side_m":1.3,"s":17,"blend":0.3,"cam_smooth_m":24,
  "captions":[{"at":3,"s":4,"text":"På riktigt tar det åtta minuter."},{"at":9,"s":4,"text":"Det här är inte på riktigt."}]})
add('in mot stan',{"do":"drive","route":"drive","entity":"volvon","cam":"top","height":[75,48],"tilt":0.7,"lead_m":45,"from_m":4100,"to_m":L-12,"ease":[0.0,0.4],"side_m":1.3,"s":18,"blend":0.3,"cam_smooth_m":30,
  "captions":[{"at":1,"s":4,"text":"Kopparbergsvägen. Ingen fartkamera i sikte."},{"at":6,"s":4.5,"text":"Västerås kallar sig cykelstaden. Med rätta."},{"at":12,"s":5,"text":"Framme. Stora torget."}]})
# 2. Stora torget: lågt över torget mot Stadshotellet, duvor och folk
add('torget',{"do":"shot","s":14,"cut":True,"ease":True,"keys":[
  K([700,9,1548],[688,10,1460]),K([708,8,1528],[688,11,1458]),K([712,11,1512],[686,13,1455]),K([725,30,1535],[640,40,1400]),K([720,52,1545],[600,55,1370])],
  "captions":[{"at":1,"s":5.5,"text":"Stora torget. Stadshotellet, ritat av Erik Hahr, 1907."},{"at":8,"s":4.5,"text":"Duvorna har varit här längre."}]})
# 3. Domkyrkan: stigande kretsning runt tornet
add('domkyrkan',{"do":"orbit","center":[590,62,1365],"radius_m":105,"height":-18,"start_deg":95,"sweep_deg":200,"s":18,"cut":True,
  "captions":[{"at":1,"s":6,"text":"Domkyrkan. Spiran ritades av Nicodemus Tessin d.y. 1694."},{"at":9,"s":5,"text":"91,8 meter upp till korset. Nedanför: Kyrkbackens trähus."}]})
# 4. Över stan österut mot Skrapan, stiger längs glasfasaden
add('skrapan',{"do":"shot","s":15,"cut":True,"ease":True,"keys":[
  K([760,70,1420],[1115,50,1520]),K([960,60,1470],[1118,55,1510]),K([1060,45,1560],[1118,60,1510]),K([1180,90,1580],[1100,85,1500]),K([1240,130,1560],[900,30,1700])],
  "captions":[{"at":2,"s":5,"text":"Skrapan: 25 våningar, 81 meter."},{"at":9,"s":5,"text":"Västerås högsta hus sedan 1960-talet."}]})
# 5. Stadshustornet och längs Svartån ner till slottet och Mälaren
add('svartån',{"do":"shot","s":24,"cut":True,"ease":True,"keys":[
  K([1050,95,1700],[911,55,1823]),K([1000,80,1800],[900,45,1830]),K([930,60,1890],[830,10,1940]),K([850,40,1900],[800,8,1980]),K([800,30,1930],[800,5,2040]),K([860,26,2040],[925,5,2120]),K([915,22,2130],[950,4,2230]),K([945,20,2250],[968,3,2400]),K([968,18,2380],[1000,4,2600])],
  "captions":[{"at":1,"s":6,"text":"Stadshustornet, 65 meter. 47 klockor spelar varje timme."},{"at":9,"s":5.5,"text":"Svartån, förbi Turbinhuset och Västerås slott."},{"at":17,"s":5,"text":"Svartån mynnar i Mälaren."}]})
# 6. Lågt över vattnet bland måsarna, mot Ångkraftverket
add('mälaren',{"do":"shot","s":24,"cut":True,"ease":True,"keys":[
  K([1250,16,2530],[1600,10,2350]),K([1450,24,2500],[1900,15,2200]),K([1800,30,2420],[2085,25,1920]),K([1990,28,2330],[2085,28,1915]),K([2040,40,2150],[2085,30,1910])],
  "captions":[{"at":2,"s":5,"text":"Mälaren, Sveriges tredje största sjö."},{"at":13,"s":7,"text":"Ångkraftverket från 1917. I dag Kokpunkten och Steam Hotel."}]})
# 7. Slut: upp och bakåt, hela stan i kvällsljuset
add('final',{"do":"shot","s":22,"cut":True,"ease":True,"keys":[
  K([1650,60,2300],[1100,30,1600]),K([1520,140,2620],[1000,20,1550]),K([1420,230,2950],[950,0,1500]),K([1330,280,3150],[900,0,1450])],
  "captions":[{"at":3,"s":5,"text":"Solen går ner över Mälardalen."},{"at":12,"s":6,"text":"Gurkstaden tänder lamporna. God natt."}]})
p='demos/vasteras/demo.json'
d=json.load(open(p))
d['tour']['segments']=segs
tot=sum(s['s'] for s in segs)
# himlen tonar mot efterglöd över Mälaren och slutet: fönster och gatlyktor tänds
d['tour']['sky']={"time":"afterglow","from_s":round(tot-48,1),"to_s":round(tot-6,1),"atmosphere":{"ambient":0.26,"exposure":1.2}}
d['tour']['end']={"text":"VÄSTERÅS","sub":"karta © OpenStreetMap-bidragsgivare · byggd i WorldScript","at_s":0,"hold_s":6,"fade_s":2.5,"dim":0.7}
json.dump(d,open(p,'w'),ensure_ascii=False,indent=1)
print('längd', sum(s['s'] for s in segs),'s')
