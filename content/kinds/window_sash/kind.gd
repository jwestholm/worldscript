extends RefCounted
## Fönsterbåge: rutornas ramar (fyra ribbor var, egna lådor så att de lossnar en och en). Lokalt: origo mitt på
## bågens underkant, bågen i planet z = 0, bredd längs x. Byggnadsskalet bygger sina egna på samma sätt.
const Geo = preload("res://engine/presentation/geo.gd")


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var w := clampf(float(p.get("w", 1.2)), 0.4, 2.4)
	var h := clampf(float(p.get("h", 1.5)), 0.4, 2.4)
	var cols := clampi(int(p.get("cols", 2)), 1, 4)
	var rows := clampi(int(p.get("rows", 3)), 1, 4)
	var mesh: ArrayMesh = style.cached("window_sash:%.2f:%.2f:%d:%d" % [w, h, cols, rows],
		func() -> ArrayMesh: return _build(w, h, cols, rows, style))
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _build(w: float, h: float, cols: int, rows: int, style: Object) -> ArrayMesh:
	var m := ArrayMesh.new()
	var st := Geo.begin()
	var frame := Color(0.82, 0.82, 0.78)
	var pw := w / cols
	var ph := h / rows
	for ci: int in cols:
		for ri: int in rows:
			var pc := Vector3(-w * 0.5 + pw * (ci + 0.5), ph * (ri + 0.5), 0.0)
			var hx := pw * 0.5 - 0.04
			var hy := ph * 0.5 - 0.04
			# glipor (2-4 mm) mellan ribborna: annars hänger de ihop till en del och lossnar inte
			Geo.box(st, pc + Vector3(0, hy + 0.02, 0), Vector3(hx + 0.037, 0.018, 0.025), frame)
			Geo.box(st, pc - Vector3(0, hy + 0.02, 0), Vector3(hx + 0.037, 0.018, 0.025), frame)
			Geo.box(st, pc + Vector3(hx + 0.02, 0, 0), Vector3(0.018, hy - 0.003, 0.025), frame)
			Geo.box(st, pc - Vector3(hx + 0.02, 0, 0), Vector3(0.018, hy - 0.003, 0.025), frame)
	Geo.commit(st, m, style.aged_mat("prop", 0.7), "wood")
	return m
