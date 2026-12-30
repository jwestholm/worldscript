extends RefCounted
## Skyltdocka i en klädbutik (lokalt: +z framåt, origo på golvet mitt under foten). Slät vit eller grå plast,
## ansiktslös, på en glasfot med stång; huvud och armar sitter löst och lossnar när de träffas. Kläder (tröja,
## byxor) i en egen färg. Variant 0: står rak med armarna längs sidan, 1: ena handen på höften, 2: utan huvud,
## 3: omkullvält på golvet.
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")

const CLOTH := [[0.55, 0.12, 0.14], [0.15, 0.2, 0.32], [0.75, 0.72, 0.65], [0.12, 0.12, 0.12]]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 3)
	var c := absi(hash(String(e.get("id", "")))) % CLOTH.size()
	var grey := bool(p.get("grey", false))
	return Prop.instance_aged(e, style, "mannequin:%d:%d:%s" % [v, c, grey], func() -> ArrayMesh: return _build(v, c, grey, style))


static func _build(v: int, c: int, grey: bool, style: Object) -> ArrayMesh:
	var body := Geo.begin()
	var head := Geo.begin()
	var arms := Geo.begin()
	var cloth := Geo.begin()
	var base := Geo.begin()
	var W := Color.WHITE
	var parts: Array = []
	# kroppen i stående: [yta, a, b, radie]
	var hip := 0.95
	var sh := 1.42
	parts.append([cloth, Vector3(-0.09, 0.06, 0), Vector3(-0.09, hip, 0), 0.065]) # ben (byxor)
	parts.append([cloth, Vector3(0.09, 0.06, 0), Vector3(0.09, hip, 0), 0.065])
	parts.append([cloth, Vector3(0, hip - 0.02, 0), Vector3(0, sh - 0.02, 0), 0.15]) # bål (tröja)
	parts.append([body, Vector3(0, sh - 0.02, 0), Vector3(0, sh + 0.1, 0), 0.05]) # hals
	var ra := Vector3(0.21, sh - 0.62, 0.02)
	var la := Vector3(-0.21, sh - 0.62, 0.02)
	if v == 1:
		ra = Vector3(0.34, sh - 0.35, 0.02)
	parts.append([arms, Vector3(0.2, sh - 0.04, 0), ra, 0.04])
	parts.append([arms, Vector3(-0.2, sh - 0.04, 0), la, 0.04])
	if v == 1:
		parts.append([arms, ra, Vector3(0.14, hip + 0.02, 0.04), 0.035])
	var hd := Vector3(0, sh + 0.22, 0.01)
	var xf := Transform3D()
	if v == 3:
		# omkullvält: liggande på sidan, foten åt -x
		xf = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, 0.4), Vector3(0.75, 0.14, 0))
	for pt: Array in parts:
		Geo.cylinder(pt[0], xf * (pt[1] as Vector3), xf * (pt[2] as Vector3), pt[3], 8, W)
	# axlar och höfter (mjuka block), skor
	Geo.box(cloth, xf * Vector3(0, sh - 0.05, 0), Vector3(0.21, 0.06, 0.1), W, xf.basis)
	Geo.box(cloth, xf * Vector3(0, hip, 0), Vector3(0.17, 0.08, 0.1), W, xf.basis)
	if v != 2:
		Geo.box(head, xf * hd, Vector3(0.085, 0.115, 0.1), W, xf.basis)
		Geo.box(head, xf * (hd + Vector3(0, -0.02, 0.06)), Vector3(0.06, 0.08, 0.06), W, xf.basis)
	if v != 3:
		Geo.cylinder(base, Vector3(0, 0.0, -0.1), Vector3(0, 0.02, -0.1), 0.2, 12, W)
		Geo.cylinder(base, Vector3(0, 0.02, -0.1), Vector3(0, hip - 0.1, -0.1), 0.012, 6, W)
		Geo.box(base, Vector3(0, hip - 0.1, -0.06), Vector3(0.02, 0.02, 0.05), W)
	var plast := [0.62, 0.62, 0.6] if grey else [0.86, 0.85, 0.82]
	var mesh := ArrayMesh.new()
	Geo.commit(body, mesh, Wear.material(style, "plastic", plast, 0.5), "plastic_body")
	Geo.commit(head, mesh, Wear.material(style, "plastic", plast, 0.5), "plastic_head")
	Geo.commit(arms, mesh, Wear.material(style, "plastic", plast, 0.5), "plastic_arms")
	Geo.commit(cloth, mesh, Wear.material(style, "paint", CLOTH[c], 0.6), "cloth_clothes")
	Geo.commit(base, mesh, Wear.material(style, "chrome", [0.5, 0.5, 0.5], 0.5), "metal_stand")
	return mesh
