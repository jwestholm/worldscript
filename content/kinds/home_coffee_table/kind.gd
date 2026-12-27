extends RefCounted
## Soffbord (lokalt: origo på golvet i mitten, långsidan längs x).
##   0: runt ekbord Ø 80 cm med ett nedre hyllplan (två våningar), fyra raka ben
##   1: rektangulär glasskiva 110 x 60 cm (egen tunn låda i ytan "glass") på en ram av svart stål
##   2: lågt vitt lackat bord 120 x 60 cm på fyra avsmalnande ekben
## Skivor, hyllplan, ben och ramens delar är egna slutna kroppar.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var mesh: ArrayMesh = style.cached("home_coffee_table:%d" % v, func() -> ArrayMesh: return _build(v, style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _build(v: int, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var oak := Color(0.75, 0.6, 0.4)
	match v:
		0:
			var wood: SurfaceTool = H.st(S, "wood", "oak")
			var top_y: float = 0.45
			var t: float = 0.026
			H.disc(wood, Vector3(0, top_y - t, 0), 0.4, t, 0.008, oak, 56)
			H.disc(wood, Vector3(0, 0.12, 0), 0.33, 0.018, 0.005, oak.darkened(0.03), 48)
			for k: int in 4:
				var a: float = TAU * (float(k) + 0.5) / 4.0
				var p := Vector3(cos(a), 0, sin(a)) * 0.27
				H.lathe_y(wood, p, [Vector2(0, 0), Vector2(0.017, 0), Vector2(0.019, 0.003), Vector2(0.021, top_y - t - 0.001), Vector2(0, top_y - t - 0.001)], oak.darkened(0.06), 16)
		1:
			var glass: SurfaceTool = H.st(S, "glass", "glass")
			var metal: SurfaceTool = H.st(S, "metal", "metal_black")
			var hw: float = 0.55
			var hd: float = 0.3
			var fy: float = 0.42
			var black := Color(0.08, 0.08, 0.085)
			var tube: float = 0.0125
			# ramen: fyra ben och fyra överliggare innanför skivans kant, ett nedre kryss av reglar
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					H.rbox(metal, Vector3(sx * (hw - 0.04), fy * 0.5, sz * (hd - 0.04)), Vector3(tube, fy * 0.5 - 0.0005, tube), 0.003, black, Basis(), 1)
			for sz: float in [-1.0, 1.0]:
				H.rbox(metal, Vector3(0, fy - tube, sz * (hd - 0.04)), Vector3(hw - 0.04 - tube - 0.001, tube - 0.0005, tube * 0.8), 0.003, black, Basis(), 1)
				H.rbox(metal, Vector3(0, 0.1, sz * (hd - 0.04)), Vector3(hw - 0.04 - tube - 0.001, tube * 0.6, tube * 0.6), 0.002, black, Basis(), 1)
			for sx: float in [-1.0, 1.0]:
				H.rbox(metal, Vector3(sx * (hw - 0.04), fy - tube, 0), Vector3(tube * 0.8, tube - 0.0005, hd - 0.04 - tube - 0.001), 0.003, black, Basis(), 1)
			# glasskivan: 8 mm härdat glas, tätare och grönare i kanten
			var edge_fn := func(_q: Vector3, n: Vector3) -> Color:
				return Color(0.55, 0.75, 0.68, 0.9) if absf(n.y) < 0.6 else Color(1, 1, 1, 0.25)
			H.rbox(glass, Vector3(0, fy + 0.0045, 0), Vector3(hw, 0.004, hd), 0.003, Color.WHITE, Basis(), 1, [], edge_fn)
			# ett nedre hyllplan av ek mellan reglarna
			var shelf: SurfaceTool = H.st(S, "wood", "oak")
			H.rbox(shelf, Vector3(0, 0.1 + tube * 0.6 + 0.009, 0), Vector3(hw - 0.07, 0.008, hd - 0.035), 0.003, oak, Basis(), 1)
		_:
			var board: SurfaceTool = H.st(S, "board", "lacquer")
			var legs: SurfaceTool = H.st(S, "wood", "oak")
			var hw: float = 0.6
			var hd: float = 0.3
			var top_y: float = 0.35
			var t: float = 0.04
			H.rbox(board, Vector3(0, top_y - t * 0.5, 0), Vector3(hw, t * 0.5, hd), 0.012, Color(0.93, 0.93, 0.91), Basis(), 3)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var foot := Vector3(sx * (hw - 0.06), 0, sz * (hd - 0.06))
					var lean := Basis(Vector3.FORWARD, sx * 0.08) * Basis(Vector3.RIGHT, -sz * 0.08)
					var tmp := H.Geo.begin()
					H.lathe_y(tmp, Vector3.ZERO, [Vector2(0, 0), Vector2(0.013, 0), Vector2(0.015, 0.004), Vector2(0.02, top_y - t - 0.002), Vector2(0, top_y - t - 0.002)], oak.darkened(0.04), 16)
					_append(legs, tmp, Transform3D(lean, foot + Vector3(0, 0.0, 0)))
	return H.commit(S, style)


## Lägger över ett verktygs trianglar till ett annat med en transform.
static func _append(dst: SurfaceTool, src: SurfaceTool, xf: Transform3D) -> void:
	var arr: Array = src.commit_to_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var us: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for k: int in vs.size():
		dst.set_normal(xf.basis * ns[k])
		dst.set_color(cs[k])
		dst.set_uv(us[k])
		dst.add_vertex(xf * vs[k])
