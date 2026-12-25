extends RefCounted
## Tåg: en mesh per vagn (front och slut har rundad nos), rörelsen i train_run.gd. Banan i världens koordinater.

const Run = preload("res://content/kinds/train/train_run.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const CAR_L := 26.0


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var origin := Vector3(float(e.get("x", 0.0)), float(e.get("y", 0.0)), float(e.get("z", 0.0)))
	var pts := PackedVector3Array()
	for q in p["path"]:
		pts.append(Vector3(float(q[0]), float(q[2]) if (q as Array).size() > 2 else 0.13, float(q[1])) - origin)
	if pts.size() < 2:
		return root
	var body := _c(p["body"])
	var band := _c(p["band"])
	var n := int(p["cars"])
	var cars: Array = []
	for i in n:
		var nose := 1 if i == 0 else (-1 if i == n - 1 else 0)
		var mi := MeshInstance3D.new()
		mi.mesh = style.cached("train_car_%d_%s_%s" % [nose, body.to_html(), band.to_html()], func() -> Mesh: return _car(nose, body, band, style))
		root.add_child(mi)
		cars.append(mi)
	var r := Run.new()
	r.name = "Train"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(e.get("id", "train")))
	r.setup(pts, cars, CAR_L + 0.8, float(p["speed_mps"]), p["stops"], rng.randf())
	root.add_child(r)
	return root


static func _c(v: Variant) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.WHITE


## En vagn längs +z, mitten i origo. nose: 1 = nos framåt (+z), -1 = nos bakåt, 0 = mellanvagn.
static func _car(nose: int, body: Color, band: Color, style: Object) -> Mesh:
	var st := Geo.begin()
	var hl := CAR_L * 0.5
	var glass := Color(0.05, 0.06, 0.08)
	var under := Color(0.15, 0.15, 0.16)
	var w := 1.5
	var z0 := -hl + (2.5 if nose == -1 else 0.0)
	var z1 := hl - (2.5 if nose == 1 else 0.0)
	var zc := (z0 + z1) * 0.5
	var zh := (z1 - z0) * 0.5
	Geo.box(st, Vector3(0, 2.45, zc), Vector3(w, 1.35, zh), body)
	Geo.box(st, Vector3(0, 0.75, 0), Vector3(w * 0.9, 0.38, hl - 0.6), under)
	Geo.box(st, Vector3(0, 3.85, zc), Vector3(w * 0.85, 0.06, zh * 0.95), body.darkened(0.15))
	for sx in [-1.0, 1.0]:
		Geo.box(st, Vector3(w * sx, 2.75, zc), Vector3(0.012, 0.45, zh - 1.6), glass)
		Geo.box(st, Vector3(w * sx * 1.002, 1.55, zc), Vector3(0.012, 0.22, zh), band)
		for dz in [-zh * 0.55, zh * 0.55]:
			Geo.box(st, Vector3(w * sx * 1.004, 2.2, zc + dz), Vector3(0.012, 1.05, 0.65), body.darkened(0.25))
		# boggier
		for bz in [-hl + 3.5, hl - 3.5]:
			Geo.box(st, Vector3(w * 0.75 * sx, 0.5, bz), Vector3(0.12, 0.38, 1.3), Color(0.08, 0.08, 0.08))
	if nose != 0:
		# rundad nos: tre avsmalnande lådor och en lutande vindruta
		var dirz := float(nose)
		var zb := z1 if nose == 1 else z0
		for k in 3:
			var t := float(k) / 3.0
			var len := 2.5 / 3.0
			var cz := zb + dirz * (t * 2.5 + len * 0.5)
			var sw := w * (1.0 - 0.18 * t * t)
			var sh := 1.35 * (1.0 - 0.2 * t)
			Geo.box(st, Vector3(0, 2.45 - 0.2 * t, cz), Vector3(sw, sh, len * 0.5), body)
		Geo.box(st, Vector3(0, 3.0, zb + dirz * 1.2), Vector3(w * 0.8, 0.5, 1.0), glass)
		Geo.box(st, Vector3(0, 1.55, zb + dirz * 1.5), Vector3(w * 0.95, 0.22, 1.1), band)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("train", 0.45), "car")
	return mesh
