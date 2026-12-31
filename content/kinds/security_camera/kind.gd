extends RefCounted
## Övervakningskamera i ett takhörn: origo i hörnet (på golvet), lokala +x och +z pekar in i rummet. Takhöjden ur
## params.ceiling_h. Huset (body, plast) sitter på en arm (bracket, metall) och tittar snett ner längs hörnets
## diagonal; linsen (lens, glas) och en röd lampa som blinkar (blink.gd). Variant 1: död, hänger i sladden, ingen lampa.
const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const Blink = preload("res://content/kinds/security_camera/blink.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var d: Dictionary = e.get("data", {})
	var h := float(p.get("ceiling_h", d.get("ceiling_h", 3.0)))
	var pan := deg_to_rad(float(p.get("pan_deg", d.get("pan_deg", 0.0))))
	var dead := v == 1
	var key := "security_camera:%d:%.2f:%.2f" % [v, h, pan]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh:
		var sts := {"bracket": Geo.begin(), "body": Geo.begin(), "lens": Geo.begin()}
		_build(sts, h, pan, dead)
		var m := ArrayMesh.new()
		var mat: Material = style.aged_mat("prop", 0.6)
		for nm: String in ["bracket", "body", "lens"]:
			Geo.commit(sts[nm], m, mat, nm)
		return m)
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	if not dead:
		var f := _frame(h, pan, dead)
		var led := MeshInstance3D.new()
		led.name = "Led"
		var sm := SphereMesh.new()
		sm.radius = 0.0035
		sm.height = 0.007
		led.mesh = sm
		led.material_override = style.cached("security_camera_led", func() -> Material:
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(1.0, 0.1, 0.06)
			lm.emission_enabled = true
			lm.emission = Color(1.0, 0.08, 0.04)
			lm.emission_energy_multiplier = 1.2 # en liten diskret lysdiod, inget sken runt den (31/12)
			return lm)
		led.position = f.origin + f.basis * Vector3(0.028, 0.03, 0.129)
		root.add_child(led)
		var l := OmniLight3D.new()
		l.name = "LedLight"
		l.light_color = Color(1.0, 0.12, 0.06)
		l.omni_range = 0.2 # lyser inte: bara ett tecken på att kameran lever (dolt när ljuset släcks utifrån)
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.position = led.position + f.basis * Vector3(0, 0, 0.05)
		root.add_child(l)
		var bl: Node3D = Blink.new()
		bl.name = "Blink"
		bl.set("led", led)
		bl.set("light", l)
		bl.set("phase", float(absi(hash(String(e.get("id", "")))) % 1000) / 1000.0 * 2.0)
		root.add_child(bl)
	return root


## Kamerahusets ram: origo där armen fäster i huset, +z framåt (mot linsen), +y upp.
static func _frame(h: float, pan: float, dead: bool) -> Transform3D:
	var mount := Vector3(0.09, h - 0.02, 0.09)
	if dead:
		# hänger i sladden: rakt ner, lite snett
		var bd := Basis(Vector3.RIGHT, deg_to_rad(80.0)).rotated(Vector3.UP, PI * 0.25 + 0.4)
		return Transform3D(bd, mount + Vector3(0.06, -0.42, 0.06))
	var b := Basis(Vector3.RIGHT, deg_to_rad(28.0)).rotated(Vector3.UP, PI * 0.25 + pan)
	# en kort arm från takhörnet (under ett högt tak lite längre, högst 0,45 m)
	return Transform3D(b, mount + Vector3(0.0, -clampf(h - 2.8, 0.14, 0.45), 0.0))


static func _build(sts: Dictionary, h: float, pan: float, dead: bool) -> void:
	var white := Color(0.86, 0.86, 0.82)
	var grey := Color(0.32, 0.32, 0.31)
	var mount := Vector3(0.09, h - 0.02, 0.09)
	var f := _frame(h, pan, dead)
	# fästplattan i taket och armen ner till huset
	Geo.box(sts["bracket"], mount + Vector3(0, 0.012, 0), Vector3(0.05, 0.008, 0.05), grey)
	if dead:
		# armen är avbruten; sladden hänger ner till huset
		Geo.cylinder(sts["bracket"], mount, mount + Vector3(0, -0.06, 0), 0.012, 6, grey)
		Geo.cylinder(sts["bracket"], mount + Vector3(0, -0.02, 0), f.origin + f.basis * Vector3(0, 0, -0.12), 0.005, 5, Color(0.08, 0.08, 0.08), false)
	else:
		Geo.cylinder(sts["bracket"], mount, f.origin + Vector3(0, 0.02, 0), 0.012, 6, grey)
		Geo.cylinder(sts["bracket"], f.origin + f.basis * Vector3(0, -0.01, -0.12), mount + Vector3(-0.03, -0.01, -0.03), 0.005, 5, Color(0.08, 0.08, 0.08), false)
	# huset: en låda längs +z, ett solskydd ovanpå
	Geo.box(sts["body"], f.origin + f.basis * Vector3(0, 0, 0.0), Vector3(0.045, 0.045, 0.12), white, f.basis)
	Geo.box(sts["body"], f.origin + f.basis * Vector3(0, 0.052, 0.03), Vector3(0.056, 0.006, 0.14), white.darkened(0.06), f.basis)
	# linsen: en svart ring och mörkt glas
	var c0 := f.origin + f.basis * Vector3(0, 0, 0.12)
	var c1 := f.origin + f.basis * Vector3(0, 0, 0.128)
	Geo.cylinder(sts["body"], c0, c1, 0.036, 14, Color(0.06, 0.06, 0.06))
	Geo.cylinder(sts["lens"], c1, c1 + f.basis * Vector3(0, 0, 0.002), 0.026, 14, Color(0.05, 0.07, 0.1) if not dead else Color(0.3, 0.32, 0.34))
