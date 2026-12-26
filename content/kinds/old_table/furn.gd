extends RefCounted
## Gemensamt för de gamla möblerna från prästgården (old_bed, old_table, old_chair, old_sofa, old_cabinet,
## sewing_machine): svarvade profiler, rundade dynor med knappar, tyg som hänger och veckar sig, smidda
## spiraler, och flera material i samma mesh. Allt är geometri och vertexfärg (inga texturer).
## Lokalt: origo på golvet mitt under föremålet, +z = ut i rummet, y = upp.
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")


## Ytorna som ett föremål ritas i. cloth = matt tyg, wood = trä och målat (halvmatt), gloss = lack, marmor,
## porslinsmålning (blankt), brass = mässing, iron = svart järn (metall), porc = vitt porslin.
static func surfaces() -> Dictionary:
	return {"cloth": Geo.begin(), "wood": Geo.begin(), "gloss": Geo.begin(), "brass": Geo.begin(),
		"iron": Geo.begin(), "porc": Geo.begin()}


static func commit(S: Dictionary, style: Object, cond: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	Geo.commit(S["cloth"], mesh, style.aged_mat("prop", 0.92), "cloth")
	Geo.commit(S["wood"], mesh, style.aged_mat("prop", 0.6), "wood")
	Geo.commit(S["gloss"], mesh, style.aged_mat("prop", 0.32), "gloss")
	Geo.commit(S["brass"], mesh, Wear.material(style, "brass", [0.74, 0.56, 0.3], cond), "brass")
	Geo.commit(S["iron"], mesh, Wear.material(style, "iron", [0.09, 0.09, 0.09], cond), "iron")
	Geo.commit(S["porc"], mesh, Wear.material(style, "porcelain", [0.94, 0.93, 0.89], cond), "porc")
	return mesh


## Färg ur data (t.ex. "cover": [r, g, b] eller "#rrggbb"); fel eller tomt ger fallback.
static func color_param(v: Variant, fallback: Color) -> Color:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 3:
		var a: Array = v
		return Color(float(a[0]), float(a[1]), float(a[2]))
	if typeof(v) == TYPE_STRING and String(v) != "" and Color.html_is_valid(String(v)):
		return Color.html(String(v))
	return fallback


## En triangel med framsidan mot n (Godot: medurs framifrån), mjuka normaler per hörn.
static func _tri3(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, n: Vector3, col: Color) -> void:
	var lc := Geo.lin(col, 1.0)
	if (b - a).cross(c - a).dot(n) < 0.0:
		for k: Array in [[a, na], [b, nb], [c, nc]]:
			st.set_normal(k[1]); st.set_color(lc); st.set_uv(Vector2((k[0] as Vector3).x + (k[0] as Vector3).z, (k[0] as Vector3).y)); st.add_vertex(k[0])
	else:
		for k: Array in [[a, na], [c, nc], [b, nb]]:
			st.set_normal(k[1]); st.set_color(lc); st.set_uv(Vector2((k[0] as Vector3).x + (k[0] as Vector3).z, (k[0] as Vector3).y)); st.add_vertex(k[0])


## Ett rutnät av punkter P[i][j] med normaler N[i][j]; varje ruta får en egen, platt färg col_fn(i, j)
## (så att mönster som rutor, ränder och filévirkning blir skarpa). back: ritas även baksidan (då med bcol_fn
## eller samma färg, lite mörkare).
static func grid(st: SurfaceTool, P: Array, N: Array, col_fn: Callable, back: bool = false) -> void:
	var nu := P.size()
	var nv := (P[0] as Array).size()
	for i in nu - 1:
		var r0: Array = P[i]
		var r1: Array = P[i + 1]
		var n0: Array = N[i]
		var n1: Array = N[i + 1]
		for j in nv - 1:
			var col: Color = col_fn.call(i, j)
			if col.a < 0.5:
				continue # hål (spets, virkning)
			var a: Vector3 = r0[j]
			var b: Vector3 = r1[j]
			var c: Vector3 = r1[j + 1]
			var d: Vector3 = r0[j + 1]
			var na: Vector3 = n0[j]
			var nb: Vector3 = n1[j]
			var nc: Vector3 = n1[j + 1]
			var nd: Vector3 = n0[j + 1]
			var nn := (na + nb + nc + nd).normalized()
			_tri3(st, a, b, c, na, nb, nc, nn, col)
			_tri3(st, a, c, d, na, nc, nd, nn, col)
			if back:
				var bc := col.darkened(0.12)
				_tri3(st, a, b, c, -na, -nb, -nc, -nn, bc)
				_tri3(st, a, c, d, -na, -nc, -nd, -nn, bc)


## Normaler till ett rutnät ur grannarna; out_hint(i, j) -> en riktning som normalen ska peka åt.
static func grid_normals(P: Array, hint: Callable) -> Array:
	var nu := P.size()
	var nv := (P[0] as Array).size()
	var N: Array = []
	for i in nu:
		var row: Array = []
		for j in nv:
			var du: Vector3 = (P[mini(i + 1, nu - 1)][j] as Vector3) - (P[maxi(i - 1, 0)][j] as Vector3)
			var dv: Vector3 = (P[i][mini(j + 1, nv - 1)] as Vector3) - (P[i][maxi(j - 1, 0)] as Vector3)
			var n := du.cross(dv)
			var h: Vector3 = hint.call(i, j)
			if n.length_squared() < 1e-14:
				n = h
			n = n.normalized()
			if n.dot(h) < 0.0:
				n = -n
			row.append(n)
		N.append(row)
	return N


## Yta ur en funktion: pos_fn(u, v) -> Vector3 (u, v i 0..1), nu x nv rutor, hint(u, v) -> utåt.
static func sheet(st: SurfaceTool, pos_fn: Callable, nu: int, nv: int, col_fn: Callable, hint: Callable, back: bool = false) -> void:
	var P: Array = []
	for i in nu + 1:
		var row: Array = []
		for j in nv + 1:
			row.append(pos_fn.call(float(i) / float(nu), float(j) / float(nv)))
		P.append(row)
	var N := grid_normals(P, func(i: int, j: int) -> Vector3: return hint.call(float(i) / float(nu), float(j) / float(nv)))
	grid(st, P, N, func(i: int, j: int) -> Color: return col_fn.call((float(i) + 0.5) / float(nu), (float(j) + 0.5) / float(nv)), back)


## Svarvad form längs a -> b: prof = [Vector2(t 0..1, radie), ...] (t får upprepas för skarpa steg).
static func lathe(st: SurfaceTool, a: Vector3, b: Vector3, prof: Array, col: Color, sides: int = 14, caps: bool = true) -> void:
	var d := b - a
	var L := d.length()
	var ax := d / L
	var ref := Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT
	var u := ax.cross(ref).normalized()
	var v := u.cross(ax)
	var dirs: Array = []
	for j in sides:
		var ang := TAU * float(j) / float(sides)
		dirs.append(u * cos(ang) + v * sin(ang))
	var cs: Array = []
	cs.resize(sides)
	cs.fill(col)
	for k in prof.size() - 1:
		var p0: Vector2 = prof[k]
		var p1: Vector2 = prof[k + 1]
		var dt := (p1.x - p0.x) * L
		var dr := p1.y - p0.y
		var ra: Array = []
		var rb: Array = []
		var nr: Array = []
		for j in sides:
			var dj: Vector3 = dirs[j]
			ra.append(a + d * p0.x + dj * p0.y)
			rb.append(a + d * p1.x + dj * p1.y)
			var n := (dj * dt - ax * dr)
			nr.append(n.normalized() if n.length_squared() > 1e-12 else dj)
		if dt >= 0.0:
			Geo.strip(st, ra, nr, cs, rb, nr, cs, 1.0)
		else:
			Geo.strip(st, rb, nr, cs, ra, nr, cs, 1.0)
	if caps:
		var pl: Vector2 = prof[prof.size() - 1]
		var pf: Vector2 = prof[0]
		if pl.y > 0.0005:
			var rl: Array = []
			for j in sides:
				rl.append(a + d * pl.x + (dirs[j] as Vector3) * pl.y)
			var nl: Array = []
			nl.resize(sides)
			nl.fill(ax)
			Geo.cap_top(st, rl, nl, cs, a + d * pl.x, ax, col, 1.0)
		if pf.y > 0.0005:
			var rf: Array = []
			for j in sides:
				rf.append(a + d * pf.x + (dirs[j] as Vector3) * pf.y)
			var nf: Array = []
			nf.resize(sides)
			nf.fill(-ax)
			Geo.cap_bottom(st, a + d * pf.x, -ax, col, rf, nf, cs, 1.0)


## Klot (knopp, kula) som svarvad form.
static func ball(st: SurfaceTool, c: Vector3, r: float, col: Color, sides: int = 12, squash: float = 1.0) -> void:
	var prof: Array = []
	var n := 7
	for k in n + 1:
		var a := PI * float(k) / float(n)
		prof.append(Vector2((1.0 - cos(a)) * 0.5, sin(a) * r))
	lathe(st, c - Vector3(0, r * squash, 0), c + Vector3(0, r * squash, 0), prof, col, sides, false)


## Rund stång längs en polylinje (smide, rör, tråd). Ändarna lämnas öppna.
static func rod(st: SurfaceTool, pts: Array, r: float, col: Color, sides: int = 6) -> void:
	if pts.size() < 2:
		return
	var ring: Array = []
	ring.resize(sides)
	ring.fill(col)
	var cols: Array = []
	var radii: Array = []
	for k in pts.size():
		cols.append(ring)
		radii.append(r)
	Geo.tube(st, pts, radii, sides, cols, 1.0)


## Punkter längs en spiral i planet (U, V) kring c: vinkel th0 -> th1, radie r0 -> r1.
static func spiral(c: Vector3, U: Vector3, V: Vector3, th0: float, th1: float, r0: float, r1: float, n: int) -> Array:
	var out: Array = []
	for k in n + 1:
		var t := float(k) / float(n)
		var th := lerpf(th0, th1, t)
		var r := lerpf(r0, r1, t)
		out.append(c + (U * cos(th) + V * sin(th)) * r)
	return out


static func _knots(h: float, r: float, dens: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var inner := maxf(h - r, 0.0)
	var m := 4 if r > 0.004 else 1
	for k in m:
		out.append(-h + r * float(k) / float(m))
	var cnt := maxi(1, ceili(2.0 * inner * dens))
	for k in cnt:
		out.append(-inner + 2.0 * inner * float(k) / float(cnt))
	for k in m + 1:
		out.append(inner + r * float(k) / float(m))
	return out


## Rundad dyna eller kudde: centrum c, halva mått h, hörnradie r. opts:
##   col: Color, col_fn: Callable(Vector3 lokal punkt) -> Color (platt per ruta), dens: rutor per meter (30),
##   puff: hur mycket översidan buktar (m), puff_bottom: undersidan också (kudde), puff_z: framsidan buktar,
##   tuft: {axis: 1 = ovansidan, 2 = framsidan, nu, nv, depth, sigma, button: Color} = knappar som drar ner tyget,
##   basis: Basis (lutande rygg), sag: svacka mitt på ovansidan (m), skip: [axel, tecken] sidor som inte ritas.
static func cushion(st: SurfaceTool, c: Vector3, h: Vector3, r: float, opts: Dictionary) -> void:
	var col: Color = opts.get("col", Color(0.8, 0.8, 0.8))
	var col_fn: Callable = opts.get("col_fn", Callable())
	var dens: float = opts.get("dens", 30.0)
	var puff: float = opts.get("puff", 0.0)
	var puff_b: bool = opts.get("puff_bottom", false)
	var puff_z: float = opts.get("puff_z", 0.0)
	var sag: float = opts.get("sag", 0.0)
	var bas: Basis = opts.get("basis", Basis())
	var tuft: Dictionary = opts.get("tuft", {})
	var skip: Array = opts.get("skip", [])
	r = minf(r, minf(h.x, minf(h.y, h.z)) - 0.0005)
	var inner := h - Vector3.ONE * r
	var kn: Array = [_knots(h.x, r, dens), _knots(h.y, r, dens), _knots(h.z, r, dens)]
	var t_ax: int = int(tuft.get("axis", 1)) if not tuft.is_empty() else -1
	var depth: float = tuft.get("depth", 0.02)
	var sig: float = tuft.get("sigma", 0.035)
	var tu: int = tuft.get("nu", 3)
	var tv: int = tuft.get("nv", 2)
	var bpos: Array = [] # knapparna i sidans två axlar
	if t_ax >= 0:
		for bj in tv:
			for bi in tu:
				bpos.append(_tuft_pos(bi, bj, tu, tv, inner, (t_ax + 1) % 3, (t_ax + 2) % 3))
	# punkt på ytan för en punkt q på lådans yta: [punkt, utåtriktning]
	var surf := func(q: Vector3, ax: int, s: float) -> Array:
		var cl := q.clamp(-inner, inner)
		var dn := (q - cl).normalized()
		var p := cl + dn * r
		var fx := 1.0 - pow(cl.x / maxf(inner.x, 0.001), 2.0)
		var fz := 1.0 - pow(cl.z / maxf(inner.z, 0.001), 2.0)
		var fy := 1.0 - pow(cl.y / maxf(inner.y, 0.001), 2.0)
		if dn.y > 0.0:
			p.y += dn.y * (puff - sag) * fx * fz
		elif puff_b:
			p.y += dn.y * puff * fx * fz
		if dn.z > 0.0 and puff_z > 0.0:
			p.z += dn.z * puff_z * fx * fy
		if ax == t_ax and s > 0.0:
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			var best := 0.0
			for bp: Vector2 in bpos:
				var dd := Vector2(cl[a1] - bp.x, cl[a2] - bp.y).length_squared()
				best = maxf(best, exp(-dd / (sig * sig)))
			p -= dn * depth * best * maxf(dn[ax], 0.0)
		return [p, dn]
	for ax: int in [0, 1, 2]:
		for s: float in [-1.0, 1.0]:
			if skip.has([ax, s]) or skip.has([ax, int(s)]):
				continue
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			var k1: PackedFloat32Array = kn[a1]
			var k2: PackedFloat32Array = kn[a2]
			var P: Array = []
			var H: Array = []
			for i in k1.size():
				var row: Array = []
				var hrow: Array = []
				for j in k2.size():
					var q := Vector3.ZERO
					q[ax] = s * h[ax]
					q[a1] = k1[i]
					q[a2] = k2[j]
					var pd: Array = surf.call(q, ax, s)
					row.append(c + bas * (pd[0] as Vector3))
					hrow.append(bas * (pd[1] as Vector3))
				P.append(row)
				H.append(hrow)
			var N := grid_normals(P, func(i: int, j: int) -> Vector3: return H[i][j])
			var cf := func(i: int, j: int) -> Color:
				var mid: Vector3 = ((P[i][j] as Vector3) + (P[i + 1][j + 1] as Vector3)) * 0.5
				var cc: Color = col_fn.call(bas.inverse() * (mid - c)) if col_fn.is_valid() else col
				# skugga i vecken: mörkare där tyget lutar bort från sidans riktning
				var nn: Vector3 = ((N[i][j] as Vector3) + (N[i + 1][j + 1] as Vector3)).normalized()
				var hh: Vector3 = H[i][j]
				return cc.darkened(clampf((1.0 - nn.dot(hh)) * 0.9, 0.0, 0.35))
			grid(st, P, N, cf)
			if ax == t_ax and s > 0.0:
				var bcol: Color = tuft.get("button", col.darkened(0.3))
				var nax := Vector3.ZERO
				nax[ax] = 1.0
				for bp: Vector2 in bpos:
					var q2 := Vector3.ZERO
					q2[ax] = h[ax]
					q2[a1] = bp.x
					q2[a2] = bp.y
					var pd2: Array = surf.call(q2, ax, s)
					var bpt: Vector3 = c + bas * (pd2[0] as Vector3)
					lathe(st, bpt - bas * nax * 0.004, bpt + bas * nax * 0.006, [Vector2(0, 0.008), Vector2(0.5, 0.009), Vector2(1, 0.005)], bcol, 8)


## Knapparnas plats på sidan: rader förskjutna varannan (diamantmönster).
static func _tuft_pos(bi: int, bj: int, tu: int, tv: int, inner: Vector3, a1: int, a2: int) -> Vector2:
	var t := (float(bi) + 0.25 + 0.5 * float(bj % 2)) / float(tu)
	var x := lerpf(-inner[a1] * 0.92, inner[a1] * 0.92, t)
	var y := lerpf(-inner[a2] * 0.8, inner[a2] * 0.8, (float(bj) + 0.5) / float(tv))
	return Vector2(x, y)


## Svarvat ben (stol, bord, säng): kulor, ringar och en smal hals. y0 -> y1, tjocklek r.
static func turned_leg(st: SurfaceTool, base: Vector3, height: float, r: float, col: Color, square_top: float = 0.0, sides: int = 14) -> void:
	var p := [Vector2(0.0, r * 0.62), Vector2(0.03, r * 0.8), Vector2(0.06, r * 0.72), Vector2(0.1, r * 0.66),
		Vector2(0.22, r * 0.7), Vector2(0.3, r * 0.86), Vector2(0.36, r * 1.0), Vector2(0.42, r * 0.86),
		Vector2(0.48, r * 0.62), Vector2(0.52, r * 0.7), Vector2(0.55, r * 0.95), Vector2(0.58, r * 0.7),
		Vector2(0.64, r * 0.8), Vector2(0.72, r * 0.9), Vector2(0.78, r * 0.8), Vector2(0.84, r * 0.72),
		Vector2(0.88, r * 0.95), Vector2(0.91, r * 0.95), Vector2(0.93, r * 0.75), Vector2(1.0, r * 0.75)]
	var top := height
	if square_top > 0.0:
		top = height - square_top
		Geo.box(st, base + Vector3(0, height - square_top * 0.5, 0), Vector3(r * 0.95, square_top * 0.5, r * 0.95), col)
	lathe(st, base, base + Vector3(0, top, 0), p, col, sides)


## Profilerad list (kornisch) längs x: lager av lådor som trappar ut uppåt. steps = [[höjd, utsprång], ...].
static func moulding(st: SurfaceTool, c: Vector3, hw: float, hd: float, steps: Array, col: Color, back: bool = true) -> float:
	var y := c.y
	for s: Array in steps:
		var hh: float = s[0]
		var o: float = s[1]
		var cc := col.darkened(0.06) if int(y * 1000.0) % 2 == 0 else col
		Geo.box(st, Vector3(c.x, y + hh * 0.5, c.z + (0.0 if back else o * 0.5)), Vector3(hw + o, hh * 0.5, hd + (o if back else o * 0.5)), cc)
		y += hh
	return y


## Fyllning (spegel/panel) på en dörr: ram med en upphöjd, fasad fyllning. c = mitt, framsidan mot +z.
static func panel(st: SurfaceTool, c: Vector3, hw: float, hh: float, col: Color, frame: float = 0.05, raise: float = 0.008) -> void:
	# ramstycken
	Geo.box(st, c + Vector3(0, hh - frame * 0.5, 0), Vector3(hw, frame * 0.5, 0.011), col)
	Geo.box(st, c + Vector3(0, -hh + frame * 0.5, 0), Vector3(hw, frame * 0.5, 0.011), col)
	Geo.box(st, c + Vector3(-hw + frame * 0.5, 0, 0), Vector3(frame * 0.5, hh - frame, 0.011), col)
	Geo.box(st, c + Vector3(hw - frame * 0.5, 0, 0), Vector3(frame * 0.5, hh - frame, 0.011), col)
	# fyllningen: fas runt om (lutande), platt mitt
	var iw := hw - frame
	var ih := hh - frame
	var fz := c.z + 0.002
	var bev := minf(0.025, minf(iw, ih) * 0.4)
	var dark := col.darkened(0.12)
	var o := [Vector3(-iw, -ih, 0), Vector3(iw, -ih, 0), Vector3(iw, ih, 0), Vector3(-iw, ih, 0)]
	var i4 := [Vector3(-iw + bev, -ih + bev, raise), Vector3(iw - bev, -ih + bev, raise), Vector3(iw - bev, ih - bev, raise), Vector3(-iw + bev, ih - bev, raise)]
	var cen := c + Vector3(0, 0, -0.05)
	for k in 4:
		var k2 := (k + 1) % 4
		var shade := dark if k == 0 or k == 3 else col.lightened(0.04)
		Geo.face4(st, c + Vector3(0, 0, fz - c.z) + o[k], c + Vector3(0, 0, fz - c.z) + o[k2], c + Vector3(0, 0, fz - c.z) + i4[k2], c + Vector3(0, 0, fz - c.z) + i4[k], cen, shade)
	Geo.face4(st, c + Vector3(0, 0, fz - c.z) + i4[0], c + Vector3(0, 0, fz - c.z) + i4[1], c + Vector3(0, 0, fz - c.z) + i4[2], c + Vector3(0, 0, fz - c.z) + i4[3], cen, col)


## Lejonfot / klofot: en kula med tre tår, under ett ben. c = fotens mitt på golvet, dir = framåt (xz).
static func claw_foot(st: SurfaceTool, c: Vector3, s: float, dir: Vector3, col: Color) -> void:
	ball(st, c + Vector3(0, s * 0.55, 0), s * 0.55, col.darkened(0.05), 12)
	var side := dir.cross(Vector3.UP).normalized()
	for k: float in [-1.0, 0.0, 1.0]:
		var dd := (dir + side * k * 0.8).normalized()
		var pts: Array = []
		for t in 6:
			var a := PI * 0.5 * float(t) / 5.0
			pts.append(c + Vector3(0, s * 1.05, 0) + dd * sin(a) * s * 0.75 + Vector3(0, -(1.0 - cos(a)) * s * 1.0, 0))
		var radii: Array = []
		var cols: Array = []
		for t in 6:
			radii.append(s * lerpf(0.26, 0.2, float(t) / 5.0))
			var ring: Array = []
			ring.resize(8)
			ring.fill(col)
			cols.append(ring)
		Geo.tube(st, pts, radii, 8, cols, 1.0)
		ball(st, pts[5] + Vector3(0, -s * 0.05, 0), s * 0.2, col, 8)
	# vristen med päls (en ring av små kulor)
	lathe(st, c + Vector3(0, s * 0.95, 0), c + Vector3(0, s * 1.9, 0), [Vector2(0, s * 0.62), Vector2(0.3, s * 0.72), Vector2(0.6, s * 0.55), Vector2(1, s * 0.42)], col, 12)


## Fransar längs en linje: korta hängande trådar (tunna quads) från a till b, längd len.
static func fringe(st: SurfaceTool, a: Vector3, b: Vector3, out: Vector3, length: float, col: Color, count: int) -> void:
	var dir := (b - a) / float(count)
	for k in count:
		var p := a + dir * (float(k) + 0.5)
		var w := dir.length() * 0.3
		var wv := dir.normalized() * w
		var sway := out * 0.004 * float((k * 7) % 3 - 1)
		Geo.quad(st, p + Vector3(0, -length * 0.5, 0) + sway, wv, Vector3(0, length * 0.5, 0), col)
		Geo.quad(st, p + Vector3(0, -length * 0.5, 0) + sway, -wv, Vector3(0, length * 0.5, 0), col)
