extends RefCounted
## Björk. Lövmängd och färg följer årstiden (leaf 0 = kal, 1 = full krona).

const Geo = preload("res://engine/presentation/geo.gd")
const Veg = preload("res://content/kinds/_shared/vegetation.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("birch", variant))
	var lf: float = style.leaf
	var H := r.rng(11.0, 16.0)
	var wood := Geo.begin()
	var leaf := Geo.begin()
	var cards := Geo.begin()
	var card_n := 0
	var bb: Color = style.c("birch_bark")
	var bd: Color = style.c("birch_dark")
	var snow: Color = style.c("snow")
	var st: float = style.snow_trees
	var lean := Vector3(r.rng(-0.5, 0.5), 0, r.rng(-0.5, 0.5))
	var ph := r.rng(0.0, 6.0)
	var segs := 7
	var pts: Array = []
	var radii: Array = []
	var cols: Array = []
	var base_r := H * 0.013 + 0.06
	for k in segs + 1:
		var t := float(k) / float(segs)
		pts.append(Vector3(0, t * H * 0.9, 0) + lean * t * t + Vector3(sin(t * 5.0 + ph) * 0.08, 0, cos(t * 4.0 + ph) * 0.08))
		radii.append(base_r * (1.0 - 0.75 * t) + 0.02)
		var ring: Array = []
		for j in 6:
			ring.append(bd if (r.f() < 0.22 or t < 0.1) else bb.darkened(r.rng(0.0, 0.08)))
		cols.append(ring)
	Geo.tube(wood, pts, radii, 6, cols, 0.0)
	var tips: Array = []
	var nb := int(r.rng(6.0, 10.0))
	for b in nb:
		var t := r.rng(0.42, 0.88)
		var start := _along(pts, t)
		var a := r.rng(0.0, TAU)
		var dir := Vector3(cos(a), r.rng(0.5, 1.0), sin(a)).normalized()
		var L := H * r.rng(0.16, 0.26) * (1.1 - t * 0.5)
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
		var la: Color = style.c("leaf_a")
		var lb: Color = style.c("leaf_b")
		var per_tip := int(round(20.0 * lf))
		for tip in tips:
			var base := la.lerp(lb, r.f())
			var off := Vector3(r.rng(-0.4, 0.4), r.rng(-0.2, 0.4), r.rng(-0.4, 0.4))
			var ctr := (tip as Vector3) + off
			var rad := r.rng(1.2, 1.9) * lerpf(0.6, 1.0, lf)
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
				var sz := r.rng(0.55, 0.8) * lerpf(0.75, 1.0, lf)
				var cc := base.darkened(0.2).lerp(base.lightened(0.1), clampf(d.y * 0.5 + 0.5, 0.0, 1.0))
				Geo.card(cards, p, tx * sz, ty * sz, (d * 0.7 + Vector3.UP * 0.3).normalized(), cc, 1.0)
				card_n += 1
	var mesh := Geo.finish(wood, 1, leaf, leaf_n, cards, card_n)
	var tm: Material = style.tree_mat()
	var cm: Material = style.card_mat("birch", func(): return Veg.card_texture("birch"))
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, cm if mesh.surface_get_name(s) == "cards" else tm)
	return mesh


static func _along(pts: Array, t: float) -> Vector3:
	var f := t * float(pts.size() - 1)
	var i := clampi(int(floor(f)), 0, pts.size() - 2)
	return (pts[i] as Vector3).lerp(pts[i + 1], f - float(i))
