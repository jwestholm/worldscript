extends RefCounted
## Kulram på ställning (lokalt: ramen i xy-planet, framsidan mot +z, origo på golvet mitt under).
## Ram 0,7 x 0,5 m av trä med tio mässingsstänger; tio kulor per stång i två färger per rad (röd/vit,
## blå/gul ...) som i skolornas räkneramar. Ställningen: två ben med fötter som kryss. Kulornas läge
## (hur många som är skjutna åt vänster på varje stång) kommer ur params.state, så att samma tal ger
## samma bild och ett annat tal visar att någon har rört dem.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")

const FW := 0.7
const FH := 0.5
const Y0 := 0.55   # ramens underkant
const ROWS := 10
const BEADS := 10


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var state := clampi(int(p.get("state", 0)), 0, 9999)
	return Prop.instance_aged(e, style, "abacus:%d" % state, func() -> ArrayMesh: return build(state, style))


static func build(state: int, style: Object) -> ArrayMesh:
	var S := F.surfaces()
	var wd: SurfaceTool = S["wood"]
	var gl: SurfaceTool = S["gloss"]
	var wood := Color(0.45, 0.3, 0.16)
	var hw := FW * 0.5
	# ramen
	Geo.box(wd, Vector3(0, Y0, 0), Vector3(hw + 0.03, 0.02, 0.022), wood)
	Geo.box(wd, Vector3(0, Y0 + FH, 0), Vector3(hw + 0.03, 0.02, 0.022), wood)
	for sx: float in [-1.0, 1.0]:
		Geo.box(wd, Vector3(sx * hw, Y0 + FH * 0.5, 0), Vector3(0.02, FH * 0.5 + 0.02, 0.022), wood)
		# benen och fötterna
		Geo.box(wd, Vector3(sx * (hw + 0.045), (Y0 + FH + 0.08) * 0.5, 0), Vector3(0.022, (Y0 + FH + 0.08) * 0.5, 0.022), wood)
		Geo.box(wd, Vector3(sx * (hw + 0.045), 0.02, 0), Vector3(0.028, 0.02, 0.2), wood)
		_knob(wd, Vector3(sx * (hw + 0.045), Y0 + FH + 0.09, 0), wood)
	# stängerna och kulorna
	var cols := [[Color(0.7, 0.12, 0.1), Color(0.9, 0.88, 0.8)], [Color(0.15, 0.25, 0.6), Color(0.85, 0.7, 0.2)]]
	var rs := Geo.stream(7919 + state * 31)
	var r := 0.021
	for i in ROWS:
		var y := Y0 + 0.035 + (FH - 0.07) * float(i) / float(ROWS - 1)
		Geo.cylinder(S["brass"], Vector3(-hw, y, 0), Vector3(hw, y, 0), 0.003, 5, Color.WHITE, false)
		var left := int(rs.rng(0.0, 10.99)) if state > 0 else (BEADS if i % 3 != 1 else 3 + i % 4)
		var pair: Array = cols[i % 2]
		for k in BEADS:
			var x: float
			if k < left:
				x = -hw + 0.03 + r + float(k) * r * 2.0
			else:
				x = hw - 0.03 - r - float(BEADS - 1 - k) * r * 2.0
			var col: Color = pair[0] if k < 5 else pair[1]
			_bead(gl, Vector3(x, y, 0), r, col)
	return F.commit(S, style, 0.55)


static func _knob(st: SurfaceTool, c: Vector3, col: Color) -> void:
	F.ball(st, c, 0.026, col, 10, 1.0)


## Kula på en vågrät stång: rund i profil, tillplattad längs stången (axeln x).
static func _bead(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var prof: Array = []
	var n := 6
	for k in n + 1:
		var a := PI * float(k) / float(n)
		prof.append(Vector2((1.0 - cos(a)) * 0.5, maxf(sin(a) * r, 0.004)))
	F.lathe(st, c - Vector3(r * 0.8, 0, 0), c + Vector3(r * 0.8, 0, 0), prof, col, 10, false)
