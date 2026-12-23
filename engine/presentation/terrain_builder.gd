extends RefCounted
## Marken: höjd från världskontexten, färg från stilen, ytor (stig, väg ...) målas av
## sina kinds (metoden ground()). Snö och väta från årstiden. Endast presentation.
## Vertexdata: COLOR.rgb = färg, COLOR.a = "vild mark", UV.x = snö, UV.y = väg/stig.

const GROUND_SHADER = preload("res://engine/presentation/shaders/ground.gdshader")
const Catalog = preload("res://engine/core/catalog.gd")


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
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	var snow := PackedFloat32Array()
	snow.resize(n * n)
	var cols := PackedColorArray()
	cols.resize(n * n)
	var uvs := PackedVector2Array()
	uvs.resize(n * n)
	var n_snow := FastNoiseLite.new()
	n_snow.seed = style.seed & 0x7FFFFFFF
	n_snow.frequency = 0.05
	n_snow.fractal_octaves = 3
	var ga: Color = style.c("ground_a")
	var gb: Color = style.c("ground_b")
	var lc: Color = style.c("litter")
	var rc: Color = style.c("rock")
	var sc: Color = style.c("snow")
	var sg: float = style.snow_ground
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var x := x0 + ix * step
			var z := x0 + iz * step
			var h: float = ctx.height(x, z)
			var d: float = ctx.field("canopy", x, z, 0.3)
			var c := ga.lerp(gb, ctx.field("ground_variation", x, z, 0.5))
			c = c.lerp(lc, smoothstep(0.15, 0.7, d) * 0.75)
			c = c.darkened(0.18 * d)
			var wild := 1.0
			var on_way := 0.0
			var snow_mul := 1.0
			var s: Array = ctx.nearest_surface(x, z)
			if s[0] != "" and painters.has(s[0]):
				var r: Dictionary = painters[s[0]].ground(style, float(s[1]), float(s[2]), x, z, c)
				c = r.get("color", c)
				wild = r.get("wild", 1.0)
				on_way = r.get("way", 0.0)
				snow_mul = r.get("snow", 1.0)
				h += float(r.get("dh", 0.0))
			# snö: hel täckning eller fläckar (i tö ligger snön kvar längst i skuggan under träden)
			var sn := 0.0
			if sg >= 0.999:
				sn = 1.0
			elif sg > 0.0:
				var v := 0.5 + 0.5 * n_snow.get_noise_2d(x, z) + (d - 0.4) * 0.35
				sn = smoothstep(1.0 - sg - 0.08, 1.0 - sg + 0.08, v)
			sn *= snow_mul
			snow[i] = sn
			hs[i] = h + sn * 0.06
			cols[i] = c
			uvs[i] = Vector2(sn, on_way)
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
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("moss_color", style.c("moss_ground"))
	m.set_shader_parameter("litter_color", style.c("needle_litter"))
	m.set_shader_parameter("snow_color", style.c("snow"))
	m.set_shader_parameter("moss_amount", style.moss)
	m.set_shader_parameter("wet", style.wet)
	mi.material_override = m
	return mi
