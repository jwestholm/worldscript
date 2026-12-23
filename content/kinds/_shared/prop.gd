extends RefCounted
## Gemensamt för små föremål: en mesh per kind och variant byggs en gång per stil och delas.
## Lokalt: +z = ut i rummet (bort från väggen), y = upp, origo på golvet.

const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")


static func instance(kind: String, e: Dictionary, style: Object, build: Callable, extra: Callable = Callable()) -> Node3D:
	var v := int(e.get("variant", 0))
	var mesh: ArrayMesh = style.cached("propmesh:%s:%d" % [kind, v], func() -> ArrayMesh:
		var st := Geo.begin()
		build.call(st, v, Geo.stream(hash(kind) + v * 7919))
		var m := ArrayMesh.new()
		Geo.commit(st, m, style.vc_mat("prop", 0.75))
		return m)
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	if extra.is_valid():
		extra.call(root, e, style)
	return root


static func tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	Geo.cylinder(st, a, b, r, 6, col, false)
