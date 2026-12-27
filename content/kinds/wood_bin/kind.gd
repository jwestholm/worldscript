extends RefCounted

const F = preload("res://content/kinds/_shared/furn.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var s := F.surfaces()
	var wood := Color(0.40, 0.29, 0.19)
	Geo.box(s["wood"], Vector3(0, 0.05, 0), Vector3(0.348, 0.023, 0.217), wood)
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			var y := 0.112 + float(i) * 0.104
			var col := wood.lightened(float(i % 3) * 0.035)
			Geo.box(s["wood"], Vector3(0, y, side * 0.224), Vector3(0.369, 0.050, 0.017), col)
			Geo.box(s["wood"], Vector3(side * 0.352, y, 0), Vector3(0.017, 0.050, 0.207), col)
		for z: float in [-0.242, 0.242]:
			Geo.box(s["iron"], Vector3(side * 0.306, 0.246, z), Vector3(0.021, 0.194, 0.004), Color.WHITE)
			for y: float in [0.09, 0.24, 0.39]:
				F.ball(s["iron"], Vector3(side * 0.306, y, z), 0.009, Color.WHITE, 6)
	if int(e.get("variant", 0)) == 1:
		for i: int in 4:
			Geo.box(s["wood"], Vector3(0, 0.489, float(i) * 0.121 - 0.1815), Vector3(0.375, 0.014, 0.059), wood.lightened(0.05))
		Geo.box(s["iron"], Vector3(0, 0.518, 0.02), Vector3(0.067, 0.009, 0.012), Color.WHITE)
	else:
		var fill := clampi(int(p.get("fill", 8)), 0, 10)
		var rng := Geo.stream(19283)
		for i: int in fill:
			var x := (float(i % 5) - 2.0) * 0.125 + rng.rng(-0.016, 0.016)
			var y := 0.127 + (1.0 if i >= 5 else 0.0) * 0.108
			var a := Vector3(x, y, -0.18 + rng.rng(0.0, 0.05))
			var b := Vector3(x + rng.rng(-0.02, 0.02), y + rng.rng(-0.016, 0.035), 0.17 - rng.rng(0.0, 0.04))
			var radius := rng.rng(0.047, 0.063)
			Geo.cylinder(s["wood"], a, b, radius, 6, wood.darkened(0.30), false)
			var along := (b - a).normalized()
			for end: Vector3 in [a, b]:
				var sign_z := -1.0 if end.z < 0.0 else 1.0
				Geo.cylinder(s["wood"], end, end + along * (0.001 * sign_z), radius * 0.89, 6, Color(0.70, 0.54, 0.33))
				Geo.cylinder(s["wood"], end, end + along * (0.002 * sign_z), radius * 0.30, 6, Color(0.52, 0.36, 0.22))
	var result := MeshInstance3D.new()
	result.mesh = F.commit(s, style, 0.53)
	return result
