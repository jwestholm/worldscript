# Bygger demos/pang/worlds/lagenhet.json (lägenheten i PANG!) ur prylar_b.json (byggnadslagret)
# och prylar_c.json (köket). Möbler anges i meter i rummet; at = andel av rummet.
import json, copy, os
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
base = json.load(open(ROOT + '/demos/pang/worlds/prylar_b.json'))
W = copy.deepcopy(base)
W['aged'] = {'dust': 0.0, 'grime': 0.0}
W['world_id'] = 'pang_lagenhet'; W['title'] = 'PANG2! Lägenheten'; W['seed'] = '0x7a26'
O = (10.0, 10.0)
rooms = {
 'vardag': (0, 0, 5.4, 5.0, ['n'], 2, 'living', 'vardag'),
 'kok':    (5.4, 0, 9.4, 2.8, ['n'], 1, 'kitchen', 'kok'),
 'arbete': (5.4, 2.8, 9.4, 5.0, ['e'], 1, 'room', 'arbete'),
 'sovrum': (0, 5.0, 5.4, 8.6, ['s'], 1, 'bedroom', 'sovrum'),
}
plan = None
for l in W['layers']:
    if l['use'] == 'building.plan':
        plan = l['params']
plan['rooms'] = [{"id": k, "floor": "1", "rect": [r[0], r[1], r[2], r[3]], "type": r[6], "scheme": r[7], "windows": "auto",
    "window_count": r[5], "window_sides": r[4], "decay": 0.0} for k, r in rooms.items()]
plan['doors'] = [
 {"floor": "1", "at": [5.4, 1.5], "type": "none", "w": 1.1, "state": "open"},
 {"floor": "1", "at": [5.4, 4.2], "type": "none", "w": 0.9, "state": "open"},
 {"floor": "1", "at": [4.75, 5.0], "type": "none", "w": 0.9, "state": "open"},
]
plan['style']['bars'] = False
plan['style']['sill_streaks'] = False
plan['style']['cell_shutters'] = 0.0
# ljusare rum för skjutbanans kamera (samma som banlib.py)
plan['style'].update({'glass_wear': 0.0, 'broken_glass': 0.0, 'room_ambient': 0.72, 'interior_ambient': 0.6, 'window_fill': 2.0})
sch = plan['shell_data']['schemes']
white = {"mode": "paint", "lower": [0.93, 0.93, 0.91], "upper": [0.93, 0.93, 0.91], "dado": 0, "floor": "wood",
         "floor_color": [0.86, 0.78, 0.63], "ceiling": [0.97, 0.97, 0.96]}
sch['vardag'] = dict(white)
sch['kok'] = dict(white, floor_color=[0.88, 0.82, 0.7])
sch['arbete'] = dict(white, lower=[0.82, 0.88, 0.86], upper=[0.82, 0.88, 0.86])
sch['sovrum'] = dict(white, lower=[0.86, 0.84, 0.8], upper=[0.86, 0.84, 0.8])
sch['room'] = dict(white)
plan['roof'] = {"blocks": [{"rect": [-0.3, -0.3, 9.7, 8.9], "pitch": 20, "ridge": "x"}]}

def uv(room, x, z):
    r = rooms[room]
    return [round((x - r[0]) / (r[2] - r[0]), 4), round((z - r[1]) / (r[3] - r[1]), 4)]

items = {k: [] for k in rooms}
def put(room, kind, x, z, rot=0, variant=None, place=None, **data):
    e = {"kind": kind}
    if place not in ('each_window', 'window_sill'):
        e["at"] = uv(room, x, z); e["rot_deg"] = rot
    if variant is not None: e["variant"] = variant
    if place: e["place"] = place
    if data: e["data"] = data
    items[room].append(e)

# ---- vardagsrum: tv-vägg i väster (inga fönster), soffa mot den, fönster i norr, skänk i söder
V = 'vardag'
put(V, 'home_media_bench', 0.26, 2.5, 90, 0)
put(V, 'home_tv', 0.3, 2.5, 90, 0, on=True, y_off=0.45)
put(V, 'home_shelf', 0.18, 1.1, 90, 0, fill=0.85)
put(V, 'home_shelf', 0.18, 3.9, 90, 0, fill=0.7)
put(V, 'home_vessel', 0.2, 0.95, 0, 1, y_off=2.02, color=[0.6, 0.8, 0.78])
put(V, 'home_vessel', 0.2, 4.0, 0, 10, y_off=2.02)
put(V, 'home_vessel', 0.22, 1.85, 0, 11, y_off=0.45)
put(V, 'home_electronics', 0.25, 3.2, 90, 3, y_off=0.45)
put(V, 'home_sofa', 3.85, 2.5, -90, 0, color=[0.74, 0.8, 0.72], accent=[0.96, 0.88, 0.55])
put(V, 'home_coffee_table', 2.15, 2.5, 90, 0)
put(V, 'home_vessel', 2.05, 2.25, 0, 0, y_off=0.45)
put(V, 'home_vessel', 2.3, 2.75, 0, 8, y_off=0.45)
put(V, 'home_vessel', 2.0, 2.8, 0, 4, y_off=0.45)
put(V, 'home_electronics', 2.35, 2.35, 30, 6, y_off=0.45)
put(V, 'home_vessel', 1.95, 2.55, 0, 5, y_off=0.45)
put(V, 'home_vessel', 2.15, 2.15, 0, 6, y_off=0.45, color=[0.95, 0.7, 0.45])
put(V, 'rug', 2.3, 2.5, 90, 1, w=2.4, d=1.7, color=[0.85, 0.83, 0.76])
put(V, 'home_lamp', 4.75, 0.95, 0, 0)
# matplats mellan köksdörren och tv-väggen: det man ser genom duken från köksdörren
# (runt bord längre in: ett långbord mot köksdörren sköt ut genom soffhörnans duk och syntes avskuret)
put(V, 'home_table', 2.75, 1.6, 0, 1)
put(V, 'home_chair', 2.75, 2.32, 180, 1)
put(V, 'home_chair', 2.02, 1.5, 90, 1)
put(V, 'home_chair', 3.42, 1.2, -90, 1)
put(V, 'home_vessel', 2.67, 1.62, 0, 0, y_off=0.75)
put(V, 'home_vessel', 2.93, 1.42, 0, 5, y_off=0.75)
put(V, 'home_vessel', 2.47, 1.88, 0, 4, y_off=0.75)
put(V, 'home_vessel', 3.05, 1.82, 0, 4, y_off=0.75)
put(V, 'home_vessel', 2.83, 1.92, 0, 11, y_off=0.75)
put(V, 'home_vessel', 2.45, 1.38, 0, 8, y_off=0.75)
put(V, 'home_lamp', 2.75, 1.6, 0, 3, place='ceiling', hang_m=0.95)
put(V, 'home_lamp', 2.2, 2.5, 0, 2, place='ceiling', color=[0.94, 0.93, 0.9])
put(V, 'home_media_bench', 2.2, 4.76, 180, 1)
put(V, 'home_lamp', 1.6, 4.78, 0, 1, y_off=0.48)
put(V, 'home_vessel', 2.5, 4.78, 0, 9, y_off=0.48)
put(V, 'home_vessel', 2.75, 4.75, 0, 3, y_off=0.48)
put(V, 'home_vessel', 2.9, 4.8, 0, 6, y_off=0.48)
put(V, 'picture', 1.8, 4.97, 180, 2, hang_y=1.55, dust=0.0, pane=True, subject=0, width_m=0.62, height_m=0.46)
put(V, 'picture', 2.65, 4.97, 180, 2, hang_y=1.55, dust=0.0, pane=True, subject=3, width_m=0.62, height_m=0.46)
put(V, 'home_clock', 3.7, 4.97, 180, None, hang_y=1.8, rim='black', time='17:58')
put(V, 'potted_plant', 0, 0, 0, 0, place='window_sill', sill_offset_m=0.3)
put(V, 'home_vessel', 0.4, 0.33, 0, 10, size=1.9)
put(V, 'potted_plant', 0.35, 4.75, 0, 2)
put(V, 'radiator', 0, 0, 0, 0, place='each_window', condition=0.0)
put(V, 'curtains', 0, 0, 0, 0, place='each_window', fabric=True, valance=False, color=[0.9, 0.87, 0.8])

# ---- arbetsrummet: skrivbord under fönstret i öster, bokhyllor i norr, liten soffa i söder
A = 'arbete'
put(A, 'home_table', 9.02, 3.9, -90, 2)
put(A, 'home_electronics', 8.85, 3.85, -90, 3, y_off=0.75)
put(A, 'home_lamp', 7.98, 4.78, 0, 1, y_off=0.48, color=[0.9, 0.9, 0.88])
put(A, 'home_vessel', 9.1, 3.35, 0, 6, y_off=0.75)
put(A, 'home_electronics', 9.05, 4.15, 70, 6, y_off=0.75)
put(A, 'home_chair', 8.35, 3.9, 90, 2)
put(A, 'home_decor', 8.88, 3.5, -80, 1, lift_m=0.75)
put(A, 'home_decor', 9.15, 3.72, -90, 5, lift_m=0.75)
put(A, 'home_vessel', 8.7, 4.2, 0, 3, y_off=0.75)
put(A, 'home_shelf', 6.1, 2.97, 0, 1, fill=0.9)
put(A, 'home_shelf', 6.92, 2.97, 0, 1, fill=0.75)
put(A, 'home_electronics', 7.0, 2.95, 0, 4, y_off=2.02)
put(A, 'home_vessel', 6.0, 2.95, 0, 1, y_off=2.02, color=[0.95, 0.75, 0.5], size=0.8)
put(A, 'home_electronics', 7.75, 4.76, 180, 5, y_off=0.48)
put(A, 'home_media_bench', 7.3, 4.76, 180, 2)
put(A, 'home_electronics', 7.0, 4.76, 180, 0, y_off=0.48)
put(A, 'home_vessel', 7.95, 2.98, 0, 10)
put(A, 'home_vessel', 6.62, 4.76, 0, 3, y_off=0.48)
put(A, 'picture', 6.5, 4.97, 180, 2, hang_y=1.55, dust=0.0, pane=True, subject=0, width_m=0.5, height_m=0.4)
put(A, 'picture', 7.4, 4.97, 180, 2, hang_y=1.6, dust=0.0, pane=True, subject=3, width_m=0.4, height_m=0.5)
put(A, 'home_electronics', 8.75, 4.78, 180, 1, finish='white')
put(A, 'home_clock', 9.37, 3.1, -90, None, hang_y=1.8, rim='white', time='16:10')
put(A, 'potted_plant', 8.95, 4.75, 0, 2)
put(A, 'home_lamp', 7.4, 3.9, 0, 3, place='ceiling')
put(A, 'radiator', 0, 0, 0, 0, place='each_window', condition=0.0)

# ---- köket: hörnkök längs östra och södra väggen (byggt av en hjälpagent i prylar_c.json)
_c = json.load(open(ROOT + '/demos/pang/worlds/prylar_c.json'))
for _l in _c['layers']:
    if _l['use'] == 'interior.furnish':
        items['kok'] = _l['params']['by_room']['kok']
for _e in items['kok']:
    if _e['kind'] == 'kitchen_unit':
        _e['data']['color'] = 'sage'   # grågrön är för mörk för kameran; salvia som ljusa svenska kök 2026
items['kok'].append({"kind": "home_clock", "at": [0.004, 0.2], "rot_deg": 90, "data": {"hang_y": 1.9, "rim": "white", "time": "08:15"}})
# köksbord vid fönstret med två stolar, frukost på bordet och en lampa över; trasmatta framför bänken
K = 'kok'
put(K, 'home_table', 7.0, 0.62, 0, 1)
put(K, 'home_chair', 7.0, 1.3, 180, 0)
put(K, 'home_chair', 7.75, 0.62, -90, 0)
put(K, 'home_vessel', 6.88, 0.62, 0, 8, y_off=0.75)
put(K, 'home_vessel', 7.18, 0.78, 0, 6, y_off=0.75, color=[0.85, 0.82, 0.7])
put(K, 'home_vessel', 7.1, 0.50, 0, 0, y_off=0.75)
put(K, 'home_vessel', 6.72, 0.80, 0, 3, y_off=0.75)
put(K, 'home_vessel', 7.3, 0.57, 0, 9, y_off=0.75)
put(K, 'home_lamp', 7.0, 0.62, 0, 2, place='ceiling', hang_m=0.95, color=[0.8, 0.88, 0.8])
put(K, 'rug', 7.5, 2.05, 0, 1, w=2.2, d=0.7, color=[0.82, 0.88, 0.8])

# ---- sovrummet (byggt av en hjälpagent i prylar_d.json, 4,2 x 3,6 m med fönstret i norr): vänt ett halvt
# varv så att fönstret hamnar i söder och sänggaveln mot den hela väggen i norr; det som står mot öster- och
# västerväggen följer väggen, resten flyttas in mot mitten
_d = json.load(open(ROOT + '/demos/pang/worlds/prylar_d.json'))
_rw, _rh = 4.2, 3.6
for _l in _d['layers']:
    if _l['use'] == 'building.plan':
        _r0 = _l['params']['rooms'][0]['rect']
        _rw, _rh = _r0[2] - _r0[0], _r0[3] - _r0[1]
for _l in _d['layers']:
    if _l['use'] == 'interior.furnish':
        for _rule in list(_l['params']['by_room'].values())[0]:
            _e = copy.deepcopy(_rule)
            if 'at' in _e and _e.get('place') not in ('ceiling', 'each_window', 'window_sill'):
                _x = _rw - _e['at'][0] * _rw
                _z = _rh - _e['at'][1] * _rh
                _W = rooms['sovrum'][2] - rooms['sovrum'][0]
                if _x < 0.5:
                    _X = _x
                elif _x > _rw - 0.5:
                    _X = _W - (_rw - _x)
                else:
                    _X = _x + (_W - _rw) * 0.5
                _e['at'] = [round(_X / _W, 4), round(_z / _rh, 4)]
                _e['rot_deg'] = float(_e.get('rot_deg', 0)) + 180.0
            elif 'at' in _e and _e.get('place') == 'ceiling':
                _e['at'] = [0.5, 0.5]
            items['sovrum'].append(_e)

# ljusa textilier i sovrummet (skjutbanans kamera ser inte mörkgrått)
for _e in items['sovrum']:
    _d = _e.get('data', {})
    if _e['kind'] == 'home_bed' and 'color' in _d:
        _d['color'] = [0.86, 0.86, 0.84]
    if _e['kind'] == 'rug':
        _e['variant'] = 1
        _d['color'] = [0.86, 0.86, 0.8]
    if _e['kind'] in ('table', 'chair'):
        raise SystemExit('sovrummet har gamla lådmöbler')

# ett välskött hem: tavlorna hänger nästan rakt (kindens slumpade lutning upp till 24° hör till spökhus)
_n = 0
for room, lst in items.items():
    for _e in lst:
        if _e.get('kind') == 'picture' and int(_e.setdefault('data', {}).get('subject', -1)) not in (0, 3, 10, 11):
            _e['data']['subject'] = [10, 11, 0][_n % 3]   # PANG2!: inga människor, inte ens i tavlor
        if _e.get('kind') == 'picture':
            _e['variant'] = 8 if _e.get('variant', 0) != 2 else 2   # nya smala ramar (svart, vit), inga förgyllda
        if _e.get('kind') == 'picture' and 'tilt_deg' not in _e.setdefault('data', {}):
            _n += 1
            _e['data']['tilt_deg'] = [0.6, -0.8, 0.4, -0.5, 0.9, -0.3][_n % 6]
for l in W['layers']:
    if l['use'] == 'interior.furnish':
        l['params']['by_room'] = items
json.dump(W, open(ROOT + '/demos/pang/worlds/lagenhet.json', 'w'), indent=1, ensure_ascii=False)
print('ok', sum(len(v) for v in items.values()))
