extends RefCounted
## Stadens gator i en ruta (generatorn city.osm): varje väg blir ett band med sin bredd längs linjen (hörnen
## sammanfogade), lite ovanför marken efter klass så att korsningar inte flimrar. road.gdshader ritar asfalt med
## körfältslinjer, gatsten, järnväg och grus. Broar lyfts med ramper i ändarna och får kant, räcke och pelare.
## Häckar, staket och murar (b_*) blir låga kroppar längs linjen.

const ROAD = preload("res://content/kinds/osm_roads/road.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")

# klass -> [färg, slag (shaderns COLOR.a), höjd över marken]
const CLS := {
	"motorway": [Color(0.24, 0.24, 0.25), 0.4, 0.12], "motorway_link": [Color(0.25, 0.25, 0.26), 0.4, 0.115],
	"trunk": [Color(0.24, 0.24, 0.25), 0.4, 0.11], "trunk_link": [Color(0.25, 0.25, 0.26), 0.4, 0.105],
	"primary": [Color(0.26, 0.26, 0.27), 0.4, 0.1], "primary_link": [Color(0.26, 0.26, 0.27), 0.0, 0.098],
	"secondary": [Color(0.27, 0.27, 0.28), 0.4, 0.095], "secondary_link": [Color(0.27, 0.27, 0.28), 0.0, 0.093],
	"tertiary": [Color(0.28, 0.28, 0.29), 0.2, 0.09], "tertiary_link": [Color(0.28, 0.28, 0.29), 0.0, 0.088],
	"residential": [Color(0.3, 0.3, 0.31), 0.0, 0.085], "unclassified": [Color(0.3, 0.3, 0.31), 0.0, 0.085],
	"living_street": [Color(0.42, 0.41, 0.39), 0.6, 0.083], "service": [Color(0.32, 0.32, 0.32), 0.0, 0.08],
	"pedestrian": [Color(0.53, 0.52, 0.5), 0.6, 0.078], "cycleway": [Color(0.36, 0.34, 0.34), 0.0, 0.075],
	"footway": [Color(0.5, 0.5, 0.48), 0.0, 0.072], "path": [Color(0.52, 0.46, 0.38), 1.0, 0.07],
	"steps": [Color(0.55, 0.53, 0.5), 0.6, 0.072], "track": [Color(0.5, 0.44, 0.36), 1.0, 0.068],
	"bridleway": [Color(0.5, 0.44, 0.36), 1.0, 0.068], "rail": [Color(0.4, 0.38, 0.35), 0.8, 0.13],
}


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := Geo.begin()
	var n := 0
	for r in p.get("r", []):
		var flat: Array = r["p"]
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 2:
			continue
		var c := String(r["c"])
		if c.begins_with("b_"):
			_barrier(solid, pts, c)
			continue
		if c == "pier":
			continue
		n += _road(st, solid, pts, r, c)
	var mesh := ArrayMesh.new()
	if n > 0:
		var m := ShaderMaterial.new()
		m.shader = ROAD
		Geo.commit(st, mesh, m, "roads")
	Geo.commit(solid, mesh, style.vc_mat("osm_solid", 0.9), "solid")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _road(st: SurfaceTool, solid: SurfaceTool, pts: PackedVector2Array, r: Dictionary, c: String) -> int:
	var w := float(r["w"]) * 0.5
	var spec: Array = CLS.get(c, [Color(0.3, 0.3, 0.31), 0.0, 0.08])
	var col: Color = spec[0]
	var kind := float(spec[1])
	if String(r.get("sf", "")) == "stone":
		kind = 0.6
		col = Color(0.49, 0.48, 0.46)
	elif String(r.get("sf", "")) == "gravel":
		kind = 1.0
		col = Color(0.52, 0.47, 0.4)
	if r.has("rb") and kind > 0.1 and kind < 0.5:
		kind = 0.0 # rondellen: inga mittlinjer runt varvet
	col = col.srgb_to_linear()
	col.a = kind
	var lanes := float(r.get("ln", 1 if r.has("ow") else 2))
	if not r.has("ow") and not r.has("ln"):
		lanes = 2.0
	if r.has("ow") and r.has("ln"):
		lanes = float(r["ln"])
	var base := float(spec[2])
	# bro: lyft med ramper i ändarna (korta broar över ån är låga)
	var cum := PackedFloat32Array()
	var L := 0.0
	cum.append(0.0)
	for i in range(1, pts.size()):
		L += pts[i].distance_to(pts[i - 1])
		cum.append(L)
	var bh := 0.0
	# be = [avstånd från början till brons fria ände, från slutet, brons hela längd] (en bro i flera bitar)
	var be: Array = r.get("be", [0.0, 0.0, L])
	var bl := float(be[2]) if be.size() == 3 else L
	if r.has("br"):
		bh = 5.6 * maxf(1.0, float(r.get("ly", 1))) if bl >= 45.0 else 1.4
	var ramp := minf(30.0, bl * 0.35)
	var ys := PackedFloat32Array()
	# hy = markens höjd i varje punkt (city.osm drape: vägen följer terrängen)
	var hy: Array = r.get("hy", [])
	for i in pts.size():
		var y := base + (float(hy[i]) if i < hy.size() else 0.0)
		if bh > 0.0:
			y += bh * _bridge_k(cum[i], L, be, ramp)
		ys.append(y)
	# en bro med ramper behöver fler punkter för att ramperna ska bli mjuka
	if bh > 0.0 and pts.size() < 12:
		var np := PackedVector2Array()
		var ny := PackedFloat32Array()
		var segs := 16
		for k in segs + 1:
			var s := L * float(k) / float(segs)
			var j := 0
			while j < cum.size() - 2 and cum[j + 1] < s:
				j += 1
			var t := (s - cum[j]) / maxf(cum[j + 1] - cum[j], 0.001)
			np.append(pts[j].lerp(pts[j + 1], clampf(t, 0.0, 1.0)))
			var gy := lerpf(float(hy[j]), float(hy[j + 1]), clampf(t, 0.0, 1.0)) if j + 1 < hy.size() else 0.0
			ny.append(base + gy + bh * _bridge_k(s, L, be, ramp))
		pts = np
		ys = ny
	# korsningar: brytpunkter i början och slutet av varje korsningssträcka (rutorna där målas utan linjer)
	var jx: Array = r.get("jx", [])
	if not jx.is_empty() and bh == 0.0:
		var cuts: Array = []
		for iv in jx:
			cuts.append(float(iv[0]))
			cuts.append(float(iv[1]))
		var np2 := PackedVector2Array()
		var ny2 := PackedFloat32Array()
		var acc := 0.0
		for i in pts.size():
			if i > 0:
				var seg := pts[i].distance_to(pts[i - 1])
				for cs: float in cuts:
					if cs > acc + 0.05 and cs < acc + seg - 0.05:
						np2.append(pts[i - 1].lerp(pts[i], (cs - acc) / seg))
						ny2.append(lerpf(ys[i - 1], ys[i], (cs - acc) / seg))
				acc += seg
			np2.append(pts[i])
			ny2.append(ys[i])
		# brytpunkterna måste ligga i ordning inom varje sträcka
		pts = np2
		ys = ny2
	var along := 0.0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var n := 0
	var lefts: Array = []
	var rights: Array = []
	for i in pts.size():
		var t := Vector2.ZERO
		if i == 0:
			t = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			t = (pts[i] - pts[i - 1]).normalized()
		else:
			t = ((pts[i] - pts[i - 1]).normalized() + (pts[i + 1] - pts[i]).normalized()).normalized()
			if t.length() < 0.01:
				t = (pts[i + 1] - pts[i]).normalized()
		var nrm := Vector2(-t.y, t.x)
		var k := 1.0
		if i > 0 and i < pts.size() - 1:
			var sd := (pts[i + 1] - pts[i]).normalized()
			k = clampf(1.0 / maxf(0.5, nrm.dot(Vector2(-sd.y, sd.x))), 1.0, 2.0)
		var y := ys[i]
		var l := Vector3(pts[i].x + nrm.x * w * k, y, pts[i].y + nrm.y * w * k)
		var rr := Vector3(pts[i].x - nrm.x * w * k, y, pts[i].y - nrm.y * w * k)
		lefts.append(l)
		rights.append(rr)
		if i > 0:
			var seg := pts[i].distance_to(pts[i - 1])
			var a0 := along
			along += seg
			var q := [prev_l, prev_r, rr, l]
			var uv := [Vector2(-1, a0), Vector2(1, a0), Vector2(1, along), Vector2(-1, along)]
			var in_j := false
			for iv in jx:
				if (a0 + along) * 0.5 > float(iv[0]) and (a0 + along) * 0.5 < float(iv[1]):
					in_j = true
			for kk in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal(Vector3.UP)
				st.set_uv(uv[kk])
				st.set_uv2(Vector2(-lanes if in_j else lanes, w * 2.0))
				st.add_vertex(q[kk])
			n += 1
		prev_l = l
		prev_r = rr
	if bh == 0.0 and not jx.is_empty() and kind > 0.1 and kind < 0.5:
		_stop_lines(solid, lefts, rights, jx, along, r.has("ow"))
	if bh > 0.0:
		_bridge(solid, lefts, rights, base, c == "rail", r.get("np", []), r.get("gr", [[], []]))
	elif not r.has("tu"):
		if c in ["motorway", "motorway_link", "trunk", "trunk_link"]:
			var gr: Array = r.get("gr", [[], []])
			_guardrail(solid, lefts, rights, 0.9, gr[0])
			_guardrail(solid, rights, lefts, 0.9, gr[1])
		elif c in ["primary", "secondary", "tertiary", "residential", "unclassified", "primary_link", "secondary_link", "tertiary_link"]:
			_curb(solid, lefts, rights, jx)
			_curb(solid, rights, lefts, jx)
	return n


## Vägräcke (W-profil på stolpar var 4:e meter) längs kanten side, off m utåt (bort från other).
static func _guardrail(st: SurfaceTool, side: Array, other: Array, off: float, skip: Array = []) -> void:
	var steel := Color(0.55, 0.56, 0.57)
	var post := Color(0.38, 0.39, 0.4)
	var acc := 0.0
	var along := 0.0
	for i in range(1, side.size()):
		var a: Vector3 = side[i - 1]
		var b: Vector3 = side[i]
		var cm0 := (a + (other[i - 1] as Vector3)) * 0.5
		var cm1 := (b + (other[i] as Vector3)) * 0.5
		var s_mid := along + Vector2(cm1.x - cm0.x, cm1.z - cm0.z).length() * 0.5
		along += Vector2(cm1.x - cm0.x, cm1.z - cm0.z).length()
		if _in_runs(s_mid, skip, 0.0):
			continue
		var oa := a - (other[i - 1] as Vector3)
		var ob := b - (other[i] as Vector3)
		oa.y = 0.0
		ob.y = 0.0
		if oa.length() < 0.01 or ob.length() < 0.01:
			continue
		var pa := a + oa.normalized() * off
		var pb := b + ob.normalized() * off
		var half := (pb - pa) * 0.5
		if half.length() < 0.05:
			continue
		var mid := (pa + pb) * 0.5
		var outv := (oa.normalized() + ob.normalized()).normalized()
		# balken: två sidor (mot vägen ljus, baksidan mörkare) och en liten överkant
		Geo.quad(st, mid + Vector3(0, 0.62, 0), half, Vector3(0, 0.16, 0), steel)
		Geo.quad(st, mid + Vector3(0, 0.62, 0) + outv * 0.05, -half, Vector3(0, 0.16, 0), steel.darkened(0.25))
		Geo.quad(st, mid + Vector3(0, 0.78, 0) + outv * 0.025, half, outv * 0.025, steel.lightened(0.1))
		var L := pa.distance_to(pb)
		var s := 4.0 - acc
		while s < L:
			var q := pa.lerp(pb, s / L) + outv * 0.12
			var d := (pb - pa).normalized()
			Geo.box(st, q + Vector3(0, 0.35, 0), Vector3(0.05, 0.35, 0.05), post, Basis(d.cross(Vector3.UP), Vector3.UP, d))
			s += 4.0
		acc = fmod(acc + L, 4.0)


## Stopplinjer: en vit tvärlinje (0,4 m) där vägen går in i en korsning, över körfälten in mot korsningen
## (hela bredden på en enkelriktad väg, annars högra halvan i färdriktningen).
static func _stop_lines(st: SurfaceTool, lefts: Array, rights: Array, jx: Array, total: float, oneway: bool) -> void:
	var white := Color(0.88, 0.88, 0.86)
	for iv in jx:
		for end in [0, 1]:
			var sl := float(iv[0]) - 0.6 if end == 0 else float(iv[1]) + 0.6
			if sl < 2.0 or sl > total - 2.0:
				continue
			if oneway and end == 1:
				continue # enkelriktat: bara på väg in (vägen går framåt)
			# punkten längs vägen
			var acc := 0.0
			for i in range(1, lefts.size()):
				var c0 := ((lefts[i - 1] as Vector3) + (rights[i - 1] as Vector3)) * 0.5
				var c1 := ((lefts[i] as Vector3) + (rights[i] as Vector3)) * 0.5
				var seg := Vector2(c1.x - c0.x, c1.z - c0.z).length()
				if acc + seg >= sl:
					var t := (sl - acc) / maxf(seg, 0.001)
					var L := (lefts[i - 1] as Vector3).lerp(lefts[i], t)
					var R := (rights[i - 1] as Vector3).lerp(rights[i], t)
					var dir := (c1 - c0)
					dir.y = 0.0
					dir = dir.normalized() * 0.2
					var a := R
					var b := L
					if not oneway:
						# högra halvan i färdriktningen: på väg in (end 0) är det höger sida, på väg ut åt andra hållet vänster
						var m := (L + R) * 0.5
						a = R if end == 0 else L
						b = m
					var lift := Vector3(0, 0.012, 0)
					Geo.quad(st, (a + b) * 0.5 + lift, (b - a) * 0.5, dir, white)
					break
				acc += seg


## Kantsten: 12 cm hög och 15 cm bred längs kanten side (bort från other).
static func _curb(st: SurfaceTool, side: Array, other: Array, skip: Array = []) -> void:
	var stone := Color(0.6, 0.59, 0.57)
	var along := 0.0
	for i in range(1, side.size()):
		var a: Vector3 = side[i - 1]
		var b: Vector3 = side[i]
		var cm0 := (a + (other[i - 1] as Vector3)) * 0.5
		var cm1 := (b + (other[i] as Vector3)) * 0.5
		var seg := Vector2(cm1.x - cm0.x, cm1.z - cm0.z).length()
		var s_mid := along + seg * 0.5
		along += seg
		# inte tvärs över korsningar (där möts gatorna; kantstenen följer i stället hörnen)
		if _in_runs(s_mid, skip, 0.0):
			continue
		var oa := a - (other[i - 1] as Vector3)
		var ob := b - (other[i] as Vector3)
		oa.y = 0.0
		ob.y = 0.0
		if oa.length() < 0.01 or ob.length() < 0.01:
			continue
		var na := oa.normalized()
		var nb := ob.normalized()
		var top := Vector3(0, 0.12, 0)
		# framsidan mot gatan
		Geo.tri(st, a, b, b + top, -(na + nb).normalized(), stone.darkened(0.15))
		Geo.tri(st, a, b + top, a + top, -(na + nb).normalized(), stone.darkened(0.15))
		# ovansidan
		Geo.tri(st, a + top, b + top, b + top + nb * 0.15, Vector3.UP, stone)
		Geo.tri(st, a + top, b + top + nb * 0.15, a + top + na * 0.15, Vector3.UP, stone)


## Brons höjd (0..1) vid sträckan s längs biten: ramper bara mot brons fria ändar (be: avstånden från bitens
## början och slut till närmaste fria ände).
static func _bridge_k(s: float, L: float, be: Array, ramp: float) -> float:
	var d := minf(float(be[0]) + s, float(be[1]) + L - s) if be.size() == 3 else minf(s, L - s)
	return smoothstep(0.0, ramp, d)


## Brons kropp: kanter (räcke 0,9 m), undersida och pelare där den är högt upp.
static func _bridge(st: SurfaceTool, lefts: Array, rights: Array, base: float, rail: bool, no_pier: Array = [], no_rail: Array = [[], []]) -> void:
	var cc := Color(0.62, 0.61, 0.58)
	var acc := 0.0
	var along := 0.0
	# brostöd på båda sidor om varje väg under bron (lite utanför sträckan)
	var forced: Array = []
	for iv in no_pier:
		forced.append(float(iv[0]) - 1.2)
		forced.append(float(iv[1]) + 1.2)
	var rail_s := 0.0
	for i in range(1, lefts.size()):
		var rc0 := ((lefts[i - 1] as Vector3) + (rights[i - 1] as Vector3)) * 0.5
		var rc1 := ((lefts[i] as Vector3) + (rights[i] as Vector3)) * 0.5
		var rseg := Vector2(rc1.x - rc0.x, rc1.z - rc0.z).length()
		var rmid := rail_s + rseg * 0.5
		rail_s += rseg
		for si in 2:
			# inget räcke där sidan ligger an mot en annan brobit (körbanorna och gångbanan bredvid)
			if _in_runs(rmid, no_rail[si], 0.0):
				continue
			var side: Array = lefts if si == 0 else rights
			var a: Vector3 = side[i - 1]
			var b: Vector3 = side[i]
			var mid := (a + b) * 0.5
			var half := (b - a) * 0.5
			# räcke (dubbelsidigt) och kantbalk ner till 0,8 m under körbanan
			Geo.quad(st, mid + Vector3(0, 0.45, 0), half, Vector3(0, 0.45, 0), cc)
			Geo.quad(st, mid + Vector3(0, 0.45, 0), -half, Vector3(0, 0.45, 0), cc.darkened(0.1))
			Geo.quad(st, mid - Vector3(0, 0.4, 0), half, Vector3(0, 0.4, 0), cc.darkened(0.15))
			Geo.quad(st, mid - Vector3(0, 0.4, 0), -half, Vector3(0, 0.4, 0), cc.darkened(0.15))
		# undersida
		var l0: Vector3 = lefts[i - 1]
		var l1: Vector3 = lefts[i]
		var r0: Vector3 = rights[i - 1]
		var r1: Vector3 = rights[i]
		Geo.tri(st, l0 - Vector3(0, 0.8, 0), r0 - Vector3(0, 0.8, 0), r1 - Vector3(0, 0.8, 0), Vector3.DOWN, cc.darkened(0.35))
		Geo.tri(st, l0 - Vector3(0, 0.8, 0), r1 - Vector3(0, 0.8, 0), l1 - Vector3(0, 0.8, 0), Vector3.DOWN, cc.darkened(0.35))
		var c0 := (l0 + r0) * 0.5
		var c1 := (l1 + r1) * 0.5
		var seg_l := Vector2(c1.x - c0.x, c1.z - c0.z).length()
		var s0 := along
		along += seg_l
		acc += seg_l
		# pelarplatser i segmentet: var 18:e meter (inte över en väg) och tvingade på båda sidor om vägar under
		var spots: Array = []
		for fs: float in forced:
			if fs > s0 and fs <= along and not _in_runs(fs, no_pier, 0.0):
				spots.append(fs)
		if acc > 18.0 and not _in_runs(along, no_pier, 1.5):
			spots.append(along)
			acc = 0.0
		for sp: float in spots:
			var t := clampf((sp - s0) / maxf(seg_l, 0.001), 0.0, 1.0)
			var m := c0.lerp(c1, t)
			if m.y - base <= 2.5:
				continue
			var hh := (m.y - 0.8) * 0.5
			var dir := (l1 - r1)
			dir.y = 0.0
			var wdt := dir.length() * (0.6 if not rail else 0.4)
			dir = dir.normalized()
			var fw := Vector3(-dir.z, 0, dir.x)
			for sg in [-1.0, 1.0]:
				Geo.quad(st, Vector3(m.x, hh, m.z) + fw * 0.5 * sg, dir * wdt * 0.5 * sg, Vector3(0, hh, 0), cc.darkened(0.2))
				Geo.quad(st, Vector3(m.x, hh, m.z) + dir * wdt * 0.5 * sg, -fw * 0.5 * sg, Vector3(0, hh, 0), cc.darkened(0.25))


static func _in_runs(s: float, runs: Array, pad: float) -> bool:
	for iv in runs:
		if s > float(iv[0]) - pad and s < float(iv[1]) + pad:
			return true
	return false


static func _barrier(st: SurfaceTool, pts: PackedVector2Array, c: String) -> void:
	var h := 1.3
	var th := 0.4
	var col := Color(0.2, 0.32, 0.14)
	match c:
		"b_fence":
			h = 1.1
			th = 0.02
			col = Color(0.4, 0.4, 0.38)
		"b_wall", "b_city_wall":
			h = 1.6
			th = 0.18
			col = Color(0.55, 0.52, 0.48)
		"b_retaining_wall":
			h = 1.0
			th = 0.2
			col = Color(0.5, 0.48, 0.45)
	for i in range(1, pts.size()):
		var a := Vector3(pts[i - 1].x, 0.0, pts[i - 1].y)
		var b := Vector3(pts[i].x, 0.0, pts[i].y)
		var half := (b - a) * 0.5
		if half.length() < 0.05:
			continue
		var d := half.normalized()
		var nrm := Vector3(d.z, 0, -d.x)
		var mid := (a + b) * 0.5 + Vector3(0, h * 0.5, 0)
		var cv := col if c != "b_hedge" else col * (0.85 + 0.3 * float(i % 3) / 3.0)
		cv.a = 1.0
		Geo.quad(st, mid + nrm * th, half, Vector3(0, -h * 0.5, 0), cv)
		Geo.quad(st, mid - nrm * th, -half, Vector3(0, -h * 0.5, 0), cv.darkened(0.1))
		if th > 0.05:
			Geo.quad(st, mid + Vector3(0, h * 0.5, 0), half, nrm * th, cv.lightened(0.08))
