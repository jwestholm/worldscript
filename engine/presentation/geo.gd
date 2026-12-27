extends RefCounted
## Allmänna geometrihjälpare för procedurella meshar (SurfaceTool).
## Färger anges i sRGB och lagras linjärt i vertexfärg; alfa = fladdermask (1 = blad/barr).
## Godot: framsidor är medurs sett framifrån.

const Rng = preload("res://engine/core/rng.gd")


static func stream(seed_value: int) -> Rng.Stream:
	return Rng.Stream.new(seed_value)


static func lin(c: Color, a: float) -> Color:
	var l := c.srgb_to_linear()
	l.a = a
	return l


static func vert(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, mask: float) -> void:
	st.set_normal(n)
	st.set_color(lin(c, mask))
	st.set_uv(Vector2(p.x + p.z, p.y))
	st.add_vertex(p)


## Rör längs en polylinje. cols[ring][sida] i sRGB.
static func tube(st: SurfaceTool, pts: Array, radii: Array, sides: int, cols: Array, mask: float) -> void:
	var count := pts.size()
	var rings: Array = []
	var normals: Array = []
	var u := Vector3.ZERO
	for k in count:
		var d: Vector3
		if k == 0:
			d = (pts[1] as Vector3) - (pts[0] as Vector3)
		elif k == count - 1:
			d = (pts[k] as Vector3) - (pts[k - 1] as Vector3)
		else:
			d = (pts[k + 1] as Vector3) - (pts[k - 1] as Vector3)
		d = d.normalized()
		if k == 0:
			var ref := Vector3.RIGHT if absf(d.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
			u = (ref - d * ref.dot(d)).normalized()
		else:
			u = (u - d * u.dot(d)).normalized()
		var v := u.cross(d)
		var ring: Array = []
		var nr: Array = []
		var rad: float = radii[k]
		for j in sides:
			var a := TAU * float(j) / float(sides)
			var n := u * cos(a) + v * sin(a)
			ring.append((pts[k] as Vector3) + n * rad)
			nr.append(n)
		rings.append(ring)
		normals.append(nr)
	for k in count - 1:
		strip(st, rings[k], normals[k], cols[k], rings[k + 1], normals[k + 1], cols[k + 1], mask)


## Band mellan två ringar (A = "nedre", B = "övre"), framsidan utåt.
static func strip(st: SurfaceTool, ra: Array, na: Array, ca: Array, rb: Array, nb: Array, cb: Array, mask: float) -> void:
	var sides := ra.size()
	for j in sides:
		var j2 := (j + 1) % sides
		vert(st, ra[j], na[j], ca[j], mask)
		vert(st, ra[j2], na[j2], ca[j2], mask)
		vert(st, rb[j2], nb[j2], cb[j2], mask)
		vert(st, ra[j], na[j], ca[j], mask)
		vert(st, rb[j2], nb[j2], cb[j2], mask)
		vert(st, rb[j], nb[j], cb[j], mask)


## Topp-fan: ring -> pol ovanför.
static func cap_top(st: SurfaceTool, ra: Array, na: Array, ca: Array, pole: Vector3, pn: Vector3, pc: Color, mask: float) -> void:
	var sides := ra.size()
	for j in sides:
		var j2 := (j + 1) % sides
		vert(st, ra[j], na[j], ca[j], mask)
		vert(st, ra[j2], na[j2], ca[j2], mask)
		vert(st, pole, pn, pc, mask)


## Botten-fan: pol nedanför -> ring.
static func cap_bottom(st: SurfaceTool, pole: Vector3, pn: Vector3, pc: Color, rb: Array, nb: Array, cb: Array, mask: float) -> void:
	var sides := rb.size()
	for j in sides:
		var j2 := (j + 1) % sides
		vert(st, pole, pn, pc, mask)
		vert(st, rb[j2], nb[j2], cb[j2], mask)
		vert(st, rb[j], nb[j], cb[j], mask)


## Knölig klump (lövklump, sten, buske). color_fn(normal) -> sRGB-färg.
static func blob(st: SurfaceTool, c: Vector3, radius: float, squash: float, r: Rng.Stream, color_fn: Callable, mask: float, lat: int = 4, seg: int = 7, jitter: float = 1.0) -> void:
	var rings: Array = []
	var norms: Array = []
	var cols: Array = []
	for i in lat:
		var phi := PI * (float(i + 1) / float(lat + 1)) - PI / 2.0
		var ring: Array = []
		var nr: Array = []
		var cr: Array = []
		for j in seg:
			var a := TAU * float(j) / float(seg) + float(i) * 0.4
			var dir := Vector3(cos(phi) * cos(a), sin(phi), cos(phi) * sin(a))
			var rr := radius * lerpf(1.0, r.rng(0.78, 1.12), jitter)
			ring.append(c + Vector3(dir.x * rr, dir.y * rr * squash, dir.z * rr))
			nr.append(dir)
			cr.append(color_fn.call(dir))
		rings.append(ring)
		norms.append(nr)
		cols.append(cr)
	var bot := c + Vector3(0, -radius * squash * 0.9, 0)
	var top := c + Vector3(0, radius * squash * r.rng(0.9, 1.1), 0)
	cap_bottom(st, bot, Vector3.DOWN, color_fn.call(Vector3.DOWN), rings[0], norms[0], cols[0], mask)
	for i in lat - 1:
		strip(st, rings[i], norms[i], cols[i], rings[i + 1], norms[i + 1], cols[i + 1], mask)
	cap_top(st, rings[lat - 1], norms[lat - 1], cols[lat - 1], top, Vector3.UP, color_fn.call(Vector3.UP), mask)


static func finish(wood: SurfaceTool, wood_n: int, leaf: SurfaceTool, leaf_n: int, cards: SurfaceTool = null, card_n: int = 0) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if wood_n > 0:
		wood.commit(mesh)
	if leaf_n > 0:
		leaf.commit(mesh)
	if cards != null and card_n > 0:
		cards.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "cards")
	return mesh


## Ett bladkort: fyrhörning runt p med halvaxlar hx (u) och hy (v, v=0 i yttre änden).
static func card(st: SurfaceTool, p: Vector3, hx: Vector3, hy: Vector3, n: Vector3, c: Color, mask: float) -> void:
	var col := lin(c, mask)
	var q := [[p - hx - hy, Vector2(0, 1)], [p + hx - hy, Vector2(1, 1)], [p + hx + hy, Vector2(1, 0)],
		[p - hx - hy, Vector2(0, 1)], [p + hx + hy, Vector2(1, 0)], [p - hx + hy, Vector2(0, 0)]]
	for e in q:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(e[1])
		st.add_vertex(e[0])


## Kort mellan kant a (v = v0) och kant b (v = v1).
static func card_quad(st: SurfaceTool, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, v0: float, v1: float, n: Vector3, c: Color, mask: float) -> void:
	var col := lin(c, mask)
	var q := [[a0, Vector2(0, v0)], [a1, Vector2(1, v0)], [b1, Vector2(1, v1)],
		[a0, Vector2(0, v0)], [b1, Vector2(1, v1)], [b0, Vector2(0, v1)]]
	for e in q:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(e[1])
		st.add_vertex(e[0])


static func cards_mesh(st: SurfaceTool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	mesh.surface_set_name(0, "cards")
	return mesh




## Låda: centrum c, halva mått h, rotation b. Platta sidor (egen normal per sida).
static func box(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, b: Basis = Basis(), uv_scale: float = 0.0) -> void:
	var bx := b.x * h.x
	var by := b.y * h.y
	var bz := b.z * h.z
	quad(st, c + bx, -bz, by, col, uv_scale)
	quad(st, c - bx, bz, by, col, uv_scale)
	quad(st, c + bz, bx, by, col, uv_scale)
	quad(st, c - bz, -bx, by, col, uv_scale)
	quad(st, c + by, bz, bx, col, uv_scale)
	quad(st, c - by, bx, bz, col, uv_scale)


## Fyrhörning runt c med halvaxlar u och v; framsidans normal = u x v.
## uv_scale > 0 ger världs-UV (meter * uv_scale), annars 0..1.
## Ljusgloria som egen yta i meshen: en quad per punkt (alla hörn i punkten, UV -1..1, färg) för
## shaders/light_halo.gdshader, som vänder den mot kameran. points = [[Vector3, Color], ...].
static func halo_surface(mesh: ArrayMesh, points: Array, mat: Material, sname: String = "halo") -> void:
	var gs := SurfaceTool.new()
	gs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pc in points:
		for k in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			gs.set_uv(Vector2(k[0], k[1]))
			gs.set_color(pc[1])
			gs.set_normal(Vector3.UP)
			gs.add_vertex(pc[0])
	gs.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	mesh.surface_set_name(mesh.get_surface_count() - 1, sname)


static func quad(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, col: Color, uv_scale: float = 0.0) -> void:
	var n := u.cross(v).normalized()
	var p0 := c - u - v
	var p1 := c + u - v
	var p2 := c + u + v
	var p3 := c - u + v
	var lu := u.length() * 2.0 * uv_scale if uv_scale > 0.0 else 1.0
	var lv := v.length() * 2.0 * uv_scale if uv_scale > 0.0 else 1.0
	var uv := [Vector2(0, lv), Vector2(lu, lv), Vector2(lu, 0), Vector2(0, 0)]
	var pts := [p0, p1, p2, p3]
	var lc := col.srgb_to_linear()
	lc.a = col.a
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_normal(n)
		st.set_color(lc)
		st.set_uv(uv[i])
		st.add_vertex(pts[i])


## Triangel med framsida mot n (vänder ordningen vid behov).
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, uv_scale: float = 0.0) -> void:
	var lc := col.srgb_to_linear()
	lc.a = col.a
	var pts := [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var bt := n.cross(t)
	for p in pts:
		st.set_normal(n)
		st.set_color(lc)
		st.set_uv(Vector2((p as Vector3).dot(t), (p as Vector3).dot(bt)) * (uv_scale if uv_scale > 0.0 else 1.0))
		st.add_vertex(p)


static func commit(st: SurfaceTool, mesh: ArrayMesh, mat: Material, name: String = "") -> void:
	# ett tomt verktyg lägger inte till någon yta: då får materialet inte hamna på föregående yta
	var before := mesh.get_surface_count()
	st.commit(mesh)
	var i := mesh.get_surface_count() - 1
	if i >= before:
		mesh.surface_set_material(i, mat)
		if name != "":
			mesh.surface_set_name(i, name)


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Godtycklig fyrhörning (a, b, c, d i ordning runt kanten); framsidan vänds bort från inside.
static func face4(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, col: Color, uv_scale: float = 0.0) -> void:
	var n := (b - a).cross(d - a).normalized()
	var mid := (a + b + c + d) * 0.25
	if n.dot(mid - inside) < 0.0:
		n = -n
	tri(st, a, b, c, n, col, uv_scale)
	tri(st, a, c, d, n, col, uv_scale)


## Sexsidig kropp ur 8 hörn: bottenvarv b[4] och toppvarv t[4] i samma ordning.
static func hull(st: SurfaceTool, b: Array, t: Array, col: Color, uv_scale: float = 0.0) -> void:
	var ctr := Vector3.ZERO
	for p in b + t:
		ctr += p
	ctr /= 8.0
	face4(st, b[0], b[1], b[2], b[3], ctr, col, uv_scale)
	face4(st, t[0], t[1], t[2], t[3], ctr, col, uv_scale)
	for i in 4:
		var j := (i + 1) % 4
		face4(st, b[i], b[j], t[j], t[i], ctr, col, uv_scale)


## Cylinder längs axeln a -> b.
static func cylinder(st: SurfaceTool, a: Vector3, b: Vector3, r: float, sides: int, col: Color, caps: bool = true) -> void:
	var d := (b - a).normalized()
	var ref := Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var u := d.cross(ref).normalized()
	var v := u.cross(d)
	var ra: Array = []
	var rb: Array = []
	var nr: Array = []
	var cs: Array = []
	for j in sides:
		var ang := TAU * float(j) / float(sides)
		var n := u * cos(ang) + v * sin(ang)
		ra.append(a + n * r)
		rb.append(b + n * r)
		nr.append(n)
		cs.append(col)
	strip(st, ra, nr, cs, rb, nr, cs, col.a)
	if caps:
		cap_top(st, rb, nr.map(func(_x): return d), cs, b, d, col, col.a)
		cap_bottom(st, a, -d, col, ra, nr.map(func(_x): return -d), cs, col.a)


## Skapar en tom bild att rita texturer i.
static func image(n: int, fill: Color) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	return img


static func to_texture(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Rundad rektangel i XY-planet (vid z), medsols från +X nedåt. -> [punkter, normaler]
static func rounded_ring(z: float, hw: float, y0: float, y1: float, r: float, seg: int) -> Array:
	r = minf(r, minf(hw, (y1 - y0) * 0.5) - 0.001)
	var cy := (y0 + y1) * 0.5
	var hh := (y1 - y0) * 0.5
	var pts: Array = []
	var nrm: Array = []
	# hörn: höger-ned, vänster-ned, vänster-upp, höger-upp (vinkel räknas från +X mot -Y)
	var corners := [Vector2(hw - r, -hh + r), Vector2(-hw + r, -hh + r), Vector2(-hw + r, hh - r), Vector2(hw - r, hh - r)]
	for c in 4:
		for k in seg + 1:
			var a := (float(c) + float(k) / float(seg)) * PI * 0.5
			var n := Vector2(cos(a), -sin(a))
			var q: Vector2 = corners[c] + n * r
			pts.append(Vector3(q.x, cy + q.y, z))
			nrm.append(Vector3(n.x, n.y, 0))
	return [pts, nrm]


## Kropp ur tvärsnitt längs +Z: sections = [[z, halv bredd, y0, y1, hörnradie], ...].
static func loft(st: SurfaceTool, sections: Array, col: Color, seg: int = 3, caps: bool = true) -> void:
	var rings: Array = []
	for s in sections:
		rings.append(rounded_ring(s[0], s[1], s[2], s[3], s[4], seg))
	var cols: Array = []
	for i in (rings[0][0] as Array).size():
		cols.append(col)
	for k in rings.size() - 1:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		# normal lutar efter hur profilen smalnar av
		var dz: float = sections[k + 1][0] - sections[k][0]
		var na: Array = []
		var nb: Array = []
		for i in (a[0] as Array).size():
			var dp: Vector3 = (b[0][i] as Vector3) - (a[0][i] as Vector3)
			var n0: Vector3 = a[1][i]
			var tilt := -Vector2(dp.x, dp.y).dot(Vector2(n0.x, n0.y)) / maxf(absf(dz), 0.01)
			na.append((n0 + Vector3(0, 0, tilt)).normalized())
			nb.append((n0 + Vector3(0, 0, tilt)).normalized())
		strip(st, a[0], na, cols, b[0], nb, cols, col.a)
	if caps:
		var last: Array = rings[rings.size() - 1]
		var first: Array = rings[0]
		var sl: Array = sections[sections.size() - 1]
		var sf: Array = sections[0]
		var cl := Vector3(0, (float(sl[2]) + float(sl[3])) * 0.5, sl[0])
		var cf := Vector3(0, (float(sf[2]) + float(sf[3])) * 0.5, sf[0])
		cap_top(st, last[0], (last[0] as Array).map(func(_x): return Vector3.FORWARD * -1.0), cols, cl, Vector3(0, 0, 1), col, col.a)
		cap_bottom(st, cf, Vector3(0, 0, -1), col, first[0], (first[0] as Array).map(func(_x): return Vector3(0, 0, -1)), cols, col.a)


## Bygger detaljnivåer för en tung mesh. Godot väljer nivå efter skärmstorlek.
## Full detaljgrad, egna vertexkanaler och ytornas material behålls.
static func with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var tris := 0
	for si: int in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		tris += ((idx as PackedInt32Array).size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	if tris < 1000:
		return mesh
	var im := ImporterMesh.new()
	for si: int in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		if arr[Mesh.ARRAY_INDEX] == null:
			# LOD kräver index: bygg ett rakt index
			var nv := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var ix := PackedInt32Array()
			ix.resize(nv)
			for i: int in nv:
				ix[i] = i
			arr[Mesh.ARRAY_INDEX] = ix
		# behåll egna kanalers format (CUSTOM0-3) och flaggorna, inte vilka fält som finns (det ger arr)
		var keep := 0xFFFF0000
		for ci: int in 4:
			keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM_BASE + ci * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
		im.add_surface(mesh.surface_get_primitive_type(si), arr, [], {}, mesh.surface_get_material(si), mesh.surface_get_name(si), mesh.surface_get_format(si) & keep)
	im.generate_lods(25.0, 60.0, [])
	var out: ArrayMesh = im.get_mesh()
	return out
