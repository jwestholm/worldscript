extends RefCounted
## Varmluftsballong. Höljet är en rotationskropp (profilen nedan) i vertexfärger, våderna färgas efter mönstret;
## korg, rep och brännare under. Rörelsen och brännarens låga i balloon_fly.gd.

const Fly = preload("res://content/kinds/balloon/balloon_fly.gd")
const Geo = preload("res://engine/presentation/geo.gd")

# höljets profil: [höjd över korgen, radie] nerifrån och upp (ca 26 m högt, 9 m radie)
const PROF := [[4.5, 0.9], [6.0, 2.6], [8.5, 5.4], [11.5, 7.6], [15.0, 8.8], [18.5, 9.0], [21.5, 8.3], [24.0, 6.6], [25.6, 4.0], [26.4, 1.5], [26.6, 0.0]]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var cols: Array = p["colors"]
	var pat := String(p["pattern"])
	var st := Geo.begin()
	var n := 16
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		for k in PROF.size() - 1:
			var r0 := float(PROF[k][1])
			var r1 := float(PROF[k + 1][1])
			var y0 := float(PROF[k][0])
			var y1 := float(PROF[k + 1][0])
			var ci := i % cols.size()
			if pat == "bands":
				ci = k % cols.size()
			elif pat == "checker":
				ci = (i + k) % cols.size()
			var cc: Array = cols[ci]
			var c := Color(float(cc[0]), float(cc[1]), float(cc[2]))
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p01 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p10 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var nrm := (p01 - p00).cross(p10 - p00).normalized()
			if nrm.dot(Vector3(cos((a0 + a1) * 0.5), 0.3, sin((a0 + a1) * 0.5))) < 0.0:
				nrm = -nrm
			Geo.tri(st, p00, p01, p11, nrm, c)
			Geo.tri(st, p00, p11, p10, nrm, c)
	# korg, rep, brännarram
	Geo.box(st, Vector3(0, 0.55, 0), Vector3(0.75, 0.55, 0.75), Color(0.45, 0.32, 0.18))
	Geo.box(st, Vector3(0, 1.12, 0), Vector3(0.8, 0.05, 0.8), Color(0.3, 0.2, 0.12))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var a := Vector3(0.7 * sx, 1.1, 0.7 * sz)
			var b := Vector3(0.85 * sx, 4.6, 0.85 * sz)
			Geo.box(st, (a + b) * 0.5, Vector3(0.02, (b.y - a.y) * 0.5, 0.02), Color(0.2, 0.2, 0.2))
	Geo.box(st, Vector3(0, 3.0, 0), Vector3(0.35, 0.15, 0.35), Color(0.6, 0.6, 0.62))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(e.get("id", "balloon")))
	for i in 3:
		var pc := Color.from_hsv(rng.randf(), 0.6, 0.8)
		var x := rng.randf_range(-0.45, 0.45)
		var z := rng.randf_range(-0.45, 0.45)
		Geo.box(st, Vector3(x, 1.4, z), Vector3(0.16, 0.25, 0.12), pc)
		Geo.box(st, Vector3(x, 1.78, z), Vector3(0.1, 0.11, 0.1), Color(0.85, 0.65, 0.5))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("balloon", 0.7), "balloon")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	# lågan: en liten kon, ljus
	var flame := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.25
	cm.height = 1.4
	flame.mesh = cm
	flame.position = Vector3(0, 3.9, 0)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.75, 0.3)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.6, 0.2)
	fm.emission_energy_multiplier = 4.0
	flame.material_override = fm
	var light := OmniLight3D.new()
	light.position = Vector3(0, 6.0, 0)
	light.light_color = Color(1.0, 0.65, 0.3)
	light.omni_range = 14.0
	var f := Fly.new()
	f.name = "Balloon"
	var d: Array = p["drift"]
	f.setup(mi, flame, light, float(p["height_m"]), Vector2(float(d[0]), float(d[1])), float(p["drift_m"]), rng.randf())
	root.add_child(f)
	return root
