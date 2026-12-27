extends RefCounted
## Gammal säng från prästgården (lokalt: huvudgaveln mot väggen vid -z, fotänden mot +z, origo på golvet mitt
## under sängen). Madrass med randigt bolstervar, kudde med spetskant och ett överkast som ligger över madrassen,
## rundar kanten och hänger ner i veck (hörnen hänger lägre, som på riktigt).
##   0: vitmålad smidessäng (enkel) med spiraler och mässingsknoppar, vitt virkat överkast (filévirkning:
##      genom hålen syns madrassen).
##   1: mörk smidd dubbelsäng (Gråterskornas rum), mässingsknoppar, gulnat virkat överkast.
##   2: träsäng i lackad furu med fyllningar i gavlarna, rutigt överkast.
##   3: bred träsäng i mörkare bets, blått chenilleöverkast med fransar.
##   4: dagbädd (divan) utan gavlar: låg träram på korta ben, överkast med stora tryckta rosetter som hänger
##      nästan till golvet med fransar (Expeditionen).
## data.cover = överkastets färg ([r, g, b] eller "#rrggbb"), annars variantens.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")

## [bredd, längd, madrassens ovansida, överkastets häng vid sidorna, vid fotänden]
const SPEC := [
	[0.92, 1.96, 0.6, 0.36, 0.12],
	[1.42, 2.0, 0.62, 0.38, 0.12],
	[0.94, 1.98, 0.58, 0.3, 0.1],
	[1.2, 2.02, 0.6, 0.38, 0.1],
	[0.86, 1.92, 0.44, 0.34, 0.3],
]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, SPEC.size() - 1)
	var cover := F.color_param(p.get("cover", []), _cover_default(v))
	var key := "old_bed:%d:%s" % [v, cover.to_html(false)]
	return Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(v, cover, style))


static func _cover_default(v: int) -> Color:
	match v:
		1:
			return Color(0.88, 0.84, 0.72)
		2:
			return Color(0.62, 0.22, 0.18)
		3:
			return Color(0.34, 0.44, 0.62) # sRGB: blå chenille
		4:
			return Color(0.2, 0.42, 0.3) # sRGB: grönt med rosetter
	return Color(0.93, 0.92, 0.87)


static func _build(v: int, cover: Color, style: Object) -> ArrayMesh:
	var S := F.surfaces()
	var spec: Array = SPEC[v]
	var W: float = spec[0]
	var L: float = spec[1]
	var mt: float = spec[2]
	var hw := W * 0.5
	var zh := -L * 0.5
	var zf := L * 0.5
	match v:
		0:
			var white := Color(0.88, 0.87, 0.82)
			_iron_gable(S, zh - 0.02, hw + 0.03, 1.22, 1.08, 0.72, white, true, 7)
			_iron_gable(S, zf + 0.02, hw + 0.03, 0.98, 0.86, 0.62, white, false, 7)
			_iron_frame(S, hw, zh, zf, mt, white)
		1:
			var dark := Color(0.1, 0.095, 0.09)
			_iron_gable(S, zh - 0.02, hw + 0.03, 1.32, 1.16, 0.74, dark, true, 11)
			_iron_gable(S, zf + 0.02, hw + 0.03, 1.02, 0.9, 0.62, dark, false, 11)
			_iron_frame(S, hw, zh, zf, mt, dark)
		2:
			_wood_bed(S, hw, zh, zf, mt, Color(0.66, 0.44, 0.22), 1.08, 0.82)
		3:
			_wood_bed(S, hw, zh, zf, mt, Color(0.34, 0.2, 0.11), 1.12, 0.78)
		4:
			_divan(S, hw, zh, zf, mt, Color(0.3, 0.19, 0.11))
	# madrass (randigt bolstervar) och kuddar
	var mh := 0.16
	# madrassen: randigt bolstervar på sidorna, ett vitt lakan över ovansidan
	var ticking := func(q: Vector3) -> Color:
		if q.y > mh * 0.5 - 0.012:
			return Color(0.84, 0.85, 0.86)
		return Color(0.82, 0.8, 0.74) if posmod(int(floor((q.x + 2.0) / 0.012)), 4) != 0 else Color(0.45, 0.5, 0.6)
	var ml := L * 0.5 - 0.08 # madrassen är kortare än sängen, så att överkastet ryms innanför fotgaveln
	F.cushion(S["cloth"], Vector3(0, mt - mh * 0.5, 0), Vector3(hw - 0.01, mh * 0.5, ml), 0.04,
		{"col_fn": ticking, "dens3": Vector3(50, 12, 6), "puff": 0.012})
	var pillows := 2 if W > 1.15 else 1
	for k in pillows:
		var px := 0.0 if pillows == 1 else (float(k) - 0.5) * W * 0.5
		var pw := 0.29 if pillows == 2 else minf(0.3, hw - 0.1)
		_pillow(S, Vector3(px, mt + 0.08, -ml + 0.27), pw, v)
	_spread(S, v, hw, -ml + 0.5, ml, mt, float(spec[3]), float(spec[4]), cover)
	return Geo.with_lods(F.commit(S, style, 0.55))


## Kudde: platt i hörnen och puffig på mitten, lutad mot gaveln, med en intryckt grop där huvudet legat.
static func _pillow(S: Dictionary, c: Vector3, hwid: float, v: int) -> void:
	var linen := Color(0.95, 0.94, 0.9) if v != 1 else Color(0.9, 0.87, 0.78)
	var bas := Basis(Vector3.RIGHT, -0.32)
	F.cushion(S["cloth"], c + Vector3(0, 0.0, 0), Vector3(hwid, 0.042, 0.25), 0.035,
		{"col": linen, "puff": 0.04, "puff_bottom": true, "puff_pow": 3.5, "sag": 0.016, "dens": 30.0, "basis": bas})


## Smidesgavel: två stolpar med mässingsknoppar, böjd överliggare, mellanregel, spjälor och spiraler.
static func _iron_gable(S: Dictionary, z: float, hw: float, post_h: float, top_y: float, mid_y: float, col: Color, head: bool, bars: int) -> void:
	var st: SurfaceTool = S["gloss"]
	var brass: SurfaceTool = S["brass"]
	var W := Color.WHITE
	for sx: float in [-1.0, 1.0]:
		var b := Vector3(sx * hw, 0, z)
		# stolpe: rör med fot och små ringar
		F.lathe(st, b, b + Vector3(0, post_h, 0), [Vector2(0, 0.024), Vector2(0.03, 0.024), Vector2(0.035, 0.019),
			Vector2(0.97, 0.019), Vector2(0.98, 0.023), Vector2(1, 0.021)], col, 12)
		F.lathe(brass, b + Vector3(0, 0.3, 0), b + Vector3(0, 0.34, 0), [Vector2(0, 0.021), Vector2(0.5, 0.026), Vector2(1, 0.021)], W, 12)
		# trissa under
		Geo.cylinder(S["iron"], b + Vector3(-0.012, 0.022, 0), b + Vector3(0.012, 0.022, 0), 0.022, 10, W)
		# mässingsknopp: hals, kula och liten spets
		var t := b + Vector3(0, post_h, 0)
		F.lathe(brass, t, t + Vector3(0, 0.1, 0), [Vector2(0, 0.022), Vector2(0.12, 0.026), Vector2(0.2, 0.015),
			Vector2(0.3, 0.02), Vector2(0.45, 0.04), Vector2(0.62, 0.044), Vector2(0.8, 0.034), Vector2(0.9, 0.012), Vector2(1, 0.006)], W, 16)
	# överliggare i en båge, mellanregel och nedre regel
	var arch := 0.09 if head else 0.06
	var top_pts: Array = []
	for k in 17:
		var t := float(k) / 16.0
		var x := lerpf(-hw, hw, t)
		top_pts.append(Vector3(x, top_y + arch * sin(PI * t), z))
	F.rod(st, top_pts, 0.014, col, 10)
	F.rod(st, [Vector3(-hw, mid_y, z), Vector3(hw, mid_y, z)], 0.011, col, 8)
	F.rod(st, [Vector3(-hw, 0.36, z), Vector3(hw, 0.36, z)], 0.012, col, 8)
	# spjälor från nedre regeln till bågen
	for k in bars:
		var t := (float(k) + 1.0) / float(bars + 1)
		var x := lerpf(-hw, hw, t)
		var yt := top_y + arch * sin(PI * t)
		var y0 := 0.36
		# mitten: spjälorna går bara till mellanregeln, ovanför sitter spiralerna
		if absf(x) < hw * 0.42:
			F.rod(st, [Vector3(x, y0, z), Vector3(x, mid_y, z)], 0.0075, col, 6)
		else:
			F.rod(st, [Vector3(x, y0, z), Vector3(x, yt, z)], 0.0075, col, 6)
			# små mässingshylsor där spjälan går genom mellanregeln
			F.lathe(brass, Vector3(x, mid_y - 0.02, z), Vector3(x, mid_y + 0.02, z), [Vector2(0, 0.011), Vector2(0.5, 0.014), Vector2(1, 0.011)], W, 8)
	# spiraler (C- och S-former) i fältet mellan mellanregeln och bågen, speglade
	var cy := (mid_y + top_y) * 0.5 + 0.01
	var band := top_y - mid_y
	for sx: float in [-1.0, 1.0]:
		var c1 := Vector3(sx * hw * 0.18, cy + band * 0.12, z)
		F.rod(st, F.spiral(c1, Vector3(sx, 0, 0), Vector3.UP, -PI * 0.5, PI * 1.6, band * 0.45, band * 0.08, 24), 0.0065, col, 6)
		var c2 := Vector3(sx * hw * 0.3, cy - band * 0.18, z)
		F.rod(st, F.spiral(c2, Vector3(-sx, 0, 0), Vector3.UP, PI * 0.5, PI * 2.4, band * 0.3, band * 0.06, 22), 0.0065, col, 6)
		# en liten spiral uppe vid bågen
		var c3 := Vector3(sx * hw * 0.05, top_y + arch * 0.75 - band * 0.12, z)
		F.rod(st, F.spiral(c3, Vector3(sx, 0, 0), Vector3.UP, PI * 0.5, PI * 2.2, band * 0.14, band * 0.04, 16), 0.006, col, 6)
	# mässingsrosett i mitten och knoppar på överliggaren
	F.lathe(brass, Vector3(0, cy + band * 0.2, z - 0.012), Vector3(0, cy + band * 0.2, z + 0.014), [Vector2(0, 0.03), Vector2(0.4, 0.036), Vector2(0.7, 0.024), Vector2(1, 0.01)], W, 16)
	for sx: float in [-1.0, 1.0]:
		var p := Vector3(sx * hw * 0.42, top_y + arch * sin(PI * 0.29), z)
		F.ball(brass, p, 0.018, W, 10)


## Sängbotten under madrassen: vinkeljärn längs sidorna och en spännbotten av tråd.
static func _iron_frame(S: Dictionary, hw: float, zh: float, zf: float, mt: float, col: Color) -> void:
	var st: SurfaceTool = S["gloss"]
	var y := 0.4
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * hw, y, 0), Vector3(0.004, 0.022, (zf - zh) * 0.5 + 0.01), col)
		Geo.box(st, Vector3(sx * (hw - 0.02), y - 0.02, 0), Vector3(0.02, 0.003, (zf - zh) * 0.5 + 0.01), col)
	# spiralfjädrar i ett nät (syns under sängen)
	var wire := Color(0.35, 0.33, 0.3)
	for k in 16:
		var z := lerpf(zh + 0.06, zf - 0.06, float(k) / 15.0)
		F.rod(S["iron"], [Vector3(-hw + 0.02, y - 0.02, z), Vector3(hw - 0.02, y - 0.02, z)], 0.0025, wire, 4)
	for k in 6:
		var x := lerpf(-hw + 0.08, hw - 0.08, float(k) / 5.0)
		F.rod(S["iron"], [Vector3(x, y - 0.02, zh + 0.04), Vector3(x, y - 0.02, zf - 0.04)], 0.0025, wire, 4)
	var _u := mt


## Träsäng: fyrkantiga stolpar med svarvade knoppar, gavlar med två fyllningar och en profilerad överliggare
## med svängt krön, sidosarg av bräder.
static func _wood_bed(S: Dictionary, hw: float, zh: float, zf: float, mt: float, wood: Color, head_h: float, foot_h: float) -> void:
	var st: SurfaceTool = S["wood"]
	var bw := hw + 0.04
	for end: int in 2:
		var z := zh - 0.03 if end == 0 else zf + 0.03
		var h := head_h if end == 0 else foot_h
		var face := 1.0 if end == 0 else -1.0 # fyllningarna vänder in mot sängen
		for sx: float in [-1.0, 1.0]:
			var x := sx * bw
			Geo.box(st, Vector3(x, h * 0.5, z), Vector3(0.033, h * 0.5, 0.033), wood)
			# fotplatta och svarvad knopp
			Geo.box(st, Vector3(x, 0.03, z), Vector3(0.038, 0.03, 0.038), wood.darkened(0.08))
			Geo.box(st, Vector3(x, h + 0.008, z), Vector3(0.04, 0.008, 0.04), wood.darkened(0.05))
			F.lathe(st, Vector3(x, h + 0.016, z), Vector3(x, h + 0.12, z), [Vector2(0, 0.024), Vector2(0.15, 0.03),
				Vector2(0.25, 0.018), Vector2(0.4, 0.02), Vector2(0.6, 0.034), Vector2(0.78, 0.03), Vector2(0.9, 0.016), Vector2(1, 0.004)], wood, 14)
		# nedre slå, mellanslå och överliggare
		var y0 := 0.3
		var y1 := h - 0.1
		Geo.box(st, Vector3(0, y0, z), Vector3(bw - 0.03, 0.05, 0.024), wood)
		Geo.box(st, Vector3(0, y1, z), Vector3(bw - 0.03, 0.04, 0.026), wood)
		F.moulding(st, Vector3(0, y1 + 0.04, z), bw - 0.03, 0.026, [[0.012, 0.004], [0.01, 0.012], [0.008, 0.006]], wood.darkened(0.04))
		# krön: en svängd skiva ovanför överliggaren (bara huvudgaveln, lägre i foten)
		var crest := 0.1 if end == 0 else 0.05
		for k in 12:
			var t0 := float(k) / 12.0
			var t1 := float(k + 1) / 12.0
			var xa := lerpf(-bw * 0.8, bw * 0.8, t0)
			var xb := lerpf(-bw * 0.8, bw * 0.8, t1)
			var ya := y1 + 0.07 + crest * pow(sin(PI * t0), 1.6)
			var yb := y1 + 0.07 + crest * pow(sin(PI * t1), 1.6)
			Geo.hull(st, [Vector3(xa, y1 + 0.06, z - 0.014), Vector3(xb, y1 + 0.06, z - 0.014), Vector3(xb, y1 + 0.06, z + 0.014), Vector3(xa, y1 + 0.06, z + 0.014)],
				[Vector3(xa, ya, z - 0.014), Vector3(xb, yb, z - 0.014), Vector3(xb, yb, z + 0.014), Vector3(xa, ya, z + 0.014)], wood)
		# fyllningar mellan slåarna: två på bredden, med en mittstolpe
		Geo.box(st, Vector3(0, (y0 + y1) * 0.5, z), Vector3(0.03, (y1 - y0) * 0.5 - 0.04, 0.022), wood)
		var ph := (y1 - y0) * 0.5 - 0.04
		var pw := (bw - 0.03 - 0.03) * 0.5
		for sx: float in [-1.0, 1.0]:
			var pc := Vector3(sx * (0.03 + pw * 0.5 + 0.005), (y0 + y1) * 0.5, z)
			# fyllningen själv (tunn) och en fasad, upphöjd mitt på båda sidor
			Geo.box(st, pc, Vector3(pw * 0.5, ph, 0.008), wood.darkened(0.06))
			for fs: float in [-1.0, 1.0]:
				var fz := z + fs * 0.008
				_raised(st, Vector3(pc.x, pc.y, fz), pw * 0.5 - 0.015, ph - 0.015, fs, wood)
		var _f := face
	# sidosarg
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * (hw + 0.012), mt - 0.24, 0), Vector3(0.014, 0.08, (zf - zh) * 0.5 + 0.01), wood.darkened(0.03))
	# bottenbräder
	for k in 7:
		var z := lerpf(zh + 0.1, zf - 0.1, float(k) / 6.0)
		Geo.box(st, Vector3(0, mt - 0.175, z), Vector3(hw, 0.008, 0.05), wood.darkened(0.25))


## Dagbädd: en låg ram (sarg runt om) på fyra korta svarvade ben; överkastet döljer det mesta.
static func _divan(S: Dictionary, hw: float, zh: float, zf: float, mt: float, wood: Color) -> void:
	var st: SurfaceTool = S["wood"]
	var fh := mt - 0.16 # ramens ovankant = madrassens underkant
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * (hw - 0.012), fh - 0.07, 0), Vector3(0.014, 0.07, (zf - zh) * 0.5), wood)
	for z: float in [zh + 0.012, zf - 0.012]:
		Geo.box(st, Vector3(0, fh - 0.07, z), Vector3(hw, 0.07, 0.014), wood)
	for k in 7:
		var z := lerpf(zh + 0.1, zf - 0.1, float(k) / 6.0)
		Geo.box(st, Vector3(0, fh - 0.03, z), Vector3(hw - 0.02, 0.008, 0.05), wood.darkened(0.25))
	var leg := fh - 0.14
	for sx: float in [-1.0, 1.0]:
		for z: float in [zh + 0.05, zf - 0.05]:
			F.lathe(st, Vector3(sx * (hw - 0.05), 0.0, z), Vector3(sx * (hw - 0.05), leg, z), [Vector2(0, 0.018), Vector2(0.2, 0.026),
				Vector2(0.45, 0.02), Vector2(0.7, 0.028), Vector2(1, 0.024)], wood.darkened(0.1), 10)


## Fasad, upphöjd fyllning som vänder åt fs (+1 = +z).
static func _raised(st: SurfaceTool, c: Vector3, hw: float, hh: float, fs: float, wood: Color) -> void:
	var bev := 0.03
	var rz := 0.008 * fs
	var o := [Vector3(-hw, -hh, 0), Vector3(hw, -hh, 0), Vector3(hw, hh, 0), Vector3(-hw, hh, 0)]
	var i4 := [Vector3(-hw + bev, -hh + bev, rz), Vector3(hw - bev, -hh + bev, rz), Vector3(hw - bev, hh - bev, rz), Vector3(-hw + bev, hh - bev, rz)]
	var inside := c - Vector3(0, 0, fs * 0.05)
	for k in 4:
		var k2 := (k + 1) % 4
		var shade := wood.darkened(0.14) if k == 0 else (wood.lightened(0.06) if k == 2 else wood.darkened(0.04))
		Geo.face4(st, c + o[k], c + o[k2], c + i4[k2], c + i4[k], inside, shade)
	Geo.face4(st, c + i4[0], c + i4[1], c + i4[2], c + i4[3], inside, wood.lightened(0.02))


## Överkastet: en duk över madrassen som rundar kanten (radie R) och hänger ner i veck. Duken räknas ut i ett
## utvikt plan (X, Z) och viks över madrassen; i hörnen blir avståndet längre, så hörnen hänger lägre.
static func _spread(S: Dictionary, v: int, hw: float, z0: float, zf: float, mt: float, drop: float, foot_drop: float, cover: Color) -> void:
	var st: SurfaceTool = S["cloth"]
	var R := 0.05
	var top := mt + 0.012
	var arc := R * PI * 0.5
	var Ds := arc + drop
	var Df := arc + foot_drop
	var x0 := -hw - Ds
	var x1 := hw + Ds
	var z1 := zf + Df
	var cell := 0.022 if v <= 1 else 0.03
	var nu := int((x1 - x0) / cell)
	var nv := int((z1 - z0) / cell)
	var pos := func(u: float, w: float) -> Vector3:
		var X := lerpf(x0, x1, u)
		var Z := lerpf(z0, z1, w)
		# punkter bortom fållen dras in till fållen, så att kanten följer kurvan (inga trappsteg)
		var ex := maxf(absf(X) - hw, 0.0)
		var ez := maxf(Z - zf, 0.0)
		var d := sqrt(ex * ex + ez * ez)
		var dm := _dmax(ex, ez, Ds, Df)
		if d > dm:
			ex *= dm / d
			ez *= dm / d
			X = signf(X) * (hw + ex) if ex > 0.0 else X
			Z = zf + ez if ez > 0.0 else Z
		return _drape(X, Z, hw, zf, top, R, Ds, Df)
	var col_fn := func(u: float, w: float) -> Color:
		var X := lerpf(x0, x1, u)
		var Z := lerpf(z0, z1, w)
		var ex := maxf(absf(X) - hw, 0.0)
		var ez := maxf(Z - zf, 0.0)
		var d := sqrt(ex * ex + ez * ez)
		var dmax := _dmax(ex, ez, Ds, Df)
		if d > dmax + cell * 0.5:
			return Color(0, 0, 0, 0)
		var pc := _pattern(v, cover, int(floor((X + 4.0) / cell)), int(floor((Z + 4.0) / cell)), X, Z, dmax - d, cell)
		if d < 0.02 and pc.a > 0.5:
			pc.a = 0.7 # på madrassen syns bara ovansidan
		return pc
	F.sheet(st, pos, nu, nv, col_fn, func(u: float, w: float) -> Vector3:
		var X := lerpf(x0, x1, u)
		var Z := lerpf(z0, z1, w)
		var ex := maxf(absf(X) - hw, 0.0)
		var ez := maxf(Z - zf, 0.0)
		if ex + ez < 0.0001:
			return Vector3.UP
		return (Vector3(signf(X) * ex, 0, ez).normalized() + Vector3.UP * 0.2).normalized(), true)
	# chenillen och dagbäddens överkast har fransar längs fållen
	if v == 3 or v == 4:
		# fållen i det utvikta planet: vänster hörn, fotänden, höger hörn
		var hem_pts: Array = []
		for k in 13:
			var a := lerpf(PI, PI * 0.5, float(k) / 12.0)
			var dz := sin(a)
			var dm := lerpf(Ds, Df, dz * dz)
			hem_pts.append(_drape(-hw + cos(a) * dm, zf + sin(a) * dm, hw, zf, top, R, Ds, Df))
		for k in range(1, 20):
			hem_pts.append(_drape(lerpf(-hw, hw, float(k) / 20.0), zf + Df, hw, zf, top, R, Ds, Df))
		for k in 13:
			var a := lerpf(PI * 0.5, 0.0, float(k) / 12.0)
			var dz := sin(a)
			var dm := lerpf(Ds, Df, dz * dz)
			hem_pts.append(_drape(hw + cos(a) * dm, zf + sin(a) * dm, hw, zf, top, R, Ds, Df))
		# sidorna bakåt (från huvudänden till hörnet)
		for sx: float in [-1.0, 1.0]:
			var m := 30
			for k in m:
				var Z := lerpf(z0 + 0.05, zf, float(k) / float(m))
				var p0 := _drape(sx * (hw + Ds), Z, hw, zf, top, R, Ds, Df)
				var p1 := _drape(sx * (hw + Ds), Z + (zf - z0) / float(m), hw, zf, top, R, Ds, Df)
				F.fringe(st, p0, p1, Vector3(sx, 0, 0), 0.05, cover.darkened(0.08), 10)
		for k in hem_pts.size() - 1:
			var pa: Vector3 = hem_pts[k]
			var pb: Vector3 = hem_pts[k + 1]
			F.fringe(st, pa, pb, Vector3(0, 0, 1), 0.05, cover.darkened(0.08), maxi(1, int(pa.distance_to(pb) / 0.012)))


static func _dmax(ex: float, ez: float, Ds: float, Df: float) -> float:
	var d := sqrt(ex * ex + ez * ez)
	if d < 0.0001:
		return Ds
	var dz := ez / d
	return lerpf(Ds, Df, dz * dz)


## Utvikt punkt (X, Z) -> punkt på duken.
static func _drape(X: float, Z: float, hw: float, zf: float, top: float, R: float, Ds: float, Df: float) -> Vector3:
	var ex := maxf(absf(X) - hw, 0.0)
	var ez := maxf(Z - zf, 0.0)
	var bx := clampf(X, -hw, hw)
	var bz := minf(Z, zf)
	var d := sqrt(ex * ex + ez * ez)
	# små ojämnheter på ovansidan (tyget ligger inte helt slätt)
	var wob := (sin(X * 13.0 + Z * 5.0) * 0.5 + sin(Z * 9.0 - X * 4.0) * 0.5) * 0.003
	if d < 0.0001:
		# toppen buktar lite mot mitten (madrassens puff)
		var fx := 1.0 - pow(bx / hw, 4.0)
		return Vector3(X, top + wob + 0.008 * fx, Z)
	var dir := Vector3(signf(X) * ex, 0, ez) / d
	var arc := R * PI * 0.5
	var out := 0.0
	var down := 0.0
	if d <= arc:
		var a := d / R
		out = R * sin(a)
		down = R * (1.0 - cos(a))
	else:
		var hang := d - arc
		out = R + hang * 0.06
		down = R + hang
		# veck: fåror längs kanten som djupnar nedåt; fasen följer kanten runt hörnet
		var s := 0.0
		var ang := atan2(dir.z, absf(dir.x)) # 0 = sidan, PI/2 = fotänden
		s = (zf - bz) * (1.0 if absf(dir.x) > 0.001 else 0.0) - ang * 0.18 - (hw - absf(bx)) * (1.0 if dir.z > 0.999 else 0.0)
		var amp := minf(hang, 0.3) * 0.11
		out += amp * (0.6 * sin(s * 26.0) + 0.4 * sin(s * 47.0 + 1.3)) + amp * 0.5
	return Vector3(bx, top - R, bz) + dir * out + Vector3(0, R - down, 0)


## Färg per ruta. hem = avstånd kvar till fållen (m).
static func _pattern(v: int, cover: Color, ci: int, cj: int, X: float, Z: float, hem: float, cell: float) -> Color:
	var hole := Color(0, 0, 0, 0)
	match v:
		0, 1:
			# filévirkning: ett nät av små hål (varannan ruta åt båda hållen) med fyllda mönster: romber,
			# rosetter och en tät bård mot fållen som slutar i en tandad kant
			if hem < cell * 1.5:
				return cover.darkened(0.04)
			if hem < cell * 2.5:
				return hole if posmod(ci + cj, 2) == 1 else cover
			if hem < cell * 6.0:
				return cover.darkened(0.03 * float(posmod(ci + cj, 2)))
			var a := posmod(ci, 24) - 12
			var b := posmod(cj, 24) - 12
			var m := absi(a) + absi(b)
			var filled := (m >= 6 and m <= 8) or m <= 2 or (absi(a) == absi(b) and m >= 14 and m <= 18) or absi(a) == 12 or absi(b) == 12
			if not filled and posmod(ci, 2) == 1 and posmod(cj, 2) == 1:
				return hole
			# maskorna: lite olika ljus, som tråd
			return cover.darkened(0.035 * float(posmod(ci * 3 + cj * 7, 3)) + (0.0 if filled else 0.04))
		2:
			# rutigt: två randsystem som korsar varandra (vävt), ljus botten
			var light := Color(0.9, 0.86, 0.76)
			var sx := posmod(int(floor((X + 4.0) / 0.06)), 2) == 0
			var sz := posmod(int(floor((Z + 4.0) / 0.06)), 2) == 0
			if sx and sz:
				return cover
			if sx or sz:
				return light.lerp(cover, 0.5)
			return light
		3:
			# chenille: rader av tuftade prickar och ruter som är ljusare och mer luddiga
			var a2 := posmod(ci, 10) - 5
			var b2 := posmod(cj, 10) - 5
			var m2 := absi(a2) + absi(b2)
			if m2 == 4 or (a2 == 0 and b2 == 0):
				return cover.lightened(0.22)
			if hem < 0.08 and posmod(cj + ci, 2) == 0:
				return cover.lightened(0.15)
			return cover.darkened(0.02 * float(posmod(ci + cj * 3, 3)))
		4:
			# tryckta rosetter: stora cirklar med strålar och ringar i ljusare och mörkare grönt, bård mot fållen
			if hem < 0.06:
				return cover.darkened(0.25)
			var gx := X / 0.34
			var gz := Z / 0.34
			var cx := (gx - floorf(gx) - 0.5) * 0.34
			var cz := (gz - floorf(gz) - 0.5) * 0.34
			var r := sqrt(cx * cx + cz * cz)
			var ang := atan2(cz, cx)
			var ray := 0.5 + 0.5 * cos(ang * 24.0)
			var c4 := cover
			if r < 0.15:
				c4 = cover.lightened(0.18 * ray * smoothstep(0.02, 0.06, r))
				if absf(r - 0.1) < 0.008 or absf(r - 0.145) < 0.006:
					c4 = cover.darkened(0.3)
				if r < 0.025:
					c4 = cover.lightened(0.3)
			else:
				c4 = cover.darkened(0.12 + 0.06 * sin(X * 40.0 + Z * 25.0))
			return c4
	return cover
