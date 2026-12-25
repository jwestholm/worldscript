extends RefCounted
## Plåtskåp (lokalt: -z mot väggen, +z ut i rummet, origo på golvet mitt under skåpet).
## Bockad plåt med falsade kanter, ventilationsgaller (snedställda lameller) upp- och nertill i dörren,
## mässingsbricka med nummer, handtag, hatthylla, klädstång. Variant 0: dörren (egen nod "Door" på gångjärnet
## till vänster) står på glänt, olika mycket; variant 1: dörren är borta, gångjärnen sitter kvar.
## params.condition = slitage (1 = mest slitet): rost nertill, bucklor, flagnad lack.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Rng = preload("res://engine/core/rng.gd")

const HW := 0.3
const D0 := -0.2 # baksidan
const D1 := 0.2 # framkanten
const H := 1.8
const DOOR_W := 0.54
const DOOR_H := 1.66
const DOOR_Y := 0.1


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var cond := snappedf(clampf(float(p.get("condition", 0.85)), 0.0, 1.0), 0.1)
	var root := Prop.instance_aged(e, style, "locker2:%d:%.1f" % [v, cond], func() -> ArrayMesh: return _build(v, cond, style))
	if v == 0:
		var h := absi(hash(String(e.get("id", ""))))
		var pivot := Node3D.new()
		pivot.name = "Door"
		pivot.position = Vector3(-DOOR_W * 0.5 - 0.005, DOOR_Y, D1 + 0.008)
		var dm := MeshInstance3D.new()
		dm.mesh = style.cached("locker2_door:%.1f" % cond, func() -> ArrayMesh: return _door(cond, style))
		pivot.add_child(dm)
		# på glänt: från en springa till halvöppen (vriden utåt, kring gångjärnet)
		pivot.rotation.y = -lerpf(0.06, 1.2, float(h % 1000) / 1000.0)
		root.add_child(pivot)
		root.set_meta("door_open", -1.75)
		Wear.seed_node(dm, String(e.get("id", "")))
	return root


static func _paint() -> Array:
	return [0.4, 0.45, 0.41]


static func _build(v: int, cond: float, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(5331 + v * 13)
	var body := Geo.begin()
	var inside := Geo.begin()
	var metal := Geo.begin()
	var cloth := Geo.begin()
	var W := Color.WHITE
	var t := 0.008 # plåtens tjocklek
	# sidor, tak, botten, rygg
	Geo.box(body, Vector3(-HW + t, H * 0.5, 0), Vector3(t, H * 0.5, (D1 - D0) * 0.5), W)
	Geo.box(body, Vector3(HW - t, H * 0.5, 0), Vector3(t, H * 0.5, (D1 - D0) * 0.5), W)
	Geo.box(body, Vector3(0, H - t, 0), Vector3(HW, t, (D1 - D0) * 0.5), W)
	Geo.box(body, Vector3(0, H * 0.5, D0 + t), Vector3(HW, H * 0.5, t), W)
	# sockel (indragen), botten
	Geo.box(body, Vector3(0, 0.045, 0.01), Vector3(HW - 0.02, 0.045, (D1 - D0) * 0.5 - 0.02), W)
	Geo.box(inside, Vector3(0, DOOR_Y + 0.005, 0), Vector3(HW - 2.0 * t, 0.005, (D1 - D0) * 0.5 - t), W)
	# ramen runt dörröppningen (falsad framkant)
	var fw := 0.025
	Geo.box(body, Vector3(0, H - fw * 0.5 - t, D1 - 0.006), Vector3(HW, fw * 0.5, 0.006), W)
	Geo.box(body, Vector3(0, DOOR_Y - fw * 0.25, D1 - 0.006), Vector3(HW, fw * 0.5, 0.006), W)
	for sx in [-1.0, 1.0]:
		Geo.box(body, Vector3(sx * (HW - fw * 0.5), H * 0.5, D1 - 0.006), Vector3(fw * 0.5, H * 0.5, 0.006), W)
	# taket: en liten list framtill, och skåpnumrets hållare
	Geo.box(body, Vector3(0, H + 0.012, D1 - 0.01), Vector3(HW + 0.004, 0.012, 0.012), W)
	# insidan: mörkare lack på rygg och sidor (en tunn skiva innanför), hatthylla, klädstång med en krok
	Geo.box(inside, Vector3(0, H * 0.5, D0 + 2.0 * t + 0.002), Vector3(HW - 2.0 * t, H * 0.5 - t, 0.002), W)
	for sx in [-1.0, 1.0]:
		Geo.box(inside, Vector3(sx * (HW - 2.0 * t - 0.002), H * 0.5, 0), Vector3(0.002, H * 0.5 - t, (D1 - D0) * 0.5 - t), W)
	Geo.box(body, Vector3(0, 1.42, 0), Vector3(HW - 2.0 * t, 0.006, (D1 - D0) * 0.5 - t), W)
	Geo.cylinder(metal, Vector3(-HW + 0.02, 1.32, 0.0), Vector3(HW - 0.02, 1.32, 0.0), 0.009, 6, W)
	Geo.cylinder(metal, Vector3(0.0, 1.38, D0 + 0.02), Vector3(0.0, 1.38, D0 + 0.06), 0.005, 5, W)
	# en gammal rock på en galge i variant 0 (bakom dörren, i mörkret): hänger snett
	if v == 0:
		var hx := rs.rng(-0.06, 0.06)
		Geo.cylinder(metal, Vector3(hx, 1.32, 0.0), Vector3(hx, 1.27, 0.0), 0.003, 4, W)
		Geo.cylinder(metal, Vector3(hx - 0.19, 1.22, 0.0), Vector3(hx + 0.19, 1.22, 0.0), 0.006, 5, W)
		var tilt := Basis(Vector3.FORWARD, rs.rng(-0.08, 0.08))
		Geo.box(cloth, Vector3(hx, 0.88, 0.0), Vector3(0.2, 0.34, 0.06), W, tilt)
		Geo.box(cloth, Vector3(hx, 1.19, 0.0), Vector3(0.21, 0.04, 0.065), W, tilt)
		for sx in [-1.0, 1.0]:
			Geo.box(cloth, Vector3(hx + sx * 0.17, 0.92, 0.01), Vector3(0.045, 0.3, 0.05), W, tilt * Basis(Vector3.FORWARD, sx * 0.06))
	# gångjärnen (variant 1: dörren borta, gångjärnen kvar med en bit av bladet)
	for gy in [0.35, 1.45]:
		Geo.cylinder(metal, Vector3(-HW + 0.012, DOOR_Y + gy - 0.04, D1 + 0.006), Vector3(-HW + 0.012, DOOR_Y + gy + 0.04, D1 + 0.006), 0.007, 6, W)
		if v == 1:
			Geo.box(body, Vector3(-HW + 0.03, DOOR_Y + gy, D1 + 0.012), Vector3(0.02, 0.035, 0.004), W, Basis(Vector3.UP, rs.rng(0.2, 0.9)))
	if v == 1:
		# skräp i botten: ett par papper och damm
		for k in 3:
			Geo.box(cloth, Vector3(rs.rng(-0.18, 0.18), DOOR_Y + 0.013 + 0.002 * k, rs.rng(-0.1, 0.12)), Vector3(0.1, 0.0015, 0.075), Color(0.75, 0.72, 0.62), Basis(Vector3.UP, rs.rng(0.0, 3.0)))
	var mesh := ArrayMesh.new()
	Geo.commit(body, mesh, Wear.material(style, "paint", _paint(), cond, Vector3(0, 0.0, D1)), "body")
	Geo.commit(inside, mesh, Wear.material(style, "paint", [0.14, 0.15, 0.14], minf(1.0, cond + 0.1)), "inside")
	Geo.commit(metal, mesh, Wear.material(style, "chrome", [0.45, 0.45, 0.44], cond), "metal")
	Geo.commit(cloth, mesh, Wear.material(style, "paint", [0.11, 0.1, 0.09], 1.0), "cloth")
	return mesh


## Dörrbladet (lokalt: gångjärnet vid x = 0, bladet åt +x, framsidan +z): bockad kant, två lamellgaller,
## mässingsbricka med nummer, handtag och hänglåsögla, kortfack. Bucklor gör slitaget (Wear) av.
static func _door(cond: float, style: Object) -> ArrayMesh:
	var plate := Geo.begin()
	var dark := Geo.begin()
	var metal := Geo.begin()
	var brass := Geo.begin()
	var W := Color.WHITE
	var w := DOOR_W
	var h := DOOR_H
	var t := 0.007
	# bladet: framsida och en bockad kant runt om (bladet ser tjockt ut men är plåt)
	Geo.box(plate, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w * 0.5, h * 0.5, t * 0.5), W)
	Geo.box(plate, Vector3(w * 0.5, h - 0.006, -0.012), Vector3(w * 0.5, 0.006, 0.012), W)
	Geo.box(plate, Vector3(w * 0.5, 0.006, -0.012), Vector3(w * 0.5, 0.006, 0.012), W)
	Geo.box(plate, Vector3(w - 0.006, h * 0.5, -0.012), Vector3(0.006, h * 0.5, 0.012), W)
	Geo.box(plate, Vector3(0.006, h * 0.5, -0.012), Vector3(0.006, h * 0.5, 0.012), W)
	# lamellgaller: sex snedställda lameller över en mörk springa, upptill och nertill
	for gy in [h - 0.22, 0.2]:
		Geo.box(dark, Vector3(w * 0.5, gy, t * 0.5 + 0.0005), Vector3(0.15, 0.07, 0.0006), W)
		for k in 6:
			var ly: float = gy - 0.06 + float(k) * 0.024
			Geo.box(plate, Vector3(w * 0.5, ly, t * 0.5 + 0.004), Vector3(0.15, 0.006, 0.0025), W, Basis(Vector3.RIGHT, -0.7))
	# handtag (vridvred) och hänglåsögla på öppningssidan
	var hx := w - 0.055
	Geo.box(metal, Vector3(hx, h * 0.5, t * 0.5 + 0.004), Vector3(0.018, 0.06, 0.004), W)
	Geo.cylinder(metal, Vector3(hx, h * 0.5 + 0.01, t * 0.5 + 0.006), Vector3(hx, h * 0.5 + 0.01, t * 0.5 + 0.03), 0.008, 6, W)
	Geo.box(metal, Vector3(hx - 0.03, h * 0.5 + 0.01, t * 0.5 + 0.03), Vector3(0.035, 0.007, 0.006), W)
	Geo.box(metal, Vector3(hx, h * 0.5 - 0.09, t * 0.5 + 0.012), Vector3(0.004, 0.014, 0.01), W)
	# mässingsbricka med nummer (präglade siffror som mörka streck), och ett tomt kortfack
	Geo.box(brass, Vector3(w * 0.5, h - 0.36, t * 0.5 + 0.002), Vector3(0.045, 0.022, 0.0015), W)
	for k in 2:
		Geo.box(dark, Vector3(w * 0.5 - 0.012 + 0.024 * float(k), h - 0.36, t * 0.5 + 0.0038), Vector3(0.004, 0.012, 0.0004), W)
	Geo.box(metal, Vector3(w * 0.5, h - 0.43, t * 0.5 + 0.002), Vector3(0.05, 0.03, 0.0015), W)
	var mesh := ArrayMesh.new()
	Geo.commit(plate, mesh, Wear.material(style, "paint", _paint(), cond, Vector3(w * 0.5, 0.0, 0.0)), "plate")
	Geo.commit(dark, mesh, Wear.material(style, "paint", [0.03, 0.03, 0.03], 1.0), "dark")
	Geo.commit(metal, mesh, Wear.material(style, "chrome", [0.5, 0.5, 0.49], cond), "metal")
	Geo.commit(brass, mesh, Wear.material(style, "brass", [0.55, 0.43, 0.22], cond), "brass")
	return mesh
