extends RefCounted
## Moraklocka (lokalt -z = väggen, origo på golvet mitt under klockan): svängd kropp med bred buk, smal midja
## och huvud med rund urtavla under glas och mässingsring, krona av snidade voluter överst. Variant 0 vitmålad
## (gråvit) med förgylld snideri, 1 mörkt trä med mässing. Urtavlan målad i dial.gdshader, pendeln svänger
## bakom ett ovalt fönster i midjan (window.gdshader). Visarna visar params.time (tomt = en tid ur id).
## Spöken: knock (det knackar i fodralet och pendeln stannar, eller börjar gå igen), rattle (skakar).

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Reflections = preload("res://engine/presentation/reflections.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const ClockNode = preload("res://content/kinds/mora_clock/clock_node.gd")
const DIAL = preload("res://content/kinds/mora_clock/dial.gdshader")
const WINDOW = preload("res://content/kinds/mora_clock/window.gdshader")

const BACK := -0.15
const DIAL_Y := 1.63
const DIAL_R := 0.145
const WIN_Y := 0.98
const WIN_HALF := Vector2(0.052, 0.088)
## kroppens profil: [y, halv bredd, framkantens z, superellipsens n]
const BODY := [
	[0.13, 0.245, 0.135, 5.0], [0.2, 0.258, 0.15, 5.0], [0.3, 0.262, 0.155, 5.0], [0.4, 0.252, 0.145, 5.0],
	[0.52, 0.225, 0.122, 5.0], [0.66, 0.195, 0.098, 5.0], [0.8, 0.175, 0.083, 5.5], [0.95, 0.166, 0.076, 6.0],
	[1.08, 0.168, 0.077, 6.0], [1.2, 0.18, 0.083, 6.0], [1.3, 0.205, 0.095, 6.0], [1.37, 0.232, 0.106, 6.0],
	[1.405, 0.244, 0.11, 6.0],
]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 1)
	var sid := absi(hash(String(e.get("id", ""))))
	var cond := snappedf(clampf(float(p.get("condition", 0.5)), 0.0, 1.0), 0.1)
	var root := ClockNode.new()
	var mesh: ArrayMesh = style.cached("mora_clock:%d:%.1f" % [v, cond], func() -> ArrayMesh: return _build(v, cond, style))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_instance_shader_parameter("seed", float(sid % 1000) * 0.37)
	root.add_child(mi)
	var head_z := _front_z(DIAL_Y)
	# urtavlan
	var q := QuadMesh.new()
	q.size = Vector2(DIAL_R * 2.0, DIAL_R * 2.0)
	var dial := MeshInstance3D.new()
	dial.name = "Dial"
	dial.mesh = q
	dial.material_override = style.cached("mora_dial_mat", func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = DIAL
		return sm)
	dial.position = Vector3(0, DIAL_Y, head_z + 0.004)
	dial.set_instance_shader_parameter("seed", float(sid % 997) * 0.11)
	dial.set_instance_shader_parameter("age", 0.35 + 0.5 * cond)
	root.add_child(dial)
	# visarna: smidda, svärtade; timvisaren med ett genombrutet hjärta, minutvisaren lång och smal
	var hm := _time(p, sid)
	var hands := Geo.begin()
	var iron := Color(0.07, 0.065, 0.06)
	var ha := -float(hm.x % 12 * 60 + hm.y) / 720.0 * TAU
	var ma := -float(hm.y) / 60.0 * TAU
	var hz := head_z + 0.012
	_hand(hands, Basis(Vector3.BACK, ha), hz, DIAL_R * 0.55, 0.0045, true, iron)
	_hand(hands, Basis(Vector3.BACK, ma), hz + 0.004, DIAL_R * 0.84, 0.003, false, iron)
	Geo.cylinder(hands, Vector3(0, 0, hz - 0.008), Vector3(0, 0, hz + 0.008), 0.007, 10, Color(0.55, 0.42, 0.2))
	var hmesh := ArrayMesh.new()
	Geo.commit(hands, hmesh, style.vc_mat("clock_hands", 0.5))
	var hmi := MeshInstance3D.new()
	hmi.name = "Hands"
	hmi.mesh = hmesh
	hmi.position = Vector3(0, DIAL_Y, 0)
	root.add_child(hmi)
	# glaset över tavlan (runt, i mässingsringen)
	var gl := MeshInstance3D.new()
	gl.mesh = PG.oval_mesh(DIAL_R + 0.004, DIAL_R + 0.004)
	gl.position = Vector3(0, DIAL_Y, head_z + 0.024)
	Reflections.tag(gl, Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector2(DIAL_R * 2.0, DIAL_R * 2.0), "glass",
		{"strength": 0.18, "alpha": 0.05, "wear": 0.3 + 0.4 * cond})
	root.add_child(gl)
	# pendelfönstret
	var wz := _front_z(WIN_Y)
	var win := MeshInstance3D.new()
	win.name = "Pendulum"
	win.mesh = PG.oval_mesh(WIN_HALF.x, WIN_HALF.y)
	win.position = Vector3(0, WIN_Y, wz + 0.003)
	win.material_override = style.cached("mora_window_mat", func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = WINDOW
		return sm)
	win.set_instance_shader_parameter("half", WIN_HALF)
	win.set_instance_shader_parameter("pivot", DIAL_Y - 0.12 - WIN_Y)
	win.set_instance_shader_parameter("bob_y", -0.025)
	win.set_instance_shader_parameter("phase", float(sid % 628) * 0.01)
	root.add_child(win)
	var wg := MeshInstance3D.new()
	wg.mesh = PG.oval_mesh(WIN_HALF.x, WIN_HALF.y)
	wg.position = Vector3(0, WIN_Y, wz + 0.012)
	Reflections.tag(wg, Vector3.ZERO, Vector3.BACK, Vector3.UP, WIN_HALF * 2.0, "glass", {"strength": 0.15, "alpha": 0.04})
	root.add_child(wg)
	root.running = not bool(p.get("stopped", false))
	root.amp = 0.055
	root.call_deferred("apply")
	return root


## Klockslaget ur params.time ("HH:MM"), annars ur id.
static func _time(p: Dictionary, sid: int) -> Vector2i:
	var t := String(p.get("time", ""))
	if t.contains(":"):
		var parts := t.split(":")
		return Vector2i(int(parts[0]), clampi(int(parts[1]), 0, 59))
	return Vector2i(sid % 12, (sid / 12) % 60)


## Framsidans z på höjden y (kroppens profil; huvudet ovanför).
static func _front_z(y: float) -> float:
	if y >= 1.405:
		return 0.115
	for i in BODY.size() - 1:
		var a: Array = BODY[i]
		var b: Array = BODY[i + 1]
		if y >= float(a[0]) and y <= float(b[0]):
			return lerpf(float(a[2]), float(b[2]), (y - float(a[0])) / (float(b[0]) - float(a[0])))
	return 0.135


static func _half_w(y: float) -> float:
	for i in BODY.size() - 1:
		var a: Array = BODY[i]
		var b: Array = BODY[i + 1]
		if y >= float(a[0]) and y <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (y - float(a[0])) / (float(b[0]) - float(a[0])))
	return 0.25


## En visare i tavlans plan (z), vriden med b, från mitten uppåt.
static func _hand(st: SurfaceTool, b: Basis, z: float, length: float, w: float, heart: bool, col: Color) -> void:
	# motvikt bakåt, skaft, spets
	Geo.box(st, b * Vector3(0, -length * 0.1, z), Vector3(w * 0.9, length * 0.12, 0.0012), col, b)
	Geo.box(st, b * Vector3(0, length * 0.4, z), Vector3(w * 0.5, length * 0.4, 0.0012), col, b)
	Geo.tri(st, b * Vector3(-w * 1.3, length * 0.82, z), b * Vector3(w * 1.3, length * 0.82, z), b * Vector3(0, length, z), Vector3.BACK, col)
	Geo.tri(st, b * Vector3(-w * 1.3, length * 0.82, z), b * Vector3(w * 1.3, length * 0.82, z), b * Vector3(0, length * 0.76, z), Vector3.BACK, col)
	if heart:
		# genombrutet hjärta: en ring av två bågar
		var c := Vector3(0, length * 0.66, z)
		for s: float in [-1.0, 1.0]:
			var pts: Array = []
			var radii: Array = []
			for k in 9:
				var a := lerpf(-0.5, PI + 0.9, float(k) / 8.0)
				pts.append(b * (c + Vector3(s * (w * 1.6 + cos(a) * w * 1.7), sin(a) * w * 1.7 + w * 0.6, 0)))
				radii.append(0.0012)
			pts.append(b * Vector3(0, length * 0.56, z))
			radii.append(0.0012)
			PG.rod(st, pts, radii, col, 4)
	else:
		# liten ögla
		for k in 8:
			var a0 := TAU * float(k) / 8.0
			var a1 := TAU * float(k + 1) / 8.0
			var c2 := Vector3(0, length * 0.7, z)
			PG.rod(st, [b * (c2 + Vector3(cos(a0), sin(a0), 0) * w * 2.0), b * (c2 + Vector3(cos(a1), sin(a1), 0) * w * 2.0)], [0.001, 0.001], col, 4)


static func _build(v: int, cond: float, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var body := parts.get_st("body")
	var gilt := parts.get_st("gilt")
	var white := Color.WHITE
	var paint := Color(0.84, 0.83, 0.78) if v == 0 else Color(0.25, 0.15, 0.09)
	var dark := paint.darkened(0.12)
	# sockel: låg, profilerad, lite bredare än buken, med ett utskuret "kjolparti" fram
	var rings: Array = []
	for pr: Array in [[0.0, 0.285, 0.175], [0.04, 0.285, 0.175], [0.05, 0.275, 0.165], [0.1, 0.272, 0.162], [0.11, 0.28, 0.17], [0.13, 0.28, 0.17]]:
		rings.append(PG.ring(float(pr[0]), float(pr[1]), BACK - 0.012, float(pr[2]), 8.0, 40))
	PG.stack(body, rings, dark)
	# kroppen: buk, midja, skuldror
	rings = []
	for pr: Array in BODY:
		rings.append(PG.ring(float(pr[0]), float(pr[1]), BACK, float(pr[2]), float(pr[3]), 40))
	PG.stack(body, rings, paint)
	# huvudet: rakt, med lister nertill och upptill
	rings = []
	for pr: Array in [[1.405, 0.26, 0.122], [1.43, 0.262, 0.124], [1.44, 0.25, 0.115], [1.82, 0.25, 0.115], [1.83, 0.265, 0.128],
			[1.85, 0.272, 0.134], [1.865, 0.282, 0.14], [1.88, 0.282, 0.14]]:
		rings.append(PG.ring(float(pr[0]), float(pr[1]), BACK, float(pr[2]), 7.0, 40))
	PG.stack(body, rings, paint)
	# huvudets valv: en båge över tavlan (huvudets topp rundad bakom kronan)
	var arch: Array = []
	for pr: Array in [[1.88, 0.24], [1.92, 0.225], [1.96, 0.19], [1.99, 0.13], [2.005, 0.06], [2.01, 0.01]]:
		arch.append(PG.ring(float(pr[0]), float(pr[1]), BACK + 0.02, 0.08, 7.0, 40))
	PG.stack(body, arch, paint, false, true)
	var gold := white
	# mässingsringen kring tavlan, och en förgylld lagerkrans utanför
	var hz := 0.115
	PG.oval_ring(gilt, Vector3(0, DIAL_Y, hz + 0.012), Vector3.RIGHT, Vector3.UP, DIAL_R + 0.008, DIAL_R + 0.008, 0.011, gold, 40, 8)
	PG.oval_ring(gilt, Vector3(0, DIAL_Y, hz + 0.004), Vector3.RIGHT, Vector3.UP, DIAL_R + 0.026, DIAL_R + 0.026, 0.006, gold, 40, 6)
	for k in 28:
		var a := TAU * float(k) / 28.0
		var rd := Vector3(cos(a), sin(a), 0)
		var tg := Vector3(-sin(a), cos(a), 0)
		PG.leaf(gilt, Vector3(0, DIAL_Y, hz + 0.006) + rd * (DIAL_R + 0.03), tg, rd, 0.032, 0.016, 0.006, gold)
	# hörnens voluter i huvudet (spandrillar): C-voluter som rullar in mot hörnen
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var o := Vector3(sx * 0.19, DIAL_Y + sy * 0.15, hz + 0.004)
			PG.scroll(gilt, o, Vector3(sx, 0, 0), Vector3(0, sy, 0), PI * 1.1, PI * 2.6, 0.045, 0.012, 0.0065, 0.0035, gold)
			PG.leaf(gilt, o + Vector3(-sx * 0.04, -sy * 0.02, 0), Vector3(-sx, sy * 0.3, 0).normalized(), Vector3(0, 1, 0), 0.05, 0.02, 0.006, gold)
	# kronan: två stora S-voluter som stiger mot mitten, en vas med låga och blad emellan
	var cz := 0.09
	for sx: float in [-1.0, 1.0]:
		PG.scroll(gilt, Vector3(sx * 0.17, 1.93, cz), Vector3(sx, 0, 0), Vector3(0, 1, 0), -PI * 0.5, PI * 1.2, 0.07, 0.025, 0.012, 0.005, gold, 18, 7)
		PG.scroll(gilt, Vector3(sx * 0.07, 2.04, cz), Vector3(-sx, 0, 0), Vector3(0, 1, 0), PI * 0.2, PI * 1.9, 0.055, 0.018, 0.01, 0.004, gold, 16, 7)
		for k in 5:
			var t := float(k) / 4.0
			var base := Vector3(sx * lerpf(0.25, 0.1, t), 1.9 + t * 0.12, cz + 0.01)
			PG.leaf(gilt, base, Vector3(-sx * 0.5, 1.0, 0).normalized(), Vector3(1, 0, 0), 0.05, 0.036, 0.01, gold)
		# små hörnurnor på listen
		PG.lathe(gilt, [[1.88, 0.018], [1.895, 0.024], [1.91, 0.012], [1.935, 0.026], [1.96, 0.02], [1.975, 0.006], [1.985, 0.001]], gold, sx * 0.25, 0.08, 12)
	# vasen i mitten med en låga
	PG.lathe(gilt, [[1.99, 0.03], [2.01, 0.036], [2.05, 0.03], [2.09, 0.042], [2.12, 0.03], [2.14, 0.018], [2.15, 0.026], [2.16, 0.012]], gold, 0.0, cz, 14)
	for k in 7:
		var a := lerpf(-1.0, 1.0, float(k) / 6.0)
		PG.leaf(gilt, Vector3(0, 2.16, cz), Vector3(sin(a) * 0.6, 1.0, 0.1).normalized(), Vector3(cos(a), -sin(a) * 0.6, 0).normalized(), 0.07 - absf(a) * 0.02, 0.022, 0.007, gold)
	# förgylld list längs valvets framkant och stora akantusblad som reser sig bakom vasen
	var ap: Array = []
	var ar: Array = []
	for pr: Array in [[1.88, 0.24], [1.92, 0.225], [1.96, 0.19], [1.99, 0.13], [2.005, 0.06], [2.01, 0.0], [2.005, -0.06], [1.99, -0.13], [1.96, -0.19], [1.92, -0.225], [1.88, -0.24]]:
		ap.append(Vector3(float(pr[1]), float(pr[0]), 0.082))
		ar.append(0.007)
	PG.rod(gilt, ap, ar, gold, 6)
	for k in 5:
		var a := lerpf(-0.9, 0.9, float(k) / 4.0)
		var d := Vector3(sin(a), cos(a), 0.0)
		PG.leaf(gilt, Vector3(0, 1.99, cz + 0.005), d, Vector3(cos(a), -sin(a), 0.0), 0.1 - absf(a) * 0.03, 0.06, 0.012, gold)
		PG.leaf(gilt, Vector3(0, 1.99, cz + 0.012) + d * 0.06, (d + Vector3(sign(a) * 0.5, 0.0, 0.0)).normalized(), Vector3(cos(a), -sin(a), 0.0), 0.05, 0.03, 0.008, gold)
	# midjan: en hängande lövgirland ner mot pendelfönstret och en ram kring fönstret
	var wz := _front_z(WIN_Y)
	PG.oval_ring(gilt, Vector3(0, WIN_Y, wz + 0.006), Vector3.RIGHT, Vector3.UP, WIN_HALF.x + 0.006, WIN_HALF.y + 0.006, 0.0075, gold, 32, 7)
	# en hängande girland: stjälk med parvisa blad och klockblommor, smalnar mot fönstret
	var gy0 := 1.37
	var gy1 := WIN_Y + WIN_HALF.y + 0.035
	var stem: Array = []
	var srad: Array = []
	for k in 9:
		var y := lerpf(gy0, gy1, float(k) / 8.0)
		stem.append(Vector3(sin(float(k) * 1.3) * 0.004, y, _front_z(y) + 0.004))
		srad.append(0.0035)
	PG.rod(gilt, stem, srad, gold, 5)
	for k in 5:
		var t := (float(k) + 0.5) / 5.0
		var y := lerpf(gy0, gy1, t)
		var z := _front_z(y) + 0.005
		var sz := lerpf(1.0, 0.6, t)
		# klockblommor (husk): en droppe med en knopp ovanför, och små runda blad åt sidorna
		PG.lathe(gilt, [[y - 0.026 * sz, 0.001], [y - 0.022 * sz, 0.008 * sz], [y - 0.012 * sz, 0.011 * sz], [y - 0.004 * sz, 0.008 * sz], [y, 0.003]], gold, 0.0, z + 0.006, 10)
		PG.blob(gilt, Vector3(0, y + 0.006, z + 0.006), 0.005 * sz + 0.002, gold)
		for sx: float in [-1.0, 1.0]:
			PG.blob(gilt, Vector3(sx * 0.012 * sz, y - 0.008 * sz, z + 0.002), 0.006 * sz, gold)
	PG.blob(gilt, Vector3(0, WIN_Y + WIN_HALF.y + 0.022, wz + 0.01), 0.012, gold)
	PG.blob(gilt, Vector3(0, WIN_Y - WIN_HALF.y - 0.02, wz + 0.01), 0.01, gold)
	# buken: en rokokokartusch (två C-voluter med ett snäckskal emellan) på framsidan
	var by := 0.33
	var bz := _front_z(by) + 0.006
	for sx: float in [-1.0, 1.0]:
		PG.scroll(gilt, Vector3(sx * 0.08, by, bz), Vector3(sx, 0, 0), Vector3(0, 1, 0), -PI * 0.4, PI * 1.5, 0.08, 0.02, 0.009, 0.004, gold, 18, 6)
		PG.scroll(gilt, Vector3(sx * 0.12, by - 0.11, bz - 0.006), Vector3(-sx, 0, 0), Vector3(0, -1, 0), 0.0, PI * 1.6, 0.045, 0.014, 0.007, 0.003, gold, 12, 6)
		for k in 3:
			PG.leaf(gilt, Vector3(sx * (0.15 + float(k) * 0.02), by + 0.06 - float(k) * 0.05, bz - 0.004), Vector3(sx, 0.4 - float(k) * 0.5, 0).normalized(), Vector3(0, 1, 0), 0.055, 0.024, 0.007, gold)
	# snäckskalet: solfjäder av räfflor
	for k in 9:
		var a := lerpf(-1.1, 1.1, float(k) / 8.0)
		var d := Vector3(sin(a), cos(a), 0)
		PG.rod(gilt, [Vector3(0, by - 0.04, bz), Vector3(0, by - 0.04, bz + 0.004) + d * 0.075], [0.006, 0.004], gold, 5)
	# kanten på sockeln och huvudlisten får en förgylld pärlstav
	for k in 25:
		var x := lerpf(-0.24, 0.24, float(k) / 24.0)
		PG.blob(gilt, Vector3(x, 1.85, 0.14), 0.0055, gold)
	var mesh := ArrayMesh.new()
	var gcol: Array = [0.8, 0.62, 0.3] if v == 0 else [0.62, 0.47, 0.22]
	parts.commit(mesh, {"body": PG.painted_mat(style, v == 1, 0.25 + cond * 0.5), "gilt": Wear.material(style, "brass", gcol, cond * 0.8)})
	return mesh
