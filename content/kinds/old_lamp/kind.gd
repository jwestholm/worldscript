extends RefCounted
## Gamla lampor i prästgården. 0-2 hänger i taket (data.ceiling_h, satt av interior.furnish) i en pendel
## ("Pendant", vridpunkt i taket) som kan gunga; 3 står på ett bord (data.y_off sätts av möbleraren).
## 0 mässingskrona med tre armar, glasskärmar och orange pärlfransar; 1 glaspendel från femtiotalet (opalglas
## med mässingshatt, i sladd); 2 plafond: mässingsring med en frostad glasskål tätt under taket;
## 3 liten mässingslampa med veckad tygskärm; 4 lampett på väggen (data.hang_y): väggplatta, svängd arm,
## ljusmanschett och en liten veckad skärm, ryggen mot väggen (-z); 5 kristallkrona i kedja: mässingsring med
## sex armar och vita ljuspipor, girlanger av slipade prismor mellan armarna och droppar runt ringen.
## Glödlamporna och skärmarna lyser varmt efter mörkret (style.dark, 0 = dag); 0-2 har ett varmt rumsljus
## (OmniLight3D utan skugga, ~5 m) som är släckt i dagsljus.

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")

const WARM := Color(1.0, 0.76, 0.48)
const FROST := Color(0.92, 0.9, 0.86)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 5)
	var cond := snappedf(clampf(float(p.get("condition", 0.5)), 0.0, 1.0), 0.1)
	var dk := float(style.get("dark")) if style != null and style.get("dark") != null else 0.0
	if bool(p.get("lit", false)):
		dk = 1.0
	var glow := clampf((dk - 0.15) / 0.6, 0.0, 1.0)
	var root: Node3D = HauntNode.new()
	var bowl: Color = F.color_param(p.get("glass_color", []), FROST) if v == 2 else FROST
	var arms: int = clampi(int(p.get("arms", 3)), 3, 6) if v == 0 else 3
	var mesh_key: String = "old_lamp:%d:%.1f:%.2f:%s:%d" % [v, cond, snappedf(glow, 0.05), str(bowl), arms]
	var mesh: ArrayMesh = style.cached(mesh_key, func() -> ArrayMesh:
		return _build(v, cond, snappedf(glow, 0.05), style, bowl, arms))
	if v == 3:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
		return root
	if v == 4:
		var hy := float(p.get("hang_y", 1.75))
		var smi := MeshInstance3D.new()
		smi.mesh = mesh
		smi.position = Vector3(0, hy, 0)
		root.add_child(smi)
		var sl := OmniLight3D.new()
		sl.name = "Light"
		sl.light_color = WARM
		sl.omni_range = 2.6
		sl.omni_attenuation = 1.6
		sl.shadow_enabled = false
		sl.light_energy = 0.45 * glow
		sl.visible = glow > 0.0
		sl.position = Vector3(0, hy + 0.12, 0.2)
		root.add_child(sl)
		return root
	var h := float(p.get("ceiling_h", 2.6))
	var body_drop: float = [0.62, 0.55, 0.0, 0.0, 0.0, 0.42][v]
	# kronans underkant (0,5 m under kroppen) ska hänga över huvudhöjd
	var drop := clampf(body_drop, 0.0, maxf(h - (2.45 if v == 5 else 1.9), 0.0)) if v < 2 or v == 5 else 0.0
	var fixed := Geo.begin()
	var brass := Color(0.66, 0.52, 0.28)
	# takrosetten
	PG.lathe(fixed, [[h - 0.035, 0.0], [h - 0.035, 0.03], [h - 0.03, 0.05], [h - 0.012, 0.062], [h, 0.064]], brass, 0.0, 0.0, 18, false)
	var fm := ArrayMesh.new()
	Geo.commit(fixed, fm, Wear.material(style, "brass", [0.66, 0.52, 0.28], cond))
	var fmi := MeshInstance3D.new()
	fmi.mesh = fm
	root.add_child(fmi)
	var pend := Node3D.new()
	pend.name = "Pendant"
	pend.position = Vector3(0, h - 0.035, 0)
	root.add_child(pend)
	# kedja (kronan) eller sladd (pendeln) ner till kroppen
	var link := Geo.begin()
	if v == 0 or v == 5:
		var n := int(drop / 0.028)
		for k in n:
			var y := -float(k) * 0.028 - 0.014
			var ax := Vector3.RIGHT if k % 2 == 0 else Vector3.BACK
			PG.oval_ring(link, Vector3(0, y, 0), ax, Vector3.UP, 0.007, 0.016, 0.0022, brass, 10, 4)
	elif v == 1:
		Geo.cylinder(link, Vector3.ZERO, Vector3(0, -drop, 0), 0.0035, 6, Color(0.12, 0.11, 0.1), false)
	if v < 2 or v == 5:
		var lm := ArrayMesh.new()
		Geo.commit(link, lm, Wear.material(style, "brass", [0.66, 0.52, 0.28], cond) if v != 1 else style.vc_mat("old_lamp_cord", 0.7))
		var lmi := MeshInstance3D.new()
		lmi.mesh = lm
		pend.add_child(lmi)
	var bmi := MeshInstance3D.new()
	bmi.mesh = mesh
	bmi.position = Vector3(0, -drop, 0)
	pend.add_child(bmi)
	var lt := OmniLight3D.new()
	lt.name = "Light"
	lt.light_color = WARM
	lt.omni_range = 5.0
	lt.omni_attenuation = 1.4
	lt.shadow_enabled = false
	var li := mini(v, 3)
	lt.light_energy = [1.6, 1.2, 1.1, 1.8][li] * glow
	lt.visible = glow > 0.0
	lt.position = Vector3(0, -drop - [0.18, 0.14, 0.09, 0.12][li], 0)
	pend.add_child(lt)
	return root


static func _glass_mat(style: Object, key: String, col: Color, emit: Color, glow: float, alpha: float = 1.0) -> StandardMaterial3D:
	return style.cached("old_lamp_glass:%s:%.2f" % [key, glow], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col.r, col.g, col.b, alpha)
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.25
		m.metallic_specular = 0.7
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = 0.02 + glow * 2.2
		return m)


static func _build(v: int, cond: float, glow: float, style: Object, bowl: Color = FROST, arms: int = 3) -> ArrayMesh:
	var parts := PG.Parts.new()
	var br := parts.get_st("brass")
	var w := Color.WHITE
	var mats := {"brass": Wear.material(style, "brass", [0.68, 0.53, 0.27], cond)}
	match v:
		0:
			var glass := parts.get_st("glass")
			var bead := parts.get_st("bead")
			var bulb := parts.get_st("bulb")
			# mittstammen: balustrar, en kula och en ekollon nedtill
			PG.lathe(br, [[0.0, 0.012], [-0.02, 0.012], [-0.03, 0.02], [-0.06, 0.012], [-0.09, 0.016], [-0.11, 0.03], [-0.15, 0.045],
				[-0.19, 0.04], [-0.21, 0.02], [-0.25, 0.015], [-0.28, 0.03], [-0.3, 0.04], [-0.32, 0.03], [-0.36, 0.012], [-0.38, 0.0]].map(func(q: Array) -> Array: return [q[0], q[1]]), w, 0.0, 0.0, 16)
			for k: int in arms:
				var a: float = TAU * float(k) / float(arms) + PI / 6.0
				var d := Vector3(cos(a), 0, sin(a))
				# armen: ut och upp i en S-båge, sedan ner till skärmhållaren
				var pts: Array = []
				var rad: Array = []
				for j in 13:
					var t := float(j) / 12.0
					var rr := 0.03 + t * 0.25
					var y := -0.17 + sin(t * PI) * 0.07 - t * 0.02
					pts.append(d * rr + Vector3(0, y, 0))
					rad.append(lerpf(0.009, 0.006, t))
				PG.rod(br, pts, rad, w, 8)
				# en liten volut under armen
				PG.scroll(br, d * 0.09 + Vector3(0, -0.2, 0), d, Vector3.DOWN, PI * 0.0, PI * 1.6, 0.04, 0.012, 0.005, 0.003, w, 12, 5)
				var tip: Vector3 = pts[pts.size() - 1]
				# hållaren och skärmen (klocka, öppning nedåt) med pärlfrans
				PG.lathe(br, [[0.0, 0.006], [-0.015, 0.012], [-0.03, 0.028], [-0.034, 0.03]].map(func(q: Array) -> Array: return [tip.y + float(q[0]), q[1]]), w, tip.x, tip.z, 12)
				var sc := tip + Vector3(0, -0.03, 0)
				var prof := [[0.0, 0.03], [-0.02, 0.045], [-0.05, 0.065], [-0.08, 0.08], [-0.1, 0.088], [-0.11, 0.09]]
				var rings: Array = []
				for pr: Array in prof:
					rings.append(PG.circle(sc.y + float(pr[0]), float(pr[1]), sc.x, sc.z, 20))
				PG.stack(glass, rings, w, false, false)
				PG.lathe(bulb, [[-0.02, 0.012], [-0.03, 0.02], [-0.06, 0.024], [-0.075, 0.014], [-0.08, 0.0]].map(func(q: Array) -> Array: return [sc.y + float(q[0]), q[1]]), w, sc.x, sc.z, 10)
				PG.oval_ring(br, sc + Vector3(0, -0.11, 0), Vector3.RIGHT, Vector3.BACK, 0.091, 0.091, 0.003, w, 24, 4)
				for s in 26:
					var sa := TAU * float(s) / 26.0
					var top := sc + Vector3(cos(sa) * 0.09, -0.112, sin(sa) * 0.09)
					var ln := 0.05 + 0.012 * float(s % 2)
					Geo.cylinder(bead, top, top + Vector3(0, -ln, 0), 0.0012, 3, w, false)
					for b in 4:
						PG.blob(bead, top + Vector3(0, -ln * float(b + 1) / 4.0, 0), 0.0035 if b < 3 else 0.005, w)
			mats["glass"] = _glass_mat(style, "amber", Color(0.95, 0.8, 0.55), Color(1.0, 0.7, 0.38), glow, 0.82)
			mats["bulb"] = _glass_mat(style, "bulb", Color(0.98, 0.95, 0.85), Color(1.0, 0.82, 0.55), glow * 1.5)
			mats["bead"] = style.cached("old_lamp_beads", func() -> StandardMaterial3D:
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.92, 0.42, 0.08)
				m.roughness = 0.15
				m.metallic_specular = 0.9
				m.emission_enabled = true
				m.emission = Color(0.6, 0.2, 0.02)
				m.emission_energy_multiplier = 0.15
				return m)
		1:
			var glass := parts.get_st("glass")
			var bulb := parts.get_st("bulb")
			# mässingshatt, sedan en hög kupa av opalglas med en tjockare kant
			PG.lathe(br, [[0.0, 0.008], [-0.02, 0.01], [-0.03, 0.024], [-0.045, 0.04], [-0.05, 0.042]], w, 0.0, 0.0, 18)
			var rings: Array = []
			for pr: Array in [[-0.045, 0.038], [-0.06, 0.058], [-0.09, 0.08], [-0.13, 0.1], [-0.18, 0.118], [-0.22, 0.13], [-0.25, 0.14], [-0.262, 0.142], [-0.268, 0.138]]:
				rings.append(PG.circle(float(pr[0]), float(pr[1]), 0.0, 0.0, 28))
			PG.stack(glass, rings, w, false, false)
			PG.lathe(bulb, [[-0.05, 0.012], [-0.07, 0.022], [-0.11, 0.03], [-0.13, 0.018], [-0.14, 0.0]], w, 0.0, 0.0, 12)
			mats["glass"] = _glass_mat(style, "opal", Color(0.93, 0.9, 0.82), Color(1.0, 0.85, 0.62), glow)
			mats["bulb"] = _glass_mat(style, "bulb", Color(0.98, 0.95, 0.85), Color(1.0, 0.82, 0.55), glow * 1.5)
		2:
			var glass := parts.get_st("glass")
			var bulb := parts.get_st("bulb")
			# plafonden: platta mot taket, mässingsring med tre skruvar, en frostad skål under
			PG.lathe(br, [[-0.035, 0.0], [-0.035, 0.08], [-0.05, 0.1], [-0.07, 0.17], [-0.075, 0.175], [-0.082, 0.17]], w, 0.0, 0.0, 28, false)
			for k in 3:
				var a := TAU * float(k) / 3.0
				PG.blob(br, Vector3(cos(a) * 0.17, -0.077, sin(a) * 0.17), 0.008, w)
			var rings: Array = []
			for pr: Array in [[-0.075, 0.165], [-0.1, 0.155], [-0.125, 0.13], [-0.145, 0.095], [-0.155, 0.05], [-0.158, 0.0]]:
				rings.append(PG.circle(float(pr[0]), maxf(float(pr[1]), 0.001), 0.0, 0.0, 28))
			PG.stack(glass, rings, w, false, false)
			PG.blob(br, Vector3(0, -0.162, 0), 0.012, w)
			PG.lathe(bulb, [[-0.04, 0.015], [-0.06, 0.026], [-0.09, 0.03], [-0.11, 0.0]], w, 0.0, 0.0, 12)
			var emission: Color = Color(1.0, 0.86, 0.66) if bowl == FROST else bowl.lightened(0.27)
			mats["glass"] = _glass_mat(style, "frost:%s" % str(bowl), bowl, emission, glow, 0.9)
			mats["bulb"] = _glass_mat(style, "bulb", Color(0.98, 0.95, 0.85), Color(1.0, 0.82, 0.55), glow * 1.5)
		3:
			var shade := parts.get_st("shade")
			var bulb := parts.get_st("bulb")
			# rund fot med vulst, smal svarvad stam, strömbrytare med vred, veckad tygskärm (kon)
			PG.lathe(br, [[0.0, 0.0], [0.0, 0.07], [0.006, 0.072], [0.014, 0.066], [0.02, 0.05], [0.026, 0.024], [0.036, 0.016], [0.05, 0.012],
				[0.06, 0.018], [0.07, 0.012], [0.2, 0.009], [0.21, 0.016], [0.24, 0.016], [0.25, 0.01], [0.27, 0.012], [0.29, 0.012]], w, 0.0, 0.0, 18)
			Geo.cylinder(br, Vector3(0.012, 0.226, 0), Vector3(0.03, 0.226, 0), 0.003, 6, w)
			PG.blob(br, Vector3(0.033, 0.226, 0), 0.006, w)
			PG.lathe(bulb, [[0.29, 0.014], [0.31, 0.022], [0.34, 0.026], [0.36, 0.014], [0.365, 0.0]], w, 0.0, 0.0, 10)
			# skärmens hållare: tre trådar upp till ringen
			for k in 3:
				var a := TAU * float(k) / 3.0
				Geo.cylinder(br, Vector3(0, 0.3, 0), Vector3(cos(a) * 0.05, 0.39, sin(a) * 0.05), 0.0015, 4, w, false)
			# veckad skärm: 24 veck, utåt och inåt varannan
			var n := 48
			var yb := 0.27
			var yt := 0.4
			for k in n:
				var a0 := TAU * float(k) / float(n)
				var a1 := TAU * float(k + 1) / float(n)
				var rb0 := 0.11 * (1.0 + 0.04 * float(k % 2))
				var rb1 := 0.11 * (1.0 + 0.04 * float((k + 1) % 2))
				var rt0 := 0.055 * (1.0 + 0.06 * float(k % 2))
				var rt1 := 0.055 * (1.0 + 0.06 * float((k + 1) % 2))
				var cream := Color(0.9, 0.84, 0.7)
				Geo.face4(shade, Vector3(cos(a0) * rb0, yb, sin(a0) * rb0), Vector3(cos(a1) * rb1, yb, sin(a1) * rb1), Vector3(cos(a1) * rt1, yt, sin(a1) * rt1), Vector3(cos(a0) * rt0, yt, sin(a0) * rt0), Vector3(0, 0.33, 0), cream)
			PG.oval_ring(br, Vector3(0, yb, 0), Vector3.RIGHT, Vector3.BACK, 0.112, 0.112, 0.002, w, 32, 4)
			PG.oval_ring(br, Vector3(0, yt, 0), Vector3.RIGHT, Vector3.BACK, 0.057, 0.057, 0.002, w, 24, 4)
			mats["shade"] = style.cached("old_lamp_shade:%.2f" % glow, func() -> StandardMaterial3D:
				var m := StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = true
				m.roughness = 0.9
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.emission_enabled = true
				m.emission = Color(1.0, 0.72, 0.42)
				m.emission_energy_multiplier = 0.01 + glow * 1.6
				# ljuset lyser igenom tyget
				m.backlight_enabled = true
				m.backlight = Color(0.6, 0.45, 0.3)
				return m)
			mats["bulb"] = _glass_mat(style, "bulb", Color(0.98, 0.95, 0.85), Color(1.0, 0.82, 0.55), glow * 1.5)
		4:
			var shade4 := parts.get_st("shade")
			var bulb4 := parts.get_st("bulb")
			# väggplatta (oval med list), svängd arm ut från väggen och upp, ljusmanschett, liten veckad skärm
			Geo.box(br, Vector3(0, -0.02, 0.006), Vector3(0.035, 0.07, 0.006), w)
			PG.blob(br, Vector3(0, -0.02, 0.016), 0.014, w)
			var arm: Array = []
			for k in 9:
				var t := float(k) / 8.0
				arm.append(Vector3(0, -0.04 + 0.06 * t * t, 0.016 + 0.15 * sin(t * PI * 0.5)))
			for k in arm.size() - 1:
				Geo.cylinder(br, arm[k], arm[k + 1], 0.0055, 6, w, false)
			var tip: Vector3 = arm[-1]
			PG.lathe(br, [[0.0, 0.0], [0.0, 0.012], [0.008, 0.03], [0.014, 0.032], [0.02, 0.018], [0.05, 0.01], [0.055, 0.0]], w, tip.x, tip.z, 14)
			PG.lathe(bulb4, [[0.05, 0.009], [0.07, 0.014], [0.09, 0.012], [0.105, 0.0]], w, tip.x, tip.z, 10)
			var n4 := 32
			for k in n4:
				var a0 := TAU * float(k) / float(n4)
				var a1 := TAU * float(k + 1) / float(n4)
				var rb0 := 0.065 * (1.0 + 0.05 * float(k % 2))
				var rb1 := 0.065 * (1.0 + 0.05 * float((k + 1) % 2))
				var rt0 := 0.035 * (1.0 + 0.06 * float(k % 2))
				var rt1 := 0.035 * (1.0 + 0.06 * float((k + 1) % 2))
				var c4 := Vector3(tip.x, 0.0, tip.z)
				var cream4 := Color(0.62, 0.16, 0.1) # röd sidenskärm som i salen
				Geo.face4(shade4, c4 + Vector3(cos(a0) * rb0, 0.04, sin(a0) * rb0), c4 + Vector3(cos(a1) * rb1, 0.04, sin(a1) * rb1),
					c4 + Vector3(cos(a1) * rt1, 0.12, sin(a1) * rt1), c4 + Vector3(cos(a0) * rt0, 0.12, sin(a0) * rt0), c4 + Vector3(0, 0.08, 0), cream4)
			mats["shade"] = style.cached("old_lamp_shade:%.2f" % glow, func() -> StandardMaterial3D:
				var m := StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = true
				m.roughness = 0.9
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.emission_enabled = true
				m.emission = Color(1.0, 0.72, 0.42)
				m.emission_energy_multiplier = 0.01 + glow * 1.6
				m.backlight_enabled = true
				m.backlight = Color(0.6, 0.45, 0.3)
				return m)
			mats["bulb"] = _glass_mat(style, "bulb", Color(0.98, 0.95, 0.85), Color(1.0, 0.82, 0.55), glow * 1.5)
		5:
			var cry := parts.get_st("crystal")
			var bulb := parts.get_st("bulb")
			var wax := parts.get_st("wax")
			# mittstammen med en glaskula, ringen som bär armarna och en krönring med små droppar
			PG.lathe(br, [[0.0, 0.012], [-0.04, 0.012], [-0.06, 0.03], [-0.08, 0.014], [-0.24, 0.012], [-0.27, 0.035], [-0.3, 0.05], [-0.33, 0.035], [-0.37, 0.015], [-0.4, 0.0]], w, 0.0, 0.0, 16)
			PG.blob(cry, Vector3(0, -0.16, 0), 0.045, w)
			PG.oval_ring(br, Vector3(0, -0.3, 0), Vector3.RIGHT, Vector3.BACK, 0.25, 0.25, 0.006, w, 40, 5)
			PG.oval_ring(br, Vector3(0, -0.06, 0), Vector3.RIGHT, Vector3.BACK, 0.12, 0.12, 0.004, w, 28, 4)
			for k in 12:
				var a := TAU * float(k) / 12.0
				if k % 2 == 0:
					Geo.cylinder(br, Vector3(cos(a) * 0.012, -0.3, sin(a) * 0.012), Vector3(cos(a) * 0.25, -0.3, sin(a) * 0.25), 0.0025, 4, w, false)
				_drop(cry, Vector3(cos(a) * 0.12, -0.065, sin(a) * 0.12), 0.05, 0.011, w)
			var tips: Array = []
			for k in 6:
				var a := TAU * float(k) / 6.0
				var d := Vector3(cos(a), 0, sin(a))
				# armen: från ringen ut och upp till ljuspipan
				var pts: Array = []
				var rad: Array = []
				for j in 9:
					var t := float(j) / 8.0
					pts.append(d * (0.25 + 0.08 * sin(t * PI * 0.5)) + Vector3(0, -0.3 - 0.05 * sin(t * PI) + t * 0.1, 0))
					rad.append(0.006)
				PG.rod(br, pts, rad, w, 6)
				var tip: Vector3 = pts[pts.size() - 1]
				tips.append(tip)
				# ljusmanschetten (glasskål), den vita pipan och en flamformad glödlampa
				PG.lathe(cry, [[0.0, 0.0], [0.01, 0.03], [0.018, 0.04], [0.02, 0.04]].map(func(q: Array) -> Array: return [tip.y + float(q[0]), q[1]]), w, tip.x, tip.z, 12, false)
				PG.lathe(wax, [[0.012, 0.011], [0.1, 0.011], [0.1, 0.0]].map(func(q: Array) -> Array: return [tip.y + float(q[0]), q[1]]), w, tip.x, tip.z, 10)
				PG.lathe(bulb, [[0.1, 0.004], [0.115, 0.012], [0.13, 0.011], [0.15, 0.0]].map(func(q: Array) -> Array: return [tip.y + float(q[0]), q[1]]), w, tip.x, tip.z, 10)
				# droppen under manschetten
				_drop(cry, tip + Vector3(d.x * 0.04, -0.005, d.z * 0.04), 0.06, 0.012, w)
			# girlanger av prismor mellan armarna, och långa droppar runt ringen
			for k in 6:
				var a0: Vector3 = tips[k] * Vector3(1, 0, 1) * 0.92 + Vector3(0, -0.215, 0)
				var a1: Vector3 = tips[(k + 1) % 6] * Vector3(1, 0, 1) * 0.92 + Vector3(0, -0.215, 0)
				for b in 11:
					var t := float(b + 1) / 12.0
					var q := a0.lerp(a1, t) + Vector3(0, -sin(t * PI) * 0.09, 0)
					PG.blob(cry, q, 0.0065, w)
				var mid := (a0 + a1) * 0.5 + Vector3(0, -0.09, 0)
				_drop(cry, mid + Vector3(0, -0.012, 0), 0.07, 0.014, w)
			for k in 18:
				var a := TAU * (float(k) + 0.5) / 18.0
				var top := Vector3(cos(a) * 0.245, -0.306, sin(a) * 0.245)
				for b in 3:
					PG.blob(cry, top + Vector3(0, -0.012 - 0.016 * float(b), 0), 0.006, w)
				_drop(cry, top + Vector3(0, -0.058, 0), 0.055 + 0.02 * float(k % 2), 0.011, w)
			_drop(cry, Vector3(0, -0.4, 0), 0.09, 0.022, w)
			mats["crystal"] = style.cached("old_lamp_crystal:%.2f" % glow, func() -> StandardMaterial3D:
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.9, 0.93, 0.95, 0.55)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.roughness = 0.04
				m.metallic = 0.3
				m.metallic_specular = 1.0
				m.rim_enabled = true
				m.rim = 0.6
				m.emission_enabled = true
				m.emission = Color(1.0, 0.85, 0.65)
				m.emission_energy_multiplier = 0.01 + glow * 0.5
				return m)
			mats["wax"] = style.vc_mat("old_lamp_wax", 0.55)
			mats["bulb"] = _glass_mat(style, "bulb", Color(0.98, 0.95, 0.85), Color(1.0, 0.82, 0.55), glow * 1.5)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


## En slipad kristalldroppe (åttakantig, spetsig nedåt) som hänger med toppen i top.
static func _drop(st: SurfaceTool, top: Vector3, length: float, r: float, col: Color) -> void:
	var mid: Array = []
	var hi: Array = []
	var lo: Array = []
	for i in 8:
		var a := TAU * float(i) / 8.0
		mid.append(top + Vector3(cos(a) * r, -length * 0.35, sin(a) * r))
		hi.append(top + Vector3(cos(a) * r * 0.2, -0.002, sin(a) * r * 0.2))
		lo.append(top + Vector3(cos(a) * r * 0.08, -length, sin(a) * r * 0.08))
	Geo.hull(st, mid, hi, col)
	Geo.hull(st, lo, mid, col)
