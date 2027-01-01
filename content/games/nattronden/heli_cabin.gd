extends RefCounted
## NATTRONDEN: helikopterns kabin och cockpit inifrån (introt) och den bakre kroppen utanpå, av enkla former i ett
## fåtal meshar med vertexfärger. Efter en medeltung transporthelikopter (UH-60 Black Hawk, Hkp 16):
## - kabinen: quiltad ljudisolering på väggar och tak mellan spanten, golv med halkskydd och surrningsringar och
##   luckan till lastkroken, truppstolar på stolpar mellan golv och tak (Martin-Baker-stolarna i UH-60M) med
##   fyrpunktsbälten, skyttens stol vid främre fönstret, FRIES-bommen för snabbfirning mitt över dörren (repet
##   sitter i dess yttre ände, Skycore), utlösarhandtaget på väggen, kablar och klammor i taket, taklampor,
##   headset med spiralsladd, brandsläckare, förbandsväska, repväskan vid dörren, tröskelns varningsrand,
##   skjutdörren uppskjuten bakåt utanpå och dess skenor
## - cockpit: fyra skärmar i instrumentpanelen (attityd, karta, motor), reservinstrument, bländskydd med
##   varningslampor, mittkonsol med radiopaneler, takpanel med säkringar och brytare, pansrade stolar med
##   sidoskydd, spakar och pedaler, vindrutor med torkare och kompass, piloten med hjälm, visir, fäste för
##   mörkerglasögon, batteripack och mikrofon; andrepilotens tomma stol med bältet och hjälmväskan
## Helikopterns rum: x åt höger (dörren), y upp, -z framåt. Kabinens golv y -0.46, tak 1.08.

const Geo = preload("res://engine/presentation/geo.gd")

const F := -0.46       # kabingolvets ovansida
const C := 1.08        # kabintakets undersida
const XL := -0.99      # vänster vägg (insida)
const XR := 0.97       # dörrstolparnas insida (höger)
const ZB := 1.39       # bakre väggen (insida)
const ZF := -1.59      # skottväggen mot cockpit (kabinsidan)
const DZ0 := -1.0      # dörröppningen längs z
const DZ1 := 0.975
const DOOR_TOP := 0.98
const CF := -0.44      # cockpitgolvet
const PX := 0.45       # pilotens stol (höger), andrepiloten på -PX

const QUILT := Color(0.29, 0.3, 0.26)
const RIB := Color(0.34, 0.36, 0.34)
const FLOOR := Color(0.19, 0.2, 0.19)
const SEAT := Color(0.3, 0.31, 0.22)
const WEB := Color(0.2, 0.21, 0.15)
const BELT := Color(0.07, 0.07, 0.07)
const METAL := Color(0.56, 0.57, 0.55)
const DARK := Color(0.09, 0.095, 0.09)
const PANEL := Color(0.12, 0.13, 0.13)
const YEL := Color(0.85, 0.66, 0.08)
const SUIT := Color(0.22, 0.24, 0.19)
const VEST := Color(0.13, 0.14, 0.1)


## Bygger allt som barn till h. body: kroppens material (den bakre kroppen, dörren, skenorna).
static func build(h: Node3D, body: Material) -> void:
	var st := Geo.begin()    # matt: quilt, golv, stolar, paneler, piloten
	var mt := Geo.begin()    # metall: stolpar, bommen, ringar, spakar
	var gl := Geo.begin()    # lyser: lampor, bakbelysta remsor, knappar
	var gs := Geo.begin()    # glas: vindrutor och fönster (svag spegling)
	var hb := Geo.begin()    # kroppen utanpå
	_cabin_shell(st, mt, gs)
	_cabin_floor(st, mt)
	_cabin_ceiling(st, mt, gl)
	for i: int in 4:
		_troop_seat(st, mt, Vector3(-0.76 + 0.45 * i, F, ZB - 0.22), Vector3(0, 0, -1))
	_troop_seat(st, mt, Vector3(XL + 0.26 + 0.2, F, -1.25), Vector3(-1, 0, 0)) # skytten, mot fönstret
	_door_area(st, mt, gl)
	_bulkhead_gear(st, mt, gl)
	_headset(st, mt, Vector3(0.84, 0.36, ZF + 0.07), 0.0)
	_headset(st, mt, Vector3(-0.32, 0.58, 0.95), 0.6)
	_coil(mt, Vector3(-0.32, C, 0.95), Vector3(-0.32, 0.66, 0.95), DARK)
	_headset(st, mt, Vector3(0.5, 0.62, 0.9), -0.4)
	_coil(mt, Vector3(0.5, C, 0.9), Vector3(0.5, 0.7, 0.9), DARK)
	_ready_light(st, h)
	_straps(st, mt)
	_cockpit(st, mt, gl, gs, h)
	_seat_pilot(st, mt, PX, false)
	_seat_pilot(st, mt, -PX, true)
	_pilot(st, mt, h)
	_aft_body(hb)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, _mat(0.85, 0.0), "kabin")
	Geo.commit(mt, mesh, _mat(0.42, 0.65), "metall")
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	Geo.commit(gl, mesh, glow, "lampor")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.6, 0.7, 0.75, 0.07)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic_specular = 0.9
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	Geo.commit(gs, mesh, glass, "glas")
	Geo.commit(hb, mesh, body, "kropp")
	var mi := MeshInstance3D.new()
	mi.name = "Kabin"
	mi.mesh = mesh
	h.add_child(mi)
	_screens(h)
	_placards(h)
	# den främre taklampans röda sken (mörkeranpassat) över skottväggen
	var red := OmniLight3D.new()
	red.light_color = Color(1.0, 0.18, 0.1)
	red.light_energy = 0.22
	red.omni_range = 1.5
	red.position = Vector3(0.0, C - 0.12, -0.95)
	h.add_child(red)
	# skärmarnas och panelens sken i cockpit (projektorn 31/12: cockpit var nästan svart, bara hjälmens glans syntes)
	var glow_l := OmniLight3D.new()
	glow_l.light_color = Color(0.45, 0.95, 0.65)
	glow_l.light_energy = 0.75
	glow_l.omni_range = 1.3
	glow_l.position = Vector3(0.3, 0.2, -2.8) # framför instrumentbrädan, under taket (taket lyste grönt)
	h.add_child(glow_l)


static func _mat(rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	return m


## Låda: mitt, hela mått, rotation.
static func _b(st: SurfaceTool, c: Vector3, size: Vector3, col: Color, b: Basis = Basis()) -> void:
	Geo.box(st, c, size * 0.5, col, b)


static func _cyl(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, sides: int = 8) -> void:
	Geo.cylinder(st, a, b, r, sides, col, true)


## Band (rem) från a till b: bredd w tvärs (längs side), tjocklek t.
static func _strap(st: SurfaceTool, a: Vector3, b: Vector3, side: Vector3, w: float, t: float, col: Color) -> void:
	var y := b - a
	var ln := y.length()
	if ln < 1e-4:
		return
	var yn := y / ln
	var xn := (side - yn * side.dot(yn)).normalized()
	var zn := xn.cross(yn)
	_b(st, (a + b) * 0.5, Vector3(w, ln, t), col, Basis(xn, yn, zn))


## Triangel med färg per hörn (ca i a och b, cc i c), framsidan mot n.
static func _tri2(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cc: Color) -> void:
	var fn := (b - a).cross(c - a)
	var p := [a, b, c]
	var cs := [ca, ca, cc]
	if fn.dot(n) > 0.0: # Geo: framsidan är medurs sett från normalen
		p = [a, c, b]
		cs = [ca, cc, ca]
	var q0: Vector3 = p[0]
	var nn: Vector3 = ((p[1] as Vector3) - q0).cross((p[2] as Vector3) - q0).normalized() * -1.0
	for i: int in 3:
		st.set_normal(nn)
		st.set_color(Geo.lin(cs[i], 1.0))
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p[i])


## Quiltad ljudisolering: rektangeln med hörnet o och axlarna u, v (meter), normal n in i kabinen, delad i celler
## om ca cell m. Varje cell är en låg pyramid (mitten puffar ut) med mörkare sömmar. holes: Rect2 i (u, v)-meter
## där inga celler läggs (fönster, öppningar).
static func _quilt(st: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, n: Vector3, col: Color, holes: Array = [], cell: float = 0.2, puff: float = 0.009) -> void:
	var nu := maxi(1, roundi(u.length() / cell))
	var nv := maxi(1, roundi(v.length() / cell))
	var du := u / nu
	var dv := v / nv
	var lu := u.length() / nu
	var lv := v.length() / nv
	var seam := col.darkened(0.4)
	for i: int in nu:
		for j: int in nv:
			var cell_r := Rect2(i * lu, j * lv, lu, lv)
			var skip := false
			for hr: Rect2 in holes:
				if hr.intersects(cell_r.grow(-0.01)):
					skip = true
					break
			if skip:
				continue
			var p0 := o + n * 0.004 + du * i + dv * j
			var p1 := p0 + du
			var p2 := p1 + dv
			var p3 := p0 + dv
			var hh := fposmod(sin(float(i * 37 + j * 91) * 12.9898) * 43758.5453, 1.0)
			var cc := (p0 + p2) * 0.5 + n * puff * (0.75 + 0.5 * hh)
			var cm := col.lightened(0.07 * hh)
			_tri2(st, p0, p1, cc, n, seam, cm)
			_tri2(st, p1, p2, cc, n, seam, cm)
			_tri2(st, p2, p3, cc, n, seam, cm)
			_tri2(st, p3, p0, cc, n, seam, cm)


## Kabinens väggar: quilt mellan spanten, fönstren på vänster sida (skyttens och dörrens), karmar.
static func _cabin_shell(st: SurfaceTool, mt: SurfaceTool, gs: SurfaceTool) -> void:
	var hz := C - F
	# vänster vägg: skyttens fönster fram, skjutdörrens fönster mitt på
	var wins := [Rect2(-1.5 - ZF, 0.25 - F, 0.45, 0.55), Rect2(-0.15 - ZF, 0.3 - F, 0.6, 0.5)]
	_quilt(st, Vector3(XL, F, ZF), Vector3(0, 0, ZB - ZF), Vector3(0, hz, 0), Vector3(1, 0, 0), QUILT, wins)
	for w: Rect2 in wins:
		var z0 := ZF + w.position.x
		var y0 := F + w.position.y
		var cz := z0 + w.size.x * 0.5
		var cy := y0 + w.size.y * 0.5
		# natten ute: mörkt, lite ljusare himmel upptill (ingen glasspegling: med den såg fönstren ut som tv-skärmar)
		var hy := w.size.y * 0.5
		var hx := w.size.x * 0.5
		var x0 := XL + 0.004
		var sky := Color(0.07, 0.085, 0.12)
		var low := Color(0.015, 0.018, 0.025)
		_tri2(st, Vector3(x0, cy + hy, cz - hx), Vector3(x0, cy + hy, cz + hx), Vector3(x0, cy - hy, cz + hx), Vector3(1, 0, 0), sky, low)
		_tri2(st, Vector3(x0, cy - hy, cz + hx), Vector3(x0, cy - hy, cz - hx), Vector3(x0, cy + hy, cz - hx), Vector3(1, 0, 0), low, sky)
		# gummilisten runt rutan (smal)
		for e: Array in [[Vector3(0, hy + 0.01, 0), Vector3(0.025, 0.02, w.size.x + 0.04)],
				[Vector3(0, -hy - 0.01, 0), Vector3(0.025, 0.02, w.size.x + 0.04)],
				[Vector3(0, 0, hx + 0.01), Vector3(0.025, w.size.y, 0.02)],
				[Vector3(0, 0, -hx - 0.01), Vector3(0.025, w.size.y, 0.02)]]:
			_b(st, Vector3(XL + 0.012, cy, cz) + (e[0] as Vector3), e[1], Color(0.05, 0.05, 0.05))
	# nödutgången: gul-svart handtag vid dörrfönstret
	for k: int in 5:
		_b(st, Vector3(XL + 0.035, 0.52, 0.5 + k * 0.03), Vector3(0.025, 0.04, 0.03), YEL if k % 2 == 0 else BELT)
	# bakre väggen och skottväggen (öppningen mot cockpit: x -0.25..0.55, y -0.2..0.75)
	_quilt(st, Vector3(XL, F, ZB), Vector3(XR - XL, 0, 0), Vector3(0, hz, 0), Vector3(0, 0, -1), QUILT)
	var open_r := Rect2(-0.27 - XL, -0.22 - F, 0.84, 0.99)
	_quilt(st, Vector3(XL, F, ZF), Vector3(XR - XL, 0, 0), Vector3(0, hz, 0), Vector3(0, 0, 1), QUILT, [open_r])
	# öppningens gummilist
	for e: Array in [[Vector3(0.15, 0.76, ZF + 0.015), Vector3(0.86, 0.04, 0.03)], [Vector3(0.15, -0.21, ZF + 0.015), Vector3(0.86, 0.04, 0.03)],
			[Vector3(-0.26, 0.275, ZF + 0.015), Vector3(0.04, 0.99, 0.03)], [Vector3(0.56, 0.275, ZF + 0.015), Vector3(0.04, 0.99, 0.03)]]:
		_b(st, e[0], e[1], Color(0.06, 0.06, 0.06))
	# mörkläggningsgardinen, upprullad över öppningen, med remmar
	_cyl(st, Vector3(-0.24, 0.81, ZF + 0.05), Vector3(0.54, 0.81, ZF + 0.05), 0.045, Color(0.16, 0.17, 0.13), 10)
	for sx: float in [-0.1, 0.4]:
		_b(st, Vector3(sx, 0.81, ZF + 0.098), Vector3(0.035, 0.1, 0.006), BELT)
	# dörrstolparna (insidan)
	_quilt(st, Vector3(XR, F, ZF), Vector3(0, 0, DZ0 - ZF), Vector3(0, hz, 0), Vector3(-1, 0, 0), QUILT)
	_quilt(st, Vector3(XR, F, DZ1), Vector3(0, 0, ZB - DZ1), Vector3(0, hz, 0), Vector3(-1, 0, 0), QUILT)
	# spanten över quilten: vänster vägg, bakre väggen, skottväggen
	for z: float in [-1.0, -0.5, 0.58, 1.0]:
		_b(mt, Vector3(XL + 0.025, (F + C) * 0.5, z), Vector3(0.03, hz, 0.045), RIB)
	_b(mt, Vector3(XL + 0.025, 0.13, (ZF + ZB) * 0.5), Vector3(0.03, 0.04, ZB - ZF), RIB)
	for x: float in [-0.5, 0.0, 0.5]:
		_b(mt, Vector3(x, (F + C) * 0.5, ZB - 0.025), Vector3(0.045, hz, 0.03), RIB)
	for x: float in [-0.62, 0.78]:
		_b(mt, Vector3(x, (F + C) * 0.5, ZF + 0.025), Vector3(0.045, hz, 0.03), RIB)


## Golvet: plattor med skarvar och halkskydd, surrningsringar i rader, lastkrokens lucka, tröskelns varningsrand.
static func _cabin_floor(st: SurfaceTool, mt: SurfaceTool) -> void:
	var zc := (ZF + ZB) * 0.5
	_b(st, Vector3(0, F + 0.003, zc), Vector3(1.98, 0.006, ZB - ZF), FLOOR)
	var seam := FLOOR.darkened(0.5)
	for z: float in [-1.0, -0.4, 0.2, 0.8]:
		Geo.quad(st, Vector3(0, F + 0.0065, z), Vector3(0, 0, 0.006), Vector3(0.99, 0, 0), seam)
	Geo.quad(st, Vector3(0, F + 0.0065, zc), Vector3(0, 0, (ZB - ZF) * 0.5), Vector3(0.006, 0, 0), seam)
	# halkskyddets räfflor
	var rib := FLOOR.lightened(0.12)
	for i: int in 28:
		for j: int in 12:
			var x := XL + 0.09 + j * 0.16 + (0.08 if i % 2 == 1 else 0.0)
			if x > 0.93:
				continue
			Geo.quad(st, Vector3(x, F + 0.0068, ZF + 0.08 + i * 0.105), Vector3(0, 0, 0.004), Vector3(0.028, 0, 0), rib)
	# surrningsringar: infälld kopp och en ring som ligger ned
	for x: float in [-0.62, 0.0, 0.62]:
		for z: float in [-1.15, -0.45, 0.25, 0.95]:
			Geo.quad(st, Vector3(x, F + 0.0072, z), Vector3(0, 0, 0.04), Vector3(0.04, 0, 0), Color(0.05, 0.05, 0.05))
			for k: int in 8:
				var a := TAU * k / 8.0
				_b(mt, Vector3(x + cos(a) * 0.026, F + 0.011, z + sin(a) * 0.026), Vector3(0.022, 0.008, 0.008), METAL, Basis(Vector3.UP, -a - PI * 0.5))
	# lastkrokens lucka mitt i golvet: egen platta, gångjärn, gul-svart kant
	_b(st, Vector3(0.0, F + 0.008, -0.1), Vector3(0.5, 0.004, 0.5), Color(0.23, 0.24, 0.22))
	for k: int in 10:
		var c := YEL if k % 2 == 0 else BELT
		Geo.quad(st, Vector3(-0.225 + k * 0.05, F + 0.0105, -0.345), Vector3(0, 0, 0.01), Vector3(0.025, 0, 0), c)
		Geo.quad(st, Vector3(-0.225 + k * 0.05, F + 0.0105, 0.145), Vector3(0, 0, 0.01), Vector3(0.025, 0, 0), c)
	for sx: float in [-0.15, 0.15]:
		_b(mt, Vector3(sx, F + 0.013, -0.35), Vector3(0.08, 0.01, 0.025), METAL)
	_b(mt, Vector3(0.0, F + 0.014, 0.1), Vector3(0.07, 0.008, 0.02), METAL) # greppet
	# tröskeln: slitplåt och varningsrand längs dörrkanten
	_b(mt, Vector3(1.02, F + 0.006, (DZ0 + DZ1) * 0.5), Vector3(0.1, 0.012, DZ1 - DZ0), Color(0.48, 0.49, 0.47))
	var n := int((DZ1 - DZ0) / 0.1)
	for k: int in n:
		Geo.quad(st, Vector3(1.045, F + 0.0125, DZ0 + 0.05 + k * 0.1), Vector3(0, 0, 0.05), Vector3(0.02, 0, 0), YEL if k % 2 == 0 else BELT)


## Taket: quilt på sidorna, mittpanelen under växellådan, spant, kablar med klammor, taklampor (röd och blågrön),
## handremmar, FRIES-bommen med fästen och repets ring längst ut.
static func _cabin_ceiling(st: SurfaceTool, mt: SurfaceTool, gl: SurfaceTool) -> void:
	var mid := Rect2(-0.3 - XL, 0.0, 0.6, ZB - ZF)
	_quilt(st, Vector3(XL, C, ZF), Vector3(XR - XL, 0, 0), Vector3(0, 0, ZB - ZF), Vector3(0, -1, 0), QUILT.darkened(0.08), [mid])
	_b(st, Vector3(0, C - 0.03, (ZF + ZB) * 0.5), Vector3(0.6, 0.06, ZB - ZF), Color(0.32, 0.33, 0.31))
	for z: float in [-1.0, -0.5, 0.58, 1.0]:
		_b(mt, Vector3(0, C - 0.02, z), Vector3(1.96, 0.035, 0.045), RIB)
	# nitrader på mittpanelen
	for sx: float in [-0.27, 0.27]:
		for k: int in 26:
			Geo.quad(st, Vector3(sx, C - 0.061, ZF + 0.08 + k * 0.11), Vector3(0.006, 0, 0), Vector3(0, 0, 0.006), Color(0.45, 0.46, 0.44))
	# kablar längs taket, klammor var 40:e cm
	for side: float in [-1.0, 1.0]:
		var x0 := -0.84 if side < 0.0 else 0.82
		for k: int in 3:
			var col: Color = [Color(0.05, 0.05, 0.05), Color(0.25, 0.26, 0.24), Color(0.22, 0.24, 0.16)][k]
			_cyl(st, Vector3(x0 + k * 0.025, C - 0.03, ZF + 0.02), Vector3(x0 + k * 0.025, C - 0.03, ZB - 0.02), 0.011, col, 5)
		for k: int in 8:
			_b(mt, Vector3(x0 + 0.025, C - 0.03, ZF + 0.2 + k * 0.4), Vector3(0.1, 0.03, 0.02), METAL)
	# taklamporna: sockel och lins (röd fram, blågrön bak; mörkeranpassad belysning)
	for l: Array in [[-0.95, Color(0.9, 0.12, 0.08)], [0.75, Color(0.35, 0.85, 0.75)]]:
		var z: float = l[0]
		_b(st, Vector3(0, C - 0.07, z), Vector3(0.16, 0.025, 0.1), Color(0.2, 0.2, 0.2))
		Geo.quad(gl, Vector3(0, C - 0.084, z), Vector3(0.06, 0, 0), Vector3(0, 0, 0.035), l[1])
	# handremmar i taket
	for z: float in [-0.55, 0.0, 0.55]:
		_strap(st, Vector3(0.62, C - 0.01, z), Vector3(0.62, C - 0.2, z), Vector3(0, 0, 1), 0.035, 0.006, BELT)
		_b(st, Vector3(0.62, C - 0.21, z), Vector3(0.025, 0.025, 0.12), Color(0.1, 0.1, 0.1))
	# FRIES-bommen: rör tvärs kabinen vid dörrens mitt, utskjutet förbi tröskeln; två fästen i taket, gul spets,
	# ringen där repet sitter
	var bz := -0.25
	var by := 0.935
	_cyl(mt, Vector3(-0.38, by, bz), Vector3(1.36, by, bz), 0.034, Color(0.42, 0.43, 0.42), 10)
	_cyl(st, Vector3(1.14, by, bz), Vector3(1.3, by, bz), 0.0365, YEL, 10)
	for fx: float in [-0.3, 0.42]:
		_b(mt, Vector3(fx, (C + by) * 0.5, bz), Vector3(0.09, C - by, 0.11), Color(0.36, 0.37, 0.36))
		_b(mt, Vector3(fx, by, bz), Vector3(0.11, 0.09, 0.09), Color(0.36, 0.37, 0.36))
	_b(mt, Vector3(1.34, by, bz), Vector3(0.07, 0.08, 0.08), Color(0.3, 0.3, 0.3))
	for k: int in 8:
		var a := TAU * k / 8.0
		_b(mt, Vector3(1.34, by - 0.085 + sin(a) * 0.035, bz + cos(a) * 0.035), Vector3(0.01, 0.03, 0.01), METAL, Basis(Vector3.RIGHT, -a))


## Truppstol: o = golvet under sitsens mitt, f = vart man sitter vänd. Rörram, bakre stolpar från golv till tak,
## sitsen och ryggen i väv med remmar, fyrpunktsbälte som hänger.
static func _troop_seat(st: SurfaceTool, mt: SurfaceTool, o: Vector3, f: Vector3) -> void:
	var up := Vector3.UP
	var r := f.cross(up).normalized()
	var hs := 0.42
	var pan := o + up * hs
	var tube := Color(0.5, 0.51, 0.49)
	for s: float in [-1.0, 1.0]:
		_cyl(mt, o - f * 0.2 + r * 0.205 * s, o - f * 0.2 + r * 0.205 * s + up * (C - o.y), 0.017, tube) # stolpen
		_cyl(mt, o + f * 0.17 + r * 0.19 * s, pan + f * 0.19 + r * 0.19 * s, 0.013, tube)             # frambenet
		_cyl(mt, pan - f * 0.2 + r * 0.2 * s, pan + f * 0.2 + r * 0.2 * s, 0.012, tube)                # sidoröret
	_cyl(mt, pan + f * 0.2 - r * 0.2, pan + f * 0.2 + r * 0.2, 0.012, tube)
	_cyl(mt, pan - f * 0.2 - r * 0.2, pan - f * 0.2 + r * 0.2, 0.012, tube)
	_cyl(mt, o - f * 0.2 - r * 0.2 + up * 0.98, o - f * 0.2 + r * 0.2 + up * 0.98, 0.012, tube)
	var bs := Basis(r, up, -f)
	_b(st, pan + up * 0.004 - up * 0.012, Vector3(0.39, 0.02, 0.38), SEAT, bs)         # sitsen (hänger lite)
	_b(st, o - f * 0.195 + up * 0.72, Vector3(0.39, 0.5, 0.01), SEAT.darkened(0.15), bs)  # ryggväven
	for y: float in [0.55, 0.72, 0.89]:
		_b(st, o - f * 0.185 + up * y, Vector3(0.4, 0.06, 0.012), WEB, bs)
	# bältet: axelremmarna hänger ned över sitsen, höftbältets halvor med spännen
	for s: float in [-1.0, 1.0]:
		var top := o - f * 0.18 + up * 0.97 + r * 0.08 * s
		var knee := pan + f * 0.02 + r * 0.07 * s + up * 0.03
		_strap(st, top, knee, r, 0.045, 0.006, BELT)
		_strap(st, pan + r * 0.19 * s + up * 0.025, pan + f * 0.08 + r * 0.05 * s + up * 0.028, f, 0.045, 0.006, BELT)
		_b(mt, pan + f * 0.08 + r * 0.04 * s + up * 0.03, Vector3(0.05, 0.012, 0.045), METAL, bs)


## Spännband på golvet: två gula band som ligger i löst rullade slingor vid de bakre stolarna, med spärrspännen,
## och ett som är krokat i en surrningsring.
static func _straps(st: SurfaceTool, mt: SurfaceTool) -> void:
	var yel := Color(0.78, 0.6, 0.12)
	for c: Vector3 in [Vector3(-0.55, F + 0.008, 0.62), Vector3(0.28, F + 0.008, 0.7)]:
		var prev := Vector3.INF
		for k: int in 19:
			var a := k * 0.55
			var r := 0.12 - k * 0.0035
			var p := c + Vector3(cos(a) * r, 0.002 * (k % 3), sin(a) * r * 0.8)
			if prev != Vector3.INF:
				_strap(st, prev, p, Vector3.UP.cross(p - prev).normalized(), 0.035, 0.004, yel)
			prev = p
		_b(mt, c + Vector3(0.16, 0.012, 0.02), Vector3(0.09, 0.025, 0.05), Color(0.45, 0.46, 0.44), Basis(Vector3.UP, 0.4))
	_strap(st, Vector3(0.44, F + 0.01, 0.74), Vector3(0.62, F + 0.012, 0.95), Vector3.UP.cross(Vector3(0.18, 0, 0.21)).normalized(), 0.035, 0.004, yel)
	_b(mt, Vector3(0.62, F + 0.016, 0.95), Vector3(0.04, 0.012, 0.03), Color(0.45, 0.46, 0.44))


## Dörren: handtag på stolparna, utlösarhandtaget för FRIES, repväskan, skjutdörrens skenor, dörren uppskjuten.
static func _door_area(st: SurfaceTool, mt: SurfaceTool, _gl: SurfaceTool) -> void:
	for z: float in [DZ0 - 0.07, DZ1 + 0.07]:
		_cyl(st, Vector3(XR - 0.045, -0.05, z), Vector3(XR - 0.045, 0.72, z), 0.016, YEL)
		for y: float in [-0.05, 0.72]:
			_b(mt, Vector3(XR - 0.022, y, z), Vector3(0.045, 0.025, 0.025), METAL)
	# gummilisten runt dörröppningen
	for z: float in [DZ0, DZ1]:
		_b(st, Vector3(XR + 0.05, (F + DOOR_TOP) * 0.5, z), Vector3(0.1, DOOR_TOP - F, 0.025), Color(0.05, 0.05, 0.05))
	_b(st, Vector3(XR + 0.05, DOOR_TOP - 0.01, (DZ0 + DZ1) * 0.5), Vector3(0.1, 0.02, DZ1 - DZ0), Color(0.05, 0.05, 0.05))
	# FRIES-utlösaren: röd T på främre stolpen
	_b(st, Vector3(XR - 0.02, 0.56, -1.2), Vector3(0.03, 0.12, 0.09), Color(0.14, 0.14, 0.14))
	_b(st, Vector3(XR - 0.05, 0.56, -1.2), Vector3(0.03, 0.02, 0.1), Color(0.8, 0.08, 0.05))
	_b(st, Vector3(XR - 0.04, 0.56, -1.2), Vector3(0.025, 0.018, 0.018), Color(0.8, 0.08, 0.05))
	# repväskan vid dörren (tom sedan repet kastats ut)
	_cyl(st, Vector3(0.62, F, -0.72), Vector3(0.62, F + 0.26, -0.72), 0.14, Color(0.24, 0.25, 0.17), 10)
	_cyl(st, Vector3(0.62, F + 0.26, -0.72), Vector3(0.62, F + 0.27, -0.72), 0.11, Color(0.15, 0.15, 0.11), 10)
	_strap(st, Vector3(0.62, F + 0.27, -0.6), Vector3(0.62, F + 0.36, -0.72), Vector3(1, 0, 0), 0.035, 0.008, BELT)
	# skjutdörrens skenor utanpå (över och under öppningen, bakåt längs kroppen)
	_b(mt, Vector3(1.1, 1.0, 1.0), Vector3(0.05, 0.04, 4.0), Color(0.25, 0.26, 0.25))
	_b(mt, Vector3(1.1, -0.44, 1.0), Vector3(0.05, 0.035, 4.0), Color(0.25, 0.26, 0.25))


## Skottväggen i kabinen: brandsläckaren, förbandsväskan, intercomlådan, ficklampan.
static func _bulkhead_gear(st: SurfaceTool, mt: SurfaceTool, gl: SurfaceTool) -> void:
	var z := ZF + 0.02
	# brandsläckaren: röd behållare i fäste med två band, svart handtag och slang
	_cyl(st, Vector3(0.8, -0.3, z + 0.06), Vector3(0.8, 0.06, z + 0.06), 0.052, Color(0.72, 0.07, 0.05), 10)
	_cyl(st, Vector3(0.8, 0.06, z + 0.06), Vector3(0.8, 0.1, z + 0.06), 0.03, Color(0.1, 0.1, 0.1), 8)
	_b(st, Vector3(0.8, 0.12, z + 0.06), Vector3(0.1, 0.02, 0.03), Color(0.1, 0.1, 0.1))
	_cyl(st, Vector3(0.75, 0.1, z + 0.08), Vector3(0.74, -0.1, z + 0.1), 0.009, Color(0.06, 0.06, 0.06), 5)
	for y: float in [-0.2, -0.02]:
		_b(mt, Vector3(0.8, y, z + 0.06), Vector3(0.12, 0.025, 0.125), METAL)
	# förbandsväskan: grön väska med vitt kors och remmar
	_b(st, Vector3(-0.62, 0.62, z + 0.05), Vector3(0.3, 0.22, 0.1), Color(0.22, 0.27, 0.16))
	_b(st, Vector3(-0.62, 0.62, z + 0.101), Vector3(0.08, 0.025, 0.002), Color(0.9, 0.9, 0.88))
	_b(st, Vector3(-0.62, 0.62, z + 0.101), Vector3(0.025, 0.08, 0.002), Color(0.9, 0.9, 0.88))
	for sx: float in [-0.72, -0.52]:
		_b(st, Vector3(sx, 0.62, z + 0.102), Vector3(0.03, 0.24, 0.004), BELT)
	# intercomlådan: knappar och en bakbelyst remsa
	_b(st, Vector3(0.7, 0.5, z + 0.03), Vector3(0.11, 0.15, 0.06), Color(0.11, 0.11, 0.11))
	for k: int in 2:
		_cyl(st, Vector3(0.675 + k * 0.05, 0.53, z + 0.06), Vector3(0.675 + k * 0.05, 0.53, z + 0.075), 0.011, Color(0.2, 0.2, 0.2), 8)
	Geo.quad(gl, Vector3(0.7, 0.465, z + 0.061), Vector3(0.04, 0, 0), Vector3(0, 0.005, 0), Color(0.3, 0.8, 0.4))
	_cyl(st, Vector3(0.7, 0.66, z + 0.03), Vector3(0.7, C, z + 0.03), 0.012, Color(0.06, 0.06, 0.06), 5)
	_coil(mt, Vector3(0.72, 0.43, z + 0.05), Vector3(0.82, 0.42, z + 0.06), DARK)
	# ficklampan i sin klämma
	_cyl(st, Vector3(-0.35, 0.3, z + 0.04), Vector3(-0.35, 0.5, z + 0.04), 0.02, Color(0.15, 0.16, 0.12), 8)
	_b(mt, Vector3(-0.35, 0.42, z + 0.025), Vector3(0.05, 0.02, 0.03), METAL)


## Headset som hänger: at = bygelns topp. Bygel, två kåpor, mikrofonarm.
static func _headset(st: SurfaceTool, mt: SurfaceTool, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var col := Color(0.1, 0.11, 0.09)
	for k: int in 7:
		var a := PI * (k + 0.5) / 7.0
		var p := at + b * Vector3(cos(a) * 0.085, sin(a) * 0.05 - 0.05, 0)
		_b(st, p, Vector3(0.03, 0.012, 0.035), col, b * Basis(Vector3(0, 0, 1), a - PI * 0.5))
	for s: float in [-1.0, 1.0]:
		var cup := at + b * Vector3(0.088 * s, -0.11, 0)
		_cyl(st, cup - b * Vector3(0.022 * s, 0, 0), cup + b * Vector3(0.022 * s, 0, 0), 0.045, Color(0.16, 0.17, 0.13), 10)
	_cyl(mt, at + b * Vector3(-0.1, -0.12, 0), at + b * Vector3(-0.08, -0.16, 0.12), 0.005, DARK, 5)
	_b(st, at + b * Vector3(-0.08, -0.16, 0.13), Vector3(0.025, 0.02, 0.03), BELT, b)


## Spiralsladd från a till b (en skruvlinje).
static func _coil(st: SurfaceTool, a: Vector3, b: Vector3, col: Color) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.01:
		return
	var dn := d / ln
	var u := dn.cross(Vector3.RIGHT if absf(dn.x) < 0.9 else Vector3.UP).normalized()
	var v := dn.cross(u)
	var n := int(ln / 0.012)
	var prev := a
	for k: int in range(1, n + 1):
		var t := float(k) / n
		var ang := t * ln / 0.012 * TAU * 0.5
		var p := a + d * t + (u * cos(ang) + v * sin(ang)) * 0.012
		Geo.cylinder(st, prev, p, 0.0035, 4, col, false)
		prev = p


## Cockpit: instrumentpanelen (skärmarna läggs av _screens), bländskyddet, reservinstrumenten, mittkonsolen,
## takpanelen, pedaler och spakar, vindrutor och sidofönster med karmar, torkare, kompass.
static func _cockpit(st: SurfaceTool, mt: SurfaceTool, gl: SurfaceTool, gs: SurfaceTool, _h: Node3D) -> void:
	# golvmatta
	_b(st, Vector3(0, CF + 0.004, -2.45), Vector3(1.84, 0.008, 1.55), Color(0.1, 0.1, 0.09))
	# instrumentpanelen: lutar bakåt, från y -0.12 (z -2.88) till 0.34 (z -2.98), djup till z -3.18
	var bl := [Vector3(-0.86, -0.12, -2.88), Vector3(0.86, -0.12, -2.88), Vector3(0.86, -0.12, -3.18), Vector3(-0.86, -0.12, -3.18)]
	var tl := [Vector3(-0.86, 0.34, -2.98), Vector3(0.86, 0.34, -2.98), Vector3(0.86, 0.34, -3.18), Vector3(-0.86, 0.34, -3.18)]
	Geo.hull(st, bl, tl, PANEL)
	var fx := _face()
	# skärmarnas ramar med knappar runt om
	for x: float in [-0.6, -0.2, 0.2, 0.6]:
		var c := _fp(fx, x, 0.22, 0.01)
		_b(st, c, Vector3(0.26, 0.31, 0.02), Color(0.07, 0.07, 0.075), fx)
		for k: int in 6:
			for s: float in [-1.0, 1.0]:
				_b(st, _fp(fx, x + 0.118 * s, 0.1 + k * 0.045, 0.022), Vector3(0.016, 0.022, 0.008), Color(0.32, 0.33, 0.33), fx)
		for k: int in 5:
			_b(st, _fp(fx, x - 0.08 + k * 0.04, 0.078, 0.022), Vector3(0.022, 0.012, 0.008), Color(0.32, 0.33, 0.33), fx)
	# reservinstrumenten mellan skärmarna: runda, dämpat belysta
	for s: float in [0.32, 0.15]:
		var c2 := _fp(fx, 0.0, s, 0.0)
		_cyl(st, c2, c2 + fx.z * 0.025, 0.04, Color(0.05, 0.05, 0.05), 12)
		Geo.quad(gl, c2 + fx.z * 0.026, fx.x * 0.028, fx.y * 0.028, Color(0.16, 0.2, 0.18))
		Geo.quad(gl, c2 + fx.z * 0.027, fx.x * 0.026, fx.y * 0.0025, Color(0.75, 0.8, 0.7))
	# varningslampor och vred under skärmarna
	for k: int in 14:
		var col := Color(0.55, 0.42, 0.1) if k % 5 == 2 else Color(0.08, 0.2, 0.1)
		Geo.quad(gl, _fp(fx, -0.7 + k * 0.108, 0.045, 0.002), fx.x * 0.018, fx.y * 0.008, col)
	for k: int in 6:
		var c3 := _fp(fx, -0.5 + k * 0.2, 0.018, 0.0)
		_cyl(st, c3, c3 + fx.z * 0.02, 0.014, Color(0.2, 0.2, 0.2), 8)
	# bländskyddet över panelen, läpp mot piloterna, huvudvarningslamporna
	_b(st, Vector3(0, 0.356, -3.0), Vector3(1.78, 0.025, 0.3), Color(0.05, 0.05, 0.05))
	_b(st, Vector3(0, 0.335, -2.855), Vector3(1.78, 0.05, 0.02), Color(0.05, 0.05, 0.05))
	for sx: float in [-0.32, 0.32]:
		Geo.quad(gl, Vector3(sx, 0.335, -2.844), Vector3(0.025, 0, 0), Vector3(0, 0.012, 0), Color(0.35, 0.25, 0.05))
		Geo.quad(gl, Vector3(sx + 0.06, 0.335, -2.844), Vector3(0.018, 0, 0), Vector3(0, 0.012, 0), Color(0.3, 0.05, 0.04))
	# mittkonsolen mellan stolarna: sluttande topp med radiopaneler (vred och bakbelysta remsor)
	var y_at := func(z: float) -> float: return -0.16 + (-2.05 - z) * (0.14 / 0.9)
	Geo.hull(st, [Vector3(-0.14, CF, -2.05), Vector3(0.14, CF, -2.05), Vector3(0.14, CF, -2.95), Vector3(-0.14, CF, -2.95)],
		[Vector3(-0.14, -0.16, -2.05), Vector3(0.14, -0.16, -2.05), Vector3(0.14, -0.02, -2.95), Vector3(-0.14, -0.02, -2.95)], PANEL)
	var tb := Basis(Vector3.RIGHT, 0.1536)
	for k: int in 6:
		var z := -2.15 - k * 0.13
		var y: float = y_at.call(z)
		_b(st, Vector3(0, y + 0.006, z), Vector3(0.25, 0.012, 0.115), Color(0.08, 0.08, 0.085), tb)
		for q: int in (2 + k % 3):
			var kx := -0.08 + q * 0.06
			_cyl(st, Vector3(kx, y + 0.012, z + 0.02), Vector3(kx, y + 0.03, z + 0.02), 0.011, Color(0.22, 0.22, 0.22), 8)
		Geo.quad(gl, Vector3(0.0, y + 0.0125, z - 0.035), Vector3(0.09, 0, 0), tb * Vector3(0, 0, -0.006), Color(0.25, 0.75, 0.4))
	# takpanelen: säkringar i rader, brytare och bakbelysta remsor
	var ov_b := [Vector3(-0.21, 0.74, -1.75), Vector3(0.21, 0.74, -1.75), Vector3(0.21, 0.8, -2.75), Vector3(-0.21, 0.8, -2.75)]
	var ov_t := [Vector3(-0.21, 0.85, -1.75), Vector3(0.21, 0.85, -1.75), Vector3(0.21, 0.85, -2.75), Vector3(-0.21, 0.85, -2.75)]
	Geo.hull(st, ov_b, ov_t, PANEL)
	for i: int in 12:
		var z2 := -1.82 - i * 0.078
		var y2 := 0.74 + (-1.75 - z2) * 0.06 - 0.004
		for j: int in 8:
			var x2 := -0.17 + j * 0.0485
			if i % 3 == 1:
				_b(mt, Vector3(x2, y2 - 0.01, z2), Vector3(0.006, 0.02, 0.006), METAL)   # brytare
			else:
				_b(st, Vector3(x2, y2 - 0.005, z2), Vector3(0.013, 0.01, 0.013), Color(0.03, 0.03, 0.03)) # säkring
		if i % 3 == 2:
			Geo.quad(gl, Vector3(0, y2 - 0.001, z2 - 0.035), Vector3(0.17, 0, 0), Vector3(0, 0, 0.004), Color(0.22, 0.6, 0.32))
	# pedalerna och spakarna
	for sx: float in [PX, -PX]:
		for s: float in [-1.0, 1.0]:
			_b(st, Vector3(sx + 0.11 * s, CF + 0.13, -2.84), Vector3(0.08, 0.15, 0.025), Color(0.15, 0.15, 0.15), Basis(Vector3.RIGHT, 0.35))
			_cyl(mt, Vector3(sx + 0.11 * s, CF + 0.05, -2.92), Vector3(sx + 0.11 * s, CF + 0.08, -2.86), 0.01, DARK, 5)
		_cyl(st, Vector3(sx, CF, -2.5), Vector3(sx, CF + 0.08, -2.49), 0.045, Color(0.06, 0.06, 0.06), 8) # damasken
		_cyl(mt, Vector3(sx, CF + 0.05, -2.49), Vector3(sx, CF + 0.4, -2.42), 0.014, Color(0.25, 0.25, 0.25), 6)
		_b(st, Vector3(sx, CF + 0.46, -2.415), Vector3(0.04, 0.12, 0.045), Color(0.06, 0.06, 0.06), Basis(Vector3.RIGHT, 0.2))
		_b(st, Vector3(sx, CF + 0.515, -2.43), Vector3(0.012, 0.012, 0.012), Color(0.5, 0.1, 0.08))
		var cx := sx - 0.27
		_cyl(mt, Vector3(cx, CF + 0.2, -1.98), Vector3(cx, CF + 0.3, -2.4), 0.02, Color(0.25, 0.25, 0.24), 8)
		_b(st, Vector3(cx, CF + 0.33, -2.44), Vector3(0.06, 0.06, 0.1), Color(0.07, 0.07, 0.07))
		_b(mt, Vector3(cx + 0.015, CF + 0.365, -2.46), Vector3(0.006, 0.02, 0.006), METAL)
	# vindrutorna: glas mellan stolparna, torkare, kompassen på mittstolpen
	for s: float in [-1.0, 1.0]:
		Geo.quad(gs, Vector3(0.465 * s, 0.62, -3.27), Vector3(0.43, 0, 0), Vector3(0, 0.25, 0.02), Color.WHITE)
		_b(st, Vector3(0.45 * s, 0.42, -3.262), Vector3(0.36, 0.012, 0.01), Color(0.04, 0.04, 0.04), Basis(Vector3(0, 0, 1), 0.28 * s))
		# sidofönstren: glas, karmar, armstöd, nödöppningen (gul-svart)
		Geo.quad(gs, Vector3(0.95 * s, 0.5, -2.42), Vector3(0, 0, 0.76), Vector3(0, 0.33, 0), Color.WHITE)
		for z: float in [-1.67, -2.45, -3.18]:
			_b(st, Vector3(0.95 * s, 0.5, z), Vector3(0.045, 0.7, 0.04), Color(0.06, 0.065, 0.06))
		_b(st, Vector3(0.95 * s, 0.16, -2.42), Vector3(0.06, 0.04, 1.55), Color(0.06, 0.065, 0.06))
		_b(st, Vector3(0.9 * s, 0.02, -2.2), Vector3(0.06, 0.04, 0.34), Color(0.13, 0.13, 0.12))
		for k: int in 4:
			_b(st, Vector3(0.915 * s, 0.11, -2.62 + k * 0.03), Vector3(0.02, 0.025, 0.03), YEL if k % 2 == 0 else BELT)
		_b(st, Vector3(0.915 * s, -0.2, -2.2), Vector3(0.02, 0.22, 0.32), Color(0.14, 0.15, 0.11)) # kartfickan
	# kartlamporna: svanhalsar på väggen bakom piloterna, dämpat röda
	for s: float in [-1.0, 1.0]:
		var base := Vector3(0.9 * s, 0.42, -1.78)
		var pts := [base, base + Vector3(-0.03 * s, 0.08, -0.02), base + Vector3(-0.08 * s, 0.13, -0.06), base + Vector3(-0.14 * s, 0.13, -0.1)]
		_b(st, base, Vector3(0.04, 0.05, 0.03), Color(0.08, 0.08, 0.08))
		for k: int in 3:
			_cyl(mt, pts[k], pts[k + 1], 0.007, DARK, 6)
		var head: Vector3 = pts[3]
		_cyl(st, head, head + Vector3(-0.03 * s, -0.03, -0.02), 0.018, Color(0.07, 0.07, 0.07), 8)
		Geo.quad(gl, head + Vector3(-0.032 * s, -0.034, -0.022), Vector3(0.014, 0, 0), Vector3(0, 0, 0.014), Color(0.6, 0.08, 0.05))
	# kartfacket mellan stolarna bakom mittkonsolen: kartor i rulle och vikta, en termos, en ficklampa
	_b(st, Vector3(0, CF + 0.12, -1.86), Vector3(0.26, 0.24, 0.3), Color(0.1, 0.1, 0.1))
	_b(st, Vector3(0, CF + 0.245, -1.86), Vector3(0.22, 0.01, 0.26), Color(0.03, 0.03, 0.03))
	for k: int in 3:
		var mx := -0.06 + k * 0.05
		_b(st, Vector3(mx, CF + 0.29, -1.9 + k * 0.025), Vector3(0.012, 0.12, 0.18), [Color(0.75, 0.72, 0.6), Color(0.62, 0.7, 0.62), Color(0.78, 0.76, 0.7)][k], Basis(Vector3(0, 0, 1), 0.12 * (k - 1)))
	_cyl(st, Vector3(0.08, CF + 0.24, -1.78), Vector3(0.1, CF + 0.42, -1.8), 0.02, Color(0.72, 0.7, 0.62), 8) # kartrulle
	_cyl(st, Vector3(-0.085, CF + 0.24, -1.78), Vector3(-0.085, CF + 0.5, -1.78), 0.035, Color(0.14, 0.22, 0.16), 10) # termosen
	_cyl(st, Vector3(-0.085, CF + 0.5, -1.78), Vector3(-0.085, CF + 0.54, -1.78), 0.03, Color(0.08, 0.08, 0.08), 10)
	_b(st, Vector3(0.0, 0.8, -3.24), Vector3(0.07, 0.06, 0.06), Color(0.05, 0.05, 0.05))
	Geo.quad(gl, Vector3(0.0, 0.8, -3.209), Vector3(0.022, 0, 0), Vector3(0, 0.018, 0), Color(0.35, 0.33, 0.25))


## Instrumentpanelens framsida: basis (x längs panelen, y uppför den, z ut mot piloterna).
static func _face() -> Basis:
	var u := (Vector3(0, 0.34, -2.98) - Vector3(0, -0.12, -2.88)).normalized()
	var n := Vector3.RIGHT.cross(u)
	return Basis(Vector3.RIGHT, u, n)


## En punkt på panelen: x tvärs, s uppför (meter från underkanten), ut från ytan.
static func _fp(fx: Basis, x: float, s: float, out: float) -> Vector3:
	return Vector3(0, -0.12, -2.88) + fx.x * x + fx.y * s + fx.z * out


## Pilotstol: pansrad skål med sidoskydd, nackstöd, sits på en bas; den tomma (andrepilotens) har bältet hängande
## och hjälmväskan på sitsen.
static func _seat_pilot(st: SurfaceTool, mt: SurfaceTool, sx: float, empty: bool) -> void:
	var sc := Color(0.17, 0.18, 0.16)
	_b(st, Vector3(sx, (CF - 0.22) * 0.5, -2.2), Vector3(0.34, -0.22 - CF, 0.34), Color(0.08, 0.08, 0.08))
	_b(st, Vector3(sx, -0.18, -2.2), Vector3(0.46, 0.08, 0.46), sc)
	_b(st, Vector3(sx, -0.118, -2.2), Vector3(0.42, 0.045, 0.42), Color(0.12, 0.13, 0.11))
	var tilt := Basis(Vector3.RIGHT, 0.18)
	# (ryggen slutar vid axlarna: med nackstöd dolde den pilotens hjälm från kabinen)
	# ryggen smalnar av upptill (axlarna och armarna syns vid sidorna bakifrån), pansarskålens kant i metall,
	# dynan med sömmar, remöppningen upptill och ett typskylt bak
	_b(st, Vector3(sx, 0.06, -1.985), Vector3(0.46, 0.4, 0.08), sc, tilt)
	_b(st, Vector3(sx, 0.285, -1.95), Vector3(0.3, 0.12, 0.075), sc, tilt)
	for s2: float in [-1.0, 1.0]:
		_b(st, Vector3(sx + 0.19 * s2, 0.235, -1.96), Vector3(0.08, 0.06, 0.075), sc, tilt * Basis(Vector3.FORWARD, 0.6 * s2))
	_b(mt, Vector3(sx, 0.35, -1.935), Vector3(0.31, 0.018, 0.085), Color(0.3, 0.31, 0.29), tilt)
	for s2: float in [-1.0, 1.0]:
		_b(mt, Vector3(sx + 0.232 * s2, 0.06, -1.985), Vector3(0.012, 0.4, 0.085), Color(0.3, 0.31, 0.29), tilt)
	_b(st, Vector3(sx, 0.12, -2.03), Vector3(0.4, 0.44, 0.03), Color(0.12, 0.13, 0.11), tilt)
	for k: int in 3:
		_b(st, Vector3(sx, -0.02 + 0.13 * k, -2.05 + 0.024 * k), Vector3(0.38, 0.008, 0.012), Color(0.07, 0.075, 0.07), tilt)
	_b(st, Vector3(sx, 0.325, -1.92), Vector3(0.18, 0.025, 0.02), Color(0.03, 0.03, 0.03), tilt)
	_b(mt, Vector3(sx - 0.1, 0.0, -1.94), Vector3(0.07, 0.04, 0.004), Color(0.5, 0.5, 0.46), tilt)
	if not empty:
		# axelremmarna: ur öppningen i ryggen, över axlarna och ned till låset på bröstet
		for s2: float in [-1.0, 1.0]:
			_strap(st, Vector3(sx + 0.07 * s2, 0.33, -1.94), Vector3(sx + 0.09 * s2, 0.475, -2.05), Vector3(1, 0, 0), 0.045, 0.008, BELT)
			_strap(st, Vector3(sx + 0.09 * s2, 0.47, -2.06), Vector3(sx + 0.06 * s2, 0.2, -2.26), Vector3(1, 0, 0), 0.045, 0.008, BELT)
		_b(mt, Vector3(sx, 0.16, -2.27), Vector3(0.09, 0.09, 0.025), METAL)
	for s: float in [-1.0, 1.0]:
		_b(st, Vector3(sx + 0.25 * s, 0.1, -2.07), Vector3(0.035, 0.44, 0.3), Color(0.24, 0.26, 0.22))
		_b(mt, Vector3(sx + 0.25 * s, -0.1, -2.33), Vector3(0.04, 0.03, 0.05), METAL)
	if empty:
		for s: float in [-1.0, 1.0]:
			_strap(st, Vector3(sx + 0.08 * s, 0.4, -2.04), Vector3(sx + 0.1 * s, -0.08, -2.3), Vector3(1, 0, 0), 0.045, 0.006, BELT)
			_strap(st, Vector3(sx + 0.21 * s, -0.09, -2.12), Vector3(sx + 0.05 * s, -0.09, -2.34), Vector3(0, 0, 1), 0.045, 0.006, BELT)
		_b(mt, Vector3(sx, -0.088, -2.34), Vector3(0.07, 0.012, 0.07), METAL)
		_b(st, Vector3(sx + 0.05, -0.0, -2.15), Vector3(0.26, 0.2, 0.16), Color(0.2, 0.22, 0.15), Basis(Vector3.UP, 0.3)) # hjälmväskan
		_b(st, Vector3(sx + 0.05, 0.105, -2.15), Vector3(0.12, 0.012, 0.025), BELT, Basis(Vector3.UP, 0.3))


## Piloten (höger stol): bål med väst och fickor, axlar, armar mot spakarna (höger hand på cyklisk, vänster på
## kollektiv), ben mot pedalerna, hjälmen (egen glansig nod) med visir, mörkerglasögonfäste, batteripack och mikrofon.
static func _pilot(st: SurfaceTool, mt: SurfaceTool, h: Node3D) -> void:
	var x := PX
	var back := Basis(Vector3.RIGHT, 0.12)
	_b(st, Vector3(x, -0.02, -2.15), Vector3(0.34, 0.16, 0.3), SUIT)
	_b(st, Vector3(x, 0.25, -2.1), Vector3(0.38, 0.46, 0.24), SUIT, back)
	_b(st, Vector3(x, 0.24, -2.115), Vector3(0.4, 0.36, 0.25), VEST, back)
	for p: Vector3 in [Vector3(x - 0.1, 0.2, -2.25), Vector3(x + 0.1, 0.2, -2.25), Vector3(x - 0.1, 0.32, -2.235), Vector3(x + 0.08, 0.33, -2.235)]:
		_b(st, p, Vector3(0.1, 0.09, 0.05), Color(0.16, 0.17, 0.12), back)
	_b(st, Vector3(x - 0.02, 0.4, -2.24), Vector3(0.02, 0.05, 0.02), Color(0.35, 0.8, 0.45)) # kemljus i västen (glöder inte)
	# axlarna: en rundad rulle tvärs över (bredare än stolsryggens topp: syns bakifrån), axelficka med flagga
	_cyl(st, Vector3(x - 0.235, 0.425, -2.09), Vector3(x + 0.235, 0.425, -2.09), 0.065, SUIT, 10)
	for s: float in [-1.0, 1.0]:
		_b(st, Vector3(x + 0.2 * s, 0.4, -2.08), Vector3(0.11, 0.1, 0.15), SUIT)
	_b(st, Vector3(x - 0.27, 0.36, -2.08), Vector3(0.012, 0.05, 0.075), Color(0.1, 0.16, 0.3)) # flaggan på ärmen
	_b(st, Vector3(x - 0.271, 0.36, -2.08), Vector3(0.012, 0.012, 0.075), Color(0.55, 0.48, 0.12))
	_b(st, Vector3(x - 0.271, 0.36, -2.095), Vector3(0.012, 0.05, 0.012), Color(0.55, 0.48, 0.12))
	_cyl(st, Vector3(x, 0.46, -2.1), Vector3(x, 0.55, -2.14), 0.05, Color(0.5, 0.42, 0.35), 8) # nacken
	_cyl(st, Vector3(x, 0.455, -2.095), Vector3(x, 0.5, -2.11), 0.066, SUIT, 10) # kragen
	# armarna: höger till cykliska spaken (x, -0.02, -2.41), vänster till kollektivens huvud
	var arms := [[Vector3(x + 0.2, 0.42, -2.08), Vector3(x + 0.19, 0.1, -2.2), Vector3(x + 0.03, 0.02, -2.39)],
		[Vector3(x - 0.2, 0.42, -2.08), Vector3(x - 0.24, 0.08, -2.12), Vector3(x - 0.27, -0.07, -2.4)]]
	for a: Array in arms:
		_cyl(st, a[0], a[1], 0.048, SUIT, 8)
		_cyl(st, a[1], a[2], 0.04, SUIT, 8)
		_b(st, a[2], Vector3(0.07, 0.06, 0.09), BELT)
	# benen
	for s: float in [-1.0, 1.0]:
		var hip := Vector3(x + 0.1 * s, -0.04, -2.18)
		var knee := Vector3(x + 0.11 * s, 0.0, -2.58)
		var foot := Vector3(x + 0.11 * s, CF + 0.1, -2.8)
		_cyl(st, hip, knee, 0.07, SUIT, 8)
		_cyl(st, knee, foot, 0.055, SUIT, 8)
		_b(st, foot + Vector3(0, -0.02, -0.04), Vector3(0.1, 0.09, 0.22), BELT, Basis(Vector3.RIGHT, 0.3))
	_cyl(st, Vector3(x - 0.12, 0.55, -2.16), Vector3(x - 0.2, 0.3, -2.05), 0.006, BELT, 5) # sladden
	_pilot_head(h, Vector3(x, 0.52, -2.14))


## Pilotens huvud: egen nod ("PilotHead", pivå i nacken) så att han kan vrida på huvudet (animate). Glansig
## hjälm, visirhus, visir, mörkerglasögonen på sitt fäste (två tuber, uppfällda halvvägs), batteripacket bak,
## hörselkåporna, mikrofonen.
static func _pilot_head(h: Node3D, neck: Vector3) -> void:
	var head := Node3D.new()
	head.name = "PilotHead"
	head.position = neck
	h.add_child(head)
	var helm := StandardMaterial3D.new()
	helm.albedo_color = Color(0.2, 0.22, 0.17)
	helm.roughness = 0.35
	var hm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.122
	sm.height = 0.27
	sm.radial_segments = 24
	sm.rings = 12
	hm.mesh = sm
	hm.material_override = helm
	var c := Vector3(0.0, 0.11, -0.04) # hjälmens mitt relativt nacken
	hm.position = c
	hm.scale = Vector3(1.0, 1.0, 1.1) # längre fram-bak än bred (en flyghjälm, inte ett klot)
	head.add_child(hm)
	var st := Geo.begin()
	var mt := Geo.begin()
	_b(st, c + Vector3(0, 0.115, -0.08), Vector3(0.24, 0.06, 0.12), Color(0.17, 0.19, 0.15), Basis(Vector3.RIGHT, 0.35))
	_b(st, c + Vector3(0, 0.01, -0.13), Vector3(0.23, 0.08, 0.04), Color(0.02, 0.02, 0.03), Basis(Vector3.RIGHT, 0.15))
	_b(mt, c + Vector3(0, 0.08, -0.155), Vector3(0.05, 0.05, 0.04), Color(0.2, 0.2, 0.2))
	for s: float in [-1.0, 1.0]:
		_cyl(st, c + Vector3(0.033 * s, 0.07, -0.17), c + Vector3(0.033 * s, 0.045, -0.26), 0.02, Color(0.08, 0.085, 0.08), 8)
		_cyl(st, c + Vector3(0.033 * s, 0.045, -0.26), c + Vector3(0.033 * s, 0.042, -0.272), 0.016, Color(0.02, 0.03, 0.03), 8)
		# hörselkåporna: platta skivor i hjälmens sida (inte klossar som sticker ut)
		_cyl(st, c + Vector3(0.1 * s, -0.045, 0.005), c + Vector3(0.127 * s, -0.045, 0.005), 0.052, Color(0.15, 0.16, 0.13), 12)
	# batteripacket för mörkerglasögonen bak, med sladden ned mot kragen; reflexband; nackremmen
	_b(st, c + Vector3(0, 0.045, 0.13), Vector3(0.1, 0.055, 0.04), Color(0.1, 0.1, 0.09), Basis(Vector3.RIGHT, -0.5))
	_cyl(st, c + Vector3(0.03, 0.02, 0.145), c + Vector3(0.05, -0.1, 0.11), 0.006, DARK, 5)
	_b(st, c + Vector3(0, -0.01, 0.135), Vector3(0.09, 0.012, 0.01), Color(0.55, 0.56, 0.5), Basis(Vector3.RIGHT, -0.3))
	_b(st, c + Vector3(0, -0.1, 0.09), Vector3(0.14, 0.02, 0.02), BELT)
	_cyl(mt, c + Vector3(-0.13, -0.06, -0.02), c + Vector3(-0.06, -0.1, -0.14), 0.006, DARK, 5)
	_b(st, c + Vector3(-0.055, -0.102, -0.145), Vector3(0.03, 0.025, 0.025), BELT)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, _mat(0.6, 0.0))
	Geo.commit(mt, mesh, _mat(0.42, 0.65))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	head.add_child(mi)


## Klarsignalen över dörren: röd lampa medan man flyger, grön när det är dags att fira ner sig (set i animate).
static func _ready_light(st: SurfaceTool, h: Node3D) -> void:
	var at := Vector3(XR - 0.03, DOOR_TOP - 0.06, 0.45)
	_b(st, at, Vector3(0.06, 0.08, 0.16), Color(0.1, 0.1, 0.1))
	for k: int in 2:
		var lamp := MeshInstance3D.new()
		lamp.name = "ReadyRed" if k == 0 else "ReadyGreen"
		var lm := SphereMesh.new()
		lm.radius = 0.025
		lm.height = 0.03
		lamp.mesh = lm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.9, 0.08, 0.05) if k == 0 else Color(0.1, 0.9, 0.25)
		lamp.material_override = m
		lamp.position = at + Vector3(-0.035, -0.02, -0.04 + k * 0.08)
		h.add_child(lamp)
	var l := OmniLight3D.new()
	l.name = "ReadyGlow"
	l.position = at + Vector3(-0.12, -0.05, 0.0)
	l.light_color = Color(1.0, 0.1, 0.05)
	l.light_energy = 0.35
	l.omni_range = 1.4
	h.add_child(l)


## Introts liv i kabinen: piloten vrider på huvudet (tittar ut åt sidorna, ned på instrumenten, en blick bakåt
## när han pratar), klarsignalen grön när go är sant (annars röd, den släckta lampan mörk).
static func animate(h: Node3D, t: float, go: bool, talking: bool) -> void:
	var head := h.get_node_or_null("PilotHead") as Node3D
	if head != null:
		var yaw := 0.22 * sin(t * 0.37) + 0.12 * sin(t * 0.91 + 1.3)
		var pitch := -0.08 + 0.06 * sin(t * 0.53)
		if talking:
			yaw = lerpf(yaw, 0.65, 0.5 + 0.5 * sin(t * 0.8)) # en blick bakåt över axeln mot kabinen
		head.rotation = Vector3(pitch, yaw, 0.04 * sin(t * 0.29))
	for nm: String in ["ReadyRed", "ReadyGreen"]:
		var lamp := h.get_node_or_null(nm) as MeshInstance3D
		if lamp != null:
			var on := go == (nm == "ReadyGreen")
			var m := lamp.material_override as StandardMaterial3D
			var base := Color(0.9, 0.08, 0.05) if nm == "ReadyRed" else Color(0.1, 0.9, 0.25)
			m.albedo_color = base if on else base * Color(0.12, 0.12, 0.12)
	var gl := h.get_node_or_null("ReadyGlow") as OmniLight3D
	if gl != null:
		gl.light_color = Color(0.1, 1.0, 0.25) if go else Color(1.0, 0.1, 0.05)


## Den bakre kroppen (utanpå): från kabinens bakre vägg smalnar den av mot stjärtbommen; skjutdörren ligger
## uppskjuten bakåt längs höger sida, med fönster.
static func _aft_body(hb: SurfaceTool) -> void:
	var col := Color(0.07, 0.08, 0.07)
	var z0 := 1.43
	var z1 := 3.0
	var z2 := 4.4
	var s0 := [Vector3(-1.05, -0.6, z0), Vector3(1.05, -0.6, z0), Vector3(1.05, 1.12, z0), Vector3(-1.05, 1.12, z0)]
	var s1 := [Vector3(-0.98, -0.42, z1), Vector3(0.98, -0.42, z1), Vector3(0.98, 1.14, z1), Vector3(-0.98, 1.14, z1)]
	var s2 := [Vector3(-0.24, 0.54, z2), Vector3(0.24, 0.54, z2), Vector3(0.24, 0.98, z2), Vector3(-0.24, 0.98, z2)]
	_loft(hb, s0, s1, col)
	_loft(hb, s1, s2, col)
	# skjutdörren: panel utanpå, fönster, handtag
	_b(hb, Vector3(1.1, 0.27, 1.99), Vector3(0.03, 1.38, 1.98), Color(0.075, 0.085, 0.075))
	_b(hb, Vector3(1.118, 0.55, 2.2), Vector3(0.01, 0.42, 0.62), Color(0.02, 0.025, 0.035))
	_b(hb, Vector3(1.12, 0.2, 1.1), Vector3(0.02, 0.04, 0.14), Color(0.25, 0.25, 0.24))


## Sidorna mellan två fyrkantiga tvärsnitt (a, b: fyra hörn i samma ordning).
static func _loft(st: SurfaceTool, a: Array, b: Array, col: Color) -> void:
	var ctr := Vector3.ZERO
	for p: Vector3 in a + b:
		ctr += p
	ctr /= 8.0
	for i: int in 4:
		var j := (i + 1) % 4
		Geo.face4(st, a[i], a[j], b[j], b[i], ctr, col)


## Skärmarna i instrumentpanelen: fyra ritade bilder (attityd, karta, motor, attityd), dämpat självlysande.
static func _screens(h: Node3D) -> void:
	var fx := _face()
	var imgs := [_pfd(-6.0), _map(), _engine(), _pfd(-6.0)]
	var xs := [-0.6, -0.2, 0.2, 0.6]
	for i: int in 4:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.2, 0.25)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = ImageTexture.create_from_image(imgs[i])
		m.albedo_color = Color(0.8, 0.8, 0.8)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		q.material_override = m
		q.transform = Transform3D(fx, _fp(fx, xs[i], 0.22, 0.021))
		h.add_child(q)


static func _img() -> Image:
	var img := Image.create(80, 100, false, Image.FORMAT_RGB8)
	img.fill(Color(0.01, 0.012, 0.015))
	return img


## Attitydskärmen: himmel och mark delade av horisonten (krängd bank°), stegen, flygplanssymbolen, fart- och
## höjdband, kursrosen.
static func _pfd(bank: float) -> Image:
	var img := _img()
	var tb := tan(deg_to_rad(bank))
	for x: int in range(14, 66):
		var hy := clampi(roundi(42.0 + (x - 40) * tb), 8, 76)
		img.fill_rect(Rect2i(x, 8, 1, hy - 8), Color(0.12, 0.32, 0.68))
		img.fill_rect(Rect2i(x, hy, 1, 76 - hy), Color(0.44, 0.28, 0.12))
		img.set_pixel(x, hy, Color(0.95, 0.95, 0.95))
	for k: int in [-2, -1, 1, 2]:
		var y := 42 + k * 9
		var w := 8 if k % 2 == 0 else 5
		for x: int in range(40 - w, 40 + w):
			img.set_pixel(x, clampi(roundi(y + (x - 40) * tb), 0, 99), Color(0.9, 0.9, 0.9))
	img.fill_rect(Rect2i(26, 42, 9, 2), Color(0.95, 0.8, 0.1))
	img.fill_rect(Rect2i(45, 42, 9, 2), Color(0.95, 0.8, 0.1))
	img.fill_rect(Rect2i(39, 41, 3, 3), Color(0.95, 0.8, 0.1))
	for side: int in [2, 67]:
		img.fill_rect(Rect2i(side, 8, 11, 68), Color(0.13, 0.13, 0.15))
		for k: int in 9:
			img.fill_rect(Rect2i(side + (0 if side < 40 else 7), 10 + k * 8, 4, 1), Color(0.85, 0.85, 0.85))
		img.fill_rect(Rect2i(side, 38, 11, 9), Color(0.0, 0.0, 0.0))
		img.fill_rect(Rect2i(side + 2, 41, 7, 3), Color(0.3, 0.95, 0.4))
	for k: int in 13:
		var a := deg_to_rad(-60.0 + k * 10.0)
		var cx := 40.0 + sin(a) * 30.0
		var cy := 116.0 - cos(a) * 30.0
		if cy + 3.0 < 99.0:
			img.fill_rect(Rect2i(roundi(cx), roundi(cy), 1, 3 if k % 3 == 0 else 2), Color(0.85, 0.85, 0.85))
	img.fill_rect(Rect2i(38, 82, 5, 5), Color(0.0, 0.0, 0.0))
	img.fill_rect(Rect2i(39, 83, 3, 3), Color(0.95, 0.95, 0.95))
	return img


## Kartskärmen: avståndsringar, rutten i magenta, vägpunkter, terräng i mörkgrönt, flygplanet längst ned.
static func _map() -> Image:
	var img := _img()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for k: int in 120:
		img.fill_rect(Rect2i(rng.randi_range(2, 74), rng.randi_range(4, 90), rng.randi_range(2, 7), rng.randi_range(1, 4)), Color(0.06, 0.16, 0.08))
	for r: float in [22.0, 44.0]:
		for k: int in 90:
			var a := PI + PI * k / 90.0
			var px := roundi(40.0 + cos(a) * r)
			var py := roundi(88.0 + sin(a) * r)
			if px >= 0 and px < 80 and py >= 0 and py < 100:
				img.set_pixel(px, py, Color(0.3, 0.75, 0.45))
	var pts := [Vector2(40, 86), Vector2(46, 60), Vector2(34, 36), Vector2(52, 12)]
	for i: int in 3:
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[i + 1]
		for k: int in 40:
			var p := a2.lerp(b2, k / 40.0)
			img.fill_rect(Rect2i(roundi(p.x), roundi(p.y), 2, 1), Color(0.85, 0.2, 0.8))
		img.fill_rect(Rect2i(roundi(b2.x) - 2, roundi(b2.y) - 2, 4, 4), Color(0.3, 0.85, 0.9))
	for k: int in 5:
		img.fill_rect(Rect2i(38 - (k >> 1), 86 + k, 3 + k, 1), Color(0.95, 0.95, 0.95))
	img.fill_rect(Rect2i(2, 2, 24, 5), Color(0.08, 0.08, 0.1))
	img.fill_rect(Rect2i(54, 2, 24, 5), Color(0.08, 0.08, 0.1))
	return img


## Motorskärmen: fyra stapelmätare, två runda mätare med visare, rader av värden.
static func _engine() -> Image:
	var img := _img()
	for k: int in 4:
		var x := 6 + k * 18
		img.fill_rect(Rect2i(x, 8, 10, 46), Color(0.5, 0.5, 0.5))
		img.fill_rect(Rect2i(x + 1, 9, 8, 44), Color(0.02, 0.02, 0.02))
		var hgt: int = [30, 33, 22, 26][k]
		img.fill_rect(Rect2i(x + 1, 53 - hgt, 8, hgt), Color(0.2, 0.75, 0.3))
		img.fill_rect(Rect2i(x, 14, 10, 1), Color(0.85, 0.2, 0.15))
	for c: Vector2 in [Vector2(22, 72), Vector2(58, 72)]:
		for k: int in 60:
			var a := deg_to_rad(-220.0 + 260.0 * k / 60.0)
			img.set_pixel(roundi(c.x + cos(a) * 13.0), roundi(c.y + sin(a) * 13.0), Color(0.85, 0.85, 0.85) if k < 48 else Color(0.85, 0.2, 0.15))
		var na := deg_to_rad(-220.0 + 260.0 * 0.62)
		for k: int in 11:
			img.set_pixel(roundi(c.x + cos(na) * k), roundi(c.y + sin(na) * k), Color(0.95, 0.95, 0.95))
	for k: int in 3:
		img.fill_rect(Rect2i(8, 90 + k * 3, 20, 2), Color(0.3, 0.9, 0.4))
		img.fill_rect(Rect2i(50, 90 + k * 3, 22, 2), Color(0.3, 0.9, 0.4) if k != 1 else Color(0.9, 0.7, 0.15))
	return img


## Skyltar: små texter på plattor (brandsläckare, förband, FRIES-utlösaren, nödutgången, steg inte).
static func _placards(h: Node3D) -> void:
	var z := ZF + 0.021
	var items := [
		["FIRE EXTINGUISHER", Vector3(0.8, 0.2, z + 0.001), Basis(), Color(0.85, 0.12, 0.08), Color(1, 1, 1)],
		["FIRST AID", Vector3(-0.62, 0.77, z + 0.001), Basis(), Color(0.9, 0.9, 0.88), Color(0.1, 0.1, 0.1)],
		["FRIES RELEASE", Vector3(XR - 0.004, 0.67, -1.2), Basis(Vector3.UP, -PI * 0.5), Color(0.9, 0.75, 0.1), Color(0.05, 0.05, 0.05)],
		["EMERGENCY EXIT  PULL", Vector3(XL + 0.004, 0.6, 0.56), Basis(Vector3.UP, PI * 0.5), Color(0.9, 0.9, 0.88), Color(0.7, 0.08, 0.05)],
		["NO STEP", Vector3(0.0, C - 0.062, 0.3), Basis(Vector3.RIGHT, PI * 0.5), Color(0.32, 0.33, 0.31), Color(0.85, 0.85, 0.85)],
		["SEAT BELTS", Vector3(-0.3, 0.98, ZB - 0.004), Basis(Vector3.UP, PI), Color(0.9, 0.9, 0.88), Color(0.1, 0.1, 0.1)],
	]
	for it: Array in items:
		var t := Label3D.new()
		t.text = it[0]
		t.font_size = 24
		t.pixel_size = 0.0007
		t.outline_size = 0
		t.shaded = true
		t.double_sided = false
		t.modulate = it[4]
		t.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		var b: Basis = it[2]
		t.transform = Transform3D(b, (it[1] as Vector3) + b.z * 0.002)
		h.add_child(t)
		var plate := MeshInstance3D.new()
		var pm := QuadMesh.new()
		var f: Font = t.font if t.font != null else ThemeDB.fallback_font
		var sz := f.get_string_size(String(it[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24) * 0.0007
		pm.size = Vector2(sz.x + 0.012, sz.y + 0.006)
		plate.mesh = pm
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = it[3]
		pmat.roughness = 0.7
		plate.material_override = pmat
		plate.transform = Transform3D(b, it[1])
		h.add_child(plate)
