extends RefCounted
## Björk. Lövmängd och färg följer årstiden (leaf 0 = kal, 1 = full krona).
## Andra lövträd ärver och ändrar shape() (se content/kinds/broadleaf).


func shape() -> Dictionary:
	return {"kind": "birch", "h": [11.0, 16.0], "bark": "birch_bark", "bark_dark": "birch_dark", "spots": 0.22,
		"branches": [6.0, 10.0], "branch_t": [0.42, 0.88], "branch_len": [0.16, 0.26], "lean": 0.5,
		"crown": [1.2, 1.9], "leaf_a": "leaf_a", "leaf_b": "leaf_b", "cards_per_tip": 20.0, "card_size": [0.55, 0.8],
		"radius": 0.013, "tex": "birch"}

const Geo = preload("res://engine/presentation/geo.gd")
const Veg = preload("res://content/kinds/_shared/vegetation.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var sh := shape()
	var r := Geo.stream(style.mesh_seed(sh["kind"], variant))
	var lf: float = style.leaf
	var H := r.rng(sh["h"][0], sh["h"][1])
	var wood := Geo.begin()
	var leaf := Geo.begin()
	var cards := Geo.begin()
	var card_n := 0
	var bb: Color = style.c(sh["bark"])
	var bd: Color = style.c(sh["bark_dark"])
	var snow: Color = style.c("snow")
	var st: float = style.snow_trees
	var lean := Vector3(r.rng(-1.0, 1.0), 0, r.rng(-1.0, 1.0)) * float(sh["lean"])
	var ph := r.rng(0.0, 6.0)
	var segs := 7
	var pts: Array = []
	var radii: Array = []
	var cols: Array = []
	var base_r := H * float(sh["radius"]) + 0.06
	for k in segs + 1:
		var t := float(k) / float(segs)
		pts.append(Vector3(0, t * H * 0.9, 0) + lean * t * t + Vector3(sin(t * 5.0 + ph) * 0.08, 0, cos(t * 4.0 + ph) * 0.08))
		radii.append(base_r * (1.0 - 0.75 * t) + 0.02)
		var ring: Array = []
		for j in 6:
			ring.append(bd if (r.f() < float(sh["spots"]) or t < 0.1) else bb.darkened(r.rng(0.0, 0.08)))
		# tolv sidor (sex syntes som kanter på nära håll, t.ex. i skjutbanans vyer): färgerna mellan de sex dragna,
		# så slumpföljden och därmed grenar och krona är desamma som förut
		var ring12: Array = []
		for j in 12:
			var h := j >> 1
			ring12.append(ring[h] if j % 2 == 0 else (ring[h] as Color).lerp(ring[(h + 1) % 6], 0.5))
		cols.append(ring12)
	Geo.tube(wood, pts, radii, 12, cols, 0.0)
	var tips: Array = []
	var nb := int(r.rng(sh["branches"][0], sh["branches"][1]))
	for b in nb:
		var t := r.rng(sh["branch_t"][0], sh["branch_t"][1])
		var start := _along(pts, t)
		var a := r.rng(0.0, TAU)
		var dir := Vector3(cos(a), r.rng(0.5, 1.0), sin(a)).normalized()
		var L := H * r.rng(sh["branch_len"][0], sh["branch_len"][1]) * (1.1 - t * 0.5)
		var mid := start + dir * L * 0.5 + Vector3(0, L * 0.08, 0)
		var end := start + dir * L + Vector3(0, -L * 0.05, 0)
		var bc: Array = []
		var top := bb.darkened(0.15).lerp(snow, st * 0.5)
		for k in 3:
			bc.append([top, bb.darkened(0.25), bb.darkened(0.15), bb.darkened(0.3)])
		Geo.tube(wood, [start, mid, end], [0.07, 0.045, 0.02], 4, bc, 0.0)
		# kala vintergrenar: några finare kvistar så kronan inte blir tom
		if lf < 0.5:
			for q in 3:
				var d2 := (dir + Vector3(r.rng(-0.6, 0.6), r.rng(0.0, 0.5), r.rng(-0.6, 0.6))).normalized()
				var s2 := start.lerp(end, r.rng(0.4, 0.9))
				var e2 := s2 + d2 * L * r.rng(0.25, 0.4)
				var tc := bd.lerp(bb, 0.3)
				Geo.tube(wood, [s2, s2.lerp(e2, 0.5), e2], [0.02, 0.012, 0.005], 3, [[tc, tc, tc], [tc, tc, tc], [tc, tc, tc]], 0.0)
		tips.append(end)
		tips.append(mid)
	tips.append((pts[pts.size() - 1] as Vector3) + Vector3(0, 0.6, 0))
	var leaf_n := 0
	if lf > 0.02:
		var la: Color = style.c(sh["leaf_a"], style.c("leaf_a"))
		var lb: Color = style.c(sh["leaf_b"], style.c("leaf_b"))
		var per_tip := int(round(float(sh["cards_per_tip"]) * lf))
		for tip in tips:
			var base := la.lerp(lb, r.f())
			var off := Vector3(r.rng(-0.4, 0.4), r.rng(-0.2, 0.4), r.rng(-0.4, 0.4))
			var ctr := (tip as Vector3) + off
			var rad := r.rng(sh["crown"][0], sh["crown"][1]) * lerpf(0.6, 1.0, lf)
			if lf > 0.6:
				var cf_in := func(_n: Vector3) -> Color:
					return base.darkened(0.45)
				Geo.blob(leaf, ctr, rad * 0.55, 0.8, r, cf_in, 1.0)
				leaf_n += 1
			for q in per_tip:
				var d := Vector3(r.rng(-1.0, 1.0), r.rng(-0.6, 1.0), r.rng(-1.0, 1.0)).normalized()
				var p := ctr + d * rad * r.rng(0.35, 1.0) * Vector3(1.0, 0.8, 1.0)
				var cn := (d + Vector3(r.rng(-0.5, 0.5), r.rng(-0.5, 0.5), r.rng(-0.5, 0.5))).normalized()
				var ref := Vector3.UP if absf(cn.y) < 0.9 else Vector3.RIGHT
				var tx := cn.cross(ref).normalized().rotated(cn, r.rng(0.0, TAU))
				var ty := cn.cross(tx)
				var sz := r.rng(sh["card_size"][0], sh["card_size"][1]) * lerpf(0.75, 1.0, lf)
				var cc := base.darkened(0.2).lerp(base.lightened(0.1), clampf(d.y * 0.5 + 0.5, 0.0, 1.0))
				Geo.card(cards, p, tx * sz, ty * sz, (d * 0.7 + Vector3.UP * 0.3).normalized(), cc, 1.0)
				card_n += 1
	# frukt (äppelträd): några kvar på grenarna, nedfallna i gräset runt stammen
	if sh.has("fruit"):
		var fr: Dictionary = sh["fruit"]
		var fcols: Array = fr.get("colors", [[0.6, 0.12, 0.08]])
		var pt_rng: Array = fr.get("per_tip", [0, 2])
		for tip in tips:
			for q in int(r.rng(float(pt_rng[0]), float(pt_rng[1]) + 0.99)):
				var fc: Array = fcols[int(r.f() * fcols.size()) % fcols.size()]
				var col := Color(fc[0], fc[1], fc[2]).darkened(r.rng(0.0, 0.25))
				var fp := (tip as Vector3) + Vector3(r.rng(-0.5, 0.5), r.rng(-0.5, 0.1), r.rng(-0.5, 0.5))
				var cfa := func(_n: Vector3) -> Color: return col
				Geo.blob(leaf, fp, 0.04, 0.9, r, cfa, 1.0)
				leaf_n += 1
		var gr: Array = fr.get("ground", [0, 0])
		for q in int(r.rng(float(gr[0]), float(gr[1]) + 0.99)):
			var fc2: Array = fcols[int(r.f() * fcols.size()) % fcols.size()]
			# nedfallna: bruna, ruttnande
			var col2 := Color(fc2[0], fc2[1], fc2[2]).lerp(Color(0.25, 0.16, 0.08), r.rng(0.3, 0.8))
			var ang := r.rng(0.0, TAU)
			var dist := r.rng(0.4, float(sh["crown"][1]) * 1.4)
			var gp := Vector3(cos(ang) * dist, float(fr.get("ground_y", 0.17)), sin(ang) * dist)
			var cfb := func(_n: Vector3) -> Color: return col2
			Geo.blob(leaf, gp, 0.038, 0.7, r, cfb, 1.0)
			leaf_n += 1
	var mesh := Geo.finish(wood, 1, leaf, leaf_n, cards, card_n)
	var tm: Material = style.tree_mat()
	var cm: Material = style.card_mat(sh["tex"], func(): return Veg.card_texture(sh["tex"]))
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, cm if mesh.surface_get_name(s) == "cards" else tm)
	return mesh


static func _along(pts: Array, t: float) -> Vector3:
	var f := t * float(pts.size() - 1)
	var i := clampi(int(floor(f)), 0, pts.size() - 2)
	return (pts[i] as Vector3).lerp(pts[i + 1], f - float(i))
