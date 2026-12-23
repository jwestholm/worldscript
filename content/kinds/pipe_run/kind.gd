extends RefCounted
## Rörgata längs lokala +X från origo (i takhöjd). Isolerade rör: tjock isolering i längder med band emellan,
## sönderriven på sina ställen så att röret syns; nakna rör: järn med flänsar. Upphängningar av plattjärn.

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var key := "pipes:%.1f:%s:%.1f:%.1f:%s" % [float(p["length_m"]), str(p["pipes"]), float(p["hanger_m"]), snappedf(float(p["condition"]), 0.1), str(p["insulation_color"])]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(p, style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_instance_shader_parameter("seed", float(absi(hash(String(e.get("id", "")))) % 1000) * 0.37)
	root.add_child(mi)
	return root


static func _build(p: Dictionary, style: Object) -> ArrayMesh:
	var L := float(p["length_m"])
	var cond := float(p["condition"])
	var ins := Geo.begin()
	var iron := Geo.begin()
	var W := Color.WHITE
	var rs := Geo.stream(int(L * 100.0) + 7)
	var pipes: Array = p["pipes"]
	var lowest := 0.0
	for pp in pipes:
		var z := float(pp[0])
		var y := float(pp[1])
		var r := float(pp[2])
		var insulated: bool = pp[3]
		lowest = minf(lowest, y - r)
		if insulated:
			var core := r * 0.45
			# isolering i längder om ungefär en meter, band i skarvarna, ibland bortriven
			var x := 0.0
			while x < L:
				var seg := minf(rs.rng(0.8, 1.2), L - x)
				if rs.f() < cond * 0.22:
					# bortriven: naket rör och trasiga kanter
					Geo.cylinder(iron, Vector3(x, y, z), Vector3(x + seg, y, z), core, 8, W, false)
					Geo.cylinder(ins, Vector3(x, y, z), Vector3(x + 0.06, y - 0.01, z), r * 0.92, 8, W, true)
					if rs.f() < 0.5:
						# en flik som hänger ner
						Geo.box(ins, Vector3(x + seg * 0.5, y - r - 0.06, z + 0.02), Vector3(seg * 0.18, 0.06, 0.01), W, Basis(Vector3.RIGHT, rs.rng(-0.4, 0.4)))
				else:
					var sag := rs.rng(-0.006, 0.006) * cond
					Geo.cylinder(ins, Vector3(x, y, z), Vector3(x + seg, y + sag, z), r * rs.rng(0.96, 1.04), 10, W, false)
				Geo.cylinder(iron, Vector3(x + seg - 0.01, y, z), Vector3(x + seg + 0.01, y, z), r * 1.04, 10, W, false)
				x += seg
		else:
			Geo.cylinder(iron, Vector3(0, y, z), Vector3(L, y, z), r, 8, W, false)
			var fx := 0.0
			while fx < L:
				Geo.cylinder(iron, Vector3(fx, y, z), Vector3(fx + 0.025, y, z), r * 1.7, 8, W, true)
				fx += rs.rng(2.5, 4.0)
	# upphängningar: stång från taket och en bygel under rören
	var hm := float(p["hanger_m"])
	var hx := hm * 0.5
	var zmin := 1e9
	var zmax := -1e9
	for pp in pipes:
		zmin = minf(zmin, float(pp[0]) - float(pp[2]))
		zmax = maxf(zmax, float(pp[0]) + float(pp[2]))
	while hx < L:
		for zz in [zmin - 0.03, zmax + 0.03]:
			Geo.box(iron, Vector3(hx, lowest * 0.5 - 0.01, zz), Vector3(0.012, -lowest * 0.5 + 0.02, 0.012), W)
		Geo.box(iron, Vector3(hx, lowest - 0.012, (zmin + zmax) * 0.5), Vector3(0.02, 0.008, (zmax - zmin) * 0.5 + 0.04), W)
		hx += hm
	var mesh := ArrayMesh.new()
	var ic: Array = p["insulation_color"]
	var fc: Array = p["iron_color"]
	Geo.commit(ins, mesh, Wear.material(style, "paint", ic, cond), "insulation")
	Geo.commit(iron, mesh, Wear.material(style, "iron", fc, cond), "iron")
	return mesh
