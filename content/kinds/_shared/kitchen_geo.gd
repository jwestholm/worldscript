extends RefCounted
## Hjälpare för köket i PANG! (kitchen_unit, kitchen_appliance, kitchen_hood): svarvning kring en rundad
## rektangel (diskho, brödrost, kannor med hörn), en skiva med hål (bänkskiva runt diskhon, glasdörrens ram),
## bygelhandtag, porslin och glas (dubbla skal enligt docs/breakable-kinds.md) och kökets material (lack,
## borstat stål, krom, svart glas, sten, ek). Allt är geometri och vertexfärg, färger i sRGB.
## Lokalt: origo på golvet/bänken mitt under föremålet, +z = framåt (bort från väggen), y = upp.

const Geo = preload("res://engine/presentation/geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")

## Luckornas färger (param color): vit, gråGrön, ek, mörkgrå, svart.
const DOOR := {
	"white": Color(0.93, 0.93, 0.91),
	"greygreen": Color(0.6, 0.65, 0.6),
	"oak": Color(0.68, 0.52, 0.35),
	"grey": Color(0.36, 0.37, 0.38),
	"black": Color(0.1, 0.1, 0.11),
	# ljusa luckor som en skjutbanekamera ser (kameranivå >= 120, skjutbana/docs/COLOR_GUIDE.md)
	"sage": Color(0.76, 0.83, 0.75),
	"birch": Color(0.86, 0.78, 0.62),
	"butter": Color(0.95, 0.9, 0.68),
}
## Bänkskivans färger (param counter): ljus komposit, grå betong, svart komposit, ek.
const COUNTER := {
	"white_stone": Color(0.9, 0.89, 0.86),
	"grey_stone": Color(0.55, 0.55, 0.54),
	"black_stone": Color(0.12, 0.12, 0.13),
	"oak": Color(0.64, 0.47, 0.3),
	"birch": Color(0.86, 0.77, 0.6),
	"light_grey": Color(0.8, 0.8, 0.78),
}
const CARCASS := Color(0.92, 0.92, 0.9)
const STEEL := Color(0.72, 0.72, 0.71)
const CHROME := Color(0.82, 0.83, 0.85)
const BLACK := Color(0.05, 0.05, 0.055)
const PORC := Color(0.96, 0.955, 0.94)


static func door_color(name: String) -> Color:
	return DOOR.get(name, DOOR["white"])


static func counter_color(name: String) -> Color:
	return COUNTER.get(name, COUNTER["white_stone"])


## Svarvar en profil [Vector2(r, y), ...] kring en rundad rektangel: kärnan har halva mått core (x, z) och
## r är avståndet ut från kärnan (hörnradien blir r, sidorna raka). Samma riktning som H.revolve: profilen går
## moturs runt materialet (från botten ut, upp på utsidan, över kanten, ner på insidan). En ändpunkt med r = 0
## får ett platt lock över kärnan. Ger en sluten kropp (en komponent). o, b: läge och rotation.
static func rrevolve(st: SurfaceTool, prof: Array, core: Vector2, cols: Variant, cs: int = 3, o: Vector3 = Vector3.ZERO,
		b: Basis = Basis(), smooth_deg: float = 40.0) -> void:
	var n_pts := prof.size()
	var n_seg := n_pts - 1
	var ctrs: Array = []
	var dirs: Array = []
	var corners := [Vector2(core.x, core.y), Vector2(-core.x, core.y), Vector2(-core.x, -core.y), Vector2(core.x, -core.y)]
	for ci: int in 4:
		for k: int in cs + 1:
			var a := (float(ci) + float(k) / float(cs)) * PI * 0.5
			dirs.append(Vector2(cos(a), sin(a)))
			ctrs.append(corners[ci])
	var m := dirs.size()
	var sn: Array = []
	for k: int in n_seg:
		var p0: Vector2 = prof[k]
		var p1: Vector2 = prof[k + 1]
		var t := (p1 - p0).normalized()
		sn.append(Vector2(t.y, -t.x))
	var cosl := cos(deg_to_rad(smooth_deg))
	for k: int in n_seg:
		var p0: Vector2 = prof[k]
		var p1: Vector2 = prof[k + 1]
		if p0.distance_to(p1) < 1e-6:
			continue
		var nk: Vector2 = sn[k]
		var n0 := nk
		var n1 := nk
		if k > 0:
			var np: Vector2 = sn[k - 1]
			if np.dot(nk) > cosl:
				n0 = (np + nk).normalized()
		if k < n_seg - 1:
			var nn: Vector2 = sn[k + 1]
			if nn.dot(nk) > cosl:
				n1 = (nn + nk).normalized()
		var col: Color = (cols as Array)[mini(k, (cols as Array).size() - 1)] if typeof(cols) == TYPE_ARRAY else cols
		for j: int in m:
			var j2 := (j + 1) % m
			var c0: Vector2 = ctrs[j]
			var c1: Vector2 = ctrs[j2]
			var d0: Vector2 = dirs[j]
			var d1: Vector2 = dirs[j2]
			var a0 := _rp(o, b, c0 + d0 * p0.x, p0.y)
			var a1 := _rp(o, b, c1 + d1 * p0.x, p0.y)
			var b0 := _rp(o, b, c0 + d0 * p1.x, p1.y)
			var b1 := _rp(o, b, c1 + d1 * p1.x, p1.y)
			var na0 := (b * Vector3(d0.x * n0.x, n0.y, d0.y * n0.x)).normalized()
			var na1 := (b * Vector3(d1.x * n0.x, n0.y, d1.y * n0.x)).normalized()
			var nb0 := (b * Vector3(d0.x * n1.x, n1.y, d0.y * n1.x)).normalized()
			var nb1 := (b * Vector3(d1.x * n1.x, n1.y, d1.y * n1.x)).normalized()
			var dm := (d0 + d1).normalized()
			var fm := b * Vector3(dm.x * nk.x, nk.y, dm.y * nk.x)
			H.tri_n(st, a0, a1, b1, na0, na1, nb1, fm, col)
			H.tri_n(st, a0, b1, b0, na0, nb1, nb0, fm, col)
	# lock över kärnan där profilen börjar eller slutar på r = 0
	if core.x > 1e-5 and core.y > 1e-5:
		for e: int in [0, n_pts - 1]:
			var q: Vector2 = prof[e]
			if q.x > 1e-6:
				continue
			var s: Vector2 = sn[0] if e == 0 else sn[n_seg - 1]
			var nrm := b * Vector3(0, signf(s.y) if absf(s.y) > 0.01 else -1.0, 0)
			var col2: Color = (cols as Array)[0 if e == 0 else (cols as Array).size() - 1] if typeof(cols) == TYPE_ARRAY else cols
			var q0 := _rp(o, b, corners[0], q.y)
			var q1 := _rp(o, b, corners[1], q.y)
			var q2 := _rp(o, b, corners[2], q.y)
			var q3 := _rp(o, b, corners[3], q.y)
			H.tri_n(st, q0, q1, q2, nrm, nrm, nrm, nrm, col2)
			H.tri_n(st, q0, q2, q3, nrm, nrm, nrm, nrm, col2)


static func _rp(o: Vector3, b: Basis, xz: Vector2, y: float) -> Vector3:
	return o + b * Vector3(xz.x, y, xz.y)


## Skiva med ett rektangulärt hål (bänkskiva runt diskhon, ram runt en glasruta): en sluten kropp.
## c = skivans mitt, h = halva mått (x, tjocklek/2 i y, z), hole_c/hole_h = hålets mitt och halva mått i (x, z)
## relativt c. b roterar alltihop (y är skivans normal).
static func slab_hole(st: SurfaceTool, c: Vector3, h: Vector3, hole_c: Vector2, hole_h: Vector2, col: Color, b: Basis = Basis()) -> void:
	var o := [Vector2(h.x, h.z), Vector2(-h.x, h.z), Vector2(-h.x, -h.z), Vector2(h.x, -h.z)]
	var i := [hole_c + Vector2(hole_h.x, hole_h.y), hole_c + Vector2(-hole_h.x, hole_h.y), hole_c + Vector2(-hole_h.x, -hole_h.y),
		hole_c + Vector2(hole_h.x, -hole_h.y)]
	var up := b * Vector3.UP
	for k: int in 4:
		var k2 := (k + 1) % 4
		var o0: Vector2 = o[k]
		var o1: Vector2 = o[k2]
		var i0: Vector2 = i[k]
		var i1: Vector2 = i[k2]
		for sy: float in [1.0, -1.0]:
			var y := h.y * sy
			var nn := up * sy
			var p0 := c + b * Vector3(o0.x, y, o0.y)
			var p1 := c + b * Vector3(o1.x, y, o1.y)
			var p2 := c + b * Vector3(i1.x, y, i1.y)
			var p3 := c + b * Vector3(i0.x, y, i0.y)
			H.tri_n(st, p0, p1, p2, nn, nn, nn, nn, col)
			H.tri_n(st, p0, p2, p3, nn, nn, nn, nn, col)
		# yttre kant
		var ow := Vector3(o0.x + o1.x, 0, o0.y + o1.y)
		var on := b * (Vector3(signf(ow.x), 0, 0) if absf(o0.x - o1.x) < 1e-6 else Vector3(0, 0, signf(ow.z)))
		var e0 := c + b * Vector3(o0.x, h.y, o0.y)
		var e1 := c + b * Vector3(o1.x, h.y, o1.y)
		var e2 := c + b * Vector3(o1.x, -h.y, o1.y)
		var e3 := c + b * Vector3(o0.x, -h.y, o0.y)
		H.tri_n(st, e0, e1, e2, on, on, on, on, col)
		H.tri_n(st, e0, e2, e3, on, on, on, on, col)
		# hålets kant (normal in mot hålets mitt)
		var iw := Vector3(i0.x + i1.x - 2.0 * hole_c.x, 0, i0.y + i1.y - 2.0 * hole_c.y)
		var inn := b * (Vector3(-signf(iw.x), 0, 0) if absf(i0.x - i1.x) < 1e-6 else Vector3(0, 0, -signf(iw.z)))
		var f0 := c + b * Vector3(i0.x, h.y, i0.y)
		var f1 := c + b * Vector3(i1.x, h.y, i1.y)
		var f2 := c + b * Vector3(i1.x, -h.y, i1.y)
		var f3 := c + b * Vector3(i0.x, -h.y, i0.y)
		H.tri_n(st, f0, f1, f2, inn, inn, inn, inn, col)
		H.tri_n(st, f0, f2, f3, inn, inn, inn, inn, col)


## Lucka/lådfront: låda med lätt avfasade kanter (fångar ljuset som en riktig lackad lucka).
static func panel(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, r: float = 0.0025) -> void:
	H.rbox(st, c, h, r, col, Basis(), 1, 1)


## Bygelhandtag: en sluten bygel från luckan (z0) ut till greppet (z0 + stand), längs x (horisontell) eller y.
static func bar_handle(st: SurfaceTool, c: Vector3, length: float, z0: float, vertical: bool, col: Color, rad: float = 0.0055, stand: float = 0.03) -> void:
	var ax := Vector3.UP if vertical else Vector3.RIGHT
	var hl := length * 0.5
	var pts: Array = []
	var rr := minf(0.012, stand * 0.5)
	pts.append(Vector3(c.x, c.y, z0 - 0.002) - ax * hl)
	pts.append(Vector3(c.x, c.y, z0 + stand - rr) - ax * hl)
	pts.append(Vector3(c.x, c.y, z0 + stand - rr * 0.3) - ax * (hl - rr * 0.3))
	pts.append(Vector3(c.x, c.y, z0 + stand) - ax * (hl - rr))
	pts.append(Vector3(c.x, c.y, z0 + stand) + ax * (hl - rr))
	pts.append(Vector3(c.x, c.y, z0 + stand - rr * 0.3) + ax * (hl - rr * 0.3))
	pts.append(Vector3(c.x, c.y, z0 + stand - rr) + ax * hl)
	pts.append(Vector3(c.x, c.y, z0 - 0.002) + ax * hl)
	H.tube(st, pts, rad, col, 8)


# --- porslin och glas --------------------------------------------------------------

## Tallrik (diameter d) som dubbelt skal med rundad kant, vid o (botten).
static func plate(st: SurfaceTool, o: Vector3, d: float, col: Color, deep: float = 0.0, seg: int = 32, ax: Vector3 = Vector3.UP) -> void:
	var s := d / 0.27
	var rim := 0.0215 + deep
	var under := [Vector2(0.0, 0.0035), Vector2(0.07, 0.0035), Vector2(0.073, 0.001), Vector2(0.075, 0.0), Vector2(0.081, 0.0),
		Vector2(0.084, 0.002), Vector2(0.095, 0.0055 + deep * 0.3), Vector2(0.115, 0.0125 + deep * 0.8), Vector2(0.1335, rim)]
	var top := [Vector2(0.1325, rim + 0.0033), Vector2(0.114, 0.0162 + deep * 0.8), Vector2(0.094, 0.0095 + deep * 0.3),
		Vector2(0.085, 0.0078), Vector2(0.0, 0.0075)]
	var prof: Array = []
	prof.append_array(under)
	prof.append_array(H.lip(under[under.size() - 1], top[0], 3))
	prof.append_array(top)
	var sc: Array = []
	for q: Vector2 in prof:
		sc.append(Vector2(q.x * s, q.y * minf(s, 1.0)))
	H.revolve(st, sc, col, seg, o, ax, false, 50.0)


## Skål (diameter d, höjd ht) som dubbelt skal.
static func bowl(st: SurfaceTool, o: Vector3, d: float, ht: float, col: Color, seg: int = 28) -> void:
	var r := d * 0.5
	var outer := [Vector2(r * 0.42, 0.0), Vector2(r * 0.46, 0.002), Vector2(r * 0.47, 0.007), Vector2(r * 0.62, ht * 0.12),
		Vector2(r * 0.82, ht * 0.38), Vector2(r * 0.95, ht * 0.7), Vector2(r, ht)]
	H.revolve(st, H.vessel_profile(outer, 0.0035, 0.006, 3), col, seg, o)


## Mugg utan öra (en enkel kropp) och ett öra som egen del.
static func mug(st: SurfaceTool, o: Vector3, col: Color, seg: int = 24, ear_dir: Vector3 = Vector3.RIGHT) -> void:
	var outer := [Vector2(0.034, 0.0), Vector2(0.037, 0.002), Vector2(0.038, 0.008), Vector2(0.039, 0.095)]
	H.revolve(st, H.vessel_profile(outer, 0.0035, 0.007, 3), col, seg, o)
	var pts: Array = []
	for k: int in 9:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(k) / 8.0)
		pts.append(o + ear_dir * (0.036 + 0.022 * pow(maxf(cos(a), 0.0), 0.6)) + Vector3(0, 0.05 + 0.027 * sin(a), 0))
	H.tube(st, pts, 0.005, col, 8)


## Dricksglas (tumlare), höjd ht, radie r.
static func tumbler(st: SurfaceTool, o: Vector3, r: float, ht: float, seg: int = 24, ax: Vector3 = Vector3.UP) -> void:
	var outer := [Vector2(r * 0.86, 0.0), Vector2(r * 0.92, 0.0015), Vector2(r * 0.93, 0.006), Vector2(r * 0.96, ht * 0.45), Vector2(r, ht)]
	H.revolve(st, H.vessel_profile(outer, 0.0022, 0.008, 3), Color.WHITE, seg, o, ax)


## Vinglas på fot (höjd ca 0.2 m).
static func wine_glass(st: SurfaceTool, o: Vector3, s: float = 1.0, seg: int = 24) -> void:
	var outer := [Vector2(0.0, 0.0), Vector2(0.036, 0.0), Vector2(0.037, 0.0012), Vector2(0.036, 0.0028), Vector2(0.02, 0.0055),
		Vector2(0.008, 0.01), Vector2(0.0042, 0.02), Vector2(0.0036, 0.07), Vector2(0.0045, 0.086), Vector2(0.01, 0.095),
		Vector2(0.024, 0.106), Vector2(0.036, 0.125), Vector2(0.041, 0.15), Vector2(0.039, 0.177), Vector2(0.034, 0.2)]
	var w := 0.0012
	var prof: Array = []
	prof.append_array(outer)
	var inner: Array = []
	for q: Vector2 in outer:
		if q.y >= 0.1:
			inner.append(Vector2(q.x - w, q.y))
	prof.append_array(H.lip(outer[outer.size() - 1], inner[inner.size() - 1], 3))
	inner.reverse()
	prof.append_array(inner)
	prof.append(Vector2(0.006, 0.0975))
	prof.append(Vector2(0.0, 0.097))
	var sc: Array = []
	for q: Vector2 in prof:
		sc.append(q * s)
	H.revolve(st, sc, Color.WHITE, seg, o)


## Glasburk (radie r, höjd ht) med lock (lid-ytan) och innehåll (fill-ytan, en sluten kaka) som egna delar.
static func jar(glass: SurfaceTool, lid: SurfaceTool, fill: SurfaceTool, o: Vector3, r: float, ht: float, lid_col: Color, fill_col: Color,
		fill_frac: float = 0.6, seg: int = 20) -> void:
	var outer := [Vector2(r * 0.9, 0.0), Vector2(r * 0.97, 0.0015), Vector2(r, 0.006), Vector2(r, ht * 0.86), Vector2(r * 0.86, ht * 0.92), Vector2(r * 0.84, ht)]
	H.revolve(glass, H.vessel_profile(outer, 0.002, 0.005, 3), Color.WHITE, seg, o)
	if lid != null:
		var lp := [Vector2(0.0, ht - 0.002), Vector2(r * 0.88, ht - 0.002), Vector2(r * 0.9, ht + 0.012), Vector2(r * 0.86, ht + 0.0145), Vector2(0.0, ht + 0.0145)]
		H.revolve(lid, lp, lid_col, seg, o, Vector3.UP, false, 60.0)
	if fill != null and fill_frac > 0.0:
		var fh := clampf(ht * fill_frac, 0.01, ht * 0.8)
		var fp := [Vector2(0.0, 0.0055), Vector2(r * 0.86, 0.0055), Vector2(r - 0.0024, 0.009), Vector2(r - 0.0024, fh - 0.004),
			Vector2(r * 0.7, fh), Vector2(0.0, fh + 0.003)]
		H.revolve(fill, fp, fill_col, seg, o, Vector3.UP, false, 50.0)


# --- material ----------------------------------------------------------------------

## Lackerad lucka (lätt glans) eller ek (matt olja).
static func lacquer(style: Object, oak: bool) -> Material:
	return H.gloss_mat(style, "k_oak" if oak else "k_lacquer", 0.55 if oak else 0.3, 0.12 if oak else 0.35)


static func carcass_mat(style: Object) -> Material:
	return H.gloss_mat(style, "k_carcass", 0.5, 0.1)


## Borstat stål.
static func steel(style: Object) -> Material:
	return H.gloss_mat(style, "k_steel", 0.34, 0.0, 0.88)


## Blank krom.
static func chrome(style: Object) -> Material:
	return H.gloss_mat(style, "k_chrome", 0.1, 0.0, 1.0)


## Svart glas (häll, ugnslucka, displayer): blankt, ogenomskinligt.
static func black_glass(style: Object) -> Material:
	return H.gloss_mat(style, "k_blackglass", 0.06, 0.8, 0.1)


static func stone(style: Object, dark: bool) -> Material:
	return H.gloss_mat(style, "k_stone_dark" if dark else "k_stone", 0.22 if dark else 0.3, 0.45)


static func oak_mat(style: Object) -> Material:
	return H.gloss_mat(style, "k_oak_top", 0.5, 0.15)


static func plastic(style: Object) -> Material:
	return H.gloss_mat(style, "k_plastic", 0.36, 0.3)


static func rubber(style: Object) -> Material:
	return H.gloss_mat(style, "k_rubber", 0.75)


static func porcelain(style: Object) -> Material:
	return H.gloss_mat(style, "k_porcelain", 0.1, 0.7)


static func clear_glass(style: Object) -> Material:
	return H.glass_mat(style, Color(0.92, 0.97, 0.96), 0.1, 0.78)


## Matt vertexfärg (papper, mat, kryddor).
static func matte(style: Object, key: String) -> Material:
	return H.gloss_mat(style, "k_" + key, 0.85)
