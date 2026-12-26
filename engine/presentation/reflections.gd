extends Node3D
const Prof = preload("res://engine/core/prof.gd")
## Speglingar (motor). Speglar, fönsterglas och andra plana blanka ytor visar en kamerabild av världen,
## spegelvänd, med det som finns bakom spelaren. Små blanka saker (glas, kakel, kranar) fångar rumsprober.
##
## Ytor: en MeshInstance3D med meta "reflector" (se `surface` och `tag`). Innehåll (kinds) skapar dem med
## de statiska hjälparna eller via manifestets "reflect": [{at, size, kind: mirror|glass, normal, up, strength,
## wear}]. Ytan får ligga i vilken form som helst i sitt plan (rutor i ett fönster); bildfönstret är rektangeln.
##
## Budget: de `max_live` ytor som syns störst på skärmen får varsin spegelkamera (SubViewport) i en upplösning
## efter storlek; övriga visar bara sitt grundmaterial. Kvalitetsprofilen styr (mirrors_max, mirror_res).
##
## Lager: LAYER_MIRROR = själva spegelytorna (syns inte i andra speglar).
##        LAYER_REFLECTION_ONLY = saker som bara syns i speglar: spelarens kropp, och det spel vill ha där
##        (i skräckdemot: det som står bakom en). Huvudkameran ser aldrig det lagret.

const MASK_MIRROR := 1 << 18
const MASK_REFLECTION_ONLY := 1 << 19
## Rumsproberna ligger på ett eget lager: spegelkamerorna ser dem inte när huvudbilden har SDFGI (en
## interiörprob stänger ute omgivningsljuset, och utan SDFGI blir rummet då svart i spegeln)
const MASK_PROBES := 1 << 17
const MIRROR_SHADER := preload("res://engine/presentation/shaders/mirror.gdshader")
const GLASS_SHADER := preload("res://engine/presentation/shaders/glass.gdshader")

var max_live := 2
var res := 384
var max_dist := 14.0
var mirror_gi_color := Color(0.92, 0.88, 0.8) ## omgivningsljuset i speglarna när huvudbilden har SDFGI
var mirror_gi_energy := 0.55
var main_cam: Camera3D
var surfaces: Array = [] # MeshInstance3D med meta "reflector"
var _pool: Array = [] # {vp: SubViewport, cam: Camera3D, owner: MeshInstance3D|null}
var probes: Array = []
var torch: SpotLight3D # spelarens lampa: träffar den en spegel kastas ljuset tillbaka (bounce)
var _bounce: SpotLight3D
var stats := {"live": 0, "candidates": 0}
var _ctx: Object
var _glass_every := 3
# spegelkamerornas miljö: som huvudkamerans men utan de dyra skärmeffekterna (de syns knappt i en
# liten, sliten spegel och kostar lika mycket som en hel bildruta till)
var _mirror_env: Environment
var _mirror_env_src: Environment
var _log := "--refl-log" in OS.get_cmdline_user_args()
var _log_t := 0.0
var _clock := 0.0 ## sekunder sedan start (för cachen av siktlinjerna)
var _log_n := 0


## Spelarens kamera ska inte se det som bara finns i speglar.
static func setup_main_camera(cam: Camera3D) -> void:
	cam.cull_mask &= ~MASK_REFLECTION_ONLY


## Gör en nod synlig bara i speglar (alla meshar under den).
static func reflection_only(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = MASK_REFLECTION_ONLY
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		reflection_only(c)


## En rektangulär spegelyta. Lokala koordinater i föräldern: mitt c, normal n (ut mot betraktaren), upp up.
## kind "mirror" (ogenomskinlig) eller "glass" (genomskinlig, Fresnel, båda sidor).
static func surface(c: Vector3, n: Vector3, up: Vector3, size: Vector2, kind := "mirror", opts := {}) -> MeshInstance3D:
	var nn := n.normalized()
	var uu := (up - nn * up.dot(nn)).normalized()
	var rr := uu.cross(nn)
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := [c - rr * hw - uu * hh, c + rr * hw - uu * hh, c + rr * hw + uu * hh, c - rr * hw + uu * hh]
	# Godot: framsidan är medurs sedd framifrån
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_normal(nn)
		st.set_uv(Vector2(float(i == 1 or i == 2), float(i >= 2)))
		st.add_vertex(p[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	tag(mi, c, nn, uu, size, kind, opts)
	return mi


## Gör en befintlig mesh (som ligger i planet) till spegelyta med bildrektangeln c/size.
static func tag(mi: MeshInstance3D, c: Vector3, n: Vector3, up: Vector3, size: Vector2, kind := "mirror", opts := {}) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER if kind == "glass" else MIRROR_SHADER
	mat.set_shader_parameter("strength", float(opts.get("strength", 0.9 if kind == "mirror" else 0.3)))
	mat.set_shader_parameter("wear", float(opts.get("wear", 0.0)))
	var bc: Array = opts.get("base", [0.22, 0.24, 0.24] if kind == "mirror" else [0.55, 0.6, 0.58])
	mat.set_shader_parameter("base", Color(bc[0], bc[1], bc[2]))
	if kind == "glass":
		mat.set_shader_parameter("glass_alpha", float(opts.get("alpha", 0.28)))
	mi.material_override = mat
	mi.layers = MASK_MIRROR
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("reflector", {"c": c, "n": n.normalized(), "u": up.normalized(), "hw": size.x * 0.5, "hh": size.y * 0.5,
		"two_sided": kind == "glass" or bool(opts.get("two_sided", false)), "mat": mat, "live": 0.0, "kind": kind})


func setup(cam: Camera3D, root: Node, ctx: Object, profile: Dictionary, light: SpotLight3D = null) -> void:
	_ctx = ctx
	main_cam = cam
	torch = light
	if torch:
		_bounce = SpotLight3D.new()
		_bounce.name = "MirrorBounce"
		_bounce.light_color = torch.light_color
		_bounce.spot_angle = torch.spot_angle
		_bounce.spot_attenuation = torch.spot_attenuation
		_bounce.light_projector = torch.light_projector
		_bounce.shadow_enabled = false
		_bounce.light_cull_mask = 0xFFFFF & ~MASK_MIRROR
		_bounce.visible = false
		add_child(_bounce)
	max_live = int(profile.get("mirrors_max", 2))
	mirror_gi_energy = float(profile.get("mirror_gi_energy", mirror_gi_energy))
	_glass_every = int(profile.get("glass_every", 3))
	res = int(profile.get("mirror_res", 384))
	surfaces.clear()
	_collect(root)
	for i in max_live:
		var vp := SubViewport.new()
		vp.size = Vector2i(res, res)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0 # lampornas skuggor ritas annars om för varje spegel
		vp.use_occlusion_culling = true # som huvudvyn: väggarna skymmer resten av huset (annars ritas allt)
		vp.mesh_lod_threshold = 4.0 # spegelbilden är liten: grövre detaljnivå räcker
		var c := Camera3D.new()
		c.cull_mask = 0xFFFFF & ~MASK_MIRROR & ~(MASK_PROBES if bool(profile.get("sdfgi", false)) else 0)
		c.keep_aspect = Camera3D.KEEP_HEIGHT
		c.projection = Camera3D.PROJECTION_FRUSTUM
		vp.add_child(c)
		add_child(vp)
		c.current = true
		_pool.append({"vp": vp, "cam": c, "owner": null})
	if bool(profile.get("reflection_probes", false)):
		_room_probes(ctx)


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.has_meta("reflector"):
			surfaces.append(c)
		if c.get_child_count() > 0:
			_collect(c)


func _light_env(src: Environment) -> Environment:
	if src == null:
		return null
	if _mirror_env == null or _mirror_env_src != src or Engine.get_process_frames() % 30 == 0:
		_mirror_env = src.duplicate() as Environment
		_mirror_env_src = src
		_mirror_env.ssao_enabled = false
		_mirror_env.ssil_enabled = false
		_mirror_env.ssr_enabled = false
		_mirror_env.sdfgi_enabled = false
		if src.sdfgi_enabled:
			# utan SDFGI blir ett rum som bara lyses av studsljus svart i spegeln: ett platt omgivningsljus i dess
			# ställe (färg och styrka: mirror_gi_color, mirror_gi_energy i profilen; ljuset in genom fönstren)
			_mirror_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_mirror_env.ambient_light_color = mirror_gi_color
			_mirror_env.ambient_light_energy = mirror_gi_energy * src.sdfgi_energy
		_mirror_env.glow_enabled = false
		if _mirror_env.volumetric_fog_enabled:
			# volymdimman ersätts av vanlig dimma med samma färg
			_mirror_env.volumetric_fog_enabled = false
			_mirror_env.fog_enabled = true
	return _mirror_env


## Ytor som skapas efter bygget (dörrar, händelser).
func add(mi: MeshInstance3D) -> void:
	if not mi in surfaces:
		surfaces.append(mi)


func _process(delta: float) -> void:
	Prof.begin("reflect")
	_process_body(delta)
	Prof.end("reflect")


func _process_body(delta: float) -> void:
	_clock += delta
	if main_cam == null or _pool.is_empty():
		return
	var eye := main_cam.global_position
	var fwd := -main_cam.global_transform.basis.z
	var cand: Array = []
	surfaces = surfaces.filter(func(s): return is_instance_valid(s))
	for s in surfaces:
		var mi: MeshInstance3D = s
		if not mi.is_visible_in_tree():
			continue
		var r: Dictionary = mi.get_meta("reflector")
		var xf := mi.global_transform
		var c: Vector3 = xf * (r["c"] as Vector3)
		var to := c - eye
		var dist := to.length()
		if dist > max_dist or dist < 0.05:
			continue
		var n: Vector3 = (xf.basis * (r["n"] as Vector3)).normalized()
		var side := (eye - c).dot(n)
		if side < 0.0:
			if not r["two_sided"]:
				continue
			n = -n
			side = -side
		if side < 0.03:
			continue
		# framför kameran och inom synfältet (grovt: ytans mitt eller en hörna)
		var hw := float(r["hw"])
		var hh := float(r["hh"])
		var area := hw * hh * 4.0 * xf.basis.get_scale().x * xf.basis.get_scale().y
		if to.normalized().dot(fwd) < 0.2 and dist > maxf(hw, hh) * 1.5:
			continue
		if not main_cam.is_position_in_frustum(c) and dist > maxf(hw, hh) * 1.2:
			continue
		# bakom en vägg (spegeln i rummet bredvid): ingen kamera
		# (sparas per yta: räknas om när ögat har flyttat sig en bit eller efter en stund, inte varje bildruta)
		if dist > 1.5 and _ctx != null and _ctx.get("structure") != null:
			var be: Vector3 = r.get("blk_eye", Vector3.INF)
			if be.distance_to(eye) > 0.35 or _clock - float(r.get("blk_t", -1e9)) > 0.5:
				var tip := c + n * 0.25
				# möblerna (tunna kollisionslådor) skymmer inte: spegeln på en byrå står ovanpå sin egen låda
				r["blk"] = _ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(tip.x, tip.z), minf(eye.y, c.y) - 0.6, 0.6, 0.08)
				r["blk_eye"] = eye
				r["blk_t"] = _clock
			if bool(r["blk"]):
				continue
		var score := area * (side / dist) / (dist * dist + 0.2)
		cand.append([score, mi, c, n])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	stats["candidates"] = cand.size()
	var want := {}
	for i in mini(max_live, cand.size()):
		want[cand[i][1]] = cand[i]
	# släpp kameror som inte längre behövs
	for p in _pool:
		var o: Variant = p["owner"]
		if o != null and (not is_instance_valid(o) or not want.has(o)):
			if is_instance_valid(o):
				_set_live(o, 0.0, null)
			p["owner"] = null
			(p["vp"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var live_n := 0
	for mi in want:
		var p: Variant = null
		for q in _pool:
			if q["owner"] == mi:
				p = q
		if p == null:
			for q in _pool:
				if q["owner"] == null:
					p = q
					q["owner"] = mi
					break
		if p == null:
			continue
		var cd: Array = want[mi]
		_drive(p, mi, cd[2], cd[3], float(cd[0]))
		var r: Dictionary = mi.get_meta("reflector")
		r["live"] = minf(1.0, float(r["live"]) + delta * 6.0)
		_set_live(mi, float(r["live"]), (p["vp"] as SubViewport).get_texture())
		live_n += 1
	stats["live"] = live_n
	_bounce_step(cand)
	if _log:
		_log_t += delta
		if _log_t > 0.3:
			_log_t = 0.0
			_log_n += 1
			print("REFL ytor=%d kandidater=%d levande=%d prober=%d" % [surfaces.size(), cand.size(), live_n, probes.size()])
			var bestd := 1e9
			var bm: MeshInstance3D = null
			for s2 in surfaces:
				var dd := ((s2 as MeshInstance3D).global_transform * ((s2 as MeshInstance3D).get_meta("reflector")["c"] as Vector3)).distance_to(eye)
				if dd < bestd:
					bestd = dd
					bm = s2
			if bm:
				var rr: Dictionary = bm.get_meta("reflector")
				var cc: Vector3 = bm.global_transform * (rr["c"] as Vector3)
				var nn: Vector3 = (bm.global_transform.basis * (rr["n"] as Vector3)).normalized()
				print("REFL närmast d=%.2f synlig=%s side=%.2f framför=%.2f frustum=%s n=%s" % [bestd, bm.is_visible_in_tree(), (eye - cc).dot(nn), (cc - eye).normalized().dot(fwd), main_cam.is_position_in_frustum(cc), nn])
			for i in _pool.size():
				if _pool[i]["owner"] != null:
					var img := (_pool[i]["vp"] as SubViewport).get_texture().get_image()
					if img:
						img.save_png("user://refl_%d_%02d.png" % [i, _log_n])
						print("REFL bild %d %s %s" % [i, img.get_size(), ProjectSettings.globalize_path("user://refl_%d.png" % i)])


func _set_live(mi: MeshInstance3D, v: float, tex: Texture2D) -> void:
	var r: Dictionary = mi.get_meta("reflector")
	if v <= 0.0:
		r["live"] = 0.0
	var mat: ShaderMaterial = r["mat"]
	mat.set_shader_parameter("live", v)
	if tex:
		mat.set_shader_parameter("refl", tex)


## Spegelkamerans placering för ögat eye och ytan (mitt c, normal n mot ögat, upp u): {xf, offset, near}.
static func mirror_camera(eye: Vector3, c: Vector3, n: Vector3, u: Vector3) -> Dictionary:
	var d := (eye - c).dot(n)
	var pm := eye - n * (2.0 * d)
	var z := -n
	var x := u.cross(z).normalized()
	var b := Basis(x, u, z)
	var lc := b.inverse() * (c - pm)
	return {"xf": Transform3D(b, pm), "offset": Vector2(lc.x, lc.y), "near": maxf(0.02, -lc.z)}


## Ställ spegelkameran: spegelpunkten bakom planet, blicken vinkelrätt mot planet, bildfönstret = ytans rektangel
## (närplanet ligger i spegelplanet, så inget bakom spegeln kommer med).
## Glas speglar svagt: var tredje bildruta räcker (bild, kamera och shaderns parametrar ligger
## kvar oförändrade emellan, så bilden glider inte). Riktiga speglar uppdateras varje bildruta.
func _every(r: Dictionary) -> int:
	return _glass_every if String(r.get("kind", "mirror")) == "glass" else 1


func _drive(p: Dictionary, mi: MeshInstance3D, c: Vector3, n: Vector3, _score: float) -> void:
	var r: Dictionary = mi.get_meta("reflector")
	var ev := _every(r)
	if ev > 1 and float(r["live"]) > 0.0 and (Engine.get_process_frames() + _pool.find(p)) % ev != 0:
		return
	var xf := mi.global_transform
	var u: Vector3 = (xf.basis * (r["u"] as Vector3))
	u = (u - n * u.dot(n)).normalized()
	var sx := xf.basis.get_scale()
	var hw := float(r["hw"]) * sx.x
	var hh := float(r["hh"]) * sx.y
	var eye := main_cam.global_position
	var mc := mirror_camera(eye, c, n, u)
	var cam: Camera3D = p["cam"]
	cam.global_transform = mc["xf"]
	var near: float = mc["near"]
	cam.set_frustum(hh * 2.0, mc["offset"], near, near + max_dist * 2.5)
	var x: Vector3 = (mc["xf"] as Transform3D).basis.x
	var src_env: Environment = main_cam.environment
	if src_env == null and main_cam.get_world_3d() != null:
		src_env = main_cam.get_world_3d().environment
	cam.environment = _light_env(src_env)
	# upplösning efter hur stor ytan är på skärmen
	var dist := maxf(0.2, eye.distance_to(c))
	var frac := (hh * 2.0) / (2.0 * dist * tan(deg_to_rad(main_cam.fov) * 0.5))
	var vh := float(get_viewport().get_visible_rect().size.y) if get_viewport() else 720.0
	var h := int(clampf(frac * vh * 1.3, 64.0, float(res)))
	var w := int(clampf(h * hw / maxf(hh, 0.01), 32.0, res * 2.0))
	# i steg om 32 px, och bara vid tydlig skillnad (att byta storlek gör om renderytorna)
	w = maxi(32, (w + 16) / 32 * 32)
	h = maxi(32, (h + 16) / 32 * 32)
	var vp: SubViewport = p["vp"]
	var cur := vp.size
	if absi(cur.x - w) > maxi(32, cur.x / 4) or absi(cur.y - h) > maxi(32, cur.y / 4):
		vp.size = Vector2i(w, h)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _every(r) <= 1 else SubViewport.UPDATE_ONCE
	var mat: ShaderMaterial = r["mat"]
	mat.set_shader_parameter("c_w", c)
	mat.set_shader_parameter("x_w", x)
	mat.set_shader_parameter("u_w", u)
	mat.set_shader_parameter("half_size", Vector2(hw, hh))


## En reflektionsprob per rum (en gång, efter bygget): kakel, kranar, små glas och blanka golv speglar rummet
## i stället för himlen. Påverkar inte ljuset (bara reflektioner).
func _room_probes(ctx: Object) -> void:
	if ctx == null or ctx.get("structure") == null:
		return
	# fönsteryta per rum (rum utan fönster blir mörkare, rum med många fönster ljusare)
	var win_area := {}
	for bid in ctx.structure.buildings:
		for w in (ctx.structure.buildings[bid] as Dictionary).get("windows", []):
			var rid := "%s/%s" % [bid, String(w.get("room", ""))]
			win_area[rid] = float(win_area.get(rid, 0.0)) + float(w["w"]) * (float(w["y1"]) - float(w["y0"]))
	var n := 0
	for rm in ctx.structure.rooms:
		if n >= 40:
			break
		var rc: Rect2 = rm["rect"]
		var hgt := float(rm.get("h", 3.0))
		var pr := ReflectionProbe.new()
		pr.size = Vector3(rc.size.x, hgt, rc.size.y)
		pr.position = Vector3(rc.get_center().x, float(rm["y"]) + hgt * 0.5, rc.get_center().y)
		pr.origin_offset = Vector3(0, -hgt * 0.5 + 1.5, 0)
		pr.box_projection = true
		pr.interior = true
		# omgivningsljuset i rummet: neutralt (byggnadens stil), styrkan efter hur mycket fönster rummet har.
		# Speglingen (infångad en gång) hålls svag: den färgas av skymningen i fångstögonblicket.
		var bst: Dictionary = {}
		var bid2 := String(rm["id"]).get_slice("/", 0)
		if ctx.structure.buildings.has(bid2):
			bst = (ctx.structure.buildings[bid2] as Dictionary).get("style", {})
		var ac: Array = bst.get("interior_ambient_color", [0.62, 0.66, 0.72])
		var base := float(bst.get("room_ambient", 0.0))
		if base > 0.0:
			var wa := float(win_area.get(String(rm["id"]), 0.0)) / maxf(1.0, rc.get_area())
			var k := 0.3 + 0.7 * clampf(wa * 4.0, 0.0, 1.0)
			if float(rm["y"]) < -0.5:
				k *= float(bst.get("basement_ambient", 0.5))
			pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR
			pr.ambient_color = Color(ac[0], ac[1], ac[2])
			pr.ambient_color_energy = base * k
			pr.intensity = float(bst.get("probe_reflect", 1.0))
		else:
			pr.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
			pr.intensity = float(bst.get("probe_reflect", 1.0))
		pr.update_mode = ReflectionProbe.UPDATE_ONCE
		pr.cull_mask = 0xFFFFF & ~MASK_REFLECTION_ONLY & ~MASK_MIRROR
		pr.layers = MASK_PROBES
		pr.max_distance = maxf(rc.size.x, rc.size.y) + 2.0
		pr.blend_distance = 0.3
		add_child(pr)
		probes.append(pr)
		n += 1


## Lampan mot en spegel: ljuset studsar tillbaka in i rummet (en spegelvänd ljuskägla från spegelpunkten).
## Lyser upp en själv i spegeln, och det som står bakom en.
func _bounce_step(cand: Array) -> void:
	if _bounce == null or torch == null:
		return
	if not torch.is_visible_in_tree() or torch.light_energy <= 0.01:
		_bounce.visible = false
		return
	var t := torch.global_position
	var dvec := -torch.global_transform.basis.z
	var best := 0.0
	var best_xf: Array = []
	for cd in cand:
		var mi: MeshInstance3D = cd[1]
		var r: Dictionary = mi.get_meta("reflector")
		var mat: ShaderMaterial = r["mat"]
		var k := float(mat.get_shader_parameter("strength")) * (1.0 - float(mat.get_shader_parameter("wear")) * 0.6)
		if r["two_sided"]:
			k *= 0.12 # glas speglar bara lite
		var c: Vector3 = cd[2]
		var n: Vector3 = cd[3]
		var den := dvec.dot(n)
		if den > -0.05:
			continue
		var tt := (c - t).dot(n) / den
		if tt <= 0.0:
			continue
		var hit := t + dvec * tt
		var u: Vector3 = (mi.global_transform.basis * (r["u"] as Vector3)).normalized()
		var x := u.cross(n)
		var lx := absf((hit - c).dot(x)) / float(r["hw"])
		var ly := absf((hit - c).dot(u)) / float(r["hh"])
		# hur mycket av ljuskäglan som träffar ytan (mjukt mot kanten, käglans radie på avståndet)
		var spread := tt * tan(deg_to_rad(torch.spot_angle)) * 0.5
		var cover := clampf(minf(float(r["hw"]), float(r["hh"])) / maxf(spread, 0.05), 0.15, 1.0)
		var inside := 1.0 - smoothstep(0.85, 1.6, maxf(lx, ly))
		var e := k * cover * inside / (1.0 + tt * 0.15)
		if e > best:
			best = e
			best_xf = [c, n, tt]
	if best < 0.03:
		_bounce.visible = false
		return
	var c2: Vector3 = best_xf[0]
	var n2: Vector3 = best_xf[1]
	var pm := t - n2 * (2.0 * (t - c2).dot(n2))
	var dm := dvec - n2 * (2.0 * dvec.dot(n2))
	_bounce.visible = true
	_bounce.global_position = pm
	_bounce.look_at(pm + dm, Vector3.UP if absf(dm.y) < 0.95 else Vector3.FORWARD)
	_bounce.spot_range = torch.spot_range
	_bounce.light_energy = torch.light_energy * best * 0.3 # en gammal spegel ger tillbaka en del, inte allt (annars bländar hela ytan)
