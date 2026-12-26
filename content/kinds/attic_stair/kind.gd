extends RefCounted
## Vindstrappa och förråd (lokalt: väggen vid -z, rummet åt +z, origo på golvet mitt under föremålet).
##   0: brant vindstrappa längs väggen: steget längst ned vid +x, luckan i taket ovanför -x-änden. Vangstycken,
##      nötta målade steg utan sättsteg (man ser väggen genom dem), ledstång på öppna sidan, luckans karm och
##      det mörka hålet upp mot vinden, luckan uppfälld mot vindsbjälken.
##   1: förrådshyllor: två hyllplan mot väggen med kartonger, en gammal resväska och hattaskar.
## data: h = takhöjd (trappans topp), run = trappans längd längs väggen.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")

const W := 0.66      # trappans bredd (ut från väggen)


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 1)
	var d: Dictionary = e.get("data", {})
	var h := clampf(float(d.get("h", 2.5)), 1.5, 4.0)
	var run := clampf(float(d.get("run", 1.7)), 0.8, 3.5)
	var key := "attic_stair:%d:%.2f:%.2f" % [v, h, run]
	return Prop.instance_aged(e, style, key, func() -> ArrayMesh: return build(v, h, run, style))


static func build(v: int, h: float, run: float, style: Object) -> ArrayMesh:
	var S := F.surfaces()
	if v == 0:
		_stair(S, h, run)
	else:
		_shelves(S, h)
	return F.commit(S, style, 0.45)


static func _stair(S: Dictionary, h: float, run: float) -> void:
	var wd: SurfaceTool = S["wood"]
	S["paint_col"] = [0.5, 0.53, 0.52]
	S["paint_cond"] = 0.55
	var pt: SurfaceTool = S["paint"]
	var wood := Color(0.36, 0.22, 0.12)
	var dark := Color(0.2, 0.12, 0.07)
	var z0 := -0.4 + 0.02             # väggsidan
	var z1 := z0 + W                  # öppna sidan
	var xb := run * 0.5               # trappans fot
	var xt := -run * 0.5              # under luckan
	var slope := Vector3(xt - xb, h, 0.0)
	var L := slope.length()
	var dirv := slope / L
	var nrm := Vector3(-dirv.y, dirv.x, 0.0) # vinkelrätt mot lutningen (uppåt-ut)
	if nrm.y < 0.0:
		nrm = -nrm
	var bas := Basis(dirv, nrm, Vector3(0, 0, 1))
	# vangstycken: plankor längs lutningen, 3,5 x 20 cm
	for z: float in [z0 + 0.02, z1 - 0.02]:
		var c := Vector3((xb + xt) * 0.5, h * 0.5, z) + nrm * 0.02
		Geo.box(wd, c, Vector3(L * 0.5 + 0.06, 0.1, 0.018), wood, bas)
	# steg: utan sättsteg, nötta mitt på
	var n := maxi(6, int(round(h / 0.215)))
	for i in range(1, n):
		var t := float(i) / float(n)
		var y := h * t
		var x := lerpf(xb, xt, t)
		Geo.box(pt, Vector3(x - 0.04, y - 0.014, (z0 + z1) * 0.5), Vector3(0.12, 0.014, W * 0.5 - 0.035), Color.WHITE)
		# nötning: mörk fläck i gångstråket (vertexfärgen dämpar)
		Geo.box(wd, Vector3(x - 0.04, y + 0.0005, (z0 + z1) * 0.5 + 0.05), Vector3(0.07, 0.0012, 0.14), dark)
	# ledstång på öppna sidan: stolpe vid foten, rund stång längs lutningen
	var top := Vector3(xt + 0.15, h - 0.05, z1 + 0.03)
	var foot := Vector3(xb - 0.05, 0.95, z1 + 0.03)
	Geo.box(wd, Vector3(xb + 0.03, 0.5, z1 + 0.03), Vector3(0.035, 0.5, 0.035), wood)
	F.rod(wd, [foot, top], 0.022, wood)
	# fästen till väggsidan: en rund järnstång som ledstång på väggen
	var ir: SurfaceTool = S["iron"]
	F.rod(ir, [Vector3(xb - 0.1, 0.95, z0 + 0.06), Vector3(xt + 0.25, h - 0.1, z0 + 0.06)], 0.012, Color(0.1, 0.1, 0.1))
	# luckan: karm i taket och ett mörkt hål, luckan uppfälld (snett uppåt längs väggen)
	var hx := xt + 0.1
	var hz := (z0 + z1) * 0.5
	var hl := 0.5
	var hw := W * 0.5 + 0.06
	for s: float in [-1.0, 1.0]:
		Geo.box(wd, Vector3(hx + s * hl, h - 0.04, hz), Vector3(0.035, 0.05, hw), wood)
		Geo.box(wd, Vector3(hx, h - 0.04, hz + s * hw), Vector3(hl, 0.05, 0.035), wood)
	# hålet: svart schakt uppåt (vinden ovanför är mörk)
	Geo.box(S["cloth"], Vector3(hx, h + 0.35, hz), Vector3(hl - 0.03, 0.35, hw - 0.03), Color(0.01, 0.01, 0.01))
	# luckan själv, uppfälld 100 grader kring kanten vid -x
	var lb := Basis(Vector3(0, 0, 1), deg_to_rad(-100.0))
	var hinge := Vector3(hx - hl, h, hz)
	Geo.box(wd, hinge + lb * Vector3(hl, 0.02, 0), Vector3(hl, 0.02, hw - 0.04), wood.darkened(0.1), lb)
	for k in 3:
		Geo.box(wd, hinge + lb * Vector3(hl * (0.25 + 0.75 * float(k)), 0.045, 0), Vector3(0.035, 0.012, hw - 0.07), wood.darkened(0.25), lb)


static func _shelves(S: Dictionary, h: float) -> void:
	var wd: SurfaceTool = S["wood"]
	var cl: SurfaceTool = S["cloth"]
	var wood := Color(0.42, 0.29, 0.17)
	var hw := 0.9
	var dz := 0.4
	var zc := -0.4 + dz * 0.5
	for sx: float in [-1.0, 1.0]:
		Geo.box(wd, Vector3(sx * hw, minf(h, 2.1) * 0.5, zc), Vector3(0.02, minf(h, 2.1) * 0.5, dz * 0.5), wood)
	var levels := [0.08, 0.95, 1.8]
	for y: float in levels:
		Geo.box(wd, Vector3(0, y, zc), Vector3(hw, 0.015, dz * 0.5), wood)
	# kartonger, väska, hattaskar: bestämd ordning (inget slumpfrö behövs)
	var box_c := [Color(0.55, 0.43, 0.3), Color(0.5, 0.4, 0.29), Color(0.6, 0.5, 0.36)]
	Geo.box(cl, Vector3(-0.5, 0.095 + 0.17, zc), Vector3(0.28, 0.17, 0.17), box_c[0])
	Geo.box(cl, Vector3(0.05, 0.095 + 0.13, zc + 0.02), Vector3(0.22, 0.13, 0.15), box_c[1])
	Geo.box(cl, Vector3(-0.48, 0.095 + 0.34 + 0.1, zc), Vector3(0.22, 0.1, 0.14), box_c[2])
	# resväska: brun läder med remmar och mässingslås
	var suit := Vector3(0.52, 0.095 + 0.11, zc + 0.02)
	Geo.box(S["gloss"], suit, Vector3(0.3, 0.11, 0.17), Color(0.32, 0.18, 0.09))
	for s: float in [-1.0, 1.0]:
		Geo.box(cl, suit + Vector3(s * 0.15, 0, 0), Vector3(0.02, 0.112, 0.172), Color(0.2, 0.12, 0.06))
		Geo.box(S["brass"], suit + Vector3(s * 0.08, 0.06, 0.172), Vector3(0.018, 0.015, 0.004), Color.WHITE)
	# hattaskar på mellanhyllan
	for k in 2:
		var c := Vector3(-0.35 + float(k) * 0.45, 0.965, zc)
		F.lathe(cl, c, c + Vector3(0, 0.2 - float(k) * 0.04, 0), [Vector2(0.0, 0.16), Vector2(1.0, 0.16)], Color(0.55, 0.32, 0.33) if k == 0 else Color(0.35, 0.4, 0.46), 18)
	# en hög med tidningar och en lampa överst
	for k in 6:
		Geo.box(cl, Vector3(0.6, 0.965 + 0.012 + float(k) * 0.022, zc + 0.01 * float(k % 2)), Vector3(0.2, 0.01, 0.14), Color(0.78, 0.74, 0.62).darkened(float(k) * 0.03))
	Geo.box(cl, Vector3(-0.3, 1.815 + 0.12, zc), Vector3(0.3, 0.12, 0.16), box_c[1])
