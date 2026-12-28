extends RefCounted
## Skjutbord utomhus: en ljus, grovt hyvlad planka på två sågbockar. data.height_m är plankans ovansida (35 cm
## till 2,6 m: höga bockar med stag), data.width_m plankans längd. Föremål ställs på den med lift_m = height_m.
## Ljust trä: skjutbanans kamera ser hålen i det. Origo mitt under plankan på marken.

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")

const PLANK := Color(0.86, 0.76, 0.6)
const LEG := Color(0.8, 0.7, 0.55)


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var hm := clampf(float(p.get("height_m", 0.9)), 0.3, 3.0)
	var wm := clampf(float(p.get("width_m", 2.4)), 0.8, 5.0)
	var key := "target_stand:%.2f:%.2f" % [hm, wm]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(hm, wm, style)) if style != null and style.has_method("cached") else _build(hm, wm, style)
	var root := Node3D.new()
	root.add_child(H.mi(mesh))
	return root


static func _build(hm: float, wm: float, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var wood := parts.get_st("pine")
	var t := 0.045
	# plankan: två brädor kant i kant (ingen springa: det som står mitt på, och vattnet ur en flaska, ska inte
	# falla igenom); de rundade kanterna ger fogen
	for z: float in [-0.0825, 0.0825]:
		H.rbox(wood, Vector3(0, hm - t * 0.5, z), Vector3(wm * 0.5, t * 0.5, 0.0845), 0.006, PLANK, Basis(), 2, 2)
	# bockarna: A-ben framåt och bakåt, en tvärslå under plankan, stag på höga bockar
	var spread := clampf(hm * 0.28, 0.18, 0.6)
	for x: float in [-wm * 0.36, wm * 0.36]:
		H.rbox(wood, Vector3(x, hm - t - 0.035, 0), Vector3(0.035, 0.035, 0.22), 0.004, LEG)
		for zs: float in [-1.0, 1.0]:
			var top := Vector3(x, hm - t - 0.06, zs * 0.06)
			var foot := Vector3(x, 0.0, zs * spread)
			var mid := (top + foot) * 0.5
			var dir := (top - foot).normalized()
			var b := Basis(Vector3.RIGHT, dir, Vector3.RIGHT.cross(dir)) # benets längd längs y
			H.rbox(wood, mid, Vector3(0.03, top.distance_to(foot) * 0.5, 0.03), 0.004, LEG, b)
		if hm > 1.0:
			H.rbox(wood, Vector3(x, hm * 0.35, 0), Vector3(0.022, 0.022, spread * 0.68), 0.003, LEG)
	# en längsgående slå mellan bockarna (håller dem stadiga)
	H.rbox(wood, Vector3(0, minf(hm * 0.35, 0.4), 0), Vector3(wm * 0.36, 0.02, 0.02), 0.003, LEG)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, {"pine": PG.painted_mat(style, true, 0.25, PLANK)})
	return mesh
