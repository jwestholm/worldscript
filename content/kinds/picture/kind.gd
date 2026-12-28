extends RefCounted
## Tavla på väggen (lokalt -z = väggen, origo på golvet vid väggen). Ramen är geometri med slitagematerial,
## bilden en quad med picture.gdshader (motiv, ålder, damm per instans). Hänger i en tråd från en spik:
## noden "Hang" sitter vid spiken så att den kan luta, svänga och falla (picture_node.gd).
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Furn = preload("res://content/kinds/_shared/furn.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const PictureNode = preload("res://content/kinds/picture/picture_node.gd")
const SHADER = preload("res://content/kinds/picture/picture.gdshader")

## variant: [bredd, höjd, ramens bredd, ramens djup, material, färg, motiv, glas, (slitage, standard 0,85)]
const VARIANTS := [
	[0.74, 0.54, 0.075, 0.05, "brass", [0.52, 0.42, 0.22], 0, 0.0],
	[0.44, 0.58, 0.085, 0.055, "wood", [0.22, 0.14, 0.09], 1, 0.0],
	[0.40, 0.30, 0.028, 0.025, "paint", [0.05, 0.05, 0.05], 2, 1.0],
	[0.82, 0.52, 0.07, 0.05, "brass", [0.5, 0.4, 0.2], 3, 0.0],
	[0.42, 0.56, 0.07, 0.05, "brass", [0.55, 0.44, 0.22], 5, 0.0],  # förgylld porträttram (pojken)
	[0.86, 0.41, 0.065, 0.05, "wood", [0.17, 0.105, 0.065], 6, 0.0], # mörk bred oljeram
	[0.70, 0.75, 0.083, 0.06, "brass", [0.66, 0.49, 0.22], 7, 0.0], # förgylld samlarram
	[0.24, 0.31, 0.025, 0.027, "wood", [0.15, 0.095, 0.061], 4, 1.0], # litet porträttfoto
	[0.50, 0.70, 0.022, 0.025, "paint", [0.93, 0.93, 0.91], 10, 1.0, 0.05], # smal vit ram, ny (affisch)
	[0.50, 0.70, 0.024, 0.028, "wood", [0.78, 0.64, 0.46], 11, 1.0, 0.05], # smal ljus ekram, ny (affisch)
]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, VARIANTS.size() - 1)
	var spec: Array = VARIANTS[v]
	var width := float(p.get("width_m", 0.0))
	var height := float(p.get("height_m", 0.0))
	var w: float = width if width > 0.0 else spec[0]
	var h: float = height if height > 0.0 else spec[1]
	var fw: float = spec[2]
	var fd: float = spec[3]
	var sid := absi(hash(String(e.get("id", ""))))
	var rs := Geo.stream(sid)
	var root: Node3D = PictureNode.new()
	var standing: bool = bool(p.get("standing", false))
	root.set_meta("standing", standing)
	var hang_y: float = h * 0.5 + fw if standing else float(p.get("hang_y", 1.55))
	var top := hang_y + h * 0.5 + fw
	var nail: Vector3 = Vector3.ZERO if standing else Vector3(0, top + 0.07, -0.015)
	var hang := Node3D.new()
	hang.name = "Hang"
	hang.position = nail
	root.add_child(hang)
	# ramen (cachad per variant), förskjuten så att spiken är origo
	var fm: ArrayMesh = style.cached("picture_frame:%s" % str([v, w, h]), func() -> ArrayMesh:
		var st := Geo.begin()
		_frame(st, w, h, fw, fd)
		if v == 6:
			_frame_beads(st, w, h, fw, fd)
		var m := ArrayMesh.new()
		# ytnamnet är brottmaterialet (docs/breakable-kinds.md)
		Geo.commit(st, m, Wear.material(style, spec[4], spec[5], float(spec[8]) if spec.size() > 8 else 0.85), "gilt" if spec[4] == "brass" else "wood")
		return m)
	var fmi := MeshInstance3D.new()
	fmi.mesh = fm
	fmi.position = Vector3(0, hang_y, fd * 0.5 + 0.005) - nail
	hang.add_child(fmi)
	if standing:
		# Stödet står på underlaget och möter ramens baksida under mitten.
		var stand: SurfaceTool = Geo.begin()
		Furn.rod(stand, [Vector3(0, 0.002, -0.065), Vector3(0, hang_y * 0.72, -0.009)], 0.008, Color(0.16, 0.098, 0.057))
		var support: MeshInstance3D = MeshInstance3D.new()
		var stand_mesh: ArrayMesh = ArrayMesh.new()
		Geo.commit(stand, stand_mesh, style.aged_mat("picture_support", 0.6))
		support.mesh = stand_mesh
		root.add_child(support)
	else:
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
	if not standing and p.has("backboard_color"):
		var board_color: Color = Furn.color_param(p["backboard_color"], Color(0.17, 0.23, 0.18))
		var backing: MeshInstance3D = MeshInstance3D.new()
		backing.mesh = style.cached("picture_backboard:%s" % str([w, h, fw, board_color]), func() -> ArrayMesh:
			var st: SurfaceTool = Geo.begin()
			Geo.box(st, Vector3.ZERO, Vector3(w * 0.5 + fw + 0.11, h * 0.5 + fw + 0.11, 0.038), board_color)
			var panel: ArrayMesh = ArrayMesh.new()
			Geo.commit(st, panel, style.aged_mat("picture_backboard", 0.85))
			return panel)
		backing.position = Vector3(0, hang_y, -0.045)
		root.add_child(backing)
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
	# med en riktig glasruta (pane) är bilden matt papper bakom: annars speglar den dubbelt och blir vit i flack vinkel
	cmi.set_instance_shader_parameter("glass", 0.0 if bool(p.get("pane", false)) else float(spec[7]))
	cmi.set_instance_shader_parameter("aged", 0.0 if spec.size() > 8 else 1.0) # de nya ramarna har nya tryck
	hang.add_child(cmi)
	# pane: en riktig glasruta framför bilden (kan krossas); bara när världen ber om den
	if bool(p.get("pane", false)):
		var pane := MeshInstance3D.new()
		pane.name = "Pane"
		pane.mesh = style.cached("picture_pane:%s" % str([w, h]), func() -> ArrayMesh:
			var gs := Geo.begin()
			Geo.box(gs, Vector3.ZERO, Vector3(w * 0.5 + fw * 0.3, h * 0.5 + fw * 0.3, 0.0012), Color(0.9, 0.95, 0.94, 0.05))
			var pm := ArrayMesh.new()
			var gm := StandardMaterial3D.new()
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.vertex_color_use_as_albedo = true
			gm.roughness = 0.04
			gm.metallic_specular = 0.5 # vanligt glas (F0 ~4 %): speglar i flack vinkel, inte rakt framifrån
			Geo.commit(gs, pm, gm, "glass")
			return pm)
		pane.position = Vector3(0, hang_y, fd * 0.7 + 0.005) - nail
		hang.add_child(pane)
	# hänger lite snett; ibland mycket
	var tilt := float(p.get("tilt_deg", 0.0))
	if tilt == 0.0 and not standing:
		tilt = rs.rng(-3.0, 3.0) if rs.rng(0.0, 1.0) > 0.18 else rs.rng(9.0, 24.0) * (1.0 if rs.rng(0.0, 1.0) < 0.5 else -1.0)
	hang.rotation.x = deg_to_rad(-9.0) if standing else 0.0
	hang.rotation.z = 0.0 if standing else deg_to_rad(tilt)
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


## Liten pärlstav i fördjupningen mellan ramens två upphöjda lister.
static func _frame_beads(st: SurfaceTool, w: float, h: float, fw: float, fd: float) -> void:
	var r := fw * 0.10
	var col := Color(0.94, 0.82, 0.59)
	for side: int in 4:
		var horizontal := side < 2
		var length := w if horizontal else h
		var count := maxi(2, roundi(length / (r * 2.8)))
		var sign_side := -1.0 if side % 2 == 0 else 1.0
		var fixed := ((h if horizontal else w) * 0.5 + fw * 0.24) * sign_side
		for i: int in count:
			var a := length * ((float(i) + 0.5) / float(count) - 0.5)
			var pt := Vector3(a, fixed, fd * 0.24) if horizontal else Vector3(fixed, a, fd * 0.24)
			Geo.cylinder(st, pt, pt + Vector3.BACK * (r * 0.65), r, 7, col)
