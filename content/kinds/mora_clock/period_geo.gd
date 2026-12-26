extends RefCounted
## Hjälpare för de gamla möblerna och föremålen i prästgården (moraklocka, kakelugn, lampor, väggföremål):
## svarvade och svängda kroppar ur varv, snidade C- och S-voluter (förgyllda rör som smalnar av), blad, och
## ytor med var sitt material i samma mesh (Parts).

const Geo = preload("res://engine/presentation/geo.gd")


## Ett varv: en rundad rektangel (superellips, n = 2 rund ... 8 nästan fyrkantig) på höjden y, x -hw..hw,
## z zb..zf. Punkterna går från -z mot +x (samma varv som Geo.cylinder, framsidan utåt i strip()).
static func ring(y: float, hw: float, zb: float, zf: float, n: float = 4.0, seg: int = 32) -> Array:
	var pts: Array = []
	var zc := (zb + zf) * 0.5
	var hd := (zf - zb) * 0.5
	var e := 2.0 / n
	for k in seg:
		var a := TAU * float(k) / float(seg)
		var s := sin(a)
		var c := cos(a)
		pts.append(Vector3(signf(s) * pow(absf(s), e) * hw, y, zc - signf(c) * pow(absf(c), e) * hd))
	return pts


## Ett runt varv kring (cx, cz) med radien r på höjden y (för svarvade delar).
static func circle(y: float, r: float, cx: float = 0.0, cz: float = 0.0, seg: int = 20) -> Array:
	var pts: Array = []
	for k in seg:
		var a := TAU * float(k) / float(seg)
		pts.append(Vector3(cx + sin(a) * r, y, cz - cos(a) * r))
	return pts


## Kropp ur varv nedifrån och upp (lika många punkter i varje), mjuka normaler; lock i botten och toppen.
static func stack(st: SurfaceTool, rings: Array, col: Color, cap_bottom: bool = true, cap_top: bool = true) -> void:
	var nr := rings.size()
	var m := (rings[0] as Array).size()
	var cols: Array = []
	for i in m:
		cols.append(col)
	var norms: Array = []
	for k in nr:
		var rk: Array = rings[k]
		var lo: Array = rings[maxi(k - 1, 0)]
		var hi: Array = rings[mini(k + 1, nr - 1)]
		var ctr := Vector3.ZERO
		for p: Vector3 in rk:
			ctr += p
		ctr /= float(m)
		var ns: Array = []
		for i in m:
			var t: Vector3 = (rk[(i + 1) % m] as Vector3) - (rk[(i - 1 + m) % m] as Vector3)
			var s: Vector3 = (hi[i] as Vector3) - (lo[i] as Vector3)
			var n := t.cross(s).normalized()
			var out: Vector3 = (rk[i] as Vector3) - ctr
			out.y = 0.0
			if n.dot(out) < 0.0:
				n = -n
			ns.append(n)
		norms.append(ns)
	for k in nr - 1:
		Geo.strip(st, rings[k], norms[k], cols, rings[k + 1], norms[k + 1], cols, col.a)
	if cap_top:
		var top: Array = rings[nr - 1]
		var tc := Vector3.ZERO
		for p: Vector3 in top:
			tc += p
		tc /= float(m)
		var up: Array = []
		for i in m:
			up.append(Vector3.UP)
		Geo.cap_top(st, top, up, cols, tc, Vector3.UP, col, col.a)
	if cap_bottom:
		var bot: Array = rings[0]
		var bc := Vector3.ZERO
		for p: Vector3 in bot:
			bc += p
		bc /= float(m)
		var dn: Array = []
		for i in m:
			dn.append(Vector3.DOWN)
		Geo.cap_bottom(st, bc, Vector3.DOWN, col, bot, dn, cols, col.a)


## Svarvad kropp: profil [[y, r], ...] kring (cx, cz).
static func lathe(st: SurfaceTool, prof: Array, col: Color, cx: float = 0.0, cz: float = 0.0, seg: int = 20, caps: bool = true) -> void:
	var rings: Array = []
	for pr: Array in prof:
		rings.append(circle(float(pr[0]), maxf(float(pr[1]), 0.0005), cx, cz, seg))
	stack(st, rings, col, caps, caps)


## Snidad volut: en spiralbåge i planet (ax, ay) kring o, från vinkeln a0 till a1 med radien rad0 -> rad1
## och rörets tjocklek tr0 -> tr1 (smalnar mot den inrullade änden).
static func scroll(st: SurfaceTool, o: Vector3, ax: Vector3, ay: Vector3, a0: float, a1: float, rad0: float, rad1: float, tr0: float, tr1: float, col: Color, steps: int = 14, sides: int = 6) -> void:
	var pts: Array = []
	var radii: Array = []
	var cols: Array = []
	var rc: Array = []
	for j in sides:
		rc.append(col)
	for k in steps + 1:
		var t := float(k) / float(steps)
		var a := lerpf(a0, a1, t)
		var rr := lerpf(rad0, rad1, t)
		pts.append(o + (ax * cos(a) + ay * sin(a)) * rr)
		radii.append(lerpf(tr0, tr1, t))
		cols.append(rc)
	Geo.tube(st, pts, radii, sides, cols, col.a)
	# knopp i den inrullade änden
	var endp: Vector3 = pts[pts.size() - 1]
	blob(st, endp, tr1 * 1.6, col)


## Rör längs en polylinje med radier (en färg).
static func rod(st: SurfaceTool, pts: Array, radii: Array, col: Color, sides: int = 6) -> void:
	var rc: Array = []
	for j in sides:
		rc.append(col)
	var cols: Array = []
	for p: Vector3 in pts:
		cols.append(rc)
	Geo.tube(st, pts, radii, sides, cols, col.a)


## Liten rund knopp (oktaeder som rundats lite: 3 x 6 punkter).
static func blob(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var prof: Array = [[-r, 0.0], [-r * 0.7, r * 0.72], [0.0, r], [r * 0.7, r * 0.72], [r, 0.0]]
	var rings: Array = []
	for pr: Array in prof:
		rings.append(circle(c.y + float(pr[0]), maxf(float(pr[1]), 0.0003), c.x, c.z, 6))
	stack(st, rings, col, false, false)


## Blad: en spetsig, välvd skiva från bas längs dir, bredd åt side, tjocklek längs dir x side.
static func leaf(st: SurfaceTool, base: Vector3, dir: Vector3, side: Vector3, length: float, width: float, thick: float, col: Color) -> void:
	var up := dir.cross(side).normalized() * thick
	var tip := base + dir * length
	var mid := base + dir * length * 0.4
	var l := mid - side * width * 0.5 + up * 0.3
	var r := mid + side * width * 0.5 + up * 0.3
	var t := mid + up
	var b := mid - up * 0.4
	for f: Array in [[base, l, t], [base, t, r], [tip, t, l], [tip, r, t], [base, b, l], [base, r, b], [tip, l, b], [tip, b, r]]:
		var a: Vector3 = f[0]
		var bb: Vector3 = f[1]
		var cc: Vector3 = f[2]
		var n := (bb - a).cross(cc - a).normalized()
		if n.dot((a + bb + cc) / 3.0 - mid) < 0.0:
			n = -n
		Geo.tri(st, a, bb, cc, n, col)


## Ovalt rör (ring) i planet (ax, ay) kring o.
static func oval_ring(st: SurfaceTool, o: Vector3, ax: Vector3, ay: Vector3, rx: float, ry: float, tr: float, col: Color, seg: int = 28, sides: int = 6) -> void:
	var pts: Array = []
	var radii: Array = []
	for k in seg + 1:
		var a := TAU * float(k) / float(seg)
		pts.append(o + ax * cos(a) * rx + ay * sin(a) * ry)
		radii.append(tr)
	rod(st, pts, radii, col, sides)


## Platt oval skiva (fan) i planet, framsidan mot n.
static func oval_disc(st: SurfaceTool, o: Vector3, ax: Vector3, ay: Vector3, rx: float, ry: float, n: Vector3, col: Color, seg: int = 28) -> void:
	for k in seg:
		var a0 := TAU * float(k) / float(seg)
		var a1 := TAU * float(k + 1) / float(seg)
		Geo.tri(st, o, o + ax * cos(a0) * rx + ay * sin(a0) * ry, o + ax * cos(a1) * rx + ay * sin(a1) * ry, n, col)


## Skiva som mesh med UV 0..1 över rektangeln (för shaders som kastar utanför ovalen, och speglingsytor).
static func oval_mesh(rx: float, ry: float, seg: int = 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in seg:
		var a0 := TAU * float(k) / float(seg)
		var a1 := TAU * float(k + 1) / float(seg)
		var pts := [Vector3.ZERO, Vector3(cos(a1) * rx, sin(a1) * ry, 0), Vector3(cos(a0) * rx, sin(a0) * ry, 0)]
		for p: Vector3 in pts:
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(p.x / rx * 0.5 + 0.5, 0.5 - p.y / ry * 0.5))
			st.add_vertex(p)
	return st.commit()


## Ytor med eget material i samma mesh: get(namn) ger verktyget, commit(mesh, {namn: material}).
class Parts:
	var tools: Dictionary = {}

	func get_st(name: String) -> SurfaceTool:
		if not tools.has(name):
			tools[name] = Geo.begin()
		return tools[name]

	func commit(mesh: ArrayMesh, mats: Dictionary) -> void:
		for k: String in tools.keys():
			Geo.commit(tools[k], mesh, mats.get(k, mats.get("_", null)), k)
