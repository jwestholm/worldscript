extends RefCounted
## Gran. Snö på grenvåningarna enligt årstidens snow_trees.

const Geo = preload("res://engine/presentation/geo.gd")
const Veg = preload("res://content/kinds/_shared/vegetation.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("spruce", variant))
	var st: float = style.snow_trees
	var H := r.rng(14.0, 20.0)
	var wood := Geo.begin()
	var leaf := Geo.begin()
	var cards := Geo.begin()
	var card_n := 0
	var base_r := H * 0.016
	var bark: Color = style.c("bark")
	var bark_dark: Color = style.c("bark_dark")
	var tcols: Array = []
	for k in 3:
		var ring: Array = []
		for j in 7:
			ring.append(bark.lerp(bark_dark, r.f()))
		tcols.append(ring)
	Geo.tube(wood, [Vector3.ZERO, Vector3(0, H * 0.3, 0), Vector3(0, H * 0.95, 0)], [base_r, base_r * 0.7, 0.03], 7, tcols, 0.0)
	var n := int(r.rng(17.0, 23.0))
	var R0 := H * r.rng(0.14, 0.17)
	var rot0 := r.rng(0.0, TAU)
	var nd: Color = style.c("needle_dark")
	var nl: Color = style.c("needle_light")
	var snow: Color = style.c("snow")
	var m := 11
	for i in n:
		var t := float(i) / float(n - 1)
		var y := lerpf(H * 0.16, H * 0.97, t)
		var R := R0 * pow(1.0 - t, 0.9) * r.rng(0.85, 1.1) + 0.3
		var droop := R * r.rng(0.7, 0.9) * (1.0 + 0.12 * st)
		var shade := lerpf(0.72, 1.08, t) * r.rng(0.88, 1.08)
		# snö ligger ovanpå grenvåningen, kanten och riset under förblir mörkgröna
		var c_in := (nd * shade).lerp(snow, st)
		var c_mid := (nd.lerp(nl, 0.5) * shade).lerp(snow.darkened(0.05), st * 0.95)
		var c_rim := (nl * shade).lerp(snow, 0.12 * st)
		var rim: Array = []
		var rim_n: Array = []
		var rim_c: Array = []
		var mid: Array = []
		var mid_n: Array = []
		var mid_c: Array = []
		var off := rot0 + float(i) * 2.4
		for j in m:
			var a := off + TAU * float(j) / float(m) + r.rng(-0.12, 0.12)
			var rr := R * 0.78 * (1.0 if j % 2 == 0 else 0.82) * r.rng(0.8, 1.15)
			var dir := Vector3(cos(a), 0.0, sin(a))
			var nrm := (dir * 0.75 + Vector3.UP * 0.65).normalized()
			mid.append(dir * rr * 0.5 + Vector3(0, y - droop * 0.3, 0))
			mid_n.append(nrm)
			mid_c.append(c_mid)
			rim.append(dir * rr + Vector3(0, y - droop * r.rng(0.85, 1.15), 0))
			rim_n.append(nrm)
			rim_c.append(c_rim)
		Geo.strip(leaf, rim, rim_n, rim_c, mid, mid_n, mid_c, 1.0)
		Geo.cap_top(leaf, mid, mid_n, mid_c, Vector3(0, y + 0.25 + 0.1 * st, 0), Vector3.UP, c_in, 1.0)
		var nc := int(clampf(R * 5.0, 4.0, 14.0))
		for q in nc:
			var a := off + TAU * (float(q) + 0.5) / float(nc) + r.rng(-0.3, 0.3)
			var dir := Vector3(cos(a), 0.0, sin(a))
			var reach := R * r.rng(0.95, 1.3)
			var side := Vector3(-dir.z, 0.0, dir.x)
			for k in 3:
				var len := clampf(reach * 0.5, 0.7, 1.8)
				var md := reach * (0.36 + 0.31 * float(k))
				var p := dir * md + Vector3(0, y - droop * (md / R) * 0.9 + 0.08, 0)
				var along := (dir - Vector3.UP * (droop / R) * 0.7).normalized()
				var sd := side.rotated(along, r.rng(-0.45, 0.45))
				var cc := nd.lerp(nl, 0.5).lerp(nl, r.rng(0.4, 1.0)) * shade * r.rng(1.0, 1.25)
				if r.f() < 0.3 * st:
					cc = cc.lerp(snow, 0.65)
				Geo.card(cards, p, sd * len * 0.42, along * len * 0.5, (dir * 0.6 + Vector3.UP * 0.8).normalized(), cc, 1.0)
				card_n += 1
	var mesh := Geo.finish(wood, 1, leaf, 1, cards, card_n)
	var tm: Material = style.tree_mat()
	var cm: Material = style.card_mat("spruce", func(): return Veg.card_texture("spruce"))
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, cm if mesh.surface_get_name(s) == "cards" else tm)
	return mesh
