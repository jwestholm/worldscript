extends RefCounted
## NATTRONDEN: helikopterns skal utanpå, av släta procedurella ytor (inga lådor). Efter en mörk räddnings- och
## bruks­helikopter i stil med H145/EC135: rundad kropp som smalnar av mot stjärtbommen, böjd vindruta av glas, motor­
## kåpor på taket, mederna på stag, fenestron (inbyggd stjärtrotor) med fena och stabilisator med ändplattor,
## fyrbladig huvudrotor med nav. Skarvar som mörka band, lanternor (röd vänster, grön höger, vit strob bak),
## antikollisionsljuset på kåpan, strålkastarhuset under nosen. Kabinen och cockpit inifrån byggs i heli_cabin.gd;
## skalet lämnar dörröppningen på höger sida fri (skjutdörren står uppskjuten bakåt) och glaset över cockpit.
## Helikopterns rum: x åt höger (dörren), y upp, -z framåt. Allt deterministiskt, byggs en gång.

const Geo = preload("res://engine/presentation/geo.gd")

const DZ0 := -1.0        # dörröppningen längs z (som heli_cabin.gd)
const DZ1 := 0.975
const DOOR_Y0 := -0.46   # tröskeln (kabingolvet)
const DOOR_Y1 := 0.98    # dörrens överkant
const XR := 0.97         # dörrstolparnas insida

const PAINT := Color(0.2, 0.21, 0.225)      # mörk grafitgrå
const BELLY := Color(0.11, 0.115, 0.12)    # buken, mörkare
const SEAM := Color(0.07, 0.072, 0.075)     # skarvarna
const STRIPE := Color(0.42, 0.44, 0.42)     # smal matt ljusgrå rand längs sidan
const TRIM := Color(0.05, 0.05, 0.052)      # gummi, ramar
const METAL := Color(0.32, 0.33, 0.33)
const DARKM := Color(0.08, 0.08, 0.085)

## Kroppens tvärsnitt längs z: [z, halv bredd, undersida, översida, exponent upptill, exponent nedtill]
## (superellips: 2 = rund, högre = fylligare hörn).
const BODY := [
	[-3.98, 0.05, -0.2, -0.08, 2.2, 2.2],
	[-3.93, 0.32, -0.36, 0.06, 2.4, 2.4],
	[-3.8, 0.6, -0.5, 0.36, 2.6, 2.6],
	[-3.6, 0.84, -0.58, 0.64, 2.9, 3.0],
	[-3.35, 1.0, -0.62, 0.86, 3.3, 3.6],
	[-3.0, 1.09, -0.645, 1.04, 3.8, 4.4],
	[-2.5, 1.14, -0.66, 1.18, 4.4, 5.2],
	[-1.9, 1.17, -0.665, 1.27, 5.2, 6.0],
	[-1.3, 1.18, -0.665, 1.3, 6.0, 6.5],
	[1.4, 1.18, -0.665, 1.3, 6.0, 6.5],
	[2.3, 1.13, -0.6, 1.3, 5.5, 5.5],
	[3.0, 0.9, -0.3, 1.26, 4.5, 4.0],
	[3.6, 0.58, 0.12, 1.18, 3.6, 3.0],
	[4.1, 0.34, 0.44, 1.1, 2.8, 2.5],
	[4.4, 0.27, 0.54, 1.05, 2.4, 2.2],
]
## Motorkåpan på taket: [z, halv bredd, undersida, översida, exp upp, exp ned]
const COWL := [
	[-1.35, 0.08, 1.12, 1.3, 2.5, 2.5],
	[-1.15, 0.42, 1.1, 1.44, 3.0, 3.0],
	[-0.8, 0.6, 1.1, 1.58, 3.6, 3.0],
	[0.2, 0.66, 1.1, 1.66, 4.0, 3.0],
	[1.6, 0.64, 1.1, 1.64, 4.0, 3.0],
	[2.6, 0.52, 1.05, 1.52, 3.4, 3.0],
	[3.5, 0.3, 0.98, 1.3, 2.8, 2.6],
	[4.3, 0.12, 0.95, 1.1, 2.4, 2.4],
	[4.45, 0.02, 0.98, 1.02, 2.0, 2.0],
]
## Stjärtbommen: [z, radie, mittens höjd]
const BOOM := [[4.0, 0.29, 0.8], [5.5, 0.22, 0.88], [7.2, 0.17, 0.97], [8.6, 0.145, 1.03]]
const FEN_C := Vector3(0.0, 1.08, 9.05)   # fenestronens mitt
const FEN_R := 0.36                       # kanalens radie
const FEN_RO := 0.58                      # höljets yttre radie

## Ringens indelning: undersidans mitt -> y -0,46 -> 0 -> 0,27 -> 0,8 -> 0,98 -> ovansidans mitt (per sida).
const FEAT_Y := [-0.46, 0.0, 0.27, 0.8, 0.98]
const FEAT_N := [7, 3, 3, 4, 2, 9]


static func build(h: Node3D, rotor: Node3D) -> Dictionary:
	var paint := Geo.begin()   # lackad plåt (vertexfärger)
	var glass := Geo.begin()   # vindrutan och cockpitens fönster (genomsynliga)
	var tint := Geo.begin()    # kabinens fönster (mörktonade)
	var metal := Geo.begin()   # mederna, stag, avgasrör
	var glow := Geo.begin()    # lanternor, lampor
	var rings := _body(paint, glass, tint)
	_door_jamb(paint, rings)
	_sliding_door(paint, tint, metal, rings)
	_cowl(paint)
	_boom(paint)
	_fenestron(paint, metal)
	_fin(paint)
	_stabilizer(paint, glow)
	_skids(metal, paint)
	_details(paint, metal, glow)
	var mesh := ArrayMesh.new()
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.roughness = 0.42
	pm.metallic = 0.35
	pm.metallic_specular = 0.6
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED # (skalet syns också inifrån: cockpitens sidor och tak)
	Geo.commit(paint, mesh, pm, "lack")
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.32, 0.4, 0.46, 0.16)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.03
	gm.metallic = 0.6
	gm.metallic_specular = 1.0
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	Geo.commit(glass, mesh, gm, "vindruta")
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.03, 0.04, 0.05, 0.86)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.roughness = 0.05
	tm.metallic = 0.7
	tm.metallic_specular = 1.0
	Geo.commit(tint, mesh, tm, "fonster")
	var mm := StandardMaterial3D.new()
	mm.vertex_color_use_as_albedo = true
	mm.roughness = 0.35
	mm.metallic = 0.7
	Geo.commit(metal, mesh, mm, "metall")
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Geo.commit(glow, mesh, lm, "lampor")
	var mi := MeshInstance3D.new()
	mi.name = "Skal"
	mi.mesh = mesh
	h.add_child(mi)
	_rotor(rotor)
	return {"beacon": Vector3(0.0, 1.72, 2.2)}


# --- hjälpare -------------------------------------------------------------------------------------------------

static func _spow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


## Punkt på superellipsen vid vinkeln a (0 = höger sida, PI/2 = överst).
static func _se(a: float, s: Array) -> Vector3:
	var w: float = s[1]
	var cy: float = (float(s[2]) + float(s[3])) * 0.5
	var hh: float = (float(s[3]) - float(s[2])) * 0.5
	var n: float = s[4] if sin(a) >= 0.0 else s[5]
	return Vector3(w * _spow(cos(a), 2.0 / n), cy + hh * _spow(sin(a), 2.0 / n), s[0])


## Vinkeln (höger sida) där superellipsen når höjden y (klämd till under-/översidan).
static func _angle_at(y: float, s: Array) -> float:
	var cy: float = (float(s[2]) + float(s[3])) * 0.5
	var hh: float = (float(s[3]) - float(s[2])) * 0.5
	var t := clampf((y - cy) / hh, -0.999, 0.999)
	var n: float = s[4] if t >= 0.0 else s[5]
	return asin(_spow(t, n * 0.5))


## En ring runt kroppen: lika många punkter i varje snitt, med punkter exakt på FEAT_Y (dörrens och fönstrens
## kanter) på båda sidor. Börjar vid undersidans mitt och går moturs sett bakifrån: höger sida upp, vänster ned.
static func _ring(s: Array) -> Array:
	var angs: Array = [-PI * 0.5]
	for y: float in FEAT_Y:
		angs.append(_angle_at(y, s))
	angs.append(PI * 0.5)
	var right: Array = []
	for k: int in FEAT_N.size():
		var a0: float = angs[k]
		var a1: float = maxf(float(angs[k + 1]), a0)
		for i: int in FEAT_N[k]:
			right.append(lerpf(a0, a1, float(i) / FEAT_N[k]))
	var pts: Array = []
	for a: float in right:
		pts.append(_se(a, s))
	pts.append(_se(PI * 0.5, s))
	for i: int in range(right.size() - 1, 0, -1):
		var p: Vector3 = pts[i]
		pts.append(Vector3(-p.x, p.y, p.z))
	return pts # (sista punkten ansluter till den första)


## Tvärsnitten interpolerade (mjukt) till z-värdena zs.
static func _sections(keys: Array, zs: Array) -> Array:
	var out: Array = []
	for z: float in zs:
		var i := 0
		while i < keys.size() - 2 and z > float(keys[i + 1][0]):
			i += 1
		var a: Array = keys[maxi(i - 1, 0)]
		var b: Array = keys[i]
		var c: Array = keys[i + 1]
		var d: Array = keys[mini(i + 2, keys.size() - 1)]
		var u := clampf((z - float(b[0])) / maxf(float(c[0]) - float(b[0]), 1e-4), 0.0, 1.0)
		var s: Array = [z]
		for k: int in range(1, b.size()):
			var p0 := float(a[k])
			var p1 := float(b[k])
			var p2 := float(c[k])
			var p3 := float(d[k])
			# Catmull-Rom, men aldrig utanför grannarnas intervall (inga bulor)
			var v := 0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u
				+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * u * u * u)
			s.append(clampf(v, minf(p1, p2), maxf(p1, p2)))
		out.append(s)
	return out


static func _zs(z0: float, z1: float, step: float, must: Array) -> Array:
	var zs: Array = []
	var n := maxi(1, ceili((z1 - z0) / step))
	for i: int in n + 1:
		zs.append(lerpf(z0, z1, float(i) / n))
	for z: float in must:
		if z > z0 and z < z1:
			zs.append(z)
	zs.sort()
	var u: Array = []
	for z: float in zs:
		if u.is_empty() or z - float(u[-1]) > 0.004:
			u.append(z)
	return u


## Släta normaler ur rutnätet (rings[k][i]), utåt från mittlinjen.
static func _normals(rings: Array, closed: bool = true) -> Array:
	var out: Array = []
	var nk := rings.size()
	for k: int in nk:
		var r: Array = rings[k]
		var n := r.size()
		var row: Array = []
		var cen := Vector3.ZERO
		for p: Vector3 in r:
			cen += p
		cen /= n
		for i: int in n:
			var ta: Vector3 = (r[(i + 1) % n] as Vector3) - (r[(i - 1 + n) % n] as Vector3) if closed else Vector3.ZERO
			var tb: Vector3 = (rings[mini(k + 1, nk - 1)][i] as Vector3) - (rings[maxi(k - 1, 0)][i] as Vector3)
			var nn := ta.cross(tb)
			if nn.length() < 1e-6:
				nn = (r[i] as Vector3) - cen
				nn.z = 0.0
			nn = nn.normalized()
			var out_dir: Vector3 = (r[i] as Vector3) - cen
			if nn.dot(out_dir) < 0.0:
				nn = -nn
			row.append(nn)
		out.append(row)
	return out


static func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_normal(n)
	st.set_color(Geo.lin(c, 1.0))
	st.set_uv(Vector2(p.z, p.y))
	st.add_vertex(p)


## Fyrhörning med släta normaler (Godot: framsidan medurs sett utifrån).
static func _quad(st: SurfaceTool, p: Array, n: Array, c: Color) -> void:
	var out: Vector3 = (n[0] as Vector3) + (n[1] as Vector3) + (n[2] as Vector3) + (n[3] as Vector3)
	var fn := ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3))
	var order := [0, 1, 2, 0, 2, 3] if fn.dot(out) < 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in order:
		_v(st, p[i], n[i], c)


## Rör längs en polylinje (radie per punkt eller en för alla).
static func _tube(st: SurfaceTool, pts: Array, r: float, sides: int, col: Color, caps: bool = true) -> void:
	var rings: Array = []
	var prev := Vector3.UP
	for k: int in pts.size():
		var t: Vector3 = ((pts[mini(k + 1, pts.size() - 1)] as Vector3) - (pts[maxi(k - 1, 0)] as Vector3)).normalized()
		var u := (prev - t * prev.dot(t))
		if u.length() < 1e-4:
			u = t.cross(Vector3.RIGHT)
		u = u.normalized()
		prev = u
		var v := t.cross(u)
		var ring: Array = []
		for j: int in sides:
			var a := TAU * j / sides
			ring.append((pts[k] as Vector3) + (u * cos(a) + v * sin(a)) * r)
		rings.append(ring)
	var ns := _normals(rings)
	for k: int in rings.size() - 1:
		for j: int in sides:
			var j2 := (j + 1) % sides
			_quad(st, [rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]], [ns[k][j], ns[k][j2], ns[k + 1][j2], ns[k + 1][j]], col)
	if caps:
		for e: int in [0, rings.size() - 1]:
			var c: Vector3 = pts[e]
			var d: Vector3 = ((pts[e] as Vector3) - (pts[1 if e == 0 else e - 1] as Vector3)).normalized()
			for j: int in sides:
				Geo.tri(st, c, rings[e][j], rings[e][(j + 1) % sides], d, col)


## Loft av ringar (samma antal punkter), valfri färg per ruta: col_fn(k, i, mitt) -> Color eller null (hoppa).
static func _skin(st: SurfaceTool, rings: Array, col: Variant, cap0: bool, cap1: bool) -> void:
	var ns := _normals(rings)
	var n: int = (rings[0] as Array).size()
	for k: int in rings.size() - 1:
		for i: int in n:
			var i2 := (i + 1) % n
			var c: Color = col if col is Color else (col as Callable).call(k, i, ((rings[k][i] as Vector3) + (rings[k + 1][i2] as Vector3)) * 0.5)
			_quad(st, [rings[k][i], rings[k][i2], rings[k + 1][i2], rings[k + 1][i]], [ns[k][i], ns[k][i2], ns[k + 1][i2], ns[k + 1][i]], c)
	for e: int in 2:
		if (e == 0 and not cap0) or (e == 1 and not cap1):
			continue
		var r: Array = rings[0 if e == 0 else rings.size() - 1]
		var cen := Vector3.ZERO
		for p: Vector3 in r:
			cen += p
		cen /= n
		var d := Vector3(0, 0, -1 if e == 0 else 1)
		var cc: Color = col if col is Color else PAINT
		for i: int in n:
			Geo.tri(st, cen, r[i], r[(i + 1) % n], d, cc)


# --- kroppen --------------------------------------------------------------------------------------------------

## Var rutan hamnar: "hole" (dörröppningen), "glass", "tint" eller en färg.
static func _where(m: Vector3, zlo: float, zhi: float) -> Variant:
	var x := m.x
	var y := m.y
	var z := m.z
	if x > 0.3 and z > DZ0 and z < DZ1 and y > DOOR_Y0 and y < DOOR_Y1:
		return "hole"
	# cockpitens glas: vindrutan runt nosen och sidorutorna, med mittstolpe, dörrstolpe och tak av plåt
	if z < -1.8 and z > -3.86 and y > 0.27:
		var roof := y > 1.0 and z > -3.05
		var post := (absf(x) < 0.05 and z < -3.0) or (z > -2.56 and z < -2.44) or (z > -3.36 and z < -3.27 and y > 0.3 and absf(x) > 0.6)
		if not roof and not post:
			return "glass"
		return TRIM if post else PAINT
	# kabinens fönster: vänster sida två (som kabinen inifrån), höger sida bakom dörren
	if x < -0.3 and y > 0.27 and y < 0.8 and ((z > -1.5 and z < -1.05) or (z > -0.15 and z < 0.45) or (z > 1.2 and z < 1.95)):
		return "tint"
	# skarvarna: cockpitdörrarnas kanter, kabinen, bakre kroppen
	for sz: float in [-1.82, -2.5, -1.1, 1.08, 1.46, 2.5, 3.4]:
		if zlo < sz and zhi > sz:
			return SEAM
	if y < DOOR_Y0 - 0.01:
		return BELLY
	if y > -0.36 and y < -0.3 and z > -3.5:
		return STRIPE
	return PAINT


static func _body(paint: SurfaceTool, glass: SurfaceTool, tint: SurfaceTool) -> Array:
	var must := [DZ0, DZ1, -1.8, -2.44, -2.56, -3.0, -3.27, -3.36, -1.5, -1.05, -0.15, 0.45, 1.2, 1.95, -3.3]
	for sz: float in [-1.82, -2.5, -1.1, 1.08, 1.46, 2.5, 3.4]:
		must.append(sz - 0.012)
		must.append(sz + 0.012)
	var zs := _zs(-3.98, 4.4, 0.14, must)
	# nosen tätare (den är mest böjd)
	var extra := _zs(-3.98, -3.3, 0.04, [])
	for z: float in extra:
		if not zs.has(z):
			zs.append(z)
	zs.sort()
	var secs := _sections(BODY, zs)
	var rings: Array = []
	for s: Array in secs:
		# randen längs sidan: punkter på y -0,36 och -0,3 behövs inte exakt (den är smal och får följa rutnätet)
		rings.append(_ring(s))
	var ns := _normals(rings)
	var n: int = (rings[0] as Array).size()
	for k: int in rings.size() - 1:
		for i: int in n:
			var i2 := (i + 1) % n
			var p := [rings[k][i], rings[k][i2], rings[k + 1][i2], rings[k + 1][i]]
			var q := [ns[k][i], ns[k][i2], ns[k + 1][i2], ns[k + 1][i]]
			var m: Vector3 = ((p[0] as Vector3) + (p[1] as Vector3) + (p[2] as Vector3) + (p[3] as Vector3)) * 0.25
			var w: Variant = _where(m, float(zs[k]), float(zs[k + 1]))
			if w is String:
				if w == "glass":
					_quad(glass, p, q, Color.WHITE)
				elif w == "tint":
					_quad(tint, p, q, Color.WHITE)
				continue
			_quad(paint, p, q, w)
	# nosspetsen: fläkt till en punkt
	var r0: Array = rings[0]
	var tip: Vector3 = r0[0]
	var cen := Vector3.ZERO
	for pp: Vector3 in r0:
		cen += pp
	cen /= n
	tip = cen + Vector3(0, 0, -0.02)
	for i: int in n:
		Geo.tri(paint, tip, r0[i], r0[(i + 1) % n], Vector3(0, 0, -1), PAINT)
	# bakre änden (stjärtbommen tar vid)
	var rl: Array = rings[-1]
	cen = Vector3.ZERO
	for pp: Vector3 in rl:
		cen += pp
	cen /= n
	for i: int in n:
		Geo.tri(paint, cen, rl[i], rl[(i + 1) % n], Vector3(0, 0, 1), PAINT)
	return [zs, secs, rings, ns]


## Skalets x på höger sida vid höjden y i snittet s.
static func _skin_x(y: float, s: Array) -> float:
	return _se(_angle_at(y, s), s).x


## Dörröppningens smyg: från kabinens dörrstolpar (x 0,97) ut till skalet, tröskeln, överkanten, gummilist.
static func _door_jamb(st: SurfaceTool, body: Array) -> void:
	var s: Array = _sections(BODY, [0.0])[0]
	var xt := _skin_x(DOOR_Y1, s)
	var xb := _skin_x(DOOR_Y0, s)
	Geo.face4(st, Vector3(XR, DOOR_Y1, DZ0), Vector3(xt, DOOR_Y1, DZ0), Vector3(xt, DOOR_Y1, DZ1), Vector3(XR, DOOR_Y1, DZ1), Vector3(1, 2, 0), TRIM)
	Geo.face4(st, Vector3(XR, DOOR_Y0, DZ0), Vector3(xb, DOOR_Y0, DZ0), Vector3(xb, DOOR_Y0, DZ1), Vector3(XR, DOOR_Y0, DZ1), Vector3(1, -2, 0), Color(0.12, 0.12, 0.11))
	for z: float in [DZ0, DZ1]:
		var inside := Vector3(1.05, 0.2, z + (-1.0 if z == DZ0 else 1.0))
		var ys := [DOOR_Y0, -0.2, 0.2, 0.6, DOOR_Y1]
		for k: int in ys.size() - 1:
			var y0: float = ys[k]
			var y1: float = ys[k + 1]
			Geo.face4(st, Vector3(XR, y0, z), Vector3(_skin_x(y0, s), y0, z), Vector3(_skin_x(y1, s), y1, z), Vector3(XR, y1, z), inside, TRIM)
	# tröskelns slitplåt
	Geo.box(st, Vector3((XR + xb) * 0.5, DOOR_Y0 + 0.006, (DZ0 + DZ1) * 0.5), Vector3((xb - XR) * 0.5, 0.006, (DZ1 - DZ0) * 0.5), Color(0.3, 0.31, 0.3))


## Skjutdörren, uppskjuten bakåt utanpå kroppen (följer skalet 5 cm ut), med fönster, handtag och skenor.
static func _sliding_door(paint: SurfaceTool, tint: SurfaceTool, metal: SurfaceTool, body: Array) -> void:
	var z0 := DZ1 + 0.05
	var z1 := z0 + (DZ1 - DZ0) + 0.04
	var zs := _zs(z0, z1, 0.12, [z0 + 0.95, z0 + 1.6])
	var secs := _sections(BODY, zs)
	var ys := [DOOR_Y0 + 0.02, -0.2, 0.05, 0.3, 0.55, 0.8, DOOR_Y1 - 0.02]
	var outer: Array = []
	for s: Array in secs:
		var row: Array = []
		for y: float in ys:
			var a := _angle_at(y, s)
			var p := _se(a, s)
			var nn := Vector3(p.x / float(s[1]), (p.y - (float(s[2]) + float(s[3])) * 0.5) * 0.7, 0).normalized()
			row.append(p + nn * 0.055)
		outer.append(row)
	for k: int in zs.size() - 1:
		for j: int in ys.size() - 1:
			var p := [outer[k][j], outer[k][j + 1], outer[k + 1][j + 1], outer[k + 1][j]]
			var nn: Vector3 = ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[3] as Vector3) - (p[0] as Vector3)).normalized()
			if nn.x < 0.0:
				nn = -nn
			var m: Vector3 = ((p[0] as Vector3) + (p[2] as Vector3)) * 0.5
			var win := m.y > 0.3 and m.y < 0.8 and m.z > z0 + 0.95 and m.z < z0 + 1.6
			var nq := [nn, nn, nn, nn]
			if win:
				_quad(tint, p, nq, Color.WHITE)
			else:
				_quad(paint, p, nq, PAINT)
	# kanterna (dörrbladets tjocklek mot skalet)
	for e: int in [0, zs.size() - 1]:
		for j: int in ys.size() - 1:
			var a: Vector3 = outer[e][j]
			var b: Vector3 = outer[e][j + 1]
			Geo.face4(paint, a, b, b - Vector3(0.05, 0, 0), a - Vector3(0.05, 0, 0), a + Vector3(-0.2, 0, 0.3 if e == 0 else -0.3), TRIM)
	# handtaget och skenorna över och under öppningen
	var hs: Array = _sections(BODY, [z0 + 0.15])[0]
	var hx := _skin_x(0.2, hs) + 0.075
	Geo.box(metal, Vector3(hx, 0.2, z0 + 0.15), Vector3(0.012, 0.018, 0.08), METAL)
	var s0: Array = _sections(BODY, [0.0])[0]
	for y: float in [DOOR_Y1 + 0.03, DOOR_Y0 - 0.03]:
		var x := _skin_x(y, s0) + 0.02
		_tube(metal, [Vector3(x, y, DZ0 + 0.1), Vector3(x, y, z1 + 0.05)], 0.018, 6, DARKM)


# --- motorkåpan, bommen, stjärten -----------------------------------------------------------------------------

static func _cowl(st: SurfaceTool) -> void:
	var zs := _zs(-1.35, 4.45, 0.15, [-0.2, 0.35, 2.55, 2.68])
	var secs := _sections(COWL, zs)
	var rings: Array = []
	for s: Array in secs:
		var r: Array = []
		for i: int in 40:
			var a := -PI * 0.5 + TAU * i / 40.0
			r.append(_se(a, s))
		rings.append(r)
	_skin(st, rings, func(k: int, _i: int, m: Vector3) -> Color:
		# luftintagen: mörka galler på sidorna fram
		if absf(m.x) > 0.35 and m.y > 1.2 and m.y < 1.48 and m.z > -0.75 and m.z < -0.05:
			return Color(0.02, 0.02, 0.022) if int((m.y - 1.2) / 0.035) % 2 == 0 else Color(0.06, 0.06, 0.065)
		var zl: float = zs[k]
		var zh: float = zs[k + 1]
		if (zl < 0.35 and zh > 0.35) or (zl < 2.6 and zh > 2.6) or (absf(m.x) < 0.02 and m.y > 1.6):
			return SEAM
		return PAINT, true, true)
	# rotormastens kåpa under navet
	Geo.cylinder(st, Vector3(0, 1.55, 0.1), Vector3(0, 1.76, 0.1), 0.2, 16, Color(0.11, 0.115, 0.12))
	Geo.cylinder(st, Vector3(0, 1.76, 0.1), Vector3(0, 1.8, 0.1), 0.15, 16, DARKM)


static func _boom(st: SurfaceTool) -> void:
	var keys: Array = []
	for b: Array in BOOM:
		keys.append([b[0], b[1], float(b[2]) - float(b[1]), float(b[2]) + float(b[1]), 2.0, 2.0])
	var zs := _zs(4.0, 8.6, 0.25, [])
	var secs := _sections(keys, zs)
	var rings: Array = []
	for s: Array in secs:
		var r: Array = []
		for i: int in 20:
			r.append(_se(-PI * 0.5 + TAU * i / 20.0, s))
		rings.append(r)
	_skin(st, rings, func(k: int, _i: int, _m: Vector3) -> Color:
		return SEAM if k == 5 or k == 12 else PAINT, false, false)


## Fenestronen: höljet runt kanalen (en ring med rundad läpp), fläkten och statorerna inuti.
static func _fenestron(st: SurfaceTool, metal: SurfaceTool) -> void:
	var seg := 36
	var prof := [] # tvärsnittets punkter (radie, x): kanalens vägg, läpparna, höljets sidor
	for i: int in 14:
		var a := TAU * i / 14.0
		var rr := (FEN_R + FEN_RO) * 0.5 + (FEN_RO - FEN_R) * 0.5 * _spow(cos(a), 0.55)
		prof.append(Vector2(rr, 0.15 * _spow(sin(a), 0.5)))
	var rings: Array = []
	for i: int in seg + 1:
		var a := TAU * i / seg
		var dir := Vector3(0, cos(a), sin(a))
		# höljet är längre bakåt-nedåt (droppform) än framåt
		var stretch := 1.0 + 0.18 * maxf(0.0, sin(a))
		var r: Array = []
		for p: Vector2 in prof:
			var rad: float = p.x if p.x <= FEN_R + 0.02 else FEN_R + (p.x - FEN_R) * stretch
			r.append(FEN_C + dir * rad + Vector3(p.y, 0, 0))
		rings.append(r)
	# (ringen runt: rutnätet är [vinkel][profil], slutet i profilen)
	var ns := _normals(rings)
	for k: int in seg:
		for j: int in prof.size():
			var j2 := (j + 1) % prof.size()
			var p := [rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]]
			var m: Vector3 = ((p[0] as Vector3) + (p[2] as Vector3)) * 0.5
			var inner := (m - FEN_C - Vector3(m.x, 0, 0)).length() < FEN_R + 0.04
			var nq := []
			for q: Vector3 in p:
				var radial := Vector3(0, q.y - FEN_C.y, q.z - FEN_C.z)
				var side := Vector3(signf(q.x) * 1.0, 0, 0)
				var rl := radial.length()
				var nn: Vector3
				if rl < FEN_R + 0.03:
					nn = -radial.normalized() * 0.8 + side * 0.2
				else:
					nn = radial.normalized() * 0.35 + side * 0.9
				nq.append(nn.normalized())
			_quad(st, p, nq, Color(0.05, 0.05, 0.055) if inner else PAINT)
	# fläkten: nav och tio blad (ojämnt delade som på riktigt), statorerna bakom
	Geo.cylinder(metal, FEN_C + Vector3(-0.08, 0, 0), FEN_C + Vector3(0.06, 0, 0), 0.09, 14, DARKM)
	for i: int in 10:
		var a := TAU * i / 10.0 + 0.11 * sin(i * 2.3)
		var dir := Vector3(0, cos(a), sin(a))
		var b := Basis(Vector3.RIGHT, a) * Basis(Vector3(0, 1, 0), 0.4)
		Geo.box(metal, FEN_C + dir * 0.225 + Vector3(-0.02, 0, 0), Vector3(0.006, 0.135, 0.03), Color(0.14, 0.14, 0.15), b)
	for i: int in 3:
		var a := PI * 0.15 + TAU * i / 3.0
		var dir := Vector3(0, cos(a), sin(a))
		Geo.box(metal, FEN_C + dir * 0.225 + Vector3(0.07, 0, 0), Vector3(0.008, 0.14, 0.02), DARKM, Basis(Vector3.RIGHT, a))


## Tunn profil (vingsnitt) i planet: framkant, tjocklek, korda; punkter runt profilen.
static func _airfoil(chord: float, thick: float, n: int) -> Array:
	var pts: Array = []
	for i: int in n:
		var a := TAU * i / n
		var u := 0.5 - 0.5 * cos(a)          # 0 framkant, 1 bakkant
		var t := thick * 2.6 * sqrt(maxf(u, 0.0)) * (1.0 - u) * (1.0 if sin(a) >= 0.0 else -1.0)
		pts.append(Vector2(u * chord, t))
	return pts


## Fenan över fenestronen (bakåtsvept), lite tjockare nertill.
static func _fin(st: SurfaceTool) -> void:
	var rings: Array = []
	var levels := [[FEN_C.y + 0.42, 8.55, 1.05, 0.13], [FEN_C.y + 0.75, 8.95, 0.78, 0.1], [FEN_C.y + 1.15, 9.35, 0.5, 0.07]]
	for lv: Array in levels:
		var r: Array = []
		for p: Vector2 in _airfoil(lv[2], lv[3], 16):
			r.append(Vector3(p.y, lv[0], float(lv[1]) + p.x))
		rings.append(r)
	_skin(st, rings, PAINT, false, true)
	# en liten fena under (skyddar fenestronen vid landning)
	var low: Array = []
	for lv: Array in [[FEN_C.y - 0.5, 8.9, 0.55, 0.06], [FEN_C.y - 0.78, 9.15, 0.32, 0.04]]:
		var r2: Array = []
		for p: Vector2 in _airfoil(lv[2], lv[3], 12):
			r2.append(Vector3(p.y, lv[0], float(lv[1]) + p.x))
		low.append(r2)
	_skin(st, low, PAINT, true, true)


## Stabilisatorn tvärs bommen med ändplattor; lanternorna på ändplattorna (röd vänster, grön höger).
static func _stabilizer(st: SurfaceTool, glow: SurfaceTool) -> void:
	var z := 7.35
	var y := 0.98
	var rings: Array = []
	for x: float in [-1.05, -0.2, 0.2, 1.05]:
		var r: Array = []
		var ch := 0.42 if absf(x) < 0.5 else 0.36
		for p: Vector2 in _airfoil(ch, 0.035, 14):
			r.append(Vector3(x, y + p.y, z - 0.05 + p.x))
		rings.append(r)
	_skin(st, rings, PAINT, true, true)
	for sx: float in [-1.0, 1.0]:
		var plate: Array = []
		for lv: Array in [[y - 0.22, z - 0.02, 0.36], [y + 0.3, z + 0.08, 0.3]]:
			var r: Array = []
			for p: Vector2 in _airfoil(lv[2], 0.03, 12):
				r.append(Vector3(1.07 * sx + p.y, lv[0], float(lv[1]) + p.x))
			plate.append(r)
		_skin(st, plate, PAINT, true, true)
		_sphere(glow, Vector3(1.11 * sx, y + 0.02, z + 0.05), 0.03, Color(0.1, 1.0, 0.35) if sx > 0.0 else Color(1.0, 0.12, 0.08))


static func _sphere(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var rings: Array = []
	for k: int in 7:
		var la := -PI * 0.5 + PI * k / 6.0
		var ring: Array = []
		for j: int in 10:
			var a := TAU * j / 10.0
			ring.append(c + Vector3(cos(la) * cos(a), sin(la), cos(la) * sin(a)) * r)
		rings.append(ring)
	for k: int in 6:
		for j: int in 10:
			var j2 := (j + 1) % 10
			var p := [rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]]
			var nq := []
			for q: Vector3 in p:
				nq.append((q - c).normalized())
			_quad(st, p, nq, col)


# --- mederna och detaljerna -----------------------------------------------------------------------------------

static func _skids(metal: SurfaceTool, paint: SurfaceTool) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := 1.1 * sx
		# framänden böjd uppåt, bakänden rak
		var arc: Array = []
		for i: int in 7:
			var a := PI * 0.5 * i / 6.0          # 0: nere, PI/2: uppe i fronten
			arc.append(Vector3(x, -1.15 + 0.2 * (1.0 - cos(a)), -2.0 - 0.2 * sin(a)))
		arc.reverse()
		arc.append(Vector3(x, -1.15, 1.55))
		_tube(metal, arc, 0.04, 10, Color(0.2, 0.2, 0.21))
		# slitskor under mederna
		for zz: float in [-1.35, 0.55]:
			Geo.box(metal, Vector3(x, -1.18, zz), Vector3(0.03, 0.012, 0.22), DARKM)
	# tvärrören: bågar från meden upp under kroppen och ned till den andra meden
	for z: float in [-1.35, 0.55]:
		var arch: Array = []
		for i: int in 17:
			var t := -1.0 + 2.0 * i / 16.0
			var ax := absf(t)
			var y := -1.15 + 0.48 * (1.0 - pow(ax, 3.0))
			var xx := 1.1 * signf(t) * (0.55 * ax + 0.45 * pow(ax, 0.6))
			arch.append(Vector3(xx, minf(y, -0.69), z))
		_tube(metal, arch, 0.045, 10, Color(0.2, 0.2, 0.21), false)
		# fästena mot buken
		for sx: float in [-0.62, 0.62]:
			Geo.box(paint, Vector3(sx, -0.67, z), Vector3(0.09, 0.03, 0.08), Color(0.09, 0.09, 0.1))
	# fotsteget vid dörren (höger mede)
	Geo.box(metal, Vector3(1.0, -0.92, -0.1), Vector3(0.14, 0.012, 0.18), Color(0.3, 0.31, 0.3))
	_tube(metal, [Vector3(1.08, -1.13, -0.22), Vector3(1.0, -0.92, -0.22)], 0.015, 6, DARKM)
	_tube(metal, [Vector3(1.08, -1.13, 0.02), Vector3(1.0, -0.92, 0.02)], 0.015, 6, DARKM)


static func _details(paint: SurfaceTool, metal: SurfaceTool, glow: SurfaceTool) -> void:
	# avgasrören bak på kåpan, snett uppåt-utåt
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(0.36 * sx, 1.38, 2.35)
		var b := Vector3(0.5 * sx, 1.46, 2.75)
		Geo.cylinder(metal, a, b, 0.09, 14, Color(0.1, 0.095, 0.09), false)
		Geo.cylinder(metal, b - (b - a).normalized() * 0.02, b, 0.075, 14, Color(0.02, 0.02, 0.02))
	# strålkastarhuset under nosen (ljuset sitter i (0, -0,7, -3,0))
	Geo.cylinder(paint, Vector3(0, -0.6, -3.0), Vector3(0, -0.66, -3.0), 0.16, 16, DARKM)
	var lens_c := Vector3(0, -0.68, -3.0)
	for i: int in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		Geo.tri(metal, lens_c + Vector3(0, -0.02, 0), lens_c + Vector3(cos(a) * 0.13, 0, sin(a) * 0.13), lens_c + Vector3(cos(b) * 0.13, 0, sin(b) * 0.13), Vector3.DOWN, Color(0.55, 0.55, 0.5))
	# vajerkniven och antenner
	_tube(metal, [Vector3(0, 1.0, -3.15), Vector3(0, 1.32, -2.75)], 0.012, 5, DARKM)
	Geo.box(paint, Vector3(0, -0.69, -1.9), Vector3(0.008, 0.05, 0.12), DARKM, Basis(Vector3.RIGHT, 0.3))
	Geo.box(paint, Vector3(0, 1.335, 3.6), Vector3(0.006, 0.08, 0.1), DARKM, Basis(Vector3.RIGHT, -0.35))
	# pitotrör vid nosen
	for sx: float in [-1.0, 1.0]:
		_tube(metal, [Vector3(0.28 * sx, 0.1, -3.82), Vector3(0.28 * sx, 0.1, -4.02)], 0.008, 5, METAL)
	# antikollisionsljuset på kåpans bakre del (röd kupa) och undertill; strobe vit på fenan
	_sphere(glow, Vector3(0, 1.66, 2.2), 0.045, Color(0.8, 0.08, 0.05))
	_sphere(glow, Vector3(0, -0.68, 0.9), 0.04, Color(0.8, 0.08, 0.05))
	_sphere(glow, Vector3(0, FEN_C.y + 1.17, 9.75), 0.03, Color(0.9, 0.92, 1.0))
	# registreringen: ljusa tecken på stjärtbommen (enkla block, läses som text på avstånd)
	for sx: float in [-1.0, 1.0]:
		for k: int in 5:
			var zc := 5.0 + k * 0.2
			var r := 0.25 - (zc - 4.0) * 0.045
			Geo.box(paint, Vector3(sx * (r + 0.004), 0.86 + (zc - 4.0) * 0.05, zc), Vector3(0.003, 0.07, 0.06 if k != 1 else 0.035), Color(0.55, 0.56, 0.54))


## Huvudrotorn: nav (stjärnplatta, bladfästen, huv) och fyra avsmalnande blad med lite hängning; den
## genomskinliga skivan är rörelseoskärpan.
static func _rotor(rotor: Node3D) -> void:
	var st := Geo.begin()
	var bl := Geo.begin()
	Geo.cylinder(st, Vector3(0, -0.05, 0), Vector3(0, 0.05, 0), 0.24, 20, Color(0.12, 0.12, 0.13))
	var dome: Array = []
	for k: int in 5:
		var la := PI * 0.5 * k / 4.0
		var ring: Array = []
		for j: int in 16:
			var a := TAU * j / 16.0
			ring.append(Vector3(cos(la) * cos(a) * 0.16, 0.05 + sin(la) * 0.12, cos(la) * sin(a) * 0.16))
		dome.append(ring)
	_skin(st, dome, DARKM, false, true)
	for b: int in 4:
		var yaw := TAU * b / 4.0
		var rb := Basis(Vector3.UP, yaw)
		Geo.box(st, rb * Vector3(0.38, 0, 0), Vector3(0.16, 0.035, 0.06), METAL, rb)
		var rings: Array = []
		for st_i: int in 7:
			var t := float(st_i) / 6.0
			var r := lerpf(0.5, 5.55, t)
			var ch := lerpf(0.34, 0.28, t) * (0.6 if st_i == 6 else 1.0)
			var y := -0.09 * t * t
			var twist := lerpf(0.12, -0.02, t)
			var ring: Array = []
			for p: Vector2 in _airfoil(ch, 0.022, 10):
				var q := Vector3(r, y + p.y * cos(twist) + (p.x - ch * 0.3) * sin(twist), (p.x - ch * 0.3) * cos(twist) - p.y * sin(twist))
				ring.append(rb * q)
			rings.append(ring)
		_skin(bl, rings, Color(0.06, 0.06, 0.065), true, true)
	var mesh := ArrayMesh.new()
	var hm := StandardMaterial3D.new()
	hm.vertex_color_use_as_albedo = true
	hm.roughness = 0.4
	hm.metallic = 0.6
	Geo.commit(st, mesh, hm, "nav")
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.albedo_color = Color(1, 1, 1, 0.5)   # (bladen snurrar fort: halvgenomskinliga)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.roughness = 0.5
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	Geo.commit(bl, mesh, bm, "blad")
	var mi := MeshInstance3D.new()
	mi.name = "Rotorblad"
	mi.mesh = mesh
	rotor.add_child(mi)
	var disc := MeshInstance3D.new()
	disc.name = "Rotorskiva"
	var cm := CylinderMesh.new()
	cm.top_radius = 5.6
	cm.bottom_radius = 5.6
	cm.height = 0.01
	cm.radial_segments = 48
	cm.rings = 1
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.05, 0.05, 0.05, 0.13)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = -0.04
	rotor.add_child(disc)
