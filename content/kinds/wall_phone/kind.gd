extends RefCounted
## Väggtelefon (1950-tal), lokalt -z = väggen, origo på golvet: träplatta, svart bakelitlåda med fingerskiva,
## luren i klykan ovanpå (egen nod "Handset", så att den kan skallra när det ringer) och spiralsladd.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")

const Y := 1.45 # lådans mitt över golvet
const BAKELIT := Color(0.035, 0.032, 0.03)


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("wall_phone", e, style, _build, _handset)


static func _build(st: SurfaceTool, _v: int, rs: Rng.Stream) -> void:
	# träplattan och lådan
	Geo.box(st, Vector3(0, Y + 0.02, 0.012), Vector3(0.12, 0.21, 0.012), Color(0.24, 0.15, 0.08))
	Geo.box(st, Vector3(0, Y, 0.024 + 0.05), Vector3(0.085, 0.115, 0.05), BAKELIT)
	# rundad front: en lägre låda framför, så kanterna inte blir knivskarpa
	Geo.box(st, Vector3(0, Y, 0.124 + 0.006), Vector3(0.075, 0.105, 0.006), BAKELIT)
	# fingerskivan: metallskiva med tio hål och en vit mittetikett, fingerstoppet
	var dz := 0.137
	Geo.cylinder(st, Vector3(0, Y - 0.02, dz - 0.004), Vector3(0, Y - 0.02, dz + 0.004), 0.056, 20, Color(0.52, 0.5, 0.46))
	for i in 10:
		var a := PI * 0.15 + float(i) * PI * 1.45 / 9.0
		var c := Vector3(cos(a) * 0.04, Y - 0.02 + sin(a) * 0.04, dz + 0.005)
		Geo.cylinder(st, c, c + Vector3(0, 0, 0.002), 0.009, 8, Color(0.06, 0.06, 0.06))
	Geo.cylinder(st, Vector3(0, Y - 0.02, dz + 0.005), Vector3(0, Y - 0.02, dz + 0.007), 0.019, 14, Color(0.82, 0.78, 0.68))
	Geo.box(st, Vector3(0.05, Y - 0.06, dz + 0.004), Vector3(0.004, 0.012, 0.004), Color(0.6, 0.58, 0.54))
	# klykan ovanpå
	for sx in [-0.06, 0.06]:
		Geo.box(st, Vector3(sx, Y + 0.13, 0.08), Vector3(0.008, 0.02, 0.012), BAKELIT)
	# spiralsladden från lådans sida ner och upp till lurens ände (hänger i en båge)
	var a0 := Vector3(-0.088, Y - 0.06, 0.08)
	var a1 := Vector3(-0.115, Y + 0.12, 0.085)
	var n := 260
	var prev := a0
	for i in range(1, n + 1):
		var t := float(i) / n
		var base := a0.lerp(a1, t) + Vector3(-0.03, -0.24, 0.02) * sin(PI * t)
		var ang := t * 42.0 * TAU
		var q := base + Vector3(cos(ang) * 0.007, 0.0, sin(ang) * 0.007)
		Geo.cylinder(st, prev, q, 0.0026, 4, BAKELIT.lightened(0.04), false)
		prev = q
	# lite repor i plattan (ljusare trä där folk har tagit)
	for i in 3:
		Geo.box(st, Vector3(rs.rng(-0.1, 0.1), Y + rs.rng(-0.18, 0.2), 0.025), Vector3(rs.rng(0.005, 0.02), 0.001, 0.001), Color(0.4, 0.28, 0.16))


static func _handset(root: Node3D, _e: Dictionary, style: Object) -> void:
	var mesh: ArrayMesh = style.cached("wall_phone:handset", func() -> ArrayMesh:
		var st := Geo.begin()
		# handtaget, hörluren och mikrofonen (nedåtvända koppar i ändarna)
		Geo.cylinder(st, Vector3(-0.1, 0, 0), Vector3(0.1, 0, 0), 0.016, 10, BAKELIT)
		for sx in [-0.1, 0.1]:
			Geo.cylinder(st, Vector3(sx, 0.0, 0), Vector3(sx, -0.035, 0.0), 0.03, 14, BAKELIT)
			Geo.cylinder(st, Vector3(sx, -0.035, 0), Vector3(sx, -0.037, 0.0), 0.024, 14, Color(0.09, 0.085, 0.08))
		var m := ArrayMesh.new()
		Geo.commit(st, m, style.aged_mat("prop", 0.45))
		return m)
	var mi := MeshInstance3D.new()
	mi.name = "Handset"
	mi.mesh = mesh
	mi.position = Vector3(0, Y + 0.185, 0.08)
	root.add_child(mi)
