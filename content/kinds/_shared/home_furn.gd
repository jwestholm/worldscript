extends RefCounted
## Gemensamt för det moderna hemmets möbler (PANG!: home_*): rundade lådor som slutna kroppar,
## rena material utan åldring och ett namngivet ytverktyg per brottmaterial (docs/breakable-kinds.md).
## Lokalt: origo på golvet mitt under föremålet, +z = framsidan (ut i rummet), -z = väggen, y = upp.
## Färger anges i sRGB och lagras linjärt.

const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const MAT_SHADER = preload("res://content/kinds/_shared/home_mat.gdshader")
const GLASS_SHADER = preload("res://content/kinds/_shared/home_glass.gdshader")

## Ytans utseende: [shader-läge, råhet, metall, klarlack, specular]. Nyckeln är ett utseende, inte ett ytnamn:
## samma utseende kan användas i flera ytor och tvärtom (en vit lackad skiva är "board" med "lacquer").
const LOOKS := {
	"lacquer": [0, 0.22, 0.0, 0.6, 0.5],
	"satin": [0, 0.42, 0.0, 0.15, 0.5],
	"matt": [0, 0.7, 0.0, 0.0, 0.4],
	"plastic": [0, 0.38, 0.0, 0.0, 0.5],
	"plastic_gloss": [0, 0.12, 0.0, 0.5, 0.5],
	"plastic_matt": [0, 0.62, 0.0, 0.0, 0.4],
	"metal": [3, 0.32, 0.9, 0.0, 0.5],
	"metal_black": [0, 0.45, 0.6, 0.0, 0.5],
	"chrome": [0, 0.08, 1.0, 0.0, 0.5],
	"oak": [1, 0.55, 0.0, 0.1, 0.45],
	"fabric": [2, 0.95, 0.0, 0.0, 0.15],
	"paper": [4, 0.8, 0.0, 0.0, 0.3],
	"books": [5, 0.62, 0.0, 0.0, 0.4],
	"rubber": [0, 0.9, 0.0, 0.0, 0.2],
}


## Material för ett utseende, cachat i stilen.
static func mat(style: Object, look: String) -> Material:
	var make := func() -> Material:
		if look == "glass":
			var g := ShaderMaterial.new()
			g.shader = GLASS_SHADER
			return g
		var a: Array = LOOKS.get(look, LOOKS["satin"])
		var m := ShaderMaterial.new()
		m.shader = MAT_SHADER
		m.set_shader_parameter("mode", int(a[0]))
		m.set_shader_parameter("rough", float(a[1]))
		m.set_shader_parameter("metal", float(a[2]))
		m.set_shader_parameter("clearcoat", float(a[3]))
		m.set_shader_parameter("spec", float(a[4]))
		return m
	if style != null and style.has_method("cached"):
		return style.cached("home_mat:" + look, make)
	return make.call()


## Ytverktyg per ytnamn, med ett utseende per yta: S = surf(); st(S, "board", "lacquer"); commit(S, style).
static func surf() -> Dictionary:
	return {"tools": {}, "looks": {}, "order": []}


## Verktyget för en yta. Nyckeln "board|oak" (key()) ger en egen yta med utseendet oak som heter "board":
## samma ytnamn (brottmaterial) kan behöva olika utseenden.
static func st(S: Dictionary, name: String, look: String = "") -> SurfaceTool:
	var tools: Dictionary = S["tools"]
	if not tools.has(name):
		tools[name] = Geo.begin()
		(S["order"] as Array).append(name)
	var looks: Dictionary = S["looks"]
	if look != "" and not looks.has(name):
		looks[name] = look
	return tools[name]


static func commit(S: Dictionary, style: Object) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var tools: Dictionary = S["tools"]
	var looks: Dictionary = S["looks"]
	for k: String in S["order"]:
		var name: String = k.get_slice("|", 0)
		Geo.commit(tools[k], mesh, mat(style, String(looks.get(k, "satin"))), name)
	return mesh


## Nyckel för en yta med ett eget utseende: "board|oak" ritas med utseendet oak och heter "board".
static func key(surface: String, look: String) -> String:
	return "%s|%s" % [surface, look]


## Rundad låda som en sluten, konvex kropp (en komponent för motorn): centrum c, halva mått h, hörnradie r.
## seg = steg per kvartsrundning. puff = [+x, -x, +y, -y, +z, -z]: hur mycket sidan buktar ut (dynor).
## Hörnen i sidornas kanter delas exakt mellan sidorna, så kroppen svetsas ihop av motorn.
## col_fn(p_lokal, normal) -> Color (sRGB) ersätter col om den ges.
static func rbox(st: SurfaceTool, c: Vector3, h: Vector3, r: float, col: Color, b: Basis = Basis(), seg: int = 2,
		puff: Array = [], col_fn: Callable = Callable(), mid: int = 1) -> void:
	r = clampf(r, 0.0, minf(h.x, minf(h.y, h.z)) * 0.999)
	var inner := h - Vector3(r, r, r)
	var samples: Array = []
	for ax: int in 3:
		samples.append(_axis_samples(inner[ax], r, seg, mid if puff.size() > 0 else 0))
	var long_ax: int = 0
	for ax: int in 3:
		if h[ax] > h[long_ax]:
			long_ax = ax
	for a: int in 3:
		var i: int = (a + 1) % 3
		var j: int = (a + 2) % 3
		var si: Array = samples[i]
		var sj: Array = samples[j]
		# UV: u längs den längre av sidans två axlar (ådring längs brädan)
		var ui: int = i
		var vj: int = j
		if long_ax == j or (long_ax != i and h[j] > h[i]):
			ui = j
			vj = i
		for sgn: float in [1.0, -1.0]:
			var fn := Vector3.ZERO
			fn[a] = sgn
			var pf: float = 0.0
			if puff.size() == 6:
				pf = float(puff[a * 2 + (0 if sgn > 0.0 else 1)])
			var P: Array = []
			var N: Array = []
			var U: Array = []
			for ii: int in si.size():
				var prow: Array = []
				var nrow: Array = []
				var urow: Array = []
				for jj: int in sj.size():
					var p := Vector3.ZERO
					p[a] = sgn * h[a]
					p[i] = float(si[ii])
					p[j] = float(sj[jj])
					var q := p.clamp(-inner, inner)
					var d := p - q
					var o := p
					var n := fn
					if r > 0.0 and d.length_squared() > 1e-14:
						n = d.normalized()
						o = q + n * r
					if pf != 0.0:
						var uu: float = p[i] / inner[i] if inner[i] > 1e-5 else 0.0
						var vv: float = p[j] / inner[j] if inner[j] > 1e-5 else 0.0
						if absf(uu) < 1.0 and absf(vv) < 1.0:
							var fu: float = (1.0 - uu * uu)
							var fv: float = (1.0 - vv * vv)
							o += fn * pf * fu * fu * fv * fv
							var gi := Vector3.ZERO
							gi[i] = pf * (-4.0 * uu * fu) * fv * fv / inner[i]
							var gj := Vector3.ZERO
							gj[j] = pf * (-4.0 * vv * fv) * fu * fu / inner[j]
							n = (fn - gi - gj).normalized()
					prow.append(o)
					nrow.append(n)
					urow.append(Vector2(p[ui], p[vj]))
				P.append(prow)
				N.append(nrow)
				U.append(urow)
			for ii: int in si.size() - 1:
				for jj: int in sj.size() - 1:
					var qa: Array = [[ii, jj], [ii + 1, jj], [ii + 1, jj + 1], [ii, jj + 1]]
					var pts: Array = []
					var nrs: Array = []
					var uvs: Array = []
					for k: Array in qa:
						pts.append(c + b * (P[int(k[0])][int(k[1])] as Vector3))
						nrs.append((b * (N[int(k[0])][int(k[1])] as Vector3)).normalized())
						uvs.append(U[int(k[0])][int(k[1])])
					var cols: Array = []
					for k: Array in qa:
						var cc: Color = col
						if col_fn.is_valid():
							cc = col_fn.call(P[int(k[0])][int(k[1])], N[int(k[0])][int(k[1])])
						cols.append(cc)
					var face_n: Vector3 = b * fn
					_tri(st, pts[0], pts[1], pts[2], nrs[0], nrs[1], nrs[2], uvs[0], uvs[1], uvs[2], cols[0], cols[1], cols[2], face_n)
					_tri(st, pts[0], pts[2], pts[3], nrs[0], nrs[2], nrs[3], uvs[0], uvs[2], uvs[3], cols[0], cols[2], cols[3], face_n)


## Koordinater längs en axel: rundning (jämna vinklar), insida (mid extra steg), rundning.
static func _axis_samples(inner: float, r: float, seg: int, mid: int) -> Array:
	var out: Array = []
	if r > 0.0:
		for k: int in range(seg, 0, -1):
			out.append(-inner - r * tan(float(k) / float(seg) * PI * 0.25))
	out.append(-inner)
	if inner > 1e-5:
		for k: int in mid:
			out.append(lerpf(-inner, inner, float(k + 1) / float(mid + 1)))
		out.append(inner)
	if r > 0.0:
		for k: int in range(1, seg + 1):
			out.append(inner + r * tan(float(k) / float(seg) * PI * 0.25))
	return out


static func _tri(st: SurfaceTool, a: Vector3, b2: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2, ca: Color, cb: Color, cc: Color, n: Vector3) -> void:
	if (b2 - a).cross(c - a).length_squared() < 1e-16:
		return
	var vs: Array = [[a, na, ua, ca], [b2, nb, ub, cb], [c, nc, uc, cc]]
	if (b2 - a).cross(c - a).dot(n) > 0.0:
		vs = [[a, na, ua, ca], [c, nc, uc, cc], [b2, nb, ub, cb]]
	for v: Array in vs:
		var col: Color = v[3]
		var lc := col.srgb_to_linear()
		lc.a = col.a
		st.set_normal(v[1])
		st.set_color(lc)
		st.set_uv(v[2])
		st.add_vertex(v[0])


## Rund skiva eller pelare längs y (sluten): centrum på botten c, radie, höjd, kantradie, sidor.
static func disc(st: SurfaceTool, c: Vector3, radius: float, height: float, edge: float, col: Color, sides: int = 40) -> void:
	edge = clampf(edge, 0.0, minf(radius, height * 0.5) * 0.999)
	var prof: Array = [Vector2(0.0, 0.0)]
	var steps: int = 3 if edge > 0.0 else 0
	# botten, rundad nederkant, sida, rundad överkant, topp
	if edge > 0.0:
		for k: int in steps + 1:
			var t: float = float(k) / float(steps) * PI * 0.5
			prof.append(Vector2(radius - edge + sin(t) * edge, edge - cos(t) * edge))
		for k: int in steps + 1:
			var t: float = float(k) / float(steps) * PI * 0.5
			prof.append(Vector2(radius - edge + cos(t) * edge, height - edge + sin(t) * edge))
	else:
		prof.append(Vector2(radius, 0.0))
		prof.append(Vector2(radius, height))
	prof.append(Vector2(0.0, height))
	lathe_y(st, c, prof, col, sides)


## Svarvad kropp runt y-axeln genom c: prof = [Vector2(radie, höjd), ...] från botten till topp.
## Punkter med radie 0 blir poler (sluten kropp). UV = (vinkel * radie, höjd) i meter.
static func lathe_y(st: SurfaceTool, c: Vector3, prof: Array, col: Color, sides: int = 32) -> void:
	var n_p: int = prof.size()
	# normaler i profilen ur grannarna
	var pn: Array = []
	for k: int in n_p:
		var p0: Vector2 = prof[maxi(k - 1, 0)]
		var p1: Vector2 = prof[mini(k + 1, n_p - 1)]
		var t := (p1 - p0).normalized()
		pn.append(Vector2(t.y, -t.x))
	for k: int in n_p - 1:
		var a: Vector2 = prof[k]
		var bb: Vector2 = prof[k + 1]
		if a.distance_to(bb) < 1e-6:
			continue
		# skarpa kanter: segmentets egen normal om den skiljer sig mycket från grannarnas
		var seg_t := (bb - a).normalized()
		var seg_n := Vector2(seg_t.y, -seg_t.x)
		var na2: Vector2 = pn[k] if (pn[k] as Vector2).dot(seg_n) > 0.8 else seg_n
		var nb2: Vector2 = pn[k + 1] if (pn[k + 1] as Vector2).dot(seg_n) > 0.8 else seg_n
		for j: int in sides:
			var t0: float = TAU * float(j) / float(sides)
			var t1: float = TAU * float(j + 1) / float(sides)
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var pa0 := c + d0 * a.x + Vector3(0, a.y, 0)
			var pa1 := c + d1 * a.x + Vector3(0, a.y, 0)
			var pb0 := c + d0 * bb.x + Vector3(0, bb.y, 0)
			var pb1 := c + d1 * bb.x + Vector3(0, bb.y, 0)
			var n_a0 := (d0 * na2.x + Vector3(0, na2.y, 0)).normalized()
			var n_a1 := (d1 * na2.x + Vector3(0, na2.y, 0)).normalized()
			var n_b0 := (d0 * nb2.x + Vector3(0, nb2.y, 0)).normalized()
			var n_b1 := (d1 * nb2.x + Vector3(0, nb2.y, 0)).normalized()
			var u0 := Vector2(t0 * maxf(a.x, 0.05), a.y)
			var u1 := Vector2(t1 * maxf(a.x, 0.05), a.y)
			var u2 := Vector2(t1 * maxf(bb.x, 0.05), bb.y)
			var u3 := Vector2(t0 * maxf(bb.x, 0.05), bb.y)
			var fn := (n_a0 + n_b1).normalized()
			_tri(st, pa0, pa1, pb1, n_a0, n_a1, n_b1, u0, u1, u2, col, col, col, fn)
			_tri(st, pa0, pb1, pb0, n_a0, n_b1, n_b0, u0, u2, u3, col, col, col, fn)


## Rör eller stång (sluten) mellan a och b, radie, sidor.
static func rod(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, col: Color, sides: int = 12) -> void:
	var d := b - a
	var L := d.length()
	if L < 1e-5:
		return
	var y := d / L
	var ref := Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	var bs := Basis(x, y, z)
	var tmp := Geo.begin()
	# bygger längs y i en tillfällig lokal ram och flyttar sedan
	var prof: Array = [Vector2(0, 0), Vector2(radius, 0), Vector2(radius, L), Vector2(0, L)]
	lathe_y(tmp, Vector3.ZERO, prof, col, sides)
	var arr: Array = tmp.commit_to_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var us: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for k: int in vs.size():
		st.set_normal(bs * ns[k])
		st.set_color(cs[k])
		st.set_uv(us[k])
		st.add_vertex(a + bs * vs[k])


## Rotnod med en MeshInstance3D för meshen.
static func root_with(mesh: ArrayMesh, name: String = "Body") -> Node3D:
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	root.add_child(mi)
	return root


## sRGB-färg ur data ([r, g, b] 0..1 eller "#rrggbb"), annars fallback.
static func color_param(v: Variant, fallback: Color) -> Color:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 3:
		var a: Array = v
		return Color(float(a[0]), float(a[1]), float(a[2]))
	if typeof(v) == TYPE_STRING and String(v) != "" and Color.html_is_valid(String(v)):
		return Color.html(String(v))
	return fallback
