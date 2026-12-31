extends RefCounted
## Zombiens kroppar ur MakeHuman (CC0, ADR 0008): läser body/*.bin och texturerna som tools/mk_body.py skriver och
## bygger en skinnad ArrayMesh per dräkt (hud, kläder, skor) mot riggens 16 leder. Cachas: alla zombier i samma dräkt
## delar mesh och material.
## load_outfit(namn) -> {"mesh": ArrayMesh, "rest": {led: Vector3}, "order": [led ...], "arm": {"l"|"r": ArrayMesh}}
## (tomt om filerna saknas). "arm" är underarmen och handen i armbågens rum, utan skinning: den som faller av.

const DIR := "res://content/kinds/zombie/body/"
static var _cache := {}
static var _body := {}


static var _bodies := {}


static func available(outfit: String) -> bool:
	return FileAccess.file_exists(DIR + outfit + ".bin")


static func load_outfit(outfit: String) -> Dictionary:
	if _cache.has(outfit):
		return _cache[outfit]
	var out := {}
	if not available(outfit):
		return out
	var o := _read(DIR + outfit + ".bin")
	if o.is_empty():
		return out
	# dräkten säger vilken kropp den sitter på (body.bin: mannen, body_f.bin: kvinnan)
	var bname := String(o["header"].get("body", "body"))
	if not _bodies.has(bname):
		_bodies[bname] = _read(DIR + bname + ".bin") if FileAccess.file_exists(DIR + bname + ".bin") else {}
	_body = _bodies[bname]
	if _body.is_empty():
		return out
	var head: Dictionary = _body["header"]
	var rest := {}
	var order: Array = head["joint_order"]
	for n: String in order:
		var p: Array = head["joints"][n]
		rest[n] = Vector3(float(p[0]), float(p[1]), float(p[2]))
	var mesh := ArrayMesh.new()
	var arm_parts := {"l": [], "r": []}
	var mouth := {}
	var el := {"l": order.find("l_elbow"), "r": order.find("r_elbow")}
	var hd := {"l": order.find("l_hand"), "r": order.find("r_hand")}
	for s: Dictionary in o["header"]["surfaces"]:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var pos := _vec3(_arr(o, String(s["pos"])))
		var bones := _ints(_arr(o, String(s["bones"])))
		var wq: PackedInt32Array = _arr(o, String(s["weights"]))
		var wts := PackedFloat32Array()
		wts.resize(wq.size())
		for i in wq.size():
			wts[i] = float(wq[i]) / 255.0
		var idx := _ints(_arr(o, String(s["idx"])))
		if String(s["name"]) == "teeth":
			idx = _teeth(pos, bones, wts, idx, order.find("jaw"), mouth)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = _vec3(_arr(o, String(s["nrm"])))
		arr[Mesh.ARRAY_TEX_UV] = _vec2(_arr(o, String(s["uv"])))
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = wts
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := _material(String(s["tex"]), String(s["name"]) != "skin", bool(s.get("alpha", false)))
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		for side: String in ["l", "r"]:
			arm_parts[side].append(_forearm(arr, int(el[side]), int(hd[side]), rest[side + "_elbow"], mat))
	var arms := {}
	for side: String in ["l", "r"]:
		var am := ArrayMesh.new()
		for part: Array in arm_parts[side]:
			if part.is_empty():
				continue
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[0])
			am.surface_set_material(am.get_surface_count() - 1, part[1])
		arms[side] = am
	out = {"mesh": mesh, "rest": rest, "order": order, "arm": arms, "mouth": mouth}
	_cache[outfit] = out
	return out


## Tänderna: trianglar som spänner mellan över- och underkäken (tandköttet är en del för båda raderna) tas bort, annars
## sträcks de till spikar när käken gapar. Fyller mouth med tandradernas lådor i viloläget ("upper", "lower"): där
## munhålan sitter.
static func _teeth(pos: PackedVector3Array, bones: PackedInt32Array, wts: PackedFloat32Array, idx: PackedInt32Array,
		jaw: int, mouth: Dictionary) -> PackedInt32Array:
	var on_jaw := PackedByteArray()
	on_jaw.resize(pos.size())
	var boxes := {}
	for v: int in pos.size():
		var w := 0.0
		for k: int in 4:
			if bones[v * 4 + k] == jaw:
				w += wts[v * 4 + k]
		on_jaw[v] = 1 if w > 0.5 else 0
		var key := "lower" if w > 0.5 else "upper"
		boxes[key] = AABB(pos[v], Vector3.ZERO) if not boxes.has(key) else (boxes[key] as AABB).expand(pos[v])
	var out := PackedInt32Array()
	for t: int in idx.size() / 3:
		var a := idx[t * 3]
		var b := idx[t * 3 + 1]
		var c := idx[t * 3 + 2]
		if on_jaw[a] == on_jaw[b] and on_jaw[b] == on_jaw[c]:
			out.append_array([a, b, c])
	mouth.merge(boxes, true)
	return out


## Hörnen som mest hänger på armbågen och handen, flyttade till armbågens rum (för armen som faller av).
static func _forearm(arr: Array, el: int, hd: int, at: Vector3, mat: Material) -> Array:
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var keep := PackedInt32Array()
	keep.resize(pos.size())
	var np := PackedVector3Array()
	var nn := PackedVector3Array()
	var nuv := PackedVector2Array()
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i in pos.size():
		var w := 0.0
		for k in 4:
			var b := bones[i * 4 + k]
			if b == el or b == hd:
				w += wts[i * 4 + k]
		if w >= 0.5:
			keep[i] = np.size()
			np.append(pos[i] - at)
			nn.append(nrm[i])
			nuv.append(uv[i])
		else:
			keep[i] = -1
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ni := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := keep[idx[t]]
		var b2 := keep[idx[t + 1]]
		var c := keep[idx[t + 2]]
		if a >= 0 and b2 >= 0 and c >= 0:
			ni.append_array([a, b2, c])
	if ni.is_empty():
		return []
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = np
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_TEX_UV] = nuv
	out[Mesh.ARRAY_INDEX] = ni
	return [out, mat]


## Kläder ritas från båda sidor (insidan av en öppen krage eller ett ärmslut syns).
## Hår och ögonbryn: alfa (scissor, inget sorteringsbekymmer).
static func _material(tex: String, two_sided: bool = false, alpha: bool = false) -> Material:
	var m := StandardMaterial3D.new()
	m.roughness = 0.88
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.35
		m.roughness = 0.95
	var bytes := FileAccess.get_file_as_bytes(DIR + tex)
	var img := Image.new()
	var ok := img.load_png_from_buffer(bytes) if tex.ends_with(".png") else img.load_jpg_from_buffer(bytes)
	if not bytes.is_empty() and ok == OK:
		img.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(img)
	return m


static func _read(path: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 12 or b.slice(0, 4).get_string_from_ascii() != "WSMB":
		push_warning("zombie: kan inte läsa %s" % path)
		return {}
	var jl := b.decode_u32(8)
	var header: Variant = JSON.parse_string(b.slice(12, 12 + jl).get_string_from_utf8())
	var zl := b.decode_u32(12 + jl)
	var raw := b.decode_u32(16 + jl)
	var data := b.slice(20 + jl, 20 + jl + zl).decompress(raw, FileAccess.COMPRESSION_DEFLATE)
	if not header is Dictionary or data.size() != raw:
		push_warning("zombie: trasig fil %s" % path)
		return {}
	return {"header": header, "data": data}


## En array ur filen (eller ur kroppen med "body:namn"): f32 som PackedFloat32Array, heltal som PackedInt32Array.
static func _arr(f: Dictionary, name: String) -> Variant:
	var src := f
	if name.begins_with("body:"):
		src = _body
		name = name.substr(5)
	var a: Dictionary = src["header"]["arrays"][name]
	var data: PackedByteArray = src["data"]
	var off := int(a["offset"])
	var n := int(a["count"])
	match String(a["type"]):
		"f32":
			return data.slice(off, off + n * 4).to_float32_array()
		"u32":
			return data.slice(off, off + n * 4).to_int32_array()
		"u16":
			var out := PackedInt32Array()
			out.resize(n)
			for i in n:
				out[i] = data.decode_u16(off + i * 2)
			return out
		_:
			var out8 := PackedInt32Array()
			out8.resize(n)
			for i in n:
				out8[i] = data[off + i]
			return out8


static func _ints(v: Variant) -> PackedInt32Array:
	return v as PackedInt32Array


static func _vec3(v: Variant) -> PackedVector3Array:
	var f: PackedFloat32Array = v
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return out


static func _vec2(v: Variant) -> PackedVector2Array:
	var f: PackedFloat32Array = v
	var out := PackedVector2Array()
	out.resize(f.size() / 2)
	for i in out.size():
		out[i] = Vector2(f[i * 2], f[i * 2 + 1])
	return out
