extends RefCounted
## Gatumöbler i en ruta: allt i en mesh i vertexfärger, lampor i en egen yta som lyser. Riktningen är vägens
## (atan2(dx, dz)); "sida" säger på vilken sida om vägens mittlinje punkten låg.

const Geo = preload("res://engine/presentation/geo.gd")


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var st := Geo.begin()
	var ls := Geo.begin()
	var n := 0
	for it in p.get("f", []):
		var k := String(it[0])
		var c := Vector3(float(it[1]), 0.0, float(it[2]))
		var a := float(it[3])
		var w := float(it[4])
		var sd := -float(it[5]) # verktygets sida är räknad med motsatt tecken mot rt
		var fw := Vector3(sin(a), 0, cos(a))
		var rt := Vector3(fw.z, 0, -fw.x)
		match k:
			"crossing":
				_zebra(st, c, fw, rt, w)
			"traffic_signals":
				_signals(st, ls, c, fw, rt, w)
			"bus_stop":
				_shelter(st, c + rt * sd * (w * 0.5 + 2.2), fw, rt * sd)
			"bench":
				_bench(st, c, fw, rt)
			"fountain":
				_fountain(st, c)
			"stall":
				_stall(st, c, fw, rt, int(w))
			"planter":
				_planter(st, c, fw, rt, int(absf(c.x * 7.0 + c.z * 3.0)))
			"bike_rack":
				_bike_rack(st, c, fw, rt)
			"sculpture":
				_sculpture(st, c, fw, rt)
			"tree_grate":
				_tree_grate(st, c, fw, rt)
			"bronze_cyclists":
				_bronze_cyclists(st, c, fw, rt)
			"group":
				_group(st, c, fw, rt, int(w), int(absf(c.x * 13.0 + c.z * 5.0)))
			"sitters":
				_sitters(st, c, fw, rt, int(w), int(absf(c.x * 11.0 + c.z * 7.0)))
		n += 1
	if n == 0:
		return root
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("street_furniture", 0.6), "furniture")
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Geo.commit(ls, mesh, lm, "signal_lights")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


## Zebraränder: 0,5 m breda ränder längs körriktningen, 1 m mellan mitten, 3 m långa, över hela vägens bredd.
static func _zebra(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3, w: float) -> void:
	var white := Color(0.92, 0.92, 0.9)
	var nst := maxi(2, int(w / 1.0))
	for i in nst:
		var off := -w * 0.5 + (float(i) + 0.5) * w / float(nst)
		Geo.quad(st, c + rt * off + Vector3(0, 0.16, 0), fw * 1.5, rt * 0.25, white)


## Trafikljus: en stolpe på var sida om vägen, med lådan vänd mot trafiken; röd/gul/grön där en lyser.
static func _signals(st: SurfaceTool, ls: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3, w: float) -> void:
	var pole := Color(0.25, 0.26, 0.27)
	for sg in [-1.0, 1.0]:
		var b: Vector3 = c + rt * sg * (w * 0.5 + 0.8)
		Geo.box(st, b + Vector3(0, 1.6, 0), Vector3(0.06, 1.6, 0.06), pole)
		var face: Vector3 = -fw * sg
		var bx := b + Vector3(0, 2.9, 0) + face * 0.12
		Geo.box(st, bx, Vector3(0.17, 0.48, 0.17), Color(0.12, 0.12, 0.12), Basis(Vector3.UP, atan2(face.x, face.z)))
		var on := int(absf(c.x * 7.0 + c.z * 3.0)) % 3
		var cols := [Color(0.9, 0.08, 0.05), Color(0.95, 0.6, 0.05), Color(0.1, 0.85, 0.3)]
		for li in 3:
			var col: Color = cols[li] if li == on else (cols[li] as Color).darkened(0.8)
			var lc := bx + face * 0.18 + Vector3(0, 0.3 - 0.3 * float(li), 0)
			Geo.quad(ls, lc, face.cross(Vector3.UP).normalized() * -0.09, Vector3(0, 0.09, 0), col)


## Busskur: glasväggar bak och på sidorna, tak, skylt på stolpe, bänk. out pekar bort från vägen.
static func _shelter(st: SurfaceTool, c: Vector3, fw: Vector3, out: Vector3) -> void:
	var B := Basis(out, Vector3.UP, fw) # lokalt x = bort från vägen, z = längs vägen
	var frame := Color(0.3, 0.32, 0.34)
	var glass := Color(0.55, 0.65, 0.7)
	Geo.box(st, c + out * 0.8 + Vector3(0, 1.2, 0), Vector3(0.03, 1.0, 1.8), glass, B)
	for sg in [-1.0, 1.0]:
		Geo.box(st, c + fw * sg * 1.8 + out * 0.4 + Vector3(0, 1.2, 0), Vector3(0.4, 1.0, 0.03), glass, B)
		Geo.box(st, c + fw * sg * 1.8 + out * 0.8 + Vector3(0, 1.25, 0), Vector3(0.04, 1.25, 0.04), frame, B)
	Geo.box(st, c + out * 0.35 + Vector3(0, 2.5, 0), Vector3(0.8, 0.06, 2.0), frame, B)
	Geo.box(st, c + out * 0.6 + Vector3(0, 0.45, 0), Vector3(0.2, 0.05, 1.2), Color(0.5, 0.35, 0.2), B)
	# hållplatsskylt: stolpe med gul skylt
	var sp := c - fw * 2.6 - out * 0.2
	Geo.box(st, sp + Vector3(0, 1.3, 0), Vector3(0.04, 1.3, 0.04), frame, B)
	Geo.box(st, sp + Vector3(0, 2.55, 0), Vector3(0.02, 0.28, 0.28), Color(0.95, 0.8, 0.1), B)


static func _bench(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	var wood := Color(0.5, 0.33, 0.18)
	Geo.box(st, c + Vector3(0, 0.45, 0), Vector3(0.22, 0.04, 0.9), wood, B)
	Geo.box(st, c + rt * 0.22 + Vector3(0, 0.75, 0), Vector3(0.03, 0.2, 0.9), wood, B)
	for sg in [-1.0, 1.0]:
		Geo.box(st, c + fw * sg * 0.75 + Vector3(0, 0.22, 0), Vector3(0.2, 0.22, 0.04), Color(0.2, 0.2, 0.2), B)


static func _fountain(st: SurfaceTool, c: Vector3) -> void:
	var stone := Color(0.62, 0.6, 0.56)
	var water := Color(0.3, 0.45, 0.55)
	for i in 12:
		var a0 := TAU * float(i) / 12.0
		var a1 := TAU * float(i + 1) / 12.0
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		Geo.quad(st, c + (d0 + d1) * 0.5 * 3.0 + Vector3(0, 0.25, 0), (d1 - d0) * 1.5, Vector3(0, 0.25, 0), stone)
		Geo.tri(st, c + Vector3(0, 0.4, 0), c + d0 * 2.9 + Vector3(0, 0.4, 0), c + d1 * 2.9 + Vector3(0, 0.4, 0), Vector3.UP, water)
	Geo.box(st, c + Vector3(0, 0.9, 0), Vector3(0.35, 0.6, 0.35), stone)
	Geo.box(st, c + Vector3(0, 1.8, 0), Vector3(0.12, 0.4, 0.12), Color(0.85, 0.9, 0.95))


## Torgstånd 3 x 2 m: disk mot fw, fyra stolpar, ett randigt tak som lutar bakåt; variant = takets färg.
static func _stall(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3, v: int) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	var cols := [Color(0.8, 0.16, 0.14), Color(0.15, 0.4, 0.22), Color(0.16, 0.3, 0.6), Color(0.9, 0.62, 0.12),
		Color(0.55, 0.2, 0.42), Color(0.2, 0.5, 0.55)]
	var cc: Color = cols[v % cols.size()]
	var white := Color(0.93, 0.92, 0.88)
	var wood := Color(0.45, 0.32, 0.2)
	Geo.box(st, c + fw * 0.6 + Vector3(0, 0.45, 0), Vector3(1.45, 0.45, 0.35), wood, B)
	# varor på disken: lådor i olika färger
	for i in 6:
		var u := -1.2 + float(i) * 0.48
		var gc: Color = [Color(0.85, 0.3, 0.1), Color(0.3, 0.6, 0.15), Color(0.9, 0.8, 0.2), Color(0.6, 0.1, 0.15)][(i + v) % 4]
		Geo.box(st, c + fw * 0.6 + rt * u + Vector3(0, 0.98, 0), Vector3(0.2, 0.08, 0.25), gc, B)
	for sx in [-1.45, 1.45]:
		for sz in [-0.95, 0.95]:
			Geo.box(st, c + rt * sx + fw * sz + Vector3(0, 1.1, 0), Vector3(0.03, 1.1, 0.03), Color(0.3, 0.3, 0.3), B)
	# taket i ränder (fem stycken), framkant 2,3 m och bakkant 2,0 m
	for i in 6:
		var u0 := -1.6 + float(i) * (3.2 / 6.0)
		var u1 := u0 + 3.2 / 6.0
		var col := cc if i % 2 == 0 else white
		var f0 := c + rt * u0 + fw * 1.15 + Vector3(0, 2.3, 0)
		var f1 := c + rt * u1 + fw * 1.15 + Vector3(0, 2.3, 0)
		var b0 := c + rt * u0 - fw * 1.15 + Vector3(0, 2.0, 0)
		var b1 := c + rt * u1 - fw * 1.15 + Vector3(0, 2.0, 0)
		var n := (f1 - f0).cross(b0 - f0).normalized()
		if n.y < 0.0:
			n = -n
		Geo.tri(st, f0, f1, b1, n, col)
		Geo.tri(st, f0, b1, b0, n, col)
		Geo.tri(st, f0, f1, b1, -n, col.darkened(0.3))
		Geo.tri(st, f0, b1, b0, -n, col.darkened(0.3))
		# kappa längs framkanten
		Geo.quad(st, (f0 + f1) * 0.5 - Vector3(0, 0.15, 0), (f1 - f0) * 0.5, Vector3(0, 0.15, 0), col)


## Blomlåda i granit 1,6 m med buskar och blommor (variant ur läget).
static func _planter(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3, v: int) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	Geo.box(st, c + Vector3(0, 0.25, 0), Vector3(0.8, 0.25, 0.8), Color(0.55, 0.54, 0.52), B)
	var green := Color(0.2, 0.36, 0.14)
	Geo.box(st, c + Vector3(0, 0.62, 0), Vector3(0.62, 0.18, 0.62), green, B)
	Geo.box(st, c + Vector3(0, 0.85, 0), Vector3(0.4, 0.15, 0.4), green.lightened(0.1), B.rotated(Vector3.UP, 0.6))
	var fl: Color = [Color(0.85, 0.15, 0.25), Color(0.95, 0.75, 0.15), Color(0.6, 0.3, 0.75), Color(0.95, 0.95, 0.9)][v % 4]
	for i in 7:
		var a := float(i) * 2.4 + float(v)
		Geo.box(st, c + rt * cos(a) * 0.5 + fw * sin(a) * 0.5 + Vector3(0, 0.82, 0), Vector3(0.09, 0.06, 0.09), fl, B)


## Cykelställ: fem bågar i rad längs fw.
static func _bike_rack(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	var steel := Color(0.35, 0.36, 0.38)
	for i in 5:
		var q := c + fw * (float(i) - 2.0) * 0.8
		for sx in [-0.3, 0.3]:
			Geo.box(st, q + rt * sx + Vector3(0, 0.4, 0), Vector3(0.025, 0.4, 0.025), steel, B)
		Geo.box(st, q + Vector3(0, 0.8, 0), Vector3(0.33, 0.025, 0.025), steel, B)


## Skulptur: en granitsockel och en brons-figur av staplade, vridna block.
static func _sculpture(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	Geo.box(st, c + Vector3(0, 0.6, 0), Vector3(0.9, 0.6, 0.9), Color(0.5, 0.49, 0.47), B)
	var bronze := Color(0.28, 0.3, 0.22)
	var y := 1.2
	for i in 4:
		var hh := 0.45 - float(i) * 0.05
		var Bi := B.rotated(Vector3.UP, float(i) * 0.5)
		Geo.box(st, c + rt * sin(float(i)) * 0.12 + Vector3(0, y + hh, 0), Vector3(0.32 - float(i) * 0.05, hh, 0.22), bronze, Bi)
		y += hh * 2.0
	Geo.box(st, c + Vector3(0, y + 0.18, 0), Vector3(0.14, 0.18, 0.14), bronze, B)


## Trädgaller och en låg kantsten runt ett torgträd.
static func _tree_grate(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	Geo.box(st, c + Vector3(0, 0.03, 0), Vector3(1.0, 0.03, 1.0), Color(0.12, 0.12, 0.12), B)
	for s0 in [-1.0, 1.0]:
		Geo.box(st, c + rt * s0 * 1.05 + Vector3(0, 0.07, 0), Vector3(0.08, 0.07, 1.13), Color(0.6, 0.59, 0.56), B)
		Geo.box(st, c + fw * s0 * 1.05 + Vector3(0, 0.07, 0), Vector3(0.97, 0.07, 0.08), Color(0.6, 0.59, 0.56), B)


const SHIRTS := [Color(0.75, 0.2, 0.18), Color(0.2, 0.3, 0.55), Color(0.9, 0.88, 0.82), Color(0.15, 0.15, 0.17),
	Color(0.85, 0.7, 0.25), Color(0.3, 0.5, 0.35), Color(0.55, 0.35, 0.55), Color(0.4, 0.6, 0.75)]
const PANTS := [Color(0.15, 0.17, 0.25), Color(0.2, 0.2, 0.2), Color(0.45, 0.4, 0.33), Color(0.3, 0.32, 0.4)]
const SKIN := [Color(0.88, 0.7, 0.58), Color(0.78, 0.58, 0.45), Color(0.55, 0.38, 0.28), Color(0.92, 0.76, 0.64)]


## En stående person (1,6–1,85 m) vänd mot fw.
static func _person(st: SurfaceTool, c: Vector3, fw: Vector3, v: int) -> void:
	var rt := Vector3(fw.z, 0, -fw.x)
	var B := Basis(rt, Vector3.UP, fw)
	var h := 1.6 + float(v % 5) * 0.06
	var k := h / 1.75
	var sh: Color = SHIRTS[v % SHIRTS.size()]
	var pa: Color = PANTS[(v / 3) % PANTS.size()]
	var sk: Color = SKIN[(v / 7) % SKIN.size()]
	for sx in [-0.09, 0.09]:
		Geo.box(st, c + rt * sx * k + Vector3(0, 0.44 * k, 0), Vector3(0.07, 0.44, 0.08) * k, pa, B)
	Geo.box(st, c + Vector3(0, 1.17 * k, 0), Vector3(0.19, 0.3, 0.11) * k, sh, B)
	for sx in [-0.25, 0.25]:
		Geo.box(st, c + rt * sx * k + Vector3(0, 1.13 * k, 0), Vector3(0.05, 0.29, 0.055) * k, sh, B)
	Geo.box(st, c + Vector3(0, 1.6 * k, 0), Vector3(0.095, 0.115, 0.105) * k, sk, B)
	Geo.box(st, c + Vector3(0, 1.7 * k, -0.01), Vector3(0.1, 0.035, 0.11) * k, [Color(0.2, 0.14, 0.1), Color(0.55, 0.45, 0.3), Color(0.1, 0.1, 0.1)][v % 3], B)


## En grupp på n personer i en ring som pratar (vända mot mitten).
static func _group(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3, n: int, v: int) -> void:
	n = maxi(n, 1)
	for i in n:
		var a := TAU * float(i) / float(n) + float(v % 7)
		var off := (rt * cos(a) + fw * sin(a)) * (0.0 if n == 1 else 0.55)
		var face := (-off).normalized() if n > 1 else fw
		_person(st, c + off, face, v + i * 17)


## Sittande på en bänk (n stycken längs fw, ryggen mot +rt som bänken).
static func _sitters(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3, n: int, v: int) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	for i in maxi(n, 1):
		var u := (float(i) - float(n - 1) * 0.5) * 0.65
		var q := c + fw * u
		var w := v + i * 23
		var sh: Color = SHIRTS[w % SHIRTS.size()]
		var pa: Color = PANTS[(w / 3) % PANTS.size()]
		var sk: Color = SKIN[(w / 7) % SKIN.size()]
		Geo.box(st, q - rt * 0.12 + Vector3(0, 0.52, 0), Vector3(0.24, 0.07, 0.17), pa, B) # lår
		Geo.box(st, q - rt * 0.34 + Vector3(0, 0.25, 0), Vector3(0.06, 0.25, 0.15), pa, B) # underben
		Geo.box(st, q + rt * 0.08 + Vector3(0, 0.85, 0), Vector3(0.11, 0.28, 0.18), sh, B)
		Geo.box(st, q + rt * 0.06 + Vector3(0, 1.27, 0), Vector3(0.1, 0.11, 0.095), sk, B)


## Skulptur: en rad cyklister i brons på en lång, låg granitsockel (längs fw), lite förskjutna i sidled.
static func _bronze_cyclists(st: SurfaceTool, c: Vector3, fw: Vector3, rt: Vector3) -> void:
	var B := Basis(rt, Vector3.UP, fw)
	var granite := Color(0.36, 0.35, 0.34)
	var br := Color(0.2, 0.19, 0.16)
	Geo.box(st, c + Vector3(0, 0.35, 0), Vector3(1.0, 0.35, 7.0), granite, B)
	Geo.box(st, c + Vector3(0, 0.72, 0), Vector3(1.05, 0.03, 7.05), granite.darkened(0.2), B)
	for i in 8:
		var q := c + fw * (-6.0 + float(i) * 1.7) + rt * (0.35 if i % 2 == 0 else -0.3) + Vector3(0, 0.75, 0)
		# hjulen: åttkantiga ringar av tunna lådor
		for wz in [-0.55, 0.55]:
			var hc: Vector3 = q + fw * float(wz) + Vector3(0, 0.34, 0)
			for k in 8:
				var a := TAU * float(k) / 8.0
				var p := hc + fw * cos(a) * 0.32 + Vector3(0, sin(a) * 0.32, 0)
				Geo.box(st, p, Vector3(0.02, 0.03, 0.13), br, B.rotated(rt, a))
		# ram, sadel och styre
		Geo.box(st, q + Vector3(0, 0.6, 0), Vector3(0.025, 0.025, 0.5), br, B)
		Geo.box(st, q + fw * -0.15 + Vector3(0, 0.5, 0), Vector3(0.025, 0.2, 0.025), br, B)
		# cyklisten: ben, kropp lutad framåt, armar mot styret, huvud med keps
		Geo.box(st, q + fw * -0.05 + Vector3(0, 0.55, 0), Vector3(0.16, 0.28, 0.1), br, B)
		Geo.box(st, q + fw * -0.05 + Vector3(0, 1.08, 0), Vector3(0.2, 0.3, 0.13), br, B.rotated(rt, -0.35))
		Geo.box(st, q + fw * 0.25 + Vector3(0, 1.0, 0), Vector3(0.24, 0.05, 0.22), br, B)
		Geo.box(st, q + fw * 0.08 + Vector3(0, 1.5, 0), Vector3(0.1, 0.12, 0.11), br, B)
		Geo.box(st, q + fw * 0.12 + Vector3(0, 1.62, 0), Vector3(0.11, 0.03, 0.15), br, B)

