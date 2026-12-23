extends RefCounted
## Vattenyta: platt skiva med oregelbunden kant. Vinter: is (och snö vid riktig snö).

const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var r: float = p["radius_m"]
	var rs := Geo.stream(hash(e["id"]))
	var wob: Array = p["wobble"]
	if wob.size() != 4:
		wob = [0.12, rs.rng(0.0, 6.0), 0.06, rs.rng(0.0, 6.0)]
	var st := Geo.begin()
	var n := 28
	var pts: Array = []
	for i in n:
		var a := TAU * float(i) / float(n)
		var k := 1.0 + float(wob[0]) * sin(a * 3.0 + float(wob[1])) + float(wob[2]) * sin(a * 5.0 + float(wob[3]))
		pts.append(Vector3(cos(a) * r * k, 0.0, sin(a) * r * k))
	for i in n:
		Geo.tri(st, Vector3.ZERO, pts[i], pts[(i + 1) % n], Vector3.UP, Color(1, 1, 1), 0.3)
	var mesh := ArrayMesh.new()
	var frozen: bool = style.snow_ground > 0.5 or style.season_id == "season.winter"
	Geo.commit(st, mesh, _mat(style, frozen))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root := Node3D.new()
	root.add_child(mi)
	return root


static func _mat(style: Object, frozen: bool) -> Material:
	return style.cached("water:%s" % frozen, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		if frozen:
			m.albedo_color = (style.c("snow") as Color).lerp(Color(0.6, 0.68, 0.74), 0.4 if style.snow_ground < 0.9 else 0.1)
			m.roughness = 0.35
		else:
			m.albedo_color = Color(0.04, 0.05, 0.04)
			m.roughness = 0.03
			m.metallic_specular = 0.9
		return m)
