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
  [[1600,GY+12,918],[1594.8,GY+3,949]],   # öster om ladan (by/b7_4_0, x 1582-1593.5, z 919-931), inte genom den
  [[1597.5,GY+4.5,929],[1594.8,GY+2.2,945]],
  [[1594.8,GY+1.9,936.2],[1594.8,GY+1.6,946.2]]],
  "captions":[{"at":2,"s":6,"text":"Borgvattnet, Ragunda socken i Jämtland. Byn ligger nere vid Borgsjön."},
              {"at":9,"s":7,"text":"Uppe på berget, 470 meter över havet: kyrkogården."},
              {"at":17,"s":9,"text":"Och prästgården, byggd 1876. Röda huset och ladan bredvid."}]}
card0={"do":"card","s":4.5,"hold":0,"text":"Borgvattnets prästgård","sub":"Ragunda, Jämtland · 1876","fade_in":False,"pos":[1395,GY+62,805],"look_at":[1475,GY,885]}
SALEN=R("n_salen",0.55,0.78)                 # i salen, mot gungstolen i västra hörnet
CHAIR=LA("n_salen",0.9,0.64,0.7)
titta=[card0, fly,
 rooms([{"pos":[1594.8,936.2]}, R("n_hall",0.62,0.45)], hold=3,
   caps=[(1,7,"Farstun och hallen. Trappan upp börjar direkt till vänster. Här hörde prästerna steg och någon som tog av sig rocken.")]),
 rooms([R("n_hall",0.62,0.45), SALEN], hold=7, look_at=CHAIR,
   caps=[(3,7,"Stora salen. Långbordet, kakelugnen, gungstolen i hörnet."),(10,8,"Erik Lindgren satt och läste här på kvällarna. Två gånger kastades han ur stolen av något han inte såg.")]),
 rooms([SALEN, R("n_salen",0.3,0.66)], hold=4, look_at=LA("n_salen",0.85,0.97,1.2),
   caps=[(1,8,"1930 såg Rudolf Tängdén en dam i grått komma ur ett hörn här. Hon gick in i Expeditionen. Rummet var tomt.")]),
 rooms([R("n_salen",0.3,0.66), R("n_exp",0.18,0.5)], hold=3,
   caps=[(2,7,"Expeditionen, prästens gamla kontor. 1927 hörde Nils Hedlund steg här medan han städade.")]),
 rooms([R("n_exp",0.18,0.5), H+"n_hall", R("o_allrum",0.66,0.55)], hold=2,
   caps=[(6,6,"Trappan vindlar upp till övervåningen.")]),
 rooms([R("o_allrum",0.66,0.55), R("o_grat",0.25,0.6)], hold=6, look_around_deg=60,
   caps=[(2,8,"Gråterskornas rum. 1941 vaknade stiftssekreteraren Inga Flodin i vindsvåningen klockan fyra."),(10,7,"Tre kvinnor i svart, lila och grått satt i en soffa som inte fanns där, och stirrade på henne.")]),
 rooms([R("o_grat",0.25,0.6), H+"o_allrum", R("o_bla",0.3,0.62)], hold=5, look_around_deg=50,
   caps=[(4,7,"Blå rummet. Porträttet av pojken. Täcket som dras av i natten.")]),
]
end1={"text":"Borgvattnets prästgård","sub":"Ett av Sveriges mest omtalade spökhus. Rekonstruktion i WorldScript.","at_s":1.0,"hold_s":8.0,"fade_s":3.0,"dim":0.6}
# Människorna i huset: kapitel med kort, i minnets stämning
def chap(title, sub): return {"do":"card","s":5.0,"hold":0,"text":title,"sub":sub,"size":44}
manniskor=[card0, {**fly, "s":22, "captions":[{"at":2,"s":8,"text":"Prästgården har haft många invånare. Några av dem berättade vad de var med om."}]},
 rooms([{"pos":[1594.8,936.2]}, R("n_hall",0.5,0.45), R("o_allrum",0.6,0.6)], hold=1),
 chap("1908 · Märta Hedlund","Prästfrun dör i barnsäng i Gula rummet."),
 rooms([R("o_allrum",0.6,0.6), R("o_gula",0.5,0.78)], hold=7, look_at=LA("o_gula",0.2,0.8,0.55),
   haunt=[{"id":"bv.marta","t":-5.0}],
   caps=[(2,7,"Sägnen berättar att hon blev kvar i huset länge efteråt. Ibland syns en grop i sängen, som om någon satt där.")]),
 chap("1927 · Nils Hedlund","Hennes son. Steg i Expeditionen; tvätten nedriven från linan."),
 rooms([R("o_gula",0.5,0.78), R("o_allrum",0.62,0.78)], hold=4, haunt=[{"id":"bv.steps_above","t":1.0}]),
 chap("1930 · Rudolf Tängdén","Den grå damen går genom Stora salen."),
 rooms([R("o_allrum",0.62,0.78), H+"n_hall", R("n_salen",0.3,0.66)], hold=5, look_at=LA("n_salen",0.85,0.97,1.2),
   haunt=[{"id":"bv.grey_lady","t":-4.5}]),
 chap("1941 · Inga Flodin","Tre kvinnor i en soffa som inte fanns."),
 rooms([R("n_salen",0.3,0.66), H+"n_hall", H+"o_allrum", R("o_grat",0.25,0.6)], hold=6, look_around_deg=60,
   haunt=[{"id":"bv.women_crying","t":-5.5}]),
 chap("1945–47 · Erik Lindgren","Gungstolen i Stora salen."),
 rooms([R("o_grat",0.25,0.6), H+"o_allrum", H+"n_hall", SALEN], hold=8, look_at=CHAIR,
   haunt=[{"id":"bv.rocking_seen","t":-7.0},{"id":"bv.rocking_throw","t":-2.5}]),
 chap("1947 · Östersunds-Posten","Biskopen vill ha en vetenskaplig undersökning."),
 chap("1970 · Erik Brännholm","Prästgården blir pensionat. Den som sover en hel natt får ett spökcertifikat."),
]
end2={"text":"Människorna i huset","sub":"Berättelserna är återgivna efter tidningar och vittnesmål.","at_s":0.5,"hold_s":8.0,"fade_s":3.0,"dim":0.6}
# Natten: samma promenad men med manus
natten=[{"do":"card","s":5.0,"hold":0,"text":"Klockan är 02.40","sub":"Borgvattnets prästgård","fade_in":False,"pos":[1594.8,GY+1.9,932.2],"look_at":[1594.8,GY+2.5,946.2]},
 rooms([{"pos":[1594.8,932.2]}, R("n_hall",0.62,0.45)], hold=10, haunt=[{"id":"bv.steps_above","t":1.5},{"id":"bv.coat_stamp","t":-8.5}]),
 rooms([R("n_hall",0.62,0.45), SALEN], hold=10, look_at=CHAIR,
   haunt=[{"id":"bv.rocking","t":-8.0},{"id":"bv.rocking_throw","t":-2.0}]),
 rooms([SALEN, R("n_salen",0.3,0.66)], hold=6, look_at=LA("n_salen",0.85,0.97,1.2),
   haunt=[{"id":"bv.grey_lady","t":-5.0}]),
 rooms([R("n_salen",0.3,0.66), R("n_kok",0.85,0.75)], hold=3, haunt=[{"id":"bv.baby","t":-2.0}]),
 rooms([R("n_kok",0.85,0.75), H+"n_salen", H+"n_hall", R("o_allrum",0.6,0.6)], hold=7, look_at=LA("o_allrum",0.76,0.06,0.9),
   haunt=[{"id":"bv.child_runs","t":-7.5},{"id":"bv.abacus","t":-5.5}]),
 rooms([R("o_allrum",0.6,0.6), R("o_allrum",0.62,0.78), {"peek":H+"o_grat"}], hold=9, peek={"room":H+"o_grat","open":[0.05,0.3],"close":[0.7,0.8],"open_deg":70},
   haunt=[{"id":"bv.women_crying","t":-8.0}]),
 rooms([R("o_allrum",0.62,0.78), R("o_bla",0.3,0.62)], hold=24, look_around_deg=70,
   haunt=[{"id":"bv.beach_ball","t":-23.0},{"id":"bv.weeper","t":-13.5},{"id":"bv.stairs_four","t":-7.0},{"id":"bv.door_close","t":-1.2}]),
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
