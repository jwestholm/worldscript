extends RefCounted
## Gammal soffa från prästgården (lokalt: ryggen mot väggen vid -z, sitsen mot +z, origo på golvet mitt under).
## Snidad träram: krön med sköld och spiraler överst på ryggen, rosetter på armstödens framkant, en sarg med
## bågad underkant och snidad mitt längs framsidan, korta svarvade ben på hjul.
##   0: randig klädsel (gråa, lila och gräddvita ränder som löper uppifrån och ner).
##   1: mörkgrön sammet, knapptuftad rygg.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")
const Cane = preload("res://content/kinds/_shared/cane.gd")

const W := 1.84
const D := 0.78


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	if v == 2:
		var cushion: Color = F.color_param(p.get("cushion", []), Cane.CUSHION)
		return Prop.instance_aged(e, style, "old_sofa:rotting:%s" % str(cushion), func() -> ArrayMesh:
			var surfaces: Dictionary = F.surfaces()
			Cane.frame(surfaces, W, D, 3, cushion)
			return F.commit(surfaces, style, 0.5))
	return Prop.instance_aged(e, style, "old_sofa:%d" % v, func() -> ArrayMesh: return _build(v, style))


## Ränderna: ett mönster som upprepas var 11:e cm (gräddvit, lila, grå bred, lila, smal grå).
static func _stripes(q: Vector3) -> Color:
	var grey := Color(0.62, 0.55, 0.5)
	var lilac := Color(0.62, 0.45, 0.55)
	var cream := Color(0.9, 0.84, 0.7)
	var t := fposmod(q.x + 2.0, 0.11)
	if t < 0.022:
		return cream
	if t < 0.036:
		return lilac
	if t < 0.08:
		return grey
	if t < 0.094:
		return lilac
	if t < 0.1:
		return cream.darkened(0.05)
	return grey.darkened(0.1)


static func _build(v: int, style: Object) -> ArrayMesh:
	var S := F.surfaces()
	var wood := Color(0.28, 0.15, 0.08)
	var o := {"w": W, "d": D, "sh": 0.46, "y0": 0.17, "bh": 0.98, "ah": 0.66, "arm_w": 0.13, "back_t": 0.18, "tilt": -0.14, "hump": 0.11,
		"wood": wood, "legs": "turned", "castors": true, "show_wood": true}
	if v == 0:
		o["col"] = Color(0.62, 0.55, 0.5)
		o["col_fn"] = func(q: Vector3) -> Color: return _stripes(q)
		o["dens3"] = Vector3(75, 14, 14)
	else:
		var green := Color(0.17, 0.3, 0.15)
		o["col"] = green
		o["col_fn"] = func(q: Vector3) -> Color: return green.lightened(0.05 * sin(q.x * 27.0 + q.y * 19.0) * sin(q.z * 21.0 - q.y * 13.0))
		o["tuft_back"] = {"axis": 2, "nu": 9, "nv": 3, "depth": 0.035, "sigma": 0.03, "button": green.darkened(0.3)}
	F.upholstered(S, o)
	var wd: SurfaceTool = S["wood"]
	var hw := W * 0.5
	var hd := D * 0.5
	var iw := hw - 0.13
	# sargen längs framsidan: en bräda med bågad underkant och en snidad mittsköld
	var y0 := 0.17
	var seg := 40
	for k in seg:
		var t0 := float(k) / float(seg)
		var t1 := float(k + 1) / float(seg)
		var xa := lerpf(-iw, iw, t0)
		var xb := lerpf(-iw, iw, t1)
		var da := 0.03 + 0.025 * absf(sin(t0 * PI * 4.0)) + 0.03 * exp(-pow((t0 - 0.5) / 0.06, 2.0))
		var db := 0.03 + 0.025 * absf(sin(t1 * PI * 4.0)) + 0.03 * exp(-pow((t1 - 0.5) / 0.06, 2.0))
		var top := y0 + 0.07
		Geo.hull(wd, [Vector3(xa, top - 0.04 - da, hd + 0.002), Vector3(xb, top - 0.04 - db, hd + 0.002), Vector3(xb, top - 0.04 - db, hd + 0.022), Vector3(xa, top - 0.04 - da, hd + 0.022)],
			[Vector3(xa, top, hd + 0.002), Vector3(xb, top, hd + 0.002), Vector3(xb, top, hd + 0.022), Vector3(xa, top, hd + 0.022)], wood)
	# list ovanför sargen
	F.lathe(wd, Vector3(-iw - 0.01, y0 + 0.075, hd + 0.016), Vector3(iw + 0.01, y0 + 0.075, hd + 0.016), [Vector2(0, 0.01), Vector2(1, 0.01)], wood.darkened(0.05), 8)
	# mittskölden: rosett med blad
	var mc := Vector3(0, y0 + 0.02, hd + 0.024)
	F.lathe(wd, mc - Vector3(0, 0, 0.004), mc + Vector3(0, 0, 0.02), [Vector2(0, 0.035), Vector2(0.4, 0.034), Vector2(0.7, 0.022), Vector2(1, 0.008)], wood.lightened(0.05), 14)
	for sx: float in [-1.0, 1.0]:
		F.rod(wd, F.spiral(mc + Vector3(sx * 0.075, 0.0, 0.0), Vector3(sx, 0, 0), Vector3.UP, PI, PI * 2.7, 0.04, 0.01, 14), 0.008, wood.lightened(0.05), 6)
		F.rod(wd, [mc + Vector3(sx * 0.035, 0.01, 0), mc + Vector3(sx * 0.12, 0.03, -0.004), mc + Vector3(sx * 0.2, 0.025, -0.008)], 0.007, wood.lightened(0.03), 6)
	# två mittben bak och fram (lång soffa)
	for sz: float in [-1.0, 1.0]:
		var b := Vector3(0, 0.035, sz * (hd - 0.06))
		F.lathe(wd, b, b + Vector3(0, y0 - 0.025, 0), [Vector2(0, 0.016), Vector2(0.4, 0.026), Vector2(0.8, 0.03), Vector2(1, 0.03)], wood, 12)
	return F.commit(S, style, 0.5)
