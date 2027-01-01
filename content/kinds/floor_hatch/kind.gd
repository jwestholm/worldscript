extends RefCounted
## Lucka i golvet (kulverten under skolan): stålram, lucka i durkplåt fälld upp bakåt, stegens räcken som sticker upp
## ur ett svart schakt och ett svagt varmt sken underifrån. Lokalt: origo i öppningens mitt på golvet, luckan fälls mot -z.
## Variant 0: luckan sitter på ett gångjärn (noden "Hinge", vridning kring x: 0 stängd, -100° uppfälld); med
## data.closed börjar den stängd: räckena ("Rails") dolda och skenet ("Glow") släckt tills ett spel fäller upp den
## (open(root, f): f 0..1).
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
	_b(st, Vector3(0, 0.02, h - 0.1), Vector3(0.4, 0.008, 0.03), Color(0.3, 0.27, 0.12)) # översta steget
	# luckan och stegens räcken: egna noder (_glow), luckan fälls på sitt gångjärn


## Stegens räcken (upp ur schaktet vid +z, böjda handtag).
static func _rails(st: SurfaceTool) -> void:
	var h := HOLE * 0.5
	for sx: float in [-0.2, 0.2]:
		_b(st, Vector3(sx, 0.2, h - 0.06), Vector3(0.035, 0.38, 0.035), Color(0.55, 0.5, 0.2))
		_b(st, Vector3(sx, 0.36, h - 0.12), Vector3(0.035, 0.035, 0.12), Color(0.55, 0.5, 0.2))


## Luckan i gångjärnets ram (gångjärnet i origo, plattan mot +z, stängd): durkplåt med räfflor och ett handtag.
static func _lid(st: SurfaceTool) -> void:
	Geo.box(st, Vector3(0, 0, HOLE * 0.5 + 0.02), Vector3(HOLE * 0.5, 0.012, HOLE * 0.5), PLATE)
	for k: int in 6:
		var zz := -HOLE * 0.4 + k * HOLE * 0.16
		Geo.box(st, Vector3(0, 0.014, HOLE * 0.5 + 0.02 + zz), Vector3(HOLE * 0.45, 0.004, 0.008), STEEL)
	# handtaget (infällt grepp vid kanten mittemot gångjärnet)
	Geo.box(st, Vector3(0, 0.016, HOLE - 0.06), Vector3(0.09, 0.006, 0.02), STEEL)


## Schaktet (svart) och en svag, varm lampa nere i det (arbetslampan i kulverten).
static func _glow(root: Node3D, e: Dictionary, style: Object) -> void:
	if int(e.get("variant", 0)) % 2 == 1:
		return
	# schaktet: helt svart (oskuggat, så att ficklampan inte gör det grått)
	var hole := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(HOLE, HOLE)
	hole.mesh = hq
	hole.rotation.x = -PI * 0.5
	hole.position = Vector3(0, 0.014, 0) # över golvet med marginal (annars flimrar det mot golvet på avstånd)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color(0.0, 0.0, 0.0)
	hole.material_override = hm
	root.add_child(hole)
	var l := OmniLight3D.new()
	l.name = "Glow"
	l.position = Vector3(0, -0.4, 0.1) # nere i schaktet: lyser upp stegen och luckans undersida, inte golvet runt
	l.light_color = Color(1.0, 0.72, 0.4)
	l.light_energy = 0.5
	l.omni_range = 1.3
	root.add_child(l)
	var mat: Material = style.aged_mat("prop", 0.75) if style != null and style.has_method("aged_mat") else null
	var rails := MeshInstance3D.new()
	rails.name = "Rails"
	rails.mesh = _part(style, "floor_hatch:rails", _rails, mat)
	root.add_child(rails)
	var hinge := Node3D.new()
	hinge.name = "Hinge"
	hinge.position = Vector3(0, 0.03, -HOLE * 0.5 - 0.02)
	var lid := MeshInstance3D.new()
	lid.name = "Lid"
	lid.mesh = _part(style, "floor_hatch:lid", _lid, mat)
	hinge.add_child(lid)
	root.add_child(hinge)
	var closed := bool((e.get("data", {}) as Dictionary).get("closed", false))
	open(root, 0.0 if closed else 1.0)


## Fäller luckan: f 0 stängd (räckena dolda, inget sken), 1 uppfälld bakåt, lite förbi lodrätt.
static func open(root: Node3D, f: float) -> void:
	var hinge := root.get_node_or_null("Hinge") as Node3D
	if hinge != null:
		hinge.rotation.x = deg_to_rad(-100.0) * clampf(f, 0.0, 1.0)
	var rails := root.get_node_or_null("Rails") as Node3D
	if rails != null:
		rails.visible = f > 0.6
	var l := root.get_node_or_null("Glow") as OmniLight3D
	if l != null:
		l.light_energy = 0.5 * smoothstep(0.2, 1.0, f)


static func _part(style: Object, key: String, fn: Callable, mat: Material) -> ArrayMesh:
	var make := func() -> ArrayMesh:
		var st := Geo.begin()
		fn.call(st)
		var m := ArrayMesh.new()
		Geo.commit(st, m, mat)
		return m
	return style.cached(key, make) if style != null and style.has_method("cached") else make.call()


## Låda med mitt och hela mått (Geo.box tar halva).
static func _b(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	Geo.box(st, c, size * 0.5, col)
