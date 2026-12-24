extends RefCounted
## Layout -> Godot-noder. Varje kind bestämmer själv hur den ritas:
##   render "instanced": kind.mesh(variant, style) -> Mesh, ritas med MultiMesh per cell
##   render "node":      kind.node(entity, style, ctx) -> Node3D (byggnader, fordon, aktörer)
##   render "surface":   målas i marken (terrain_builder)
## Dekoratörer (miljöns lista) lägger till dekor-entiteter som aldrig ingår i layouten.
## Körs i en bakgrundstråd: rör inte scenträdet.

const Catalog = preload("res://engine/core/catalog.gd")
const Schema = preload("res://engine/core/schema.gd")
const TerrainBuilder = preload("res://engine/presentation/terrain_builder.gd")
const WallCheck = preload("res://engine/presentation/wall_check.gd")


static func build(ctx: Object, layout: Dictionary, style: Object) -> Dictionary:
	var cat: Object = Catalog.shared()
	var root := Node3D.new()
	root.name = "World"
	root.add_child(TerrainBuilder.build(ctx, style))
	var objects := Node3D.new()
	objects.name = "Objects"
	root.add_child(objects)
	var actors := Node3D.new()
	actors.name = "Actors"
	root.add_child(actors)
	var decor := run_decorators(ctx, style)
	var cell: float = float(ctx.doc["cell_size_m"])
	var groups := {}
	var kinds := {}
	var stats := {"decor": decor.size(), "nodes": 0, "instances": 0}
	for list in [layout["entities"], decor]:
		for e in list:
			var kid: String = e["kind"]
			if not kinds.has(kid):
				var id: String = cat.resolve(kid, "kind")
				kinds[kid] = [cat.get_entry(id), cat.instance(id) if id != "" else null]
			var m: Dictionary = kinds[kid][0]
			var ks: Object = kinds[kid][1]
			match m.get("render", ""):
				"instanced":
					var key := "%s:%d:%d:%d" % [kid, e["variant"], int(floor(float(e["x"]) / cell)), int(floor(float(e["z"]) / cell))]
					if not groups.has(key):
						groups[key] = []
					groups[key].append(e)
				"node":
					if ks == null:
						continue
					var look := Schema.with_defaults(e.get("data", {}), m.get("params", {}))
					var nd: Node3D = ks.node(e, look, style, ctx)
					if nd == null:
						continue
					nd.name = String(e["id"]).replace("/", "_").replace(":", "_")
					nd.position = Vector3(e["x"], e["y"], e["z"])
					nd.rotation.y = float(e["rot"])
					nd.set_meta("entity", e)
					if m.get("actor", false):
						actors.add_child(nd)
					else:
						objects.add_child(nd)
					stats["nodes"] += 1
	# inget genom väggar: föremål vars geometri går in i en vägg flyttas ut (kinds med "wall_fit": false hoppas över)
	var no_fit: Array = []
	for kid in kinds:
		if (kinds[kid][0] as Dictionary).get("wall_fit", true) == false:
			no_fit.append(kid)
	stats["wall_fit"] = WallCheck.fit(objects, ctx.structure, no_fit)
	var meshes := {}
	for key in groups:
		var list: Array = groups[key]
		var parts: PackedStringArray = String(key).split(":")
		var kid := parts[0]
		var m: Dictionary = kinds[kid][0]
		var mk := kid + ":" + parts[1]
		if not meshes.has(mk):
			meshes[mk] = kinds[kid][1].mesh(int(parts[1]), style)
		var place: Dictionary = m.get("placement", {})
		var sink: float = place.get("sink_m", 0.0)
		var squash: float = place.get("squash_y", 1.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[mk]
		mm.instance_count = list.size()
		for i in list.size():
			var e: Dictionary = list[i]
			var sc: float = e["scale"]
			var rot: float = e["rot"]
			var b := Basis(Vector3.UP, rot).scaled(Vector3(sc, sc * squash, sc))
			mm.set_instance_transform(i, Transform3D(b, Vector3(e["x"], float(e["y"]) - sink, e["z"])))
			mm.set_instance_custom_data(i, Color(rot / TAU, 0, 0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key.replace(":", "_")
		mmi.multimesh = mm
		var vr: Dictionary = style.profile["vis_range_m"]
		mmi.visibility_range_end = float(vr.get(kid, vr["default"]))
		if not m.get("shadows", true):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		stats["instances"] += list.size()
	root.set_meta("stats", stats)
	return {"root": root, "stats": stats}


static func run_decorators(ctx: Object, style: Object) -> Array:
	var cat: Object = Catalog.shared()
	var out: Array = []
	for d in style.env.get("decorators", []):
		var id: String = cat.resolve(d["use"], "decorator")
		if id == "":
			continue
		var params := Schema.with_defaults(d.get("params", {}), cat.get_entry(id).get("params", {}))
		out.append_array(cat.instance(id).decorate(ctx, style, params))
	return out
