extends RefCounted
## Modern rund väggklocka (PANG!), 31 cm: ram av ek, svart eller vit plast, vit urtavla av papper med
## timstreck och minutstreck som geometri, tunt glas framför, svarta visare och en röd sekundvisare.
## Hänger på en spik: allt ligger under noden "Hang" vars origo är spiken, så att klockan kan sätta sig
## snett, gunga och falla. data.hang_y = urtavlans mitt över golvet; data.time = "HH:MM".
## Origo i väggens yta, +z ut i rummet.

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")

const R := 0.155


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var rim := String(p.get("rim", "oak"))
	if not rim in ["oak", "black", "white"]:
		rim = "oak"
	var hm := _parse_time(String(p.get("time", "10:10")))
	var key := "home_clock:%s:%d:%d" % [rim, hm.x, hm.y]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(rim, hm, style))
	var root := Node3D.new()
	var hy := float(p.get("hang_y", 1.7))
	var hang := Node3D.new()
	hang.name = "Hang"
	hang.position = Vector3(0, hy + R - 0.03, 0.0)
	root.add_child(hang)
	hang.add_child(H.mi(mesh, Vector3(0, -(R - 0.03), 0)))
	return root


static func _parse_time(t: String) -> Vector2i:
	var parts := t.split(":")
	if parts.size() < 2:
		return Vector2i(10, 10)
	return Vector2i(clampi(int(parts[0]), 0, 23) % 12, clampi(int(parts[1]), 0, 59))


static func _build(rim: String, hm: Vector2i, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var mats := {}
	var z := Vector3.BACK
	var up := Vector3.UP
	# ramen: rundad ring kring z-axeln (bakkant mot väggen), och en bakplatta
	var rname := "oak" if rim == "oak" else "plastic"
	var rc: Color = {"oak": Color(0.72, 0.55, 0.36), "black": Color(0.06, 0.06, 0.065), "white": Color(0.94, 0.94, 0.92)}[rim]
	var rs := parts.get_st(rname)
	var ring := [Vector2(R - 0.017, 0.0), Vector2(R - 0.005, 0.0), Vector2(R, 0.005), Vector2(R, 0.037), Vector2(R - 0.005, 0.044),
		Vector2(R - 0.012, 0.044), Vector2(R - 0.0145, 0.04), Vector2(R - 0.0155, 0.004)]
	H.revolve(rs, ring, rc, 72, Vector3.ZERO, z, true, 35.0, up)
	H.revolve(rs, [Vector2(0.0, 0.002), Vector2(R - 0.0165, 0.002), Vector2(R - 0.0165, 0.006), Vector2(0.0, 0.006)], rc.darkened(0.2), 48, Vector3.ZERO, z, false, 35.0, up)
	if rim == "oak":
		mats["oak"] = H.gloss_mat(style, "oak_oil", 0.5, 0.15)
	else:
		mats["plastic"] = H.gloss_mat(style, "clock_plastic", 0.3, 0.2)
	# urtavlan: tunn pappersskiva, framsidan ett polärt rutnät där strecken är mörka rutor (svetsat i en del)
	var fr := R - 0.0158
	var pa := parts.get_st("paper")
	_dial(pa, fr, 0.008, 0.0105)
	mats["paper"] = H.gloss_mat(style, "dial", 0.85)
	# glaset: tunn skiva framför visarna
	var gl := parts.get_st("glass")
	H.revolve(gl, [Vector2(0.0, 0.034), Vector2(fr + 0.001, 0.034), Vector2(fr + 0.001, 0.0355), Vector2(0.0, 0.0355)], Color.WHITE, 72, Vector3.ZERO, z, false, 35.0, up)
	mats["glass"] = H.glass_mat(style, Color(0.95, 0.97, 0.98), 0.05, 0.55)
	# visarna (egna kroppar): tim, minut, sekund (röd) och ett nav
	var me := parts.get_st("metal")
	var black := Color(0.05, 0.05, 0.055)
	var ma := TAU * float(hm.y) / 60.0
	var ha := TAU * (float(hm.x) + float(hm.y) / 60.0) / 12.0
	var sa := TAU * 0.62
	_hand(me, ha, -0.018, 0.078, 0.0042, 0.0145, black)
	_hand(me, ma, -0.022, 0.118, 0.003, 0.0185, black)
	_hand(me, sa, -0.03, 0.124, 0.0009, 0.0225, Color(0.78, 0.1, 0.08))
	H.revolve(me, [Vector2(0.0, 0.0105), Vector2(0.0045, 0.0105), Vector2(0.0045, 0.025), Vector2(0.0035, 0.0262), Vector2(0.0, 0.0262)], black, 16, Vector3.ZERO, z, false, 35.0, up)
	mats["metal"] = H.gloss_mat(style, "hands", 0.45)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


## En visare: smal platta från -back till len längs vinkeln a (medurs från tolv), halv bredd hw, på z.
static func _hand(st: SurfaceTool, a: float, back: float, len: float, hw: float, z: float, col: Color) -> void:
	var d := Vector3(sin(a), cos(a), 0.0)
	var c := d * (len + back) * 0.5
	var b := Basis(Vector3(cos(a), -sin(a), 0.0), d, Vector3.BACK)
	Geo.box(st, c + Vector3(0, 0, z), Vector3(hw, (len - back) * 0.5, 0.0007), col, b)


## Urtavlan: skiva med radien r mellan z0 och z1. Framsidan är ett polärt rutnät: 360 sektorer ytterst där
## minutstrecken (var sjätte) och timstrecken (var trettionde, tre sektorer breda och längre) är svarta rutor.
static func _dial(st: SurfaceTool, r: float, z0: float, z1: float) -> void:
	var white := Color(0.96, 0.96, 0.94)
	var ink := Color(0.06, 0.06, 0.07)
	var nf := Vector3.BACK
	var rings := [0.0, 0.05, 0.09, r - 0.03, r - 0.017, r - 0.008, r]
	var n := 360
	for ri: int in rings.size() - 1:
		var r0: float = rings[ri]
		var r1: float = rings[ri + 1]
		for k: int in n:
			var a0 := deg_to_rad(float(k) - 0.5)
			var a1 := deg_to_rad(float(k) + 0.5)
			var col := white
			var hour := k % 30 == 0 or (k + 1) % 30 == 0 or (k - 1) % 30 == 0
			if ri == 4 and k % 6 == 0:
				col = ink
			if (ri == 3 or ri == 4) and hour:
				col = ink
			var p00 := Vector3(sin(a0) * r0, cos(a0) * r0, z1)
			var p01 := Vector3(sin(a1) * r0, cos(a1) * r0, z1)
			var p10 := Vector3(sin(a0) * r1, cos(a0) * r1, z1)
			var p11 := Vector3(sin(a1) * r1, cos(a1) * r1, z1)
			if r0 > 0.0:
				H.tri_n(st, p00, p10, p11, nf, nf, nf, nf, col)
				H.tri_n(st, p00, p11, p01, nf, nf, nf, nf, col)
			else:
				H.tri_n(st, p00, p10, p11, nf, nf, nf, nf, col)
	# kant och baksida, i samma vinklar som rutnätet (så att hela tavlan är en del)
	var nb := Vector3.FORWARD
	var cb := Vector3(0, 0, z0)
	for k: int in n:
		var a0 := deg_to_rad(float(k) - 0.5)
		var a1 := deg_to_rad(float(k) + 0.5)
		var d0 := Vector3(sin(a0), cos(a0), 0.0)
		var d1 := Vector3(sin(a1), cos(a1), 0.0)
		var f0 := d0 * r + Vector3(0, 0, z1)
		var f1 := d1 * r + Vector3(0, 0, z1)
		var b0 := d0 * r + Vector3(0, 0, z0)
		var b1 := d1 * r + Vector3(0, 0, z0)
		H.tri_n(st, f0, f1, b1, d0, d1, d1, (d0 + d1).normalized(), white.darkened(0.1))
		H.tri_n(st, f0, b1, b0, d0, d1, d0, (d0 + d1).normalized(), white.darkened(0.1))
		H.tri_n(st, cb, b0, b1, nb, nb, nb, nb, white.darkened(0.1))
