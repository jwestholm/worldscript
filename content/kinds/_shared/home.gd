extends RefCounted
## Hjälpare för det moderna hemmet i PANG! (home_vessel, home_lamp, home_clock, home_electronics):
## svarvade kroppar ur en sluten profil (dubbelväggiga skal med rundad kant, som glas och porslin ska
## byggas enligt docs/breakable-kinds.md), rundade lådor (Minkowski: låda + klot), slutna rör, och
## materialen (glas, porslin, glasyr, plast, metall, tyg, glödlampa). Allt är geometri och vertexfärg.
## Färger i sRGB (lagras linjärt i vertexfärgen som i övriga kinds). Lokalt: origo på golvet/bordet
## mitt under föremålet, +z = framåt, y = upp.

const Geo = preload("res://engine/presentation/geo.gd")
const GLASS_SHADER = preload("res://content/kinds/_shared/home_clear_glass.gdshader")

const WARM := Color(1.0, 0.78, 0.52)


## Färg ur data ([r,g,b] sRGB eller "#rrggbb"); fel eller tomt ger fallback.
static func color_param(v: Variant, fallback: Color) -> Color:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 3:
		var a: Array = v
		return Color(float(a[0]), float(a[1]), float(a[2]))
	if typeof(v) == TYPE_STRING and String(v) != "" and Color.html_is_valid(String(v)):
		return Color.html(String(v))
	return fallback


## En triangel med framsidan mot n (Godot: medurs framifrån), normal per hörn.
static func tri_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, n: Vector3, col: Color) -> void:
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-16:
		return
	var lc := Geo.lin(col, 1.0)
	var order: Array = [[a, na], [b, nb], [c, nc]] if g.dot(n) < 0.0 else [[a, na], [c, nc], [b, nb]]
	for k: Array in order:
		var p: Vector3 = k[0]
		st.set_normal(k[1])
		st.set_color(lc)
		st.set_uv(Vector2(p.x + p.z, p.y))
		st.add_vertex(p)


## Svarvar en profil [Vector2(r, y), ...] kring axeln ax genom o (u, v vinkelräta mot ax). Profilen går
## moturs runt materialet i (r, y)-planet: från axeln i botten, ut, upp på utsidan, över kanten, ner på
## insidan (normalen pekar då åt höger om färdriktningen = ut ur materialet). closed: sista punkten
## binds till den första (ring utan axel, t.ex. en etikett eller lampskärm). Punkter på axeln (r = 0)
## blir poler. Hörn skarpare än smooth_deg får skarpa normaler; allt hänger ihop på läge (en komponent).
## cols: en färg eller en färg per segment (prof.size() - 1, eller prof.size() om closed).
static func revolve(st: SurfaceTool, prof: Array, cols: Variant, seg: int, o: Vector3 = Vector3.ZERO, ax: Vector3 = Vector3.UP,
		closed: bool = false, smooth_deg: float = 40.0, uax: Vector3 = Vector3.ZERO) -> void:
	var n_pts := prof.size()
	var n_seg := n_pts if closed else n_pts - 1
	var u := uax
	if u == Vector3.ZERO:
		var ref := Vector3.FORWARD if absf(ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		u = (ref - ax * ref.dot(ax)).normalized()
	var v := ax.cross(u).normalized()
	# normal per segment i profilplanet
	var sn: Array = []
	for k: int in n_seg:
		var p0: Vector2 = prof[k]
		var p1: Vector2 = prof[(k + 1) % n_pts]
		var t := (p1 - p0).normalized()
		sn.append(Vector2(t.y, -t.x))
	var cosl := cos(deg_to_rad(smooth_deg))
	var dirs: Array = []
	for j: int in seg:
		var a := TAU * float(j) / float(seg)
		dirs.append(u * cos(a) + v * sin(a))
	for k: int in n_seg:
		var p0: Vector2 = prof[k]
		var p1: Vector2 = prof[(k + 1) % n_pts]
		if p0.distance_to(p1) < 1e-6:
			continue
		var nk: Vector2 = sn[k]
		var n0 := nk
		var n1 := nk
		if k > 0 or closed:
			var np: Vector2 = sn[(k - 1 + n_seg) % n_seg]
			if np.dot(nk) > cosl:
				n0 = (np + nk).normalized()
		if k < n_seg - 1 or closed:
			var nn: Vector2 = sn[(k + 1) % n_seg]
			if nn.dot(nk) > cosl:
				n1 = (nn + nk).normalized()
		var col: Color = (cols as Array)[mini(k, (cols as Array).size() - 1)] if typeof(cols) == TYPE_ARRAY else cols
		for j: int in seg:
			var d0: Vector3 = dirs[j]
			var d1: Vector3 = dirs[(j + 1) % seg]
			var a0 := o + ax * p0.y + d0 * p0.x
			var a1 := o + ax * p0.y + d1 * p0.x
			var b0 := o + ax * p1.y + d0 * p1.x
			var b1 := o + ax * p1.y + d1 * p1.x
			var na0 := (d0 * n0.x + ax * n0.y).normalized()
			var na1 := (d1 * n0.x + ax * n0.y).normalized()
			var nb0 := (d0 * n1.x + ax * n1.y).normalized()
			var nb1 := (d1 * n1.x + ax * n1.y).normalized()
			var fm := (d0 + d1).normalized() * nk.x + ax * nk.y
			if p0.x > 1e-6:
				tri_n(st, a0, a1, b1, na0, na1, nb1, fm, col)
			if p1.x > 1e-6:
				tri_n(st, a0, b1, b0, na0, nb1, nb0, fm, col)


## Rundad kant (halvcirkel) från a till b (t.ex. utsidans topp till insidans topp), n steg utan ändpunkterna.
## bulge: åt vilket håll bågen buktar (uppåt för en mynning, nedåt för en lampskärms underkant).
static func lip(a: Vector2, b: Vector2, n: int = 5, bulge: Vector2 = Vector2(0, 1)) -> Array:
	var c := (a + b) * 0.5
	var d := a - c
	var sg := 1.0 if d.rotated(PI * 0.5).dot(bulge) >= 0.0 else -1.0
	var out: Array = []
	for i: int in range(1, n):
		out.append(c + d.rotated(sg * PI * float(i) / float(n)))
	return out


## Dubbelväggigt kärl: outer = utsidans profil [Vector2(r, y)] från bottenkanten upp till mynningen.
## wall = väggtjocklek, base = bottentjocklek. Insidan följer utsidan wall innanför, ner till botten.
## Ger en hel sluten profil att svarva (axel -> botten -> utsida -> rundad kant -> insida -> axel).
static func vessel_profile(outer: Array, wall: float, base: float, lip_n: int = 5) -> Array:
	var prof: Array = [Vector2(0.0, (outer[0] as Vector2).y)]
	prof.append_array(outer)
	var top: Vector2 = outer[outer.size() - 1]
	var inner: Array = []
	for i: int in outer.size():
		var p: Vector2 = outer[i]
		if p.y > base + 0.0015:
			inner.append(Vector2(maxf(p.x - wall, 0.0005), p.y))
	var itop: Vector2 = inner[inner.size() - 1] if not inner.is_empty() else Vector2(top.x - wall, top.y)
	prof.append_array(lip(top, itop, lip_n))
	inner.reverse()
	prof.append_array(inner)
	# insidans botten: rundad övergång ner mot axeln
	var last: Vector2 = prof[prof.size() - 1]
	if last.y > base + 0.002:
		prof.append(Vector2(last.x * 0.85, base + (last.y - base) * 0.15))
	prof.append(Vector2(last.x * 0.55, base))
	prof.append(Vector2(0.0, base))
	return prof


## Ring med tvärsnittet en rundad rektangel (etikett, skärm, fälg): ri..ro, y0..y1.
static func band_profile(ri: float, ro: float, y0: float, y1: float) -> Array:
	return [Vector2(ri, y0), Vector2(ro, y0), Vector2(ro, y1), Vector2(ri, y1)]


## Rundad låda (Minkowski-summa av en låda och ett klot): centrum c, halva mått h, hörnradie r, rotation b.
## Sluten kropp med mjuka normaler i rundningarna.
static func rbox(st: SurfaceTool, c: Vector3, h: Vector3, r: float, col: Color, b: Basis = Basis(), cseg: int = 3, pseg: int = 3) -> void:
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.999)
	var ix := h.x - r
	var iy := h.y - r
	var iz := h.z - r
	# varv i xy kring den inre lådan: hörnens riktningar
	var dirs: Array = []
	var ctrs: Array = []
	var corners := [Vector2(ix, iy), Vector2(-ix, iy), Vector2(-ix, -iy), Vector2(ix, -iy)]
	for ci: int in 4:
		for k: int in cseg + 1:
			var a := (float(ci) + float(k) / float(cseg)) * PI * 0.5
			dirs.append(Vector2(cos(a), sin(a)))
			ctrs.append(corners[ci])
	var m := dirs.size()
	# varv från baksidan (-z) till framsidan (+z)
	var rings: Array = []
	var norms: Array = []
	for half: int in 2:
		for k: int in pseg + 1:
			var phi := PI * 0.5 * float(k) / float(pseg) + PI * 0.5 * float(half)
			var zc := -iz if half == 0 else iz
			var s := sin(phi)
			var cz := -cos(phi)
			var ring: Array = []
			var nr: Array = []
			for i: int in m:
				var d2: Vector2 = dirs[i]
				var c2: Vector2 = ctrs[i]
				var nl := Vector3(d2.x * s, d2.y * s, cz)
				ring.append(c + b * (Vector3(c2.x, c2.y, zc) + nl * r))
				nr.append((b * nl).normalized())
			rings.append(ring)
			norms.append(nr)
	var cols: Array = []
	for i: int in m:
		cols.append(col)
	for k: int in rings.size() - 1:
		_band(st, rings[k], norms[k], rings[k + 1], norms[k + 1], col)
	# platta lock bak och fram
	var back: Array = rings[0]
	var front: Array = rings[rings.size() - 1]
	var nb := (b * Vector3(0, 0, -1)).normalized()
	var nf := (b * Vector3(0, 0, 1)).normalized()
	var cb := c + b * Vector3(0, 0, -h.z)
	var cf := c + b * Vector3(0, 0, h.z)
	for i: int in m:
		var j := (i + 1) % m
		tri_n(st, cb, back[i], back[j], nb, nb, nb, nb, col)
		tri_n(st, cf, front[i], front[j], nf, nf, nf, nf, col)


static func _band(st: SurfaceTool, ra: Array, na: Array, rb: Array, nb: Array, col: Color) -> void:
	var m := ra.size()
	for i: int in m:
		var j := (i + 1) % m
		var a0: Vector3 = ra[i]
		var a1: Vector3 = ra[j]
		var b0: Vector3 = rb[i]
		var b1: Vector3 = rb[j]
		var fn: Vector3 = ((na[i] as Vector3) + (na[j] as Vector3) + (nb[i] as Vector3) + (nb[j] as Vector3)).normalized()
		tri_n(st, a0, a1, b1, na[i], na[j], nb[j], fn, col)
		tri_n(st, a0, b1, b0, na[i], nb[j], nb[i], fn, col)


## Slutet rör längs en polylinje med radie per punkt (eller en radie), runda lock i ändarna.
static func tube(st: SurfaceTool, pts: Array, radius: Variant, col: Color, sides: int = 8) -> void:
	var count := pts.size()
	if count < 2:
		return
	var rings: Array = []
	var norms: Array = []
	var u := Vector3.ZERO
	var tans: Array = []
	for k: int in count:
		var d: Vector3
		if k == 0:
			d = (pts[1] as Vector3) - (pts[0] as Vector3)
		elif k == count - 1:
			d = (pts[k] as Vector3) - (pts[k - 1] as Vector3)
		else:
			d = (pts[k + 1] as Vector3) - (pts[k - 1] as Vector3)
		d = d.normalized()
		tans.append(d)
		if k == 0:
			var ref := Vector3.RIGHT if absf(d.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
			u = (ref - d * ref.dot(d)).normalized()
		else:
			u = (u - d * u.dot(d)).normalized()
		var vv := d.cross(u)
		var rad: float = (radius as Array)[k] if typeof(radius) == TYPE_ARRAY else float(radius)
		var ring: Array = []
		var nr: Array = []
		for j: int in sides:
			var a := TAU * float(j) / float(sides)
			var n := u * cos(a) + vv * sin(a)
			ring.append((pts[k] as Vector3) + n * rad)
			nr.append(n)
		rings.append(ring)
		norms.append(nr)
	for k: int in count - 1:
		_band(st, rings[k], norms[k], rings[k + 1], norms[k + 1], col)
	var t0: Vector3 = tans[0]
	var t1: Vector3 = tans[count - 1]
	var p0: Vector3 = pts[0]
	var p1: Vector3 = pts[count - 1]
	var r0: Array = rings[0]
	var r1: Array = rings[count - 1]
	for j: int in sides:
		var j2 := (j + 1) % sides
		tri_n(st, p0, r0[j], r0[j2], -t0, -t0, -t0, -t0, col)
		tri_n(st, p1, r1[j], r1[j2], t1, t1, t1, t1, col)


## Klot (eller ellipsoid med squash i höjdled) som svarvad sluten kropp.
static func ball(st: SurfaceTool, c: Vector3, r: float, col: Variant, seg: int = 14, squash: float = 1.0, ax: Vector3 = Vector3.UP) -> void:
	var prof: Array = []
	var n := 8
	for k: int in n + 1:
		var a := PI * float(k) / float(n)
		prof.append(Vector2(sin(a) * r, -cos(a) * r * squash))
	revolve(st, prof, col, seg, c, ax, false, 80.0)


# --- material -------------------------------------------------------------------

## Glas (home_clear_glass.gdshader): tunt, genomskinligt, kanter och flack vinkel speglar mer (Fresnel).
## tint = glasets färg (sRGB), alpha = genomskinlighet rakt framifrån.
static func glass_mat(style: Object, tint: Color, alpha: float = 0.12, edge: float = 0.8, glow: float = 0.0) -> Material:
	var key := "home_glass:%s:%.2f:%.2f:%.2f" % [tint.to_html(false), alpha, edge, glow]
	return _cached(style, key, func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = GLASS_SHADER
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("base_alpha", alpha)
		m.set_shader_parameter("edge_alpha", edge)
		m.set_shader_parameter("glow", glow)
		return m)


## Vertexfärg med glans: porslin (rough ~0.12 + klarlack), glasyr, lack, plast.
static func gloss_mat(style: Object, key: String, rough: float, clearcoat: float = 0.0, metallic: float = 0.0) -> Material:
	return _cached(style, "home_vc:%s:%.2f:%.2f:%.2f" % [key, rough, clearcoat, metallic], func() -> Material:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.metallic = metallic
		m.metallic_specular = 0.6
		if clearcoat > 0.0:
			m.clearcoat_enabled = true
			m.clearcoat = clearcoat
			m.clearcoat_roughness = 0.08
		return m)


## Tunt material som lyser igenom (lampskärm av tyg eller papper); glow 0..1 när lampan är tänd.
static func shade_mat(style: Object, glow: float, emit: Color = WARM, cull: bool = false) -> Material:
	return _cached(style, "home_shade:%.2f:%s:%s" % [glow, emit.to_html(false), str(cull)], func() -> Material:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.95
		m.metallic_specular = 0.2
		if not cull:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = Color(0.55, 0.42, 0.28)
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = emit
			m.emission_energy_multiplier = glow
		return m)


## Glödlampa: frostat glas som lyser varmt när den är tänd.
static func bulb_mat(style: Object, on: bool) -> Material:
	return _cached(style, "home_bulb:%s" % str(on), func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.97, 0.95, 0.9)
		m.roughness = 0.3
		m.metallic_specular = 0.8
		m.emission_enabled = true
		m.emission = Color(1.0, 0.84, 0.6)
		m.emission_energy_multiplier = 4.0 if on else 0.02
		return m)


## Opalglas (mjölkvitt), lyser när lampan är tänd.
static func opal_mat(style: Object, on: bool) -> Material:
	return _cached(style, "home_opal:%s" % str(on), func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.94, 0.92)
		m.roughness = 0.18
		m.metallic_specular = 0.7
		m.clearcoat_enabled = true
		m.clearcoat = 0.5
		m.backlight_enabled = true
		m.backlight = Color(0.8, 0.7, 0.55)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.86, 0.66)
		m.emission_energy_multiplier = 0.9 if on else 0.0
		return m)


## Varmt rumsljus (OmniLight3D utan skugga) med namnet "Light".
static func light(pos: Vector3, energy: float, rng: float, on: bool) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.name = "Light"
	lt.light_color = WARM
	lt.light_energy = energy
	lt.omni_range = rng
	lt.omni_attenuation = 1.3
	lt.shadow_enabled = false
	lt.position = pos
	lt.visible = on
	lt.add_to_group("ws_lamp_light") # (engine/presentation/light_life.gd: linsreflexer)
	return lt


static func _cached(style: Object, key: String, make: Callable) -> Material:
	if style != null and style.has_method("cached"):
		return style.cached(key, make)
	return make.call()


## Ett MeshInstance3D av ett mesh.
static func mi(mesh: Mesh, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	return m
