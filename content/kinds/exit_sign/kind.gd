extends RefCounted
## Nödutgångsskylt över en dörr: en vit ram på väggen med en grön lysande front, vit springande gubbe på väg ut
## genom en dörröppning och en pil (variant 0 vänster, 1 höger, 2 nedåt), och ett svagt grönt sken. Lokalt: väggen
## bakom (z = Z0, fotavtryckets baksida), framsidan mot +z, skyltens mitt 2,3 m upp.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const LIT = preload("res://content/kinds/exit_sign/lit.gdshader")
const Y := 2.3
const Z0 := -0.065 # väggen (möbleringen ställer fotavtrycket, 0,08 djupt, 3 cm från väggen)
const W := 0.4
const H := 0.17
const GREEN := Color(0.05, 0.62, 0.3)
const WHITE := Color(0.95, 0.97, 0.95)


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("exit_sign", e, style, _build, _glow)


## Ramen och lådan (matt, belyses av rummet); fronten med gubben byggs i _glow (självlysande).
static func _build(st: SurfaceTool, _v: int, _rs: Rng.Stream) -> void:
	_b(st, Vector3(0, Y, Z0 + 0.03), Vector3(W + 0.03, H + 0.03, 0.06), Color(0.86, 0.86, 0.83))
	_b(st, Vector3(0, Y - H * 0.5 - 0.018, Z0 + 0.045), Vector3(W - 0.04, 0.008, 0.02), Color(0.7, 0.7, 0.68)) # ventilspringan


## Den lysande fronten: grön platta, vit gubbe som springer mot en vit dörröppning, pil. Ett svagt grönt sken.
static func _glow(root: Node3D, e: Dictionary, _style: Object) -> void:
	var v := int(e.get("variant", 0)) % 3
	var st := Geo.begin()
	var z := Z0 + 0.0615
	Geo.quad(st, Vector3(0, Y, z), Vector3(W * 0.5, 0, 0), Vector3(0, H * 0.5, 0), GREEN)
	var dirx := -1.0 if v == 0 else 1.0
	# ordningen i gubbens riktning: gubben, dörröppningen, pilen (ISO 7010: pilen på den sida man ska gå)
	var dx := dirx * -0.012
	for q: Array in [[Vector3(dx, Y, 0), Vector3(0.006, 0.055, 0)], [Vector3(dx + dirx * 0.045, Y, 0), Vector3(0.006, 0.055, 0)],
			[Vector3(dx + dirx * 0.0225, Y + 0.055, 0), Vector3(0.0285, 0.006, 0)]]:
		Geo.quad(st, (q[0] as Vector3) + Vector3(0, 0, z + 0.001), Vector3((q[1] as Vector3).x, 0, 0), Vector3(0, (q[1] as Vector3).y, 0), WHITE)
	# gubben: huvud, lutande bål, armar och ben i språng (mot dörren). Speglad (åt vänster) byts u och v, annars
	# vänder fyrkanten baksidan utåt
	var gx := -dirx * 0.092
	var seg := func(a: Vector2, b: Vector2, w: float) -> void:
		var d := b - a
		var n := Vector2(-d.y, d.x).normalized() * w * 0.5
		var c := (a + b) * 0.5
		var u3 := Vector3(d.x * 0.5 * dirx, d.y * 0.5, 0)
		var v3 := Vector3(n.x * dirx, n.y, 0)
		var c3 := Vector3(gx + c.x * dirx, Y + c.y, z + 0.002)
		if dirx < 0.0:
			Geo.quad(st, c3, v3, u3, WHITE)
		else:
			Geo.quad(st, c3, u3, v3, WHITE)
	var hc := Vector3(gx + 0.018 * dirx, Y + 0.052, z + 0.002) # huvudet: en rund skiva
	for k: int in 10:
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 1) / 10.0
		Geo.tri(st, hc, hc + Vector3(cos(a0), sin(a0), 0) * 0.012, hc + Vector3(cos(a1), sin(a1), 0) * 0.012, Vector3(0, 0, 1), WHITE)
	seg.call(Vector2(0.012, 0.036), Vector2(-0.006, -0.008), 0.016)   # bålen
	seg.call(Vector2(0.008, 0.028), Vector2(0.034, 0.012), 0.009)     # främre armen
	seg.call(Vector2(0.006, 0.026), Vector2(-0.022, 0.016), 0.009)    # bakre armen
	seg.call(Vector2(-0.006, -0.008), Vector2(0.02, -0.03), 0.011)    # främre låret
	seg.call(Vector2(0.02, -0.03), Vector2(0.024, -0.058), 0.01)      # främre smalbenet
	seg.call(Vector2(-0.006, -0.008), Vector2(-0.03, -0.028), 0.011)  # bakre låret
	seg.call(Vector2(-0.03, -0.028), Vector2(-0.046, -0.048), 0.01)   # bakre smalbenet
	# pilen bortom dörren, åt samma håll som gubben springer (nedåt: dörren är under skylten)
	var ax := dirx * 0.123
	if v == 2:
		Geo.quad(st, Vector3(ax, Y + 0.012, z + 0.002), Vector3(0.007, 0, 0), Vector3(0, 0.03, 0), WHITE)
		Geo.tri(st, Vector3(ax - 0.028, Y - 0.016, z + 0.002), Vector3(ax + 0.028, Y - 0.016, z + 0.002), Vector3(ax, Y - 0.05, z + 0.002), Vector3(0, 0, 1), WHITE)
	else:
		Geo.quad(st, Vector3(ax - dirx * 0.012, Y, z + 0.002), Vector3(0.03, 0, 0), Vector3(0, 0.007, 0), WHITE)
		Geo.tri(st, Vector3(ax + dirx * 0.014, Y + 0.028, z + 0.002), Vector3(ax + dirx * 0.014, Y - 0.028, z + 0.002), Vector3(ax + dirx * 0.05, Y, z + 0.002), Vector3(0, 0, 1), WHITE)
	var mesh := ArrayMesh.new()
	var m := ShaderMaterial.new()
	m.shader = LIT
	m.set_shader_parameter("on", 1.0)
	# ytan heter screen: skjuts den sönder spricker den som en skärm och slocknar (och lampan med den)
	Geo.commit(st, mesh, m, "screen")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	var l := OmniLight3D.new()
	l.position = Vector3(0, Y - 0.15, Z0 + 0.35)
	l.light_color = Color(0.3, 1.0, 0.55)
	l.light_energy = 0.3
	l.omni_range = 2.2
	l.shadow_enabled = false
	root.add_child(l)


## Låda med mitt och hela mått (Geo.box tar halva).
static func _b(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	Geo.box(st, c, size * 0.5, col)
