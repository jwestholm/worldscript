extends RefCounted
## Gungstol. Allt som gungar sitter under "Rocker", som ligger i medarnas krökningscentrum (R över golvet):
## en vridning kring x låter medarna rulla på golvet utan att gå igenom det. Lokalt: +z = framåt.

const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")

const R := 1.35 # medarnas krökningsradie
const RUN := 0.46 # halva medlängden längs z


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var wl: Array = p.get("wood", [])
	var wood := Color(0.24, 0.15, 0.09) if v == 0 else Color(0.86, 0.84, 0.78)
	if wl.size() >= 3:
		wood = Color(float(wl[0]), float(wl[1]), float(wl[2]))
	var cl: Array = p.get("cushion", [0.52, 0.16, 0.14])
	var cush := Color(float(cl[0]), float(cl[1]), float(cl[2]))
	var key := "rocking_chair:%d:%s:%s" % [v, wood.to_html(), cush.to_html()]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh:
		var st := Geo.begin()
		var sc := Geo.begin()
		_build(st, sc, wood, cush)
		var m := ArrayMesh.new()
		Geo.commit(st, m, style.aged_mat("prop", 0.55))
		Geo.commit(sc, m, style.vc_mat("fabric", 0.95))
		return m)
	var root: Node3D = HauntNode.new()
	var rk := Node3D.new()
	rk.name = "Rocker"
	rk.position = Vector3(0, R, 0)
	root.add_child(rk)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(0, -R, 0)
	rk.add_child(mi)
	var amp := float(p.get("rocking", 0.0))
	if amp > 0.0:
		root.set_meta("rocking", amp)
		root.ready.connect(func() -> void:
			var tw := rk.create_tween().set_loops()
			tw.tween_property(rk, "rotation:x", amp, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(rk, "rotation:x", -amp * 0.8, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))
	return root


## Medens höjd över golvet vid z (cirkelbåge med centrum i (0, R)).
static func _runner_y(z: float) -> float:
	return R - sqrt(R * R - z * z)


static func _build(st: SurfaceTool, sc: SurfaceTool, wood: Color, cush: Color) -> void:
	var dark := wood.darkened(0.15)
	# medar: båge av korta lådor, uppsvängda ändar, rundade framtill
	for sx: float in [-0.27, 0.27]:
		var n := 14
		for i in n:
			var z0 := -RUN + 2.0 * RUN * float(i) / n
			var z1 := -RUN + 2.0 * RUN * float(i + 1) / n
			var a := Vector3(sx, _runner_y(z0) + 0.022, z0)
			var b := Vector3(sx, _runner_y(z1) + 0.022, z1)
			var dir := (b - a).normalized()
			var bs := Basis(Vector3.RIGHT, dir.cross(Vector3.RIGHT).normalized() * -1.0, dir).orthonormalized()
			Geo.box(st, (a + b) * 0.5, Vector3(0.014, 0.022, a.distance_to(b) * 0.5 + 0.004), dark, bs)
	# ben: fyra svarvade ben från medarna till sitsen (tjockare mitt på)
	var seat_y := 0.44
	var legs: Array = [[-0.24, 0.2], [0.24, 0.2], [-0.24, -0.2], [0.24, -0.2]]
	for lg: Array in legs:
		var lx: float = lg[0]
		var lz: float = lg[1]
		var y0 := _runner_y(lz) + 0.04
		_turned(st, Vector3(lx, y0, lz), Vector3(lx, seat_y, lz), 0.018, wood)
	# sarg och sits (lätt bakåtlutad), dyna med svällda kanter
	var tilt := Basis(Vector3.RIGHT, 0.08)
	Geo.box(st, Vector3(0, seat_y - 0.03, 0), Vector3(0.26, 0.03, 0.23), dark, tilt)
	Geo.box(st, Vector3(0, seat_y + 0.005, 0.0), Vector3(0.25, 0.012, 0.225), wood, tilt)
	Geo.box(sc, Vector3(0, seat_y + 0.04, 0.01), Vector3(0.22, 0.028, 0.2), cush, tilt)
	Geo.box(sc, Vector3(0, seat_y + 0.055, 0.01), Vector3(0.2, 0.02, 0.18), cush.lightened(0.05), tilt)
	# tofsar i dynans hörn
	for cx: float in [-0.19, 0.19]:
		Geo.box(sc, Vector3(cx, seat_y + 0.02, 0.21), Vector3(0.008, 0.025, 0.008), cush.darkened(0.2), tilt)
	# rygg: två bakåtlutade stolpar med knoppar, böjt krön, pinnar
	var back := Basis(Vector3.RIGHT, -0.22)
	var bb := Vector3(0, seat_y, -0.2)
	for sx: float in [-0.23, 0.23]:
		_turned(st, bb + Vector3(sx, 0, 0), bb + Vector3(sx, 0, 0) + back * Vector3(0, 0.62, 0), 0.02, wood)
		Geo.cylinder(st, bb + Vector3(sx, 0, 0) + back * Vector3(0, 0.62, 0), bb + Vector3(sx, 0, 0) + back * Vector3(0, 0.66, 0), 0.026, 8, dark, true)
	var crest_n := 8
	for i in crest_n:
		var u0 := -0.23 + 0.46 * float(i) / crest_n
		var u1 := -0.23 + 0.46 * float(i + 1) / crest_n
		var h0 := 0.56 + 0.05 * cos(u0 / 0.23 * PI * 0.5)
		var h1 := 0.56 + 0.05 * cos(u1 / 0.23 * PI * 0.5)
		var a := bb + back * Vector3(u0, h0, -0.02 * cos(u0 * 5.0))
		var b := bb + back * Vector3(u1, h1, -0.02 * cos(u1 * 5.0))
		var dv := (b - a).normalized()
		Geo.box(st, (a + b) * 0.5, Vector3(a.distance_to(b) * 0.5 + 0.003, 0.045, 0.012), wood, Basis(dv, dv.cross(back.z).normalized() * -1.0, back.z).orthonormalized())
	Geo.box(st, bb + back * Vector3(0, 0.1, 0), Vector3(0.23, 0.02, 0.014), wood, back)
	for i in 7:
		var u := -0.17 + 0.34 * float(i) / 6.0
		var hh := 0.56 + 0.05 * cos(u / 0.23 * PI * 0.5) - 0.04
		Geo.cylinder(st, bb + back * Vector3(u, 0.1, 0), bb + back * Vector3(u, hh, -0.01), 0.008, 6, wood, false)
	# armstöd: svarvade stolpar framtill, platta armar som böjer ner mot ryggen
	for sx: float in [-0.27, 0.27]:
		_turned(st, Vector3(sx, seat_y - 0.02, 0.17), Vector3(sx, seat_y + 0.24, 0.17), 0.015, wood)
		var a0 := Vector3(sx, seat_y + 0.25, 0.22)
		var a1 := bb + Vector3(sx * 0.9, 0, 0) + back * Vector3(0, 0.27, 0)
		var dv := (a1 - a0).normalized()
		Geo.box(st, (a0 + a1) * 0.5, Vector3(0.028, 0.012, a0.distance_to(a1) * 0.5 + 0.03), wood, Basis(Vector3.RIGHT, dv.cross(Vector3.RIGHT).normalized() * -1.0, -dv).orthonormalized())
		Geo.cylinder(st, a0 + Vector3(0, 0.005, 0.02), a0 + Vector3(0, 0.02, 0.02), 0.032, 8, wood, true)
	# stegpinnar mellan benen
	for lz: float in [0.12, -0.12]:
		var yy := _runner_y(lz) + 0.12
		Geo.cylinder(st, Vector3(-0.24, yy, lz), Vector3(0.24, yy, lz), 0.009, 6, wood, false)


## Svarvat ben: smal hals, tjock mitt, små vulster.
static func _turned(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var prof: Array = [[0.0, 1.0], [0.08, 1.25], [0.12, 0.85], [0.3, 1.15], [0.55, 1.3], [0.78, 0.95], [0.86, 1.2], [0.92, 0.85], [1.0, 1.0]]
	for i in prof.size() - 1:
		var p0: Array = prof[i]
		var p1: Array = prof[i + 1]
		var c0 := a.lerp(b, float(p0[0]))
		var c1 := a.lerp(b, float(p1[0]))
		Geo.cylinder(st, c0, c1, r * (float(p0[1]) + float(p1[1])) * 0.5, 8, col, false)
