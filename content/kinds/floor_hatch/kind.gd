extends RefCounted
## Lucka i golvet (kulverten under skolan): stålram, lucka i durkplåt fälld upp bakåt, stegens räcken som sticker upp
## ur ett svart schakt och ett svagt varmt sken underifrån. Lokalt: origo i öppningens mitt på golvet, luckan fälls mot -z.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const STEEL := Color(0.36, 0.37, 0.38)
const PLATE := Color(0.46, 0.47, 0.47)
const HOLE := 0.7


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("floor_hatch", e, style, _build, _glow)


static func _build(st: SurfaceTool, v: int, _rs: Rng.Stream) -> void:
	var h := HOLE * 0.5
	# ramen runt öppningen
	for sx: float in [-1.0, 1.0]:
		_b(st, Vector3(sx * (h + 0.04), 0.012, 0), Vector3(0.08, 0.024, HOLE + 0.16), STEEL)
		_b(st, Vector3(0, 0.012, sx * (h + 0.04)), Vector3(HOLE + 0.16, 0.024, 0.08), STEEL)
	if v % 2 == 1:
		_b(st, Vector3(0, 0.03, 0), Vector3(HOLE + 0.02, 0.012, HOLE + 0.02), PLATE)
		return
	# öppningen: golvplattan har inget hål, så schaktet är ett svart fält strax över golvet (kameran ser det
	# snett ovanifrån) med ett svagt varmt sken längst ner (_glow) och stegens räcken som sticker upp ur det
	# stegen: två räcken upp ur schaktet vid +z, böjda handtag
	for sx: float in [-0.2, 0.2]:
		_b(st, Vector3(sx, 0.2, h - 0.06), Vector3(0.035, 0.38, 0.035), Color(0.55, 0.5, 0.2))
		_b(st, Vector3(sx, 0.36, h - 0.12), Vector3(0.035, 0.035, 0.12), Color(0.55, 0.5, 0.2))
	_b(st, Vector3(0, 0.009, h - 0.1), Vector3(0.4, 0.006, 0.03), Color(0.22, 0.2, 0.1))
	# luckan, uppfälld bakåt (gångjärn vid -z), lutar lite förbi lodrätt; durkplåtens räfflor
	var lid := Basis(Vector3.RIGHT, deg_to_rad(-100.0))
	var piv := Vector3(0, 0.03, -h - 0.02)
	Geo.box(st, piv + lid * Vector3(0, 0, HOLE * 0.5), Vector3(HOLE * 0.5, 0.012, HOLE * 0.5), PLATE, lid)
	for k: int in 6:
		var zz := -HOLE * 0.4 + k * HOLE * 0.16
		Geo.box(st, piv + lid * Vector3(0, 0.014, HOLE * 0.5 + zz), Vector3(HOLE * 0.45, 0.004, 0.008), STEEL, lid)


## Skenet underifrån: en svag, varm lampa nere i schaktet (arbetslampan i kulverten).
static func _glow(root: Node3D, e: Dictionary, _style: Object) -> void:
	if int(e.get("variant", 0)) % 2 == 1:
		return
	# schaktet: helt svart (oskuggat, så att ficklampan inte gör det grått)
	var hole := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(HOLE, HOLE)
	hole.mesh = hq
	hole.rotation.x = -PI * 0.5
	hole.position = Vector3(0, 0.005, 0)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color(0.0, 0.0, 0.0)
	hole.material_override = hm
	root.add_child(hole)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.05, 0.1)
	l.light_color = Color(1.0, 0.72, 0.4)
	l.light_energy = 0.5
	l.omni_range = 1.3
	root.add_child(l)
	# skenet långt ner: några mjuka, adderade fält (inget skarpt hörn), förskjutna mot stegen
	for k: int in 3:
		var g := MeshInstance3D.new()
		var q := QuadMesh.new()
		var sz := [0.46, 0.3, 0.16][k] as float
		q.size = Vector2(sz, sz * 0.8)
		g.mesh = q
		g.rotation.x = -PI * 0.5
		g.position = Vector3(0.04, 0.006 + 0.0005 * k, 0.06)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(0.035, 0.02, 0.008)
		g.material_override = m
		root.add_child(g)


## Låda med mitt och hela mått (Geo.box tar halva).
static func _b(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	Geo.box(st, c, size * 0.5, col)
