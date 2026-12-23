extends RefCounted
## Badkar (lokalt z = långsidan, kranänden mot -z, origo på golvet). Byggs ur manifestets epoker: 1912
## gjutjärn med rullkant på fyra lejonfötter, pelarkranar på kanten och synliga rör; 1950/1970 inbyggt kar med
## front. Skicket blir slitage i materialen; rostranden rinner från kranens pip ner längs insidan.
## Sätter meta "fill" [halvbredd, halvlängd, hörnradie, y botten, y kant] och "fill_jet" (strålens längd) åt
## spökeffekten fill.

const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Shapes = preload("res://engine/presentation/shapes.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Catalog = preload("res://engine/core/catalog.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var cat: Object = Catalog.shared()
	var man: Dictionary = cat.get_entry(cat.resolve("bathtub", "kind"))
	var eras: Dictionary = man.get("eras", {})
	var era_id := String(p.get("era", "1912"))
	var era: Dictionary = eras.get(era_id, eras.get("1912", {}))
	var cond := snappedf(clampf(float(p.get("condition", 0.4)), 0.0, 1.0), 0.1)
	var col := _pick(era.get("colors", {}), p.get("color", ""), Color(0.88, 0.87, 0.82))
	var out_col := col
	if era.has("outside_colors"):
		var oc: Dictionary = era["outside_colors"]
		var want: Variant = p.get("outside_color", "")
		if String(want) == "" and not (want is Array):
			# slumpa utsidan efter id
			var ks := oc.keys()
			want = ks[absi(hash(String(e.get("id", "")) + "ut")) % ks.size()]
		out_col = _pick(oc, want, col)
		if (oc.get(String(want), [0]) as Array).is_empty():
			out_col = col
	var h := absi(hash(String(e.get("id", ""))))
	var no_taps := float(h % 1000) / 1000.0 < float(p.get("taps_missing", 0.0)) * (0.5 + cond)
	var key := "tub:%s:%s:%s:%.1f:%d" % [era_id, col.to_html(false), out_col.to_html(false), cond, int(no_taps)]
	var root := Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(era, col, out_col, cond, no_taps, style))
	var w := float(era["w"]) * 0.5
	var l := float(era["l"]) * 0.5
	var top := float(era["top"])
	root.set_meta("fill", [w - 0.05, l - 0.06, minf(w - 0.06, 0.26), top - 0.4, top - 0.06])
	root.set_meta("fill_jet", 0.36)
	return root


static func _pick(cols: Dictionary, want: Variant, fallback: Color) -> Color:
	if want is Array and (want as Array).size() >= 3:
		return Color(want[0], want[1], want[2])
	var c: Array = cols.get(String(want), cols.values()[0] if not cols.is_empty() else [])
	if c.size() < 3:
		return fallback
	return Color(c[0], c[1], c[2])


static func _build(era: Dictionary, col: Color, out_col: Color, cond: float, no_taps: bool, style: Object) -> ArrayMesh:
	var parts := {}
	var part := func(name: String, mat: String, c: Color) -> SurfaceTool:
		if not parts.has(name):
			parts[name] = [Geo.begin(), mat, c]
		return parts[name][0]
	var hw := float(era["w"]) * 0.5
	var hl := float(era["l"]) * 0.5
	var top := float(era["top"])
	var mat := String(era.get("material", "enamel"))
	var inside: SurfaceTool = part.call("inside", mat, col)
	var c := Vector3.ZERO
	var wall := 0.035
	var rr := minf(hw - 0.02, 0.3)
	# insidan: smalare och rundad mot botten
	var inner := [[top - 0.42, hw * 0.62, hl * 0.78, rr * 0.55], [top - 0.25, hw - wall - 0.03, hl - wall - 0.08, rr - 0.04], [top, hw - wall, hl - wall, rr - wall]]
	Shapes.lathe(inside, c, inner, true, 5)
	Shapes.cap(inside, c, inner[0], true, 5)
	var spout := Vector3(0, top + 0.1, -hl + 0.1)
	if String(era["style"]) == "clawfoot":
		var shell: SurfaceTool = part.call("outside", mat if out_col == col else "paint", out_col)
		var body := float(era.get("body", 0.2))
		# utsidan: buk som smalnar mot botten, rullkant upptill
		var outer := [[body, hw * 0.7, hl * 0.82, rr * 0.6], [top - 0.25, hw - 0.01, hl - 0.03, rr], [top - 0.04, hw, hl, rr]]
		Shapes.lathe(shell, c, outer, false, 5)
		Shapes.cap(shell, c, outer[0], false, 5)
		var roll: SurfaceTool = part.call("rim", mat, col)
		var r_lo := [top - 0.04, hw, hl, rr]
		var r_mid := [top - 0.015, hw + 0.022, hl + 0.022, rr + 0.022]
		var r_top := [top, hw + 0.012, hl + 0.012, rr + 0.012]
		Shapes.lathe(roll, c, [r_lo, r_mid, r_top], false, 5)
		Shapes.rim(roll, c, r_top, inner[2], true, 5)
		# lejonfötter: ett ben som går ut och ner, en tass med klor
		var ft: Dictionary = era["feet"]
		var feet: SurfaceTool = part.call("feet", String(ft["material"]), Color(ft["color"][0], ft["color"][1], ft["color"][2]))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a := Vector3(sx * hw * 0.55, body + 0.04, sz * hl * 0.68)
				var b := Vector3(sx * hw * 0.68, 0.06, sz * hl * 0.74)
				Geo.cylinder(feet, a, b, 0.032, 8, Color.WHITE, true)
				Geo.cylinder(feet, b, b + Vector3(sx * 0.02, -0.04, sz * 0.03), 0.042, 8, Color.WHITE, true)
				for k in 3:
					var off := Vector3(sx * 0.03 + (k - 1) * 0.022 * sz * 0.0, 0.012, 0) + Vector3((k - 1) * 0.024, 0, sz * 0.05)
					Geo.box(feet, b + Vector3(sx * 0.02, -0.035, 0) + off, Vector3(0.009, 0.012, 0.022), Color.WHITE)
	else:
		# inbyggt: däck, front och gavlar (kakel eller panel), sockel
		var deck: SurfaceTool = part.call("rim", mat, col)
		var dk := [top, hw + 0.04, hl + 0.04, 0.03]
		Shapes.rim(deck, c, dk, inner[2], true, 3)
		var ap: Dictionary = era.get("apron", {})
		var apr: SurfaceTool = part.call("apron", String(ap.get("material", "enamel")), col)
		for sx in [-1.0, 1.0]:
			Geo.box(apr, Vector3(sx * (hw + 0.035), top * 0.5 + 0.03, 0), Vector3(0.012, top * 0.5 - 0.03, hl + 0.04), Color.WHITE)
			Geo.box(apr, Vector3(0, top * 0.5 + 0.03, sx * (hl + 0.035)), Vector3(hw + 0.04, top * 0.5 - 0.03, 0.012), Color.WHITE)
		var base: SurfaceTool = part.call("feet", "paint", col.darkened(0.55))
		Geo.box(base, Vector3(0, 0.03, 0), Vector3(hw + 0.02, 0.03, hl + 0.02), Color.WHITE)
	# kranar och avlopp
	var tp: Dictionary = era["taps"]
	var tcol := Color(tp["color"][0], tp["color"][1], tp["color"][2])
	var tap: SurfaceTool = part.call("tap", String(tp["material"]), tcol)
	var tz := -hl + 0.06
	Geo.cylinder(tap, Vector3(0, top - 0.42 + 0.002, -hl * 0.6), Vector3(0, top - 0.42 + 0.006, -hl * 0.6), 0.025, 10, Color.WHITE, true)
	if not no_taps:
		match String(tp["style"]):
			"pillar_pair":
				for sx in [-0.1, 0.1]:
					Geo.cylinder(tap, Vector3(sx, top, tz - 0.01), Vector3(sx, top + 0.1, tz - 0.01), 0.018, 10, Color.WHITE, true)
					Geo.cylinder(tap, Vector3(sx, top + 0.1, tz - 0.01), Vector3(sx, top + 0.125, tz - 0.01), 0.028, 10, Color.WHITE, true)
					Geo.cylinder(tap, Vector3(sx, top + 0.08, tz - 0.01), Vector3(sx, top + 0.075, tz + 0.06), 0.009, 6, Color.WHITE, true)
				spout = Vector3(-0.1, top + 0.075, tz + 0.06)
			"cross_pair":
				for sx in [-0.12, 0.12]:
					Geo.cylinder(tap, Vector3(sx, top, tz), Vector3(sx, top + 0.07, tz), 0.016, 8, Color.WHITE, true)
					Geo.box(tap, Vector3(sx, top + 0.08, tz), Vector3(0.035, 0.006, 0.006), Color.WHITE)
					Geo.box(tap, Vector3(sx, top + 0.08, tz), Vector3(0.006, 0.006, 0.035), Color.WHITE)
				Geo.cylinder(tap, Vector3(0, top, tz), Vector3(0, top + 0.06, tz), 0.014, 8, Color.WHITE, true)
				Geo.cylinder(tap, Vector3(0, top + 0.055, tz), Vector3(0, top + 0.045, tz + 0.1), 0.011, 8, Color.WHITE, true)
				spout = Vector3(0, top + 0.045, tz + 0.1)
			"mixer_hose":
				Geo.cylinder(tap, Vector3(-0.08, top, tz), Vector3(0.08, top, tz), 0.02, 10, Color.WHITE, true)
				Geo.cylinder(tap, Vector3(0, top, tz), Vector3(0, top - 0.005, tz + 0.12), 0.012, 8, Color.WHITE, true)
				for sx in [-0.1, 0.1]:
					Geo.cylinder(tap, Vector3(sx, top - 0.02, tz), Vector3(sx, top + 0.035, tz), 0.022, 8, Color.WHITE, true)
				# duschslangen hänger ner i karet, munstycket i botten
				var hose := [Vector3(0.08, top, tz), Vector3(0.14, top + 0.08, tz + 0.08), Vector3(0.18, top - 0.1, tz + 0.2), Vector3(0.16, top - 0.36, tz + 0.32)]
				for k in hose.size() - 1:
					Geo.cylinder(tap, hose[k], hose[k + 1], 0.008, 6, Color.WHITE, false)
				Geo.cylinder(tap, hose[-1], hose[-1] + Vector3(0.02, 0.0, 0.12), 0.022, 8, Color.WHITE, true)
				spout = Vector3(0, top - 0.005, tz + 0.12)
		if bool(tp.get("pipes", false)):
			# synliga matarrör ner i golvet
			for sx in [-0.1, 0.1]:
				Geo.cylinder(tap, Vector3(sx, top - 0.02, tz - 0.03), Vector3(sx, top - 0.2, -hl - 0.06), 0.011, 6, Color.WHITE, false)
				Geo.cylinder(tap, Vector3(sx, top - 0.2, -hl - 0.06), Vector3(sx, 0.0, -hl - 0.06), 0.011, 6, Color.WHITE, false)
	var mesh := ArrayMesh.new()
	for name in parts:
		var pa: Array = parts[name]
		var streak := Vector3(spout.x, top - 0.01, -hl + wall + 0.01) if name == "inside" else Vector3(0, -10, 0)
		Geo.commit(pa[0], mesh, Wear.material(style, pa[1], [pa[2].r, pa[2].g, pa[2].b], cond, streak), name)
	return mesh
