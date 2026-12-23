extends RefCounted
## Papper och journalblad utspridda på golvet.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("papers", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	# variant 3: en liten bunt (på ett bord), annars utspridda på golvet
	var spread := 0.16 if v == 3 else 0.7
	for i in (5 if v == 3 else 10 + v * 4):
		var c := Vector3(rs.rng(-spread, spread), 0.004 + i * 0.0006, rs.rng(-spread * 0.7, spread * 0.7))
		var col := Color(0.7, 0.67, 0.58).darkened(rs.rng(0.1, 0.45)) # gulnat, smutsigt
		if rs.rng(0.0, 1.0) < 0.15:
			col = Color(0.72, 0.62, 0.42)
		var b := Basis(Vector3.UP, rs.rng(0, TAU)).rotated(Vector3(1, 0, 0), rs.rng(-0.06, 0.06))
		Geo.box(st, c, Vector3(0.105, 0.0008, 0.148), col, b)
		if rs.rng(0.0, 1.0) < 0.5:
			Geo.box(st, c + b * Vector3(0, 0.001, 0.02), Vector3(0.08, 0.0006, 0.004), col.darkened(0.5), b)
