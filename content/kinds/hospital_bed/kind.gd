extends RefCounted
## Sjukhussäng: stålrörsram, gavlar, madrass. Variant 0 bäddad, 1 utan madrass, 2 vält på sidan.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("hospital_bed", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	var xf := Transform3D.IDENTITY
	if v == 2:
		xf = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.45, 0.0, 0.0))
	var steel := Color(0.72, 0.73, 0.70)
	var rust := Color(0.42, 0.26, 0.16)
	var hw := 0.45
	var hl := 0.98
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Geo.cylinder(st, xf * Vector3(sx * hw, 0, sz * hl), xf * Vector3(sx * hw, 0.95 if sz < 0 else 0.7, sz * hl), 0.018, 6, steel.lerp(rust, rs.rng(0.0, 0.5)), false)
	for sz in [-1.0, 1.0]:
		var top := 0.95 if sz < 0 else 0.7
		Geo.cylinder(st, xf * Vector3(-hw, top, sz * hl), xf * Vector3(hw, top, sz * hl), 0.018, 6, steel, false)
		for i in 7:
			var x := lerpf(-hw, hw, (i + 0.5) / 7.0)
			Geo.cylinder(st, xf * Vector3(x, 0.45, sz * hl), xf * Vector3(x, top, sz * hl), 0.009, 5, steel.lerp(rust, rs.rng(0.0, 0.4)), false)
	for sx in [-1.0, 1.0]:
		Geo.cylinder(st, xf * Vector3(sx * hw, 0.42, -hl), xf * Vector3(sx * hw, 0.42, hl), 0.02, 6, steel.lerp(rust, 0.3), false)
	# fjäderbotten
	Geo.box(st, xf * Vector3(0, 0.43, 0), Vector3(hw - 0.02, 0.01, hl - 0.02), Color(0.35, 0.33, 0.30), xf.basis)
	if v != 1:
		var mat := Color(0.62, 0.58, 0.48).darkened(rs.rng(0.0, 0.25))
		var mx := Transform3D(Basis(Vector3(0, 1, 0), rs.rng(-0.08, 0.08)), Vector3(rs.rng(-0.05, 0.05), 0, 0))
		Geo.box(st, xf * (mx * Vector3(0, 0.51, 0)), Vector3(hw - 0.03, 0.07, hl - 0.04), mat, (xf * mx).basis)
		Geo.box(st, xf * (mx * Vector3(0.1, 0.585, 0.3)), Vector3(0.18, 0.004, 0.25), mat.darkened(0.45), (xf * mx).basis)
