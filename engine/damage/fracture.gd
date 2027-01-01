extends RefCounted
## Procedurell uppdelning av geometri i bitar kring en träffpunkt (ADR 0007).
## Ren geometri: ingen scen, inga noder. Samma indata och frö ger samma bitar.
##
## "Soppa" = triangellista: {"v": PackedVector3Array, "n": PackedVector3Array,
## "c": PackedColorArray, "u": PackedVector2Array}. Tre poster per triangel.
## Godot: framsidan är medurs sett framifrån, dvs normal = (c - a) x (b - a).
##
## Bit = {"outer": soppa (källans yta), "inner": soppa (brottytor), "center": Vector3,
##        "volume": float, "edge": bool}. Hörnen är relativa till "center".

const Rng = preload("res://engine/core/rng.gd")

const Q := 10000.0 # kvantisering för att svetsa hörn (0,1 mm)


# --- soppa --------------------------------------------------------------------

static func soup() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array()}


## Triangellista av en eller flera ytor i ett mesh (indexerat eller inte).
## OBS: läser från RenderingServer (väntar in renderingstråden); i spel, använd from_arrays.
static func from_mesh(mesh: Mesh, surfaces: Array = []) -> Dictionary:
	var s := soup()
	if mesh == null:
		return s
	var count := mesh.get_surface_count()
	for i: int in count:
		if not surfaces.is_empty() and not (i in surfaces):
			continue
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		_append_arrays(s, mesh.surface_get_arrays(i))
	return s


## Triangellista av en ytas arrayer (Mesh.surface_get_arrays-format).
static func from_arrays(a: Array) -> Dictionary:
	var s := soup()
	_append_arrays(s, a)
	return s


## Alla trianglars hörn i ordning (för TriangleMesh.create_from_faces).
static func faces(arrays_list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for a_v: Variant in arrays_list:
		var a: Array = a_v
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			out.append_array(v)
		else:
			for j: int in idx:
				out.append(v[j])
	return out


## En soppa som ytarrayer.
static func soup_arrays(s: Dictionary) -> Array:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = s["v"]
	arr[Mesh.ARRAY_NORMAL] = s["n"]
	arr[Mesh.ARRAY_COLOR] = s["c"]
	arr[Mesh.ARRAY_TEX_UV] = s["u"]
	return arr


static func _append_arrays(s: Dictionary, a: Array) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var tri := idx.size() if not idx.is_empty() else v.size()
	for k: int in tri:
		var j := idx[k] if not idx.is_empty() else k
		s["v"].append(v[j])
		s["n"].append(n[j] if j < n.size() else Vector3.UP)
		s["c"].append(c[j] if j < c.size() else Color.WHITE)
		s["u"].append(u[j] if j < u.size() else Vector2.ZERO)


static func tri_count(s: Dictionary) -> int:
	return (s["v"] as PackedVector3Array).size() / 3


static func bounds(s: Dictionary) -> AABB:
	var v: PackedVector3Array = s["v"]
	if v.is_empty():
		return AABB()
	var box := AABB(v[0], Vector3.ZERO)
	for p: Vector3 in v:
		box = box.expand(p)
	return box


## Delar stora trianglar tills ingen kant är längre än max_edge (så att Voronoi-
## tilldelningen per hörn blir rätt även för stora plana ytor).
static func subdivide(s: Dictionary, max_edge: float, max_tris: int = 6000) -> Dictionary:
	var out := soup()
	var stack: Array = []
	for t: int in tri_count(s):
		stack.append(_corner3(s, t))
	var guard := 0
	while not stack.is_empty():
		var tri: Array = stack.pop_back()
		var p0: Vector3 = (tri[0] as Dictionary)["v"]
		var p1: Vector3 = (tri[1] as Dictionary)["v"]
		var p2: Vector3 = (tri[2] as Dictionary)["v"]
		var e0 := p0.distance_to(p1)
		var e1 := p1.distance_to(p2)
		var e2 := p2.distance_to(p0)
		var longest := maxf(e0, maxf(e1, e2))
		guard += 1
		if longest <= max_edge or tri_count(out) + stack.size() >= max_tris or guard > max_tris * 4:
			for k: int in 3:
				_put(out, tri[k] as Dictionary)
			continue
		# dela längsta kanten; ordningen behålls så att framsidan inte vänds
		var i := 0 if longest == e0 else (1 if longest == e1 else 2)
		var a: Dictionary = tri[i]
		var b: Dictionary = tri[(i + 1) % 3]
		var c: Dictionary = tri[(i + 2) % 3]
		var m := _lerp_corner(a, b, 0.5)
		stack.append([a, m, c])
		stack.append([m, b, c])
	return out


static func _corner3(s: Dictionary, t: int) -> Array:
	var r: Array = []
	for k: int in 3:
		var j := t * 3 + k
		r.append({"v": (s["v"] as PackedVector3Array)[j], "n": (s["n"] as PackedVector3Array)[j],
			"c": (s["c"] as PackedColorArray)[j], "u": (s["u"] as PackedVector2Array)[j]})
	return r


static func _put(s: Dictionary, c: Dictionary) -> void:
	s["v"].append(c["v"])
	s["n"].append(c["n"])
	s["c"].append(c["c"])
	s["u"].append(c["u"])


static func _lerp_corner(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var na: Vector3 = a["n"]
	var nb: Vector3 = b["n"]
	var n := na.lerp(nb, t)
	if n.length_squared() < 1e-8:
		n = na
	return {"v": (a["v"] as Vector3).lerp(b["v"] as Vector3, t), "n": n.normalized(),
		"c": (a["c"] as Color).lerp(b["c"] as Color, t), "u": (a["u"] as Vector2).lerp(b["u"] as Vector2, t)}


# --- frön ---------------------------------------------------------------------

## Frön i en låda: en del samlade kring träffpunkten (täta små bitar där), resten
## jämnt fördelade. cluster 0..1 = andel nära träffen; spread = radie som andel av lådan.
static func seeds(box: AABB, hit: Vector3, n: int, seed_value: int, cluster: float = 0.5, spread: float = 0.25) -> PackedVector3Array:
	var st := Rng.Stream.new(seed_value)
	var out := PackedVector3Array()
	var size := box.size
	var r := maxf(size.x, maxf(size.y, size.z)) * spread
	var near := int(round(n * clampf(cluster, 0.0, 1.0)))
	for i: int in n:
		var p: Vector3
		if i < near:
			# tätare ju närmare: radien kvadreras
			var d := Vector3(st.rng(-1, 1), st.rng(-1, 1), st.rng(-1, 1))
			if d.length_squared() < 1e-6:
				d = Vector3.UP
			p = hit + d.normalized() * r * st.f() * st.f()
		else:
			p = box.position + Vector3(st.f() * size.x, st.f() * size.y, st.f() * size.z)
		out.append(box.get_center() + (p - box.get_center()).clamp(-size * 0.5, size * 0.5))
	return out


# --- Voronoi på en soppa ---------------------------------------------------------

## Delar soppan i celler kring frön. opts:
##   "mode": "shell" (tunnväggigt: porslin, glas, plåt; bitarna får tjocklek och kantyta)
##         | "solid" (slutna kroppar: trä, puts; snittytorna fylls)
##   "thick": väggtjocklek i skal-läge (m)
##   "inner": Color (linjär) för brottytorna
##   "aniso": Vector3, skalning före indelning (t.ex. (1, 0.25, 1) gör långa stickor längs y)
static func voronoi(s: Dictionary, cell_seeds: PackedVector3Array, opts: Dictionary = {}) -> Array:
	var mode: String = opts.get("mode", "shell")
	var thick: float = opts.get("thick", 0.004)
	var inner: Color = opts.get("inner", Color(0.8, 0.8, 0.78))
	var aniso: Vector3 = opts.get("aniso", Vector3.ONE)
	var n_cells := cell_seeds.size()
	if n_cells == 0 or tri_count(s) == 0:
		return []
	if mode == "solid":
		return _solid(s, cell_seeds, inner, aniso)
	# indelningen görs i ett skalat rum (anisotropi), geometrin behåller sina mått
	var sd := PackedVector3Array()
	for p: Vector3 in cell_seeds:
		sd.append(p * aniso)
	var cells: Array = []
	for i: int in n_cells:
		cells.append({"outer": soup()})
	for t: int in tri_count(s):
		var tri := _corner3(s, t)
		var cand := {}
		var cen := Vector3.ZERO
		for k: int in 3:
			var p: Vector3 = (tri[k] as Dictionary)["v"]
			cen += p
			cand[_nearest(sd, p * aniso)] = true
		cand[_nearest(sd, cen / 3.0 * aniso)] = true
		var ids: Array = cand.keys()
		if ids.size() == 1:
			var only: int = ids[0]
			for k: int in 3:
				_put((cells[only] as Dictionary)["outer"], tri[k] as Dictionary)
			continue
		for i_v: Variant in ids:
			var i: int = i_v
			var poly: Array = tri.duplicate()
			for j_v: Variant in ids:
				var j: int = j_v
				if j == i:
					continue
				poly = _clip(poly, _bisector(sd[i], sd[j], aniso))
				if poly.size() < 3:
					break
			if poly.size() < 3:
				continue
			var cell: Dictionary = cells[i]
			for k: int in range(1, poly.size() - 1):
				_put(cell["outer"], poly[0] as Dictionary)
				_put(cell["outer"], poly[k] as Dictionary)
				_put(cell["outer"], poly[k + 1] as Dictionary)
	var pieces: Array = []
	for i: int in n_cells:
		var cell: Dictionary = cells[i]
		if tri_count(cell["outer"]) == 0:
			continue
		var inner_s := soup()
		_shell(cell["outer"], thick, inner, inner_s)
		pieces.append(_finish(cell["outer"], inner_s, mode, thick))
	return pieces


static func _nearest(sd: PackedVector3Array, p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i: int in sd.size():
		var d := sd[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best


## Plan mellan cell i och j (i originalrummet): inne = dot(n, p) <= d.
static func _bisector(si: Vector3, sj: Vector3, aniso: Vector3) -> Plane:
	# i skalat rum: n' = sj - si, d' = n'·mid. Tillbaka: n = n' * aniso.
	var n_s := sj - si
	var mid := (si + sj) * 0.5
	var n := n_s * aniso
	var d := n_s.dot(mid)
	var l := n.length()
	if l < 1e-9:
		return Plane(Vector3.UP, 1e9)
	return Plane(n / l, d / l)


## Sutherland–Hodgman för en konvex polygon av hörn (dict) mot ett halvrum.
static func _clip(poly: Array, pl: Plane) -> Array:
	var out: Array = []
	var m := poly.size()
	for k: int in m:
		var a: Dictionary = poly[k]
		var b: Dictionary = poly[(k + 1) % m]
		var da := pl.distance_to(a["v"] as Vector3)
		var db := pl.distance_to(b["v"] as Vector3)
		if da <= 0.0:
			out.append(a)
		if (da <= 0.0) != (db <= 0.0):
			var t := da / (da - db)
			out.append(_lerp_corner(a, b, t))
	return out


static func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * Q), roundi(p.y * Q), roundi(p.z * Q))


# --- solida kroppar -------------------------------------------------------------

## Delar soppan i sammanhängande komponenter (svetsade på läge). En stol i en enda
## yta blir ben, sits och rygg var för sig.
static func components(s: Dictionary) -> Array:
	var v: PackedVector3Array = s["v"]
	var n_t := v.size() / 3
	var parent := PackedInt32Array()
	parent.resize(n_t)
	for t: int in n_t:
		parent[t] = t
	# hörn som delas (svetsade på 0,1 mm) binder ihop trianglar; nyckeln är ett heltal (snabbare än Vector3i)
	var owner := {}
	for j: int in n_t * 3:
		var p := v[j]
		var key := ((roundi(p.x * Q) + 1048576) << 42) | ((roundi(p.y * Q) + 1048576) << 21) | (roundi(p.z * Q) + 1048576)
		var o: int = owner.get(key, -1)
		if o >= 0:
			_union(parent, j / 3, o)
		else:
			owner[key] = j / 3
	# grupp per triangel (i den ordning grupperna först dyker upp), sedan raka kopior per grupp
	var gid := PackedInt32Array()
	gid.resize(n_t)
	var root_g := {}
	var counts := PackedInt32Array()
	for t: int in n_t:
		var r := _find(parent, t)
		var g: int = root_g.get(r, -1)
		if g < 0:
			g = counts.size()
			root_g[r] = g
			counts.append(0)
		gid[t] = g
		counts[g] += 1
	var start := PackedInt32Array()
	start.resize(counts.size() + 1)
	for g: int in counts.size():
		start[g + 1] = start[g] + counts[g]
	var fill := start.duplicate()
	var order := PackedInt32Array()
	order.resize(n_t)
	for t: int in n_t:
		var g := gid[t]
		order[fill[g]] = t
		fill[g] += 1
	var sn: PackedVector3Array = s["n"]
	var sc: PackedColorArray = s["c"]
	var su: PackedVector2Array = s["u"]
	var out: Array = []
	for g: int in counts.size():
		var m := counts[g] * 3
		var gv := PackedVector3Array()
		var gn := PackedVector3Array()
		var gc := PackedColorArray()
		var gu := PackedVector2Array()
		gv.resize(m)
		gn.resize(m)
		gc.resize(m)
		gu.resize(m)
		var w := 0
		for oi: int in range(start[g], start[g + 1]):
			var t := order[oi]
			for k: int in 3:
				var j := t * 3 + k
				gv[w] = v[j]
				gn[w] = sn[j]
				gc[w] = sc[j]
				gu[w] = su[j]
				w += 1
		out.append({"v": gv, "n": gn, "c": gc, "u": gu})
	return out


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[maxi(ra, rb)] = mini(ra, rb)


## Plan som omsluter en (nästan) konvex kropp: trianglarnas egna plan där alla hörn
## ligger innanför, plus lådans sex plan (så att ytan alltid är sluten).
static func hull_planes(s: Dictionary) -> Array:
	var v: PackedVector3Array = s["v"]
	var box := bounds(s).grow(1e-4)
	var planes: Array = [
		Plane(Vector3.RIGHT, box.end.x), Plane(Vector3.LEFT, -box.position.x),
		Plane(Vector3.UP, box.end.y), Plane(Vector3.DOWN, -box.position.y),
		Plane(Vector3.BACK, box.end.z), Plane(Vector3.FORWARD, -box.position.z)]
	var seen := {}
	var eps := maxf(box.size.length() * 2e-3, 1e-4)
	for t: int in v.size() / 3:
		var a := v[t * 3]
		var fn := (v[t * 3 + 2] - a).cross(v[t * 3 + 1] - a)
		if fn.length_squared() < 1e-14:
			continue
		fn = fn.normalized()
		var pl := Plane(fn, fn.dot(a))
		var key := Vector4i(roundi(fn.x * 200), roundi(fn.y * 200), roundi(fn.z * 200), roundi(pl.d * 2000))
		if seen.has(key):
			continue
		seen[key] = true
		var ok := true
		for p: Vector3 in v:
			if pl.distance_to(p) > eps:
				ok = false
				break
		if ok:
			planes.append(Plane(fn, pl.d + eps * 0.5))
	return planes


## Konvexa celler: ytan klipps per cell (behåller färg och uv) och snittytorna byggs
## som cellens sidor klippta mot kroppens hölje.
static func _solid(s: Dictionary, cell_seeds: PackedVector3Array, inner: Color, aniso: Vector3) -> Array:
	var hull := hull_planes(s)
	var n := cell_seeds.size()
	var sd := PackedVector3Array()
	for p: Vector3 in cell_seeds:
		sd.append(p * aniso)
	var pieces: Array = []
	for i: int in n:
		var cell_planes: Array = []
		for j: int in n:
			if j != i:
				cell_planes.append(_bisector(sd[i], sd[j], aniso))
		var outer := soup()
		for t: int in tri_count(s):
			var poly := _corner3(s, t)
			for pl: Plane in cell_planes:
				poly = _clip(poly, pl)
				if poly.size() < 3:
					break
			if poly.size() < 3:
				continue
			for k: int in range(1, poly.size() - 1):
				_put(outer, poly[0] as Dictionary)
				_put(outer, poly[k] as Dictionary)
				_put(outer, poly[k + 1] as Dictionary)
		var inner_s := soup()
		for a: int in cell_planes.size():
			var pl: Plane = cell_planes[a]
			var face := _plane_quad(pl, 10.0)
			for b: int in cell_planes.size():
				if b != a:
					face = _clip_pts(face, cell_planes[b] as Plane)
					if face.size() < 3:
						break
			for hp: Plane in hull:
				if face.size() < 3:
					break
				face = _clip_pts(face, hp)
			for k: int in range(1, face.size() - 1):
				_tri_facing(inner_s, face[0], face[k], face[k + 1], pl.normal, inner)
		# en cell helt inne i föremålet har bara brottytor; en cell utanför har ingenting
		if tri_count(outer) == 0 and tri_count(inner_s) == 0:
			continue
		pieces.append(_finish(outer, inner_s, "solid", 0.0))
	return pieces


static func _plane_quad(pl: Plane, r: float) -> PackedVector3Array:
	var c := pl.normal * pl.d
	var ax := pl.normal.cross(Vector3.UP if absf(pl.normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var ay := pl.normal.cross(ax)
	return PackedVector3Array([c + (ax + ay) * r, c + (ax - ay) * r, c + (-ax - ay) * r, c + (-ax + ay) * r])


static func _clip_pts(poly: PackedVector3Array, pl: Plane) -> PackedVector3Array:
	var out := PackedVector3Array()
	var m := poly.size()
	for k: int in m:
		var a := poly[k]
		var b := poly[(k + 1) % m]
		var da := pl.distance_to(a)
		var db := pl.distance_to(b)
		if da <= 0.0:
			out.append(a)
		if (da <= 0.0) != (db <= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## Ger en skalbit tjocklek: en inre kopia förskjuten inåt och kantytor längs öppna kanter.
static func _shell(outer: Dictionary, thick: float, color: Color, into: Dictionary) -> void:
	var v: PackedVector3Array = outer["v"]
	var nn: PackedVector3Array = outer["n"]
	var edges := {}
	var tcen := {}
	for t: int in v.size() / 3:
		var a := v[t * 3]
		var b := v[t * 3 + 1]
		var c := v[t * 3 + 2]
		var fn := (c - a).cross(b - a)
		if fn.length_squared() < 1e-14:
			continue
		fn = fn.normalized()
		# insidan: samma triangel förskjuten bakåt, vänd
		var ai := a - nn[t * 3] * thick
		var bi := b - nn[t * 3 + 1] * thick
		var ci := c - nn[t * 3 + 2] * thick
		_tri_facing(into, ai, ci, bi, -fn, color)
		for k: int in 3:
			var p := v[t * 3 + k]
			var q := v[t * 3 + (k + 1) % 3]
			var kp := _key(p)
			var kq := _key(q)
			var ek := [kp, kq] if (kp.x < kq.x or (kp.x == kq.x and (kp.y < kq.y or (kp.y == kq.y and kp.z < kq.z)))) else [kq, kp]
			var sk := str(ek)
			if edges.has(sk):
				edges[sk] = null
			else:
				edges[sk] = [p, q, nn[t * 3 + k], nn[t * 3 + (k + 1) % 3]]
				tcen[sk] = (a + b + c) / 3.0
	for sk_v: Variant in edges:
		var e: Variant = edges[sk_v]
		if e == null:
			continue
		var ea: Array = e
		var p: Vector3 = ea[0]
		var q: Vector3 = ea[1]
		var np: Vector3 = ea[2]
		var nq: Vector3 = ea[3]
		var mid := (p + q) * 0.5
		var dir := (q - p).normalized()
		var out_dir: Vector3 = mid - (tcen[sk_v] as Vector3)
		out_dir = (out_dir - dir * out_dir.dot(dir))
		if out_dir.length_squared() < 1e-12:
			continue
		out_dir = out_dir.normalized()
		var pi := p - np * thick
		var qi := q - nq * thick
		_tri_facing(into, p, q, qi, out_dir, color)
		_tri_facing(into, p, qi, pi, out_dir, color)


## Lägger en triangel så att framsidan pekar åt want (byter ordning vid behov).
static func _tri_facing(s: Dictionary, a: Vector3, b: Vector3, c: Vector3, want: Vector3, color: Color) -> void:
	var fn := (c - a).cross(b - a)
	if fn.length_squared() < 1e-16:
		return
	if fn.dot(want) < 0.0:
		var tmp := b
		b = c
		c = tmp
		fn = -fn
	var n := fn.normalized()
	for p: Vector3 in [a, b, c]:
		s["v"].append(p)
		s["n"].append(n)
		s["c"].append(color)
		s["u"].append(Vector2.ZERO)


static func _finish(outer: Dictionary, inner: Dictionary, mode: String, thick: float) -> Dictionary:
	var ov: PackedVector3Array = outer["v"]
	var iv: PackedVector3Array = inner["v"]
	var cen := Vector3.ZERO
	var area := 0.0
	for t: int in ov.size() / 3:
		var a := ov[t * 3]
		var b := ov[t * 3 + 1]
		var c := ov[t * 3 + 2]
		var ar := (b - a).cross(c - a).length() * 0.5
		cen += (a + b + c) / 3.0 * ar
		area += ar
	if area <= 1e-12:
		# ingen yttre yta (en inre cell): mitten av brottytorna
		for t: int in iv.size() / 3:
			var a := iv[t * 3]
			var b := iv[t * 3 + 1]
			var c := iv[t * 3 + 2]
			var ar := (b - a).cross(c - a).length() * 0.5
			cen += (a + b + c) / 3.0 * ar
			area += ar
	cen = cen / area if area > 1e-12 else (ov[0] if not ov.is_empty() else (iv[0] if not iv.is_empty() else Vector3.ZERO))
	var vol := 0.0
	if mode == "solid":
		for arr: PackedVector3Array in [ov, iv]:
			for t: int in arr.size() / 3:
				var a := arr[t * 3] - cen
				var b := arr[t * 3 + 1] - cen
				var c := arr[t * 3 + 2] - cen
				vol += a.dot(c.cross(b)) / 6.0
		vol = absf(vol)
		# lådan runt HELA biten (en bit som bara rör en sida av föremålet har en platt yttre yta)
		var box := bounds(outer)
		if not iv.is_empty():
			box = box.merge(bounds(inner))
		if vol < 1e-9 or vol > box.get_volume() * 1.5:
			vol = box.get_volume() * 0.5
	else:
		vol = area * thick
	_shift(outer, -cen)
	_shift(inner, -cen)
	return {"outer": outer, "inner": inner, "center": cen, "volume": vol, "edge": false}


static func _shift(s: Dictionary, d: Vector3) -> void:
	var v: PackedVector3Array = s["v"]
	for i: int in v.size():
		v[i] += d
	s["v"] = v


# --- skiva (glasruta) -----------------------------------------------------------------

## En tunn skiva i det lokala xy-planet (centrerad, tjocklek längs z) som spricker
## kring träffpunkten hit (i skivans plan): radiella kilar nära träffen, större bitar
## längre ut. energy 0..1 styr tätheten. Bitar som når kanten får "edge" = true
## (de kan sitta kvar i falsen).
static func pane(size: Vector2, thick: float, hit: Vector2, seed_value: int, energy: float,
		color: Color, edge_color: Color) -> Array:
	var st := Rng.Stream.new(seed_value)
	var half := size * 0.5
	var pts := PackedVector2Array()
	var diag := size.length()
	# ringar kring träffen: radien växer geometriskt, fler kilar ju närmare
	var r := diag * lerpf(0.035, 0.012, clampf(energy, 0.0, 1.0))
	pts.append(hit + Vector2(st.rng(-0.3, 0.3), st.rng(-0.3, 0.3)) * r)
	var ring := 0
	while r < diag and pts.size() < 90:
		var count := 5 + 2 * ring + int(energy * 4.0)
		var a0 := st.rng(0.0, TAU)
		for k: int in count:
			var a := a0 + TAU * (float(k) + st.rng(-0.3, 0.3)) / float(count)
			var rr := r * st.rng(0.8, 1.25)
			var p := hit + Vector2(cos(a), sin(a)) * rr
			if absf(p.x) < half.x * 1.05 and absf(p.y) < half.y * 1.05:
				pts.append(p)
		r *= lerpf(1.9, 1.55, clampf(energy, 0.0, 1.0))
		ring += 1
	var rect := PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)])
	var pieces: Array = []
	for i: int in pts.size():
		var poly := rect
		for j: int in pts.size():
			if j == i:
				continue
			poly = _clip2(poly, pts[i], pts[j])
			if poly.size() < 3:
				break
		if poly.size() < 3:
			continue
		var edge := false
		for p: Vector2 in poly:
			if absf(absf(p.x) - half.x) < 1e-4 or absf(absf(p.y) - half.y) < 1e-4:
				edge = true
		var piece := prism(poly, thick, color, edge_color)
		piece["edge"] = edge
		piece["dist"] = (pts[i] - hit).length() / diag
		pieces.append(piece)
	return pieces


static func _clip2(poly: PackedVector2Array, si: Vector2, sj: Vector2) -> PackedVector2Array:
	var n := sj - si
	var d := n.dot((si + sj) * 0.5)
	var out := PackedVector2Array()
	var m := poly.size()
	for k: int in m:
		var a := poly[k]
		var b := poly[(k + 1) % m]
		var da := n.dot(a) - d
		var db := n.dot(b) - d
		if da <= 0.0:
			out.append(a)
		if (da <= 0.0) != (db <= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## Ett prisma av en konvex polygon i xy med tjocklek längs z: fram/bak = källans yta,
## sidorna = brottytor.
static func prism(poly: PackedVector2Array, thick: float, color: Color, edge_color: Color) -> Dictionary:
	var outer := soup()
	var inner := soup()
	var h := thick * 0.5
	var m := poly.size()
	for k: int in range(1, m - 1):
		var a := poly[0]
		var b := poly[k]
		var c := poly[k + 1]
		_tri_facing(outer, Vector3(a.x, a.y, h), Vector3(b.x, b.y, h), Vector3(c.x, c.y, h), Vector3.BACK, color)
		_tri_facing(outer, Vector3(a.x, a.y, -h), Vector3(b.x, b.y, -h), Vector3(c.x, c.y, -h), Vector3.FORWARD, color)
	var cen2 := Vector2.ZERO
	for p: Vector2 in poly:
		cen2 += p
	cen2 /= float(m)
	for k: int in m:
		var a := poly[k]
		var b := poly[(k + 1) % m]
		var mid := (a + b) * 0.5
		var out_n := Vector3(mid.x - cen2.x, mid.y - cen2.y, 0.0)
		_tri_facing(inner, Vector3(a.x, a.y, h), Vector3(b.x, b.y, h), Vector3(b.x, b.y, -h), out_n, edge_color)
		_tri_facing(inner, Vector3(a.x, a.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, -h), out_n, edge_color)
	# uv = läge i skivan (för shadrar som vill veta var biten satt)
	var ov: PackedVector3Array = outer["v"]
	var ou: PackedVector2Array = outer["u"]
	for i: int in ov.size():
		ou[i] = Vector2(ov[i].x, ov[i].y)
	outer["u"] = ou
	return _finish(outer, inner, "solid", thick)


# --- mesh --------------------------------------------------------------------------

## Ett mesh för en bit: yta 0 = källans yta (outer_mat), yta 1 = brottytor (inner_mat).
static func to_mesh(piece: Dictionary, outer_mat: Material, inner_mat: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for pair: Array in [[piece["outer"], outer_mat], [piece["inner"], inner_mat]]:
		var s: Dictionary = pair[0]
		if (s["v"] as PackedVector3Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, soup_arrays(s))
		mesh.surface_set_material(mesh.get_surface_count() - 1, pair[1] as Material)
	return mesh


## Punkter för en konvex kollisionsform (högst max_n, deterministiskt urval).
static func hull_points(piece: Dictionary, max_n: int = 48) -> PackedVector3Array:
	var all := PackedVector3Array()
	var seen := {}
	for key: String in ["outer", "inner"]:
		for p: Vector3 in (piece[key] as Dictionary)["v"]:
			var k := _key(p)
			if not seen.has(k):
				seen[k] = true
				all.append(p)
	if all.size() <= max_n:
		return _thicken(all)
	# ytterpunkterna i 26 riktningar först (1/1: var n:te hörn kunde ta bara den ena sidan av en tunn skiva, en
	# snett hängande takplatta: punkterna låg i ett plan och Jolt kunde inte bygga formen), sedan var n:te
	var out := PackedVector3Array()
	var have := {}
	# splitter har en liten budget (12-16): då bara axlarna och hörnen (14 riktningar), och aldrig fler än max_n
	var dirs: Array[Vector3] = _HULL_DIRS if max_n >= _HULL_DIRS.size() else _HULL_DIRS_FEW
	for dv: Vector3 in dirs:
		if out.size() >= max_n:
			break
		var bi := 0
		var bd := -INF
		for i: int in all.size():
			var dd := all[i].dot(dv)
			if dd > bd:
				bd = dd
				bi = i
		if not have.has(bi):
			have[bi] = true
			out.append(all[bi])
	var rest := max_n - out.size()
	if rest > 0:
		var step := float(all.size()) / float(rest)
		for i: int in rest:
			var k := int(i * step)
			if not have.has(k):
				have[k] = true
				out.append(all[k])
	return _thicken(out)


const _HULL_DIRS: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0),
	Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 1, 0), Vector3(1, -1, 0), Vector3(-1, 1, 0), Vector3(-1, -1, 0),
	Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(0, 1, 1), Vector3(0, 1, -1),
	Vector3(0, -1, 1), Vector3(0, -1, -1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, 1), Vector3(1, -1, -1),
	Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, 1), Vector3(-1, -1, -1)]
const _HULL_DIRS_FEW: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0),
	Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, 1), Vector3(1, -1, -1),
	Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, 1), Vector3(-1, -1, -1)]


## Punkter som ligger (nästan) i ett plan får en tjocklek på några millimeter åt planets normal: en konvex form
## behöver volym (en platt skiva eller ett papper gav fel i Jolt och ingen krockform alls).
static func _thicken(pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() < 3:
		return pts
	var c := Vector3.ZERO
	for p: Vector3 in pts:
		c += p
	c /= float(pts.size())
	var p0 := pts[0]
	for p: Vector3 in pts:
		if p.distance_squared_to(c) > p0.distance_squared_to(c):
			p0 = p
	var p1 := p0
	for p: Vector3 in pts:
		if p.distance_squared_to(p0) > p1.distance_squared_to(p0):
			p1 = p
	var ax := p1 - p0
	if ax.length_squared() < 1e-10:
		return pts
	ax = ax.normalized()
	var p2 := p0
	var best := 0.0
	for p: Vector3 in pts:
		var off := (p - p0) - ax * (p - p0).dot(ax)
		if off.length_squared() > best:
			best = off.length_squared()
			p2 = p
	var n := ax.cross(p2 - p0)
	if n.length_squared() < 1e-12:
		return pts
	n = n.normalized()
	var lo := INF
	var hi := -INF
	for p: Vector3 in pts:
		var dd := (p - p0).dot(n)
		lo = minf(lo, dd)
		hi = maxf(hi, dd)
	const MIN_T := 0.006
	if hi - lo >= MIN_T:
		return pts
	var out := PackedVector3Array()
	var mid := (lo + hi) * 0.5
	var seen := {}
	for p: Vector3 in pts:
		var flat := p - n * ((p - p0).dot(n) - mid)
		var k := _key(flat) # (codex 1/1) punkter som blir samma efter projiceringen tas en gång
		if seen.has(k):
			continue
		seen[k] = true
		out.append(flat + n * MIN_T * 0.5)
		out.append(flat - n * MIN_T * 0.5)
	return out
