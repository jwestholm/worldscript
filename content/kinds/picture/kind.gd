extends RefCounted
## Tavla på väggen (lokalt -z = väggen, origo på golvet vid väggen). Ramen är geometri med slitagematerial,
## bilden en quad med picture.gdshader (motiv, ålder, damm per instans). Hänger i en tråd från en spik:
## noden "Hang" sitter vid spiken så att den kan luta, svänga och falla (picture_node.gd).
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const PictureNode = preload("res://content/kinds/picture/picture_node.gd")
const SHADER = preload("res://content/kinds/picture/picture.gdshader")

## variant: [bredd, höjd, ramens bredd, ramens djup, material, färg, motiv, glas]
const VARIANTS := [
	[0.74, 0.54, 0.075, 0.05, "brass", [0.52, 0.42, 0.22], 0, 0.0],
	[0.44, 0.58, 0.085, 0.055, "wood", [0.22, 0.14, 0.09], 1, 0.0],
	[0.40, 0.30, 0.028, 0.025, "paint", [0.05, 0.05, 0.05], 2, 1.0],
	[0.82, 0.52, 0.07, 0.05, "brass", [0.5, 0.4, 0.2], 3, 0.0],
	[0.42, 0.56, 0.07, 0.05, "brass", [0.55, 0.44, 0.22], 5, 0.0],  # förgylld porträttram (pojken)
]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, VARIANTS.size() - 1)
	var spec: Array = VARIANTS[v]
	var w: float = spec[0]
	var h: float = spec[1]
	var fw: float = spec[2]
	var fd: float = spec[3]
	var sid := absi(hash(String(e.get("id", ""))))
	var rs := Geo.stream(sid)
	var root: Node3D = PictureNode.new()
	var hang_y := float(p.get("hang_y", 1.55))
	var top := hang_y + h * 0.5 + fw
	var nail := Vector3(0, top + 0.07, -0.015)
	var hang := Node3D.new()
	hang.name = "Hang"
	hang.position = nail
	root.add_child(hang)
	# ramen (cachad per variant), förskjuten så att spiken är origo
	var fm: ArrayMesh = style.cached("picture_frame:%d" % v, func() -> ArrayMesh:
		var st := Geo.begin()
		_frame(st, w, h, fw, fd)
		var m := ArrayMesh.new()
		Geo.commit(st, m, Wear.material(style, spec[4], spec[5], 0.85))
		return m)
	var fmi := MeshInstance3D.new()
	fmi.mesh = fm
	fmi.position = Vector3(0, hang_y, fd * 0.5 + 0.005) - nail
	hang.add_child(fmi)
	# tråden upp till spiken och spiken själv
	var wire := Geo.begin()
	var tl := Vector3(-w * 0.3, hang_y + h * 0.5 + fw * 0.6, 0.004) - nail
	var tr := Vector3(w * 0.3, hang_y + h * 0.5 + fw * 0.6, 0.004) - nail
	Geo.cylinder(wire, tl, Vector3.ZERO, 0.0012, 4, Color(0.3, 0.28, 0.25), false)
	Geo.cylinder(wire, tr, Vector3.ZERO, 0.0012, 4, Color(0.3, 0.28, 0.25), false)
	var wm := ArrayMesh.new()
	Geo.commit(wire, wm, Wear.material(style, "iron", [0.3, 0.28, 0.25], 0.8))
	var wmi := MeshInstance3D.new()
	wmi.mesh = wm
	hang.add_child(wmi)
	var nl := Geo.begin()
	Geo.cylinder(nl, nail + Vector3(0, 0, -0.01), nail + Vector3(0, 0.004, 0.02), 0.002, 5, Color(0.25, 0.2, 0.15), false)
	var nm := ArrayMesh.new()
	Geo.commit(nl, nm, Wear.material(style, "iron", [0.25, 0.2, 0.15], 0.9))
	var nmi := MeshInstance3D.new()
	nmi.mesh = nm
	root.add_child(nmi)
	# bilden
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var cmi := MeshInstance3D.new()
	cmi.name = "Canvas"
	cmi.mesh = q
	cmi.material_override = style.cached("picture_mat", func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = SHADER
		return sm)
	cmi.position = Vector3(0, hang_y, fd * 0.35 + 0.005) - nail
	var subj := int(p.get("subject", -1))
	cmi.set_instance_shader_parameter("subject", float(spec[6] if subj < 0 else subj))
	cmi.set_instance_shader_parameter("seed", float(sid % 1000) * 0.13)
	cmi.set_instance_shader_parameter("aspect", w / h)
	cmi.set_instance_shader_parameter("dust", float(p.get("dust", 0.7)) * rs.rng(0.8, 1.1))
	cmi.set_instance_shader_parameter("glass", float(spec[7]))
	hang.add_child(cmi)
	# hänger lite snett; ibland mycket
	var tilt := float(p.get("tilt_deg", 0.0))
	if tilt == 0.0:
		tilt = rs.rng(-3.0, 3.0) if rs.rng(0.0, 1.0) > 0.18 else rs.rng(9.0, 24.0) * (1.0 if rs.rng(0.0, 1.0) < 0.5 else -1.0)
	hang.rotation.z = deg_to_rad(tilt)
	root.add_to_group("wipeable")
	return root


## Profilerad ram: yttre list, en upphöjd rundad mittdel och en smal inre list mot bilden (fals).
static func _frame(st: SurfaceTool, w: float, h: float, fw: float, fd: float) -> void:
	var c := Color(1, 1, 1)
	for side in 4:
		var horiz := side < 2
		var sgn := -1.0 if side % 2 == 0 else 1.0
		var len_h := (w * 0.5 + fw) if horiz else (h * 0.5)
		var off := (h * 0.5 + fw * 0.5) if horiz else (w * 0.5 + fw * 0.5)
		var ctr := Vector3(0, sgn * off, 0) if horiz else Vector3(sgn * off, 0, 0)
		var inward := Vector3(0, -sgn, 0) if horiz else Vector3(-sgn, 0, 0)
		var along := Vector3(len_h, 0, 0) if horiz else Vector3(0, len_h, 0)
		# tre steg: yttre kant (låg), krön (högt), inre fals (låg)
		var parts := [[-0.36, 0.29, 0.6], [0.0, 0.44, 1.0], [0.36, 0.29, 0.75]]
		for pt in parts:
			var po: float = pt[0]
			var pw: float = pt[1]
			var pdz: float = pt[2]
			var half := along + (Vector3(0, fw * pw * 0.5, 0) if horiz else Vector3(fw * pw * 0.5, 0, 0)) + Vector3(0, 0, fd * pdz * 0.5)
			Geo.box(st, ctr + inward * po * fw + Vector3(0, 0, fd * pdz * 0.5 - fd * 0.5), half, c)
