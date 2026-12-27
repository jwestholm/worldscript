extends RefCounted
## Småsaker i PANG!:s sovrum, att ställa på sängbord, byrå och hyllor (data.lift_m eller furnish y_off):
##   0 väckarklocka (plastlåda, urtavla av papper, glas framför, visare)
##   1 bokhög (3-5 liggande böcker, var och en lossnar för sig: "books")
##   2 smyckeskrin i trä med öppet lock, spegel i locket och sammetsfoder
##   3 tre parfymflaskor (dubbelväggigt glas, egna korkar i metall och plast)
##   4 stående fotoram (ekram i fyra ribbor, glas, foto i papper, stöd bak)
##   5 pilea i glaserad keramikkruka (jord, stjälkar och runda blad, varje blad en egen del)
##   6 nallebjörn (tyg: kropp, huvud, nos, öron, armar, ben; ögon och nos i plast)
## Origo mitt under föremålet, framsidan mot +z. data.color = huvudfärg (klockans plast, skrinets lack,
## krukans glasyr, nallens päls, fotots himmel ...); tomt ger variantens egen.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const HO = preload("res://content/kinds/_shared/home.gd")
const B = preload("res://content/kinds/_shared/bedroom_geo.gd")

const DEFAULTS := [Color(0.93, 0.92, 0.88), Color(0.5, 0.5, 0.5), Color(0.93, 0.92, 0.89), Color(0.95, 0.82, 0.78),
	Color(0.55, 0.72, 0.86), Color(0.9, 0.89, 0.85), Color(0.62, 0.45, 0.3)]
const PAGES := Color(0.93, 0.9, 0.82)
const BLACK := Color(0.06, 0.06, 0.06)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 6)
	var col: Color = B.color(p.get("color", []), DEFAULTS[v])
	var sid: int = absi(hash(String(e.get("id", "")))) % 7 if v == 1 else 0
	var key: String = "home_decor:%d:%s:%d" % [v, col.to_html(false), sid]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, sid, style))
	var root: Node3D = H.root_with(mesh)
	(root.get_child(0) as Node3D).position = Vector3(0, float(p.get("lift_m", 0.0)), 0)
	return root


static func _build(v: int, col: Color, sid: int, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var mats: Dictionary = {}
	match v:
		0: _clock(S, mats, col, style)
		1: _books(S, sid)
		2: _jewel_box(S, mats, col, style)
		3: _perfume(S, mats, col, style)
		4: _photo(S, mats, col, style)
		5: _pilea(S, col)
		6: _teddy(S, col)
	return B.commit(S, style, mats)


## Platt rund skiva med axeln längs ax (framåt): c = baksidans mitt.
static func _flat_disc(st: SurfaceTool, c: Vector3, r: float, t: float, col: Color, ax: Vector3 = Vector3(0, 0, 1), sides: int = 28) -> void:
	var e: float = minf(t * 0.4, r * 0.2)
	HO.revolve(st, [Vector2(0, 0), Vector2(r - e, 0), Vector2(r, e), Vector2(r, t - e), Vector2(r - e, t), Vector2(0, t)], col, sides, c, ax)


static func _clock(S: Dictionary, mats: Dictionary, col: Color, style: Object) -> void:
	var pl: SurfaceTool = H.st(S, "plastic", "plastic")
	var face: SurfaceTool = H.st(S, "paper", "paper")
	var glass: SurfaceTool = H.st(S, "glass", "")
	var hands: SurfaceTool = H.st(S, H.key("plastic", "hands"), "plastic_matt")
	mats["glass"] = HO.glass_mat(style, Color(0.92, 0.96, 0.95), 0.08, 0.7)
	# kropp: rundad låda 11 x 8,5 x 5,5 cm på två små fötter
	var hy: float = 0.0425
	var y0: float = 0.006
	H.rbox(pl, Vector3(0, y0 + hy, 0), Vector3(0.055, hy, 0.0275), 0.016, col, Basis(), 3)
	for sx: float in [-1.0, 1.0]:
		H.rbox(pl, Vector3(sx * 0.035, y0 * 0.5 + 0.0005, 0), Vector3(0.008, y0 * 0.5, 0.018), 0.002, col.darkened(0.25), Basis(), 1)
	# urtavla, glas och en rund knapp ovanpå
	var cy: float = y0 + hy
	_flat_disc(face, Vector3(0, cy, 0.0273), 0.034, 0.0015, Color(0.97, 0.97, 0.95))
	_flat_disc(glass, Vector3(0, cy, 0.0292), 0.036, 0.002, Color.WHITE)
	H.rbox(pl, Vector3(0.025, y0 + hy * 2.0 + 0.003, -0.005), Vector3(0.012, 0.004, 0.008), 0.003, col.darkened(0.12), Basis(), 2)
	# timmarkeringar och visare (10:10)
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0
		var d := Vector2(sin(a), cos(a))
		var ln: float = 0.004 if k % 3 == 0 else 0.0022
		H.rbox(hands, Vector3(d.x * 0.028, cy + d.y * 0.028, 0.0291), Vector3(0.0006, ln, 0.0002), 0.0, BLACK, Basis(Vector3.FORWARD, a), 1)
	for hand: Array in [[-PI / 3.0, 0.018, 0.0012], [PI / 3.0 + 0.1, 0.026, 0.0008]]:
		var a2: float = float(hand[0])
		var L: float = float(hand[1])
		H.rbox(hands, Vector3(sin(a2) * L * 0.4, cy + cos(a2) * L * 0.4, 0.02905 - 0.0003), Vector3(float(hand[2]), L * 0.5, 0.00025), 0.0, BLACK, Basis(Vector3.FORWARD, a2), 1)


## Bokhög: 3-5 böcker som ligger på varandra, störst underst, lätt vridna. Ryggen mot +z.
static func _books(S: Dictionary, sid: int) -> void:
	var st: SurfaceTool = H.st(S, "books", "books")
	var rs := H.Geo.stream(7919 + sid * 31)
	var n: int = 3 + int(rs.f() * 3.0)
	var y: float = 0.0
	var spines: Array = [Color(0.14, 0.2, 0.32), Color(0.88, 0.86, 0.8), Color(0.6, 0.18, 0.14), Color(0.26, 0.38, 0.3),
		Color(0.8, 0.62, 0.3), Color(0.15, 0.15, 0.16), Color(0.85, 0.45, 0.32), Color(0.5, 0.6, 0.68)]
	for k: int in n:
		var t: float = rs.rng(0.018, 0.04)
		var w: float = rs.rng(0.2, 0.25) - float(k) * 0.012
		var d: float = rs.rng(0.14, 0.17) - float(k) * 0.008
		var cc: Color = spines[int(rs.f() * float(spines.size())) % spines.size()]
		var sc: Color = Color(cc.r, cc.g, cc.b, rs.f())
		var yaw: float = rs.rng(-0.12, 0.12)
		var fn := func(_q: Vector3, nn: Vector3) -> Color:
			if nn.z > 0.7 or absf(nn.y) > 0.7:
				return sc
			return Color(PAGES.r, PAGES.g, PAGES.b, sc.a)
		H.rbox(st, Vector3(rs.rng(-0.01, 0.01), y + t * 0.5 + 0.0003, rs.rng(-0.008, 0.008)), Vector3(w * 0.5, t * 0.5, d * 0.5), 0.0, sc, Basis(Vector3.UP, yaw), 1, [], fn)
		y += t + 0.0006


## Smyckeskrin 20 x 7 x 13 cm: botten och fyra väggar, sammetsfoder, lock på gångjärn bak (öppet), spegel i locket.
static func _jewel_box(S: Dictionary, _mats: Dictionary, col: Color, style: Object) -> void:
	var w: SurfaceTool = H.st(S, "wood", "lacquer")
	var fab: SurfaceTool = H.st(S, "fabric", "fabric")
	var mir: SurfaceTool = H.st(S, "mirror", "")
	_mats["mirror"] = B.mirror_mat(style)
	var hw: float = 0.1
	var hd: float = 0.065
	var ht: float = 0.06
	var t: float = 0.008
	B.board(w, Vector3(0, t * 0.5, 0), Vector3(hw, t * 0.5, hd), col, 0.002)
	for sz: float in [-1.0, 1.0]:
		B.board(w, Vector3(0, t + (ht - t) * 0.5, sz * (hd - t * 0.5)), Vector3(hw, (ht - t) * 0.5, t * 0.5), col, 0.0015)
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (hw - t * 0.5), t + (ht - t) * 0.5, 0), Vector3(t * 0.5, (ht - t) * 0.5, hd - t), col, 0.0015)
	# foder: botten och en mittsarg med fack
	var vel := Color(0.45, 0.1, 0.16)
	B.board(fab, Vector3(0, t + 0.006, 0), Vector3(hw - t, 0.006, hd - t), vel, 0.003)
	B.board(fab, Vector3(-0.03, t + 0.012 + 0.012, 0), Vector3(0.004, 0.012, hd - t), vel.darkened(0.1), 0.002)
	for k: int in 3:
		H.rbox(fab, Vector3(0.035, t + 0.018, -hd + t + 0.02 + float(k) * 0.03), Vector3(hw - t - 0.035 - 0.004, 0.006, 0.012), 0.005, vel.lightened(0.05), Basis(), 2)
	# lock: gångjärn vid bakre överkanten, öppet 105 grader
	var a: float = deg_to_rad(105.0)
	var b := Basis(Vector3.RIGHT, -a)
	var hinge := Vector3(0, ht, -hd)
	var lt: float = 0.012
	H.rbox(w, hinge + b * Vector3(0, lt * 0.5, hd), Vector3(hw, lt * 0.5, hd), 0.002, col, b, 1)
	var bm: Basis = b * Basis(Vector3.RIGHT, PI * 0.5)
	B.mirror(mir, hinge + b * Vector3(0, -0.0022, hd), Vector3(hw - 0.015, hd - 0.015, 0.002), bm)


## Tre parfymflaskor (dubbelväggigt glas med rundad mynning), korkar som egna kroppar.
static func _perfume(S: Dictionary, mats: Dictionary, col: Color, style: Object) -> void:
	var cap_m: SurfaceTool = H.st(S, "metal", "chrome")
	var cap_p: SurfaceTool = H.st(S, "plastic", "plastic_gloss")
	var tints: Array = [col, Color(0.98, 0.86, 0.55), Color(0.82, 0.9, 0.98)]
	var outs: Array = [
		[Vector2(0.024, 0.0), Vector2(0.027, 0.003), Vector2(0.028, 0.012), Vector2(0.028, 0.075), Vector2(0.024, 0.085), Vector2(0.01, 0.09), Vector2(0.0085, 0.098)],
		[Vector2(0.028, 0.0), Vector2(0.036, 0.008), Vector2(0.04, 0.03), Vector2(0.036, 0.05), Vector2(0.022, 0.062), Vector2(0.009, 0.066), Vector2(0.0085, 0.072)],
		[Vector2(0.017, 0.0), Vector2(0.019, 0.003), Vector2(0.019, 0.11), Vector2(0.015, 0.118), Vector2(0.007, 0.121), Vector2(0.0065, 0.127)],
	]
	var at: Array = [Vector3(-0.055, 0, 0.0), Vector3(0.0, 0, 0.02), Vector3(0.05, 0, -0.01)]
	var sides: Array = [8, 32, 32]
	for k: int in 3:
		var key: String = H.key("glass", "p%d" % k)
		var g: SurfaceTool = H.st(S, key, "")
		mats[key] = HO.glass_mat(style, tints[k], 0.22, 0.85)
		var prof: Array = outs[k]
		HO.revolve(g, HO.vessel_profile(prof, 0.0028, 0.008), Color.WHITE, int(sides[k]), at[k])
		var top: float = (prof[prof.size() - 1] as Vector2).y
		var p0: Vector3 = at[k]
		if k == 1:
			HO.ball(cap_m, p0 + Vector3(0, top + 0.016, 0), 0.016, Color(0.85, 0.72, 0.45), 16)
		elif k == 0:
			H.rbox(cap_p, p0 + Vector3(0, top + 0.012, 0), Vector3(0.016, 0.014, 0.016), 0.004, BLACK, Basis(), 2)
		else:
			H.disc(cap_m, p0 + Vector3(0, top - 0.002, 0), 0.011, 0.03, 0.003, Color(0.8, 0.8, 0.82), 20)


## Stående fotoram 15 x 20 cm: ekram i fyra ribbor, glas, foto (himmel, berg, sjö), bakskiva och stöd.
static func _photo(S: Dictionary, mats: Dictionary, col: Color, style: Object) -> void:
	var w: SurfaceTool = H.st(S, "wood", "oak")
	var glass: SurfaceTool = H.st(S, "glass", "")
	var paper: SurfaceTool = H.st(S, "paper", "paper")
	var back: SurfaceTool = H.st(S, "board", "matt")
	mats["glass"] = HO.glass_mat(style, Color(0.92, 0.96, 0.95), 0.06, 0.7)
	var tilt: float = 0.2
	var b := Basis(Vector3.RIGHT, -tilt)
	var mw: float = 0.075
	var mh: float = 0.1
	var fr: float = 0.014
	var base := Vector3(0, 0.0, 0.0)
	var cc: Vector3 = base + b * Vector3(0, mh, 0.009)
	for side: float in [-1.0, 1.0]:
		H.rbox(w, cc + b * Vector3(side * (mw - fr * 0.5), 0, 0), Vector3(fr * 0.5, mh, 0.009), 0.002, B.OAK, b, 1)
		H.rbox(w, cc + b * Vector3(0, side * (mh - fr * 0.5), 0), Vector3(mw - fr - 0.0005, fr * 0.5, 0.009), 0.002, B.OAK, b, 1)
	B.board(back, cc + b * Vector3(0, 0, -0.006), Vector3(mw - fr + 0.003, mh - fr + 0.003, 0.0025), Color(0.3, 0.27, 0.24), 0.0005)
	var sky: Color = col
	var pic := func(q: Vector3, n: Vector3) -> Color:
		if n.z < 0.6:
			return Color(0.95, 0.95, 0.93)
		var yy: float = q.y / (mh - fr)
		var hill: float = -0.1 + 0.25 * sin(q.x * 40.0 + 0.6) * 0.6
		if yy > hill + 0.15:
			return sky.lerp(Color(0.95, 0.95, 0.97), clampf(1.0 - yy, 0.0, 1.0) * 0.5)
		if yy > -0.35:
			return Color(0.32, 0.42, 0.36).lerp(Color(0.5, 0.56, 0.6), clampf((yy + 0.35) * 0.8, 0.0, 1.0))
		return Color(0.28, 0.45, 0.6).darkened(clampf(-yy - 0.35, 0.0, 1.0) * 0.6)
	H.rbox(paper, cc + b * Vector3(0, 0, -0.0025), Vector3(mw - fr + 0.002, mh - fr + 0.002, 0.0007), 0.0, Color.WHITE, b, 1, [], pic)
	H.rbox(glass, cc + b * Vector3(0, 0, 0.0005), Vector3(mw - fr + 0.002, mh - fr + 0.002, 0.001), 0.0, Color.WHITE, b, 1)
	# stödet bak: en skiva från bakskivans mitt ner till bordet
	var top_s: Vector3 = cc + b * Vector3(0, 0.02, -0.009)
	var foot := Vector3(0, 0.002, top_s.z - 0.085)
	var dir: Vector3 = top_s - foot
	var bs := Basis(Vector3.RIGHT, atan2(dir.z, dir.y))
	H.rbox(back, (top_s + foot) * 0.5, Vector3(0.012, dir.length() * 0.5, 0.0025), 0.0005, Color(0.3, 0.27, 0.24), bs, 1)


## Pilea (elefantöra) i en glaserad keramikkruka ø 12 cm: jord, stjälkar och runda blad.
static func _pilea(S: Dictionary, col: Color) -> void:
	var cer: SurfaceTool = H.st(S, "ceramic", "plastic_gloss")
	var soil: SurfaceTool = H.st(S, "soil", "matt")
	var stem: SurfaceTool = H.st(S, H.key("plant", "stems"), "matt")
	var leaf: SurfaceTool = H.st(S, "plant", "satin")
	var pot: Array = [Vector2(0.042, 0.0), Vector2(0.048, 0.004), Vector2(0.056, 0.04), Vector2(0.06, 0.08), Vector2(0.06, 0.1)]
	HO.revolve(cer, HO.vessel_profile(pot, 0.006, 0.012), col, 36)
	H.disc(soil, Vector3(0, 0.08, 0), 0.0535, 0.006, 0.0, Color(0.24, 0.17, 0.11), 28)
	var rs := H.Geo.stream(4111)
	var n: int = 13
	for k: int in n:
		var a: float = TAU * float(k) / float(n) * 2.618 + rs.rng(-0.2, 0.2)
		var out: float = rs.rng(0.04, 0.13)
		var up: float = rs.rng(0.06, 0.16)
		var r0 := Vector3(cos(a) * 0.008, 0.085, sin(a) * 0.008)
		var tip := Vector3(cos(a) * out, 0.085 + up, sin(a) * out)
		H.rod(stem, r0, tip, 0.0018, Color(0.45, 0.55, 0.3), 6)
		var lr: float = rs.rng(0.022, 0.036)
		# bladet: rund skiva vinkelrät mot en riktning mellan uppåt och utåt, fäst i mitten (sköldformat)
		var nd: Vector3 = (Vector3.UP * 1.4 + Vector3(cos(a), 0, sin(a)) * rs.rng(0.3, 0.9)).normalized()
		var lc := Color(0.22, 0.45, 0.2).lerp(Color(0.35, 0.55, 0.25), rs.f())
		_flat_disc(leaf, tip, lr, 0.0016, lc, nd, 18)


## Sittande nallebjörn, 25 cm.
static func _teddy(S: Dictionary, col: Color) -> void:
	var f: SurfaceTool = H.st(S, "fabric", "fabric")
	var pl: SurfaceTool = H.st(S, "plastic", "plastic_gloss")
	var light: Color = col.lerp(Color(0.95, 0.88, 0.75), 0.45)
	# kropp och huvud
	HO.ball(f, Vector3(0, 0.075, 0), 0.06, col, 18, 1.25)
	HO.ball(f, Vector3(0, 0.035 + 0.12 + 0.045, 0.005), 0.052, col, 18, 0.95)
	HO.ball(f, Vector3(0, 0.188, 0.048), 0.022, light, 14, 0.8, Vector3(0, 0, 1))
	HO.ball(f, Vector3(0, 0.085, 0.045), 0.032, light, 14, 0.5, Vector3(0, 0, 1))
	for sx: float in [-1.0, 1.0]:
		# öron (platta)
		HO.ball(f, Vector3(sx * 0.04, 0.245, -0.002), 0.018, col.darkened(0.08), 12, 0.45, Vector3(0, 0, 1))
		# armar framåt-nedåt
		var sh := Vector3(sx * 0.052, 0.115, 0.01)
		var ad: Vector3 = Vector3(sx * 0.35, -0.7, 0.6).normalized()
		HO.ball(f, sh + ad * 0.04, 0.022, col, 12, 2.0, ad)
		# ben framåt
		var hip := Vector3(sx * 0.035, 0.03, 0.03)
		var ld: Vector3 = Vector3(sx * 0.25, 0.0, 1.0).normalized()
		HO.ball(f, hip + ld * 0.04 + Vector3(0, 0.003, 0), 0.026, col, 12, 1.9, ld)
		HO.ball(f, hip + ld * 0.088 + Vector3(0, 0.003, 0), 0.02, light, 12, 0.5, ld)
		# ögon
		HO.ball(pl, Vector3(sx * 0.019, 0.207, 0.046), 0.0055, BLACK, 10)
	HO.ball(pl, Vector3(0, 0.196, 0.068), 0.007, Color(0.12, 0.08, 0.07), 10, 0.7)
