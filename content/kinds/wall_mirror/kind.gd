extends RefCounted
## Hög väggspegel (lokalt: väggen bakom vid z = -0.03, rummet åt +z, origo på golvet mitt under spegeln).
## Glaset i ansiktshöjd, så att den som står framför ser sig själv, och det som står bakom.
## Variant 0: mörk profilerad träram (1912) med krön, hänger på ett snöre från en spik och har slagit sig snett.
## Variant 1: anstaltens spegel, slät stålram, fyra skruvar, sitter rakt.
## Variant 2: orange plastram (1970) med rundade hörn.
## Variant 3: som 0, men nedre delen av glaset har fallit ur: den svarta, fuktfläckiga baksidan syns och en
## skarp kant går snett över. params.condition = slitage (1 = mest slitet).
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Rng = preload("res://engine/core/rng.gd")

const WALL := -0.03
const CY := 1.52 # glasets mitt


static func _size(v: int) -> Vector2:
	match v:
		1:
			return Vector2(0.46, 0.86)
		2:
			return Vector2(0.48, 1.0)
	return Vector2(0.52, 0.98)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var cond := snappedf(clampf(float(p.get("condition", 0.8)), 0.0, 1.0), 0.1)
	var root := Prop.instance_aged(e, style, "wall_mirror:%d:%.1f" % [v, cond], func() -> ArrayMesh: return _build(v, cond, style))
	root.set_meta("wall_fit", false)
	var sz := _size(v)
	var gz := WALL + 0.022
	# glaset; i variant 3 bara den övre delen som sitter kvar
	var glass_h := sz.y if v != 3 else sz.y * 0.58
	var glass_c := CY if v != 3 else CY + (sz.y - glass_h) * 0.5
	Prop.add_reflect(root, {"at": [0, glass_c, gz], "size": [sz.x, glass_h], "kind": "mirror",
		"wear": 0.2 + 0.65 * cond, "strength": 0.92 - 0.2 * cond}, style)
	root.set_meta("mirror_size", Vector2(sz.x, glass_h))
	# träramarna hänger snett på sitt snöre (vriden i väggens plan, runt spiken)
	if v == 0 or v == 3:
		var h := absi(hash(String(e.get("id", ""))))
		var roll := (float(h % 1000) / 1000.0 - 0.5) * 0.09
		var hook := Vector3(0, CY + sz.y * 0.5 + 0.32, 0)
		var xf := Transform3D(Basis(Vector3.FORWARD, roll), Vector3.ZERO)
		xf = Transform3D(Basis(), hook) * xf * Transform3D(Basis(), -hook)
		for c in root.get_children():
			(c as Node3D).transform = xf * (c as Node3D).transform
		# snöret och spiken hänger inte med (spiken sitter i väggen)
		root.add_child(_nail_and_cord(hook, xf, sz, style))
	return root


static func _nail_and_cord(hook: Vector3, xf: Transform3D, sz: Vector2, style: Object) -> MeshInstance3D:
	var st := Geo.begin()
	var W := Color.WHITE
	Geo.cylinder(st, hook + Vector3(0, 0, WALL), hook + Vector3(0, 0.004, WALL + 0.03), 0.004, 5, W)
	var top := CY + sz.y * 0.5 + 0.09
	for sx in [-1.0, 1.0]:
		var eye := xf * Vector3(sx * sz.x * 0.36, top - 0.12, WALL + 0.012)
		var a := hook + Vector3(0, 0, WALL + 0.02)
		var b := eye
		var mid := (a + b) * 0.5
		var dlen := (b - a).length()
		var ang := atan2(b.y - a.y, b.x - a.x)
		Geo.box(st, mid, Vector3(dlen * 0.5, 0.0018, 0.0018), W, Basis(Vector3.FORWARD, -ang))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, Wear.material(style, "iron", [0.16, 0.14, 0.12], 0.9))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


static func _build(v: int, cond: float, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(7717 + v * 31)
	var frame := Geo.begin()
	var back := Geo.begin()
	var metal := Geo.begin()
	var W := Color.WHITE
	var sz := _size(v)
	var hw := sz.x * 0.5
	var hh := sz.y * 0.5
	var fz := WALL + 0.004
	match v:
		0, 3:
			# profilerad träram i tre steg (yttre list, hålkäl, inre list), krön upptill
			var steps := [[0.075, 0.018], [0.05, 0.03], [0.022, 0.026]]
			for s in steps:
				var w: float = s[0]
				var d: float = s[1]
				for sy in [-1.0, 1.0]:
					Geo.box(frame, Vector3(0, CY + sy * (hh + w * 0.5), fz + d * 0.5), Vector3(hw + w, w * 0.5, d * 0.5), W)
					Geo.box(frame, Vector3(sy * (hw + w * 0.5), CY, fz + d * 0.5), Vector3(w * 0.5, hh, d * 0.5), W)
			# krön: en bred list med en båge
			var ty := CY + hh + 0.075
			Geo.box(frame, Vector3(0, ty + 0.025, fz + 0.012), Vector3(hw + 0.095, 0.022, 0.014), W)
			for k in 7:
				var a0 := PI * float(k) / 7.0
				var a1 := PI * float(k + 1) / 7.0
				var r := hw * 0.55
				var p0 := Vector3(cos(a0) * r, ty + 0.045 + sin(a0) * r * 0.22, fz + 0.01)
				var p1 := Vector3(cos(a1) * r, ty + 0.045 + sin(a1) * r * 0.22, fz + 0.01)
				Geo.hull(frame, [p0 + Vector3(0, -0.02, 0), p1 + Vector3(0, -0.02, 0), p1 + Vector3(0, -0.02, 0.012), p0 + Vector3(0, -0.02, 0.012)],
					[p0, p1, p1 + Vector3(0, 0, 0.012), p0 + Vector3(0, 0, 0.012)], W)
			# baksidan (masonit) bakom glaset
			Geo.box(back, Vector3(0, CY, fz + 0.006), Vector3(hw + 0.01, hh + 0.01, 0.004), W)
			if v == 3:
				# det som är kvar av glaset nedtill: skarpa skärvor i ramens hörn
				var gy := CY + hh - sz.y * 0.58
				var gz := WALL + 0.021
				for side in [-1.0, 1.0]:
					var bx: float = side * hw
					var top_y := gy - rs.rng(0.02, 0.12)
					Geo.tri(metal, Vector3(bx, CY - hh, gz), Vector3(bx, top_y, gz), Vector3(bx - side * rs.rng(0.05, 0.12), CY - hh, gz), Vector3(0, 0, 1), W)
				# skärvor på golvet
				for k in 6:
					var px := rs.rng(-0.3, 0.3)
					var pz := rs.rng(0.05, 0.4)
					var s2 := rs.rng(0.015, 0.045)
					Geo.tri(metal, Vector3(px, 0.004, pz), Vector3(px + s2, 0.004, pz + rs.rng(-0.02, 0.02)), Vector3(px + rs.rng(-0.02, 0.02), 0.004, pz + s2), Vector3.UP, W)
		1:
			# slät stålram, fyra skruvar med runda huvuden
			var w := 0.022
			for sy in [-1.0, 1.0]:
				Geo.box(metal, Vector3(0, CY + sy * (hh + w * 0.5), fz + 0.01), Vector3(hw + w, w * 0.5, 0.01), W)
				Geo.box(metal, Vector3(sy * (hw + w * 0.5), CY, fz + 0.01), Vector3(w * 0.5, hh, 0.01), W)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					Geo.cylinder(metal, Vector3(sx * (hw + w * 0.5), CY + sy * (hh + w * 0.5), fz + 0.02), Vector3(sx * (hw + w * 0.5), CY + sy * (hh + w * 0.5), fz + 0.026), 0.007, 6, W)
			Geo.box(back, Vector3(0, CY, fz + 0.006), Vector3(hw, hh, 0.004), W)
		2:
			# plastram med rundade hörn (fasade i tre steg)
			var w := 0.05
			var d := 0.024
			for sy in [-1.0, 1.0]:
				Geo.box(frame, Vector3(0, CY + sy * (hh + w * 0.5), fz + d * 0.5), Vector3(hw - 0.02, w * 0.5, d * 0.5), W)
				Geo.box(frame, Vector3(sy * (hw + w * 0.5), CY, fz + d * 0.5), Vector3(w * 0.5, hh - 0.02, d * 0.5), W)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var c := Vector3(sx * (hw - 0.02), CY + sy * (hh - 0.02), fz + d * 0.5)
					for k in 4:
						var a := PI * 0.5 * (float(k) + 0.5) / 4.0
						var dx: float = sx * cos(a) * (0.02 + w * 0.5)
						var dy: float = sy * sin(a) * (0.02 + w * 0.5)
						Geo.box(frame, c + Vector3(dx, dy, 0), Vector3(w * 0.32, w * 0.32, d * 0.5), W, Basis(Vector3.FORWARD, a * sx * sy))
			Geo.box(back, Vector3(0, CY, fz + 0.006), Vector3(hw, hh, 0.004), W)
	var mesh := ArrayMesh.new()
	var fcol: Array = [0.17, 0.1, 0.06] if v != 2 else [0.55, 0.26, 0.09]
	Geo.commit(frame, mesh, Wear.material(style, "wood" if v != 2 else "plastic", fcol, cond, Vector3(0, CY + hh, WALL + 0.03)), "frame")
	Geo.commit(back, mesh, Wear.material(style, "paint", [0.05, 0.045, 0.04], minf(1.0, cond + 0.2)), "back")
	Geo.commit(metal, mesh, Wear.material(style, "chrome", [0.55, 0.56, 0.56] if v == 1 else [0.42, 0.45, 0.46], cond), "metal")
	return mesh
