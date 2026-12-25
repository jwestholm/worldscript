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
