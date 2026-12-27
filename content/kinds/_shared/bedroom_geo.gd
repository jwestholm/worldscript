extends RefCounted
## Gemensamt för sovrummets möbler i PANG! (home_bed, home_nightstand, home_wardrobe, home_dresser, home_decor).
## Bygger på home_furn.gd (rundade lådor, ytor per brottmaterial) och lägger till:
##   - soft(): en rundad låda med mjuka veck (täcken, plädar, kuddar). Förskjutningen är en funktion av läget
##     bara, så hörn som delas av två sidor flyttas lika och kroppen förblir sluten (en komponent för motorn).
##   - spegelmaterial (opakt glas med en fejkad spegelbild av ett ljust rum) och egna material per yta.
##   - handtag, lådfronter och dörrar som egna slutna kroppar.
## Lokalt som i home_furn: origo på golvet mitt under möbeln, +z = framsidan, -z = väggen.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const HO = preload("res://content/kinds/_shared/home.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const MIRROR_SHADER = preload("res://content/kinds/home_wardrobe/mirror.gdshader")

const WHITE := Color(0.93, 0.93, 0.91)
const OAK := Color(0.76, 0.6, 0.4)
const HANDLE := Color(0.16, 0.16, 0.17)
const STEEL := Color(0.72, 0.72, 0.72)


## Som H.commit, men ytor vars nyckel finns i mats får det materialet (glas i kärl, spegel).
static func commit(S: Dictionary, style: Object, mats: Dictionary = {}) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var tools: Dictionary = S["tools"]
	var looks: Dictionary = S["looks"]
	for k: String in S["order"]:
		var name: String = k.get_slice("|", 0)
		var m: Material = mats[k] if mats.has(k) else H.mat(style, String(looks.get(k, "satin")))
		Geo.commit(tools[k], mesh, m, name)
	return mesh


## Spegelmaterial (cachat). Vertexfärgens alfa: 1 = spegelns framsida, 0 = slipad kant.
static func mirror_mat(style: Object) -> Material:
	var make := func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = MIRROR_SHADER
		return m
	if style != null and style.has_method("cached"):
		return style.cached("bedroom_mirror", make)
	return make.call()


## Spegelglas: tunn låda, framsidan speglar och kanterna är gröngrå.
static func mirror(st: SurfaceTool, c: Vector3, h: Vector3, b: Basis = Basis()) -> void:
	var fn := func(_q: Vector3, n: Vector3) -> Color:
		if absf(n.z) > 0.6:
			return Color(0.9, 0.93, 0.92, 1.0)
		return Color(0.42, 0.52, 0.48, 0.0)
	H.rbox(st, c, h, 0.0012, Color.WHITE, b, 1, [], fn)


## Mjuk kropp: rundad låda (som H.rbox med puff) som buktas av veck. amp = veckens höjd (m),
## freq = veck per meter (ungefär), seed = mönstrets fas, vert = 1 ger veck som bara beror på x och z
## (lodräta veck där tyget hänger), 0 ger veck i alla riktningar (kuddar).
static func soft(st: SurfaceTool, c: Vector3, h: Vector3, r: float, col: Color, b: Basis, puff: Array, amp: float,
		freq: float, seed: int, vert: float = 1.0, mid: int = 4, col_fn: Callable = Callable()) -> void:
	var tmp := Geo.begin()
	H.rbox(tmp, Vector3.ZERO, h, r, col, Basis(), 3, puff, col_fn, mid)
	var arr: Array = tmp.commit_to_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var us: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ph: Vector3 = Vector3(float(seed % 97) * 0.37, float(seed % 53) * 0.71, float(seed % 31) * 1.13)
	var e: float = 0.004
	for k: int in vs.size():
		var p: Vector3 = vs[k]
		var n: Vector3 = ns[k]
		var f: float = _fold(p, freq, ph, vert)
		# riktning ut ur kroppen ur läget (inte normalen, som skiljer sig mellan sidor i ett delat hörn)
		var d: Vector3 = Vector3(p.x / maxf(h.x, 0.001), p.y / maxf(h.y, 0.001), p.z / maxf(h.z, 0.001))
		d = d * d * d
		d = d.normalized() if d.length_squared() > 1e-10 else Vector3.UP
		var q: Vector3 = p + d * f * amp
		var g := Vector3(_fold(p + Vector3(e, 0, 0), freq, ph, vert) - f, _fold(p + Vector3(0, e, 0), freq, ph, vert) - f,
			_fold(p + Vector3(0, 0, e), freq, ph, vert) - f) * (amp / e)
		var nn: Vector3 = (n - (g - n * g.dot(n))).normalized()
		st.set_normal(b * nn)
		st.set_color(cs[k])
		st.set_uv(us[k])
		st.add_vertex(c + b * q)


static func _fold(p: Vector3, freq: float, ph: Vector3, vert: float) -> float:
	var y: float = p.y * (1.0 - vert)
	var a: float = sin(p.x * freq * 6.1 + ph.x + sin(p.z * freq * 2.3 + ph.y) * 1.4)
	var bq: float = sin(p.z * freq * 5.3 + ph.z + sin(p.x * freq * 1.7 + ph.x) * 1.2)
	var cq: float = sin((p.x * 0.8 - p.z * 0.6 + y) * freq * 9.0 + ph.y)
	return a * 0.45 + bq * 0.35 + cq * 0.2 + sin(y * freq * 7.0 + ph.z) * 0.25 * (1.0 - vert)


## Stånghandtag: stång längs axeln ax (x eller y) med två fästen mot fronten. c = stångens mitt,
## out = hur långt stången står ut från fronten (fronten ligger vid c.z - out).
static func bar_handle(st: SurfaceTool, c: Vector3, length: float, ax: Vector3, col: Color = HANDLE, out: float = 0.03) -> void:
	var a: Vector3 = c - ax * length * 0.5
	var b2: Vector3 = c + ax * length * 0.5
	H.rod(st, a, b2, 0.006, col, 10)
	for t: float in [0.1, 0.9]:
		var p: Vector3 = a.lerp(b2, t)
		H.rod(st, p + Vector3(0, 0, -out), p + Vector3(0, 0, -0.008), 0.0045, col, 8)


## Rund knopp på en front (fronten vid z0).
static func knob(st: SurfaceTool, x: float, y: float, z0: float, col: Color = HANDLE) -> void:
	HO.revolve(st, [Vector2(0, 0), Vector2(0.006, 0), Vector2(0.006, 0.012), Vector2(0.014, 0.018), Vector2(0.014, 0.026),
		Vector2(0, 0.027)], col, 16, Vector3(x, y, z0), Vector3(0, 0, 1))


## Skiva (bräda) som sluten kropp, krympt en halv millimeter så att grannar inte delar hörn.
static func board(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, r: float = 0.002) -> void:
	H.rbox(st, c, h - Vector3(0.0005, 0.0005, 0.0005), r, col, Basis(), 1)


## Avsmalnande rund ekben från golvet: höjd h, radie nere r0, uppe r1.
static func leg(st: SurfaceTool, x: float, z: float, h: float, r0: float, r1: float, col: Color = OAK, y0: float = 0.0) -> void:
	H.lathe_y(st, Vector3(x, y0, z), [Vector2(0, 0), Vector2(r0 - 0.002, 0), Vector2(r0, 0.003), Vector2(r1, h - 0.001),
		Vector2(0, h - 0.001)], col, 14)


## Färg ur data eller fallback (sRGB).
static func color(v: Variant, fallback: Color) -> Color:
	return H.color_param(v, fallback)
