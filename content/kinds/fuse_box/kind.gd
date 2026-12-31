extends RefCounted
## Elcentral på väggen (lokalt -z = väggen): plåtskåp med luckan öppen, säkringar och mätare. Två ytor: body (plåten,
## bucklas och slår gnistor) och fuses (monteringsplåten, säkringarna och mätaren: spricker, kortsluter med gnistor och
## rök). Ett spel kan
## knyta en händelse till att den går sönder (NATTRONDEN: "on_break", ljuset går).
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var mesh: ArrayMesh = style.cached("fuse_box:%d" % v, func() -> ArrayMesh:
		var body := Geo.begin()
		var fuses := Geo.begin()
		_build(body, fuses, Geo.stream(hash("fuse_box") + v * 7919))
		var m := ArrayMesh.new()
		var mat: Material = style.aged_mat("prop", 0.75)
		Geo.commit(body, m, mat, "body")
		Geo.commit(fuses, m, mat, "fuses")
		return m)
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _build(body: SurfaceTool, fuses: SurfaceTool, rs: Rng.Stream) -> void:
	var plate := Color(0.5, 0.52, 0.5)
	var dark := Color(0.2, 0.2, 0.19)
	var hw := 0.4
	var hh := 0.5
	var cy := 1.4
	var z0 := -0.02 # baksidan mot väggen (posten står ett par cm från väggens mitt)
	var d := 0.06 # grunda sidor: säkringarna sticker ut och syns (och träffas) snett från sidan också
	# skåpet: bakstycke och fyra sidor (framsidan öppen). Bakstycket (monteringsplåten) hör till säkringarna: en kula
	# in i det öppna skåpet kortsluter det, var den än tar
	Geo.box(fuses, Vector3(0, cy, z0 + 0.006), Vector3(hw - 0.012, hh - 0.012, 0.006), dark)
	Geo.box(body, Vector3(-hw + 0.006, cy, z0 + d * 0.5), Vector3(0.006, hh, d * 0.5), plate)
	Geo.box(body, Vector3(hw - 0.006, cy, z0 + d * 0.5), Vector3(0.006, hh, d * 0.5), plate)
	Geo.box(body, Vector3(0, cy + hh - 0.006, z0 + d * 0.5), Vector3(hw, 0.006, d * 0.5), plate)
	Geo.box(body, Vector3(0, cy - hh + 0.006, z0 + d * 0.5), Vector3(hw, 0.006, d * 0.5), plate)
	# luckan: uppslagen nästan mot väggen (gångjärnen till vänster), sticker inte ut i en smal gång
	var a := deg_to_rad(158.0)
	var dx := Vector3(cos(a), 0.0, sin(a))
	var hinge := Vector3(-hw, cy, z0 + d)
	var b := Basis(dx, Vector3.UP, dx.cross(Vector3.UP))
	Geo.box(body, hinge + dx * hw, Vector3(hw, hh, 0.008), plate.darkened(0.08), b)
	Geo.box(body, hinge + dx * (hw * 1.75) + b.z * 0.015, Vector3(0.012, 0.05, 0.01), dark, b) # handtaget
	# kablar upp mot taket
	for i in 4:
		Geo.cylinder(body, Vector3(-0.24 + i * 0.12, cy + hh, z0 + 0.05), Vector3(-0.24 + i * 0.12 + rs.rng(-0.03, 0.03), 2.6, z0 + 0.04), 0.012, 6, Color(0.12, 0.12, 0.12), false)
	# säkringarna: tre rader dvärgbrytare på skenor, en huvudbrytare med röd spak, mätaren överst
	for row in 3:
		var y := cy - 0.28 + row * 0.2
		Geo.box(body, Vector3(0, y, z0 + 0.02), Vector3(hw - 0.04, 0.012, 0.008), Color(0.7, 0.7, 0.68))
		for i in 12:
			var x := -hw + 0.08 + i * 0.054
			var off := rs.rng(0, 1) < 0.18
			Geo.box(fuses, Vector3(x, y, z0 + 0.075), Vector3(0.025, 0.07, 0.045), Color(0.86, 0.85, 0.8).darkened(rs.rng(0.0, 0.12)))
			Geo.box(fuses, Vector3(x, y + (-0.014 if off else 0.014), z0 + 0.126), Vector3(0.008, 0.014, 0.006), dark if off else Color(0.2, 0.3, 0.6))
	Geo.box(fuses, Vector3(hw - 0.12, cy + 0.32, z0 + 0.07), Vector3(0.08, 0.1, 0.055), Color(0.15, 0.15, 0.16))
	Geo.box(fuses, Vector3(hw - 0.12, cy + 0.34, z0 + 0.127), Vector3(0.055, 0.035, 0.002), Color(0.75, 0.8, 0.78))
	Geo.box(fuses, Vector3(-hw + 0.14, cy + 0.32, z0 + 0.07), Vector3(0.07, 0.09, 0.055), Color(0.82, 0.82, 0.78))
	Geo.box(fuses, Vector3(-hw + 0.14, cy + 0.34, z0 + 0.14), Vector3(0.016, 0.038, 0.02), Color(0.75, 0.08, 0.06))
