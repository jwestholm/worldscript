extends RefCounted
## Tall: stam med rödorange övre del, kronan av några barrklumpar med barrkort.

const Geo = preload("res://engine/presentation/geo.gd")
const Veg = preload("res://content/kinds/_shared/vegetation.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("pine", variant))
	# variant 0-3: skogstall; 4-7: myrtall (låg, krokig, krona nästan ända ner)
	var stunted := variant >= 4
	var H := r.rng(15.0, 21.0)
	var crown0 := 0.3 if stunted else 0.62
	var wood := Geo.begin()
	var leaf := Geo.begin()
	var cards := Geo.begin()
	var card_n := 0
	var low: Color = style.c("bark_dark")
	var up: Color = style.c("pine_bark", Color(0.72, 0.42, 0.24))
	var snow: Color = style.c("snow")
	var st: float = style.snow_trees
	var pts: Array = []
	var radii: Array = []
	var cols: Array = []
	var lean := Vector2(r.rng(-0.6, 0.6), r.rng(-0.6, 0.6)) * (2.5 if stunted else 1.0)
	for k in 7:
		var t := float(k) / 6.0
		pts.append(Vector3(lean.x * t * t + sin(t * 7.0 + float(variant)) * 0.12, t * H * 0.92, lean.y * t * t))
		radii.append(H * 0.014 * (1.0 - 0.8 * t) + 0.03)
		var ring: Array = []
		for j in 7:
			ring.append(low.lerp(up, smoothstep(0.3, 0.6, t)).darkened(r.rng(0.0, 0.12)))
		cols.append(ring)
	Geo.tube(wood, pts, radii, 7, cols, 0.0)
	var nd: Color = style.c("needle_dark")
	var nl: Color = style.c("pine_needle", Color(0.24, 0.36, 0.16))
	var clumps := int(r.rng(8.0, 12.0))
	for i in clumps:
		var t := lerpf(crown0, 0.98, pow(float(i) / float(clumps - 1), 0.8)) + r.rng(-0.03, 0.03)
		var base := _along(pts, t)
		var a := r.rng(0.0, TAU)
		var reach := H * r.rng(0.05, 0.13) * (1.25 - t) * (1.3 if stunted else 1.0)
		var end := base + Vector3(cos(a) * reach, r.rng(0.1, 0.6), sin(a) * reach)
		Geo.tube(wood, [base, base.lerp(end, 0.5) + Vector3(0, 0.15, 0), end], [0.08, 0.05, 0.03], 4,
			[[up, up, up, up], [up, up, up, up], [up, up, up, up]], 0.0)
		var cc := nd.lerp(nl, r.rng(0.3, 0.8))
		var rad := r.rng(0.8, 1.35) * (1.25 - t * 0.4)
		var cf := func(n: Vector3) -> Color:
			return cc.darkened(0.3).lerp(cc, clampf(n.y * 0.5 + 0.5, 0.0, 1.0)).lerp(snow, smoothstep(0.4, 0.9, n.y) * st)
		Geo.blob(leaf, end, rad * 0.7, 0.8, r, cf, 1.0)
		for q in 16:
			var d := Vector3(r.rng(-1.0, 1.0), r.rng(-0.2, 0.7), r.rng(-1.0, 1.0)).normalized()
			var pp := end + d * rad * r.rng(0.5, 1.05) * Vector3(1.0, 0.85, 1.0)
			var side := Vector3(-d.z, 0, d.x).normalized()
			var along := (d * Vector3(1, 0.0, 1) + Vector3(0, r.rng(-0.7, 0.9), 0)).normalized()
			var col := cc.lightened(r.rng(0.0, 0.15))
			if r.f() < 0.3 * st:
				col = col.lerp(snow, 0.65)
			Geo.card(cards, pp, side * 0.6, along * 0.7, (d * 0.5 + Vector3.UP * 0.8).normalized(), col, 1.0)
			card_n += 1
	var mesh := Geo.finish(wood, 1, leaf, 1, cards, card_n)
	var tm: Material = style.tree_mat()
	var cm: Material = style.card_mat("spruce", func(): return Veg.card_texture("spruce"))
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, cm if mesh.surface_get_name(s) == "cards" else tm)
	return mesh


static func _along(pts: Array, t: float) -> Vector3:
	var f := t * float(pts.size() - 1)
	var i := clampi(int(floor(f)), 0, pts.size() - 2)
	return (pts[i] as Vector3).lerp(pts[i + 1], f - float(i))
