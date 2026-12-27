extends RefCounted
## Gamla skåp och förvaring från prästgården (lokalt: baksidan mot väggen vid -z, framsidan mot +z, origo på
## golvet mitt under möbeln).
##   0: tvättkommod, gräddvit målning som flagnar, vit marmorskiva med stänkskydd, porslinsfat och kanna.
##   1: högt klädskåp med två fyllningsdörrar, kornisch och sockel. Högra dörren är en egen nod ("Door") på
##      sitt gångjärn och kan glida upp (spöket door_open); därinne hänger en vit klänning.
##   2: allmogekista, blågrön målning med rosmålning, välvt lock, järnband och handtag.
##   3: byrå med tre lådrader och en hög snidad spegel ovanpå (riktig spegelyta).
##   4: hög golvspegel i snidad ram med krön, på svarvade stolpar och fötter (riktig spegelyta).
##   5: lågt enlucksskåp i mörkt trä, skivan 0,69 m över golvet.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const F = preload("res://content/kinds/_shared/furn.gd")

const WARD_W := 1.1
const WARD_D := 0.56
const WARD_H := 2.06
const DOOR_W := 0.507
const DOOR_Y0 := 0.16
const DOOR_Y1 := 1.86


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 5)
	var paint := F.color_param(p.get("paint", []), Color(0.27, 0.4, 0.42))
	var key := "old_cabinet:%d" % v + (":" + paint.to_html(false) if v == 2 else "")
	var root := Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(v, style, paint))
	match v:
		2:
			var initials: String = String(p.get("initials", "")).strip_edges().left(8)
			if not initials.is_empty():
				_chest_initials(root, initials, paint)
		1:
			var pivot := Node3D.new()
			pivot.name = "Door"
			pivot.position = Vector3(DOOR_W + 0.004, DOOR_Y0, WARD_D * 0.5 + 0.012)
			var dm := MeshInstance3D.new()
			dm.mesh = style.cached("old_cabinet_door", func() -> ArrayMesh: return _ward_door(style))
			pivot.add_child(dm)
			root.add_child(pivot)
			root.set_meta("door_open", 1.65)
			Wear.seed_node(dm, String(e.get("id", "")))
		3:
			Prop.add_reflect(root, {"at": [0, 1.3, -0.17], "size": [0.54, 0.7], "kind": "mirror", "wear": 0.4, "strength": 0.85}, style)
			root.set_meta("mirror_size", Vector2(0.54, 0.7))
		4:
			Prop.add_reflect(root, {"at": [0, 1.0, 0.012], "size": [0.48, 1.28], "kind": "mirror", "wear": 0.45, "strength": 0.85}, style)
			root.set_meta("mirror_size", Vector2(0.48, 1.28))
	return root


static func _build(v: int, style: Object, paint: Color = Color(0.27, 0.4, 0.42)) -> ArrayMesh:
	var S := F.surfaces()
	match v:
		0:
			_washstand(S)
		1:
			_wardrobe(S)
		2:
			S["paint_col"] = [paint.r, paint.g, paint.b]
			S["paint_cond"] = 0.75
			_chest(S)
		3:
			_dresser(S)
		4:
			_standing_mirror(S)
		5:
			_low_cabinet(S)
	return F.commit(S, style, 0.5)


static func _low_cabinet(s: Dictionary) -> void:
	var wood: SurfaceTool = s["wood"]
	var walnut: Color = Color(0.26, 0.15, 0.08)
	Geo.box(wood, Vector3(0, 0.344, 0), Vector3(0.27, 0.285, 0.205), walnut)
	F.moulding(wood, Vector3(0, 0.073, 0), 0.275, 0.21, [[0.008, 0.018], [0.002, 0.013]], walnut.darkened(0.14), false)
	F.moulding(wood, Vector3(0, 0.644, 0), 0.28, 0.21, [[0.005, 0.014], [0.017, 0.019]], walnut, true)
	Geo.box(s["gloss"], Vector3(0, 0.677, 0.008), Vector3(0.302, 0.013, 0.229), walnut)
	F.panel(wood, Vector3(0, 0.343, 0.212), 0.24, 0.237, walnut.lightened(0.04), 0.042, 0.01)
	F.ball(s["brass"], Vector3(-0.177, 0.36, 0.23), 0.014, Color.WHITE, 10)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			F.turned_leg(wood, Vector3(side * 0.228, 0, end * 0.164), 0.078, 0.029, walnut, 0.022)


## Mörka tecken och en ljus snittyta i nederkanten ger intryck av ristning i kistan.
static func _chest_initials(root: Node3D, text: String, paint: Color) -> void:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Serif", "Liberation Serif", "serif"])
	for edge: int in range(2):
		var letters: Label3D = Label3D.new()
		letters.font = font
		letters.font_size = 56
		letters.pixel_size = 0.00052 if text.length() <= 4 else 0.0004
		letters.outline_size = 0
		letters.text = text
		letters.shaded = true
		letters.double_sided = false
		letters.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		letters.modulate = paint.lightened(0.27) if edge == 0 else paint.darkened(0.64)
		letters.position = Vector3(0, 0.27 + edge * 0.0015, 0.264 + edge * 0.0004)
		root.add_child(letters)


## Marmor: vit med grå, slingrande ådror.
static func _marble(q: Vector3) -> Color:
	var base := Color(0.92, 0.91, 0.88)
	var t := q.x * 6.0 + sin(q.z * 14.0 + q.x * 3.0) * 1.3 + sin(q.x * 23.0 - q.z * 7.0) * 0.35 + q.y * 9.0
	var vein := absf(sin(t * 2.2))
	if vein < 0.06:
		return Color(0.55, 0.55, 0.56)
	if vein < 0.16:
		return base.darkened(0.12)
	var t2 := absf(sin(q.z * 9.0 - q.x * 11.0 + sin(q.x * 31.0) * 0.5))
	if t2 < 0.04:
		return base.darkened(0.2)
	return base.darkened(0.03 * sin(q.x * 40.0 + q.z * 17.0))


## Tvättkommod: låda och två luckor, marmorskiva och stänkskydd, fat och kanna.
static func _washstand(S: Dictionary) -> void:
	var pt: SurfaceTool = S["paint"]
	var W := Color.WHITE
	var hw := 0.43
	var hd := 0.23
	var top := 0.78
	# stomme, sockel och list
	Geo.box(pt, Vector3(0, (top - 0.03 + 0.1) * 0.5, 0), Vector3(hw, (top - 0.03 - 0.1) * 0.5, hd), W)
	Geo.box(pt, Vector3(0, 0.05, 0.005), Vector3(hw + 0.01, 0.05, hd + 0.01), W)
	F.moulding(pt, Vector3(0, 0.1, 0.0), hw, hd, [[0.01, 0.014], [0.008, 0.008]], W, false)
	F.moulding(pt, Vector3(0, top - 0.05, 0.0), hw, hd, [[0.008, 0.006], [0.012, 0.014]], W, false)
	# låda och två luckor med fyllningar, porslinsknoppar
	F.panel(pt, Vector3(0, top - 0.11, hd + 0.003), hw - 0.02, 0.05, W, 0.014, 0.004)
	for sx: float in [-1.0, 1.0]:
		F.ball(S["porc"], Vector3(sx * hw * 0.5, top - 0.11, hd + 0.022), 0.014, W, 10)
		F.panel(pt, Vector3(sx * (hw * 0.5 - 0.005), (0.12 + top - 0.18) * 0.5, hd + 0.003), hw * 0.5 - 0.02, (top - 0.18 - 0.12) * 0.5, W, 0.045, 0.008)
		F.ball(S["porc"], Vector3(sx * 0.04, 0.46, hd + 0.022), 0.013, W, 10)
	# marmorskiva med rundad framkant och stänkskydd med svängd överkant
	var gl: SurfaceTool = S["gloss"]
	F.cushion(gl, Vector3(0, top - 0.014, 0.01), Vector3(hw + 0.025, 0.014, hd + 0.025), 0.008, {"col_fn": func(q: Vector3) -> Color: return _marble(q), "dens": 50.0})
	var seg := 24
	for k in seg:
		var t0 := float(k) / float(seg)
		var t1 := float(k + 1) / float(seg)
		var xa := lerpf(-hw - 0.02, hw + 0.02, t0)
		var xb := lerpf(-hw - 0.02, hw + 0.02, t1)
		var ya := top + 0.1 + 0.08 * pow(sin(PI * t0), 0.8) - 0.03 * pow(sin(PI * t0 * 2.0), 2.0)
		var yb := top + 0.1 + 0.08 * pow(sin(PI * t1), 0.8) - 0.03 * pow(sin(PI * t1 * 2.0), 2.0)
		var z0 := -hd - 0.005
		var z1 := -hd + 0.015
		var ca := _marble(Vector3(xa, ya * 0.3, 0.2))
		Geo.hull(gl, [Vector3(xa, top, z0), Vector3(xb, top, z0), Vector3(xb, top, z1), Vector3(xa, top, z1)],
			[Vector3(xa, ya, z0), Vector3(xb, yb, z0), Vector3(xb, yb, z1), Vector3(xa, ya, z1)], ca)
	# hyllkonsoler i stänkskyddet: en liten hylla
	Geo.box(gl, Vector3(0, top + 0.17, -hd + 0.04), Vector3(0.18, 0.008, 0.035), Color(0.9, 0.89, 0.86))
	# fat: brett, grunt, med insida och blå kantrand
	var porc: SurfaceTool = S["porc"]
	var bc := Vector3(0.02, top, 0.03)
	var bowl := [Vector2(0, 0.07), Vector2(0.05, 0.075), Vector2(0.12, 0.08), Vector2(0.3, 0.13), Vector2(0.6, 0.17), Vector2(0.85, 0.19), Vector2(0.95, 0.2), Vector2(1, 0.2)]
	F.lathe(porc, bc, bc + Vector3(0, 0.1, 0), bowl, W, 32, false)
	var inner: Array = []
	for pv: Vector2 in bowl:
		inner.append(Vector2(pv.x, maxf(pv.y - 0.008, 0.0)))
	inner[0] = Vector2(0.08, 0.0)
	F.lathe(porc, bc + Vector3(0, 0.01, 0), bc + Vector3(0, 0.1, 0), inner, W, 32, false, true)
	F.lathe(gl, bc + Vector3(0, 0.092, 0), bc + Vector3(0, 0.1, 0), [Vector2(0, 0.2005), Vector2(1, 0.2008)], Color(0.25, 0.35, 0.6), 32, false)
	# kannan i fatet: fot, buk, smal hals, utsvängd pip och ett handtag
	var jc := bc + Vector3(0, 0.012, 0)
	var jug := [Vector2(0, 0.06), Vector2(0.04, 0.066), Vector2(0.08, 0.07), Vector2(0.25, 0.088), Vector2(0.42, 0.092), Vector2(0.58, 0.08),
		Vector2(0.72, 0.058), Vector2(0.82, 0.052), Vector2(0.9, 0.058), Vector2(0.97, 0.068), Vector2(1, 0.07)]
	F.lathe(porc, jc, jc + Vector3(0, 0.3, 0), jug, W, 28, false)
	var jin: Array = []
	for pv: Vector2 in jug.slice(6):
		jin.append(Vector2((pv.x - 0.72) / 0.28, pv.y - 0.005))
	F.lathe(porc, jc + Vector3(0, 0.216, 0), jc + Vector3(0, 0.3, 0), jin, Color(0.85, 0.84, 0.8), 28, false, true)
	F.oval(porc, jc + Vector3(0, 0.0, 0), 0.06, 0.06, [Vector2(0, 0.0), Vector2(0.001, 0.0)], W, 20)
	F.lathe(gl, jc + Vector3(0, 0.1, 0), jc + Vector3(0, 0.12, 0), [Vector2(0, 0.0905), Vector2(1, 0.093)], Color(0.25, 0.35, 0.6), 28, false)
	# pipen: en spetsig, utvikt läpp åt +z
	var lip := jc + Vector3(0, 0.3, 0.064)
	Geo.tri(porc, lip + Vector3(-0.035, -0.01, -0.012), lip + Vector3(0.035, -0.01, -0.012), lip + Vector3(0, 0.012, 0.035), Vector3.UP, W)
	Geo.tri(porc, lip + Vector3(-0.035, -0.012, -0.012), lip + Vector3(0.035, -0.012, -0.012), lip + Vector3(0, 0.008, 0.033), Vector3.DOWN, W)
	# handtaget baktill
	var hp: Array = []
	for k in 11:
		var a := lerpf(-PI * 0.45, PI * 0.5, float(k) / 10.0)
		hp.append(jc + Vector3(0, 0.17 + sin(a) * 0.075, -0.08 - cos(a) * 0.05))
	F.rod(porc, hp, 0.009, W, 8)
	# en handduk över stången på sidan
	F.lathe(pt, Vector3(hw + 0.01, top - 0.1, -hd + 0.03), Vector3(hw + 0.01, top - 0.1, hd - 0.03), [Vector2(0, 0.008), Vector2(1, 0.008)], W, 8)
	for sz: float in [-1.0, 1.0]:
		Geo.box(pt, Vector3(hw + 0.006, top - 0.1, sz * (hd - 0.03)), Vector3(0.012, 0.012, 0.008), W)
	var towel := Color(0.9, 0.88, 0.82)
	F.sheet(S["cloth"], func(u: float, w: float) -> Vector3:
		var z := lerpf(-hd + 0.07, hd - 0.1, u)
		var side := w * 2.0 - 1.0 # -1 = insidan, 1 = utsidan
		var y := top - 0.1 + 0.012 - absf(side) * 0.3
		var x := hw + 0.01 + side * 0.014 + (0.01 * absf(side) * sin(u * 9.0) if absf(side) > 0.1 else side * 0.004)
		if absf(side) < 0.15:
			y = top - 0.1 + 0.011 * cos(side * PI * 3.3)
		return Vector3(x, y, z),
		12, 14, func(u: float, w: float) -> Color:
			var b := absf(w * 2.0 - 1.0)
			return Color(0.55, 0.2, 0.18) if b > 0.78 and b < 0.84 else towel,
		func(_u: float, w: float) -> Vector3: return Vector3(1, 0.2, 0) if w > 0.5 else Vector3(-1, 0.2, 0), true)


## Klädskåp: stomme med fasta delar, vänster dörr i meshen (den högra är en egen nod), kornisch och sockel.
static func _wardrobe(S: Dictionary) -> void:
	var wd: SurfaceTool = S["wood"]
	var wood := _ward_wood()
	var hw := WARD_W * 0.5
	var hd := WARD_D * 0.5
	var H := WARD_H
	var t := 0.02
	# sidor, rygg, tak, botten
	for sx: float in [-1.0, 1.0]:
		Geo.box(wd, Vector3(sx * (hw - t), H * 0.5, 0), Vector3(t, H * 0.5 - 0.0, hd), wood)
		# sidorna har två fyllningar
		for k in 2:
			var py := 0.62 if k == 0 else 1.42
			var ph := 0.4 if k == 0 else 0.36
			var c := Vector3(sx * hw + sx * 0.002, py, 0)
			var bas := Basis(Vector3.UP, sx * PI * 0.5)
			_panel_rot(wd, c, bas, hd - 0.05, ph, wood)
	Geo.box(wd, Vector3(0, H * 0.5, -hd + 0.008), Vector3(hw, H * 0.5, 0.008), wood.darkened(0.35))
	Geo.box(wd, Vector3(0, DOOR_Y0 - 0.01, 0), Vector3(hw, 0.012, hd), wood.darkened(0.2))
	Geo.box(wd, Vector3(0, DOOR_Y1 + 0.02, 0), Vector3(hw, 0.012, hd), wood.darkened(0.2))
	# framstycken: mittpost och ramverk runt dörrarna
	Geo.box(wd, Vector3(0, (DOOR_Y0 + DOOR_Y1) * 0.5, hd - 0.01), Vector3(0.012, (DOOR_Y1 - DOOR_Y0) * 0.5, 0.012), wood.darkened(0.25))
	# sockel och kornisch
	Geo.box(wd, Vector3(0, 0.07, 0.01), Vector3(hw + 0.015, 0.07, hd + 0.015), wood.darkened(0.08))
	F.moulding(wd, Vector3(0, 0.14, 0.0), hw, hd, [[0.012, 0.02], [0.01, 0.01]], wood, true)
	var y := F.moulding(wd, Vector3(0, DOOR_Y1 + 0.03, 0.0), hw, hd, [[0.05, 0.0], [0.012, 0.01], [0.015, 0.022], [0.01, 0.035], [0.02, 0.05], [0.012, 0.06]], wood, true)
	# fris med rombisk snidning mellan kornischens list och dörrarna
	for k in 9:
		var x := lerpf(-hw + 0.12, hw - 0.12, float(k) / 8.0)
		Geo.box(wd, Vector3(x, DOOR_Y1 + 0.055, hd + 0.004), Vector3(0.018, 0.018, 0.006), wood.lightened(0.05), Basis(Vector3.BACK, PI * 0.25))
	F.crest(wd, Vector3(0, y, hd - 0.02), 0.32, 0.13, wood, 0.016)
	# vänster dörr (fast)
	_door_geo(wd, S, Vector3(-DOOR_W - 0.004, DOOR_Y0, hd + 0.012), wood, false)
	# insidan: mörk, klädstång och en vit klänning på galge
	var dark := wood.darkened(0.55)
	Geo.box(wd, Vector3(0, H * 0.5, -hd + 0.02), Vector3(hw - 0.04, H * 0.5 - 0.2, 0.004), dark)
	F.lathe(S["brass"], Vector3(-hw + 0.04, 1.68, 0), Vector3(hw - 0.04, 1.68, 0), [Vector2(0, 0.011), Vector2(1, 0.011)], Color.WHITE, 10)
	var dress := Color(0.9, 0.88, 0.82)
	var dc := Vector3(0.24, 1.62, 0)
	F.rod(S["wood"], [dc + Vector3(-0.2, -0.02, 0), dc + Vector3(0, 0.02, 0), dc + Vector3(0.2, -0.02, 0)], 0.008, wood.lightened(0.1), 6)
	F.rod(S["brass"], [dc + Vector3(0, 0.02, 0), dc + Vector3(0, 0.06, 0), dc + Vector3(-0.02, 0.07, 0)], 0.003, Color.WHITE, 5)
	F.sheet(S["cloth"], func(u: float, w: float) -> Vector3:
		var a := w * TAU
		var yy := lerpf(-0.0, -1.25, u)
		# axlar, midja, utsvängd kjol
		var rx := lerpf(0.18, 0.12, u / 0.25) if u < 0.25 else lerpf(0.12, 0.27, pow((u - 0.25) / 0.75, 1.3))
		var rz := rx * 0.55 if u < 0.3 else rx * 0.6
		var fold := 1.0 + (0.08 * sin(a * 9.0) if u > 0.3 else 0.0) * (u - 0.3)
		return dc + Vector3(cos(a) * rx * fold, yy, sin(a) * rz * fold),
		16, 36, func(u: float, _w: float) -> Color: return dress.darkened(0.08) if u > 0.96 else dress,
		func(_u: float, w: float) -> Vector3: return Vector3(cos(w * TAU), 0, sin(w * TAU)), true)


static func _ward_wood() -> Color:
	return Color(0.4, 0.23, 0.12)


## En fyllning som vrids (sidor): bygger panelen i en egen yta och flyttar in den.
static func _panel_rot(st: SurfaceTool, c: Vector3, bas: Basis, hw: float, hh: float, col: Color) -> void:
	var tmp := Geo.begin()
	F.panel(tmp, Vector3.ZERO, hw, hh, col.lightened(0.03), 0.04, 0.008)
	var arr := tmp.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for i in verts.size():
		st.set_normal(bas * norms[i])
		st.set_color(cols[i])
		st.set_uv(Vector2(verts[i].x, verts[i].y))
		st.add_vertex(c + bas * verts[i])


## En dörr: ram med två fyllningar (hög övre, lägre nedre). o = dörrens nedre vänstra hörn bak.
## hinge_right: nyckelskylten sitter då på vänster kant.
static func _door_geo(st: SurfaceTool, S: Dictionary, o: Vector3, wood: Color, key_left: bool) -> void:
	var h := DOOR_Y1 - DOOR_Y0
	var c := o + Vector3(DOOR_W * 0.5, h * 0.5, 0.0)
	Geo.box(st, c, Vector3(DOOR_W * 0.5, h * 0.5, 0.01), wood)
	F.panel(st, c + Vector3(0, h * 0.18, 0.011), DOOR_W * 0.5 - 0.01, h * 0.3, wood.lightened(0.08), 0.06, 0.012)
	F.panel(st, c + Vector3(0, -h * 0.3, 0.011), DOOR_W * 0.5 - 0.01, h * 0.18, wood.lightened(0.08), 0.06, 0.012)
	# gångjärn i mässing på ytterkanten
	var hx := o.x if not key_left else o.x + DOOR_W
	if key_left:
		hx = o.x + DOOR_W
	for hy: float in [0.15, h - 0.15]:
		F.lathe(S["brass"], Vector3(hx if key_left else o.x, o.y + hy - 0.04, o.z + 0.012), Vector3(hx if key_left else o.x, o.y + hy + 0.04, o.z + 0.012), [Vector2(0, 0.007), Vector2(1, 0.007)], Color.WHITE, 8)
	# nyckelskylt och nyckel på dörrens fria kant
	var kx := o.x + (0.035 if key_left else DOOR_W - 0.035)
	var kc := Vector3(kx, o.y + h * 0.52, o.z + 0.022)
	Geo.box(S["brass"], kc, Vector3(0.012, 0.03, 0.002), Color.WHITE)
	if key_left:
		Geo.box(S["iron"], kc + Vector3(0, -0.004, 0.02), Vector3(0.003, 0.003, 0.02), Color.WHITE)
		F.lathe(S["iron"], kc + Vector3(-0.012, -0.004, 0.042), kc + Vector3(0.012, -0.004, 0.042), [Vector2(0, 0.01), Vector2(0.5, 0.013), Vector2(1, 0.01)], Color.WHITE, 8)


## Högra dörren (egen mesh): lokalt med gångjärnet i origo, dörren åt -x.
static func _ward_door(style: Object) -> ArrayMesh:
	var S := F.surfaces()
	_door_geo(S["wood"], S, Vector3(-DOOR_W - 0.004, 0, -0.0), _ward_wood(), true)
	return F.commit(S, style, 0.5)


## Allmogekista: välvt lock, järnband med nitar, lås, handtag och rosmålning på framsidan.
static func _chest(S: Dictionary) -> void:
	var pt: SurfaceTool = S["paint"]
	var ir: SurfaceTool = S["iron"]
	var dec: SurfaceTool = S["wood"]
	var W := Color.WHITE
	var hw := 0.5
	var hd := 0.26
	var bh := 0.46
	Geo.box(pt, Vector3(0, (bh + 0.06) * 0.5, 0), Vector3(hw, (bh - 0.06) * 0.5, hd), W)
	# sockel: lister och fötter
	Geo.box(pt, Vector3(0, 0.04, 0), Vector3(hw + 0.015, 0.03, hd + 0.015), W)
	for sx: float in [-1.0, 1.0]:
		Geo.box(pt, Vector3(sx * (hw - 0.04), 0.008, 0), Vector3(0.05, 0.008, hd + 0.01), W)
	F.moulding(pt, Vector3(0, bh - 0.02, 0.0), hw, hd, [[0.02, 0.008], [0.006, 0.014]], W, true)
	# välvt lock
	var seg := 14
	var lr := 0.1
	for k in seg:
		var a0 := PI * float(k) / float(seg)
		var a1 := PI * float(k + 1) / float(seg)
		var z0 := -cos(a0) * (hd + 0.02)
		var z1 := -cos(a1) * (hd + 0.02)
		var y0 := bh + 0.006 + sin(a0) * lr
		var y1 := bh + 0.006 + sin(a1) * lr
		Geo.hull(pt, [Vector3(-hw - 0.02, bh + 0.006, z0), Vector3(hw + 0.02, bh + 0.006, z0), Vector3(hw + 0.02, bh + 0.006, z1), Vector3(-hw - 0.02, bh + 0.006, z1)],
			[Vector3(-hw - 0.02, y0, z0), Vector3(hw + 0.02, y0, z0), Vector3(hw + 0.02, y1, z1), Vector3(-hw - 0.02, y1, z1)], W)
		# järnband över locket
		for bx: float in [-hw + 0.1, -0.12, 0.12, hw - 0.1]:
			var n0 := Vector3(0, sin(a0), -cos(a0))
			var n1 := Vector3(0, sin(a1), -cos(a1))
			var p0 := Vector3(bx, bh + 0.006 + sin(a0) * (lr + 0.003), z0 + n0.z * 0.003)
			var p1 := Vector3(bx, bh + 0.006 + sin(a1) * (lr + 0.003), z1 + n1.z * 0.003)
			Geo.hull(ir, [p0 + Vector3(-0.02, 0, 0), p0 + Vector3(0.02, 0, 0), p1 + Vector3(0.02, 0, 0), p1 + Vector3(-0.02, 0, 0)],
				[p0 + Vector3(-0.02, 0, 0) + n0 * 0.004, p0 + Vector3(0.02, 0, 0) + n0 * 0.004, p1 + Vector3(0.02, 0, 0) + n1 * 0.004, p1 + Vector3(-0.02, 0, 0) + n1 * 0.004], W)
			if k % 3 == 1:
				F.ball(ir, p0 + n0 * 0.006, 0.006, W, 6)
	# järnband ner längs framsidan och baksidan, hörnbeslag med nitar
	for bx: float in [-hw + 0.1, -0.12, 0.12, hw - 0.1]:
		for sz: float in [-1.0, 1.0]:
			Geo.box(ir, Vector3(bx, (bh + 0.07) * 0.5, sz * (hd + 0.003)), Vector3(0.02, (bh - 0.07) * 0.5, 0.003), W)
			for k in 4:
				F.ball(ir, Vector3(bx, lerpf(0.12, bh - 0.04, float(k) / 3.0), sz * (hd + 0.007)), 0.006, W, 6)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for yy: float in [0.12, bh - 0.04]:
				Geo.box(ir, Vector3(sx * (hw - 0.03), yy, sz * (hd + 0.003)), Vector3(0.03, 0.03, 0.003), W)
				Geo.box(ir, Vector3(sx * (hw + 0.003), yy, sz * (hd - 0.03)), Vector3(0.003, 0.03, 0.03), W)
	# lås: en stor plåt med nyckelhål, och en hasp från locket
	Geo.box(ir, Vector3(0, bh - 0.08, hd + 0.004), Vector3(0.06, 0.07, 0.004), W)
	Geo.box(dec, Vector3(0, bh - 0.09, hd + 0.0085), Vector3(0.006, 0.018, 0.001), Color(0.02, 0.02, 0.02))
	Geo.box(ir, Vector3(0, bh + 0.0, hd + 0.03), Vector3(0.018, 0.05, 0.004), W)
	# handtag på gavlarna
	for sx: float in [-1.0, 1.0]:
		Geo.box(ir, Vector3(sx * (hw + 0.004), bh - 0.12, 0), Vector3(0.004, 0.03, 0.05), W)
		var hp: Array = []
		for k in 9:
			var a := PI * float(k) / 8.0
			hp.append(Vector3(sx * (hw + 0.012 + sin(a) * 0.035), bh - 0.12 - sin(a) * 0.02, -cos(a) * 0.06))
		F.rod(ir, hp, 0.006, W, 6)
	# rosmålning: framsidans fält (ram av linjer) med blomster mellan banden
	var red := Color(0.62, 0.2, 0.14)
	var yel := Color(0.85, 0.7, 0.35)
	var wht := Color(0.9, 0.86, 0.76)
	var grn := Color(0.22, 0.3, 0.2)
	var fz := hd + 0.0015
	for fx: float in [-0.31, 0.0, 0.31]:
		var cw := 0.1 if fx != 0.0 else 0.07
		var cy := 0.27
		# ram
		for sy: float in [-1.0, 1.0]:
			Geo.box(dec, Vector3(fx, cy + sy * 0.13, fz), Vector3(cw, 0.004, 0.0008), yel)
		for sx: float in [-1.0, 1.0]:
			Geo.box(dec, Vector3(fx + sx * cw, cy, fz), Vector3(0.004, 0.13, 0.0008), yel)
		if fx == 0.0:
			continue
		# blomma: kronblad runt en mitt, blad och stjälk
		var fc := Vector3(fx, cy + 0.02, fz + 0.0006)
		for k in 7:
			var a := TAU * float(k) / 7.0
			Geo.quad(dec, fc + Vector3(cos(a) * 0.028, sin(a) * 0.028, 0), Vector3(cos(a) * 0.017, sin(a) * 0.017, 0), Vector3(-sin(a) * 0.01, cos(a) * 0.01, 0), red if k % 2 == 0 else red.darkened(0.15))
		Geo.quad(dec, fc + Vector3(0, 0, 0.0004), Vector3(0.011, 0, 0), Vector3(0, 0.011, 0), wht)
		Geo.box(dec, fc + Vector3(0, -0.07, -0.0004), Vector3(0.0035, 0.05, 0.0006), grn)
		for sx: float in [-1.0, 1.0]:
			Geo.quad(dec, fc + Vector3(sx * 0.03, -0.075, -0.0002), Vector3(sx * 0.025, 0.012, 0), Vector3(-0.004, 0.009, 0), grn)
			F.rod(dec, F.spiral(fc + Vector3(sx * 0.06, 0.04, 0), Vector3(sx, 0, 0), Vector3.UP, 0.0, PI * 1.6, 0.025, 0.006, 10), 0.0025, wht, 4)
	# målad bård på locket och ett årtal-fält (utan text)
	Geo.box(dec, Vector3(0, bh + 0.012, hd + 0.022), Vector3(hw - 0.12, 0.004, 0.001), yel)


## Byrå med spegel: tre lådrader, profilerad skiva, spegel i snidad ram mellan två svarvade stolpar.
static func _dresser(S: Dictionary) -> void:
	var wd: SurfaceTool = S["gloss"]
	var wood := Color(0.34, 0.16, 0.08)
	var hw := 0.5
	var hd := 0.24
	var top := 0.82
	Geo.box(wd, Vector3(0, (top + 0.1) * 0.5, 0), Vector3(hw, (top - 0.1) * 0.5 - 0.02, hd), wood)
	Geo.box(wd, Vector3(0, 0.05, 0.005), Vector3(hw + 0.012, 0.05, hd + 0.012), wood.darkened(0.12))
	F.moulding(wd, Vector3(0, 0.1, 0.0), hw, hd, [[0.012, 0.016]], wood, false)
	F.cushion(wd, Vector3(0, top - 0.015, 0.008), Vector3(hw + 0.025, 0.015, hd + 0.02), 0.008, {"col": wood, "dens": 6.0})
	# lådor: två små överst, två breda under
	var rows := [[0.71, 0.05, 2], [0.53, 0.09, 1], [0.3, 0.1, 1]]
	for r: Array in rows:
		var cy: float = r[0]
		var hh: float = r[1]
		var n: int = r[2]
		for k in n:
			var cx := 0.0 if n == 1 else (float(k) - 0.5) * hw
			var dw := (hw - 0.02) / float(n) - 0.006
			F.panel(wd, Vector3(cx, cy, hd + 0.004), dw, hh, wood.lightened(0.04), 0.016, 0.005)
			if n == 1:
				for sx: float in [-1.0, 1.0]:
					F.ring_pull(S, Vector3(cx + sx * hw * 0.5, cy + 0.02, hd + 0.022))
				Geo.box(S["brass"], Vector3(cx, cy + 0.01, hd + 0.016), Vector3(0.01, 0.018, 0.002), Color.WHITE)
			else:
				F.ball(S["brass"], Vector3(cx, cy, hd + 0.02), 0.011, Color.WHITE, 8)
	# spegelns stolpar med knoppar, och spegelramen mellan dem
	var mz := -0.17
	for sx: float in [-1.0, 1.0]:
		var b := Vector3(sx * 0.37, top, mz)
		Geo.box(wd, b + Vector3(0, 0.02, 0), Vector3(0.04, 0.02, 0.05), wood)
		F.lathe(wd, b + Vector3(0, 0.04, 0), b + Vector3(0, 0.88, 0), [Vector2(0, 0.022), Vector2(0.05, 0.03), Vector2(0.1, 0.02), Vector2(0.4, 0.016),
			Vector2(0.55, 0.024), Vector2(0.6, 0.016), Vector2(0.9, 0.015), Vector2(0.95, 0.022), Vector2(1, 0.018)], wood, 12)
		F.lathe(wd, b + Vector3(0, 0.88, 0), b + Vector3(0, 0.96, 0), [Vector2(0, 0.02), Vector2(0.4, 0.028), Vector2(0.8, 0.012), Vector2(1, 0.003)], wood, 12)
		# vridskruv i mässing
		F.lathe(S["brass"], Vector3(sx * 0.35, 1.3, mz), Vector3(sx * 0.335, 1.3, mz), [Vector2(0, 0.016), Vector2(1, 0.016)], Color.WHITE, 12)
	_mirror_frame(wd, Vector3(0, 1.3, mz), 0.27, 0.35, wood, 0.05)
	F.crest(wd, Vector3(0, 1.3 + 0.35 + 0.05, mz), 0.22, 0.12, wood, 0.014)


## Spegelram runt glaset (glaset själv är en reflektionsyta): profilerad i tre steg med pärlor i hörnen.
static func _mirror_frame(st: SurfaceTool, c: Vector3, hw: float, hh: float, wood: Color, fw: float) -> void:
	var steps := [[fw, 0.016], [fw * 0.66, 0.026], [fw * 0.3, 0.022]]
	for s: Array in steps:
		var w: float = s[0]
		var d: float = s[1]
		for sy: float in [-1.0, 1.0]:
			Geo.box(st, c + Vector3(0, sy * (hh + w * 0.5), d * 0.5 - 0.008), Vector3(hw + w, w * 0.5, d * 0.5), wood.lightened(0.03 * (0.026 - d) * 40.0))
			Geo.box(st, c + Vector3(sy * (hw + w * 0.5), 0, d * 0.5 - 0.008), Vector3(w * 0.5, hh, d * 0.5), wood.lightened(0.03 * (0.026 - d) * 40.0))
	# rosetter i hörnen
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			F.lathe(st, c + Vector3(sx * (hw + fw * 0.5), sy * (hh + fw * 0.5), 0.0), c + Vector3(sx * (hw + fw * 0.5), sy * (hh + fw * 0.5), 0.024), [Vector2(0, 0.02), Vector2(0.6, 0.017), Vector2(1, 0.006)], wood.lightened(0.05), 10)
	# baksida
	Geo.box(st, c + Vector3(0, 0, -0.012), Vector3(hw + 0.005, hh + 0.005, 0.004), wood.darkened(0.3))


## Golvspegel: snidad ram med krön mellan två svarvade stolpar på fötter.
static func _standing_mirror(S: Dictionary) -> void:
	var wd: SurfaceTool = S["gloss"]
	var wood := Color(0.3, 0.15, 0.08)
	var hw := 0.24
	var hh := 0.64
	var cy := 1.0
	_mirror_frame(wd, Vector3(0, cy, 0.012 - 0.0), hw, hh, wood, 0.06)
	F.crest(wd, Vector3(0, cy + hh + 0.06, 0.01), 0.26, 0.16, wood, 0.016)
	# stolpar och fötter
	for sx: float in [-1.0, 1.0]:
		var x := sx * (hw + 0.12)
		F.lathe(wd, Vector3(x, 0.1, 0), Vector3(x, 1.5, 0), [Vector2(0, 0.03), Vector2(0.03, 0.036), Vector2(0.06, 0.024), Vector2(0.3, 0.018),
			Vector2(0.4, 0.026), Vector2(0.45, 0.018), Vector2(0.85, 0.016), Vector2(0.9, 0.024), Vector2(0.95, 0.017), Vector2(1, 0.017)], wood, 12)
		F.lathe(wd, Vector3(x, 1.5, 0), Vector3(x, 1.6, 0), [Vector2(0, 0.02), Vector2(0.35, 0.03), Vector2(0.75, 0.014), Vector2(1, 0.004)], wood, 12)
		# fot: en svängd bräda fram och bak med små tassar
		for k in 8:
			var t0 := float(k) / 8.0
			var t1 := float(k + 1) / 8.0
			var za := lerpf(-0.22, 0.22, t0)
			var zb := lerpf(-0.22, 0.22, t1)
			var ya := 0.03 + 0.08 * pow(1.0 - absf(t0 - 0.5) * 2.0, 1.5)
			var yb := 0.03 + 0.08 * pow(1.0 - absf(t1 - 0.5) * 2.0, 1.5)
			Geo.hull(wd, [Vector3(x - 0.02, 0.015, za), Vector3(x + 0.02, 0.015, za), Vector3(x + 0.02, 0.015, zb), Vector3(x - 0.02, 0.015, zb)],
				[Vector3(x - 0.02, ya + 0.02, za), Vector3(x + 0.02, ya + 0.02, za), Vector3(x + 0.02, yb + 0.02, zb), Vector3(x - 0.02, yb + 0.02, zb)], wood)
		for sz: float in [-1.0, 1.0]:
			F.ball(wd, Vector3(x, 0.018, sz * 0.21), 0.02, wood, 8, 0.9)
		F.lathe(S["brass"], Vector3(sx * (hw + 0.065), cy, 0.0), Vector3(x - sx * 0.02, cy, 0.0), [Vector2(0, 0.008), Vector2(1, 0.008)], Color.WHITE, 8)
		F.ball(S["brass"], Vector3(x + sx * 0.03, cy, 0.0), 0.018, Color.WHITE, 10)
	# tvärslå mellan fötterna
	F.lathe(wd, Vector3(-hw - 0.12, 0.12, 0), Vector3(hw + 0.12, 0.12, 0), [Vector2(0, 0.014), Vector2(0.2, 0.018), Vector2(0.5, 0.024), Vector2(0.8, 0.018), Vector2(1, 0.014)], wood, 10)
