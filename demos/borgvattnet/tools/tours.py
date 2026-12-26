# Bygger demots turer och startmeny (demo.json). Kör: python3 demos/borgvattnet/tools/tours.py [markhöjd vid farstun]
import json, sys
import os
P=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'demo.json')
d=json.load(open(P))
O=(1586.3,945.3)
H='huset/'
W=dict(speed_mps=0.8, ahead_m=2.2, look_drop=0.95)
def rooms(route, hold=3, caps=None, **kw):
    s={"do":"rooms","route":route, **W, "hold":hold}
    s.update(kw)
    if caps: s["captions"]=[{"at":a,"s":sec,"text":t} for a,sec,t in caps]
    return s
def R(r,u,v): return {"room":H+r,"at":[u,v]}
def LA(r,u,v,h=1.0): return {"room":H+r,"at":[u,v],"h":h}
GY=float(sys.argv[1]) if len(sys.argv)>1 else 0.0   # markhöjden vid farstun
fly={"do":"shot","s":32,"ease":True,"keys":[
  [[1395,GY+62,805],[1475,GY,885]],
  [[1448,GY+30,852],[1482,GY,898]],
  [[1515,GY+22,925],[1594,GY+4,951]],
  [[1566,GY+11,984],[1594,GY+3,953]],
  [[1588,GY+5,976],[1594.8,GY+2.2,957]],
  [[1594.8,GY+1.9,966],[1594.8,GY+1.6,956]]],
  "captions":[{"at":2,"s":6,"text":"Borgvattnet, Ragunda socken i Jämtland. Byn ligger nere vid Borgsjön."},
              {"at":9,"s":7,"text":"Uppe på berget, 470 meter över havet: kyrkogården."},
              {"at":17,"s":9,"text":"Och prästgården, byggd 1876. Röda huset och ladan bredvid."}]}
card0={"do":"card","s":4.5,"hold":0,"text":"Borgvattnets prästgård","sub":"Ragunda, Jämtland · 1876","fade_in":False,"pos":[1395,GY+62,805],"look_at":[1475,GY,885]}
titta=[card0, fly,
 rooms([{"pos":[1594.8,966]}, R("n_hall",0.5,0.45)], hold=3,
   caps=[(1,6,"Farstukvisten och hallen. Här hörde kyrkoherde Otto Lindgren steg i tamburen, natt efter natt.")]),
 rooms([R("n_hall",0.5,0.45), H+"n_trapphall", R("n_salen",0.3,0.65)], hold=7, look_at=LA("n_salen",0.36,0.34,0.7),
   caps=[(3,7,"Stora salen. Stenspisen, mattan, gungstolen."),(10,7,"Erik Lindgren satt här på kvällarna 1945–47. Tre gånger kastades han ur stolen av något han inte såg.")]),
 rooms([R("n_salen",0.3,0.65), R("n_matsal",0.5,0.45)], hold=4,
   caps=[(2,7,"Matsalen. 1930 såg Rudolf Tängdén en grå kvinna gå genom rummet och försvinna över tröskeln.")]),
 rooms([R("n_matsal",0.5,0.45), H+"n_kammaren", H+"n_hall", R("n_exp",0.55,0.45)], hold=3,
   caps=[(4,6,"Expeditionen. Kyrkböckerna, prästlängden på väggen.")]),
 rooms([R("n_exp",0.55,0.45), H+"n_hall", H+"n_trapphall", R("o_allrum",0.5,0.55)], hold=2,
   caps=[(6,6,"Upp till vindsvåningen.")]),
 rooms([R("o_allrum",0.5,0.55), R("o_grat",0.6,0.5)], hold=6, look_around_deg=60,
   caps=[(2,8,"Gråterskornas rum. 1941 vaknade stiftssekreteraren Inga Flodin här klockan fyra."),(10,7,"Tre kvinnor i svart, lila och grått satt i en soffa som inte fanns där, och stirrade på henne.")]),
 rooms([R("o_grat",0.6,0.5), H+"o_allrum", R("o_bla",0.45,0.5)], hold=5, look_around_deg=50,
   caps=[(4,7,"Blå rummet. Porträttet av pojken. Täcket som dras av i natten.")]),
]
end1={"text":"Borgvattnets prästgård","sub":"Ett av Sveriges mest omtalade spökhus. Rekonstruktion i WorldScript.","at_s":1.0,"hold_s":8.0,"fade_s":3.0,"dim":0.6}
# Människorna i huset: kapitel med kort, i minnets stämning
def chap(title, sub): return {"do":"card","s":5.0,"hold":0,"text":title,"sub":sub,"size":44}
manniskor=[card0, {**fly, "s":22, "captions":[{"at":2,"s":8,"text":"Prästgården har haft många invånare. Några av dem berättade vad de var med om."}]},
 rooms([{"pos":[1594.8,966]}, R("n_hall",0.5,0.45), H+"n_trapphall", R("o_allrum",0.3,0.6)], hold=1),
 chap("1908 · Märta Hedlund","Prästfrun dör i barnsäng i Gula rummet."),
 rooms([R("o_allrum",0.3,0.6), R("o_gula",0.5,0.5)], hold=5, look_around_deg=40,
   caps=[(2,7,"Sägnen berättar att hon blev kvar i huset länge efteråt.")]),
 chap("1927 · Nils Hedlund","Hennes son. Tvätten slits ner på vinden; steg på golvet."),
 rooms([R("o_gula",0.5,0.5), R("o_allrum",0.4,0.75)], hold=4, haunt=[{"id":"bv.steps_above","t":1.0}]),
 chap("1930 · Rudolf Tängdén","Den grå damen går genom matsalen."),
 rooms([R("o_allrum",0.4,0.75), H+"n_trapphall", H+"n_salen", R("n_matsal",0.5,0.3)], hold=5, look_at=LA("n_matsal",0.1,0.8,1.2),
   haunt=[{"id":"bv.grey_lady","t":-4.5}]),
 chap("1941 · Inga Flodin","Tre kvinnor i en soffa som inte fanns."),
 rooms([R("n_matsal",0.5,0.3), H+"n_salen", H+"n_trapphall", H+"o_allrum", R("o_grat",0.65,0.5)], hold=6, look_around_deg=60,
   haunt=[{"id":"bv.women_crying","t":-5.5}]),
 chap("1945–47 · Erik Lindgren","Gungstolen i Stora salen."),
 rooms([R("o_grat",0.65,0.5), H+"o_allrum", H+"n_trapphall", R("n_salen",0.3,0.65)], hold=8, look_at=LA("n_salen",0.36,0.34,0.7),
   haunt=[{"id":"bv.rocking_seen","t":-7.0},{"id":"bv.rocking_throw","t":-2.5}]),
 chap("1947 · Östersunds-Posten","Biskopen vill ha en vetenskaplig undersökning."),
 chap("1970 · Erik Brännholm","Prästgården blir pensionat. Den som sover en hel natt får ett spökcertifikat."),
]
end2={"text":"Människorna i huset","sub":"Berättelserna är återgivna efter tidningar och vittnesmål.","at_s":0.5,"hold_s":8.0,"fade_s":3.0,"dim":0.6}
# Natten: samma promenad men med manus
natten=[{"do":"card","s":5.0,"hold":0,"text":"Klockan är 02.40","sub":"Borgvattnets prästgård","fade_in":False,"pos":[1594.8,GY+1.9,970],"look_at":[1594.8,GY+2.5,956]},
 rooms([{"pos":[1594.8,970]}, R("n_hall",0.5,0.45)], hold=4, haunt=[{"id":"bv.steps_above","t":1.5}]),
 rooms([R("n_hall",0.5,0.45), H+"n_trapphall", R("n_salen",0.25,0.7)], hold=10, look_at=LA("n_salen",0.36,0.34,0.7),
   haunt=[{"id":"bv.rocking","t":-8.0},{"id":"bv.rocking_throw","t":-2.0}]),
 rooms([R("n_salen",0.25,0.7), R("n_matsal",0.5,0.3)], hold=6, look_at=LA("n_matsal",0.15,0.85,1.2),
   haunt=[{"id":"bv.grey_lady","t":-5.0}]),
 rooms([R("n_matsal",0.5,0.3), H+"n_salen", H+"n_trapphall", R("n_kok",0.55,0.86)], hold=3, haunt=[{"id":"bv.baby","t":-2.0}]),
 rooms([R("n_kok",0.55,0.86), H+"n_trapphall", R("o_allrum",0.3,0.6)], hold=3, haunt=[{"id":"bv.child_runs","t":-1.0}]),
 rooms([R("o_allrum",0.3,0.6), R("o_allrum",0.4,0.75), {"peek":H+"o_grat"}], hold=9, peek={"room":H+"o_grat","open":[0.05,0.3],"close":[0.7,0.8],"open_deg":70},
   haunt=[{"id":"bv.women_crying","t":-8.0}]),
 rooms([R("o_allrum",0.4,0.75), R("o_bla",0.5,0.5)], hold=8, look_around_deg=70, haunt=[{"id":"bv.door_close","t":-4.0},{"id":"bv.weeper","t":-6.5}]),
]
end3={"text":"Du klarade natten.","sub":"Härmed intygas att du har vistats i Borgvattnets prästgård mellan klockan 02.40 och 03.00.","at_s":1.0,"hold_s":10.0,"fade_s":3.0,"dim":0.7}
d["tours"]={"titta":{"mood":"day_visit","segments":titta,"end":end1},"manniskor":{"mood":"memory","segments":manniskor,"end":end2},"natten":{"mood":"night_fear","segments":natten,"end":end3}}
d["tour"]={"segments":titta,"end":end1}
d["start_menu"]={"title":"Borgvattnets prästgård","subtitle":"Ragunda, Jämtland · 1876","items":[
 {"label":"Titta runt","sub":"En sommardag, guidad, 4 min","mood":"day_visit","tour":"titta"},
 {"label":"Gå själv","sub":"Samma dag, du styr (WASD, mus)","mood":"day_visit","free":True,"view":0},
 {"label":"Människorna i huset","sub":"Sex berättelser i rummen där det hände, 5 min","mood":"memory","tour":"manniskor"},
 {"label":"Natten","sub":"Klockan 02.40, ficklampa, 3 min","mood":"night_fear","tour":"natten"},
 {"label":"Natten, gå själv","sub":"Du styr. Händelserna kommer när de vill.","mood":"night_fear","free":True,"view":0}]}
json.dump(d,open(P,'w'),ensure_ascii=False,indent=1)
print("ok")
