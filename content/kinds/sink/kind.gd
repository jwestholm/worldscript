extends RefCounted
## Handfat på väggen (lokalt -z = väggen, origo på golvet). Byggs ur manifestets epoker (eras): skålens form,
## kranar, vattenlås, konsoler och spegel. Skicket (condition) blir slitage i materialen: smuts, kalk- och
## rostränder under kranen, kantstötar, sprickor, gulnad, matt glans. Variant 1 = krossat.

const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Shapes = preload("res://engine/presentation/shapes.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Catalog = preload("res://engine/core/catalog.gd")

const WALL := -0.19
const MIRROR_Y := 1.35


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var cat: Object = Catalog.shared()
	var man: Dictionary = cat.get_entry(cat.resolve("sink", "kind"))
	var eras: Dictionary = man.get("eras", {})
	var era_id := String(p.get("era", "1950"))
	var era: Dictionary = eras.get(era_id, eras.get("1950", {}))
	var v := int(e.get("variant", 0))
	var cond := clampf(float(p.get("condition", 0.3)), 0.0, 1.0)
	if v == 1:
		cond = maxf(cond, 0.9)
	var col := _color(era, p.get("color", ""))
	var h := absi(hash(String(e.get("id", ""))))
	var no_taps := float(h % 1000) / 1000.0 < float(p.get("taps_missing", 0.0)) * (0.5 + cond)
	var key := "sink:%s:%s:%.1f:%d:%d" % [era_id, col.to_html(false), snappedf(cond, 0.1), v, int(no_taps)]
	var root := Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(era, col, snappedf(cond, 0.1), v, no_taps, style))
	var mr: Dictionary = era.get("mirror", {})
	if bool(p.get("mirror", true)) and not mr.is_empty():
		var front := WALL + 0.004 + float(mr.get("cabinet", 0.0))
		Prop.add_reflect(root, {"at": [0, MIRROR_Y, front + 0.003], "size": [mr["w"], mr["h"]], "kind": "mirror",
			"wear": 0.15 + 0.7 * cond, "strength": 0.9 - 0.25 * cond}, style)
	return root


static func _color(era: Dictionary, want: Variant) -> Color:
	var cols: Dictionary = era.get("colors", {})
	if want is Array and (want as Array).size() >= 3:
		return Color(want[0], want[1], want[2])
	var c: Array = cols.get(String(want), cols.values()[0] if not cols.is_empty() else [0.9, 0.9, 0.88])
	return Color(c[0], c[1], c[2])


static func _build(era: Dictionary, col: Color, cond: float, v: int, no_taps: bool, style: Object) -> ArrayMesh:
	var parts := {} # namn -> [SurfaceTool, material, färg]
	var part := func(name: String, mat: String, c: Color) -> SurfaceTool:
		if not parts.has(name):
			parts[name] = [Geo.begin(), mat, c]
		return parts[name][0]
	var b: Dictionary = era["bowl"]
	var w: float = b["w"]
	var d: float = b["d"]
	var bh: float = b["h"]
	var r: float = b["r"]
	var wall: float = b["wall"]
	var top: float = b["top"]
	var cz := WALL + d * 0.5 + 0.005
	var c := Vector3(0, top - bh, cz)
	var bowl: SurfaceTool = part.call("bowl", String(b.get("material", "porcelain")), col)
	var hw := w * 0.5
	var hd := d * 0.5
	var outer := [[0.0, hw * 0.72, hd * 0.75, r * 0.8], [bh * 0.55, hw * 0.94, hd * 0.95, r], [bh, hw, hd, r]]
	var iw := hw - wall
	var idp := hd - wall
	var ir := maxf(r - wall, 0.01)
	# insidan: bakre delen bär kranarna (däcket), så skålen sitter längre fram
	var deck := 0.09 if String(era["taps"]["style"]) != "lever" else 0.07
	var ic := c + Vector3(0, 0, deck * 0.5)
	var inner := [[bh * 0.25, iw * 0.6, (idp - deck * 0.5) * 0.6, ir * 0.7], [bh * 0.7, iw * 0.9, (idp - deck * 0.5) * 0.92, ir], [bh, iw, idp - deck * 0.5, ir]]
	var back_z: float = ic.z - (idp - deck * 0.5) + 0.004
	Shapes.lathe(bowl, c, outer, false, 4)
	Shapes.cap(bowl, c, outer[0], false, 4)
	Shapes.lathe(bowl, ic, inner, true, 4)
	Shapes.cap(bowl, ic, inner[0], true, 4)
	# överkanten: plan mellan ytterring och innerring (två ringar med olika centrum: fyll med en tunn platta)
	_rim(bowl, c, outer[2], ic, inner[2])
	# avlopp
	var drain: SurfaceTool = part.call("tap", String(era["taps"]["material"]), _c(era["taps"]["color"]))
	Geo.cylinder(drain, ic + Vector3(0, bh * 0.25 + 0.002, 0), ic + Vector3(0, bh * 0.25 + 0.006, 0), 0.022, 10, Color.WHITE, true)
	if float(b.get("splash", 0.0)) > 0.0:
		var sp: float = b["splash"]
		Geo.box(bowl, Vector3(0, top + sp * 0.5, WALL + 0.02), Vector3(hw, sp * 0.5, 0.018), Color.WHITE)
	# kranar och var vattnet (och kalken, rosten) rinner
	var tp: Dictionary = era["taps"]
	var tz := WALL + 0.04
	var spout := Vector3(0, top + 0.06, tz + 0.07)
	if not no_taps:
		var tap: SurfaceTool = part.call("tap", String(tp["material"]), _c(tp["color"]))
		match String(tp["style"]):
			"cross_pair":
				for sx in [-0.14, 0.14]:
					Geo.cylinder(tap, Vector3(sx, top, tz), Vector3(sx, top + 0.07, tz), 0.016, 8, Color.WHITE, true)
					Geo.cylinder(tap, Vector3(sx, top + 0.05, tz), Vector3(sx, top + 0.04, tz + 0.08), 0.009, 6, Color.WHITE, true)
					Geo.box(tap, Vector3(sx, top + 0.08, tz), Vector3(0.035, 0.006, 0.006), Color.WHITE)
					Geo.box(tap, Vector3(sx, top + 0.08, tz), Vector3(0.006, 0.006, 0.035), Color.WHITE)
				spout = Vector3(0.14, top + 0.04, tz + 0.08)
			"pillar_pair":
				for sx in [-0.12, 0.12]:
					Geo.cylinder(tap, Vector3(sx, top, tz), Vector3(sx, top + 0.075, tz), 0.017, 10, Color.WHITE, true)
					Geo.cylinder(tap, Vector3(sx, top + 0.075, tz), Vector3(sx, top + 0.095, tz), 0.024, 10, Color.WHITE, true)
					Geo.cylinder(tap, Vector3(sx, top + 0.06, tz), Vector3(sx, top + 0.055, tz + 0.06), 0.008, 6, Color.WHITE, true)
				spout = Vector3(-0.12, top + 0.055, tz + 0.06)
			"mixer_knobs":
				Geo.cylinder(tap, Vector3(0, top, tz), Vector3(0, top + 0.06, tz), 0.02, 10, Color.WHITE, true)
				Geo.cylinder(tap, Vector3(0, top + 0.055, tz), Vector3(0, top + 0.06, tz + 0.13), 0.012, 8, Color.WHITE, true)
				var knob: SurfaceTool = part.call("knob", String(tp.get("knob_material", "plastic")), _c(tp.get("knob_color", [0.9, 0.9, 0.86])))
				for sx in [-0.1, 0.1]:
					Geo.cylinder(tap, Vector3(sx, top, tz), Vector3(sx, top + 0.03, tz), 0.012, 8, Color.WHITE, true)
					Geo.cylinder(knob, Vector3(sx, top + 0.03, tz), Vector3(sx, top + 0.055, tz), 0.026, 6, Color.WHITE, true)
				spout = Vector3(0, top + 0.055, tz + 0.13)
			"lever":
				Geo.cylinder(tap, Vector3(0, top, tz), Vector3(0, top + 0.2, tz), 0.018, 12, Color.WHITE, true)
				Geo.cylinder(tap, Vector3(0, top + 0.19, tz), Vector3(0, top + 0.19, tz + 0.14), 0.011, 10, Color.WHITE, true)
				Geo.box(tap, Vector3(0, top + 0.215, tz - 0.02), Vector3(0.008, 0.006, 0.045), Color.WHITE, Basis(Vector3.RIGHT, 0.3))
				spout = Vector3(0, top + 0.18, tz + 0.14)
	else:
		# bortskruvade: hål och gängor kvar
		var hole: SurfaceTool = part.call("trap", "iron", Color(0.12, 0.1, 0.08))
		for sx in [-0.12, 0.12]:
			Geo.cylinder(hole, Vector3(sx, top + 0.001, tz), Vector3(sx, top + 0.006, tz), 0.012, 8, Color.WHITE, true)
	# vattenlås och rör
	var trap_d: Dictionary = era["trap"]
	var pipe: SurfaceTool = part.call("trap", String(trap_d["material"]), _c(trap_d["color"]))
	var pr: float = trap_d["r"]
	var dy := top - bh
	var dz := ic.z
	match String(trap_d["style"]):
		"s":
			var pts := [Vector3(0, dy, dz), Vector3(0, dy - 0.18, dz), Vector3(0, dy - 0.26, dz + 0.04), Vector3(0, dy - 0.2, dz + 0.09), Vector3(0, dy - 0.32, dz + 0.1), Vector3(0, dy - 0.42, dz + 0.02), Vector3(0, dy - 0.42, WALL)]
			for k in pts.size() - 1:
				Geo.cylinder(pipe, pts[k], pts[k + 1], pr, 8, Color.WHITE, false)
			for sx in [-0.14, 0.14]:
				Geo.cylinder(pipe, Vector3(sx, top - 0.03, tz), Vector3(sx, top - 0.5, WALL + 0.03), 0.009, 6, Color.WHITE, false)
		"bottle":
			Geo.cylinder(pipe, Vector3(0, dy, dz), Vector3(0, dy - 0.08, dz), pr, 8, Color.WHITE, false)
			Geo.cylinder(pipe, Vector3(0, dy - 0.08, dz), Vector3(0, dy - 0.22, dz), pr * 1.7, 10, Color.WHITE, true)
			Geo.cylinder(pipe, Vector3(0, dy - 0.12, dz), Vector3(0, dy - 0.12, WALL), pr, 8, Color.WHITE, false)
		_:
			Geo.cylinder(pipe, Vector3(0, dy, dz), Vector3(0, dy - 0.05, dz), pr, 8, Color.WHITE, false)
			Geo.cylinder(pipe, Vector3(0, dy - 0.05, dz), Vector3(0, dy - 0.05, WALL), pr, 8, Color.WHITE, false)
	# konsoler
	var br: Dictionary = era.get("brackets", {})
	if not br.is_empty() and not br.get("hidden", false):
		var bst: SurfaceTool = part.call("bracket", String(br.get("material", "iron")), _c(br["color"]))
		for sx in [-hw * 0.7, hw * 0.7]:
			Geo.box(bst, Vector3(sx, dy - 0.005, WALL + d * 0.35), Vector3(0.012, 0.01, d * 0.35), Color.WHITE)
			Geo.box(bst, Vector3(sx, dy - 0.12, WALL + 0.012), Vector3(0.012, 0.12, 0.012), Color.WHITE)
			Geo.cylinder(bst, Vector3(sx, dy - 0.22, WALL + 0.012), Vector3(sx, dy - 0.01, WALL + d * 0.6), 0.008, 5, Color.WHITE, false)
	# spegelns ram, skåp eller klämmor
	var mr: Dictionary = era.get("mirror", {})
	if not mr.is_empty():
		var mw: float = float(mr["w"]) * 0.5
		var mh: float = float(mr["h"]) * 0.5
		var cab := float(mr.get("cabinet", 0.0))
		var fr := float(mr.get("frame", 0.0))
		var mz := WALL + 0.004 + cab
		if cab > 0.0 or fr > 0.0:
			var fst: SurfaceTool = part.call("frame", String(mr.get("frame_material", "paint")), _c(mr.get("frame_color", [0.8, 0.8, 0.8])))
			if cab > 0.0:
				Geo.box(fst, Vector3(0, MIRROR_Y, WALL + cab * 0.5), Vector3(mw + fr, mh + fr, cab * 0.5 - 0.004), Color.WHITE)
			if fr > 0.0:
				for sy in [-1.0, 1.0]:
					Geo.box(fst, Vector3(0, MIRROR_Y + sy * (mh + fr * 0.5), mz + 0.008), Vector3(mw + fr, fr * 0.5, 0.012), Color.WHITE)
					Geo.box(fst, Vector3(sy * (mw + fr * 0.5), MIRROR_Y, mz + 0.008), Vector3(fr * 0.5, mh, 0.012), Color.WHITE)
		elif mr.get("clips", false):
			var tap2: SurfaceTool = part.call("tap", String(tp["material"]), _c(tp["color"]))
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					Geo.box(tap2, Vector3(sx * (mw - 0.012), MIRROR_Y + sy * (mh - 0.004), mz + 0.008), Vector3(0.02, 0.014, 0.006), Color.WHITE)
		# speglarnas baksida (mörk platta), så att det inte lyser igenom
		var back: SurfaceTool = part.call("trap", String(trap_d["material"]), _c(trap_d["color"]))
		Geo.box(back, Vector3(0, MIRROR_Y, mz - 0.002), Vector3(mw + 0.012, mh + 0.012, 0.004), Color(0.2, 0.2, 0.2))
		# hylla under spegeln (1950-tal: glas på kromkonsoler), så att man ser att det är en spegel
		if mr.get("shelf", false):
			var sh: SurfaceTool = part.call("tap", String(tp["material"]), _c(tp["color"]))
			Geo.box(sh, Vector3(0, MIRROR_Y - mh - 0.05, WALL + 0.06), Vector3(mw * 0.9, 0.005, 0.06), Color.WHITE)
			for sx in [-mw * 0.8, mw * 0.8]:
				Geo.box(sh, Vector3(sx, MIRROR_Y - mh - 0.065, WALL + 0.04), Vector3(0.006, 0.012, 0.04), Color.WHITE)
	# krossat: skärvor på golvet
	if v == 1:
		var rs := Geo.stream(hash(col.to_html()) + 17)
		for k in 6:
			var sz := Vector3(rs.rng(0.03, 0.09), rs.rng(0.008, 0.02), rs.rng(0.03, 0.07))
			Geo.box(bowl, Vector3(rs.rng(-0.3, 0.3), sz.y, rs.rng(0.05, 0.45)), sz, Color.WHITE, Basis(Vector3.UP, rs.rng(0.0, TAU)))
	var mesh := ArrayMesh.new()
	for name in parts:
		var pa: Array = parts[name]
		# rost/kalk rinner bara på skålen, under kranens pip
		var streak := Vector3(spout.x, top - 0.005, back_z) if name == "bowl" else Vector3(0, -10, 0)
		Geo.commit(pa[0], mesh, Wear.material(style, pa[1], [pa[2].r, pa[2].g, pa[2].b], cond, streak), name)
	return mesh


static func _c(a: Array) -> Color:
	return Color(a[0], a[1], a[2])


## Överkanten mellan ytterformen och den framflyttade insidan: trianglar mellan ringpunkterna.
static func _rim(st: SurfaceTool, c: Vector3, outer: Array, ic: Vector3, inner: Array) -> void:
	var ro := Shapes.ring(c + Vector3(0, outer[0], 0), outer[1], outer[2], outer[3], 4)
	var ri := Shapes.ring(ic + Vector3(0, inner[0], 0), inner[1], inner[2], inner[3], 4)
	var n := (ro[0] as Array).size()
	for i in n:
		var i2 := (i + 1) % n
		Geo.tri(st, ro[0][i], ro[0][i2], ri[0][i2], Vector3.UP, Color.WHITE)
		Geo.tri(st, ro[0][i], ri[0][i2], ri[0][i], Vector3.UP, Color.WHITE)
