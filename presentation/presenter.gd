extends RefCounted
## Presentation: logisk layout -> Godot-noder (terräng, MultiMesh per cell/art/variant).
## Kvalitetsprofil påverkar bara hur det ritas, aldrig layouten.

const ForestGen = preload("res://generators/forest/forest_gen.gd")
const ForestMeshes = preload("res://presentation/meshes.gd")
const TREE_SHADER = preload("res://presentation/shaders/trees.gdshader")
const CARD_SHADER = preload("res://presentation/shaders/cards.gdshader")
const GROUND_SHADER = preload("res://presentation/shaders/ground.gdshader")




## profile = en post ur presentation/profiles.json (PresentationProfile).
static func build(g: ForestGen, layout: Dictionary, profile: Dictionary) -> Node3D:
	var season: String = g.recipe["style"]["season"]
	var pal := ForestMeshes.palette(season)
	var root := Node3D.new()
	root.name = "World"

	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = _terrain_mesh(g, pal)
	var gmat := ShaderMaterial.new()
	gmat.shader = GROUND_SHADER
	gmat.set_shader_parameter("moss_color", pal["moss_ground"])
	gmat.set_shader_parameter("litter_color", pal["needle_litter"])
	gmat.set_shader_parameter("moss_amount", pal["moss_amount"])
	terrain.material_override = gmat
	root.add_child(terrain)

	var tree_mat := ShaderMaterial.new()
	tree_mat.shader = TREE_SHADER
	tree_mat.set_shader_parameter("wind_strength", float(g.recipe["wind"]["strength"]))
	var card_mats := {}
	for sp in ["spruce", "birch"]:
		var cm := ShaderMaterial.new()
		cm.shader = CARD_SHADER
		cm.set_shader_parameter("card_tex", ForestMeshes.card_texture(sp))
		cm.set_shader_parameter("wind_strength", float(g.recipe["wind"]["strength"]))
		card_mats[sp] = cm
	for sp in ["grass", "fern"]:
		var cm := ShaderMaterial.new()
		cm.shader = CARD_SHADER
		cm.set_shader_parameter("card_tex", ForestMeshes.card_texture(sp))
		cm.set_shader_parameter("wind_strength", float(g.recipe["wind"]["strength"]) * (0.25 if sp == "grass" else 0.12))
		cm.set_shader_parameter("sway_height", 0.6 if sp == "grass" else 1.0)
		cm.set_shader_parameter("alpha_cut", 0.45)
		card_mats[sp] = cm
	var rock_mat := StandardMaterial3D.new()
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.roughness = 0.95

	var variants: int = int(g.recipe["vegetation"]["variants_per_species"])
	var meshes := {}
	for v in variants:
		meshes["spruce:%d" % v] = _with_mat(ForestMeshes.spruce(ForestGen.hash32(g.seed ^ (1000 + v)), pal, season), tree_mat, card_mats["spruce"])
		meshes["birch:%d" % v] = _with_mat(ForestMeshes.birch(ForestGen.hash32(g.seed ^ (2000 + v)), pal, season), tree_mat, card_mats["birch"])
	for v in 4:
		meshes["rock:%d" % v] = _with_mat(ForestMeshes.rock(ForestGen.hash32(g.seed ^ (3000 + v)), pal), rock_mat)
		meshes["bush:%d" % v] = _with_mat(ForestMeshes.bush(ForestGen.hash32(g.seed ^ (4000 + v)), pal, season), tree_mat)
		meshes["grass:%d" % v] = _with_mat(ForestMeshes.grass(ForestGen.hash32(g.seed ^ (5000 + v)), pal), card_mats["grass"])
		meshes["fern:%d" % v] = _with_mat(ForestMeshes.fern(ForestGen.hash32(g.seed ^ (6000 + v)), pal), card_mats["fern"])
		meshes["twig:%d" % v] = _with_mat(ForestMeshes.twig(ForestGen.hash32(g.seed ^ (7000 + v)), pal), rock_mat)

	var cell: float = float(g.recipe["cell_size_m"])
	var groups := {}
	var cover := _ground_cover(g, season, profile)
	var cc := {"grass": 0, "fern": 0, "twig": 0}
	for e in cover:
		cc[e["kind"]] += 1
	print("COVER grass=%d fern=%d twig=%d" % [cc["grass"], cc["fern"], cc["twig"]])
	for kind in ["trees", "rocks", "bushes", "cover"]:
		var list: Array = cover if kind == "cover" else layout[kind]
		for e in list:
			var key := "%s:%d:%d:%d" % [e["kind"], e["variant"], int(floor(float(e["x"]) / cell)), int(floor(float(e["z"]) / cell))]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(e)

	for key in groups:
		var list: Array = groups[key]
		var parts: PackedStringArray = String(key).split(":")
		var mesh: Mesh = meshes[parts[0] + ":" + parts[1]]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var e: Dictionary = list[i]
			var sc: float = e["scale"]
			var rot: float = e["rot"]
			var b := Basis(Vector3.UP, rot)
			if e["kind"] == "rock":
				b = b.scaled(Vector3(sc, sc * 0.7, sc))
			else:
				b = b.scaled(Vector3.ONE * sc)
			var sink := 0.15 if e["kind"] in ["spruce", "birch", "rock", "bush"] else 0.03
			mm.set_instance_transform(i, Transform3D(b, Vector3(e["x"], float(e["y"]) - sink, e["z"])))
			mm.set_instance_custom_data(i, Color(rot / TAU, 0, 0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key.replace(":", "_")
		mmi.multimesh = mm
		var vr: Dictionary = profile["vis_range_m"]
		mmi.visibility_range_end = float(vr.get(parts[0], vr["default"]))
		if parts[0] == "grass" or parts[0] == "twig":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root


static func _with_mat(mesh: ArrayMesh, mat: Material, card_mat: Material = null) -> ArrayMesh:
	for i in mesh.get_surface_count():
		var is_card := card_mat != null and mesh.surface_get_name(i) == "cards"
		mesh.surface_set_material(i, card_mat if is_card else mat)
	return mesh


static func _terrain_mesh(g: ForestGen, pal: Dictionary) -> ArrayMesh:
	var step := 1.0
	var x0 := -ForestGen.MARGIN
	var n := int((g.size + 2.0 * ForestGen.MARGIN) / step) + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz in n:
		for ix in n:
			hs[iz * n + ix] = g.height(x0 + ix * step, x0 + iz * step)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	var ga: Color = pal["ground_a"]
	var gb: Color = pal["ground_b"]
	var pc: Color = pal["path"]
	var lc: Color = pal["litter"]
	var rc: Color = pal["rock"]
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var x := x0 + ix * step
			var z := x0 + iz * step
			var hl := hs[iz * n + maxi(ix - 1, 0)]
			var hr := hs[iz * n + mini(ix + 1, n - 1)]
			var hd := hs[maxi(iz - 1, 0) * n + ix]
			var hu := hs[mini(iz + 1, n - 1) * n + ix]
			var nrm := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			verts[i] = Vector3(x, hs[i], z)
			norms[i] = nrm
			var d := g.density(x, z)
			var c := ga.lerp(gb, g.ground_variation(x, z))
			c = c.lerp(lc, smoothstep(0.15, 0.7, d) * 0.75)
			if g.path_w > 0.0:
				c = c.lerp(pc, 1.0 - smoothstep(g.path_w * 0.25, g.path_w * 0.8, g.path_distance(x, z)))
			c = c.lerp(rc, smoothstep(0.82, 0.7, nrm.y))
			c = c.darkened(0.18 * d)
			var wild := 1.0
			if g.path_w > 0.0:
				wild = smoothstep(g.path_w * 0.3, g.path_w * 1.0, g.path_distance(x, z))
			var lc2 := c.srgb_to_linear()
			lc2.a = wild
			cols[i] = lc2

	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6)
	var k := 0
	for iz in n - 1:
		for ix in n - 1:
			var a := iz * n + ix
			var b := a + 1
			var c2 := a + n
			var d2 := a + n + 1
			idx[k] = a; idx[k + 1] = b; idx[k + 2] = c2
			idx[k + 3] = b; idx[k + 4] = d2; idx[k + 5] = c2
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Markvegetation: gräs, ormbunkar, kvistar. Seedad men inte del av layouten
## (ren presentationsdetalj), så tätheten får följa kvalitetsprofilen.
static func _ground_cover(g: ForestGen, season: String, profile: Dictionary) -> Array:
	var out: Array = []
	var s := 0.75
	var n := int(ceil(g.size / s))
	var qmul: float = float(profile["cover_density"])
	var winter := season == "winter"
	for gx in n:
		for gz in n:
			var x := (gx + 0.5) * s + (g.rand01(61, gx, gz) - 0.5) * 0.9 * s
			var z := (gz + 0.5) * s + (g.rand01(62, gx, gz) - 0.5) * 0.9 * s
			if not g.inside(x, z):
				continue
			var pd := 999.0
			var edge := 0.0
			if g.path_w > 0.0:
				pd = g.path_distance(x, z)
				if pd < g.path_w * 0.45:
					continue
				edge = 1.0 - smoothstep(g.path_w * 0.6, g.path_w * 2.2, pd)
			var w := g.density(x, z)
			var open := (1.0 - w) * (1.0 - w)
			var pg := (0.06 + 0.55 * open + 0.45 * edge) * qmul
			var patch := smoothstep(0.38, 0.6, g.ground_variation(x * 1.9 + 31.0, z * 1.9 - 17.0))
			var pf := 0.5 * smoothstep(0.15, 0.45, w) * patch * qmul
			var pt := 0.06 * w * qmul
			if winter:
				pg *= 0.2
				pf = 0.0
				pt = 0.0
			var r := g.rand01(63, gx, gz)
			var kind := ""
			if r < pg:
				kind = "grass"
			elif r < pg + pf:
				kind = "fern"
			elif r < pg + pf + pt:
				kind = "twig"
			else:
				continue
			out.append({"kind": kind, "variant": int(g.rand01(64, gx, gz) * 4.0) % 4,
				"x": x, "y": g.height(x, z), "z": z,
				"scale": 0.75 + 0.5 * g.rand01(65, gx, gz), "rot": g.rand01(66, gx, gz) * TAU})
	return out
