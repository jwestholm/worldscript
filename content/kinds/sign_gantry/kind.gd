extends RefCounted
## Skyltportal: två ben och en balk (vertexfärger), tavlor i blått med vit kant (quads), text som Label3D,
## vägnummer i en egen skylt (grön för E-väg) och pilar ritade som trianglar.

const Geo = preload("res://engine/presentation/geo.gd")


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var W := float(p["width_m"])
	var clear := float(p["clear_m"])
	var panels: Array = p["panels"]
	var st := Geo.begin()
	var steel := Color(0.62, 0.63, 0.64)
	for sx in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * W * 0.5, (clear + 2.6) * 0.5, -0.3), Vector3(0.22, (clear + 2.6) * 0.5, 0.22), steel)
		Geo.box(st, Vector3(sx * W * 0.5, 0.3, -0.3), Vector3(0.6, 0.3, 0.6), Color(0.6, 0.6, 0.58))
	for y in [clear + 0.4, clear + 2.2]:
		Geo.box(st, Vector3(0, y, -0.3), Vector3(W * 0.5, 0.1, 0.1), steel)
	var n := maxi(1, panels.size())
	var pw := minf(5.6, (W - 1.0) / float(n) - 0.4)
	var ph := 2.2
	for i in n:
		if i >= panels.size():
			break
		var pd: Dictionary = panels[i]
		var cx := -W * 0.5 + 0.5 + (float(i) + 0.5) * (W - 1.0) / float(n)
		var cy := clear + 1.3
		var pc: Color = _c(pd.get("color", [0.0, 0.29, 0.6]))
		# vit kant, sedan tavlan
		Geo.quad(st, Vector3(cx, cy, -0.18), Vector3(pw * 0.5 + 0.08, 0, 0), Vector3(0, ph * 0.5 + 0.08, 0), Color(0.95, 0.95, 0.95))
		Geo.quad(st, Vector3(cx, cy, -0.17), Vector3(pw * 0.5, 0, 0), Vector3(0, ph * 0.5, 0), pc)
		Geo.box(st, Vector3(cx, cy, -0.24), Vector3(pw * 0.5 + 0.1, ph * 0.5 + 0.1, 0.05), Color(0.4, 0.4, 0.42))
		var lines: Array = pd.get("lines", [])
		var road := String(pd.get("road", ""))
		var ty := cy + 0.45
		if road != "":
			# vägnummer: grön skylt (E-väg) med vit text, upptill till vänster
			Geo.quad(st, Vector3(cx - pw * 0.5 + 0.55, cy + 0.6, -0.16), Vector3(0.42, 0, 0), Vector3(0, 0.26, 0), Color(0.95, 0.95, 0.95))
			Geo.quad(st, Vector3(cx - pw * 0.5 + 0.55, cy + 0.6, -0.155), Vector3(0.38, 0, 0), Vector3(0, 0.22, 0), Color(0.0, 0.45, 0.2))
			_label(root, road, Vector3(cx - pw * 0.5 + 0.55, cy + 0.6, -0.14), 0.3)
		for k in lines.size():
			_label(root, String(lines[k]), Vector3(cx + (0.35 if road != "" else 0.0), ty - 0.55 * float(k), -0.14), 0.4)
		var arrow := String(pd.get("arrow", ""))
		if arrow != "":
			var ac := Vector3(cx, cy - 0.68, -0.14)
			var white := Color(0.97, 0.97, 0.97)
			var dir := Vector3(0, 1, 0) if arrow == "up" else (Vector3(1, 0.35, 0).normalized() if arrow == "right" else Vector3(-1, 0.35, 0).normalized())
			var side := Vector3(-dir.y, dir.x, 0)
			Geo.quad(st, ac, dir * 0.22, side * 0.06, white)
			Geo.tri(st, ac + dir * 0.4, ac + dir * 0.18 + side * 0.18, ac + dir * 0.18 - side * 0.18, Vector3(0, 0, 1), white)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("gantry", 0.5), "gantry")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _label(root: Node3D, text: String, pos: Vector3, hgt: float) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.modulate = Color(0.97, 0.97, 0.97)
	lb.font_size = 64
	lb.pixel_size = hgt / 64.0
	lb.outline_size = 0
	lb.double_sided = false
	lb.shaded = true
	lb.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	var f := SystemFont.new()
	f.font_weight = 600
	lb.font = f
	root.add_child(lb)


static func _c(v: Variant) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color(0, 0.29, 0.6)
