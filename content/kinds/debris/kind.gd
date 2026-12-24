extends RefCounted
## Rasmassor på golvet: en låg hög av putsdamm och grus, oregelbundna putsflak (målade på ena sidan), tegel
## (hela och halva, med bruk kvar), läkt och brädor, och flagor som spritts ut runt högen.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("debris", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	var dust := Color(0.4, 0.38, 0.34)
	# högen av damm och grus som allt ligger i (halvt under golvet: bara en låg kulle syns)
	Geo.blob(st, Vector3(0, -0.015, 0), 0.62 + 0.05 * v, 0.1, rs, func(_d: Vector3) -> Color: return dust.darkened(rs.rng(0.0, 0.15)), 1.0, 4, 11, 0.9)
	Geo.blob(st, Vector3(rs.rng(-0.4, 0.4), -0.01, rs.rng(-0.4, 0.4)), 0.3, 0.1, rs, func(_d: Vector3) -> Color: return dust.darkened(rs.rng(0.05, 0.2)), 1.0, 3, 8, 1.0)
	var paints := [Color(0.62, 0.6, 0.52), Color(0.2, 0.32, 0.26), Color(0.55, 0.47, 0.3)]
	var n := 40 + v * 8
	for i in n:
		var r := pow(rs.rng(0.0, 1.0), 0.8) * 0.85
		var a := rs.rng(0.0, TAU)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var mound := 0.045 * maxf(0.0, 1.0 - (r * r) / 0.4) # ovanpå dammhögen
		var kind := rs.rng(0.0, 1.0)
		if kind < 0.62:
			# putsflak: tunt, oregelbundet, kanterna avbrutna; ovansidan ibland målad
			var s := rs.rng(0.04, 0.13) * (1.0 - r * 0.4)
			var th := s * rs.rng(0.18, 0.35)
			var b := Basis(Vector3.UP, rs.rng(0, TAU)) * Basis(Vector3(1, 0, 0), rs.rng(-0.5, 0.5)) * Basis(Vector3(0, 0, 1), rs.rng(-0.4, 0.4))
			var bot: Array = []
			var top: Array = []
			for k in 4:
				var ang := TAU * (float(k) + rs.rng(-0.25, 0.25)) / 4.0 + PI * 0.25
				var rr := s * rs.rng(0.6, 1.15)
				var q := Vector3(cos(ang) * rr, 0.0, sin(ang) * rr * rs.rng(0.6, 1.0))
				bot.append(p + Vector3(0, mound, 0) + b * q)
				top.append(p + Vector3(0, mound, 0) + b * (q * rs.rng(0.75, 0.95) + Vector3(0, th, 0)))
			var col := dust.lightened(rs.rng(0.0, 0.25)).darkened(rs.rng(0.0, 0.2))
			if rs.rng(0.0, 1.0) < 0.35:
				col = (paints[int(rs.f() * paints.size()) % paints.size()] as Color).darkened(rs.rng(0.0, 0.25))
			Geo.hull(st, bot, top, col)
		elif kind < 0.82:
			# tegel: helt eller avslaget, mörkt rött med grått bruk på sidorna
			var half := rs.rng(0.0, 1.0) < 0.45
			var hx := 0.125 * (rs.rng(0.45, 0.6) if half else 1.0)
			var b2 := Basis(Vector3.UP, rs.rng(0, TAU)) * Basis(Vector3(1, 0, 0), rs.rng(-0.35, 0.35))
			var bc := Color(0.42, 0.2, 0.13).lerp(Color(0.5, 0.3, 0.2), rs.rng(0.0, 1.0)).darkened(rs.rng(0.0, 0.25))
			Geo.box(st, p + Vector3(0, mound + 0.035, 0), Vector3(hx, 0.032, 0.06), bc, b2)
			if rs.rng(0.0, 1.0) < 0.6:
				Geo.box(st, p + Vector3(0, mound + 0.068, 0) + b2 * Vector3(rs.rng(-0.05, 0.05), 0, 0), Vector3(hx * rs.rng(0.4, 0.8), 0.006, 0.055), Color(0.56, 0.54, 0.5), b2)
		else:
			# grus och småbitar
			for k in 5:
				var g := p + Vector3(rs.rng(-0.08, 0.08), mound + 0.01, rs.rng(-0.08, 0.08))
				Geo.box(st, g, Vector3(rs.rng(0.008, 0.02), rs.rng(0.006, 0.012), rs.rng(0.008, 0.02)), dust.darkened(rs.rng(0.0, 0.3)), Basis(Vector3.UP, rs.rng(0, TAU)))
	# läkt och brädor (smala, råa, med spikar), några lutade mot högen
	for i in 2 + v:
		var a2 := rs.rng(0.0, TAU)
		var c := Vector3(rs.rng(-0.55, 0.55), 0.05, rs.rng(-0.55, 0.55))
		var lb := Basis(Vector3.UP, a2).rotated(Vector3(1, 0, 0).rotated(Vector3.UP, a2), rs.rng(-0.25, 0.25))
		var L := rs.rng(0.35, 0.8)
		var wood := Color(0.36, 0.28, 0.2).darkened(rs.rng(0, 0.35))
		Geo.box(st, c, Vector3(L, 0.011, 0.024), wood, lb)
		for k in 2:
			Geo.cylinder(st, c + lb * Vector3(L * (0.6 - 1.2 * k) * 0.8, 0.011, 0), c + lb * Vector3(L * (0.6 - 1.2 * k) * 0.8, 0.04, 0.005), 0.0025, 4, Color(0.3, 0.2, 0.15), false)
	# flagor spridda runt högen (tunna, ljusa ovanpå, smutsiga)
	for i in 22:
		var a3 := rs.rng(0.0, TAU)
		var r3 := rs.rng(0.5, 1.2)
		var c2 := Vector3(cos(a3) * r3, 0.004, sin(a3) * r3)
		var fc := (paints[int(rs.f() * paints.size()) % paints.size()] as Color) if rs.rng(0.0, 1.0) < 0.5 else Color(0.7, 0.68, 0.62)
		Geo.box(st, c2, Vector3(rs.rng(0.015, 0.05), 0.0015, rs.rng(0.01, 0.04)), fc.darkened(rs.rng(0.0, 0.3)), Basis(Vector3.UP, rs.rng(0, TAU)))
