extends RefCounted
## Uteservering (en rad längs lokala x, djup längs +z): parasoll (åttakantig kon på stång), runda bord, stolar,
## sittande gäster, staket och blomlådor i framkant. Allt i vertexfärger i en mesh.

const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(e.get("id", "cafe")))
	var L := float(p["length_m"])
	var D := float(p["depth_m"])
	var cols: Array = p["colors"]
	var st := Geo.begin()
	var n := maxi(1, int(L / 3.6))
	var metal := Color(0.2, 0.2, 0.22)
	for i in n:
		var x := -L * 0.5 + L * (float(i) + 0.5) / float(n)
		var z := D * 0.5
		var cc: Array = cols[i % cols.size()]
		var uc := Color(float(cc[0]), float(cc[1]), float(cc[2]))
		# parasoll: stång och åttakantig kon
		_cyl(st, Vector3(x, 0, z), 0.03, 2.5, 6, Color(0.85, 0.85, 0.82))
		for k in 8:
			var a0 := TAU * float(k) / 8.0
			var a1 := TAU * float(k + 1) / 8.0
			var tip := Vector3(x, 2.75, z)
			var p0 := Vector3(x + cos(a0) * 1.5, 2.25, z + sin(a0) * 1.5)
			var p1 := Vector3(x + cos(a1) * 1.5, 2.25, z + sin(a1) * 1.5)
			Geo.tri(st, tip, p0, p1, ((p0 + p1) * 0.5 - Vector3(x, 1.0, z)).normalized(), uc.darkened(0.06 * float(k % 2)))
			Geo.tri(st, tip, p1, p0, Vector3.DOWN, uc.darkened(0.35))
		# två bord med stolar under parasollet
		for t in [-0.7, 0.7]:
			var tc := Vector3(x + t, 0, z + rng.randf_range(-0.4, 0.4))
			_cyl(st, tc, 0.04, 0.72, 5, metal)
			_cyl(st, tc + Vector3(0, 0.72, 0), 0.35, 0.03, 8, Color(0.9, 0.9, 0.88))
			for sd in [-1.0, 1.0]:
				var ch := tc + Vector3(0, 0, sd * 0.6)
				Geo.box(st, ch + Vector3(0, 0.45, 0), Vector3(0.2, 0.025, 0.2), metal)
				Geo.box(st, ch + Vector3(0, 0.7, sd * 0.2), Vector3(0.2, 0.25, 0.02), metal)
				for lx in [-0.17, 0.17]:
					for lz in [-0.17, 0.17]:
						Geo.box(st, ch + Vector3(lx, 0.22, lz), Vector3(0.015, 0.22, 0.015), metal)
				if rng.randf() < float(p["guests"]):
					_guest(st, ch, -sd, rng)
	# staket med blomlådor i framkant (+z)
	var fz := D
	Geo.box(st, Vector3(0, 0.45, fz), Vector3(L * 0.5, 0.45, 0.03), Color(0.25, 0.22, 0.2))
	var nb := maxi(1, int(L / 2.4))
	for i in nb:
		var x := -L * 0.5 + L * (float(i) + 0.5) / float(nb)
		Geo.box(st, Vector3(x, 0.25, fz + 0.3), Vector3(0.5, 0.25, 0.22), Color(0.3, 0.27, 0.24))
		for k in 5:
			var fc: Color = [Color(0.85, 0.15, 0.2), Color(0.95, 0.75, 0.2), Color(0.9, 0.9, 0.9), Color(0.6, 0.2, 0.6)][rng.randi_range(0, 3)]
			Geo.box(st, Vector3(x - 0.4 + 0.2 * float(k), 0.58, fz + 0.3 + rng.randf_range(-0.1, 0.1)), Vector3(0.11, 0.1, 0.11), Color(0.2, 0.42, 0.15).lerp(fc, 0.6))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("cafe", 0.75), "cafe")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var root := Node3D.new()
	root.add_child(mi)
	return root


static func _cyl(st: SurfaceTool, base: Vector3, r: float, h: float, n: int, col: Color) -> void:
	for k in n:
		var a0 := TAU * float(k) / float(n)
		var a1 := TAU * float(k + 1) / float(n)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		Geo.tri(st, base + d0 * r, base + d1 * r, base + d1 * r + Vector3(0, h, 0), (d0 + d1).normalized(), col)
		Geo.tri(st, base + d0 * r, base + d1 * r + Vector3(0, h, 0), base + d0 * r + Vector3(0, h, 0), (d0 + d1).normalized(), col)
		Geo.tri(st, base + Vector3(0, h, 0), base + d0 * r + Vector3(0, h, 0), base + d1 * r + Vector3(0, h, 0), Vector3.UP, col)


## Sittande gäst vänd mot bordet (dz = riktning mot bordet längs z).
static func _guest(st: SurfaceTool, seat: Vector3, dz: float, rng: RandomNumberGenerator) -> void:
	var shirts := [Color(0.85, 0.85, 0.82), Color(0.15, 0.2, 0.35), Color(0.6, 0.15, 0.15), Color(0.2, 0.35, 0.25), Color(0.9, 0.7, 0.3), Color(0.1, 0.1, 0.1)]
	var shirt: Color = shirts[rng.randi_range(0, shirts.size() - 1)]
	var skin := Color(0.85, 0.66, 0.52).darkened(rng.randf_range(0.0, 0.4))
	var legs := Color(0.15, 0.17, 0.22)
	Geo.box(st, seat + Vector3(0, 0.55, dz * 0.1), Vector3(0.17, 0.08, 0.22), legs)
	Geo.box(st, seat + Vector3(0, 0.25, dz * 0.3), Vector3(0.14, 0.25, 0.06), legs)
	Geo.box(st, seat + Vector3(0, 0.88, -dz * 0.03), Vector3(0.19, 0.27, 0.11), shirt)
	Geo.box(st, seat + Vector3(0, 1.27, 0), Vector3(0.09, 0.11, 0.1), skin)
	Geo.box(st, seat + Vector3(0, 1.36, -dz * 0.02), Vector3(0.095, 0.04, 0.105), Color(0.2, 0.14, 0.1).lerp(Color(0.85, 0.75, 0.5), rng.randf() * 0.6))
	Geo.box(st, seat + Vector3(0.2, 0.95, dz * 0.15), Vector3(0.05, 0.05, 0.18), shirt)
	Geo.box(st, seat + Vector3(-0.2, 0.95, dz * 0.15), Vector3(0.05, 0.05, 0.18), shirt)
