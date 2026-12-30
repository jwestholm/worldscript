extends RefCounted
## Plankdörr: lodräta plankor (var och en en egen låda, så att de går sönder och faller ur en och en) på två
## tvärslåar. Lokalt: origo på golvet mitt i öppningen, dörren i planet z = 0, bredd längs x.
## Variant 1 saknar två plankor och variant 2 har bara tre kvar: där ser man (och skjuter) igenom.
const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const H := 1.98
const PLANK := 0.115


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 2)
	var w := clampf(float(p.get("w", 0.9)), 0.6, 1.6)
	var mesh: ArrayMesh = style.cached("plank_door:%d:%.2f" % [v, w], func() -> ArrayMesh: return _build(v, w, style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _build(v: int, w: float, style: Object) -> ArrayMesh:
	var m := ArrayMesh.new()
	var n := int(floor((w - 0.02) / PLANK))
	var x0 := -float(n) * PLANK * 0.5 + PLANK * 0.5
	var gone: Array = [[], [2, 3], [0, 2, 3, 5, 6]][v]
	var st := Geo.begin()
	for i: int in n:
		if i in gone or (v == 2 and i >= 7):
			continue
		# plankorna är olika långa (ruttna nedtill) och lite skeva; mörkt, nött trä
		var hh := H - 0.03 * float((i * 7) % 3)
		var lo := 0.02 + 0.05 * float((i * 5) % 4 == 0)
		var c := Color(0.36, 0.27, 0.19).lerp(Color(0.25, 0.19, 0.13), float((i * 3) % 4) / 3.0)
		var b := Basis(Vector3.FORWARD, deg_to_rad(0.6 * float((i * 11) % 5 - 2)))
		# två bitar per planka (lagad dörr, skarven vid nedre slån): motorn låter delar över 1,4 m vara väggar som
		# aldrig går sönder, och halvorna faller ur var för sig
		var cut := 0.98 + 0.06 * float((i * 13) % 3)
		for yy: Vector2 in [Vector2(lo, cut - 0.004), Vector2(cut + 0.004, hh)]:
			Geo.box(st, Vector3(x0 + i * PLANK, (yy.x + yy.y) * 0.5, 0), Vector3(PLANK * 0.5 - 0.004, (yy.y - yy.x) * 0.5, 0.011), c, b)
	Geo.commit(st, m, style.aged_mat("prop", 0.85), "wood")
	# tvärslåarna (på baksidan, -z): bär plankorna; en är knäckt i variant 2
	var sb := Geo.begin()
	for y: float in [0.42, 1.0, 1.55]:
		if v == 2 and y > 1.2:
			Geo.box(sb, Vector3(-w * 0.25, y, -0.03), Vector3(w * 0.22, 0.05, 0.016), Color(0.3, 0.23, 0.16), Basis(Vector3.FORWARD, 0.12))
			continue
		Geo.box(sb, Vector3(0, y, -0.03), Vector3(w * 0.5 - 0.03, 0.05, 0.016), Color(0.3, 0.23, 0.16))
	Geo.commit(sb, m, style.aged_mat("prop", 0.85), "board")
	return m
