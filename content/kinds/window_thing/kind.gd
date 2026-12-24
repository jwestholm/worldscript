extends RefCounted
## Något innanför fönstret (lokalt: glaset vid z = -inset, rummet åt +z, origo i fönstrets mitt).
## 0 lakan i remsor fäst i överkanten, rör sig i draget; 1 tidningar uppklistrade på rutorna;
## 2 läkarrock på galge i en snodd från karmen (ljus form i det mörka fönstret, svänger långsamt);
## 3 madrass lutad mot fönstret.
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const PAPER := preload("res://content/kinds/dossier/paper.gdshader")
const Sway = preload("res://content/kinds/window_thing/sway.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var w := float(p.get("w", 1.0))
	var h := float(p.get("h", 1.6))
	var fl := -float(p.get("above_floor", 1.7))
	var glass := -float(p.get("inset_m", 0.3))
	var rs := Geo.stream(int(float(p.get("seed", 1.0)) * 131.0) + v)
	var root: Node3D = Sway.new()
	match v:
		0:
			_sheet(root, w, h, glass, rs, style)
		1:
			_papers(root, w, h, glass, rs)
		2:
			_coat(root, h, glass, rs, style)
		_:
			_mattress(root, w, fl, glass, rs, style)
	return root


static func _mi(root: Node3D, st: SurfaceTool, mat: Material, name: String) -> MeshInstance3D:
	var m := ArrayMesh.new()
	Geo.commit(st, m, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = name
	root.add_child(mi)
	return mi


## Lakanet: remsor som hänger från överkanten, var och en en egen nod som svänger (sway.gd).
static func _sheet(root: Node3D, w: float, h: float, glass: float, rs: Object, style: Object) -> void:
	var top := h * 0.5 + 0.02
	var n: int = int(rs.rng(4.0, 7.0))
	var col := Color(0.78, 0.76, 0.68).darkened(rs.rng(0.05, 0.3))
	var x := -w * 0.5
	for k in n:
		var sw: float = w / n * rs.rng(0.6, 1.3)
		if x + sw * 0.5 > w * 0.5:
			break
		var len: float = h * rs.rng(0.35, 1.05)
		if rs.f() < 0.25:
			x += sw
			continue
		var st := Geo.begin()
		# remsan i lokal ram med fästpunkten i origo; veck som sinusvåg i z, trasig nederkant
		var rows := 8
		var cols := 3
		for r in rows:
			for c in cols:
				var pts: Array = []
				for q in [[c, r], [c + 1, r], [c + 1, r + 1], [c, r + 1]]:
					var u := float(q[0]) / cols
					var vv := float(q[1]) / rows
					var yy: float = -len * vv
					if q[1] == rows:
						yy -= rs.rng(-0.08, 0.12)
					pts.append(Vector3((u - 0.5) * sw, yy, sin(u * 6.0 + k) * 0.025 + vv * 0.04))
				# gulnat och smutsigt, mest nertill där det slagit mot fönsterbänken; enstaka mörka fläckar
				var shade := col.darkened(0.15 * float(r) / rows + rs.rng(0.0, 0.06))
				shade = shade.lerp(Color(0.48, 0.4, 0.26), clampf(rs.rng(0.0, 0.2) + float(r) / rows * 0.35, 0.0, 0.8))
				if rs.f() < 0.08:
					shade = shade.lerp(Color(0.25, 0.2, 0.15), 0.5)
				var mid: Vector3 = (pts[0] + pts[2]) * 0.5
				Geo.face4(st, pts[0], pts[1], pts[2], pts[3], mid + Vector3(0, 0, 1), shade)
				Geo.face4(st, pts[0], pts[1], pts[2], pts[3], mid - Vector3(0, 0, 1), shade.darkened(0.2))
		var mi := _mi(root, st, style.vc_mat("cloth", 0.9), "Strip%d" % k)
		mi.position = Vector3(x + sw * 0.5, top, glass + 0.04)
		mi.set_meta("sway", rs.rng(0.04, 0.12))
		x += sw


## Tidningar på rutorna (som någon klistrat upp för att inte se ut, eller in): gulnade blad, några lösa hörn.
static func _papers(root: Node3D, w: float, h: float, glass: float, rs: Object) -> void:
	var n: int = int(rs.rng(3.0, 7.0))
	for k in n:
		var sz := Vector2(rs.rng(0.32, 0.45), rs.rng(0.42, 0.58))
		var qm := QuadMesh.new()
		qm.size = sz
		var sm := ShaderMaterial.new()
		sm.shader = PAPER
		qm.material = sm
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.position = Vector3(rs.rng(-w * 0.5 + sz.x * 0.5, w * 0.5 - sz.x * 0.5), rs.rng(-h * 0.5 + sz.y * 0.5, h * 0.3), glass + 0.012 + 0.002 * k)
		mi.rotation = Vector3(0, 0, rs.rng(-0.12, 0.12))
		mi.set_instance_shader_parameter("seed", rs.rng(0.0, 100.0))
		mi.set_instance_shader_parameter("tone", rs.rng(0.4, 1.0))
		mi.set_instance_shader_parameter("size", sz)
		root.add_child(mi)


## Läkarrock på en galge, hänger i en snodd från fönsterkarmen. Ingen i den.
static func _coat(root: Node3D, h: float, glass: float, rs: Object, style: Object) -> void:
	var piv := Node3D.new()
	piv.name = "Coat"
	piv.position = Vector3(rs.rng(-0.15, 0.15), h * 0.5 + 0.05, glass + 0.22)
	piv.rotation.y = rs.rng(-0.3, 0.3)
	piv.set_meta("sway", 0.05)
	root.add_child(piv)
	var cord := Geo.begin()
	var white := Color.WHITE
	Geo.cylinder(cord, Vector3.ZERO, Vector3(0, -0.16, 0), 0.003, 4, Color(0.2, 0.18, 0.15), false)
	# galgen: krok och en böjd stång
	Geo.cylinder(cord, Vector3(0, -0.16, 0), Vector3(0, -0.21, 0), 0.004, 4, Color(0.3, 0.28, 0.25), false)
	Geo.cylinder(cord, Vector3(-0.2, -0.27, 0), Vector3(0, -0.21, 0), 0.008, 5, Color(0.42, 0.3, 0.2), false)
	Geo.cylinder(cord, Vector3(0, -0.21, 0), Vector3(0.2, -0.27, 0), 0.008, 5, Color(0.42, 0.3, 0.2), false)
	_mi(piv, cord, style.vc_mat("prop", 0.6), "Hanger")
	# rocken: en ellipsformad mantel i ringar från axlarna och ner, öppen fram nertill, ärmar som hänger
	var coat := Geo.begin()
	var prof := [[-0.25, 0.06, 0.05], [-0.28, 0.2, 0.09], [-0.4, 0.21, 0.11], [-0.7, 0.19, 0.1], [-0.95, 0.21, 0.11], [-1.2, 0.24, 0.12]]
	var n := 14
	for j in prof.size() - 1:
		var a0: Array = prof[j]
		var a1: Array = prof[j + 1]
		for k in n:
			var t0 := float(k) / n * TAU
			var t1 := float(k + 1) / n * TAU
			# öppning fram (z+) nedanför bröstet
			if j >= 2 and absf(wrapf(t0 + PI * 0.5 - PI * 0.5, -PI, PI) - PI * 0.5) < 0.25:
				continue
			var p00 := Vector3(cos(t0) * a0[1], a0[0], sin(t0) * a0[2])
			var p01 := Vector3(cos(t1) * a0[1], a0[0], sin(t1) * a0[2])
			var p11 := Vector3(cos(t1) * a1[1], a1[0], sin(t1) * a1[2])
			var p10 := Vector3(cos(t0) * a1[1], a1[0], sin(t0) * a1[2])
			var mid := (p00 + p11) * 0.5
			Geo.face4(coat, p00, p01, p11, p10, Vector3(0, mid.y, 0), white)
			Geo.face4(coat, p00, p01, p11, p10, Vector3(mid.x * 4.0, mid.y, mid.z * 4.0), white.darkened(0.3))
	# krage
	Geo.cylinder(coat, Vector3(0, -0.22, 0.0), Vector3(0, -0.27, 0.02), 0.07, 10, white, false)
	# ärmar: rör från axeln och ner längs sidan
	var ring: Array = []
	ring.resize(6)
	ring.fill(white)
	for sx in [-1.0, 1.0]:
		Geo.tube(coat, [Vector3(sx * 0.2, -0.3, 0), Vector3(sx * 0.23, -0.55, 0.01), Vector3(sx * 0.22, -0.85, 0.03)], [0.055, 0.05, 0.045], 6, [ring, ring, ring], 0.0)
	var cond := 0.9
	var mi := _mi(piv, coat, Wear.material(style, "paint", [0.82, 0.81, 0.76], cond), "Body")
	mi.set_instance_shader_parameter("seed", rs.rng(0.0, 300.0))


## Madrass lutad mot fönstret: randigt bolstervar, fläckar.
static func _mattress(root: Node3D, w: float, fl: float, glass: float, rs: Object, style: Object) -> void:
	var st := Geo.begin()
	var L := 1.85
	var tilt: float = rs.rng(0.18, 0.32)
	var b := Basis(Vector3.RIGHT, -tilt)
	var base := Vector3(rs.rng(-0.1, 0.1), fl, glass + sin(tilt) * L + 0.1)
	var stripes := 14
	for k in stripes:
		var x0 := -0.42 + 0.84 * float(k) / stripes
		var c := Color(0.72, 0.7, 0.62) if k % 2 == 0 else Color(0.45, 0.5, 0.58)
		c = c.darkened(rs.rng(0.1, 0.35))
		Geo.box(st, base + b * Vector3(x0 + 0.03, L * 0.5, 0), Vector3(0.03, L * 0.5, 0.07), c, b)
	_mi(root, st, style.vc_mat("cloth", 0.9), "Mattress")
