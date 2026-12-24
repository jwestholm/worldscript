extends Node3D
const Prof = preload("res://engine/core/prof.gd")
## Svalflock: varje fågel är en liten mörk silhuett (kropp, två vingar i två leder, kluven stjärt) som flaxar
## snabbt och glider. Styrning: mot ett mål med begränsad svängradie och lite brus; målen ligger i en ring runt
## husets kontur, ibland ett fönster: då flyger den rakt in (försvinner en stund inne) och kommer senare ut ur
## ett annat fönster. Allt i världskoordinater (noden flyttas inte).

var birds: Array = [] # {node, wl, wr, pos, vel, target, state, timer, flap}
var wins: Array = []
var rect := Rect2()
var hmin := 2.5
var hmax := 10.0
var mmin := 1.5
var mmax := 9.0
var speed := 9.0
var size := 1.0
var favor := Vector2.INF # flocken håller sig helst nära denna punkt (t.ex. framsidan)
var rng := RandomNumberGenerator.new()
var ground: Callable
var _mat: StandardMaterial3D


func setup(n: int, windows: Array, r: Rect2, p: Dictionary, sd: int, ctx: Object) -> void:
	rng.seed = sd
	rect = r
	var share := float(p.get("window_share", 0.5))
	for w in windows:
		if rng.randf() < share:
			wins.append(w)
	var hm: Array = p.get("height_m", [2.5, 10.0])
	hmin = float(hm[0])
	hmax = float(hm[1])
	var mm: Array = p.get("margin_m", [1.5, 9.0])
	mmin = float(mm[0])
	mmax = float(mm[1])
	speed = float(p.get("speed_mps", 9.0))
	size = float(p.get("size", 1.0))
	var fv: Array = p.get("favor", [])
	if fv.size() >= 2:
		favor = Vector2(float(fv[0]), float(fv[1]))
	if ctx != null:
		ground = func(x: float, z: float) -> float: return float(ctx.height(x, z))
	else:
		ground = func(_x: float, _z: float) -> float: return 0.0
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.05, 0.05, 0.07)
	_mat.roughness = 0.6
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in n:
		_add_bird()


func _add_bird() -> void:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.016
	cm.height = 0.13
	cm.radial_segments = 6
	cm.rings = 2
	body.mesh = cm
	body.rotation.x = PI * 0.5
	body.material_override = _mat
	root.add_child(body)
	# kluven stjärt: två smala spetsar bakåt
	for sx in [-1.0, 1.0]:
		var t := MeshInstance3D.new()
		t.mesh = _tri(Vector3(0, 0, 0.05), Vector3(sx * 0.012, 0, 0.05), Vector3(sx * 0.03, 0, 0.13))
		t.material_override = _mat
		root.add_child(t)
	var wl := _wing(root, -1.0)
	var wr := _wing(root, 1.0)
	add_child(root)
	var b := {"node": root, "wl": wl, "wr": wr, "pos": _ring_point(), "vel": Vector3.ZERO, "target": Vector3.ZERO, "state": "fly", "timer": rng.randf_range(0.5, 3.0), "flap": rng.randf() * TAU, "glide": 0.0}
	b["target"] = _ring_point()
	b["vel"] = ((b["target"] as Vector3) - (b["pos"] as Vector3)).normalized() * speed
	birds.append(b)


## En vinge i två delar (arm och hand), svept bakåt som en svala; leden vid kroppen är noden som roteras.
func _wing(root: Node3D, side: float) -> Node3D:
	var j := Node3D.new()
	j.position = Vector3(side * 0.012, 0.004, -0.01)
	root.add_child(j)
	var arm := MeshInstance3D.new()
	arm.mesh = _quad([Vector3(0, 0, -0.02), Vector3(side * 0.075, 0, -0.015), Vector3(side * 0.07, 0, 0.02), Vector3(0, 0, 0.03)])
	arm.material_override = _mat
	j.add_child(arm)
	var hand := Node3D.new()
	hand.position = Vector3(side * 0.072, 0, 0)
	j.add_child(hand)
	var hm := MeshInstance3D.new()
	hm.mesh = _tri(Vector3(0, 0, -0.015), Vector3(side * 0.11, 0, 0.06), Vector3(0, 0, 0.02))
	hm.material_override = _mat
	hand.add_child(hm)
	j.set_meta("hand", hand)
	return j


static func _tri(a: Vector3, b: Vector3, c: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [a, b, c]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	return st.commit()


static func _quad(q: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.add_vertex(q[k])
	return st.commit()


## En punkt i en ring utanför husets kontur, på flyghöjd (med favor: den närmaste av tre).
func _ring_point() -> Vector3:
	if favor == Vector2.INF:
		return _ring_point1()
	var best := _ring_point1()
	for k in 2:
		var c := _ring_point1()
		if Vector2(c.x, c.z).distance_to(favor) < Vector2(best.x, best.z).distance_to(favor):
			best = c
	return best


func _ring_point1() -> Vector3:
	var r := rect.grow(rng.randf_range(mmin, mmax))
	var per := 2.0 * (r.size.x + r.size.y)
	var s := rng.randf() * per
	var p2: Vector2
	if s < r.size.x:
		p2 = Vector2(r.position.x + s, r.position.y)
	elif s < r.size.x + r.size.y:
		p2 = Vector2(r.end.x, r.position.y + s - r.size.x)
	elif s < 2.0 * r.size.x + r.size.y:
		p2 = Vector2(r.end.x - (s - r.size.x - r.size.y), r.end.y)
	else:
		p2 = Vector2(r.position.x, r.end.y - (s - 2.0 * r.size.x - r.size.y))
	return Vector3(p2.x, float(ground.call(p2.x, p2.y)) + rng.randf_range(hmin, hmax), p2.y)


func _win_points(w: Dictionary) -> Array:
	var c: Vector2 = w["c"]
	var out := Vector2(0, float(w["out"])) if w["horizontal"] else Vector2(float(w["out"]), 0)
	var y := float(w["y0"]) + (float(w["y1"]) - float(w["y0"])) * 0.55
	var outside := Vector3(c.x + out.x * 2.5, y + 0.3, c.y + out.y * 2.5)
	var inside := Vector3(c.x - out.x * 1.2, y, c.y - out.y * 1.2)
	return [outside, Vector3(c.x, y, c.y), inside]


func _process(delta: float) -> void:
	Prof.begin("swallows")
	_process_body(delta)
	Prof.end("swallows")


func _process_body(delta: float) -> void:
	delta = minf(delta, 0.05)
	for b in birds:
		_step(b, delta)


func _step(b: Dictionary, dt: float) -> void:
	var node: Node3D = b["node"]
	b["timer"] = float(b["timer"]) - dt
	match String(b["state"]):
		"inside":
			node.visible = false
			if float(b["timer"]) <= 0.0:
				# kommer ut ur ett fönster (ofta ett annat)
				var w: Dictionary = wins[rng.randi() % wins.size()]
				var wp := _win_points(w)
				b["pos"] = wp[2]
				b["vel"] = ((wp[0] as Vector3) - (wp[2] as Vector3)).normalized() * speed * 0.8
				b["target"] = (wp[0] as Vector3) + ((wp[0] as Vector3) - (wp[1] as Vector3)) * 2.0
				b["state"] = "out"
				b["timer"] = 1.2
				node.visible = true
			return
		"fly":
			var to_t: Vector3 = (b["target"] as Vector3) - (b["pos"] as Vector3)
			if to_t.length() < 2.5 or float(b["timer"]) <= 0.0:
				b["timer"] = rng.randf_range(1.0, 3.5)
				if not wins.is_empty() and rng.randf() < 0.12:
					var w2: Dictionary = wins[rng.randi() % wins.size()]
					b["win"] = _win_points(w2)
					b["target"] = b["win"][0]
					b["state"] = "approach"
					b["timer"] = 8.0
				else:
					b["target"] = _ring_point()
		"approach":
			var to_o: Vector3 = (b["target"] as Vector3) - (b["pos"] as Vector3)
			if to_o.length() < 1.2:
				b["state"] = "enter"
				b["target"] = b["win"][2]
				b["timer"] = 2.0
			elif float(b["timer"]) <= 0.0:
				b["state"] = "fly"
		"enter":
			var to_i: Vector3 = (b["target"] as Vector3) - (b["pos"] as Vector3)
			if to_i.length() < 0.4 or float(b["timer"]) <= 0.0:
				b["state"] = "inside"
				b["timer"] = rng.randf_range(4.0, 25.0)
				return
		"out":
			if float(b["timer"]) <= 0.0:
				b["state"] = "fly"
				b["target"] = _ring_point()
	# styrning: svänger mot målet, tight nära fönster
	var pos: Vector3 = b["pos"]
	var vel: Vector3 = b["vel"]
	var desire := ((b["target"] as Vector3) - pos).normalized()
	var st: String = b["state"]
	var spd := speed * (0.75 if st == "enter" or st == "approach" else 1.0)
	var turn := 2.6 if st == "fly" else 6.0
	desire += Vector3(sin(float(b["flap"]) * 0.13 + pos.x), sin(float(b["flap"]) * 0.17) * 0.4, cos(float(b["flap"]) * 0.11 + pos.z)) * (0.35 if st == "fly" else 0.05)
	vel = vel.lerp(desire.normalized() * spd, 1.0 - exp(-turn * dt))
	# aldrig ner i marken
	var gy: float = ground.call(pos.x, pos.z) + 0.8
	if pos.y < gy and st == "fly":
		vel.y = absf(vel.y) + 1.0
	pos += vel * dt
	b["pos"] = pos
	b["vel"] = vel
	# flaxa i skurar, glid emellan; vingarna fälls in vid fönstret
	b["flap"] = float(b["flap"]) + dt * 22.0
	b["glide"] = float(b["glide"]) - dt
	if float(b["glide"]) < -0.6:
		b["glide"] = rng.randf_range(0.2, 0.9)
	var gliding := float(b["glide"]) > 0.0 and st == "fly"
	var a := 0.15 if gliding else sin(float(b["flap"])) * 0.75
	var fold := 0.9 if st == "enter" else 0.0
	var wl: Node3D = b["wl"]
	var wr: Node3D = b["wr"]
	wl.rotation = Vector3(0, -fold, -a)
	wr.rotation = Vector3(0, fold, a)
	(wl.get_meta("hand") as Node3D).rotation.z = -a * 0.5
	(wr.get_meta("hand") as Node3D).rotation.z = a * 0.5
	if vel.length() > 0.01:
		var fwd := vel.normalized()
		var bank := clampf(fwd.cross((desire.normalized())).y * 2.5, -1.2, 1.2)
		var xf := Transform3D.IDENTITY.looking_at(fwd, Vector3.UP)
		node.global_transform = Transform3D(xf.basis.rotated(fwd, bank).scaled(Vector3.ONE * size), pos)
