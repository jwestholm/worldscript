extends Node3D
## Rörelsen i stadens liv (kinden city_traffic). Vägnätet byggs ur vägarnas punkter: samma koordinat = samma nod
## (OSM-vägar delar noder i korsningarna). Bilar kör längs kanterna i sitt körfält (höger sida), väljer en ny väg i
## varje korsning (inte tillbaka om det går), enkelriktat följs. Broarnas höjd som osm_roads (ramper i ändarna).
## Gående går på gångnätet åt båda hållen; en del har hund i koppel bredvid sig. Bara presentation.

const SPEED := {"motorway": 29.0, "motorway_link": 17.0, "trunk": 24.0, "trunk_link": 15.0, "primary": 15.0, "primary_link": 12.0,
	"secondary": 13.5, "secondary_link": 11.0, "tertiary": 12.0, "tertiary_link": 10.0, "residential": 8.0,
	"unclassified": 9.0, "living_street": 4.5, "cycle": 5.2}
const WEIGHT := {"motorway": 5.0, "motorway_link": 1.5, "trunk": 4.0, "trunk_link": 1.5, "primary": 3.5, "primary_link": 1.2,
	"secondary": 3.0, "secondary_link": 1.0, "tertiary": 2.2, "tertiary_link": 1.0, "residential": 0.6,
	"unclassified": 0.8, "living_street": 0.2}

var _rng := RandomNumberGenerator.new()
# nät: noder och riktade kanter (bilar och gående var för sig)
var _cn := {"pos": PackedVector3Array(), "out": [], "ef": PackedInt32Array(), "et": PackedInt32Array(), "el": PackedFloat32Array(),
	"ev": PackedFloat32Array(), "eo": PackedFloat32Array(), "ew": PackedFloat32Array(), "en": PackedFloat32Array()}
var _wn := {"pos": PackedVector3Array(), "out": [], "ef": PackedInt32Array(), "et": PackedInt32Array(), "el": PackedFloat32Array(),
	"ev": PackedFloat32Array(), "eo": PackedFloat32Array(), "ew": PackedFloat32Array(), "en": PackedFloat32Array()}
# agenter: kant, sträcka, fartfaktor, sidled, visad position och vridning
var _cars := {"e": PackedInt32Array(), "s": PackedFloat32Array(), "k": PackedFloat32Array(), "lane": PackedFloat32Array(), "p": PackedVector3Array(), "yaw": PackedFloat32Array(), "v": PackedFloat32Array()}
var _walk := {"e": PackedInt32Array(), "s": PackedFloat32Array(), "k": PackedFloat32Array(), "lane": PackedFloat32Array(), "p": PackedVector3Array(), "yaw": PackedFloat32Array()}
var _dog_of := PackedInt32Array() # gående som har hund
var _mm_cars: MultiMesh
var _mm_walk: MultiMesh
var _hot: Array = []
var _mm_bus: MultiMesh
var _nb := 0
var _mm_dogs: MultiMesh
# cyklister: eget nät av cykelvägar
var _bn := {"pos": PackedVector3Array(), "out": [], "ef": PackedInt32Array(), "et": PackedInt32Array(), "el": PackedFloat32Array(),
	"ev": PackedFloat32Array(), "eo": PackedFloat32Array(), "ew": PackedFloat32Array(), "en": PackedFloat32Array()}
var _bike := {"e": PackedInt32Array(), "s": PackedFloat32Array(), "k": PackedFloat32Array(), "lane": PackedFloat32Array(), "p": PackedVector3Array(), "yaw": PackedFloat32Array()}
var _mm_bike: MultiMesh
var _idx_b := {}


func setup(p: Dictionary, car_mesh: Mesh, person: Mesh, dog: Mesh, walker_shader: Shader, seed_v: int, bus_mesh: Mesh = null, bike_mesh: Mesh = null) -> void:
	_rng.seed = seed_v
	for r in p.get("roads", []):
		_add_way(_cn, r[0], float(r[1]), int(r[2]) == 1, String(r[3]), int(r[4]), true, null, r[5] if (r as Array).size() > 5 else [])
	_hot = p.get("hot", [])
	for wv in p.get("walks", []):
		_add_way(_wn, wv[0], float(wv[1]), false, "walk", 0, false)
	_nb = int(p.get("buses", 0)) if bus_mesh != null else 0
	_spawn(_cn, _cars, int(p["cars"]) + _nb, true)
	for i in _nb:
		_cars["k"][i] = _rng.randf_range(0.65, 0.8) # bussar kör lugnare
	_spawn(_wn, _walk, int(p["walkers"]), false)
	if bike_mesh != null and int(p.get("cyclists", 0)) > 0:
		for cv in p.get("cycles", []):
			_add_way(_bn, cv[0], float(cv[1]), false, "cycle", 0, false, _idx_b)
		_spawn(_bn, _bike, int(p["cyclists"]), false)
		for i in _bike["lane"].size():
			_bike["lane"][i] = _rng.randf_range(0.35, 0.6) # höger sida av cykelbanan
		_mm_bike = _make_mm(bike_mesh, _bike["e"].size(), false, true)
		for i in _bike["e"].size():
			# jackans färg i custom data (bike.gdshader)
			var jc := Color.from_hsv(_rng.randf(), _rng.randf_range(0.2, 0.85), _rng.randf_range(0.25, 0.9))
			_mm_bike.set_instance_custom_data(i, Color(jc.r, jc.g, jc.b, _rng.randf()))
		var bmi := MultiMeshInstance3D.new()
		bmi.multimesh = _mm_bike
		bmi.name = "Cyclists"
		add_child(bmi)
		_step(_bike, _bn, 0.0, false)
	var share := float(p.get("dog_share", 0.3))
	for i in _walk["e"].size():
		if _rng.randf() < share:
			_dog_of.append(i)
	_mm_cars = _make_mm(car_mesh, _cars["e"].size() - _nb, true, false)
	_mm_bus = _make_mm(bus_mesh if bus_mesh != null else car_mesh, _nb, false, true)
	for i in _nb:
		# VL: vita, nyare blå och vita (färgen i instansen färgar bandet, se bussmeshen)
		_mm_bus.set_instance_custom_data(i, Color(0.05, 0.3, 0.7) if _rng.randf() < 0.6 else Color(0.85, 0.85, 0.85))
	_mm_walk = _make_mm(person, _walk["e"].size(), false, true)
	_mm_dogs = _make_mm(dog, _dog_of.size(), false, true)
	var wm := ShaderMaterial.new()
	wm.shader = walker_shader
	for i in _walk["e"].size():
		_mm_walk.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	for i in _dog_of.size():
		_mm_dogs.set_instance_custom_data(i, Color(0, 0, 0, _rng.randf()))
	for i in _cars["e"].size() - _nb:
		_mm_cars.set_instance_color(i, _car_color())
	for pair in [[_mm_cars, null, "Cars"], [_mm_bus, null, "Buses"], [_mm_walk, wm, "Walkers"], [_mm_dogs, wm, "Dogs"]]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = pair[0]
		mi.name = pair[2]
		if pair[1] != null:
			mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
	_cars["v"].resize(_cars["e"].size())
	_step(_cars, _cn, 0.0, true)
	_step(_walk, _wn, 0.0, false)


## Bilarnas fart: var och en följer bilen framför i samma körfält (även en bit in på nästa sträcka) med ett
## tidsavstånd, bromsar hårt och accelererar mjukt. Ingen kör igenom en annan bakifrån. V = fart (m/s).
func _car_speeds(dt: float) -> PackedFloat32Array:
	var E: PackedInt32Array = _cars["e"]
	var S: PackedFloat32Array = _cars["s"]
	var K: PackedFloat32Array = _cars["k"]
	var LN: PackedFloat32Array = _cars["lane"]
	var V: PackedFloat32Array = _cars["v"]
	var ev: PackedFloat32Array = _cn["ev"]
	var el: PackedFloat32Array = _cn["el"]
	var en: PackedFloat32Array = _cn["en"]
	var et: PackedInt32Array = _cn["et"]
	var ef: PackedInt32Array = _cn["ef"]
	var outs: Array = _cn["out"]
	var n := E.size()
	# bilar per (sträcka, körfält), sorterade längs sträckan; och den bakersta per sträcka (för den som kommer in)
	var lanes := {}
	var first := {}
	for i in n:
		var e := E[i]
		var key := e * 16 + mini(int(LN[i] * en[e]), 15)
		if not lanes.has(key):
			lanes[key] = []
		lanes[key].append(i)
		if not first.has(e) or S[i] < S[first[e]]:
			first[e] = i
	var gap := PackedFloat32Array()
	gap.resize(n)
	gap.fill(1e6)
	var lead_v := PackedFloat32Array()
	lead_v.resize(n)
	for key in lanes:
		var l: Array = lanes[key]
		l.sort_custom(func(a: int, b: int) -> bool: return S[a] < S[b])
		for j in l.size():
			var i: int = l[j]
			if j + 1 < l.size():
				var f: int = l[j + 1]
				gap[i] = S[f] - S[i]
				lead_v[i] = V[f]
			else:
				# sist på sträckan: närmaste bil i början av sträckorna efter (inte tillbaka)
				var e := E[i]
				var rest := el[e] - S[i]
				if rest < 40.0:
					for c: int in outs[et[e]]:
						if et[c] == ef[e] or not first.has(c):
							continue
						var f: int = first[c]
						var g := rest + S[f]
						if g < gap[i]:
							gap[i] = g
							lead_v[i] = V[f]
	for i in n:
		var want := ev[E[i]] * K[i]
		# säkert: 6 m mellan mittpunkterna plus 1,3 s, och inte fortare än man hinner stanna bakom
		var free_gap := gap[i] - 6.0
		var safe := maxf(0.0, free_gap / 1.3 + lead_v[i] * 0.3)
		var target := minf(want, safe)
		if dt == 0.0:
			V[i] = target
		elif target < V[i]:
			V[i] = maxf(target, V[i] - 9.0 * dt) if free_gap > 1.0 else target
		else:
			V[i] = minf(target, V[i] + 2.5 * dt)
	return V


func _car_color() -> Color:
	var cols := [Color(0.92, 0.92, 0.9), Color(0.06, 0.06, 0.07), Color(0.62, 0.64, 0.66), Color(0.36, 0.37, 0.39), Color(0.12, 0.2, 0.4), Color(0.55, 0.06, 0.05), Color(0.1, 0.25, 0.2), Color(0.5, 0.42, 0.3)]
	var wts := [25, 20, 18, 14, 8, 7, 3, 3]
	var r := _rng.randi_range(0, 97)
	for i in cols.size():
		r -= int(wts[i])
		if r < 0:
			return (cols[i] as Color).srgb_to_linear()
	return Color.WHITE


func _make_mm(mesh: Mesh, n: int, colors: bool, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _node(net: Dictionary, idx: Dictionary, q: Vector2, y: float) -> int:
	var key := Vector2i(roundi(q.x * 20.0), roundi(q.y * 20.0))
	if idx.has(key):
		return idx[key]
	var i: int = (net["pos"] as PackedVector3Array).size()
	net["pos"].append(Vector3(q.x, y, q.y))
	net["out"].append(PackedInt32Array())
	idx[key] = i
	return i


var _idx_c := {}
var _idx_w := {}


func _add_way(net: Dictionary, flat: Array, w: float, oneway: bool, cls: String, bridge_layer: int, car: bool, idx_o: Variant = null, be: Array = []) -> void:
	var pts := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
	if pts.size() < 2:
		return
	var idx: Dictionary = (_idx_c if car else _idx_w) if idx_o == null else idx_o
	# broar: samma höjd som osm_roads (ramper i ändarna)
	var cum := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	var L := cum[cum.size() - 1]
	var bh := 0.0
	var bl := float(be[2]) if be.size() == 3 else L
	if bridge_layer != 0:
		bh = 5.6 * maxf(1.0, float(bridge_layer)) if bl >= 45.0 else 1.4
	var ramp := minf(30.0, bl * 0.35)
	if bh > 0.0 and pts.size() < 12:
		var np := PackedVector2Array()
		var nc := PackedFloat32Array()
		for k in 17:
			var s := L * float(k) / 16.0
			var j := 0
			while j < cum.size() - 2 and cum[j + 1] < s:
				j += 1
			np.append(pts[j].lerp(pts[j + 1], clampf((s - cum[j]) / maxf(cum[j + 1] - cum[j], 0.001), 0.0, 1.0)))
			nc.append(s)
		pts = np
		cum = nc
	var base := 0.12 if car else 0.08
	var spd: float = SPEED.get(cls, 1.3)
	var wt: float = WEIGHT.get(cls, 1.0)
	var lanes := maxf(1.0, roundf(w / 3.4)) if oneway else 2.0
	var prev := -1
	for i in pts.size():
		var y := base
		if bh > 0.0:
			# en brosträcka med få punkter fick fler ovan; mitt på bron är man högt upp
			var dd := minf(float(be[0]) + cum[i], float(be[1]) + L - cum[i]) if be.size() == 3 else minf(cum[i], L - cum[i])
			y += bh * smoothstep(0.0, ramp, dd)
		# mellanpunkter på en bro ska inte kopplas ihop med annat (bara ändarna)
		var nid := _node(net, idx, pts[i], y) if (bh == 0.0 or i == 0 or i == pts.size() - 1) else _new_node(net, pts[i], y)
		if prev >= 0 and nid != prev:
			var off := 0.0 if not car else (w * 0.25 if not oneway else 0.0)
			_edge(net, prev, nid, spd, off, wt, lanes if oneway else 1.0, w)
			if not oneway:
				_edge(net, nid, prev, spd, off, wt, 1.0, w)
		prev = nid


func _new_node(net: Dictionary, q: Vector2, y: float) -> int:
	var i: int = (net["pos"] as PackedVector3Array).size()
	net["pos"].append(Vector3(q.x, y, q.y))
	net["out"].append(PackedInt32Array())
	return i


func _edge(net: Dictionary, a: int, b: int, spd: float, off: float, wt: float, lanes: float, w: float) -> void:
	var pa: Vector3 = net["pos"][a]
	var pb: Vector3 = net["pos"][b]
	var e: int = (net["ef"] as PackedInt32Array).size()
	net["ef"].append(a)
	net["et"].append(b)
	net["el"].append(maxf(0.01, pa.distance_to(pb)))
	net["ev"].append(spd)
	# sidled: tvåvägs = höger halva; enkelriktat med flera körfält: off kodar körfältens bredd (negativt)
	net["eo"].append(off if lanes <= 1.0 else -w / lanes)
	net["ew"].append(wt)
	net["en"].append(lanes)
	var o: PackedInt32Array = net["out"][a]
	o.append(e)
	net["out"][a] = o


func _spawn(net: Dictionary, ag: Dictionary, n: int, car: bool) -> void:
	var ne: int = (net["ef"] as PackedInt32Array).size()
	if ne == 0 or n <= 0:
		return
	var cumw := PackedFloat32Array()
	var acc := 0.0
	for e in ne:
		var wgt := float(net["el"][e]) * float(net["ew"][e])
		if not car:
			var mid: Vector3 = (net["pos"][net["ef"][e]] + net["pos"][net["et"][e]]) * 0.5
			for h in _hot:
				if Vector2(mid.x - float(h[0]), mid.z - float(h[1])).length() < float(h[2]):
					wgt *= float(h[3])
		acc += wgt
		cumw.append(acc)
	for i in n:
		var r := _rng.randf() * acc
		var e := cumw.bsearch(r)
		e = clampi(e, 0, ne - 1)
		ag["e"].append(e)
		ag["s"].append(_rng.randf() * float(net["el"][e]))
		ag["k"].append(_rng.randf_range(0.82, 1.15) if car else _rng.randf_range(0.85, 1.2))
		# körfält som andel 0..1 (räknas om per väg), gående: lite åt sidan
		ag["lane"].append(_rng.randf() if car else _rng.randf_range(-0.5, 0.5))
		ag["p"].append(Vector3.ZERO)
		ag["yaw"].append(0.0)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	_step(_cars, _cn, dt, true)
	_step(_walk, _wn, dt, false)
	if _mm_bike != null:
		_step(_bike, _bn, dt, false)


func _step(ag: Dictionary, net: Dictionary, dt: float, car: bool) -> void:
	var n: int = (ag["e"] as PackedInt32Array).size()
	if n == 0:
		return
	var E: PackedInt32Array = ag["e"]
	var S: PackedFloat32Array = ag["s"]
	var K: PackedFloat32Array = ag["k"]
	var LN: PackedFloat32Array = ag["lane"]
	var P: PackedVector3Array = ag["p"]
	var Y: PackedFloat32Array = ag["yaw"]
	var ef: PackedInt32Array = net["ef"]
	var et: PackedInt32Array = net["et"]
	var el: PackedFloat32Array = net["el"]
	var ev: PackedFloat32Array = net["ev"]
	var eo: PackedFloat32Array = net["eo"]
	var en: PackedFloat32Array = net["en"]
	var pos: PackedVector3Array = net["pos"]
	var outs: Array = net["out"]
	var mm: MultiMesh = _mm_cars if car else (_mm_bike if is_same(ag, _bike) else _mm_walk)
	var snap := dt == 0.0
	var follow := 1.0 - exp(-10.0 * dt)
	var V := _car_speeds(dt) if car else PackedFloat32Array()
	for i in n:
		var e := E[i]
		var s := S[i] + (V[i] if car else ev[e] * K[i]) * dt
		var guard := 0
		while s > el[e] and guard < 8:
			guard += 1
			s -= el[e]
			var o: PackedInt32Array = outs[et[e]]
			var nxt := -1
			if o.size() == 1:
				nxt = o[0]
			elif o.size() > 1:
				# inte tillbaka samma väg om det finns annat; rakt fram oftare än sväng
				var best := -1.0
				var d0 := (pos[et[e]] - pos[ef[e]]).normalized()
				for c in o:
					if et[c] == ef[e]:
						continue
					var d1 := (pos[et[c]] - pos[ef[c]]).normalized()
					var sc := _rng.randf() + 0.6 * d0.dot(d1)
					if sc > best:
						best = sc
						nxt = c
				if nxt < 0:
					nxt = o[0]
			if nxt < 0:
				# återvändsgränd åt det här hållet: börja om någon annanstans
				nxt = _rng.randi_range(0, ef.size() - 1)
				s = _rng.randf() * el[nxt]
				P[i] = Vector3.ZERO
			e = nxt
		E[i] = e
		S[i] = s
		var a := pos[ef[e]]
		var b := pos[et[e]]
		var d := (b - a) / el[e]
		var right := Vector3(-d.z, 0, d.x)
		var side := eo[e] if eo[e] >= 0.0 else 0.0
		if car and eo[e] < 0.0:
			var lw := -eo[e]
			var nl: float = en[e]
			side = (floorf(LN[i] * nl) + 0.5) * lw - lw * nl * 0.5
		elif not car:
			side = LN[i]
		var tp := a + d * s + right * side
		var tyaw := atan2(d.x, d.z)
		if snap or P[i] == Vector3.ZERO or P[i].distance_to(tp) > 12.0:
			P[i] = tp
			Y[i] = tyaw
		else:
			P[i] = P[i].lerp(tp, follow)
			Y[i] = lerp_angle(Y[i], tyaw, 1.0 - exp(-(6.0 if car else 4.0) * dt))
		if not car:
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, Y[i]), P[i]))
		elif i < _nb:
			_mm_bus.set_instance_transform(i, Transform3D(Basis(Vector3.UP, Y[i]), P[i]))
		else:
			mm.set_instance_transform(i - _nb, Transform3D(Basis(Vector3.UP, Y[i]), P[i]))
	if not car and is_same(ag, _walk):
		for j in _dog_of.size():
			var wi := _dog_of[j]
			var bs := Basis(Vector3.UP, Y[wi])
			_mm_dogs.set_instance_transform(j, Transform3D(bs, P[wi] + bs.x * 0.75 + bs.z * 0.35))
