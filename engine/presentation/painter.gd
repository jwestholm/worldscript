extends Node
const Prof = preload("res://engine/core/prof.gd")
## Målare (motor): målar vektorbeskrivningar (lettering.gd: linjer, prickar, ytor) till texturer på grafikkortet.
## Linjerna är Line2D med en shader för spraykant, korn och avsmalning; bilden målas förmultiplicerad och
## räknas om till vanlig alfa i ett andra pass, och läses tillbaka en gång. Resultatet cachas per nyckel.
##
## Användning: en nod (t.ex. en Decal) får meta "paint_job" = {key, spec, prop: "texture_albedo"}; efter
## bygget hittar `collect` dem och målar några per bildruta. Eller direkt: `request(key, spec, callable)`.

const LINE_SHADER := preload("res://engine/presentation/shaders/paint_line.gdshader")
const UNPREMUL_SHADER := preload("res://engine/presentation/shaders/paint_unpremul.gdshader")
const MAX_PX := 2048

var cache := {} # key -> Texture2D
var _queue: Array = [] # [key, spec, [callables]]
var _waiting := {} # key -> [callables]
var _busy := false
var per_frame := 3
var _white: ImageTexture
var stats := {"painted": 0}


func _ready() -> void:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(img)


## Alla noder under root med meta "paint_job" får sin textur när den är målad.
func collect(root: Node) -> void:
	for c in root.get_children(true):
		if c.has_meta("paint_job"):
			var job: Dictionary = c.get_meta("paint_job")
			var prop: String = job.get("prop", "texture_albedo")
			var target: Object = c
			request(String(job["key"]), job["spec"], func(tex: Texture2D) -> void:
				if is_instance_valid(target):
					target.set(prop, tex))
		if c.get_child_count() > 0:
			collect(c)


func request(key: String, spec: Dictionary, done: Callable) -> void:
	if cache.has(key):
		done.call(cache[key])
		return
	if _waiting.has(key):
		(_waiting[key] as Array).append(done)
		return
	_waiting[key] = [done]
	_queue.append([key, spec])


func pending() -> int:
	return _queue.size() + (1 if _busy else 0)


func _process(_delta: float) -> void:
	Prof.begin("painter")
	_process_body(_delta)
	Prof.end("painter")


func _process_body(_delta: float) -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	var batch: Array = []
	for i in mini(per_frame, _queue.size()):
		batch.append(_queue.pop_front())
	await _paint_batch(batch)
	_busy = false


func _paint_batch(batch: Array) -> void:
	var vps: Array = []
	for job in batch:
		vps.append(_setup(job[1]))
	await RenderingServer.frame_post_draw
	# andra passet: tillbaka till vanlig alfa
	var outs: Array = []
	for v in vps:
		outs.append(_unpremul(v))
	await RenderingServer.frame_post_draw
	for i in batch.size():
		var img: Image = (outs[i] as SubViewport).get_texture().get_image()
		var tex: Texture2D = null
		if img and not img.is_empty():
			img.convert(Image.FORMAT_RGBA8)
			tex = ImageTexture.create_from_image(img)
		var key: String = batch[i][0]
		cache[key] = tex
		stats["painted"] += 1
		for cb in _waiting.get(key, []):
			(cb as Callable).call(tex)
		_waiting.erase(key)
		(vps[i] as SubViewport).queue_free()
		(outs[i] as SubViewport).queue_free()


func _setup(spec: Dictionary) -> SubViewport:
	var w := clampi(int(spec.get("w", 64)), 4, MAX_PX)
	var h := clampi(int(spec.get("h", 64)), 4, MAX_PX)
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(vp)
	var root := Node2D.new()
	vp.add_child(root)
	var seed_i := 0
	for op in spec.get("ops", []):
		seed_i += 1
		match String(op.get("t", "")):
			"line":
				_line(root, op, seed_i)
			"dot":
				_dot(root, op)
			"rect":
				_rect(root, op)
	return vp


func _mat(op: Dictionary, seed_i: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LINE_SHADER
	m.set_shader_parameter("soft", float(op.get("soft", 0.3)))
	m.set_shader_parameter("grain", float(op.get("grain", 0.0)))
	m.set_shader_parameter("seed", float(seed_i) * 13.17)
	return m


func _line(root: Node2D, op: Dictionary, seed_i: int) -> void:
	var pts: Array = op["pts"]
	if pts.size() < 2:
		return
	var ln := Line2D.new()
	for p in pts:
		ln.add_point(Vector2(float(p[0]), float(p[1])))
	ln.width = float(op.get("w", 4.0))
	var c: Array = op.get("col", [0, 0, 0, 1])
	ln.default_color = Color(c[0], c[1], c[2], c[3] if c.size() > 3 else 1.0)
	var box: bool = op.get("cap", "round") == "box"
	ln.joint_mode = Line2D.LINE_JOINT_SHARP if box else Line2D.LINE_JOINT_ROUND
	ln.begin_cap_mode = Line2D.LINE_CAP_BOX if box else Line2D.LINE_CAP_ROUND
	ln.end_cap_mode = ln.begin_cap_mode
	ln.round_precision = 8
	ln.antialiased = false
	ln.texture = _white
	ln.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	var tp := float(op.get("taper", 0.0))
	if tp > 0.0:
		var cv := Curve.new()
		cv.add_point(Vector2(0.0, 1.0 - tp))
		cv.add_point(Vector2(0.2, 1.0))
		cv.add_point(Vector2(0.75, 1.0))
		cv.add_point(Vector2(1.0, 1.0 - tp * 0.9))
		ln.width_curve = cv
	ln.material = _mat(op, seed_i)
	root.add_child(ln)


func _dot(root: Node2D, op: Dictionary) -> void:
	var p: Array = op["p"]
	var r := float(op.get("r", 3.0))
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in 14:
		var a := TAU * k / 14.0
		pts.append(Vector2(float(p[0]), float(p[1])) + Vector2(cos(a), sin(a) * 1.15) * r)
	poly.polygon = pts
	var c: Array = op.get("col", [0, 0, 0, 1])
	poly.color = Color(c[0], c[1], c[2], c[3] if c.size() > 3 else 1.0)
	var m := ShaderMaterial.new()
	m.shader = LINE_SHADER
	m.set_shader_parameter("soft", 0.0)
	m.set_shader_parameter("solid", 1.0)
	poly.material = m
	root.add_child(poly)


func _rect(root: Node2D, op: Dictionary) -> void:
	var r: Array = op["r"]
	var poly := Polygon2D.new()
	var x := float(r[0])
	var y := float(r[1])
	var w := float(r[2])
	var h := float(r[3])
	poly.polygon = PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])
	var c: Array = op.get("col", [0, 0, 0, 1])
	poly.color = Color(c[0], c[1], c[2], c[3] if c.size() > 3 else 1.0)
	var m := ShaderMaterial.new()
	m.shader = LINE_SHADER
	m.set_shader_parameter("solid", 1.0)
	m.set_shader_parameter("grain", float(op.get("grain", 0.0)))
	poly.material = m
	root.add_child(poly)


func _unpremul(src: SubViewport) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = src.size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var tr := TextureRect.new()
	tr.texture = src.get_texture()
	tr.size = Vector2(src.size)
	var m := ShaderMaterial.new()
	m.shader = UNPREMUL_SHADER
	tr.material = m
	vp.add_child(tr)
	return vp
