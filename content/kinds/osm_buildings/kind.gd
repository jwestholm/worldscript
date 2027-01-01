extends RefCounted
## Stadens hus i en ruta (generatorn city.osm). Varje grundplan blir väggar (stil, färg och fönster i facade.gdshader)
## och ett tak. Taket är ett höjdfält över grundplanen längs dess omslutande rektangel: sadeltak (gabled), valmat
## (hipped), pyramid, pulpet (skillion) eller platt med takkant och teknikrum. Väggarna når upp till taket, så att
## gavlar blir hela. Gårdar (hål) får egna väggar inåt. Byggnadsdelar (min_height) börjar högre upp.

const FACADE = preload("res://content/kinds/osm_buildings/facade.gdshader")
const ROOF = preload("res://content/kinds/osm_buildings/roof.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")

const PAL_CITY := [Color(0.76, 0.67, 0.48), Color(0.74, 0.60, 0.44), Color(0.79, 0.76, 0.67), Color(0.70, 0.49, 0.37), Color(0.81, 0.79, 0.74), Color(0.76, 0.70, 0.55), Color(0.65, 0.62, 0.55), Color(0.77, 0.63, 0.53)]
const PAL_BRICK := [Color(0.6, 0.28, 0.2), Color(0.55, 0.3, 0.22), Color(0.66, 0.36, 0.26), Color(0.48, 0.26, 0.2), Color(0.72, 0.6, 0.48)]
const PAL_WOOD := [Color(0.92, 0.9, 0.86), Color(0.56, 0.16, 0.12), Color(0.9, 0.8, 0.56), Color(0.62, 0.64, 0.62), Color(0.76, 0.8, 0.82), Color(0.94, 0.94, 0.9), Color(0.5, 0.42, 0.34)]
const PAL_IND := [Color(0.66, 0.68, 0.7), Color(0.58, 0.6, 0.62), Color(0.72, 0.7, 0.64), Color(0.42, 0.48, 0.54), Color(0.75, 0.75, 0.73)]
const PAL_GLASS := [Color(0.5, 0.56, 0.6), Color(0.62, 0.64, 0.66)]
const PAL_CONC := [Color(0.74, 0.73, 0.7), Color(0.82, 0.8, 0.74), Color(0.66, 0.66, 0.64)]
const ROOF_TIN := [Color(0.16, 0.16, 0.17), Color(0.22, 0.23, 0.24), Color(0.36, 0.17, 0.13), Color(0.3, 0.42, 0.36), Color(0.2, 0.2, 0.2)]
const ROOF_TILE := [Color(0.45, 0.17, 0.12), Color(0.16, 0.16, 0.16), Color(0.36, 0.24, 0.18), Color(0.5, 0.22, 0.15), Color(0.24, 0.23, 0.23)]
const ROOF_FLAT := [Color(0.2, 0.2, 0.21), Color(0.3, 0.3, 0.29), Color(0.15, 0.15, 0.16), Color(0.36, 0.35, 0.33), Color(0.24, 0.23, 0.22)]


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roofs := Geo.begin()
	var n_w := 0
	for b in p.get("b", []):
		n_w += _building(b, walls, roofs)
	var mesh := ArrayMesh.new()
	if n_w > 0:
		var fm := ShaderMaterial.new()
		fm.shader = FACADE
		# tända fönster efter mörkret (dag: inga, kvällssol: några, natt: många)
		var dk := float(style.get("dark")) if style.get("dark") != null else 0.0
		fm.set_shader_parameter("lit_strength", 2.6 * clampf((dk - 0.15) * 1.6, 0.0, 1.0))
		fm.set_shader_parameter("lit_share", float(p["lit_share"]) if p.has("lit_share") else lerpf(0.12, 0.38, clampf(dk, 0.0, 1.0)))
		Geo.commit(walls, mesh, fm, "walls")
	var rm := ShaderMaterial.new()
	rm.shader = ROOF
	Geo.commit(roofs, mesh, rm, "roofs")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	# skyltar: butikernas namn på väggen närmast butiken, och husets egen skylt (sign) mot en punkt (sign_at)
	var panels := Geo.begin()
	var np := 0
	for b in p.get("b", []):
		var pts := _pts(b["p"])
		if pts.size() < 3:
			continue
		if _area(pts) < 0.0:
			pts.reverse()
		for sg in b.get("ss", []):
			np += _sign(root, panels, pts, String(sg[0]), Vector2(float(sg[1]), float(sg[2])), 3.6, 0.55, int(b.get("s", 0)) + np, false)
		if b.has("sg") and b.has("sa"):
			var sa: Array = b["sa"]
			var hgt := float(b["h"])
			np += _sign(root, panels, pts, String(b["sg"]), Vector2(float(sa[0]), float(sa[1])), maxf(4.0, hgt * 0.72), 1.3, 0, true)
	if np > 0:
		var pm := ArrayMesh.new()
		Geo.commit(panels, pm, style.vc_mat("osm_sign", 0.6), "panels")
		var pmi := MeshInstance3D.new()
		pmi.mesh = pm
		root.add_child(pmi)
	return root


const SIGN_COLS := [[Color(0.08, 0.08, 0.09), Color(1, 1, 1)], [Color(0.7, 0.06, 0.05), Color(1, 1, 1)], [Color(0.05, 0.2, 0.45), Color(1, 0.95, 0.7)],
	[Color(0.95, 0.93, 0.88), Color(0.1, 0.1, 0.12)], [Color(0.1, 0.32, 0.18), Color(1, 1, 1)], [Color(0.95, 0.75, 0.1), Color(0.08, 0.08, 0.08)]]


## En skylt på den vägg som ligger närmast punkten q (mot = true: den vägg vars utsida vetter mest mot q).
## Panel bakom texten (utom husets stora skylt: bokstäver direkt på fasaden), Label3D med texten.
func _sign(root: Node3D, panels: SurfaceTool, pts: PackedVector2Array, text: String, q: Vector2, y: float, hgt: float, s: int, facing: bool) -> int:
	if text.strip_edges() == "":
		return 0
	var best := -1
	var bd := 1e9
	var bt := 0.5
	for i in pts.size():
		var a := pts[i]
		var c := pts[(i + 1) % pts.size()]
		var L := a.distance_to(c)
		if L < 3.0:
			continue
		var d := (c - a) / L
		var nrm := Vector2(d.y, -d.x)
		var t := clampf((q - a).dot(d) / L, 0.15, 0.85)
		var sc := 0.0
		if facing:
			var mid := (a + c) * 0.5
			sc = -nrm.dot((q - mid).normalized()) * 10.0 - minf(L, 40.0) * 0.05
			t = 0.5
		else:
			sc = q.distance_to(a + d * L * t)
		if sc < bd:
			bd = sc
			best = i
			bt = t
	if best < 0:
		return 0
	var a2 := pts[best]
	var c2 := pts[(best + 1) % pts.size()]
	var L2 := a2.distance_to(c2)
	var d2 := (c2 - a2) / L2
	var n2 := Vector2(d2.y, -d2.x)
	var w := minf(float(text.length()) * hgt * 0.62 + hgt * 0.6, L2 * 0.8)
	var pos2 := a2 + d2 * clampf(L2 * bt, w * 0.5, L2 - w * 0.5)
	var nrm3 := Vector3(n2.x, 0, n2.y)
	var p3 := Vector3(pos2.x, y, pos2.y) + nrm3 * 0.12
	var cols: Array = SIGN_COLS[absi(s) % SIGN_COLS.size()]
	if not facing:
		Geo.quad(panels, p3 - nrm3 * 0.04, Vector3(d2.x, 0, d2.y) * w * 0.5, Vector3(0, -hgt * 0.75, 0), cols[0])
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = hgt / 64.0 * 0.95
	l.outline_size = 0 if not facing else 10
	l.modulate = cols[1] if not facing else Color(0.96, 0.9, 0.7)
	l.outline_modulate = Color(0.1, 0.08, 0.05)
	l.position = p3 + nrm3 * 0.03
	l.basis = Basis.looking_at(-nrm3, Vector3.UP)
	l.double_sided = false
	l.shaded = true
	# texten får inte bli bredare än panelen
	var fit := w / maxf(0.1, float(text.length()) * hgt * 0.62)
	if fit < 1.0:
		l.pixel_size *= fit
	root.add_child(l)
	return 1


static func _pts(flat: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return pts


static func _hash(s: int, k: int) -> float:
	return float(((s * 73856093) ^ (k * 19349663)) & 0xFFFF) / 65535.0


static func _col(hexs: String, fallback: Color) -> Color:
	if hexs.length() == 6 and hexs.is_valid_hex_number():
		return Color.html(hexs)
	return fallback


## Stil (fasadens shader) och väggfärg ur typ, material, läge och frö.
static func _style(b: Dictionary) -> Array:
	var t := String(b.get("t", "yes"))
	var s := int(b.get("s", 0))
	var r := _hash(s, 5)
	var mat := String(b.get("m", ""))
	var lv := int(b.get("lv", 1))
	var st := 0
	var pal: Array = PAL_CITY
	if t in ["church", "cathedral", "chapel"]:
		st = 5
		pal = PAL_BRICK
	elif mat == "glass" or (t == "office" and lv >= 6) or (lv >= 10 and r < 0.4):
		st = 4
		pal = PAL_GLASS
	elif t in ["industrial", "warehouse", "sports_hall", "garages", "garage", "storage_tank", "service", "roof", "carport"] or (t == "retail" and lv <= 2 and not b.has("ci")):
		st = 3
		pal = PAL_IND
	elif b.has("lo"):
		st = 2 if r < 0.78 else 1
		pal = PAL_WOOD if st == 2 else PAL_BRICK
	elif mat == "brick":
		st = 1
		pal = PAL_BRICK
	elif mat in ["plaster", "stone", "granite"]:
		st = 0
	elif t in ["school", "hospital", "public", "university"]:
		st = 1 if r < 0.6 else 0
		pal = PAL_BRICK if st == 1 else PAL_CITY
	elif b.has("ci") and t in ["retail", "commercial"] and absf(_area(_pts(b["p"]))) > 2500.0:
		# stora varuhus och gallerior i stan: tegel (som 60-talets varuhus), inte ljus puts över ett helt kvarter
		st = 1
		pal = PAL_BRICK
	elif b.has("ci"):
		st = 0 if r < 0.72 else 1
		pal = PAL_CITY if st == 0 else PAL_BRICK
	elif b.has("su") or t in ["apartments", "residential"]:
		st = 1 if r < 0.5 else (6 if r < 0.8 else 0)
		pal = PAL_BRICK if st == 1 else (PAL_CONC if st == 6 else PAL_CITY)
	else:
		if absf(_area(_pts(b["p"]))) > 1800.0:
			st = 3
			pal = PAL_IND
	if b.has("st"):
		st = int(b["st"])
		pal = [PAL_CITY, PAL_BRICK, PAL_WOOD, PAL_IND, PAL_GLASS, PAL_BRICK, PAL_CONC][clampi(st, 0, 6)]
	var c: Color = pal[int(_hash(s, 9) * pal.size()) % pal.size()]
	c = _col(String(b.get("c", "")), c)
	# riktig puts och sten reflekterar högst ungefär hälften: ljusare blir vitt i lågt solljus
	var mxc := maxf(c.r, maxf(c.g, c.b))
	if mxc > 0.74:
		c = Color(c.r * 0.74 / mxc, c.g * 0.74 / mxc, c.b * 0.74 / mxc)
	var shop := 1 if b.has("ci") and st in [0, 1] and ((lv >= 3 and _hash(s, 11) < 0.65) or t in ["retail", "commercial"]) else 0
	return [st, c, shop]


func _building(b: Dictionary, walls: SurfaceTool, roofs: SurfaceTool) -> int:
	var pts := _pts(b["p"])
	if pts.size() < 3:
		return 0
	if _area(pts) < 0.0:
		pts.reverse()
	var holes: Array = []
	for hf in b.get("ho", []):
		var hp := _pts(hf)
		if hp.size() >= 3:
			if _area(hp) > 0.0:
				hp.reverse() # hålen åt andra hållet: väggarna vänder in mot gården
			holes.append(hp)
	var s := int(b.get("s", 0))
	var h := float(b["h"])
	var lv := maxi(1, int(b.get("lv", 1)))
	var y0 := float(b.get("mh", -0.6))
	var roof := String(b.get("r", "flat"))
	var sty := _style(b)
	var st: int = sty[0]
	var col: Color = (sty[1] as Color).srgb_to_linear()
	col.a = (float(st) + 16.0 * float(sty[2])) / 64.0
	# rektangeln längs längsta sidan, eller längs ax (gatans riktning: fastigheter i ett kvarter, nocken längs gatan)
	var fr := _frame(pts)
	if b.has("ax"):
		fr = _frame_axis(pts, Vector2(float(b["ax"][0]), float(b["ax"][1])).normalized())
	var hw: float = fr[3]
	# oregelbundna grundplaner (förskjutna radhus, L-hus): taket följer avståndet till närmaste vägg ("skel"),
	# ett valmat tak över vilken form som helst; mycket konstiga former får platt tak
	var rect := absf(_area(pts)) / (4.0 * float(fr[2]) * hw)
	var per := 0.0
	for i in pts.size():
		per += pts[i].distance_to(pts[(i + 1) % pts.size()])
	# kvarter med gård (hål): taket följer avståndet till närmaste vägg, ute och mot gården (sadeltak runt gården);
	# innerstadens kvarter (ci) får det även om formen är oregelbunden
	var pitched := roof != "flat" and roof != "pyramidal" and not b.has("ax")
	if pitched and (b.has("rk") and (rect < 0.86 or not holes.is_empty())):
		roof = "skel"
	elif pitched and b.has("ci") and h < 28.0 and rect > 0.2 and (rect < 0.86 or not holes.is_empty()):
		roof = "skel"
	elif pitched and rect < (0.95 if pts.size() > 5 else 0.86):
		roof = "skel" if rect > 0.35 and holes.is_empty() and (b.has("lo") or h < 14.0) else "flat"
	elif pitched and not holes.is_empty():
		roof = "flat"
	var low := b.has("lo")
	var tanp := 0.52 if low else (0.85 if b.has("ci") else 0.6)
	var rise := minf(hw * tanp, 4.0 if low else 7.5)
	if b.has("rh"):
		rise = float(b["rh"])
	if roof == "pyramidal":
		rise = maxf(rise, hw * 1.2)
	if roof == "skel":
		# ungefär halva flygelns bredd: nettoyta genom hela omkretsen (gårdarna medräknade)
		var net := absf(_area(pts))
		var pall := per
		for hp in holes:
			net -= absf(_area(hp))
			for i in (hp as PackedVector2Array).size():
				pall += (hp[i] as Vector2).distance_to(hp[(i + 1) % hp.size()])
		rise = minf(maxf(net, 1.0) / maxf(pall, 1.0) * tanp, 4.0 if low else 7.5)
	var eave := h
	if roof != "flat" and not b.has("rh") and not low:
		eave = maxf(h - rise * 0.5, h * 0.6) # höjden i datan är till nocken: takfoten lite lägre
	var fh := (eave - maxf(y0, 0.0)) / float(lv)
	if roof == "skel" or (roof != "flat" and pts.size() > 4):
		# lutande tak: väggarnas krön följer takytan längs hela kanten, inte bara i hörnen (annars sågtänder där
		# grundplanen viker in från ramen)
		var dp := PackedVector2Array()
		_densify(dp, pts, 3.0)
		pts = dp
		for hi in holes.size():
			var dh := PackedVector2Array()
			_densify(dh, holes[hi], 3.0)
			holes[hi] = dh
	var info := [roof, fr[0], fr[1], fr[2], hw, eave, rise, pts, tanp, holes]
	var n := 0
	var rings: Array = [pts]
	rings.append_array(holes)
	for ring in rings:
		var rp: PackedVector2Array = ring
		var u := 0.0
		for i in rp.size():
			var a := rp[i]
			var c := rp[(i + 1) % rp.size()]
			var L := a.distance_to(c)
			if L < 0.05:
				continue
			var d := (c - a) / L
			var nrm := Vector3(d.y, 0, -d.x)
			var ta := _roof_y(info, a)
			var tc := _roof_y(info, c)
			var q := [Vector3(a.x, y0, a.y), Vector3(c.x, y0, c.y), Vector3(c.x, tc, c.y), Vector3(a.x, ta, a.y)]
			var uvs := [Vector2(u, y0), Vector2(u + L, y0), Vector2(u + L, tc), Vector2(u, ta)]
			for k in [0, 1, 2, 0, 2, 3]:
				walls.set_color(col)
				walls.set_normal(nrm)
				walls.set_uv(uvs[k])
				walls.set_uv2(Vector2(float(s % 997) + 1000.0 * floorf(eave * 10.0), fh)) # frö + takfotens höjd (dm)
				walls.add_vertex(q[k])
			u += L
			n += 1
	_roof(b, roofs, pts, holes, info, s, st, low)
	return n


static func _frame(pts: PackedVector2Array) -> Array:
	var best := 0.0
	var ax := Vector2.RIGHT
	for i in pts.size():
		var e := pts[(i + 1) % pts.size()] - pts[i]
		if e.length() > best:
			best = e.length()
			ax = e.normalized()
	var fr := _frame_axis(pts, ax)
	if float(fr[5]) > float(fr[4]):
		# längsta kanten var inte husets längd (oregelbunden form): byt axlar
		return [Vector2(-ax.y, ax.x), fr[1], fr[3], fr[2]]
	return [fr[0], fr[1], fr[2], fr[3]]


## Rektangeln runt grundplanen längs axeln ax: [ax, mitt, halv längd längs ax, halv bredd, halv längd, halv bredd]
## (de två sista före max, för _frame).
static func _frame_axis(pts: PackedVector2Array, ax: Vector2) -> Array:
	var ay := Vector2(-ax.y, ax.x)
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for q in pts:
		var l := Vector2(q.dot(ax), q.dot(ay))
		mn = mn.min(l)
		mx = mx.max(l)
	var cl := (mn + mx) * 0.5
	var ctr := ax * cl.x + ay * cl.y
	var hl := (mx.x - mn.x) * 0.5
	var hw := (mx.y - mn.y) * 0.5
	return [ax, ctr, maxf(hl, 0.5), maxf(hw, 0.5), hl, hw]


## Takets höjd i en punkt (lokal grundplan): fältet för taktypen över rektangeln.
static func _roof_y(info: Array, q: Vector2) -> float:
	var roof: String = info[0]
	var eave: float = info[5]
	if roof == "flat":
		return eave
	var ax: Vector2 = info[1]
	var ctr: Vector2 = info[2]
	var hl: float = info[3]
	var hw: float = info[4]
	var rise: float = info[6]
	var l := q - ctr
	var u := absf(l.dot(ax))
	var v := l.dot(Vector2(-ax.y, ax.x))
	var av := absf(v)
	if roof == "skel":
		var dmin := 1e9
		var rings: Array = [info[7]]
		rings.append_array(info[9])
		for ring in rings:
			var pp: PackedVector2Array = ring
			for i in pp.size():
				var a := pp[i]
				var b := pp[(i + 1) % pp.size()]
				var ab := b - a
				var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
				dmin = minf(dmin, q.distance_to(a + ab * t))
		return eave + minf(rise, dmin * float(info[8]))
	match roof:
		"gabled", "saltbox", "gambrel", "round":
			return eave + rise * clampf(1.0 - av / hw, 0.0, 1.0)
		"pyramidal", "cone", "dome":
			return eave + rise * clampf(1.0 - maxf(u / hl, av / hw), 0.0, 1.0)
		"skillion":
			return eave + rise * clampf((v + hw) / (2.0 * hw), 0.0, 1.0)
	# valmat (hipped, mansard, half-hipped ...): lika lutning åt alla håll, nocken längs mitten
	var k := rise / hw
	return eave + minf(rise, minf(k * maxf(hw - av, 0.0), k * maxf(hl - u, 0.0)))


static func _inside(q: Vector2, pts: PackedVector2Array, holes: Array) -> bool:
	if not Geometry2D.is_point_in_polygon(q, pts):
		return false
	for hp in holes:
		if Geometry2D.is_point_in_polygon(q, hp):
			return false
	return true


func _roof(b: Dictionary, st_r: SurfaceTool, pts: PackedVector2Array, holes: Array, info: Array, s: int, st: int, low: bool) -> void:
	var roof: String = info[0]
	var eave: float = info[5]
	var rc: Color
	if roof == "flat":
		rc = ROOF_FLAT[int(_hash(s, 21) * ROOF_FLAT.size()) % ROOF_FLAT.size()]
	elif low or st == 2 or not b.has("ci") or b.has("rt"):
		rc = ROOF_TILE[int(_hash(s, 21) * ROOF_TILE.size()) % ROOF_TILE.size()]
	else:
		rc = ROOF_TIN[int(_hash(s, 21) * ROOF_TIN.size()) % ROOF_TIN.size()]
	rc = _col(String(b.get("rc", "")), rc)
	# takets material (roof.gdshader läser sorten ur alfa)
	var ar0 := absf(_area(pts))
	if roof == "flat":
		var hr := _hash(s, 23)
		rc.a = 0.85 if (hr < 0.07 and ar0 > 300.0) else (0.3 if hr < 0.45 else 0.1)
	elif low or st == 2 or not b.has("ci") or b.has("rt"):
		rc.a = 0.7 if _hash(s, 24) < 0.8 else 0.5
	else:
		rc.a = 0.5
	if b.has("rc") and String(b["rc"]).begins_with("5e8"):
		rc.a = 0.5 # koppar: falsad
	var tri := PackedInt32Array()
	var all := PackedVector2Array(pts)
	if roof == "flat" and holes.is_empty():
		tri = Geometry2D.triangulate_polygon(pts)
	else:
		for hp in holes:
			all.append_array(hp)
		if roof == "skel":
			# offsetringar: varje ring ligger på ett känt avstånd från väggarna (= en höjd), den sista före
			# försvinnandet är nocken; trianguleras rakt utan sågtänder
			all.append_array(_skel_points(pts, holes, float(info[6]) / float(info[8])))
		elif roof != "flat":
			# punkter inuti: längs nocken och i ett glest rutnät, så att fältets plan blir rätt
			var ax: Vector2 = info[1]
			var ctr: Vector2 = info[2]
			var hl: float = info[3]
			var hw: float = info[4]
			var ay := Vector2(-ax.y, ax.x)
			var step := clampf(minf(hl, hw) * 0.5, 1.0, 4.0)
			var ru := -hl
			while ru <= hl + 0.01:
				for rv in [-hw * 0.5, 0.0, hw * 0.5]:
					var q: Vector2 = ctr + ax * ru + ay * float(rv)
					if _inside(q, pts, holes):
						all.append(q)
				ru += step
			# valmade tak: där nocken slutar
			if not roof in ["gabled", "saltbox", "gambrel", "round", "skillion"]:
				for sg in [-1.0, 1.0]:
					var q2: Vector2 = ctr + ax * maxf(hl - hw, 0.0) * sg
					if _inside(q2, pts, holes):
						all.append(q2)
		var dt := Geometry2D.triangulate_delaunay(all)
		for k in range(0, dt.size() - 2, 3):
			var cc := (all[dt[k]] + all[dt[k + 1]] + all[dt[k + 2]]) / 3.0
			if _inside(cc, pts, holes):
				tri.append(dt[k])
				tri.append(dt[k + 1])
				tri.append(dt[k + 2])
	for k in range(0, tri.size() - 2, 3):
		var a := all[tri[k]]
		var bb := all[tri[k + 1]]
		var c := all[tri[k + 2]]
		var va := Vector3(a.x, _roof_y(info, a), a.y)
		var vb := Vector3(bb.x, _roof_y(info, bb), bb.y)
		var vc := Vector3(c.x, _roof_y(info, c), c.y)
		var nn := (vb - va).cross(vc - va)
		if nn.length() < 1e-6:
			continue
		if nn.y < 0.0:
			var t := vb
			vb = vc
			vc = t
			nn = -nn
		Geo.tri(st_r, va, vb, vc, nn.normalized(), rc)
	# skorstenar på nocken (sadel- och valmade tak på flerbostadshus och i innerstaden): 1–2 stycken, tegel eller puts
	if roof in ["gabled", "hipped", "half-hipped", "mansard"] and not low and absf(_area(pts)) > 60.0:
		var axc: Vector2 = info[1]
		var ctc: Vector2 = info[2]
		var hlc: float = info[3]
		var ayc := Vector2(-axc.y, axc.x)
		var ncs := 1 + int(_hash(s, 81) * 2.0)
		for i in ncs:
			var u := hlc * (0.25 + 0.5 * _hash(s, 82 + i)) * (1.0 if i == 0 else -1.0)
			var q := ctc + axc * u + ayc * (_hash(s, 84 + i) - 0.5) * 1.2
			if not _inside(q, pts, holes):
				continue
			var ry := _roof_y(info, q)
			var cc := Color(0.42, 0.2, 0.15, 0.0) if _hash(s, 86 + i) < 0.6 else Color(0.6, 0.58, 0.55, 0.0)
			var chh := 1.1 + _hash(s, 88 + i) * 0.6
			_box(st_r, Vector3(q.x, ry + chh * 0.5 - 0.3, q.y), Vector3(axc.x, 0, axc.y) * 0.9, Vector3(ayc.x, 0, ayc.y) * 0.6, chh * 0.5 + 0.3, cc)
	if b.has("gb") and roof != "flat":
		_gables(b, st_r, pts, info, rc)
	if roof == "flat" and b.has("rp"):
		for rq in b["rp"]:
			_roof_parking(st_r, _pts(rq), eave, s)
	if roof == "flat":
		# takkant (en låg mur runt taket) och teknikrum/fläktar på större tak
		var pc := rc.lightened(0.18)
		pc.a = 0.0
		for i in pts.size():
			var a := pts[i]
			var c := pts[(i + 1) % pts.size()]
			if a.distance_to(c) < 0.1:
				continue
			var d := (c - a).normalized()
			var nrm := Vector3(d.y, 0, -d.x)
			var half := Vector3(c.x - a.x, 0, c.y - a.y) * 0.5
			var mid := Vector3((a.x + c.x) * 0.5, eave + 0.25, (a.y + c.y) * 0.5)
			Geo.quad(st_r, mid, half, Vector3(0, -0.25, 0), pc)
			Geo.quad(st_r, mid + Vector3(0, 0.25, 0) - nrm * 0.12, half, nrm * 0.12, pc.lightened(0.1))
		var ar := absf(_area(pts))
		# solpaneler på en del större platta tak: rader inne på taket, en bit från kanten
		if ar > 220.0 and _hash(s, 27) < 0.07 and not b.has("rp"):
			var axp: Vector2 = info[1]
			var ctp: Vector2 = info[2]
			var ayp := Vector2(-axp.y, axp.x)
			var hlp := float(info[3]) - 2.0
			var hwp := float(info[4]) - 2.0
			var rowz := -hwp
			while rowz < hwp - 1.0:
				var ux := -hlp
				while ux < hlp - 1.0:
					var q := ctp + axp * (ux + 0.5) + ayp * (rowz + 0.85)
					if _inside(q, pts, holes) and _inside(q + axp * 0.6, pts, holes) and _inside(q - axp * 0.6, pts, holes):
						Geo.quad(st_r, Vector3(q.x, eave + 0.45, q.y), Vector3(axp.x, 0, axp.y) * 0.5, Vector3(-ayp.x, 0, -ayp.y) * 0.85, Color(0.1, 0.12, 0.2, 0.95), 1.0)
					ux += 1.05
				rowz += 2.6
		if ar > 250.0:
			var ax2: Vector2 = info[1]
			var ctr2: Vector2 = info[2]
			var nb := 1 + int(_hash(s, 31) * minf(4.0, ar / 400.0))
			for i in nb:
				var q := ctr2 + ax2 * (float(info[3]) * (_hash(s, 40 + i) - 0.5) * 1.2) + Vector2(-ax2.y, ax2.x) * (float(info[4]) * (_hash(s, 50 + i) - 0.5) * 1.2)
				if not _inside(q, pts, holes):
					continue
				var bw := 1.2 + _hash(s, 60 + i) * 3.0
				var bh := 1.0 + _hash(s, 70 + i) * 1.8
				_box(st_r, Vector3(q.x, eave + bh * 0.5, q.y), Vector3(ax2.x, 0, ax2.y) * bw, Vector3(-ax2.y, 0, ax2.x) * bw * 0.7, bh * 0.5, Color(0.62, 0.62, 0.6, 0.0) if i % 2 == 0 else Color(0.5, 0.5, 0.5, 0.0))


## Punkter för ett tak som följer avståndet till närmaste vägg: grundplanen (med gårdarna) krympt steg för steg
## (Clipper, geringshörn), ringarnas hörn tätade längs långa kanter, och den sista ringen före försvinnandet
## (nocken, binärsökt). cap: djupet där taket planar ut (höjden är nådd).
static func _skel_points(pts: PackedVector2Array, holes: Array, cap: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var stp := maxf(cap / 2.0, 1.5) # takytorna är plana: en mellanring räcker för valv och vinklar
	# takfoten tätad som ringarna (annars solfjädrar från hörnen: sågtänder längs takfoten)
	for r in [pts] + holes:
		var tmp := PackedVector2Array()
		_densify(tmp, r, 3.0)
		for q in tmp:
			if not (r as PackedVector2Array).has(q):
				out.append(q)
	var last := 0.0
	var dd := stp
	while dd < 60.0:
		var rings := _shrunk(pts, holes, minf(dd, cap))
		if rings.is_empty():
			break
		last = minf(dd, cap)
		for r in rings:
			_densify(out, r, 3.0)
		if dd >= cap:
			return out
		dd += stp
	# nocken: djupet där formen försvinner, mellan last och last + stp
	var lo := last
	var hi := last + stp
	for it in 3:
		var mid := (lo + hi) * 0.5
		if _shrunk(pts, holes, mid).is_empty():
			hi = mid
		else:
			lo = mid
	for r in _shrunk(pts, holes, lo):
		_densify(out, r, 2.0)
	return out


static func _shrunk(pts: PackedVector2Array, holes: Array, d: float) -> Array:
	var cur: Array = []
	# punkterna får sin höjd ur avståndsfältet (_roof_y): ringarnas varv spelar ingen roll, bara att de finns
	for poly in Geometry2D.offset_polygon(pts, -d, Geometry2D.JOIN_MITER):
		cur.append(poly)
	for hp in holes:
		var grown: Array = Geometry2D.offset_polygon(hp, d, Geometry2D.JOIN_MITER)
		for g in grown:
			var nxt: Array = []
			for c in cur:
				for r in Geometry2D.clip_polygons(c, g):
					nxt.append(r)
			cur = nxt
	return cur


static func _densify(out: PackedVector2Array, ring: PackedVector2Array, step: float) -> void:
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		out.append(a)
		var n := int(a.distance_to(b) / step)
		for k in range(1, n):
			out.append(a.lerp(b, float(k) / float(n)))


## Låda: c = mitten, u och v = hela sidorna, hh = halva höjden.
static func _box(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, hh: float, col: Color) -> void:
	var up := Vector3(0, hh, 0)
	Geo.quad(st, c + up, u * 0.5, -v * 0.5, col)
	for sg in [-1.0, 1.0]:
		Geo.quad(st, c + v * 0.5 * sg, u * 0.5 * sg, up, col.darkened(0.12))
		Geo.quad(st, c + u * 0.5 * sg, -v * 0.5 * sg, up, col.darkened(0.2))


static func _area(pts: PackedVector2Array) -> float:
	var s := 0.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


const CAR_COLS := [Color(0.85, 0.85, 0.86), Color(0.08, 0.08, 0.09), Color(0.45, 0.47, 0.5), Color(0.6, 0.1, 0.1),
	Color(0.12, 0.2, 0.4), Color(0.7, 0.7, 0.72), Color(0.25, 0.27, 0.3), Color(0.9, 0.9, 0.88)]


## Parkeringsdäck på taket (OSM parking=rooftop): asfalt, vita rutor 2,5 x 5 m i dubbelrader längs ytans längsta
## kant, bilar på en del av platserna och lyktstolpar. pts i husets lokala koordinater.
static func _roof_parking(st: SurfaceTool, pts: PackedVector2Array, y0: float, s: int) -> void:
	if pts.size() < 3:
		return
	var y := y0 + 0.04
	var tri := Geometry2D.triangulate_polygon(pts)
	var asph := Color(0.2, 0.2, 0.21, 0.0)
	for k in range(0, tri.size() - 2, 3):
		var a := pts[tri[k]]
		var b := pts[tri[k + 1]]
		var c := pts[tri[k + 2]]
		Geo.tri(st, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), Vector3.UP, asph)
	# huvudaxel = längsta kanten
	var ax := Vector2.RIGHT
	var bl := 0.0
	for i in pts.size():
		var d := pts[(i + 1) % pts.size()] - pts[i]
		if d.length() > bl:
			bl = d.length()
			ax = d / bl
	var ay := Vector2(-ax.y, ax.x)
	var o := pts[0]
	var umin := 1e9
	var umax := -1e9
	var vmin := 1e9
	var vmax := -1e9
	for q in pts:
		umin = minf(umin, (q - o).dot(ax))
		umax = maxf(umax, (q - o).dot(ax))
		vmin = minf(vmin, (q - o).dot(ay))
		vmax = maxf(vmax, (q - o).dot(ay))
	var white := Color(0.85, 0.85, 0.82, 0.0)
	var A := Vector3(ax.x, 0, ax.y)
	var B := Vector3(ay.x, 0, ay.y)
	# moduler tvärs axeln: rad (5 m) + rad (5 m) + körbana (6 m) = 16 m
	var v := vmin + 1.0
	var row := 0
	while v + 5.0 <= vmax - 0.5:
		var rv := v + 2.5
		var u := umin + 1.5
		var slot := 0
		while u + 2.5 <= umax - 1.5:
			var cq := o + ax * (u + 1.25) + ay * rv
			if Geometry2D.is_point_in_polygon(cq + ax * 1.1 + ay * 2.3, pts) and Geometry2D.is_point_in_polygon(cq - ax * 1.1 - ay * 2.3, pts):
				# skiljelinje vid rutans ena sida
				var lq := o + ax * u + ay * rv
				Geo.quad(st, Vector3(lq.x, y + 0.01, lq.y), B * 2.4, A * 0.06, white)
				var hs := _hash(s * 31 + row * 101 + slot, 91)
				if hs < 0.62:
					var cc: Color = CAR_COLS[int(_hash(s * 17 + row * 7 + slot, 92) * CAR_COLS.size()) % CAR_COLS.size()]
					cc.a = 0.0
					var cp := Vector3(cq.x, y, cq.y)
					_box(st, cp + Vector3(0, 0.38, 0), B * 4.3, A * 1.8, 0.36, cc)
					var gl := Color(0.12, 0.14, 0.17, 0.0)
					_box(st, cp + Vector3(0, 0.98, 0) - B * 0.15, B * 2.4, A * 1.64, 0.24, gl)
					_box(st, cp + Vector3(0, 1.23, 0) - B * 0.15, B * 2.1, A * 1.6, 0.02, cc)
			u += 2.5
			slot += 1
		# vartannat radpar har körbana efter sig
		v += 5.0 if row % 2 == 0 else 11.0
		row += 1
	# lyktstolpar i ett 18 m-rutnät
	var pole := Color(0.4, 0.41, 0.43, 0.0)
	var pu := umin + 9.0
	while pu < umax - 3.0:
		var pv := vmin + 10.5
		while pv < vmax - 3.0:
			var pq := o + ax * pu + ay * pv
			if Geometry2D.is_point_in_polygon(pq, pts):
				_box(st, Vector3(pq.x, y + 3.0, pq.y), A * 0.16, B * 0.16, 3.0, pole)
				_box(st, Vector3(pq.x, y + 6.0, pq.y), A * 1.0, B * 0.3, 0.08, pole)
			pv += 18.0
		pu += 18.0


## Jugendgavlar (b.gb = antal) på fasaden mot b.sa (annars den längsta): murade gavlar som reser sig över takfoten
## med svängd kontur (skuldror, S-kurva, krön), fönster i två rader och ett tvärtak in i huvudtaket.
func _gables(b: Dictionary, st: SurfaceTool, _dense: PackedVector2Array, info: Array, rc: Color) -> void:
	var eave: float = info[5]
	# grundplanens egna hörn (väggarna är tätade för taket)
	var pts := _pts(b["p"])
	if _area(pts) < 0.0:
		pts.reverse()
	var n := int(b["gb"])
	var best := -1
	var bs := -1e9
	var target := Vector2.ZERO
	var has_t := b.has("sa")
	if has_t:
		target = Vector2(float(b["sa"][0]), float(b["sa"][1]))
	for i in pts.size():
		var a := pts[i]
		var c := pts[(i + 1) % pts.size()]
		var L := a.distance_to(c)
		if L < 6.0:
			continue
		var d := (c - a) / L
		var out := Vector2(d.y, -d.x)
		var sc := L
		if has_t:
			sc = out.dot((target - (a + c) * 0.5).normalized()) * 100.0 + L * 0.2
		if sc > bs:
			bs = sc
			best = i
	if best < 0:
		return
	var a := pts[best]
	var c := pts[(best + 1) % pts.size()]
	var L := a.distance_to(c)
	var d := (c - a) / L
	var out2 := Vector2(d.y, -d.x)
	var T := Vector3(d.x, 0, d.y)
	var O := Vector3(out2.x, 0, out2.y)
	var wc: Color = _style(b)[1]
	wc.a = 0.0
	var dark := Color(0.1, 0.1, 0.12, 0.0)
	var trim := wc.lightened(0.25)
	for k in n:
		var w := minf(L / float(n) * 0.45, 8.5)
		var gh := w * 1.05
		var m2 := a + d * L * (float(k) + 0.5) / float(n)
		var base := Vector3(m2.x, eave, m2.y) + O * 0.06
		# kontur (x längs fasaden, y uppåt), från vänster fot medurs till höger fot
		var outline := [[-0.5, 0.0], [-0.5, 0.42], [-0.44, 0.5], [-0.34, 0.6], [-0.3, 0.72], [-0.2, 0.82], [-0.12, 0.92],
			[-0.12, 1.0], [0.12, 1.0], [0.12, 0.92], [0.2, 0.82], [0.3, 0.72], [0.34, 0.6], [0.44, 0.5], [0.5, 0.42], [0.5, 0.0]]
		var poly := PackedVector2Array()
		for q in outline:
			poly.append(Vector2(float(q[0]) * w, float(q[1]) * gh))
		var tri := Geometry2D.triangulate_polygon(poly)
		for t in range(0, tri.size() - 2, 3):
			var vs: Array = []
			for kk in 3:
				var q: Vector2 = poly[tri[t + kk]]
				vs.append(base + T * q.x + Vector3(0, q.y, 0))
			Geo.tri(st, vs[0], vs[1], vs[2], O, wc)
			Geo.tri(st, vs[0], vs[1], vs[2], -O, wc.darkened(0.2))
		# krönets list och tjocklek längs konturen
		for i in poly.size() - 1:
			var p0 := base + T * poly[i].x + Vector3(0, poly[i].y, 0)
			var p1 := base + T * poly[i + 1].x + Vector3(0, poly[i + 1].y, 0)
			var mid := (p0 + p1) * 0.5
			var half := (p1 - p0) * 0.5
			var nrm := half.cross(O).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			Geo.quad(st, mid - O * 0.25, half, O * 0.3, trim)
		# fönster: två rader (tre nere, två uppe) och ett runt överst
		for row in [[0.12, 3, 0.16], [0.4, 2, 0.13]]:
			var y := float(row[0]) * gh
			var cnt := int(row[1])
			for j in cnt:
				var x := (float(j) - float(cnt - 1) * 0.5) * w * 0.24
				Geo.quad(st, base + O * 0.1 + T * x + Vector3(0, y + gh * 0.1, 0), T * w * float(row[2]) * 0.5, Vector3(0, -gh * 0.09, 0), dark)
		Geo.quad(st, base + O * 0.1 + Vector3(0, gh * 0.72, 0), T * w * 0.06, Vector3(0, -w * 0.06, 0), dark)
		# tvärtak bakom gaveln: nock från krönet in mot mitten, ner till takfoten vid skuldrorna
		var depth := minf(float(info[4]), gh * 1.4)
		var top := base + Vector3(0, gh * 0.9, 0) - O * 0.3
		var back := top - O * depth
		var lft := base + T * (-0.5 * w) + Vector3(0, gh * 0.42, 0) - O * 0.3
		var rgt := base + T * (0.5 * w) + Vector3(0, gh * 0.42, 0) - O * 0.3
		var lb := lft - O * depth + Vector3(0, -gh * 0.2, 0)
		var rb := rgt - O * depth + Vector3(0, -gh * 0.2, 0)
		var rr := rc
		rr.a = 0.0
		for f in [[top, lft, lb, back], [top, back, rb, rgt]]:
			var nn := ((f[1] as Vector3) - (f[0] as Vector3)).cross((f[2] as Vector3) - (f[0] as Vector3)).normalized()
			if nn.y < 0.0:
				nn = -nn
			Geo.tri(st, f[0], f[1], f[2], nn, rr)
			Geo.tri(st, f[0], f[2], f[3], nn, rr)

