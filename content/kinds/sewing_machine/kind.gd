extends RefCounted
## Trampsymaskin av Singer-typ (lokalt: baksidan mot väggen vid -z, den som syr sitter på +z-sidan, origo på
## golvet mitt under). Två gjutjärnsgavlar med spiraler och galler på små hjul, en gallertrampa på en axel,
## svänghjulet till höger med vevstake och rem upp genom skivan, en träskiva med lådor till vänster, och det
## svarta maskinhuvudet: bädd, pelare, arm och huvud med guldornament, förnicklad frontplåt, handhjul,
## nålstång, pressarfot och en trådrulle.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")

const TOP := 0.76


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance_aged(e, style, "sewing_machine:0", func() -> ArrayMesh: return _build(style))


static func _build(style: Object) -> ArrayMesh:
	var S := F.surfaces()
	_stand(S)
	_cabinet(S)
	_head(S)
	return F.commit(S, style, 0.45)


## Gjutjärnsstativet: två gavlar, tvärstag, trampa och svänghjul.
static func _stand(S: Dictionary) -> void:
	var ir: SurfaceTool = S["iron"]
	var W := Color.WHITE
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.36
		# fotbåge längs golvet, med tassar och hjul
		var foot: Array = []
		for k in 13:
			var t := float(k) / 12.0
			foot.append(Vector3(x, 0.05 + 0.035 * sin(PI * t), lerpf(-0.22, 0.22, t)))
		F.rod(ir, foot, 0.016, W, 8)
		for sz: float in [-1.0, 1.0]:
			F.ball(ir, Vector3(x, 0.05, sz * 0.22), 0.024, W, 10)
			Geo.cylinder(ir, Vector3(x - 0.012, 0.022, sz * 0.22), Vector3(x + 0.012, 0.022, sz * 0.22), 0.022, 12, W)
		# benen: svängda upp mot överramen
		for sz: float in [-1.0, 1.0]:
			var leg: Array = []
			for k in 11:
				var t := float(k) / 10.0
				leg.append(Vector3(x, lerpf(0.06, TOP - 0.05, t), sz * (0.21 - 0.07 * sin(PI * t * 0.8))))
			F.rod(ir, leg, 0.016, W, 8)
		# överramen under skivan
		F.rod(ir, [Vector3(x, TOP - 0.05, -0.2), Vector3(x, TOP - 0.05, 0.2)], 0.018, W, 8)
		F.rod(ir, [Vector3(x, TOP - 0.12, -0.16), Vector3(x, TOP - 0.12, 0.16)], 0.012, W, 8)
		# gallret i gaveln: en oval ring, spiraler och lodräta pinnar
		var oc := Vector3(x, 0.42, 0)
		var ring: Array = []
		for k in 29:
			var a := TAU * float(k) / 28.0
			ring.append(oc + Vector3(0, sin(a) * 0.17, cos(a) * 0.11))
		F.rod(ir, ring, 0.011, W, 6)
		for sz: float in [-1.0, 1.0]:
			F.rod(ir, F.spiral(oc + Vector3(0, 0.08, sz * 0.04), Vector3(0, 0, sz), Vector3.UP, PI * 0.5, PI * 2.5, 0.07, 0.012, 18), 0.008, W, 6)
			F.rod(ir, F.spiral(oc + Vector3(0, -0.08, sz * 0.04), Vector3(0, 0, sz), Vector3.DOWN, PI * 0.5, PI * 2.5, 0.07, 0.012, 18), 0.008, W, 6)
			# spiraler mellan ovalen och benen
			F.rod(ir, F.spiral(Vector3(x, 0.22, sz * 0.15), Vector3(0, 0, sz), Vector3.UP, PI, PI * 2.6, 0.06, 0.01, 14), 0.008, W, 6)
			F.rod(ir, F.spiral(Vector3(x, 0.62, sz * 0.12), Vector3(0, 0, sz), Vector3.DOWN, PI, PI * 2.6, 0.05, 0.01, 14), 0.008, W, 6)
		F.rod(ir, [oc + Vector3(0, 0.17, 0), Vector3(x, TOP - 0.12, 0)], 0.01, W, 6)
		F.rod(ir, [oc + Vector3(0, -0.17, 0), Vector3(x, 0.08, 0)], 0.01, W, 6)
		F.lathe(ir, oc + Vector3(-0.012, 0, 0), oc + Vector3(0.012, 0, 0), [Vector2(0, 0.03), Vector2(0.5, 0.035), Vector2(1, 0.03)], W, 12)
	# tvärstag mellan gavlarna (baktill, lågt) och trampans axel
	F.rod(ir, [Vector3(-0.36, 0.2, -0.17), Vector3(0.36, 0.2, -0.17)], 0.013, W, 8)
	F.rod(ir, [Vector3(-0.36, 0.13, 0.0), Vector3(0.36, 0.13, 0.0)], 0.01, W, 8)
	# trampan: en ram med galler, lite framåtlutad
	var tb := Basis(Vector3.RIGHT, 0.18)
	var tc := Vector3(0, 0.135, 0.0)
	var tw := 0.25
	var td := 0.15
	var frame: Array = [Vector3(-tw, 0, -td), Vector3(tw, 0, -td), Vector3(tw, 0, td), Vector3(-tw, 0, td), Vector3(-tw, 0, -td)]
	var fp: Array = []
	for p: Vector3 in frame:
		fp.append(tc + tb * p)
	F.rod(ir, fp, 0.012, W, 6)
	for k in 9:
		var x := lerpf(-tw, tw, float(k) / 8.0)
		F.rod(ir, [tc + tb * Vector3(x, 0, -td), tc + tb * Vector3(x, 0, td)], 0.0055, W, 4)
	for k in 5:
		var z := lerpf(-td, td, float(k) / 4.0)
		F.rod(ir, [tc + tb * Vector3(-tw, 0, z), tc + tb * Vector3(tw, 0, z)], 0.0055, W, 4)
	# svänghjulet till höger, innanför gaveln, med vevstake ner till trampan
	var wc := Vector3(0.3, 0.44, 0.0)
	var wr := 0.17
	var rim: Array = []
	for k in 37:
		var a := TAU * float(k) / 36.0
		rim.append(wc + Vector3(0, sin(a) * wr, cos(a) * wr))
	F.rod(ir, rim, 0.016, W, 8)
	F.rod(ir, rim.map(func(p: Vector3) -> Vector3: return wc + (p - wc) * 0.9), 0.006, W, 5)
	for k in 5:
		var a := TAU * float(k) / 5.0
		var sp: Array = []
		for t in 6:
			var f := float(t) / 5.0
			var aa := a + 0.35 * sin(f * PI)
			sp.append(wc + Vector3(0, sin(aa), cos(aa)) * (0.03 + f * (wr - 0.035)))
		F.rod(ir, sp, 0.008, W, 5)
	F.lathe(ir, wc + Vector3(-0.04, 0, 0), wc + Vector3(0.03, 0, 0), [Vector2(0, 0.022), Vector2(0.3, 0.035), Vector2(0.7, 0.035), Vector2(1, 0.02)], W, 12)
	F.rod(ir, [wc + Vector3(-0.04, 0, 0), Vector3(0.36, 0.44, 0)], 0.012, W, 6)
	var crank := wc + Vector3(-0.045, -0.05, 0.03)
	F.rod(ir, [crank, tc + tb * Vector3(0.2, 0.0, -0.11)], 0.008, W, 6)
	# remmen: från svänghjulet upp genom skivan till handhjulet
	var belt := Color(0.32, 0.2, 0.12)
	F.rod(S["cloth"], [wc + Vector3(-0.01, wr, 0.0), Vector3(0.22, TOP + 0.1, -0.015)], 0.004, belt, 5)
	F.rod(S["cloth"], [wc + Vector3(-0.01, wr * 0.9, 0.06), Vector3(0.22, TOP + 0.1, 0.02)], 0.004, belt, 5)


## Träskivan med lådor (lådstapel till vänster, en låda till höger) och ett lock bakom maskinen.
static func _cabinet(S: Dictionary) -> void:
	var wd: SurfaceTool = S["gloss"]
	var wood := Color(0.36, 0.2, 0.1)
	F.cushion(wd, Vector3(0, TOP + 0.013, 0.0), Vector3(0.47, 0.013, 0.215), 0.006, {"col": wood, "dens": 6.0})
	# lådstapel till vänster: tre lådor med fyllningar och små knoppar
	var lx := -0.34
	Geo.box(wd, Vector3(lx, TOP - 0.11, 0.0), Vector3(0.1, 0.11, 0.2), wood)
	for k in 3:
		var y := TOP - 0.04 - float(k) * 0.072
		F.panel(wd, Vector3(lx, y, 0.203), 0.09, 0.031, wood.lightened(0.05), 0.01, 0.003)
		F.ball(S["brass"], Vector3(lx, y, 0.215), 0.008, Color.WHITE, 8)
	# låda till höger
	Geo.box(wd, Vector3(0.36, TOP - 0.04, 0.0), Vector3(0.09, 0.04, 0.2), wood)
	F.panel(wd, Vector3(0.36, TOP - 0.04, 0.203), 0.08, 0.031, wood.lightened(0.05), 0.01, 0.003)
	F.ball(S["brass"], Vector3(0.36, TOP - 0.04, 0.215), 0.008, Color.WHITE, 8)
	# fällbart lock bakom (står uppfällt mot väggen, gångjärn i mässing)
	Geo.box(wd, Vector3(0, TOP + 0.03, -0.235), Vector3(0.4, 0.005, 0.008), wood.darkened(0.1))


## Maskinhuvudet: svart lack med guldornament.
static func _head(S: Dictionary) -> void:
	var gl: SurfaceTool = S["gloss"]
	var ch: SurfaceTool = S["chrome"]
	var black := Color(0.035, 0.035, 0.035)
	var gold := Color(0.78, 0.6, 0.25)
	var b := Vector3(0.02, TOP + 0.026, -0.02)
	# bädden
	F.cushion(gl, b + Vector3(0, 0.025, 0), Vector3(0.18, 0.025, 0.09), 0.01, {"col": black, "dens": 20.0})
	# stygnplåt och skjutplåt (förnicklade) vid nålen
	Geo.box(ch, b + Vector3(-0.12, 0.051, 0.01), Vector3(0.04, 0.0015, 0.035), Color.WHITE)
	# pelaren och armen
	F.cushion(gl, b + Vector3(0.11, 0.14, 0), Vector3(0.042, 0.1, 0.04), 0.03, {"col": black, "dens": 24.0})
	F.cushion(gl, b + Vector3(-0.0, 0.215, 0), Vector3(0.15, 0.03, 0.032), 0.026, {"col": black, "dens": 24.0})
	# huvudet till vänster
	F.cushion(gl, b + Vector3(-0.13, 0.16, 0), Vector3(0.035, 0.08, 0.04), 0.018, {"col": black, "dens": 24.0})
	# frontplåt (förnicklad, med mönster av små kulor)
	Geo.box(ch, b + Vector3(-0.167, 0.16, 0), Vector3(0.002, 0.07, 0.035), Color.WHITE)
	for k in 6:
		F.ball(ch, b + Vector3(-0.17, 0.11 + float(k) * 0.02, 0.0), 0.004, Color.WHITE, 6)
	# nålstång, pressarfotens stång och fot, nål
	F.rod(ch, [b + Vector3(-0.13, 0.08, 0.02), b + Vector3(-0.13, 0.12, 0.02)], 0.004, Color.WHITE, 6)
	F.rod(ch, [b + Vector3(-0.13, 0.08, 0.02), b + Vector3(-0.13, 0.058, 0.02)], 0.0012, Color.WHITE, 4)
	F.rod(ch, [b + Vector3(-0.13, 0.065, -0.004), b + Vector3(-0.13, 0.12, -0.004)], 0.004, Color.WHITE, 6)
	Geo.box(ch, b + Vector3(-0.13, 0.055, -0.0), Vector3(0.006, 0.003, 0.018), Color.WHITE)
	# trådspänning på huvudets framsida, trådrulle på armen
	F.lathe(ch, b + Vector3(-0.13, 0.17, 0.04), b + Vector3(-0.13, 0.17, 0.055), [Vector2(0, 0.01), Vector2(0.5, 0.012), Vector2(1, 0.006)], Color.WHITE, 10)
	F.rod(ch, [b + Vector3(0.02, 0.245, 0), b + Vector3(0.02, 0.3, 0)], 0.002, Color.WHITE, 4)
	F.lathe(S["wood"], b + Vector3(0.02, 0.247, 0), b + Vector3(0.02, 0.29, 0), [Vector2(0, 0.012), Vector2(0.12, 0.012), Vector2(0.14, 0.009), Vector2(0.86, 0.009), Vector2(0.88, 0.012), Vector2(1, 0.012)], Color(0.6, 0.12, 0.1), 12)
	# handhjulet till höger
	var hc := b + Vector3(0.165, 0.185, 0)
	F.lathe(ch, hc, hc + Vector3(0.028, 0, 0), [Vector2(0, 0.025), Vector2(0.2, 0.065), Vector2(0.8, 0.065), Vector2(1, 0.03)], Color.WHITE, 24)
	F.lathe(gl, hc + Vector3(0.028, 0, 0), hc + Vector3(0.04, 0, 0), [Vector2(0, 0.03), Vector2(1, 0.018)], black, 16)
	# spolvindaren på bädden
	F.lathe(ch, b + Vector3(0.12, 0.06, 0.06), b + Vector3(0.12, 0.08, 0.06), [Vector2(0, 0.012), Vector2(1, 0.012)], Color.WHITE, 10)
	# guldornament: ranker längs armen och pelaren (tunna guldlinjer och små blad), ett namnfält på armen
	var zf := 0.033
	for sz: float in [-1.0, 1.0]:
		var z := b.z + sz * zf
		var arm: Array = []
		for k in 17:
			var t := float(k) / 16.0
			arm.append(Vector3(b.x - 0.12 + t * 0.22, b.y + 0.215 + 0.012 * sin(t * TAU * 2.0), z + sz * 0.0005))
		F.rod(S["gloss"], arm, 0.0018, gold, 4)
		for k in 6:
			var t2 := float(k) / 5.0
			var p := Vector3(b.x - 0.11 + t2 * 0.2, b.y + 0.215 + 0.012 * sin(t2 * TAU * 2.0 + 0.4), z + sz * 0.001)
			Geo.quad(S["gloss"], p, Vector3(0.006, 0.004, 0), Vector3(-0.002, 0.004, 0) * sz, gold if k % 2 == 0 else gold.darkened(0.2))
		# namnfältet (en guldram utan text)
		Geo.box(S["gloss"], Vector3(b.x - 0.01, b.y + 0.2, z + sz * 0.0006), Vector3(0.05, 0.0012, 0.0005), gold)
		Geo.box(S["gloss"], Vector3(b.x - 0.01, b.y + 0.228, z + sz * 0.0006), Vector3(0.05, 0.0012, 0.0005), gold)
		# pelarens ranka
		F.rod(S["gloss"], F.spiral(Vector3(b.x + 0.11, b.y + 0.12, z + sz * 0.0108), Vector3.RIGHT, Vector3.UP, 0.0, PI * 3.0, 0.03, 0.006, 20), 0.0016, gold, 4)
		# bäddens kant
		F.rod(S["gloss"], [Vector3(b.x - 0.17, b.y + 0.04, b.z + sz * 0.0905), Vector3(b.x + 0.17, b.y + 0.04, b.z + sz * 0.0905)], 0.0014, gold, 4)
