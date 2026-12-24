extends RefCounted
## Gemensamt för små föremål: en mesh per kind och variant byggs en gång per stil och delas.
## Lokalt: +z = ut i rummet (bort från väggen), y = upp, origo på golvet.

const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const Reflections = preload("res://engine/presentation/reflections.gd")
const Catalog = preload("res://engine/core/catalog.gd")


static func instance(kind: String, e: Dictionary, style: Object, build: Callable, extra: Callable = Callable()) -> Node3D:
	var v := int(e.get("variant", 0))
	var mesh: ArrayMesh = style.cached("propmesh:%s:%d" % [kind, v], func() -> ArrayMesh:
		var st := Geo.begin()
		build.call(st, v, Geo.stream(hash(kind) + v * 7919))
		var m := ArrayMesh.new()
		Geo.commit(st, m, style.aged_mat("prop", 0.75))
		return m)
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	# speglar och glas ur manifestet ("reflect": [{at, size, kind, normal, up, strength, wear}])
	var cat: Object = Catalog.shared()
	var man: Dictionary = cat.get_entry(cat.resolve(kind, "kind"))
	for rf in man.get("reflect", []):
		add_reflect(root, rf, style)
	if extra.is_valid():
		extra.call(root, e, style)
	return root


## En spegel eller ett glas på föremålet: rf = {at, size, kind, normal, up, strength, wear}.
static func add_reflect(root: Node3D, rf: Dictionary, style: Object) -> void:
	var at: Array = rf["at"]
	var nv: Array = rf.get("normal", [0, 0, 1])
	var uv: Array = rf.get("up", [0, 1, 0])
	var sz: Array = rf["size"]
	var opts: Dictionary = rf.duplicate()
	opts["wear"] = float(rf.get("wear", 0.0)) * float(style.get("wear") if style != null and "wear" in style else 1.0)
	root.add_child(Reflections.surface(Vector3(at[0], at[1], at[2]), Vector3(nv[0], nv[1], nv[2]), Vector3(uv[0], uv[1], uv[2]),
		Vector2(sz[0], sz[1]), String(rf.get("kind", "mirror")), opts))


## Föremål byggt av delar med egna, åldrade material (wear.gd). make() -> ArrayMesh, cachat under key.
## Varje föremål får eget slitagemönster (seed ur id).
static func instance_aged(e: Dictionary, style: Object, key: String, make: Callable) -> Node3D:
	var mesh: ArrayMesh = style.cached(key, make)
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	mi.set_instance_shader_parameter("seed", float(absi(hash(String(e.get("id", "")))) % 1000) * 0.37)
	return root


static func tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	Geo.cylinder(st, a, b, r, 6, col, false)
