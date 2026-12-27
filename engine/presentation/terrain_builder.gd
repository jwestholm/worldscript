extends RefCounted
## Marken: höjd från världskontexten, färg från stilen, ytor (stig, väg ...) målas av
## sina kinds (metoden ground()). Snö och väta från årstiden. Endast presentation.
## Vertexdata: COLOR.rgb = färg, COLOR.a = "vild mark", UV.x = snö, UV.y = väg/stig.

const GROUND_SHADER = preload("res://engine/presentation/shaders/ground.gdshader")
const Catalog = preload("res://engine/core/catalog.gd")
const GroundGrid = preload("res://engine/presentation/ground_grid.gd")


## Ett hål (källare) tar bort en markruta om någon av dess hörn ligger i hålet.
static func _quad_in_hole(holes: Array, x: float, z: float, step: float) -> bool:
	for h in holes:
		var r: Rect2 = h
		if x + step >= r.position.x and x <= r.end.x and z + step >= r.position.y and z <= r.end.y:
			return true
	return false


static func _row(ctx: Object, style: Object, painters: Dictionary, n_snow: FastNoiseLite, x0: float, step: float, n: int, iz: int) -> Array:
	var hs := PackedFloat32Array()
	var snow := PackedFloat32Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var can := PackedFloat32Array()
	var st: Array = []
	var sd := PackedFloat32Array()
	var sw := PackedFloat32Array()
	var sa := PackedByteArray()
	var ga: Color = style.c("ground_a")
	var gb: Color = style.c("ground_b")
	var lc: Color = style.c("litter")
	var sg: float = style.snow_ground
	var z := x0 + iz * step
	for ix in n:
		var x := x0 + ix * step
		var h: float = ctx.height(x, z)
		var d: float = ctx.field("canopy", x, z, 0.3)
		var c := ga.lerp(gb, ctx.field("ground_variation", x, z, 0.5))
		c = c.lerp(lc, smoothstep(0.15, 0.7, d) * 0.75)
		c = c.darkened(0.18 * d)
		for gt in ctx.ground_tints:
			c = gt.tint(x, z, c)
		var on_way := 0.0
		var snow_mul := 1.0
		var s: Array = ctx.nearest_surface(x, z)
		if s[0] != "" and painters.has(s[0]):
			var r: Dictionary = painters[s[0]].ground(style, float(s[1]), float(s[2]), x, z, c)
			c = r.get("color", c)
			on_way = r.get("way", 0.0)
			snow_mul = r.get("snow", 1.0)
			h += float(r.get("dh", 0.0))
		# snö: hel täckning eller fläckar (i tö ligger snön kvar längst i skuggan under träden)
		var sn := 0.0
		if sg >= 0.999:
			sn = 1.0
		elif sg > 0.0:
			var v := 0.5 + 0.5 * n_snow.get_noise_2d(x, z) + (d - 0.4) * 0.12
			sn = smoothstep(1.0 - sg - 0.08, 1.0 - sg + 0.08, v)
		sn *= snow_mul
		snow.append(sn)
		hs.append(h + sn * 0.06)
		cols.append(c)
		uvs.append(Vector2(sn, on_way))
		can.append(d)
		st.append(s[0])
		sd.append(float(s[1]))
		sw.append(float(s[2]))
		sa.append(1 if s[3] else 0)
	return [hs, snow, cols, uvs, can, st, sd, sw, sa]


static func surface_painters() -> Dictionary:
	var cat: Object = Catalog.shared()
	var out := {}
	for m in cat.of_type("kind"):
		if m.get("render", "") == "surface" and m.has("script"):
			out[m["surface"]] = cat.instance(m["id"])
	return out


static func build(ctx: Object, style: Object, step: float = 1.0) -> MeshInstance3D:
	var painters := surface_painters()
	var x0: float = -ctx.margin
	var n := int((ctx.size + 2.0 * ctx.margin) / step) + 1
	var n_snow := FastNoiseLite.new()
	n_snow.seed = style.seed & 0x7FFFFFFF
	n_snow.frequency = 0.05
	n_snow.fractal_octaves = 3
	# en rad per uppgift, parallellt (världskontexten läses bara)
	var rows: Array = []
	rows.resize(n)
	var row_fn := func(iz: int) -> void:
		rows[iz] = _row(ctx, style, painters, n_snow, x0, step, n, iz)
	var task := WorkerThreadPool.add_group_task(row_fn, n, -1, true, "terrain")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var hs := PackedFloat32Array()
	var snow := PackedFloat32Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var grid := GroundGrid.new()
	grid.x0 = x0
	grid.step = step
	grid.n = n
	for r in rows:
		hs.append_array(r[0])
		snow.append_array(r[1])
		cols.append_array(r[2])
		uvs.append_array(r[3])
		grid.canopy.append_array(r[4])
		grid.stype.append_array(r[5])
		grid.sdist.append_array(r[6])
		grid.swidth.append_array(r[7])
		grid.sarea.append_array(r[8])
	grid.h = hs
	var sc: Color = style.c("snow")
	var rc: Color = style.c("rock")
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(n * n)
	norms.resize(n * n)
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var hl := hs[iz * n + maxi(ix - 1, 0)]
			var hr := hs[iz * n + mini(ix + 1, n - 1)]
			var hd := hs[maxi(iz - 1, 0) * n + ix]
			var hu := hs[mini(iz + 1, n - 1) * n + ix]
			var nrm := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			verts[i] = Vector3(x0 + ix * step, hs[i], x0 + iz * step)
			norms[i] = nrm
			var c: Color = cols[i].lerp(rc, smoothstep(0.82, 0.7, nrm.y) * (1.0 - snow[i]))
			c = c.lerp(sc.darkened(0.04 * (1.0 - nrm.y) * 10.0), snow[i])
			var lin := c.srgb_to_linear()
			var wild := 1.0
			if uvs[i].y > 0.0:
				wild = 1.0 - uvs[i].y
			lin.a = wild
			cols[i] = lin
	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6)
	var k := 0
	var holes: Array = ctx.structure.holes
	for iz in n - 1:
		for ix in n - 1:
			var a := iz * n + ix
			var b := a + 1
			var c2 := a + n
			var d2 := a + n + 1
			if not holes.is_empty() and _quad_in_hole(holes, x0 + ix * step, x0 + iz * step, step):
				continue
			idx[k] = a; idx[k + 1] = b; idx[k + 2] = c2
			idx[k + 3] = b; idx[k + 4] = d2; idx[k + 5] = c2
			k += 6
	idx.resize(k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.set_meta("ws_grid", grid)
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("moss_color", style.c("moss_ground"))
	m.set_shader_parameter("litter_color", style.c("needle_litter"))
	m.set_shader_parameter("snow_color", style.c("snow"))
	m.set_shader_parameter("moss_amount", style.moss)
	m.set_shader_parameter("wet", style.wet)
	mi.material_override = m
	return mi
