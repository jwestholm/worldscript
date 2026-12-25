extends RefCounted
## Värmepanna av gjutjärn (lokalt: -z mot väggen, +z ut i rummet, origo på golvet mitt under pannan).
## Sektionspanna: gjutna skivor i rad bakåt med fogar emellan och ribbor på sidorna, välvd topp, frontplåt med
## eldstadslucka (egen nod "Hatch" på gångjärnet, så att den kan öppnas) och asklucka. Manometer och termometer
## överst, rökrör bakifrån upp och in i muren, framledning med trasig isolering, returrör nere. Tegelsockel,
## kolstybb och aska framför. Inne i eldstaden: mörker, och ljuset "Glow" (släckt) som händelsen kan tända.
## Variant 0 = svart kaminfärg, 1 = grönmålad. params.condition = slitage (1 = mest slitet).
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Rng = preload("res://engine/core/rng.gd")

const HW := 0.5 # halva bredden
const Z0 := -0.72 # bakkant
const Z1 := 0.74 # framkant (frontplåten)
const TOP := 1.3
const FIRE := Rect2(-0.22, 0.64, 0.44, 0.34) # eldstadsluckan i frontplanet (x, y, b, h)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var cond := snappedf(clampf(float(p.get("condition", 0.95)), 0.0, 1.0), 0.1)
	var root := Prop.instance_aged(e, style, "boiler:%d:%.1f" % [v, cond], func() -> ArrayMesh: return _build(v, cond, style))
	# luckan på sitt gångjärn (vänster kant), stängd; händelsen vrider pivoten
	var pivot := Node3D.new()
	pivot.name = "Hatch"
	pivot.position = Vector3(FIRE.position.x, 0, Z1 + 0.035)
	var hm := MeshInstance3D.new()
	hm.mesh = style.cached("boiler_hatch:%d:%.1f" % [v, cond], func() -> ArrayMesh: return _hatch(v, cond, style))
	pivot.add_child(hm)
	root.add_child(pivot)
	root.set_meta("hatch_open", -1.35)
	root.set_meta("hatch_hand", {"lip": [0.03, FIRE.position.y, Z1 + 0.01], "dir": [0.0, 1.0], "t": 2.6, "hold": 1.8})
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(1.0, 0.33, 0.08)
	glow.light_energy = 0.0
	glow.omni_range = 1.3
	glow.omni_attenuation = 1.6
	glow.shadow_enabled = true # bara genom luckan, inte genom pannan
	glow.visible = false # tänds av händelsen
	glow.position = Vector3(0, FIRE.position.y + 0.08, Z1 - 0.2) # i eldstaden, nere vid rosten
	root.add_child(glow)
	Wear.seed_node(hm, String(e.get("id", "")))
	return root


static func _paint(v: int) -> Color:
	return Color(0.11, 0.105, 0.1) if v == 0 else Color(0.2, 0.26, 0.22)


static func _build(v: int, cond: float, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(4021 + v * 17)
	var body := Geo.begin()
	var iron := Geo.begin()
	var brass := Geo.begin()
	var wrap := Geo.begin()
	var brick := Geo.begin()
	var soot := Geo.begin()
	var W := Color.WHITE
	# ---- tegelsockeln, putsad och sliten
	Geo.box(brick, Vector3(0, 0.08, 0.0), Vector3(HW + 0.1, 0.08, (Z1 - Z0) * 0.5 + 0.08), W, Basis(), 1.0)
	# ---- sektionerna: gjutna skivor med fogar, ribbor på sidorna, välvd topp i tre steg
	var n := 9
	var pitch := (Z1 - 0.06 - Z0) / n
	Geo.box(soot, Vector3(0, (0.16 + TOP) * 0.5, (Z0 + Z1 - 0.06) * 0.5), Vector3(HW - 0.03, (TOP - 0.16) * 0.5, (Z1 - 0.06 - Z0) * 0.5), W) # mörkt i fogarna
	for i in n:
		var zc := Z0 + pitch * (i + 0.5)
		var hz := pitch * 0.5 - 0.008
		Geo.box(body, Vector3(0, (0.16 + TOP) * 0.5, zc), Vector3(HW, (TOP - 0.16) * 0.5, hz), W, Basis(), 1.0)
		Geo.box(body, Vector3(0, TOP + 0.05, zc), Vector3(HW - 0.06, 0.05, hz), W, Basis(), 1.0)
		Geo.box(body, Vector3(0, TOP + 0.13, zc), Vector3(HW - 0.17, 0.04, hz), W, Basis(), 1.0)
		Geo.box(body, Vector3(0, TOP + 0.185, zc), Vector3(HW - 0.29, 0.02, hz), W, Basis(), 1.0)
		# ribbor och gjutna kanter på sidorna
		for sx in [-1.0, 1.0]:
			Geo.box(body, Vector3(sx * (HW + 0.012), (0.2 + TOP) * 0.5, zc), Vector3(0.012, (TOP - 0.24) * 0.5, 0.012), W)
			Geo.box(body, Vector3(sx * (HW + 0.008), TOP - 0.04, zc), Vector3(0.01, 0.02, hz * 0.9), W)
		# sammanhållande bultar genom navet uppe och nere (syns som knoppar på sidan)
		for y in [0.32, TOP - 0.12]:
			Geo.cylinder(iron, Vector3(-HW - 0.03, y, zc), Vector3(-HW - 0.005, y, zc), 0.018, 6, W)
	# genomgående dragstänger med muttrar längs sidorna
	for sx in [-1.0, 1.0]:
		for y in [0.3, TOP - 0.1]:
			Geo.cylinder(iron, Vector3(sx * (HW + 0.03), y, Z0 - 0.02), Vector3(sx * (HW + 0.03), y, Z1 + 0.02), 0.009, 6, W, false)
			for z in [Z0 - 0.02, Z1 + 0.02]:
				Geo.box(iron, Vector3(sx * (HW + 0.03), y, z), Vector3(0.02, 0.02, 0.012), W)
	# ---- frontplåten med ramar och gjutet namn
	var fc := FIRE.get_center()
	# frontplåten runt eldstadsöppningen (fyra bitar, så att man ser in när luckan står öppen)
	var py0 := 0.16
	var py1 := TOP + 0.1
	Geo.box(body, Vector3(0, (py0 + FIRE.position.y) * 0.5, Z1 - 0.01), Vector3(HW + 0.02, (FIRE.position.y - py0) * 0.5, 0.025), W, Basis(), 1.0)
	Geo.box(body, Vector3(0, (FIRE.end.y + py1) * 0.5, Z1 - 0.01), Vector3(HW + 0.02, (py1 - FIRE.end.y) * 0.5, 0.025), W, Basis(), 1.0)
	var sw := (HW + 0.02 - FIRE.size.x * 0.5) * 0.5
	for sx in [-1.0, 1.0]:
		Geo.box(body, Vector3(sx * (FIRE.size.x * 0.5 + sw), fc.y, Z1 - 0.01), Vector3(sw, FIRE.size.y * 0.5, 0.025), W, Basis(), 1.0)
	# eldstaden: sotig nisch (bak, sidor, tak) med roster i botten och kolrester på
	var dz := 0.38
	var zb := Z1 - dz
	Geo.box(soot, Vector3(fc.x, fc.y, zb - 0.01), Vector3(FIRE.size.x * 0.5 + 0.03, FIRE.size.y * 0.5 + 0.03, 0.01), W)
	for sx in [-1.0, 1.0]:
		Geo.box(soot, Vector3(fc.x + sx * (FIRE.size.x * 0.5 + 0.01), fc.y, Z1 - dz * 0.5), Vector3(0.01, FIRE.size.y * 0.5 + 0.03, dz * 0.5), W)
	Geo.box(soot, Vector3(fc.x, FIRE.end.y + 0.01, Z1 - dz * 0.5), Vector3(FIRE.size.x * 0.5 + 0.03, 0.01, dz * 0.5), W)
	Geo.box(soot, Vector3(fc.x, FIRE.position.y - 0.03, Z1 - dz * 0.5), Vector3(FIRE.size.x * 0.5 + 0.03, 0.01, dz * 0.5), W)
	for k in 7:
		var gxk := fc.x - FIRE.size.x * 0.5 + 0.03 + k * (FIRE.size.x - 0.06) / 6.0
		Geo.box(iron, Vector3(gxk, FIRE.position.y - 0.005, Z1 - dz * 0.5), Vector3(0.008, 0.008, dz * 0.48), W)
	var ember := func(_p: Vector3) -> Color: return Color(1, 1, 1)
	for k in 14:
		Geo.blob(soot, Vector3(fc.x + rs.rng(-0.18, 0.18), FIRE.position.y + 0.012, Z1 - rs.rng(0.05, dz - 0.04)), rs.rng(0.015, 0.035), 0.55, rs, ember, 0.0, 3, 5, 0.35)
	# eldstadsöppningen: ram runt (luckan är egen nod), mörker innanför
	var fr := 0.035
	Geo.box(iron, Vector3(fc.x, FIRE.end.y + fr * 0.5, Z1 + 0.02), Vector3(FIRE.size.x * 0.5 + fr, fr * 0.5, 0.02), W)
	Geo.box(iron, Vector3(fc.x, FIRE.position.y - fr * 0.5, Z1 + 0.02), Vector3(FIRE.size.x * 0.5 + fr, fr * 0.5, 0.02), W)
	for sx in [-1.0, 1.0]:
		Geo.box(iron, Vector3(fc.x + sx * (FIRE.size.x * 0.5 + fr * 0.5), fc.y, Z1 + 0.02), Vector3(fr * 0.5, FIRE.size.y * 0.5, 0.02), W)
	# gångjärnen till vänster
	for hy in [FIRE.position.y + 0.06, FIRE.end.y - 0.06]:
		Geo.cylinder(iron, Vector3(FIRE.position.x - 0.012, hy - 0.035, Z1 + 0.035), Vector3(FIRE.position.x - 0.012, hy + 0.035, Z1 + 0.035), 0.013, 8, W)
	# askluckan nere: stängd, med skjutspjäll
	var ac := Vector2(0.0, 0.33)
	Geo.box(iron, Vector3(ac.x, ac.y, Z1 + 0.025), Vector3(0.21, 0.1, 0.018), W, Basis(), 1.0)
	Geo.box(iron, Vector3(ac.x, ac.y, Z1 + 0.046), Vector3(0.1, 0.03, 0.006), W)
	for k in 5:
		Geo.box(soot, Vector3(ac.x - 0.06 + k * 0.03, ac.y, Z1 + 0.051), Vector3(0.007, 0.022, 0.002), W)
	Geo.cylinder(iron, Vector3(0.15, ac.y, Z1 + 0.045), Vector3(0.15, ac.y, Z1 + 0.085), 0.008, 6, W)
	# gjuten namnskylt i mässing mellan luckorna
	Geo.box(brass, Vector3(0, 0.52, Z1 + 0.018), Vector3(0.12, 0.025, 0.004), W, Basis(), 1.0)
	# ---- manometer och termometer överst fram
	var gx := 0.24
	Geo.cylinder(iron, Vector3(gx, TOP + 0.12, Z1 - 0.12), Vector3(gx, TOP + 0.36, Z1 - 0.12), 0.012, 6, W, false)
	Geo.cylinder(iron, Vector3(gx, TOP + 0.36, Z1 - 0.12), Vector3(gx, TOP + 0.36, Z1 - 0.06), 0.012, 6, W, false)
	Geo.cylinder(brass, Vector3(gx, TOP + 0.36, Z1 - 0.06), Vector3(gx, TOP + 0.36, Z1 - 0.025), 0.075, 18, W)
	Geo.cylinder(wrap, Vector3(gx, TOP + 0.36, Z1 - 0.026), Vector3(gx, TOP + 0.36, Z1 - 0.02), 0.064, 18, W) # urtavlan
	var nb := Basis(Vector3(0, 0, 1), rs.rng(-2.2, -0.6)) # visaren ligger på noll sedan länge
	Geo.box(soot, Vector3(gx, TOP + 0.36, Z1 - 0.017) + nb * Vector3(0, 0.022, 0), Vector3(0.003, 0.026, 0.002), W, nb)
	for k in 9:
		var a := -2.3 + k * (4.6 / 8.0)
		var tb := Basis(Vector3(0, 0, 1), a)
		Geo.box(soot, Vector3(gx, TOP + 0.36, Z1 - 0.018) + tb * Vector3(0, 0.052, 0), Vector3(0.0015, 0.007, 0.001), W, tb)
	# termometern: mässingsrör med glasstrimma
	var tx := -0.26
	Geo.cylinder(brass, Vector3(tx, TOP + 0.1, Z1 - 0.1), Vector3(tx, TOP + 0.34, Z1 - 0.1), 0.016, 8, W)
	Geo.box(wrap, Vector3(tx, TOP + 0.23, Z1 - 0.084), Vector3(0.005, 0.09, 0.002), W)
	# säkerhetsventil med hävarm och vikt
	Geo.cylinder(brass, Vector3(0.0, TOP + 0.19, -0.1), Vector3(0.0, TOP + 0.3, -0.1), 0.03, 10, W)
	Geo.box(iron, Vector3(0.12, TOP + 0.31, -0.1), Vector3(0.14, 0.007, 0.008), W)
	Geo.cylinder(iron, Vector3(0.24, TOP + 0.27, -0.1), Vector3(0.24, TOP + 0.34, -0.1), 0.03, 10, W)
	# ---- rökröret bakifrån: upp, en böj och in i muren
	var fz := Z0 + 0.18
	var fy := TOP + 0.55
	Geo.cylinder(body, Vector3(0, TOP + 0.1, fz), Vector3(0, fy, fz), 0.15, 14, W)
	Geo.cylinder(iron, Vector3(0, TOP + 0.3, fz), Vector3(0, TOP + 0.33, fz), 0.162, 14, W, false) # rensluckans fläns
	Geo.cylinder(body, Vector3(0, fy - 0.12, fz), Vector3(0, fy + 0.02, fz - 0.14), 0.15, 14, W)
	Geo.cylinder(body, Vector3(0, fy + 0.02, fz - 0.14), Vector3(0, fy + 0.02, Z0 - 0.3), 0.15, 14, W, false)
	Geo.cylinder(iron, Vector3(0, fy + 0.02, Z0 - 0.17), Vector3(0, fy + 0.02, Z0 - 0.2), 0.17, 14, W, false) # murkragen
	# ---- framledningen: upp ur toppen till taket, isolerad med lindning som gått sönder
	var px := HW - 0.12
	var pz := -0.25
	Geo.cylinder(iron, Vector3(px, TOP + 0.18, pz), Vector3(px, 2.9, pz), 0.04, 8, W, false)
	var y := TOP + 0.32
	while y < 2.85:
		var ln := rs.rng(0.12, 0.38)
		if rs.f() > 0.28: # bitar har fallit av
			var r := 0.068 + rs.rng(-0.006, 0.01)
			Geo.cylinder(wrap, Vector3(px, y, pz), Vector3(px, minf(y + ln, 2.88), pz), r, 9, W)
			# trasiga kanter: fransar av lindningen
			if rs.f() < 0.5:
				for k in 4:
					var ang := rs.f() * TAU
					var o := Vector3(cos(ang), 0, sin(ang)) * r
					Geo.box(wrap, Vector3(px, y, pz) + o + Vector3(0, -0.02, 0), Vector3(0.012, 0.03, 0.004), W, Basis(Vector3.UP, ang))
		y += ln + rs.rng(0.0, 0.06)
	# avstängningsventil med ratt på framledningen
	Geo.cylinder(brass, Vector3(px, TOP + 0.22, pz - 0.05), Vector3(px, TOP + 0.22, pz + 0.05), 0.05, 10, W)
	Geo.cylinder(iron, Vector3(px, TOP + 0.22, pz + 0.05), Vector3(px, TOP + 0.22, pz + 0.13), 0.008, 6, W, false)
	Geo.cylinder(iron, Vector3(px, TOP + 0.22, pz + 0.13), Vector3(px, TOP + 0.22, pz + 0.145), 0.07, 12, W)
	# returen nere på sidan, in i väggen
	Geo.cylinder(iron, Vector3(HW + 0.02, 0.3, -0.35), Vector3(HW + 0.16, 0.3, -0.35), 0.04, 8, W, false)
	Geo.cylinder(iron, Vector3(HW + 0.16, 0.3, -0.35), Vector3(HW + 0.16, 0.3, Z0 - 0.25), 0.04, 8, W, false)
	# ---- kolstybb, slagg och aska på golvet framför luckorna
	var coal := func(_p: Vector3) -> Color: return Color(1, 1, 1)
	for k in 26:
		var cpos := Vector3(rs.rng(-0.5, 0.55), 0.0, Z1 + rs.rng(0.12, 0.75))
		Geo.blob(soot, cpos + Vector3(0, 0.012, 0), rs.rng(0.012, 0.035), 0.6, rs, coal, 0.0, 3, 5, 0.35)
	Geo.blob(soot, Vector3(-0.05, 0.0, Z1 + 0.3), 0.32, 0.03, rs, coal, 0.0, 3, 8, 0.25) # askfläcken
	var mesh := ArrayMesh.new()
	Geo.commit(body, mesh, Wear.material(style, "cast_paint", _col(_paint(v)), cond, Vector3(0, TOP, Z1)), "body")
	Geo.commit(iron, mesh, Wear.material(style, "iron", [0.2, 0.18, 0.17], cond), "iron")
	Geo.commit(brass, mesh, Wear.material(style, "brass", [0.5, 0.4, 0.22], cond), "brass")
	Geo.commit(wrap, mesh, Wear.material(style, "paint", [0.56, 0.53, 0.47], cond), "wrap")
	Geo.commit(brick, mesh, Wear.material(style, "paint", [0.36, 0.22, 0.16], cond), "brick")
	Geo.commit(soot, mesh, Wear.material(style, "iron", [0.035, 0.032, 0.03], 1.0), "soot")
	return mesh


static func _col(c: Color) -> Array:
	return [c.r, c.g, c.b]


## Eldstadsluckan, lokalt med gångjärnet i origo: gjuten platta med ram, luftspjäll (rosett) och regel.
static func _hatch(v: int, cond: float, style: Object) -> ArrayMesh:
	var body := Geo.begin()
	var iron := Geo.begin()
	var W := Color.WHITE
	var w := FIRE.size.x + 0.02
	var h := FIRE.size.y + 0.02
	var cy := FIRE.get_center().y
	Geo.box(body, Vector3(w * 0.5, cy, 0.0), Vector3(w * 0.5, h * 0.5, 0.016), W, Basis(), 1.0)
	Geo.box(body, Vector3(w * 0.5, cy, 0.018), Vector3(w * 0.5 - 0.03, h * 0.5 - 0.03, 0.004), W)
	# luftspjället: rund rosett med hål
	Geo.cylinder(iron, Vector3(w * 0.5, cy + 0.02, 0.02), Vector3(w * 0.5, cy + 0.02, 0.03), 0.07, 14, W)
	for k in 6:
		var a := k * TAU / 6.0
		Geo.cylinder(body, Vector3(w * 0.5 + cos(a) * 0.04, cy + 0.02 + sin(a) * 0.04, 0.03), Vector3(w * 0.5 + cos(a) * 0.04, cy + 0.02 + sin(a) * 0.04, 0.034), 0.011, 6, W)
	# regeln: handtag med spiralgrepp till höger
	Geo.cylinder(iron, Vector3(w - 0.05, cy, 0.02), Vector3(w - 0.05, cy, 0.06), 0.01, 6, W)
	Geo.cylinder(iron, Vector3(w - 0.05, cy, 0.06), Vector3(w + 0.06, cy, 0.06), 0.011, 6, W)
	Geo.box(iron, Vector3(w + 0.02, cy, 0.0), Vector3(0.035, 0.012, 0.012), W)
	# gångjärnsöglor
	for hy in [FIRE.position.y + 0.06, FIRE.end.y - 0.06]:
		Geo.box(iron, Vector3(0.03, hy, 0.0), Vector3(0.035, 0.018, 0.02), W)
	var mesh := ArrayMesh.new()
	Geo.commit(body, mesh, Wear.material(style, "cast_paint", _col(_paint(v)), cond, Vector3(w * 0.5, cy + h * 0.5, 0)), "body")
	Geo.commit(iron, mesh, Wear.material(style, "iron", [0.2, 0.18, 0.17], cond), "iron")
	return mesh
