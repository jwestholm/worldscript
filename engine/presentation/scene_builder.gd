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


## stream {focus: Vector2, radius: float}: nod-entiteter längre bort än radien byggs inte här utan lämnas i
## "deferred" (build_deferred bygger dem senare, i en annan tråd medan världen redan visas). Tomt = allt nu.
## reuse {style: signatur, keys: {nyckel: true}, terrain: [signatur, grid]} (den förra världen): en entitet vars
## nyckel (kind, data, läge, stil) finns där byggs inte om; den hamnar i "reused" och huvudtråden flyttar över den
## gamla noden. Terrängen likaså om dess signatur är oförändrad. Kinds med "reuse": false (de som skriver i
## världskontexten när de ritas) och aktörer byggs alltid.
static func build(ctx: Object, layout: Dictionary, style: Object, stream: Dictionary = {}, reuse: Dictionary = {}, edit_mode: bool = false) -> Dictionary:
	var cat: Object = Catalog.shared()
	var root := Node3D.new()
	root.name = "World"
	# tid per steg och per kind (ms), för --build-profile
	var ms := {}
	var t0 := Time.get_ticks_usec()
	# marken byggs i en egen tråd medan entiteterna byggs
	var terr: Array = [null, 0]
	var ssig := style_sig(style, ctx.doc)
	var can_reuse: bool = not reuse.is_empty() and String(reuse.get("style", "")) == ssig and stream.is_empty()
	var rkeys: Dictionary = (reuse.get("keys", {}) as Dictionary).duplicate() if can_reuse else {}
	var reused: Array = [] # [nyckel, "objects" | "actors" | "root"]
	var tsig := terrain_sig(ctx)
	var keep_terrain: bool = can_reuse and String((reuse.get("terrain", ["", null]) as Array)[0]) == tsig and (reuse["terrain"] as Array)[1] != null
	var terr_task := -1
	if not keep_terrain:
		terr_task = WorkerThreadPool.add_task(func() -> void:
			var tt := Time.get_ticks_usec()
			terr[0] = TerrainBuilder.build(ctx, style, float(ctx.doc.get("ground_step_m", 1.0)))
			terr[1] = (Time.get_ticks_usec() - tt) / 1000)
	var objects := Node3D.new()
	objects.name = "Objects"
	root.add_child(objects)
	var actors := Node3D.new()
	actors.name = "Actors"
	root.add_child(actors)
	var decor := run_decorators(ctx, style)
	if keep_terrain:
		# markrutnätet från förra bygget (bara läsning); först efter dekoratörerna, som annars ser ett färdigt
		# rutnät och sprider dekoren annorlunda än när terrängen byggs parallellt
		style.ground = (reuse["terrain"] as Array)[1]
	ms["decorators"] = (Time.get_ticks_usec() - t0) / 1000
	var kus := {}
	var cell: float = float(ctx.doc["cell_size_m"])
	var groups := {}
	var kinds := {}
	var stats := {"decor": decor.size(), "nodes": 0, "instances": 0}
	var deferred: Array = []
	var sfocus: Vector2 = stream.get("focus", Vector2.ZERO)
	var srad := float(stream.get("radius", 0.0))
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
					var ek := ""
					if m.get("reuse", true) != false and not m.get("actor", false):
						ek = "n%d" % hash([kid, e])
						if int(rkeys.get(ek, 0)) > 0:
							rkeys[ek] = int(rkeys[ek]) - 1
							reused.append([ek, "objects"])
							stats["reused"] = int(stats.get("reused", 0)) + 1
							continue
					if srad > 0.0 and not m.get("actor", false) and Vector2(float(e["x"]), float(e["z"])).distance_to(sfocus) > srad:
						deferred.append([e, kid, look])
						continue
					var tk := Time.get_ticks_usec()
					var nd := _make_node(ks, e, look, style, ctx)
					kus[kid] = int(kus.get(kid, 0)) + Time.get_ticks_usec() - tk
					if nd == null:
						continue
					if ek != "":
						nd.set_meta("ws_key", ek)
					if m.get("actor", false):
						actors.add_child(nd)
					else:
						objects.add_child(nd)
					stats["nodes"] += 1
	if terr_task >= 0:
		WorkerThreadPool.wait_for_task_completion(terr_task)
		root.add_child(terr[0])
		root.move_child(terr[0], 0)
		(terr[0] as Node).set_meta("ws_key", "terrain")
		(terr[0] as Node).set_meta("ws_terrain_sig", tsig)
		(terr[0] as Node).set_meta("ws_grid", style.ground)
	else:
		reused.append(["terrain", "root"])
	ms["terrain"] = int(terr[1])
	t0 = Time.get_ticks_usec()
	# inget genom väggar: föremål vars geometri går in i en vägg flyttas ut (kinds med "wall_fit": false hoppas över)
	var no_fit: Array = []
	for kid in kinds:
		if (kinds[kid][0] as Dictionary).get("wall_fit", true) == false:
			no_fit.append(kid)
	t0 = Time.get_ticks_usec()
	stats["wall_fit"] = WallCheck.fit(objects, ctx.structure, no_fit)
	ms["wall_fit"] = (Time.get_ticks_usec() - t0) / 1000
	t0 = Time.get_ticks_usec()
	var meshes := {}
	for key in groups:
		var list: Array = groups[key]
		var gk := "g%d" % hash([key, list])
		if int(rkeys.get(gk, 0)) > 0:
			# en grupp blir en multimesh per ruta, alla med gruppens nyckel: ta alla
			for _i in int(rkeys[gk]):
				reused.append([gk, "root"])
			rkeys[gk] = 0
			stats["instances"] += list.size()
			continue
		var parts: PackedStringArray = String(key).split(":")
		var kid := parts[0]
		var m: Dictionary = kinds[kid][0]
		var mk := kid + ":" + parts[1]
		if not meshes.has(mk):
			meshes[mk] = with_lods(kinds[kid][1].mesh(int(parts[1]), style), list.size())
		var place: Dictionary = m.get("placement", {})
		var sink: float = place.get("sink_m", 0.0)
		var squash: float = place.get("squash_y", 1.0)
		var vr: Dictionary = style.profile["vis_range_m"]
		var vis := float(vr.get(kid, vr["default"])) * float(ctx.doc.get("vis_scale", 1.0))
		# i rutor: en multimesh över hela världen har en jättelik AABB, så varken synfältet eller visibility_range
		# skär bort något. Rutans sida följer siktavståndet (gräs i små rutor, träd i stora); få exemplar: en ruta.
		var cell_m := clampf(vis * 0.4, 16.0, 64.0)
		var cells := {}
		if list.size() < 48:
			cells[Vector2i.ZERO] = list
		else:
			for e in list:
				var ck := Vector2i(floori(float(e["x"]) / cell_m), floori(float(e["z"]) / cell_m))
				if not cells.has(ck):
					cells[ck] = []
				(cells[ck] as Array).append(e)
		for ck in cells:
			var cl: Array = cells[ck]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = meshes[mk]
			mm.instance_count = cl.size()
			for i in cl.size():
				var e: Dictionary = cl[i]
				var sc: float = e["scale"]
				var rot: float = e["rot"]
				var b := Basis(Vector3.UP, rot).scaled(Vector3(sc, sc * squash, sc))
				mm.set_instance_transform(i, Transform3D(b, Vector3(e["x"], float(e["y"]) - sink, e["z"])))
				mm.set_instance_custom_data(i, Color(rot / TAU, 0, 0, 0))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = key.replace(":", "_") + ("" if cells.size() == 1 else "_%d_%d" % [ck.x, ck.y])
			mmi.multimesh = mm
			mmi.visibility_range_end = vis + (cell_m * 0.71 if cells.size() > 1 else 0.0) # mätt till rutans mitt
			mmi.visibility_range_end_margin = cell_m * 0.25
			if not m.get("shadows", true):
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.set_meta("ws_key", gk)
			if edit_mode:
				mmi.set_meta("ws_edit_entities", cl)
			root.add_child(mmi)
		stats["instances"] += list.size()
	ms["instanced"] = (Time.get_ticks_usec() - t0) / 1000
	for kid in kus:
		ms["kind " + String(kid)] = int(kus[kid]) / 1000
	stats["ms"] = ms
	stats["deferred"] = deferred.size()
	root.set_meta("stats", stats)
	root.set_meta("ws_style_sig", ssig)
	return {"root": root, "stats": stats, "deferred": deferred, "kinds": kinds, "reused": reused}


## Stilens signatur: samma signatur = samma material och färger (återanvändning mellan byggen).
## Allt i världsdokumentet utom lagren räknas in (miljö, stil, ljus), så bara en ändrad lagerparameter återanvänder.
static func style_sig(style: Object, doc: Dictionary) -> String:
	var d := doc.duplicate()
	d.erase("layers")
	return "%s|%s|%s|%s|%d|%d" % [style.quality, style.season_id, style.daytime_id, style.weather_id, int(style.seed), hash(d)]


## Terrängens signatur: allt som påverkar marken (storlek, höjd, ytor, hål, markfärger). Höjden provas i ett
## glest rutnät, så att en ändring i en terränggenerator eller en platt gårdsplan märks.
static func terrain_sig(ctx: Object) -> String:
	var parts: Array = [ctx.size, ctx.margin, ctx.doc.get("ground_step_m", 1.0), ctx.doc.get("environment", ""), ctx.doc.get("season", "")]
	var n := 24
	var hs := PackedFloat32Array()
	for i in n:
		for j in n:
			var x: float = -ctx.margin + (ctx.size + 2.0 * ctx.margin) * (float(i) + 0.37) / float(n)
			var z: float = -ctx.margin + (ctx.size + 2.0 * ctx.margin) * (float(j) + 0.61) / float(n)
			hs.append(snappedf(ctx.height(x, z), 0.01))
	parts.append(hs)
	parts.append(ctx.structure.holes.size())
	for gt: Object in ctx.ground_tints:
		parts.append(gt.call("sig") if gt.has_method("sig") else randi()) # okänd tint: bygg alltid om
	for sf: Dictionary in ctx.surfaces:
		parts.append([sf.get("type", ""), sf.get("owner", ""), sf.get("width_m", 0.0), (sf["line"].pts if sf.get("line") != null else null)])
	return str(hash(parts))


static func _make_node(ks: Object, e: Dictionary, look: Dictionary, style: Object, ctx: Object) -> Node3D:
	var nd: Node3D = ks.node(e, look, style, ctx)
	if nd == null:
		return null
	nd.name = String(e["id"]).replace("/", "_").replace(":", "_")
	nd.position = Vector3(e["x"], e["y"], e["z"])
	nd.rotation.y = float(e["rot"])
	nd.set_meta("entity", e)
	return nd


## De uppskjutna noderna (build med stream), närmast fokus först. Körs i en bakgrundstråd: rör inte scenträdet.
static func build_deferred(jobs: Array, kinds: Dictionary, style: Object, ctx: Object, focus: Vector2) -> Array:
	var order: Array = jobs.duplicate()
	order.sort_custom(func(a: Array, b: Array) -> bool:
		return Vector2(float(a[0]["x"]), float(a[0]["z"])).distance_squared_to(focus) < Vector2(float(b[0]["x"]), float(b[0]["z"])).distance_squared_to(focus))
	var out: Array = []
	for jb: Array in order:
		var nd := _make_node(kinds[jb[1]][1], jb[0], jb[2], style, ctx)
		if nd != null:
			out.append(nd)
	return out


## Detaljnivåer (LOD) för meshar som finns i många exemplar: Godot väljer en förenklad nivå efter hur stor
## meshen blir på skärmen (mesh_lod_threshold). Bara för tunga meshar (träd), med samma ytor och material.
static func with_lods(mesh: Mesh, count: int) -> Mesh:
	if mesh == null or not (mesh is ArrayMesh) or count < 8:
		return mesh
	var tris := 0
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		tris += ((idx as PackedInt32Array).size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	if tris < 1000:
		return mesh
	var im := ImporterMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		if arr[Mesh.ARRAY_INDEX] == null:
			# LOD kräver index: bygg ett rakt index
			var nv := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var ix := PackedInt32Array()
			ix.resize(nv)
			for i in nv:
				ix[i] = i
			arr[Mesh.ARRAY_INDEX] = ix
		# behåll egna kanalers format (CUSTOM0-3) och flaggorna, inte vilka fält som finns (det ger arr)
		var keep := 0xFFFF0000
		for ci in 4:
			keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM_BASE + ci * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
		im.add_surface(mesh.surface_get_primitive_type(si), arr, [], {}, mesh.surface_get_material(si), "", mesh.surface_get_format(si) & keep)
	im.generate_lods(25.0, 60.0, [])
	var out: ArrayMesh = im.get_mesh()
	return out


static func run_decorators(ctx: Object, style: Object) -> Array:
	var cat: Object = Catalog.shared()
	var out: Array = []
	# en värld kan stänga av miljöns dekor (en stad på flera km: grästuvor överallt blir miljontals)
	if not bool(ctx.doc.get("decor", true)):
		return out
	for d in style.env.get("decorators", []):
		var id: String = cat.resolve(d["use"], "decorator")
		if id == "":
			continue
		var params := Schema.with_defaults(d.get("params", {}), cat.get_entry(id).get("params", {}))
		out.append_array(cat.instance(id).decorate(ctx, style, params))
	return out
