extends SceneTree
## WorldScript-tester (utan fönster):
##   godot4 --headless --path . --script res://tests/run_tests.gd
##   ... -- --update-fixtures   skriver om facit (bara när layouten medvetet ändrats)

const Catalog = preload("res://engine/core/catalog.gd")
const WorldEditor = preload("res://engine/player/world_editor.gd")
const Layout = preload("res://engine/core/layout.gd")
const WorldBuilder = preload("res://engine/pipeline/world_builder.gd")
const Schema = preload("res://engine/core/schema.gd")
const Style = preload("res://engine/presentation/style.gd")
const SceneBuilder = preload("res://engine/presentation/scene_builder.gd")
const Rules = preload("res://engine/script/rules.gd")
const Synth = preload("res://engine/audio/synth.gd")
const AudioDirector = preload("res://engine/audio/audio_director.gd")
const WORLD := "res://demos/skogen/worlds/skogen.json"
const FIXTURE := "res://tests/fixtures/layout_hashes.json"
const SEEDS := ["0x17", "0x2a", "0xbeef"]

var passed := 0
var failed := 0


func _init() -> void:
	var update := "--update-fixtures" in OS.get_cmdline_user_args()
	var cat: Catalog = Catalog.shared()
	var world: Dictionary = _read_json(WORLD)

	print("== katalog")
	_ok(cat.errors.is_empty(), "alla manifest är giltiga " + str(cat.errors))
	for t in ["generator", "kind", "decorator", "behavior", "season", "environment"]:
		_ok(not cat.of_type(t).is_empty(), "katalogen har minst en %s" % t)
	_ok(cat.of_type("season").size() == 8, "åtta årstider")
	for m in cat.of_type("generator"):
		var g: Object = cat.instance(m["id"])
		_ok(g != null and g.has_method("run"), "%s har run()" % m["id"])
	for m in cat.of_type("kind"):
		var r: String = m.get("render", "")
		if not m.has("script"):
			continue
		var k: Object = cat.instance(m["id"])
		var need: String = {"instanced": "mesh", "node": "node", "surface": "ground"}.get(r, "")
		_ok(need != "" and k.has_method(need), "kind %s (%s) har %s()" % [m["id"], r, need])
	var desc := cat.describe()
	_ok(desc.size() == cat.entries.size() and JSON.stringify(desc).length() > 1000, "describe() ger en maskinläsbar katalog")
	_ok(cat.find("kind", ["building", "house"]).size() > 0 and cat.find("kind", ["building", "house"])[0]["id"] == "cabin", "sök på taggar hittar stugan")

	print("== världsdokument")
	for name in DirAccess.get_files_at("res://demos/skogen/worlds"):
		if name.ends_with(".json"):
			var errs := WorldBuilder.validate(_read_json("res://demos/skogen/worlds/" + name))
			_ok(errs.is_empty(), "%s är giltig %s" % [name, str(errs)])

	print("== determinism")
	var results := {}
	for sd in SEEDS:
		var a: Dictionary = WorldBuilder.build(world, sd)["layout"]
		var b: Dictionary = WorldBuilder.build(world, sd)["layout"]
		var ha := Layout.layout_hash(a)
		_ok(ha == Layout.layout_hash(b), "seed %s: två körningar ger samma hash" % sd)
		_ok(_ids_unique(a), "seed %s: alla ID:n är unika" % sd)
		results[sd] = {"hash": ha, "counts": Layout.count_by_kind(a)}
	_ok(results["0x17"]["hash"] != results["0x2a"]["hash"] and results["0x2a"]["hash"] != results["0xbeef"]["hash"], "olika seeds ger olika layout")
	# byggnader och inredning (Säter): samma seed två gånger ger samma layout, världen är giltig
	var sater: Variant = WorldBuilder.load_doc("res://demos/sater/worlds/sater.json")[0]
	_ok(sater != null and WorldBuilder.validate(sater).is_empty(), "Säter-världen är giltig")
	if sater != null:
		var sa: Dictionary = WorldBuilder.build(sater, String(sater["seed"]))["layout"]
		var sb: Dictionary = WorldBuilder.build(sater, String(sater["seed"]))["layout"]
		_ok(Layout.layout_hash(sa) == Layout.layout_hash(sb), "Säter: två körningar ger samma hash (%d entiteter)" % sa["entities"].size())
		_ok(_ids_unique(sa), "Säter: alla ID:n är unika")
	var c17: Dictionary = results["0x17"]["counts"]
	for k in ["cabin", "car_estate", "hunting_tower", "hunter", "trail", "forest_road", "spruce", "birch", "rock", "bush"]:
		_ok(c17.has(k), "layouten innehåller %s" % k)

	print("== redigeringar")
	var we: Dictionary = world.duplicate(true)
	var base: Dictionary = WorldBuilder.build(we)["layout"]
	var entity: Dictionary = base["entities"].filter(func(e: Dictionary) -> bool: return e["kind"] == "cabin")[0]
	var eid: String = entity["id"]
	we["edits"] = {eid: {"move": [0.05, 0.5, -0.15], "rot_deg": 15}, "saknas/id": {"rot_deg": 12}}
	_ok(WorldBuilder.validate(we).is_empty(), "redigeringar med giltiga koordinater godtas")
	var edited: Dictionary = WorldBuilder.build(we)["layout"]
	var moved := Layout.find(edited, eid)
	_ok(is_equal_approx(float(moved["x"]), float(entity["x"]) + 0.05) and is_equal_approx(float(moved["y"]), float(entity["y"]) + 0.5)
		and is_equal_approx(float(moved["z"]), float(entity["z"]) - 0.15)
		and is_equal_approx(float(moved["rot"]), float(entity["rot"]) + PI / 12.0), "edit flyttar och vrider rätt entitet")
	_ok((edited["entities"] as Array).filter(func(e: Dictionary) -> bool: return e["id"] != eid)
		== (base["entities"] as Array).filter(func(e: Dictionary) -> bool: return e["id"] != eid), "övriga entiteter har samma värden")
	_ok(Layout.layout_hash(edited) == Layout.layout_hash(WorldBuilder.build(we)["layout"]), "edits bevarar determinismen")
	we["edits"][eid]["move"] = [1, 2]
	_ok(not WorldBuilder.validate(we).is_empty(), "edit med fel antal koordinater avvisas")

	var old_edits: Dictionary = {eid: {"rot_deg": 30}}
	var expected_edits := old_edits.duplicate(true)
	var edit_session := WorldEditor.new()
	_ok(edit_session.record(old_edits, eid, Vector3(0.35, 0, -0.21), 15)
		and edit_session.record(old_edits, "nytt/id", Vector3.UP, 0), "redigeraren registrerar förflyttning och vridning")
	var both_edits := old_edits.duplicate(true)
	_ok(edit_session.history_step(old_edits, false) == "nytt/id" and not old_edits.has("nytt/id")
		and edit_session.history_step(old_edits, false) == eid and old_edits == expected_edits,
		"ångra tar bort nya poster och återställer tidigare ändringar exakt")
	_ok(edit_session.history_step(old_edits, true) == eid and edit_session.history_step(old_edits, true) == "nytt/id"
		and old_edits == both_edits, "gör om återställer ändringarna i rätt ordning")
	edit_session.history_step(old_edits, false)
	edit_session.record(old_edits, eid, Vector3.ZERO, -15)
	_ok(edit_session.history_step(old_edits, true).is_empty(), "en ny ändring rensar gör om-historiken")

	print("== lagren är oberoende")
	var w2: Dictionary = world.duplicate(true)
	w2["layers"] = (w2["layers"] as Array).filter(func(l): return l.get("id", "") != "hunter")
	var lay_full: Dictionary = WorldBuilder.build(world, "0x17")["layout"]
	var lay_less: Dictionary = WorldBuilder.build(w2, "0x17")["layout"]
	_ok(lay_less["entities"].size() == lay_full["entities"].size() - 1, "att ta bort aktörslagret tar bara bort jägaren")
	var trees_full: int = lay_full["entities"].filter(func(e): return e["kind"] == "spruce").size()
	var trees_less: int = lay_less["entities"].filter(func(e): return e["kind"] == "spruce").size()
	_ok(trees_full == trees_less, "skogen påverkas inte av att aktörslagret tas bort")

	# ADR 0003: motorn nämner inget innehåll. Inget katalog-id (sound.x, haunt.x, graffiti_style.x ...) i engine/
	var ids := {}
	for m in cat.entries.values():
		if String(m.get("id", "")).contains("."):
			ids[String(m["id"])] = true
		for hb in (m as Dictionary).get("bank", []):
			ids[String(hb.get("id", ""))] = true
	var leaks: Array = []
	for f in _files("res://engine", ["gd", "gdshader"]):
		var txt := FileAccess.get_file_as_string(f)
		for id in ids:
			if txt.contains("\"%s\"" % id):
				leaks.append("%s i %s" % [id, f])
	_ok(not ids.is_empty() and leaks.is_empty(), "motorn nämner inga innehålls-id (%d prövade) %s" % [ids.size(), str(leaks)])

	print("== reserverade ytor respekteras")
	var built := WorldBuilder.build(world, "0x17")
	var ctx: Object = built["ctx"]
	var lay: Dictionary = built["layout"]
	var bad := 0
	for e in lay["entities"]:
		if e["kind"] in ["spruce", "birch", "rock", "bush"] and ctx.inside(e["x"], e["z"]):
			for s in ctx.surfaces:
				if not s.get("area", false) and (s["line"] as Object).distance(e["x"], e["z"]) < float(s["width_m"]) * 0.5:
					bad += 1
	_ok(bad == 0, "inga träd, stenar eller buskar på stig eller väg (%d)" % bad)
	var cabin := Layout.find(lay, "yard/i0")
	var near := 0
	for e in lay["entities"]:
		if e["kind"] in ["spruce", "birch"] and Vector2(e["x"], e["z"]).distance_to(Vector2(cabin["x"], cabin["z"])) < 5.0:
			near += 1
	_ok(near == 0, "inga träd inom 5 m från stugan (%d)" % near)

	print("== presentation påverkar inte layouten")
	var w3: Dictionary = world.duplicate(true)
	w3["season"] = "winter_slush"
	w3["atmosphere"] = {"fog_density": 0.05, "sun_elevation_deg": 10}
	w3["wind"] = {"strength": 1.5}
	w3["cell_size_m"] = 16
	w3["time_of_day"] = "night"
	_ok(Layout.layout_hash(WorldBuilder.build(w3, "0x17")["layout"]) == results["0x17"]["hash"],
		"årstid, tid på dygnet, atmosfär, vind och cellstorlek ändrar inte layout-hashen")
	_ok(Layout.layout_hash(WorldBuilder.build(_read_json("res://demos/skogen/worlds/skogen-vinter.json"), "0x17")["layout"]).length() == 64, "vintervärlden bygger")

	print("== presentation för alla årstider")
	for m in cat.of_type("season"):
		var ws: Dictionary = world.duplicate(true)
		ws["season"] = m["id"]
		var b2 := WorldBuilder.build(ws, "0x17")
		var st: Object = Style.make(b2["doc"], "Low", b2["ctx"].rng.value)
		var sc := SceneBuilder.build(b2["ctx"], b2["layout"], st)
		var root: Node3D = sc["root"]
		_ok(root.get_node_or_null("Terrain") != null and root.get_node("Objects").get_child_count() >= 4 and root.get_node("Actors").get_child_count() == 1,
			"%s: terräng, byggnader och jägare byggs" % m["id"])
		root.free()

	print("== inkrementell ombyggnad (återanvändning)")
	var ru_ra := WorldBuilder.build(world, "0x17")
	var ru_sta: Object = Style.make(ru_ra["doc"], "Low", ru_ra["ctx"].rng.value)
	var ru_sca := SceneBuilder.build(ru_ra["ctx"], ru_ra["layout"], ru_sta)
	var ru_rroot: Node3D = ru_sca["root"]
	var ru_rkeys := {}
	var ru_tsig: Array = ["", null]
	for nd: Node in ru_rroot.get_children() + ru_rroot.get_node("Objects").get_children():
		if nd.has_meta("ws_key"):
			ru_rkeys[nd.get_meta("ws_key")] = int(ru_rkeys.get(nd.get_meta("ws_key"), 0)) + 1
			if nd.get_meta("ws_key") == "terrain":
				ru_tsig = [nd.get_meta("ws_terrain_sig"), nd.get_meta("ws_grid")]
	var ru_reuse := {"style": ru_rroot.get_meta("ws_style_sig"), "keys": ru_rkeys, "terrain": ru_tsig}
	var ru_rb := WorldBuilder.build(world, "0x17")
	var ru_stb: Object = Style.make(ru_rb["doc"], "Low", ru_rb["ctx"].rng.value)
	var ru_scb := SceneBuilder.build(ru_rb["ctx"], ru_rb["layout"], ru_stb, {}, ru_reuse)
	var ru_nre: int = (ru_scb["reused"] as Array).size()
	_ok(ru_nre > 0 and ru_nre == ru_rkeys.values().reduce(func(a: int, b: int) -> int: return a + b, 0) and ru_scb["root"].get_node_or_null("Terrain") == null,
		"samma värld igen: alla noder och terrängen återanvänds (%d av %d)" % [ru_nre, ru_rkeys.size()])
	var ru_wsn: Dictionary = world.duplicate(true)
	ru_wsn["time_of_day"] = "night"
	var ru_rc := WorldBuilder.build(ru_wsn, "0x17")
	var ru_stc: Object = Style.make(ru_rc["doc"], "Low", ru_rc["ctx"].rng.value)
	var ru_scc := SceneBuilder.build(ru_rc["ctx"], ru_rc["layout"], ru_stc, {}, ru_reuse)
	_ok((ru_scc["reused"] as Array).is_empty(), "annan tid på dygnet: inget återanvänds (andra material)")
	ru_rroot.free()
	ru_scb["root"].free()
	ru_scc["root"].free()

	print("== tid på dygnet")
	var dts: Array = cat.of_type("daytime")
	_ok(dts.size() >= 4, "minst fyra tider på dygnet (%d)" % dts.size())
	var st_day: Object = Style.make(Schema.with_defaults(world, WorldBuilder.world_schema()), "Low", 1)
	var wn: Dictionary = world.duplicate(true)
	wn["time_of_day"] = "night"
	var st_night: Object = Style.make(Schema.with_defaults(wn, WorldBuilder.world_schema()), "Low", 1)
	_ok(st_day.dark == 0.0 and st_night.dark >= 0.9, "dag ljus, natt mörk")
	_ok(float(st_night.a("sun_energy", 2.0)) < float(st_day.a("sun_energy", 2.0)) * 0.3, "svagare ljus på natten")
	_ok(not st_day.lamp_on("auto") and st_night.lamp_on("auto") and st_day.lamp_on("on") and not st_night.lamp_on(false), "lampor: auto/on/off")
	# väggspegeln: varje variant har en spegelyta, och spegelns storlek ligger på noden (händelserna immar rätt yta)
	var wmk: Object = cat.instance(cat.resolve("wall_mirror", "kind"))
	var wm_ok := wmk != null
	for v in 4:
		if not wm_ok:
			break
		var wn0: Node3D = wmk.node({"id": "test/wm%d" % v, "variant": v, "x": 0.0, "y": 0.0, "z": 0.0}, {"condition": 0.8}, st_day, null)
		var refl_n := 0
		for c in wn0.get_children():
			if c is MeshInstance3D and c.has_meta("reflector"):
				refl_n += 1
		var ms: Vector2 = wn0.get_meta("mirror_size", Vector2.ZERO)
		wm_ok = refl_n == 1 and ms.x > 0.3 and ms.y > 0.4 and (v != 3 or ms.y < 0.7)
		wn0.free()
	_ok(wm_ok, "väggspegeln: en spegelyta per variant, storleken på noden (variant 3 har halva glaset kvar)")
	# spegelbilden som inte vänder sig bort (avatar.stare): kameran tittar rakt fram (-z), men huvudet tittar mot
	# punkten åt sidan (+x); när det släpper följer kroppen kameran igen
	var Av := preload("res://engine/player/avatar.gd")
	var av: Node3D = Av.new()
	av.build(1.65, true)
	av.stare(Vector3(5.0, 1.67, 0.0), 2.0, 0.4)
	av.follow(Vector3.ZERO, 0.0, 0.0, Vector3(0, 0, -1))
	var hf: Vector3 = (av.basis * av.head.basis) * Vector3(0, 0, -1)
	var stare_ok := hf.dot(Vector3(1, 0, 0)) > 0.9
	av.set("_stare_left", 0.0)
	av.set("_back", 0.0)
	av.follow(Vector3.ZERO, 0.0, 0.0, Vector3(0, 0, -1))
	var hf2: Vector3 = (av.basis * av.head.basis) * Vector3(0, 0, -1)
	_ok(stare_ok and hf2.dot(Vector3(0, 0, -1)) > 0.95, "spegelbilden: huvudet tittar mot punkten under stare, sedan med kameran igen")
	av.free()
	# 3D-läget: av som standard, växlar mellan lägena och tillbaka; okänt läge = av
	var St := preload("res://engine/presentation/stereo.gd")
	var stn: MeshInstance3D = St.new()
	var st_seen: Array = [stn.mode, stn.visible]
	for i in 4:
		st_seen.append(stn.cycle())
	stn.configure({"mode": "nonsens"})
	_ok(st_seen == ["off", false, "anaglyph_rg", "anaglyph_rc", "rows", "off"] and stn.mode == "off" and not stn.visible,
		"3D-läget: av från början, växlar röd/grön, röd/cyan, radvis, av; okänt läge blir av " + str(st_seen))
	stn.free()
	# detaljnivåer: en tung mesh i många exemplar får LOD, en lätt eller ensam lämnas som den är
	var SB := preload("res://engine/presentation/scene_builder.gd")
	var heavy := ArrayMesh.new()
	var sph := SphereMesh.new()
	sph.radial_segments = 64
	sph.rings = 32
	heavy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sph.get_mesh_arrays())
	var lod_m: Mesh = SB.with_lods(heavy, 50)
	_ok(lod_m != heavy and lod_m.get_surface_count() == 1 and SB.with_lods(heavy, 2) == heavy and SB.with_lods(BoxMesh.new(), 50) is BoxMesh,
		"LOD: tung mesh i många exemplar byggs om med detaljnivåer, ensam eller lätt lämnas")

	print("== fler miljöer: myr och park")
	_ok(c17.has("water_pool") and c17.has("pine"), "skogen har en myr med gölar och tallar")
	var park := WorldBuilder.build(_read_json("res://demos/skogen/worlds/parken.json"), "")
	var pc := Layout.count_by_kind(park["layout"])
	_ok(pc.get("bench", 0) >= 2 and pc.get("lamp_post", 0) >= 4 and pc.get("water_pool", 0) == 1 and pc.get("broadleaf", 0) > 5,
		"parken har bänkar, lyktor, damm och lövträd " + str(pc))
	var in_water := 0
	for e in park["layout"]["entities"]:
		if e["kind"] in ["broadleaf", "birch", "spruce", "bench", "lamp_post", "bush"]:
			var sf: Array = park["ctx"].nearest_surface(e["x"], e["z"])
			if sf[0] == "water" and float(sf[1]) < 0.5:
				in_water += 1
	_ok(in_water == 0, "inget står i dammen (%d)" % in_water)

	print("== byggnader (building.plan): väggar, golv, trappor, källare")
	var natt: Array = WorldBuilder.load_doc("res://demos/sater/worlds/sater_natt.json")
	_ok(natt[0] != null and WorldBuilder.validate(natt[0]).is_empty() and natt[0]["weather"] == "storm" and (natt[0]["layers"] as Array).size() > 3,
		"världen sater_natt ärver sater.json (extends) och är giltig")
	var strid: Array = WorldBuilder.load_doc("res://demos/krigsstigen/worlds/sater_strid.json")
	var base_n := (natt[0]["layers"] as Array).size()
	var roof_ok := false
	var added := 0
	if strid[0] != null:
		for L: Dictionary in strid[0]["layers"]:
			if String(L.get("id", "")) == "fasta":
				var rf: Dictionary = (L["params"] as Dictionary).get("roof", {})
				roof_ok = rf.has("color") and rf.has("blocks") # färgen ändrad, takets block kvar
			if String(L.get("id", "")).begins_with("skydd_"):
				added += 1
	_ok(strid[0] != null and WorldBuilder.validate(strid[0]).is_empty() and roof_ok and added == 3
		and (strid[0]["layers"] as Array).size() == base_n + 3 and not (strid[0] as Dictionary).has("add_layers"),
		"världen sater_strid ärver Säter i dagsljus genom två led, lägger till tre skydd (add_layers) och ljusare tak (layer_params)")
	var sat := WorldBuilder.build(_read_json("res://demos/sater/worlds/sater.json"), "")
	var sx: Object = sat["ctx"]
	var stc: Object = sx.structure
	_ok(stc.rooms.size() >= 50 and stc.walls.size() > 100, "rum och väggar (%d rum, %d väggar)" % [stc.rooms.size(), stc.walls.size()])
	var korr: Dictionary = stc.room("fasta/1_korr")
	var kr: Rect2 = korr["rect"]
	var ky: float = korr["y"]
	_ok(absf(sx.ground(kr.get_center().x, kr.get_center().y, ky) - ky) < 0.01, "korridorgolvet är gångbart")
	# en cellvägg stoppar: från korridoren rakt in i väggen mellan två celler
	var cw := Vector2(32.0 + 12.25, kr.position.y - 0.3)
	_ok(stc.push_out(cw, ky, 0.3) != cw, "väggen mellan korridor och cell stoppar")
	# en punkt exakt på en väggs mittlinje knuffas ut en väggtjocklek, inte kilometervis (division med 1e-4)
	var stl := preload("res://engine/world/structure.gd").new()
	stl.add_wall(Vector2(0, 0), Vector2(4, 0), 0.0, 2.5, 0.12, "t")
	var onl: Vector2 = stl.push_out(Vector2(2, 0), 0.0, 0.3)
	_ok(onl.distance_to(Vector2(2, 0)) < 0.5 and onl.distance_to(Vector2(2, 0)) > 0.3, "punkt på väggens linje knuffas bara ut lite (%.2f m)" % onl.distance_to(Vector2(2, 0)))
	_ok(stl.find_path(Vector3(2, 0, -4000), Vector3(2, 0, 1), 0.3).is_empty(), "find_path vägrar orimligt stora områden")
	# turens blick: ser genom öppet golv, inte genom väggen (möblernas tunna lådor räknas inte)
	var CamR: GDScript = load("res://engine/player/camera_rig.gd")
	stl.add_wall(Vector2(0, 3), Vector2(4, 3), 0.0, 0.8, 0.04, "låda")
	_ok(CamR._sees(stl, Vector3(2, 1.6, -1), Vector3(2, 1.5, -3)) and not CamR._sees(stl, Vector3(2, 1.6, -1), Vector3(2, 1.5, 1)), "turens blick: fri sikt, vägg skymmer")
	var pts_a: Array = [Vector3(0, 0, 0), Vector3(2, 0, 0)]
	_ok((CamR._ahead_point(pts_a, [2.0], 2.0, 1.5, 1.0) as Vector3).distance_to(Vector3(2.5, 0, 0)) < 0.001, "punkten längre fram fortsätter rakt förbi vägens slut")
	# svängd trappa (path): tre lopp, två vilplan, toppen på övre våningen, vilplanen gångbara
	var bp: Object = load("res://content/generators/building.plan/generator.gd").new()
	var ps: Dictionary = bp._path_stair({"id": "t", "from": "1", "to": "2", "w": 0.9, "path": [[8.45, 11.0], [7.52, 11.0], [7.52, 6.52], [9.0, 6.52]]},
		{"1": {"y": 0.0, "h": 2.9}, "2": {"y": 3.15, "h": 2.55}}, 0.6)
	var lsz: Array = ps.get("landings", [])
	_ok((ps.get("lanes", []) as Array).size() == 3 and lsz.size() == 2 and float(lsz[0][1]) < float(lsz[1][1]) and float(lsz[1][1]) < 3.75 and ps.get("path", false),
		"svängd trappa: tre lopp, två vilplan som stiger")
	var rail_open := 0
	for wl in ps.get("walls", []):
		if (wl as Array).size() > 4 and String(wl[4]) == "rail":
			rail_open += 1
	_ok(rail_open == 3, "svängd trappa: ledstång på öppna sidan av varje lopp (%d)" % rail_open)
	# dörröppningen till en cell går att passera
	var door := Vector2(32.0 + 9.0 + 1.62, kr.position.y)
	_ok(stc.push_out(door, ky, 0.3).distance_to(door) < 0.05, "en öppen celldörr går att gå igenom")
	# sikt: längs korridoren fri, genom cellväggen skymd, genom dörröppningen i ögonhöjd fri men inte genom överstycket
	var kc := kr.get_center()
	_ok(not stc.sight_blocked(Vector3(kr.position.x + 1.0, ky + 1.6, kc.y), Vector3(kr.end.x - 1.0, ky + 1.6, kc.y)), "fri sikt längs korridoren")
	_ok(stc.sight_blocked(Vector3(cw.x, ky + 1.6, kc.y), Vector3(cw.x, ky + 1.6, kr.position.y - 2.0)), "cellväggen skymmer sikten")
	_ok(not stc.sight_blocked(Vector3(door.x, ky + 1.6, kc.y), Vector3(door.x, ky + 1.6, kr.position.y - 1.5)), "fri sikt genom dörröppningen")
	_ok(stc.sight_blocked(Vector3(door.x, ky + 2.6, kc.y), Vector3(door.x, ky + 2.6, kr.position.y - 1.5)), "överstycket över dörren skymmer")
	var up: Dictionary = stc.room("fasta/2_korr")
	var tr: Dictionary = stc.room("fasta/1_trapp")
	var trc: Rect2 = tr["rect"]
	# gå uppför trappan i små steg: lopp A (x 28.6..30.8 öster om mitten), vilplan, lopp B
	var y := float(tr["y"])
	var path := [Vector2(32 + 30.2, 45 + 4.3), Vector2(32 + 30.2, 45 + 1.7), Vector2(32 + 29.7, 45 + 0.9), Vector2(32 + 29.15, 45 + 1.7), Vector2(32 + 29.15, 45 + 4.35)]
	for i in path.size() - 1:
		for k in 20:
			var q: Vector2 = (path[i] as Vector2).lerp(path[i + 1], (k + 1) / 20.0)
			y = sx.ground(q.x, q.y, y)
	_ok(absf(y - float(up["y"])) < 0.05, "trappan leder till övervåningen (%.2f, väntat %.2f)" % [y, float(up["y"])])
	var below: float = sx.ground(trc.get_center().x, trc.end.y - 0.3, float(up["y"]))
	_ok(absf(below - float(up["y"])) < 0.05, "på övervåningen står man kvar på golvet bredvid trapphålet")
	var kel: Dictionary = stc.room("fasta/k_kulv")
	_ok(stc.in_hole((kel["rect"] as Rect2).get_center().x, (kel["rect"] as Rect2).get_center().y), "källaren har hål i terrängen")
	_ok(Layout.layout_hash(WorldBuilder.build(_read_json("res://demos/sater/worlds/sater.json"), "")["layout"]) == Layout.layout_hash(sat["layout"]), "byggnaden är deterministisk")

	# möbler som flyttas tar med sig kollisionen (ägare = entitetens id)
	var bed_owner := ""
	for wo in stc.walls:
		if String(wo["owner"]).contains("_") and String(wo["owner"]).begins_with("inredning/"):
			bed_owner = wo["owner"]
			break
	_ok(bed_owner != "", "fasta möbler har egen ägare i strukturen (%s)" % bed_owner)
	if bed_owner != "":
		var wa: Vector2 = Vector2.ZERO
		for wq in stc.walls:
			if wq["owner"] == bed_owner:
				wa = wq["a"]
				break
		stc.move_owner(bed_owner, Transform2D(0.0, Vector2(0.5, 0.0)))
		var moved_ok := false
		for wm in stc.walls:
			if wm["owner"] == bed_owner:
				moved_ok = (wm["a"] as Vector2).distance_to(wa + Vector2(0.5, 0.0)) < 1e-3
				break
		_ok(moved_ok, "move_owner flyttar möbelns väggar")
		stc.move_owner(bed_owner, Transform2D(0.0, Vector2(-0.5, 0.0)))
	# vägplanering: runt ett hinder (en låda mitt i vägen) på ett tomt golv
	var SN := preload("res://engine/world/structure.gd")
	var sn: RefCounted = SN.new()
	sn.add_walk(Rect2(0, 0, 10, 4), 0.0, 0.0, "", "golv")
	sn.add_wall(Vector2(0, 0), Vector2(10, 0), 0.0, 3.0, 0.2, "rum")
	sn.add_wall(Vector2(0, 4), Vector2(10, 4), 0.0, 3.0, 0.2, "rum")
	for e4 in [[Vector2(4.5, 0.8), Vector2(5.5, 0.8)], [Vector2(5.5, 0.8), Vector2(5.5, 3.0)], [Vector2(5.5, 3.0), Vector2(4.5, 3.0)], [Vector2(4.5, 3.0), Vector2(4.5, 0.8)]]:
		sn.add_wall(e4[0], e4[1], 0.0, 0.8, 0.05, "låda")
	var np: Array = sn.find_path(Vector3(1, 0, 2), Vector3(9, 0, 2), 0.3)
	var np_ok := np.size() >= 2 and (np[-1] as Vector3).distance_to(Vector3(9, 0, 2)) < 0.01
	var prevp := Vector2(1, 2)
	for q4 in np:
		if not sn.nav_line(prevp, Vector2((q4 as Vector3).x, (q4 as Vector3).z), 0.0, 0.25):
			np_ok = false
		prevp = Vector2((q4 as Vector3).x, (q4 as Vector3).z)
	_ok(np_ok, "find_path går runt en låda mitt i vägen (%d punkter)" % np.size())
	sn.add_wall(Vector2(4.5, -6.0), Vector2(4.5, 10.0), 0.0, 3.0, 0.2, "vägg")
	_ok(sn.find_path(Vector3(1, 0, 2), Vector3(9, 0, 2), 0.3).is_empty(), "find_path ger tomt när vägen är stängd")
	# takytan: rummets tak, eller formen som presentationen lagt in (ett valv), och dörröppningar räknas till rummet
	sn.add_room({"id": "r", "rect": Rect2(0, 0, 10, 4), "y": 0.0, "h": 3.0, "type": "corridor"})
	_ok(absf(sn.ceiling_at(5.0, 2.0, 0.3) - 3.0) < 0.001 and is_inf(sn.ceiling_at(20.0, 2.0, 0.3)), "ceiling_at ger rummets tak, INF utanför")
	sn.ceilings["r"] = {"rect": Rect2(0, 0, 10, 4), "y0": 0.0, "y1": 3.0, "at": func(_x: float, z: float) -> float: return 2.6 + 0.4 * sin(PI * z / 4.0)}
	_ok(absf(sn.ceiling_at(5.0, 2.0, 0.3) - 3.0) < 0.001 and absf(sn.ceiling_at(5.0, 0.1, 0.3) - 2.6) < 0.05, "ceiling_at följer takets form (valvet)")
	_ok(not sn.room_near(5.0, 4.2, 0.3).is_empty() and sn.room_near(5.0, 5.0, 0.3).is_empty(), "room_near räknar en dörröppning till rummet, inte längre bort")
	var bv: Dictionary = WorldBuilder.load_doc("res://demos/borgvattnet/worlds/dag.json")[0]
	bv["layers"] = (bv["layers"] as Array).filter(func(layer: Dictionary) -> bool: return layer.get("id") in ["huset", "inredning"])
	var bv_built := WorldBuilder.build(bv)
	var bv_ctx: Object = bv_built["ctx"]
	var yellow: Dictionary = bv_ctx.structure.room("huset/o_gula")
	var yellow_rect: Rect2 = yellow["rect"]
	var middle := yellow_rect.get_center()
	var near_eave := Vector2(middle.x, yellow_rect.end.y - 0.15)
	var yellow_y: float = yellow["y"]
	var knee: float = bv_ctx.structure.ceiling_at(near_eave.x, near_eave.y, yellow_y)
	var flat: float = bv_ctx.structure.ceiling_at(middle.x, middle.y, yellow_y)
	_ok(absf(knee - yellow_y - 1.2) < 0.01 and absf(flat - yellow_y - 2.55) < 0.01,
		"Gula rummet har knävägg och plant mittparti före scenbygget")
	var laundry: Array = (bv_built["layout"]["entities"] as Array).filter(func(e: Dictionary) -> bool:
		return e["kind"] == "clothesline" and e["data"]["room"] == "huset/o_vind")
	_ok(laundry.size() == 1, "tvättlinan har entitet och rums-id i vindsförrådet")
	_test_roof_lining(bv, st_day)
	_test_kitchen(bv_built["layout"], bv_ctx.structure, st_day)
	var room_props: Array = bv_built["layout"]["entities"]
	var sill_frames: Array = room_props.filter(func(e: Dictionary) -> bool:
		return e["kind"] == "picture" and e["data"].get("standing", false))
	var sill_ok: bool = sill_frames.size() == 2
	for e: Dictionary in sill_frames:
		var frame_data: Dictionary = e["data"]
		var frame_room: Dictionary = bv_ctx.structure.room(frame_data["room"])
		sill_ok = sill_ok and frame_data["room"] == "huset/n_kammaren" \
			and absf(float(e["y"]) - float(frame_room["y"]) - float(frame_data["win_y0"]) - 0.005) < 0.001
	_ok(sill_ok, "Kammarens två stående andaktsbilder placeras på fönsterbänken")
	var ornaments: Array = room_props.filter(func(e: Dictionary) -> bool: return e["kind"] == "table_ornament")
	var ornaments_ok: bool = ornaments.size() == 3
	var ornament_kind: Object = cat.instance("table_ornament")
	for e: Dictionary in ornaments:
		var ornament: Node3D = ornament_kind.node(e, e["data"], st_day, bv_ctx)
		var ornament_mesh: ArrayMesh = (ornament.get_child(0) as MeshInstance3D).mesh
		ornaments_ok = ornaments_ok and ornament_mesh.get_surface_count() > 0
		ornaments_ok = ornaments_ok and (int(e["variant"]) != 1 or ornament.has_node("Globe"))
		ornament.free()
	_ok(ornaments_ok, "vas, jordglob och skrin placeras i huset och får geometri")
	var stair: Dictionary = bv_ctx.structure.buildings["huset"]["stairs"][0]
	var treads: Array = stair.get("winders", [])
	var tread_ok := treads.size() == 6 and (stair.get("turn_path", []) as Array).size() == treads.size()
	var last_tread := float(stair["y0"])
	for i: int in treads.size():
		var walk: Vector3 = stair["turn_path"][i]
		var step: float = bv_ctx.ground(walk.x, walk.z, walk.y)
		tread_ok = tread_ok and is_equal_approx(step, float(treads[i]["y"])) and step > last_tread
		last_tread = step
	_ok(tread_ok, "trappans sex vändsteg har samma stigande höjder i gångytan och turens väg")
	var plants: Array = (bv_built["layout"]["entities"] as Array).filter(func(e: Dictionary) -> bool: return e["kind"] == "potted_plant")
	var on_sills := not plants.is_empty()
	for plant: Dictionary in plants:
		var props: Dictionary = plant["data"]
		var room: Dictionary = bv_ctx.structure.room(props["room"])
		on_sills = on_sills and absf(float(plant["y"]) - float(room["y"]) - float(props["win_y0"]) - 0.005) < 0.001
	_ok(on_sills, "%d krukväxter står på fönsterbänkarnas överkant" % plants.size())
	_ok(plants.any(func(plant: Dictionary) -> bool: return plant["data"]["room"] == "huset/o_gula"),
		"Gula rummets gavelfönster har plats för en krukväxt under snedtaket")
	var plant_kind: Object = cat.instance("potted_plant")
	var plant_shapes: Array = []
	for v: int in 4:
		var planted: MeshInstance3D = plant_kind.node({"id": "test/kruka", "variant": v}, {}, st_day, null)
		plant_shapes.append(planted.mesh.get_faces())
		_ok(not (plant_shapes[-1] as PackedVector3Array).is_empty() and planted.mesh.get_aabb().size.y > 0.125,
			"krukväxtens variant %d har geometri" % v)
		planted.free()
	var fresh: MeshInstance3D = plant_kind.node({"id": "test/kruka", "variant": 0}, {}, st_day, null)
	var wilted: MeshInstance3D = plant_kind.node({"id": "test/kruka", "variant": 0}, {"wilt": 1.0}, st_day, null)
	_ok(fresh.mesh.get_faces() == plant_shapes[0] and fresh.mesh.get_faces() != wilted.mesh.get_faces(),
		"krukväxter byggs deterministiskt och vissnande ändrar bladverket")
	fresh.free()
	wilted.free()
	# väder: katalogen har regn och åska, stilen läser dem
	_ok(not cat.of_type("weather").is_empty() and cat.resolve("storm", "weather") != "", "väder finns i katalogen")
	# speglar: spegelkameran står i spegelpunkten och bildfönstret är ytan; spegelytor och spegel-lager
	var Refl = load("res://engine/presentation/reflections.gd")
	var mcam := Camera3D.new()
	var mcx: Dictionary = Refl.mirror_camera(Vector3(0.3, 1.6, 2.0), Vector3(0, 1.4, 0), Vector3(0, 0, 1), Vector3.UP)
	_ok((mcx["xf"] as Transform3D).origin.distance_to(Vector3(0.3, 1.6, -2.0)) < 0.001 and absf(float(mcx["near"]) - 2.0) < 0.001
		and (mcx["offset"] as Vector2).distance_to(Vector2(0.3, -0.2)) < 0.001, "spegelkameran står i spegelpunkten, bildfönstret på spegeln")
	var msurf: MeshInstance3D = Refl.surface(Vector3(0, 1.4, 0), Vector3(0, 0, 1), Vector3.UP, Vector2(0.5, 0.6), "mirror")
	var rf: Node3D = Refl.new()
	rf.setup(mcam, Node.new(), null, {"mirrors_max": 1, "mirror_res": 128})
	var mc: Camera3D = rf.get("_pool")[0]["cam"]
	_ok((msurf.layers & Refl.MASK_MIRROR) != 0 and (mc.cull_mask & Refl.MASK_MIRROR) == 0 and (mc.cull_mask & Refl.MASK_REFLECTION_ONLY) != 0, "speglar syns inte i speglar; spegel-lagret syns där")
	msurf.free()
	rf.free()
	var ghost := MeshInstance3D.new()
	Refl.reflection_only(ghost)
	Refl.setup_main_camera(mcam)
	_ok(ghost.layers == Refl.MASK_REFLECTION_ONLY and (mcam.cull_mask & Refl.MASK_REFLECTION_ONLY) == 0, "det som bara finns i speglar syns inte för spelaren")
	ghost.free()
	mcam.free()
	# rörliga dörrar: bladet viker undan för kroppen, men stoppar den i ändläget
	var dyn: Dictionary = {}
	for dd in stc.doors:
		if not dd["fixed"] and float(dd["theta"]) > 0.6 and float(dd["theta"]) < 1.5:
			dyn = dd
			break
	_ok(not dyn.is_empty(), "det finns rörliga dörrblad (%d)" % stc.doors.size())
	if not dyn.is_empty():
		var S2 := preload("res://engine/world/structure.gd")
		var l0: Vector2 = S2.leaf_dir(dyn)
		var lp0 := Vector2(-l0.y, l0.x)
		var ahead0: Vector2 = (dyn["u"] as Vector2) * -sin(float(dyn["theta"])) + (dyn["n"] as Vector2) * cos(float(dyn["theta"]))
		if lp0.dot(ahead0) < 0.0:
			lp0 = -lp0
		var th_before: float = dyn["theta"]
		var body: Vector2 = (dyn["hinge"] as Vector2) + l0 * float(dyn["w"]) * 0.6 + lp0 * 0.15
		stc.push_doors(body, float(dyn["y0"]), 0.3, 0.016)
		_ok(float(dyn["theta"]) < th_before - 0.05, "dörrbladet viker undan när man går emot det (%.2f -> %.2f)" % [th_before, float(dyn["theta"])])
		dyn["theta"] = 0.0
		var l1: Vector2 = S2.leaf_dir(dyn)
		var body2: Vector2 = (dyn["hinge"] as Vector2) + l1 * float(dyn["w"]) * 0.6 + Vector2(-l1.y, l1.x) * 0.05
		var out2: Vector2 = stc.push_doors(body2, float(dyn["y0"]), 0.3, 0.016)
		var q2 := Geometry2D.get_closest_point_to_segment(out2, dyn["hinge"], (dyn["hinge"] as Vector2) + S2.leaf_dir(dyn) * float(dyn["w"]))
		_ok(out2.distance_to(q2) >= 0.29, "man kan inte gå igenom ett dörrblad")
		# stängd dörr, man står på öppningssidan: dörren dras upp (ingen fälla)
		dyn["theta"] = 0.0
		dyn["vel"] = 0.0
		dyn["pull"] = 0.0
		var l3: Vector2 = S2.leaf_dir(dyn)
		var body3: Vector2 = (dyn["hinge"] as Vector2) + l3 * float(dyn["w"]) * 0.6 + (dyn["n"] as Vector2) * 0.2
		stc.push_doors(body3, float(dyn["y0"]), 0.3, 0.016)
		_ok(float(dyn["vel"]) > 0.5, "en stängd dörr kan dras upp från öppningssidan")
		dyn["vel"] = 0.0
		dyn["theta"] = th_before
	# rastgårdsmuren: stoppar, grinden går att passera, skogen växer inte innanför
	var wpt := Vector2(50.0, 27.0)
	_ok(stc.push_out(wpt + Vector2(0, 0.1), sx.height(50.0, 27.0), 0.3).distance_to(wpt + Vector2(0, 0.1)) > 0.2, "rastgårdsmuren stoppar")
	var gpt := Vector2(60.0, 27.0)
	_ok(stc.push_out(gpt, sx.height(60.0, 27.0), 0.3).distance_to(gpt) < 0.05, "grinden i muren går att gå igenom")
	var inside_trees := 0
	for e in sat["layout"]["entities"]:
		if String(e["id"]).begins_with("trad/") and float(e["x"]) > 34.0 and float(e["x"]) < 86.0 and float(e["z"]) > 28.0 and float(e["z"]) < 43.0:
			inside_trees += 1
	_ok(inside_trees == 0, "ingen skog innanför muren (%d)" % inside_trees)

	print("== ljud (syntes, katalog, akustik)")
	var cat2: Object = Catalog.shared()
	var bad_snd: Array = []
	var t_snd := Time.get_ticks_msec()
	for sm in cat2.of_type("sound"):
		var sid: String = sm["id"]
		if not (sm["recipe"] in Synth.RECIPES):
			bad_snd.append(sid + " (okänt recept)")
			continue
		var xs := Synth.render(sm["recipe"], sm.get("synth", {}), hash(sid))
		var peak := 0.0
		for v in xs:
			if is_nan(v):
				peak = INF
				break
			peak = maxf(peak, absf(v))
		if xs.size() < 1000 or peak > 0.95 or peak < 0.1:
			bad_snd.append("%s (n %d, topp %.2f)" % [sid, xs.size(), peak])
	_ok(bad_snd.is_empty(), "alla ljud renderas utan fel (%d ms) %s" % [Time.get_ticks_msec() - t_snd, ", ".join(bad_snd)])
	_ok(Synth.render("step", {"grains": 10}, 7) == Synth.render("step", {"grains": 10}, 7), "syntesen är deterministisk")
	_ok(Synth.render("step", {}, 7) != Synth.render("step", {}, 8), "olika seed ger olika varianter")
	var bad_ref: Array = []
	for sc in cat2.of_type("soundscape"):
		var scid: String = sc["id"]
		var refs: Array = []
		for b in sc.get("beds", []):
			refs.append(b["sound"])
		for e in sc.get("events", []):
			refs.append(e["sound"])
		for k in sc.get("footsteps", {}):
			refs.append(sc["footsteps"][k])
		for r in refs:
			if cat2.resolve(r, "sound") == "":
				bad_ref.append("%s -> %s" % [scid, r])
	_ok(bad_ref.is_empty(), "ljudlandskapen pekar på ljud som finns " + ", ".join(bad_ref))
	var ad := AudioDirector.new()
	var z_cell: Dictionary = ad.zone_for(stc.room("fasta/1_cellb2"))
	var z_korr: Dictionary = ad.zone_for(stc.room("fasta/1_korr"))
	var z_out: Dictionary = ad.zone_for({})
	_ok(float(z_cell["size"]) < float(z_korr["size"]) and float(z_out["indoor"]) == 0.0 and float(z_korr["indoor"]) == 1.0, "akustik: cell mindre än korridor, ute är ute")
	ad.free()
	var rr := Rules.new()
	var fired: Array = []
	var fake := FakeAudio.new()
	rr.audio = fake
	rr.setup([{"id": "r", "when": {"event": "player_enters", "anchor": "rum"}, "do": [{"action": "play", "sound": "sound.knock"}]}], null,
		{"rum": {"rect": [0, 0, 4, 3], "y": 4.0, "h": 3.0}})
	rr.tick(0.1, Vector3(2, 1.6, 1))
	rr.tick(0.1, Vector3(2, 5.6, 1))
	_ok(fake.played == ["sound.knock"], "player_enters på rum (rect + våning) och handlingen play")

	print("== läsbara dokument och föremålens skick")
	var ds_st: Object = Style.make(ru_ra["doc"].merged({"aged": {"dust": 0.1, "grime": 0.2}}, true), "Low", 7)
	# (headless parsar inte shadern: parametern kan inte läsas tillbaka, men stilen ska bära skicket)
	_ok(absf(float((ds_st.get("aged") as Dictionary).get("dust", -1.0)) - 0.1) < 0.001, "världens aged.dust når stilen (föremålens material)")
	var ds_k: Object = load("res://content/kinds/document/kind.gd").new()
	var ds_n: Node3D = ds_k.node({"id": "doc1", "variant": 1}, {"title": "Rubrik", "text": "Brödtext", "table_h": 0.75}, ds_st, null)
	var ds_r: Dictionary = ds_n.get_meta("readable", {})
	_ok(ds_n.is_in_group("ws_readable") and ds_r.get("text", "") == "Brödtext" and ds_r.get("style", "") == "news", "dokumentet är läsbart (grupp, text, stil)")
	_ok(absf((ds_n.get_meta("read_at", Vector3.ZERO) as Vector3).y - 0.753) < 0.01, "tidningen ligger på bordsskivan")
	ds_n.free()

	# bibeln: uppslagen på bordet, läses i bokstil, blicken på sidorna (ovanför skivan)
	var bb_n: Node3D = ds_k.node({"id": "bibel", "variant": 4}, {"title": "Psaltaren 91", "text": "vers", "table_h": 0.75}, ds_st, null)
	_ok((bb_n.get_meta("readable", {}) as Dictionary).get("style", "") == "book" and (bb_n.get_meta("read_at", Vector3.ZERO) as Vector3).y > 0.79, "bibeln är läsbar och ligger uppslagen på bordet")
	bb_n.free()
	# nya föremål: vindstrappan når taket, kulramen ändras med state, tallriken, grå kakelugn
	var at_k: Object = load("res://content/kinds/attic_stair/kind.gd").new()
	var at_m: ArrayMesh = at_k.build(0, 2.55, 1.6, ds_st)
	_ok(at_m.get_surface_count() > 0 and at_m.get_aabb().end.y > 2.5 and absf(at_m.get_aabb().position.y) < 0.2, "vindstrappan går från golvet upp till taket (%.2f .. %.2f m; vangernas fot sjunker in i golvet)" % [at_m.get_aabb().position.y, at_m.get_aabb().end.y])
	var ab_k: Object = load("res://content/kinds/abacus/kind.gd").new()
	var ab0: ArrayMesh = ab_k.build(0, ds_st)
	var ab1: ArrayMesh = ab_k.build(17, ds_st)
	var ab_same := true
	for si in ab0.get_surface_count():
		if ab0.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] != ab1.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
			ab_same = false
	_ok(not ab_same and ab_k.build(17, ds_st).get_aabb() == ab1.get_aabb(), "kulramen: annat state flyttar kulorna, samma state samma bild")
	var ob_k: Object = load("res://content/kinds/old_bed/kind.gd").new()
	var ob_d: ArrayMesh = ob_k._build(4, Color(0.2, 0.42, 0.3), ds_st)
	var ob_i: ArrayMesh = ob_k._build(0, Color(0.93, 0.92, 0.87), ds_st)
	_ok(ob_d.get_aabb().end.y < 0.75 and ob_i.get_aabb().end.y > 1.1, "dagbädden (säng 4) är låg utan gavlar (%.2f m), smidessängen har gavlar (%.2f m)" % [ob_d.get_aabb().end.y, ob_i.get_aabb().end.y])
	for spec: Array in [["old_sofa", 2, 1.8], ["old_chair", 4, 0.7]]:
		var cane_kind: Object = Catalog.shared().instance(spec[0])
		var cane_entity: Dictionary = {"id": "test/rotting", "variant": spec[1]}
		var blue: Node3D = cane_kind.node(cane_entity, {}, ds_st, null)
		var green: Node3D = cane_kind.node(cane_entity, {"cushion": "#34503c"}, ds_st, null)
		var blue_mesh: ArrayMesh = (blue.get_child(0) as MeshInstance3D).mesh
		var green_mesh: ArrayMesh = (green.get_child(0) as MeshInstance3D).mesh
		_ok(blue_mesh.get_surface_count() == 2 and blue_mesh.get_aabb().size.x >= float(spec[2])
			and blue_mesh.get_aabb() == green_mesh.get_aabb()
			and blue_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != green_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR],
			"%s variant %d har en flätad ram och omfärgbara dynor" % [spec[0], spec[1]])
		blue.free()
		green.free()
	var chair_kind: Object = Catalog.shared().instance("old_chair")
	for spec: Array in [[5, 1.15, 1.24], [6, 0.9, 0.98]]:
		var chair_entity: Dictionary = {"id": "test/stol", "variant": spec[0]}
		var striped: Node3D = chair_kind.node(chair_entity, {}, ds_st, null)
		var plain: Node3D = chair_kind.node(chair_entity, {"seat_fabric": "plain"}, ds_st, null)
		var striped_mesh: ArrayMesh = (striped.get_child(0) as MeshInstance3D).mesh
		var plain_mesh: ArrayMesh = (plain.get_child(0) as MeshInstance3D).mesh
		_ok(striped_mesh.get_aabb().end.y >= float(spec[1]) and striped_mesh.get_aabb().end.y <= float(spec[2])
			and striped_mesh.get_aabb() == plain_mesh.get_aabb()
			and striped_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != plain_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR],
			"old_chair variant %d har rätt rygghöjd och valbart sitsmönster" % spec[0])
		striped.free()
		plain.free()
	var spindle: Node3D = chair_kind.node({"variant": 0}, {}, ds_st, null)
	var woven: Node3D = chair_kind.node({"variant": 0}, {"seat_fabric": "woven"}, ds_st, null)
	var spindle_mesh: ArrayMesh = (spindle.get_child(0) as MeshInstance3D).mesh
	var woven_mesh: ArrayMesh = (woven.get_child(0) as MeshInstance3D).mesh
	_ok(woven_mesh.surface_get_array_len(0) > spindle_mesh.surface_get_array_len(0)
		and woven_mesh.get_aabb().is_equal_approx(spindle_mesh.get_aabb()), "pinnstolen kan byta träsits mot flätad sits")
	spindle.free()
	woven.free()
	var lamp_kind: Object = Catalog.shared().instance("old_lamp")
	var frosted: ArrayMesh = lamp_kind._build(2, 0.5, 0.2, ds_st)
	var green_bowl: ArrayMesh = lamp_kind._build(2, 0.5, 0.2, ds_st, Color(0.25, 0.55, 0.35))
	var tinted: bool = false
	for si: int in green_bowl.get_surface_count():
		if green_bowl.surface_get_name(si) == "glass":
			tinted = (green_bowl.surface_get_material(si) as StandardMaterial3D).albedo_color.g > 0.5 \
				and (green_bowl.surface_get_material(si) as StandardMaterial3D).albedo_color.r < 0.3 \
				and green_bowl.surface_get_material(si) != frosted.surface_get_material(si)
	_ok(tinted and frosted.get_aabb() == green_bowl.get_aabb(), "plafondens glas kan få egen färg med samma geometri")
	var crack_kind: Object = Catalog.shared().instance("wall_crack")
	var vertical_crack: Node3D = crack_kind.node({"id": "test/spricka"}, {"length_m": 0.8}, ds_st, null)
	var horizontal_crack: Node3D = crack_kind.node({"id": "test/spricka"}, {"length_m": 0.8, "angle_deg": 90}, ds_st, null)
	var crack_mesh: ArrayMesh = (vertical_crack.get_child(0) as MeshInstance3D).mesh
	var across_mesh: ArrayMesh = (horizontal_crack.get_child(0) as MeshInstance3D).mesh
	_ok(crack_mesh.get_surface_count() == 1 and absf(crack_mesh.get_aabb().size.y - 0.8) < 0.003
		and absf(across_mesh.get_aabb().size.x - 0.8) < 0.003
		and is_zero_approx(across_mesh.get_aabb().size.z), "väggsprickans längd och vinkel styr en plan, förgrenad mesh")
	vertical_crack.free()
	horizontal_crack.free()
	var bp_g: Object = load("res://content/generators/building.plan/generator.gd")
	var bp_p := {"rooms": [{"id": "a", "floor": "1", "rect": [0, 0, 10, 6]}, {"id": "b", "floor": "1", "rect": [10, 0, 14, 6]}],
		"doors": [{"floor": "1", "at": [10, 2]}], "entrances": [{"at": [3, 6], "side": "+z"}], "stairs": [{"id": "t", "from": "1", "to": "2", "path": [[1, 1], [1, 4]], "w": 0.9}],
		"roof": {"blocks": [{"rect": [0, 0, 14, 6], "ridge": "x"}, {"rect": [2, 4, 5, 6], "ridge": "z", "ends": ["+"]}], "chimneys": [[5, 3, 0.6, 0.4, 1.5]]}}
	var bp_t: Dictionary = bp_g.turned_plan(bp_p, 2)
	var bp_q: Dictionary = bp_g.turned_plan(bp_p, 1)
	_ok(bp_t["rooms"][0]["rect"] == [4.0, 0.0, 14.0, 6.0] and bp_t["entrances"][0]["side"] == "-z" and bp_t["entrances"][0]["at"] == [11.0, 0.0]
		and bp_t["roof"]["blocks"][1]["ends"] == ["-"] and bp_t["doors"][0]["at"] == [4.0, 4.0] and bp_q["roof"]["blocks"][0]["ridge"] == "z"
		and Layout.turn_uv(0.1, 0.2, 2).is_equal_approx(Vector2(0.9, 0.8)),
		"husplanen vrids 180 grader (rum, entré med sida, frontespis, dörr) och 90 grader (nocken byter riktning); u, v följer med")
	var rg_k: Object = load("res://content/kinds/rug/kind.gd").new()
	var rg_n: Node3D = rg_k.node({"id": "matta4", "variant": 4}, {"w": 3.0, "d": 2.0}, ds_st, null)
	var rg_mi: Array = rg_n.find_children("*", "MeshInstance3D", true, false)
	var rg_a := -1.0
	if rg_mi.size() > 0:
		var rg_c: PackedColorArray = ((rg_mi[0] as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		rg_a = rg_c[0].a
	_ok(rg_mi.size() == 1 and absf(rg_a - 1.0) < 0.01, "blommiga mattan (variant 4) byggs och ber shadern om mönster 4 (a=%.2f)" % rg_a)
	rg_n.free()
	var wd_k: Object = load("res://content/kinds/wall_decor/kind.gd").new()
	var wd_n: Node3D = wd_k.node({"id": "tallrik1", "variant": 6}, {"hang_y": 1.6}, ds_st, null)
	_ok(wd_n.find_children("*", "MeshInstance3D", true, false).size() >= 1, "prydnadstallriken byggs (väggföremål 6)")
	wd_n.free()
	var hs_k: Object = load("res://content/kinds/hearth/kind.gd").new()
	var hs_n: Node3D = hs_k.node({"id": "ugn"}, {"glaze": [0.4, 0.41, 0.41]}, ds_st, null)
	var hs_w: Node3D = hs_k.node({"id": "ugn2"}, {}, ds_st, null)
	_ok((hs_n.get_child(0) as MeshInstance3D).mesh != (hs_w.get_child(0) as MeshInstance3D).mesh, "kakelugnen med egen glasyr är en egen mesh")
	hs_n.free()
	hs_w.free()

	var DreadS: GDScript = load("res://engine/player/dread.gd")
	_ok(DreadS.floor_key(2.0) == "2" and DreadS.floor_key("k") == "k" and DreadS.floor_key(1.5) == "1.5", "rädslans våningsnycklar: tal och namn")

	print("== händelser (banken mot regissören och katalogen)")
	# varje steg är ett som regissören kan, varje ljud finns, varje effekt finns på någon kind
	var cat3: Object = Catalog.shared()
	var src := FileAccess.get_file_as_string("res://engine/script/haunt_director.gd")
	var body := src.substr(src.find("func _step(st: Dictionary"))
	body = body.substr(0, body.find("\nfunc ", 10))
	var steps_known := {}
	var rx := RegEx.create_from_string("\n\t\t\"([a-z_]+)\":")
	for m in rx.search_all(body):
		steps_known[m.get_string(1)] = true
	var effects := {}
	for km in cat3.of_type("kind"):
		for eff in km.get("haunt", []):
			effects[eff] = true
	var bad_h: Array = []
	var n_h := 0
	for h in cat3.of_type("haunt"):
		n_h += 1
		var hid: String = h.get("id", "?")
		var tg: Dictionary = h.get("target", {})
		if tg.has("effect") and not effects.has(tg["effect"]):
			bad_h.append("%s: okänd effekt %s" % [hid, tg["effect"]])
		for st in h.get("steps", []):
			var dd: String = st.get("do", "")
			if not steps_known.has(dd):
				bad_h.append("%s: okänt steg %s" % [hid, dd])
			if dd in ["effect", "effect_all", "chain"] and not effects.has(st.get("name", "")):
				bad_h.append("%s: okänd effekt %s" % [hid, st.get("name", "")])
			for k in st:
				var v: Variant = st[k]
				if v is String and (v as String).begins_with("sound.") and cat3.resolve(v, "sound") == "":
					bad_h.append("%s: okänt ljud %s" % [hid, v])
	_ok(steps_known.size() > 15, "regissörens steg hittades (%d)" % steps_known.size())
	_ok(n_h > 100 and bad_h.is_empty(), "alla %d händelser använder kända steg, effekter och ljud %s" % [n_h, ", ".join(bad_h.slice(0, 8))])

	print("== regler")
	_ok(Rules.validate(world["rules"], cat).is_empty(), "världens regler är giltiga")
	_ok(not Rules.validate([{"id": "x", "when": {"event": "explode"}, "do": []}], cat).is_empty(), "okänd händelse avvisas")
	_ok(not Rules.validate([{"id": "x", "when": {"event": "start"}, "do": [{"action": "call"}]}], cat).is_empty(), "handling utan mål avvisas")

	print("== facit (%s)" % FIXTURE)
	if update:
		var f := FileAccess.open(FIXTURE, FileAccess.WRITE)
		f.store_string(JSON.stringify({"engine_version": WorldBuilder.ENGINE_VERSION, "world": WORLD, "seeds": results}, "  ", false))
		f.close()
		print("  facit uppdaterat")
	else:
		var fx: Dictionary = _read_json(FIXTURE)
		_ok(not fx.is_empty(), "facit finns")
		if not fx.is_empty():
			_ok(fx.get("engine_version", "") == WorldBuilder.ENGINE_VERSION, "facit gäller samma motorversion")
			for sd in SEEDS:
				_ok(fx["seeds"].has(sd) and fx["seeds"][sd]["hash"] == results[sd]["hash"], "seed %s matchar facit" % sd)

	print("== felaktiga världar avvisas")
	_bad(world, func(r): r["extra"] = 1, "okänt fält")
	_bad(world, func(r): r.erase("seed"), "saknad seed")
	_bad(world, func(r): r["seed"] = 23, "seed som tal i stället för hexsträng")
	_bad(world, func(r): r["season"] = "monsun", "okänd årstid")
	_bad(world, func(r): r["environment"] = "mars", "okänd miljö")
	_bad(world, func(r): r["time_of_day"] = "polarnatt", "okänd tid på dygnet")
	_bad(world, func(r): r["soundscape"] = "finns_inte", "okänt ljudlandskap")
	_bad(world, func(r): r["layers"].append({"use": "teleporter"}), "okänd generator")
	_bad(world, func(r): r["layers"][7]["params"]["tree_count"] = 99999, "tree_count utanför gränsen")
	_bad(world, func(r): r["layers"][7]["params"]["tree_count"] = 12.5, "tree_count som decimaltal")
	_bad(world, func(r): r["layers"][7]["params"]["species"] = [{"kind": "palm", "share": 1.0}], "okänd trädart")
	_bad(world, func(r): r["layers"][4]["params"]["from"] = "garage", "väg från ett lager som inte finns")
	_bad(world, func(r): r["layers"][1]["id"] = "terrain", "dubbla lager-id")
	_bad(world, func(r): r["layers"][8]["params"]["bogus"] = 1, "okänd parameter i ett lager")

	# Träffprovet och Tween-testet behöver en aktiv scen och körs efter _init().
	_test_building_ramp.call_deferred(cat, st_day)
	_test_sliding_door.call_deferred(cat, st_day)
	_test_interaction.call_deferred(ds_st)


func _test_sliding_door(cat: Catalog, style: Object) -> void:
	var generator: Object = cat.instance("building.plan")
	var params := Schema.with_defaults({
		"origin": [30, 30], "plinth_m": 0.3,
		"floors": [{"id": "g", "y": 0.0, "h": 3.2}],
		"rooms": [{"id": "a", "floor": "g", "rect": [0, 0, 6, 16]},
			{"id": "b", "floor": "g", "rect": [6, 0, 12, 16]}],
		"doors": [
			{"floor": "g", "at": [6, 3], "type": "sliding", "w": 1.6},
			{"floor": "g", "at": [6, 8], "type": "sliding", "w": 1.6, "state": "dead", "state_open": 0.75},
			{"floor": "g", "at": [6, 13], "type": "sliding", "w": 1.6, "state": "stuck_half"}],
	}, cat.get_entry("building.plan")["params"])
	var ctx := preload("res://engine/world/world_context.gd").new()
	var entities: Array = generator.run(ctx, params, preload("res://engine/core/rng.gd").new(1), "butik")
	var st := ctx.structure
	_ok(st.sliding_doors.size() == 3 and entities.size() == 4, "byggplanen skapar tre skjutdörrar")
	if st.sliding_doors.size() != 3 or entities.size() != 4:
		return
	var world := Node3D.new()
	root.add_child(world)
	for e: Dictionary in entities:
		var kind: String = e["kind"]
		var look := Schema.with_defaults(e["data"], cat.get_entry(kind)["params"])
		world.add_child(SceneBuilder._make_node(cat.instance(kind), e, look, style, ctx))
	var door := world.get_node("door0")
	var left := door.get_node("Slide0") as MeshInstance3D
	var right := door.get_node("Slide1") as MeshInstance3D
	_ok(is_equal_approx(left.position.x, -0.4) and is_equal_approx(right.position.x, 0.4)
		and is_equal_approx(float(world.get_node("door1/Slide1").position.x), 1.0)
		and is_equal_approx(float(world.get_node("door2/Slide1").position.x), 0.8),
		"två blad i öppningen och rätt bladlägen för dead och stuck_half")
	var a: Dictionary = st.sliding_doors[0]
	var near := PackedVector3Array([Vector3(33.6, float(a["y0"]) + 1.65, 33)])
	var away := PackedVector3Array([Vector3(33.4, near[0].y, 33), Vector3(36, near[0].y + 3.2, 33)])
	var threshold := Vector2(36.13, 33)
	_ok(st.step_sliding_doors(0.1, away).is_empty() and a["open"] == 0.0
		and st.push_doors(threshold, a["y0"], 0.25, 0.1) != threshold,
		"stängda blad blockerar passage och reagerar bara inom räckvidd på våningen")
	var started := st.step_sliding_doors(0.1, near)
	var departed := st.step_sliding_doors(0.1, away)
	var returned := st.step_sliding_doors(0.3, near)
	_ok(started.size() == 1 and departed.is_empty() and returned.is_empty() and a["open"] == 1.0
		and st.push_doors(threshold, a["y0"], 0.25, 0.1) == threshold,
		"blad öppnas av en närliggande punkt, med ett pling per öppning och fri passage")
	st.step_sliding_doors(1.9, away)
	_ok(a["open"] == 1.0, "skjutdörren väntar innan den stängs")
	st.step_sliding_doors(0.3, away)
	_ok(a["open"] > 0.0 and a["open"] < 1.0 and st.step_sliding_doors(0.1, near).size() == 1,
		"skjutdörren vänder och plingar när någon närmar sig under stängning")
	st.step_sliding_doors(3.0, away)
	_ok(a["open"] == 0.0, "skjutdörren stängs efter att punkten lämnar")
	var at_fixed := PackedVector3Array([Vector3(36, a["y0"], 38), Vector3(36, a["y0"], 43)])
	_ok(st.step_sliding_doors(1.0, at_fixed).is_empty()
		and st.sliding_doors[1]["open"] == 0.75 and st.sliding_doors[2]["open"] == 0.5,
		"dead och stuck_half står still och plingar inte trots närvaro")
	var damage := preload("res://engine/damage/breakables.gd").new()
	world.add_child(damage)
	damage.setup(ctx, world, null)
	var hit := damage.shoot(left.global_position + Vector3(-2, 1.25, 0), Vector3.RIGHT, {"penetration": 0})
	_ok(hit.get("material") == "glass" and hit.get("broke", false), "skott genom öppningen krossar glasbladets ruta")
	for job: Dictionary in damage._jobs:
		damage._job_done(job, true)
	damage._jobs_tick()
	_ok(left.mesh.get_faces().size() < right.mesh.get_faces().size()
		and damage.break_of(entities[1]).get("anchor") == "fixed",
		"den träffade rutan försvinner ur bladet, det andra bladet och infästningen sitter kvar")
	var chime := Synth.door_chime()
	_ok(is_equal_approx(chime.get_length(), 0.64) and chime.data == Synth.door_chime().data,
		"dörrklockan syntetiseras likadant varje gång")
	world.free()


func _test_building_ramp(cat: Catalog, style: Object) -> void:
	var generator: Object = cat.instance("building.plan")
	var params := Schema.with_defaults({
		"origin": [30, 30], "plinth_m": 0.3,
		"floors": [{"id": "g", "y": 0.0, "h": 3.2}, {"id": "t", "y": 3.2, "h": 1.1}],
		"rooms": [{"id": "garage", "floor": "g", "rect": [0, 0, 34, 26]},
			{"id": "däck", "floor": "t", "rect": [0, 0, 34, 26], "ceiling": "none"}],
		"stairs": [{"id": "uppfarten", "type": "ramp", "from": "g", "to": "t", "w": 4.6, "path": [[30.6, 24.0], [30.6, 6.0]]}],
	}, cat.get_entry("building.plan")["params"])
	var structure := preload("res://engine/world/structure.gd")
	for turn in 4:
		params["turn_deg"] = turn * 90
		var ctx := preload("res://engine/world/world_context.gd").new()
		var shell_entity: Dictionary = generator.run(ctx, params, preload("res://engine/core/rng.gd").new(1), "garage")[0]
		var slopes: Array = ctx.structure.walks.filter(func(w: Dictionary) -> bool: return w["axis"] != "")
		_ok(slopes.size() == 1, "bilrampen har en enda lutande gångyta (%d°)" % (turn * 90))
		if slopes.size() != 1:
			continue
		var center := Vector2(17, 13)
		var a := Vector2(30, 30) + center + (Vector2(30.6, 24) - center).rotated(turn * PI * 0.5)
		var b := Vector2(30, 30) + center + (Vector2(30.6, 6) - center).rotated(turn * PI * 0.5)
		var linear: bool = slopes[0]["axis"] == ["-z", "x", "z", "-x"][turn]
		for i in range(1, 100):
			var t := i / 100.0
			var p := a.lerp(b, t)
			var expected := lerpf(0.3, 3.5, t)
			linear = linear and absf(structure.walk_height(slopes[0], p.x, p.y) - expected) < 0.001
			linear = linear and absf(ctx.ground(p.x, p.y, expected) - expected) < 0.001
		_ok(linear, "bilrampens höjd stiger jämnt från 0,3 till 3,5 m (%d°)" % (turn * 90))
		if turn != 0:
			continue
		var camera := preload("res://engine/player/camera_rig.gd")
		var route := camera._transition(ctx, ctx.structure.room("garage/garage"), ctx.structure.room("garage/däck"))
		_ok(route.size() == 4 and route[1].y < route[2].y, "kameraturen går genom rampen utan vilplan")
		var shell: Object = cat.instance("building_shell")
		var shell_params := Schema.with_defaults(shell_entity["data"], cat.get_entry("building_shell")["params"])
		var node: Node3D = shell.node(shell_entity, shell_params, style, ctx)
		node.position = Vector3(shell_entity["x"], shell_entity["y"], shell_entity["z"])
		root.add_child(node)
		var damage := preload("res://engine/damage/breakables.gd").new()
		damage.world = node
		damage.ctx = ctx
		damage.mats = _read_json("res://engine/damage/break_materials.json")["materials"]
		var hit := damage.pick(Vector3(60.6, 5.0, 45.0), Vector3.DOWN, 5.0)
		var edge := damage.pick(Vector3(62.81, 5.0, 45.0), Vector3.DOWN, 5.0)
		var deck := damage.pick(Vector3(57.0, 5.0, 45.0), Vector3.DOWN, 5.0)
		_ok(not hit.is_empty() and absf(float(hit["pos"].y) - 1.9) < 0.001
			and damage.probe(hit, Vector3.DOWN).get("material") == "concrete", "skott genom golvhålet träffar rampens betongyta")
		_ok(not edge.is_empty() and absf(float(edge["pos"].y) - 2.4) < 0.001
			and not deck.is_empty() and absf(float(deck["pos"].y) - 3.5) < 0.001, "kantbalken är 0,5 m hög och däcket finns kvar bredvid rampen")
		damage.free()
		node.free()


func _test_roof_lining(base: Dictionary, style: Object) -> void:
	var doc: Dictionary = base.duplicate(true)
	var plan: Dictionary = {}
	doc["layers"] = (doc["layers"] as Array).filter(func(layer: Dictionary) -> bool: return layer["id"] == "huset")
	plan = doc["layers"][0]["params"]
	var samples := ["o_bla", "o_grat"]
	for room: Dictionary in plan["rooms"]:
		if room["id"] in samples:
			room["ceiling"] = "slope"
	# Prova en utvidgad frontespis över båda rumsgränserna samt ett takhål
	# utanför frontespisen. Ändringarna stannar i testets kopia.
	plan["roof"]["blocks"][1]["rect"][0] = 5.2
	plan["roof"]["holes"] = [[13.0, 9.0, 16.0, 11.6]]
	for turn: int in [180, 90]:
		plan["turn_deg"] = turn
		var built := WorldBuilder.build(doc)
		var ctx: Object = built["ctx"]
		var structure: Object = ctx.structure
		var shell_entity := Layout.find(built["layout"], "huset/shell")
		_ok(not shell_entity.is_empty(), "takprovet har ett byggnadsskal (%d°)" % turn)
		if shell_entity.is_empty():
			continue
		var cat := Catalog.shared()
		var shell: Object = cat.instance("building_shell")
		var params := Schema.with_defaults(shell_entity["data"], cat.get_entry("building_shell")["params"])
		var n: Node3D = shell.node(shell_entity, params, style, ctx)
		var mesh: ArrayMesh = (n.get_child(0) as MeshInstance3D).mesh
		var offset := Vector3(shell_entity["x"], shell_entity["y"], shell_entity["z"])
		var shell_mesh := mesh.generate_triangle_mesh()
		var roof := _roof_faces(mesh)
		for rid: String in samples:
			var r: Dictionary = structure.room("huset/" + rid)
			var rect: Rect2 = r["rect"]
			var y: float = r["y"]
			var slopes: Dictionary = r["slope"]
			var boards := _ceiling_faces(mesh, rect, offset, y)
			var area := 0.0
			for i: int in range(0, boards.size(), 3):
				area += absf((boards[i + 1] - boards[i]).cross(boards[i + 2] - boards[i]).y) * 0.5
			_ok(absf(area - rect.get_area()) < 0.005, "%s %d°: nedåtvända brädor täcker hela planytan (%.2f m²)" % [rid, turn, area])
			var covered := true
			var sheltered := true
			var open_sky := 0
			var low := 0
			var raised := 0
			for iz: int in 35:
				for ix: int in 45:
					var p := rect.position + rect.size * Vector2((ix + 0.5) / 45.0, (iz + 0.5) / 35.0)
					var wanted: float = structure.ceiling_at(p.x, p.y, y)
					var a := Vector3(p.x, y + 0.1, p.y)
					var b := Vector3(p.x, y + float(r["h"]) + 0.09, p.y)
					var actual := _vertical_hit(boards, a, b)
					covered = covered and absf(actual - wanted) < 0.005
					covered = covered and absf(actual - float(structure.ceiling_at(p.x, p.y, y + 0.95))) < 0.005
					var outdoor := roof.intersect_segment(a - offset, b - offset + Vector3.UP * 8.0)
					if outdoor.is_empty():
						open_sky += 1
					else:
						sheltered = sheltered and (outdoor["position"] as Vector3).y + offset.y > actual + 0.02
					var base_y: float = structure.slope_base_height(slopes, p)
					if base_y < float(slopes["flat_y"]) - 0.25:
						if wanted > base_y + 0.2:
							raised += 1
						else:
							low += 1
			_ok(covered and low > 0 and raised > 0,
				"%s %d°: %d strålar följer både snedtak och höjt plant parti under frontespisen" % [rid, turn, 35 * 45])
			_ok(sheltered and (open_sky == 0 if rid == "o_bla" else open_sky > 0),
				"%s %d°: innertaket ligger under yttertaket och har täckning vid %d öppna provpunkter" % [rid, turn, open_sky])
			_ok(_closed_joint(shell_mesh, r, offset), "%s %d°: lodrät skiva försluter nivåskillnaden" % [rid, turn])
		n.free()


static func _roof_faces(mesh: ArrayMesh) -> TriangleMesh:
	var copy := ArrayMesh.new()
	var roof_shader := preload("res://content/kinds/building_shell/roof.gdshader")
	for i: int in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as ShaderMaterial
		if mat != null and mat.shader == roof_shader:
			copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
	return copy.generate_triangle_mesh()


static func _ceiling_faces(mesh: ArrayMesh, room: Rect2, offset: Vector3, floor_y: float) -> PackedVector3Array:
	var surface := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var modes: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	var result := PackedVector3Array()
	for i: int in range(0, indices.size(), 3):
		var idx := indices[i]
		var mode := modes[idx].x
		if normals[idx].y >= -0.01 or (mode != 8.0 and mode != 9.0):
			continue
		var a := positions[idx] + offset
		var b := positions[indices[i + 1]] + offset
		var c := positions[indices[i + 2]] + offset
		var mid := (a + b + c) / 3.0
		if mid.y > floor_y + 0.05 and mid.y < floor_y + 3.0 and room.has_point(Vector2(mid.x, mid.z)):
			result.append_array(PackedVector3Array([a, b, c]))
	return result


static func _vertical_hit(faces: PackedVector3Array, a: Vector3, b: Vector3) -> float:
	var lowest := INF
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			lowest = minf(lowest, (hit as Vector3).y)
	return lowest


static func _closed_joint(mesh: TriangleMesh, room: Dictionary, offset: Vector3) -> bool:
	var covered: Array = room["slope"]["flat_areas"]
	var rect: Rect2 = room["rect"]
	var lining: Dictionary = room["slope"]
	var tested := 0
	for part: Rect2 in covered:
		for side: int in 4:
			var across := [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][side] as Vector2
			var edge := [part.position.x, part.end.x, part.position.y, part.end.y][side] as float
			var start := part.position.y if side < 2 else part.position.x
			var end := part.end.y if side < 2 else part.end.x
			for i: int in 10:
				var run := lerpf(start, end, (i + 0.5) / 10.0)
				var seam := Vector2(edge, run) if side < 2 else Vector2(run, edge)
				var sheltered := seam + across * 0.015
				var exposed := seam - across * 0.015
				if not rect.grow(-0.2).has_point(seam):
					continue
				var lo := float(preload("res://engine/world/structure.gd").slope_height(lining, exposed))
				var hi := float(preload("res://engine/world/structure.gd").slope_height(lining, sheltered))
				if hi - lo < 0.19:
					continue
				var y := (lo + hi) * 0.5
				var a := Vector3(sheltered.x, y, sheltered.y) - offset
				var b := Vector3(exposed.x, y, exposed.y) - offset
				if mesh.intersect_segment(a, b).is_empty():
					return false
				tested += 1
	return tested > 0


func _test_kitchen(layout: Dictionary, structure: Object, style: Object) -> void:
	var room: Dictionary = structure.room("huset/n_kok")
	var spec: Dictionary = structure.buildings["huset"]
	var rect: Rect2 = room["rect"]
	var kinds := ["kitchen_sink", "kitchen_shelf", "wood_bin", "rug"]
	var fitted := {}
	var clear := true
	for e: Dictionary in layout["entities"]:
		var data: Dictionary = e["data"]
		if data.get("room") != room["id"] or e["kind"] not in kinds:
			continue
		var kind: Object = Catalog.shared().instance(e["kind"])
		var n: Node3D = kind.node(e, data, style, null)
		var mesh_node := n as MeshInstance3D
		if mesh_node == null:
			mesh_node = n.get_child(0) as MeshInstance3D
		var xf := Transform3D(Basis(Vector3.UP, e["rot"]), Vector3(e["x"], e["y"], e["z"]))
		var box: AABB = xf * mesh_node.get_aabb()
		var base := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
		fitted[e["kind"]] = mesh_node.mesh.get_surface_count() > 0 and rect.encloses(base)
		if e["kind"] == "rug":
			fitted[e["kind"]] = fitted[e["kind"]] and e["variant"] == 1
		for door: Dictionary in spec["doors"]:
			if door["floor"] == room["floor"] and rect.grow(0.001).has_point(door["at"]) and box.end.y > float(room["y"]) + 0.03:
				var w: float = door["w"]
				var half := Vector2(w * 0.5, w + 0.03) if door["horizontal"] else Vector2(w + 0.03, w * 0.5)
				var opening := Rect2(door["at"] - half, 2.0 * half)
				clear = clear and not base.intersects(opening)
		for window: Dictionary in spec["windows"]:
			if window["room"] == "n_kok" and box.end.y > float(window["y0"]):
				var half := Vector2(window["w"] * 0.5, 0.7) if window["horizontal"] else Vector2(0.7, window["w"] * 0.5)
				clear = clear and not base.intersects(Rect2(window["c"] - half, 2.0 * half))
		n.free()
	_ok(fitted.size() == kinds.size() and not fitted.values().has(false),
		"diskbänk, kökshylla, vedlår och trasmatta har geometri och ryms i köket")
	_ok(clear, "köksinredningen lämnar dörröppningarna och fönstren fria")


func _test_interaction(style: Object) -> void:
	_test_editor_pointer()
	_test_laundry(style)
	_test_companion_rigs(style)
	_test_fracture()
	_test_drop_resting()
	_test_penetration()
	_test_wall_shots()
	_test_car(style)
	_test_zombie_body()
	_test_nattronden_events()
	await _test_nattronden_props(style)
	await _test_nattronden_door_props(style)
	_test_ricochet_rule()
	_test_break_helpers()
	_test_host_protocol()
	_test_pang_banor()
	_test_framryckning()
	_test_ballonger()
	_test_skjutprylar()
	_test_pryljakt()
	_test_text_to_game()
	_test_range_view()
	Catalog._shared = null
	print("\n%d ok, %d fel" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_nattronden_props(style: Object) -> void:
	var B := preload("res://engine/damage/breakables.gd")
	var Scene := preload("res://engine/presentation/scene_builder.gd")
	var cat := Catalog.shared()
	var scene := Node3D.new()
	root.add_child(scene)
	var brk := B.new()
	scene.add_child(brk)
	var props: Dictionary = {}
	for kind: String in ["chandelier", "boom_barrier"]:
		var e := Layout.entity(kind, kind, 0, 0.0 if kind == "chandelier" else 7.0, 0.0, 0.0, 0.0)
		var p := Schema.with_defaults({}, cat.get_entry(kind)["params"])
		var item := Scene._make_node(cat.instance(kind), e, p, style, null)
		scene.add_child(item)
		props[kind] = item
	var lamp: Node3D = props["chandelier"]
	var boom: Node3D = props["boom_barrier"]
	var crown := lamp.get_node("Pendant/Crown") as Node3D
	var arm := boom.get_node("Arm") as Node3D
	var box := brk._node_box(crown)
	var arm_box := brk._node_box(arm)
	_ok(absf(box.size.x - 2.2) < 0.05 and absf(box.size.y - 1.8) < 0.05 and absf(box.end.y - 3.8) < 0.03,
		"Kristallkronan är ca 2,2 × 1,8 m och hänger 1,2 m under taket")
	_ok(absf(arm_box.end.x - (arm.global_position.x + 4.0)) < 0.01 and absf(arm.global_position.y - 1.0) < 0.1,
		"Vägbommen är 4 m lång och sitter ca 1 m över marken")
	var long_lamp: Node3D = cat.instance("chandelier").node({}, {"ceiling_h": 8.0, "drop_m": 2.5}, style, null)
	var long_boom: Node3D = cat.instance("boom_barrier").node({}, {"length_m": 5.2}, style, null)
	scene.add_child(long_lamp)
	scene.add_child(long_boom)
	var long_crown := long_lamp.get_node("Pendant/Crown") as Node3D
	var long_arm := long_boom.get_node("Arm") as Node3D
	_ok(is_equal_approx(long_crown.position.y + (long_crown.get_parent() as Node3D).position.y, 5.5)
		and is_equal_approx(brk._node_box(long_arm).end.x - long_arm.position.x, 5.2),
		"drop_m och length_m ändrar kedjans respektive bommens längd")
	long_lamp.free()
	long_boom.free()

	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	scene.add_child(floor_body)
	var hits: Array = []
	var falls: Array = []
	var glass: Array = []
	brk.struck.connect(func(info: Dictionary) -> void: hits.append(info))
	brk.fell.connect(func(info: Dictionary) -> void: falls.append(info))
	brk.broke.connect(func(info: Dictionary) -> void:
		if info.get("kind") == "chandelier" and info.get("cause") == "fall" and info.get("material") == "glass":
			glass.append(info))
	brk.setup(null, scene, null)
	var shot := {"energy_j": 900.0, "penetration": 2}
	var first := brk.shoot(Vector3(0, 3.37, 3), Vector3.FORWARD, shot)
	var pend := crown.get_parent() as Node3D
	var lamp_body := brk._body_of(crown)
	for i: int in 10:
		await physics_frame
	var swings := lamp_body != null and lamp_body.info.has("joint") and lamp_body.rotation.length() > 0.001
	_ok(first.get("kind") == "chandelier" and first.get("broke", false) and swings
		and brk._comps(lamp.get_child(0), 1).is_empty(),
		"Första skottet river säkringen och sätter kronan i gung även om kulan passerar genom den")
	var target := crown.to_global(Vector3(0, -0.25, 0))
	var second := brk.shoot(target + Vector3.BACK * 0.3, Vector3.FORWARD, {"penetration": 0})
	_ok(second.get("kind") == "chandelier" and second.get("broke", false) and lamp_body != null
		and not lamp_body.info.has("joint") and pend.get_parent() == lamp_body
		and not (crown.get_child(1) as Light3D).visible,
		"Andra skottet sliter av kedjan, släcker ljuset och ger kronan fri kropp")

	for x: float in [5.8, 7.0, 8.5]:
		brk.shoot(Vector3(x, 0.96, 3), Vector3.FORWARD, {"penetration": 0})
		if x < 8.5:
			_ok(arm.get_parent() == boom, "Vägbommen sitter kvar efter träffen vid x %.1f" % x)
	var boom_body := brk._body_of(arm)
	_ok(boom_body != null and not boom_body.info.has("joint") and boom.get_child_count() == 1
		and hits.back().get("kind") == "boom_barrier" and hits.back().get("broke", false),
		"Tredje träffen lossar hela bommen från motorlådan och skickar struck")
	for i: int in 110:
		await physics_frame
		if not glass.is_empty() and falls.any(func(info: Dictionary) -> bool: return info.get("kind") == "boom_barrier"):
			break
	_ok(falls.any(func(info: Dictionary) -> bool: return info.get("kind") == "chandelier") and not glass.is_empty(),
		"Kristallkronan skickar fell och glaset krossas mot golvet")
	_ok(falls.any(func(info: Dictionary) -> bool: return info.get("kind") == "boom_barrier"), "Vägbommen faller och skickar fell")
	scene.queue_free()


func _test_nattronden_door_props(style: Object) -> void:
	var B := preload("res://engine/damage/breakables.gd")
	var cat := Catalog.shared()
	var scene := Node3D.new()
	root.add_child(scene)
	var brk := B.new()
	scene.add_child(brk)
	var props: Dictionary = {}
	for spec: Array in [["lock", "padlock_chain", 0.0, 1.0], ["chain", "padlock_chain", 2.0, 1.0],
			["grate", "vent_grate", 4.0, 1.9]]:
		var e := Layout.entity(spec[0], spec[1], 0, spec[2], spec[3], 0.0)
		var item := SceneBuilder._make_node(cat.instance(spec[1]), e, {}, style, null)
		scene.add_child(item)
		props[spec[0]] = item
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	scene.add_child(floor_body)
	var falls := {}
	brk.fell.connect(func(info: Dictionary) -> void:
		if (info["at"] as Vector3).y < 0.1:
			falls[info["entity"]] = info["kind"])
	brk.setup(null, scene, null)

	var lock_body := (props["lock"] as Node3D).get_node("LockAndChain") as Node3D
	var chain_body := (props["chain"] as Node3D).get_node("LockAndChain") as Node3D
	var grate := (props["grate"] as Node3D).get_node("Grate") as Node3D
	var lock_mesh := lock_body.get_child(0) as MeshInstance3D
	var grate_mesh := grate.get_child(0) as MeshInstance3D
	_ok(absf(lock_mesh.mesh.get_aabb().size.x - 0.5) < 0.08
		and (grate_mesh.mesh.get_aabb().size - Vector3(0.6, 0.4, 0.046)).length() < 0.01
		and absf(grate.rotation.z) > 0.1,
		"Hänglås med grov kedja och snett ventilationsgaller i rätt storlek")

	var shot := {"penetration": 0}
	var sparks_before := brk.find_children("*", "CPUParticles3D", false, false).size()
	var lock_hit := brk.shoot(Vector3(0, 1.017, 3), Vector3.FORWARD, shot)
	var sparks_after := brk.find_children("*", "CPUParticles3D", false, false).size()
	var latch_open := false
	for i: int in lock_mesh.mesh.get_surface_count():
		if lock_mesh.mesh.surface_get_name(i) == "metal_latch":
			latch_open = brk._comps(lock_mesh, i).is_empty()
	_ok(lock_hit.get("kind") == "padlock_chain" and lock_hit.get("surface") == "brass"
		and lock_hit.get("material") == "metal" and lock_hit.get("broke", false) and latch_open and sparks_after > sparks_before
		and brk._body_of(lock_body) != null,
		"Ett skott i låset ger metallgnistor, öppnar bygeln och lossar kedjan")

	var chain_hit := brk.shoot(Vector3(2.042, 1.2485, 3), Vector3.FORWARD, shot)
	_ok(chain_hit.get("kind") == "padlock_chain" and chain_hit.get("surface") == "metal_chain"
		and chain_hit.get("broke", false) and brk._body_of(chain_body) != null,
		"Ett skott direkt i kedjan lossar också låset")

	var grate_hit := brk.shoot(Vector3(4, 1.9, 3), Vector3.FORWARD, shot)
	_ok(grate_hit.get("kind") == "vent_grate" and not grate_hit.get("broke", false)
		and grate.get_parent() == props["grate"], "Första träffen lämnar gallret i skruven")
	grate_hit = brk.shoot(Vector3(4, 1.9, 3), Vector3.FORWARD, shot)
	var grate_body := brk._body_of(grate)
	_ok(grate_hit.get("kind") == "vent_grate" and grate_hit.get("broke", false)
		and grate_body != null and not grate_body.info.has("joint") and props["grate"].get_child_count() == 1,
		"Andra träffen lossar gallret men lämnar skruven kvar")
	for i: int in 110:
		await physics_frame
		if falls.size() == 3:
			break
	_ok(falls == {"lock": "padlock_chain", "chain": "padlock_chain", "grate": "vent_grate"},
		"Lås, kedja och galler skickar fell när de når golvet (%s)" % [str(falls)])
	scene.queue_free()


func _test_companion_rigs(style: Object) -> void:
	var hunter := preload("res://content/kinds/hunter/kind.gd").new()
	var companions := preload("res://content/games/nattronden/companions.gd")
	var looks: Array[Dictionary] = []
	for body in ["", "female"]:
		for hair in ["none", "ponytail", "bun", "long"]:
			for child in [false, true]:
				for jacket in [false, true]:
					looks.append({"body": body, "hair": hair, "child": child, "jacket": jacket})
	var bad: Array = []
	for p in looks:
		var rig := hunter.node({}, p, style, null)
		root.add_child(rig)
		var head: Node3D = rig.get("j")["head"]
		var chest: Node3D = rig.get("j")["chest"]
		var segs: Array = rig.call("hit_segments")
		if segs.size() != 10 or head.has_node("hair_cap") != (p["hair"] != "none") or chest.has_node("jacket_band") != p["jacket"]:
			bad.append(p)
		rig.free()
	_ok(bad.is_empty(), "jägarriggen bygger alla %d kombinationer av kropp, frisyr, barn och reflexjacka (%s)" % [looks.size(), str(bad)])

	var game := preload("res://content/games/nattronden/game.gd").new()
	game.main = preload("res://engine/player/main.gd").new()
	game.main.set("style", style)
	game._root = Node3D.new()
	root.add_child(game._root)
	var party := companions.new(game)
	for id: String in companions.LOOKS:
		var c: Dictionary = party._make(id, Vector2.ZERO, Vector2.RIGHT, "stay", 1.4)
		var rig: Node3D = c["node"]
		var j: Dictionary = rig.get("j")
		var standing: Array = rig.call("hit_segments")
		var head: Node3D = j["head"]
		var ankle: Node3D = j["r_ankle"]
		var foot := ankle.global_position.y
		var fake_zombie := Node3D.new()
		c["grab_z"] = {"state": "cgrab", "node": fake_zombie}
		c["grab_t"] = companions.GRAB_S
		party.process(0.1)
		rig.call("_process", 2.0)
		var crouched: Array = rig.call("hit_segments")
		var hands_over_head := true
		for side in ["l", "r"]:
			var hand: Node3D = j[side + "_hand"]
			hands_over_head = hands_over_head and head.to_local(hand.global_position).y > 0.21
		_ok(rig.get("anim") == "cower" and hands_over_head and crouched[0][1].y < standing[0][1].y - 0.35
			and absf(foot - ankle.global_position.y) < 0.015, "%s hukar och skyddar huvudet när hon greppas" % id)
		c["grab_z"] = {}
		fake_zombie.free()
		var target := Vector3(3.0, 2.4, -1.7)
		rig.call("look_at_point", target)
		rig.call("set_anim", "point")
		rig.call("_process", 2.0)
		var pointing: Array = rig.call("hit_segments")
		var shoulder: Vector3 = (j["r_shoulder"] as Node3D).global_position
		var arm: Array = pointing[7] # höger underarm
		var finger_dir: Vector3 = (arm[1] - shoulder).normalized()
		_ok(finger_dir.dot((target - shoulder).normalized()) > 0.999 and rig.global_basis.z.normalized().is_equal_approx(Vector3.RIGHT)
			and is_equal_approx(float(pointing[0][2]), 0.12 * head.scale.x * rig.scale.x)
			and not j.has("rifle"), "%s vänder sig rätt, pekar med höger arm och har skalad träffkapsel" % id)
	var emma: Node3D = party.get_c("emma")["node"]
	_ok(emma.scale.is_equal_approx(Vector3.ONE * 0.72) and (emma.get("j")["head"] as Node3D).scale.x > 1.0,
		"Emma har barnproportioner utöver sin skala")
	game._root.free()
	game.main.free()
	game.free()


func _test_editor_pointer() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 480)
	root.add_child(viewport)
	var scene := Node3D.new()
	viewport.add_child(scene)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(0, 3, 5)
	camera.look_at(Vector3(0, 0.3, 0))
	var layer := CanvasLayer.new()
	scene.add_child(layer)
	var editor := WorldEditor.new()
	editor.setup(layer)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.13, 0.35, 0.13)
	var first := MeshInstance3D.new()
	first.mesh = mesh
	first.position.y = 0.3
	scene.add_child(first)
	var screen := camera.unproject_position(first.position)
	var depth := -camera.to_local(first.position).z
	var second_pos := camera.project_position(screen + Vector2(18, 0), depth)
	var second := MeshInstance3D.new()
	second.mesh = mesh
	second.position = second_pos
	scene.add_child(second)
	var a := Layout.entity("test/a", "bench", 0, 0, 0.3, 0, 0)
	var b := Layout.entity("test/b", "bench", 0, second_pos.x, second_pos.y, second_pos.z, 0)
	first.set_meta("entity", a)
	second.set_meta("entity", b)
	var layout := {"entities": [a, b]}
	editor.pick(scene, camera, screen, layout)
	_ok(editor.selected == "test/a", "pekaren markerar främsta synliga geometrin")
	editor.cycle(scene, camera, screen, layout)
	_ok(editor.selected == "test/b", "Tab växlar till nästa synliga föremål nära pekaren")
	editor.cycle(scene, camera, screen, layout)
	editor.begin_drag(camera, screen, a)
	editor.drag(camera, camera.unproject_position(first.position + Vector3(0.5, 0, 0.25)))
	_ok(first.position.is_equal_approx(Vector3(0.5, 0.3, 0.25)), "drag visar förflyttningen på det vågräta planet")
	var moved := editor.finish_drag()
	_ok(moved.is_equal_approx(Vector3(0.5, 0, 0.25)) and first.position.is_equal_approx(Vector3(0, 0.3, 0)),
		"drag avslutas med en enda förändring och originalet återställs inför ombygget")
	editor.saved(layout)
	_ok(String(editor.get("_label").text).ends_with("Sparat"), "redigeringspanelen visar Sparat")
	viewport.free()


func _test_laundry(style: Object) -> void:
	var kind: Object = Catalog.shared().instance("clothesline")
	var laundry: Node3D = kind.node({}, {"count": 8, "length_m": 3.2, "height_m": 2.2, "draft": 0.0}, style, null)
	root.add_child(laundry)
	var garments: Array = laundry.get("garments")
	var support: MeshInstance3D = laundry.get_child(0)
	var bounds := support.get_aabb()
	_ok(garments.size() == 8 and bounds.size.x > 3.2 and absf(bounds.end.y - 2.556) < 0.01,
		"tvättlinan har åtta plagg samt krokar vid angiven längd och höjd")
	_ok(garments[3].position.y < garments[0].position.y and garments[1].mesh.get_faces() != garments[2].mesh.get_faces(),
		"linan har slak och plaggen har olika former")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1927
	laundry.haunt("sway", {"rng": rng})
	for tween: Tween in get_processed_tweens():
		if tween.is_valid():
			tween.custom_step(0.65)
	laundry._process(0.5)
	_ok(absf(garments[0].rotation.x) > 0.1, "svajet rör plaggen även utan drag")
	# Tidssteget simuleras direkt så att provet fungerar utan realtidsväntan.
	laundry.set("busy", false)
	laundry.haunt("tear_down", {"rng": rng})
	for tween: Tween in get_processed_tweens():
		if tween.is_valid():
			tween.custom_step(2.0)
	var fallen := 0
	var settled := true
	for garment: MeshInstance3D in garments:
		if garment.has_meta("fallen"):
			fallen += 1
			var ground: float = (garment.transform * garment.get_aabb()).position.y
			settled = settled and absf(ground - 0.006) < 0.001
	_ok(fallen >= 1 and fallen <= 2 and settled, "tvätt rycks från linan och lägger sig på golvet")
	laundry.free()


## Saker som går sönder (ADR 0007): uppdelningen är deterministisk och bevarar volym och yta.
## Skjutbanevyn: dukens kanter (105 och 175 cm över golvet, 6,3 m bort) hamnar i bildens kanter, och en
## meter i dukens plan är en meter (90 cm bred duk = 90 cm i världen).
func _test_range_view() -> void:
	var RV := preload("res://engine/player/range_view.gd")
	var g: Dictionary = RV.geometry({"range": {"wall_distance_m": 6.3, "screen_w_cm": 90, "screen_h_cm": 70, "screen_bottom_cm": 105}})
	_ok(is_equal_approx(float(g["eye"]), 1.4), "skjutbanevy: ögat i dukens mitt (1,40 m)")
	var pose: Array = RV.pose({"screen": [0.0, 0.0], "toward": [0.0, -5.0]}, g, 0.3)
	_ok((pose[0] as Vector3).distance_to(Vector3(0, 1.7, 6.3)) < 1e-4, "skjutbanevy: skytten 6,3 m från duken, ögat 1,4 m över golvet")
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 700)
	root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.position = pose[0]
	cam.look_at(pose[1], Vector3.UP)
	RV.apply(cam, g, 900.0 / 700.0)
	var top := cam.unproject_position(Vector3(0, 0.3 + 1.75, 0))
	var bottom := cam.unproject_position(Vector3(0, 0.3 + 1.05, 0))
	var right := cam.unproject_position(Vector3(0.45, 0.3 + 1.4, 0))
	_ok(absf(top.y) < 1.0 and absf(bottom.y - 700.0) < 1.0, "skjutbanevy: dukens över- och nederkant i bildens kanter (%.1f, %.1f)" % [top.y, bottom.y])
	_ok(absf(right.x - 900.0) < 1.0, "skjutbanevy: 45 cm åt sidan i dukens plan = bildens kant (%.1f)" % right.x)
	var far := cam.unproject_position(Vector3(0.45, 0.3 + 1.4, -6.3))
	_ok(absf(far.x - 675.0) < 1.0, "skjutbanevy: på dubbla avståndet är allt hälften så stort (%.1f)" % far.x)
	# stående skytt: ögat 165 cm, duken sitter kvar på 105–175 cm (skytten tittar ner genom den)
	var g2: Dictionary = RV.geometry({"range": {"wall_distance_m": 6.3, "screen_w_cm": 90, "screen_h_cm": 70, "screen_bottom_cm": 105, "eye_cm": 165}})
	var pose2: Array = RV.pose({"screen": [0.0, 0.0], "toward": [0.0, -5.0]}, g2, 0.3)
	cam.position = pose2[0]
	cam.look_at(pose2[1], Vector3.UP)
	RV.apply(cam, g2, 900.0 / 700.0)
	var top2 := cam.unproject_position(Vector3(0, 0.3 + 1.75, 0))
	var bottom2 := cam.unproject_position(Vector3(0, 0.3 + 1.05, 0))
	_ok(absf(top2.y) < 1.0 and absf(bottom2.y - 700.0) < 1.0, "skjutbanevy: ögat 165 cm, duken kvar på 105–175 cm (%.1f, %.1f)" % [top2.y, bottom2.y])
	# skottets stråle genom en skärmpunkt går genom samma punkt i världen som syns där
	var target := Vector3(0.2, 0.3 + 1.2, -2.0)
	var px := cam.unproject_position(target)
	var rr: Array = RV.ray(cam, g2, px, Vector2(900, 700))
	var o2: Vector3 = rr[0]
	var d2: Vector3 = rr[1]
	var miss := (target - o2).cross(d2).length()
	_ok(miss < 0.005, "skjutbanevy: skottet går dit man siktar (%.1f mm fel)" % (miss * 1000.0))
	# det ett spel ställer på en skärmpunkt syns där (Camera3D.project_position missar frustum_offset)
	var sp := Vector2(300.0, 520.0)
	var at := RV.point(cam, sp, Vector2(900, 700), cam.near + 0.5)
	var back := cam.unproject_position(at)
	var naive := cam.unproject_position(cam.project_position(sp, cam.near + 0.5))
	_ok(back.distance_to(sp) < 0.5 and naive.distance_to(sp) > 5.0, "skjutbanevy: punkten bakom en skärmpunkt syns i den (%.2f px; project_position %.0f px fel)" % [back.distance_to(sp), naive.distance_to(sp)])
	vp.queue_free()


func _test_drop_resting() -> void:
	# det som vilar på en krossad del (frukten i skålen) faller; det som står bredvid eller högt ovanför gör det inte
	var B := preload("res://engine/damage/breakables.gd")
	var bowl := AABB(Vector3(-0.12, 0.0, -0.12), Vector3(0.24, 0.07, 0.24))
	var under: Array[AABB] = [bowl]
	_ok(B._rests_on(AABB(Vector3(-0.03, 0.02, -0.03), Vector3(0.06, 0.06, 0.06)), under), "frukten i skålen vilar på skålen")
	_ok(not B._rests_on(AABB(Vector3(0.2, 0.0, 0.0), Vector3(0.06, 0.06, 0.06)), under), "koppen bredvid vilar inte på skålen")
	_ok(not B._rests_on(AABB(Vector3(-0.03, 0.3, -0.03), Vector3(0.06, 0.06, 0.06)), under), "lampan ovanför vilar inte på skålen")
	var fruit: Array[AABB] = [AABB(Vector3(-0.03, 0.02, -0.03), Vector3(0.06, 0.06, 0.06))]
	_ok(B._rests_on(AABB(Vector3(-0.02, 0.07, -0.02), Vector3(0.06, 0.06, 0.06)), fruit), "frukten överst vilar på frukten under")
	var pane: Array[AABB] = [AABB(Vector3(-0.2, 1.2, 0.0), Vector3(0.4, 0.3, 0.004))]
	_ok(not B._rests_on(AABB(Vector3(-0.2, 1.48, -0.005), Vector3(0.4, 0.03, 0.02)), pane), "ramens överlist vilar inte på tavelglaset")


func _test_penetration() -> void:
	# genomslag kalibrerat för 5,56x45 NATO (ca 1750 J): böcker på sidan, tallrikar i ett diskställ, en kopp
	var B := preload("res://engine/damage/breakables.gd")
	var mats: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://engine/damage/break_materials.json")) as Dictionary)["materials"]
	var book := AABB(Vector3(-0.014, -0.1, -0.08), Vector3(0.028, 0.2, 0.16)) # 2,8 cm tjock
	var one_book: float = B._through(mats["paper"], book, Vector3(-0.014, 0.0, 0.0), Vector3.RIGHT)[0]
	var n_books := 0
	var e := 1750.0
	while e > one_book and n_books < 50:
		e -= one_book
		n_books += 1
	_ok(n_books >= 8 and n_books <= 12, "en 5,56 går igenom ungefär tio böcker på sidan (%d)" % n_books)
	var plate := AABB(Vector3(-0.13, -0.13, -0.012), Vector3(0.26, 0.26, 0.024))
	var p_cost: float = B._through(mats["porcelain"], plate, Vector3(0.0, 0.0, -0.012), Vector3.BACK)[0]
	_ok(p_cost * 5.0 < 1750.0, "kulan går igenom fem tallrikar i rad (%.0f J per tallrik)" % p_cost)
	var cup := AABB(Vector3(-0.04, 0.0, -0.04), Vector3(0.08, 0.09, 0.08))
	var c_cost: float = B._through(mats["porcelain"], cup, Vector3(-0.04, 0.05, 0.0), Vector3.RIGHT)[0]
	_ok(absf(c_cost - 2.0 * p_cost) < 1.0, "en kopp har två väggar, en tallrik en")


func _test_wall_shots() -> void:
	# väggar med material: en 9 mm (520 J) går genom en regelvägg (två gipsskivor) men inte genom betong eller tegel;
	# en papplåda stoppar ingenting; väggar utan material stoppar allt som förut
	var mats: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://engine/damage/break_materials.json")) as Dictionary)["materials"]
	var st := preload("res://engine/world/structure.gd").new()
	st.add_wall(Vector2(0, 0), Vector2(4, 0), 0.0, 3.0, 0.12, "hus", false, "stud")
	st.add_wall(Vector2(0, 2), Vector2(4, 2), 0.0, 3.0, 0.2, "hus", false, "concrete")
	st.add_wall(Vector2(0, 4), Vector2(4, 4), 0.0, 3.0, 0.3, "hus", false, "brick")
	st.add_wall(Vector2(0, 6), Vector2(4, 6), 0.0, 3.0, 0.2, "hus")
	_ok(String(st.wall_at(Vector3(1, 1.5, 0.06)).get("mat", "")) == "stud" and st.wall_at(Vector3(1, 1.5, 0.6)).is_empty()
		and st.wall_at(Vector3(1, 3.5, 0.0)).is_empty(), "structure.wall_at: väggen som punkten sitter i (inte bredvid, inte ovanför)")
	var wb := preload("res://engine/damage/breakables.gd").new()
	var wroot := Node3D.new()
	var wmi := MeshInstance3D.new()
	wmi.mesh = BoxMesh.new()
	wroot.add_child(wmi)
	root.add_child(wroot)
	wb.world = wroot
	var warmed := wb.warm_picks()
	var again := wb.warm_picks()
	var wh: Dictionary = wb.pick(Vector3(0, 0, 3), Vector3.FORWARD, 6.0)
	_ok(warmed == 1 and again == 0 and wh.get("mi") == wmi, "warm_picks bygger träffdata en gång, och pick träffar sedan meshen (%d, %d)" % [warmed, again])
	wb.free()
	wroot.free()
	var b := preload("res://engine/damage/breakables.gd").new()
	b.mats = mats
	var holder := GDScript.new()
	holder.source_code = "extends RefCounted\nvar structure: Object = null\n"
	holder.reload()
	var c: Object = holder.new()
	c.set("structure", st)
	b.ctx = c
	var stud := b.wall_cost(Vector3(1, 1.5, -0.06), Vector3.BACK, Vector3.FORWARD)
	var conc := b.wall_cost(Vector3(1, 1.5, 1.9), Vector3.BACK, Vector3.FORWARD)
	var brick := b.wall_cost(Vector3(1, 1.5, 3.85), Vector3.BACK, Vector3.FORWARD)
	var plain := b.wall_cost(Vector3(1, 1.5, 5.9), Vector3.BACK, Vector3.FORWARD)
	_ok(float(stud.get("cost", INF)) < 400.0 and absf(float(stud.get("advance_m", 0.0)) - 0.12) < 0.01, "en 9 mm går genom regelväggen (%.0f J av 520)" % float(stud.get("cost", INF)))
	_ok(float(conc.get("cost", 0.0)) > 5000.0 and float(brick.get("cost", 0.0)) > 5000.0 and plain.is_empty(), "betong och tegel stoppar kulan, väggen utan material stoppar allt (som förut)")
	var slant := b.wall_cost(Vector3(1, 1.5, -0.06), Vector3(1, 0, 1).normalized(), Vector3.FORWARD)
	_ok(float(slant.get("cost", 0.0)) > float(stud.get("cost", 0.0)) * 1.3, "snett genom väggen kostar mer")
	b.free()
	# krockformens punkter (1/1): en snett hängande platt skiva får några mm tjocklek (Jolt kunde inte bygga den),
	# och en liten budget (splitter) håller sig
	var F := preload("res://engine/damage/fracture.gd")
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(35.0)) * Basis(Vector3.UP, deg_to_rad(20.0))
	var plate := PackedVector3Array()
	for ix: int in 10:
		for iz: int in 10:
			plate.append(tilt * Vector3(-0.3 + ix * 0.066, 0.0, -0.3 + iz * 0.066))
	var hp: PackedVector3Array = F.hull_points({"outer": {"v": plate}, "inner": F.soup()}, 32)
	var pn := tilt * Vector3.UP
	var plo := INF
	var phi := -INF
	for q: Vector3 in hp:
		plo = minf(plo, q.dot(pn))
		phi = maxf(phi, q.dot(pn))
	var cube := PackedVector3Array()
	for ix: int in 5:
		for iy: int in 5:
			for iz: int in 5:
				cube.append(Vector3(ix, iy, iz) * 0.05)
	var hc: PackedVector3Array = F.hull_points({"outer": {"v": cube}, "inner": F.soup()}, 12)
	_ok(phi - plo > 0.005 and phi - plo < 0.008 and hc.size() <= 12 and hc.size() >= 8,
		"krockformens punkter: platt skiva %.1f mm tjock, splitterbudget 12 ger %d punkter" % [(phi - plo) * 1000.0, hc.size()])
	# nödutgångsskylten slocknar när den skjuts sönder: motorn gör en kopia av fronten med on = 0
	var esm := ShaderMaterial.new()
	esm.shader = preload("res://content/kinds/exit_sign/lit.gdshader")
	esm.set_shader_parameter("on", 1.0)
	var eb := preload("res://engine/damage/breakables.gd").new()
	var dead: Variant = eb.call("_dead_mat", esm)
	_ok(dead is ShaderMaterial and float((dead as ShaderMaterial).get_shader_parameter("on")) == 0.0 and float(esm.get_shader_parameter("on")) == 1.0,
		"nödutgångsskyltens front får en släckt kopia (on = 0), originalet lyser kvar på de andra")
	eb.free()
	var box := AABB(Vector3(-0.3, 0.0, -0.2), Vector3(0.6, 0.42, 0.4))
	var cb: float = preload("res://engine/damage/breakables.gd")._through(mats["cardboard"], box, Vector3(0.0, 0.2, -0.2), Vector3.BACK)[0]
	_ok(cb < 40.0, "en papplåda tar knappt något av kulan (%.0f J)" % cb)


func _test_car(style: Object) -> void:
	var cat := Catalog.shared()
	var manifest: Dictionary = cat.get_entry("car")
	var spec: Dictionary = manifest["params"]
	var kind: Object = cat.instance("car")
	var world := Node3D.new()
	root.add_child(world)
	var damage := preload("res://engine/damage/breakables.gd").new()
	root.add_child(damage)
	damage.setup(null, world, null)
	var footprint: Array = manifest["footprint_m"]
	var model_sizes: Array[Vector3] = []
	var entity := Layout.entity("bil", "car", 0, 0.0, 0.0, 0.0, 0.0)
	var shared: Material
	for model: String in spec["model"]["values"]:
		var look := Schema.with_defaults({"model": model, "color": [0.2, 0.4, 0.6], "plate": "KOD 123"}, spec)
		var car := SceneBuilder._make_node(kind, entity, look, style, null)
		world.add_child(car)
		var box := damage._node_box(car)
		var triangles := 0
		for part: MeshInstance3D in damage._meshes(car):
			triangles += part.mesh.get_faces().size() / 3
		_ok(box.size.x >= 1.55 and box.size.x <= float(footprint[0])
			and box.size.y >= 1.35 and box.size.y <= 2.2
			and box.size.z >= 3.5 and box.size.z <= float(footprint[1])
			and absf(box.position.y) < 0.005 and triangles > 1000 and triangles < 11500,
			"car/%s ryms inom fotavtrycket, står på marken och har %d trianglar (%s)" % [model, triangles, str(box.size)])
		model_sizes.append(box.size)
		var shell := car.get_node("Kaross/Karosskal") as MeshInstance3D
		var paint := shell.mesh.surface_get_material(0)
		if shared == null:
			shared = paint
		_ok(shared == paint and (car.get_node("Kaross").find_children("*", "Label3D", false, false) as Array).any(
			func(label: Label3D) -> bool: return label.text == "KOD 123"), "car/%s delar lackmaterial och visar angiven skylt" % model)
		car.free()
	_ok(model_sizes.size() == 6 and model_sizes[3].z < model_sizes[2].z and model_sizes[5].y > model_sizes[4].y
		and model_sizes[1].y < model_sizes[0].y, "car: stadsbil, halvkombi, skåpbil, SUV, sedan och kombi har olika proportioner")

	var look := Schema.with_defaults({"dirty": true, "broken_windows": ["rear"], "broken_lights": ["rr"],
		"flat_tires": ["rr"], "doors": {"fl": 0.25}}, spec)
	var car := SceneBuilder._make_node(kind, entity, look, style, null)
	world.add_child(car)
	var duplicate := SceneBuilder._make_node(kind, entity, look, style, null)
	var shell := car.get_node("Kaross/Karosskal") as MeshInstance3D
	var other_shell := duplicate.get_node("Kaross/Karosskal") as MeshInstance3D
	var labels := car.get_node("Kaross").find_children("*", "Label3D", false, false)
	var other_labels := duplicate.get_node("Kaross").find_children("*", "Label3D", false, false)
	_ok(shell.mesh.surface_get_arrays(0) == other_shell.mesh.surface_get_arrays(0)
		and labels[0].text == other_labels[0].text, "car: samma data ger samma kaross och fiktiva registreringsnummer")
	duplicate.free()
	var loaded: Dictionary = car.get_state()
	_ok(loaded["dirty"] and loaded["flat_tires"] == ["rr"] and is_equal_approx(loaded["doors"]["fl"], 0.25)
		and car.get_node_or_null("Kaross/Ruta_rear") == null and car.get_node_or_null("Kaross/Lykta_rr") == null,
		"car: smuts, punktering, ruta, lykta och dörrläge laddas från data")
	var hinge := car.get_node("Kaross/Door_fl") as Node3D
	car.set_door("fl", 1.0, 0.2)
	(car._motion["fl"] as Tween).custom_step(0.11)
	_ok(hinge.rotation.y < -0.3 and hinge.rotation.y > -1.12, "car: dörren svänger från förra läget under animeringen")
	car.set_door("fl", 0.0, 0.2)
	(car._motion["fl"] as Tween).custom_step(0.21)
	_ok(is_zero_approx(hinge.rotation.y) and not car.set_door("okänd", 1.0), "car: dörren stängs efter avbruten animation")

	var weapon := {"penetration": 0}
	var hub: Node3D = car.get_node("Wheel_fl")
	var before := (car.coach as Node3D).rotation.z
	var wheel_hit := damage.shoot(hub.global_position + Vector3(2, 0.26, 0.06), Vector3.LEFT, weapon)
	_ok(wheel_hit.get("material") == "tyre" and wheel_hit.get("broke") == true
		and "fl" in car.get_state()["flat_tires"] and (car.coach as Node3D).rotation.z < before
		and hub.position.y < car.wheel_radius, "car: gummit punkteras och karossen sjunker mot träffen")
	var body_hit := damage.shoot(Vector3(2.0, 0.71, 0.1), Vector3.LEFT, weapon)
	_ok(body_hit.get("material") == "metal" and damage.mats["metal"]["sparks"], "car: dörrplåt registreras som metall med gnistor")

	for path: String in ["Kaross/Door_fl/Delar/Ruta_fl", "Kaross/Ruta_front", "Kaross/Lykta_fl"]:
		var part := car.get_node_or_null(path) as MeshInstance3D
		_ok(part != null, "car: träffbar del " + path)
		if part == null:
			continue
		var side_window := path.ends_with("Ruta_fl")
		var glass := "Ruta_" in path
		var part_id := "front" if path.ends_with("Ruta_front") else "fl"
		var out := Vector3.RIGHT if side_window else Vector3.BACK
		var center := part.to_global(part.get_aabb().get_center())
		var hit := damage.shoot(center + out * 2.0, -out, weapon)
		_ok(hit.get("material") == "glass" and hit.get("broke") == true
			and part_id in car.get_state()["broken_windows" if glass else "broken_lights"],
			"car: %s träffas och krossas (%s)" % [path.get_file(), hit.get("surface", "")])
		while not damage._jobs.is_empty():
			for job: Dictionary in damage._jobs:
				damage._job_done(job, true)
			damage._jobs_tick()
		var faces := part.mesh.get_faces()
		_ok(faces.size() == 3 and faces[0] == faces[1] and faces[1] == faces[2],
			"car: breakables tar bort den krossade ytan")
	damage.free()
	world.free()


func _test_nattronden_events() -> void:
	# NATTRONDEN: händelser när något går sönder (on_break): kind, near och entity måste stämma, en gång var
	var g: Node = load("res://content/games/nattronden/game.gd").new()
	g.set("data", {"on_break": [{"kind": "fuse_box", "near": [10.0, 5.0], "r": 2.0, "do": {"set": "nara"}},
		{"kind": "fuse_box", "do": {"set": "alla"}}, {"entity": "x/1", "do": {"set": "en"}}]})
	g.call("_break_events", {"kind": "plank_door", "entity": "p", "at": Vector3(10, 1, 5)})
	var f0: Dictionary = (g.get("_flags") as Dictionary).duplicate()
	g.call("_break_events", {"kind": "fuse_box", "entity": "f1", "at": Vector3(20, 1, 5)})
	var f1: Dictionary = (g.get("_flags") as Dictionary).duplicate()
	g.call("_break_events", {"kind": "fuse_box", "entity": "f2", "at": Vector3(10.5, 1, 5.5)})
	var f2: Dictionary = (g.get("_flags") as Dictionary).duplicate()
	g.call("_break_events", {"kind": "chair", "entity": "x/1", "at": Vector3(0, 0, 0)})
	var f3: Dictionary = g.get("_flags")
	_ok(f0.is_empty() and f1.has("alla") and not f1.has("nara") and f2.has("nara") and f3.has("en") and (g.get("_ev_done") as Dictionary).size() == 3,
		"NATTRONDEN on_break: rätt föremål (sort, nära en punkt, ett id) sätter sitt läge, en gång var")
	g.free()
	# rörelseklippen (ADR 0010): de klipp riggen spelar finns, med bildrutor och alla delar
	var cj := _read_json("res://content/kinds/zombie/anim/clips.json")
	var bad: Array[String] = []
	for c: String in ["idle", "walk", "jog", "scratch", "crouch", "hit_chest", "knock"]:
		var cl: Dictionary = (cj.get("clips", {}) as Dictionary).get(c, {})
		var fr: Array = cl.get("frames", [])
		if fr.size() < 5 or not (fr[0] as Dictionary).has("l_shin") or not (fr[0] as Dictionary).has("chest"):
			bad.append(c)
	_ok(bad.is_empty() and float(cj["clips"]["walk"]["speed_leg"]) > 0.5, "zombiens rörelseklipp: gång, lopp, stå, klösa, huka, träffar (%s)" % ", ".join(bad))


func _test_zombie_body() -> void:
	# zombiens kroppar (ADR 0008): varje dräkt laddas med ytor, vikter mot riggens leder och en arm som kan falla av
	var Body := preload("res://content/kinds/zombie/body_mesh.gd")
	var bad: Array[String] = []
	for o: String in ["overall", "skjorta", "randig", "kavaj", "kofta", "trana", "drakt"]:
		var b: Dictionary = Body.load_outfit(o)
		if b.is_empty():
			bad.append(o + ": laddas inte")
			continue
		var m: ArrayMesh = b["mesh"]
		var arr := m.surface_get_arrays(0)
		var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var vmax := 0
		for v in bones:
			vmax = maxi(vmax, v)
		var sum := 0.0
		for k in 4:
			sum += wts[k]
		if m.get_surface_count() < 6 or (b["order"] as Array).size() != 17 or vmax >= 17 or absf(sum - 1.0) > 0.02 or ((b["arm"] as Dictionary)["l"] as ArrayMesh).get_surface_count() == 0:
			bad.append(o)
	_ok(bad.is_empty(), "zombiens kroppar: sju modeller (män och kvinnor) med hud, kläder, skor, hår, ögonbryn och tänder, vikter mot 17 leder (käken) (%s)" % ", ".join(bad))
	var zb := WorldBuilder.build(_read_json("res://demos/skogen/worlds/skogen.json"), "0x17")
	var zst: Object = Style.make(zb["doc"], "Low", zb["ctx"].rng.value)
	var rig: Node3D = preload("res://content/kinds/zombie/kind.gd").new().call("node", {"id": "z"}, {"role": "vaktmastare"}, zst, null)
	var segs: Array = []
	_ok(rig.get_node_or_null("body_skeleton/body") != null and absf((rig.get("j")["head"] as Node3D).position.y - 0.094) < 0.02,
		"en zombie med kropp: skelett och mesh, lederna flyttade till kroppens mått")
	segs.clear()
	rig.free()


func _test_pang_banor() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/pang/demo.json"))
	var banor: Array = (d.get("game_data", {}) as Dictionary).get("banor", [])
	var vbw: Dictionary = d.get("views_by_world", {})
	var bad: Array[String] = []
	for b: Dictionary in banor:
		var w := String(b.get("world", ""))
		if not FileAccess.file_exists("res://demos/pang/worlds/" + w):
			bad.append(w + " saknas")
		var nv: int = (vbw[w] as Array).size() if vbw.has(w) else (d.get("views", []) as Array).size()
		for r: Dictionary in b.get("rooms", []):
			if int(r.get("view", -1)) < 0 or int(r.get("view", -1)) >= nv:
				bad.append("%s: rummet %s saknar vy" % [w, String(r.get("name", ""))])
	_ok(banor.size() == 10 and bad.is_empty(), "PANG2!: tio banor med världar och en vy per rum %s" % [bad])
	# inga människor i PANG2!: tavlorna bara med motiv utan människor, inga figurer
	var people: Array[String] = []
	for b: Dictionary in banor:
		var wtxt := FileAccess.get_file_as_string("res://demos/pang/worlds/" + String(b.get("world", "")))
		var wd: Dictionary = JSON.parse_string(wtxt)
		for layer: Dictionary in wd.get("layers", []):
			var br: Dictionary = (layer.get("params", {}) as Dictionary).get("by_room", {})
			for rid: String in br:
				for e: Dictionary in br[rid]:
					var kd := String(e.get("kind", ""))
					if kd == "picture" and not (int((e.get("data", {}) as Dictionary).get("subject", -1)) in [0, 3, 10, 11]):
						people.append("%s/%s tavla %s" % [b["world"], rid, str((e.get("data", {}) as Dictionary).get("subject", -1))])
					if kd in ["hunter", "soldier", "shadow_figure"]:
						people.append("%s/%s %s" % [b["world"], rid, kd])
	_ok(people.is_empty(), "PANG2!: inga människor, inte ens i tavlorna %s" % [people])
	var LL := preload("res://engine/presentation/light_life.gd")
	var ll: Object = LL.new()
	ll.set("clouds", 0.12)
	var lo := 1.0
	var hi := 0.0
	for k: int in 600:
		var f: float = ll.call("cloud_factor", float(k) * 0.5)
		lo = minf(lo, f)
		hi = maxf(hi, f)
	_ok(lo >= 0.879 and hi <= 1.0 and hi - lo > 0.08, "molnen: ljuset varierar mjukt mellan %.2f och %.2f" % [lo, hi])
	(ll as Node).free()


## FRAMRYCKNING: fienderna (soldier-kinden) har kroppen som kapslar, strålen träffar dem rätt, kläderna syns för
## skjutbanans kamera, och demots vågor har vägar med minst ett skydd.
func _test_framryckning() -> void:
	var G := preload("res://content/games/framryckning/game.gd")
	var t_hit: float = G._ray_capsule(Vector3.ZERO, Vector3(0, 0, 1), Vector3(0, -1, 5), Vector3(0, 1, 5), 0.2)
	var t_miss: float = G._ray_capsule(Vector3.ZERO, Vector3(0, 0, 1), Vector3(0.5, -1, 5), Vector3(0.5, 1, 5), 0.2)
	var t_end: float = G._ray_capsule(Vector3(0, 1.3, 0), Vector3(0, 0, 1), Vector3(0, -1, 5), Vector3(0, 1, 5), 0.2)
	_ok(absf(t_hit - 4.8) < 0.001 and t_miss == INF and t_end == INF, "strålen mot en kapsel: träff på ytan (%.3f), bom bredvid och ovanför" % t_hit)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/framryckning/demo.json"))
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/framryckning/worlds/gatan.json"))
	var st: Object = Style.make(w, "Low", 7)
	var k: Object = load("res://content/kinds/soldier/kind.gd").new()
	var rig: Node3D = k.node({"id": "f"}, {}, st, null)
	get_root().add_child(rig)
	var segs: Array = rig.call("hit_segments")
	var zones := {}
	var top := 0.0
	for sg: Array in segs:
		zones[String(sg[3])] = true
		top = maxf(top, (sg[1] as Vector3).y)
	_ok(segs.size() == 10 and zones.size() == 4 and top > 1.7 and top < 2.0, "fienden: tio kapslar (huvud, kropp, armar, ben), huvudet %.2f m upp" % top)
	# huka (bakom skydd): huvudet minst en halvmeter lägre, fötterna kvar på marken
	var foot0: float = (rig.get("j")["l_ankle"] as Node3D).global_position.y
	rig.call("set_anim", "crouch", 0.0)
	for _i: int in 4:
		rig.call("_process", 1.0)
	var top_c := 0.0
	for sg: Array in rig.call("hit_segments"):
		top_c = maxf(top_c, (sg[1] as Vector3).y)
	var foot1: float = (rig.get("j")["l_ankle"] as Node3D).global_position.y
	_ok(top_c < top - 0.5 and absf(foot1 - foot0) < 0.015, "fienden hukar: huvudet %.2f m upp (stående %.2f), foten %.2f -> %.2f m" % [top_c, top, foot0, foot1])
	# armträff: geväret lämnar händerna och ligger kvar i världen (bredvid fienden, på marken)
	var holder := Node3D.new()
	get_root().add_child(holder)
	var rig2: Node3D = k.node({"id": "f2"}, {}, st, null)
	holder.add_child(rig2)
	var had: bool = (rig2.get("j") as Dictionary).has("rifle")
	rig2.call("drop_weapon")
	var gun_free := false
	for c: Node in holder.get_children():
		gun_free = gun_free or (c != rig2 and c.name == "rifle")
	rig2.call("_process", 0.1)
	_ok(had and gun_free and not (rig2.get("j") as Dictionary).has("rifle"), "fienden tappar geväret vid armträff (riggen rör sig vidare utan det)")
	holder.free()
	rig.free()
	var CS := preload("res://engine/presentation/colorsafe.gd")
	var lv: float = CS.camera_level(Color(0.5, 0.57, 0.62))
	_ok(lv >= 80.0, "fiendens byxor syns för kameran (nivå %.0f)" % lv)
	var bad: Array[String] = []
	for wv: Dictionary in (d["game_data"] as Dictionary).get("waves", []):
		for e: Dictionary in wv.get("enemies", []):
			if (e.get("path", []) as Array).size() < 2:
				bad.append(String(wv.get("name", "")))
	_ok((d["game_data"]["waves"] as Array).size() >= 3 and bad.is_empty(), "FRAMRYCKNING: tre vågor, varje fiende har minst ett skydd %s" % [bad])
	# rörliga mål: träffen prövas mot där fienden var för age_s sedan (historiken), inte där den är nu
	var g: Object = G.new()
	var nd := Node3D.new()
	get_root().add_child(nd)
	nd.position = Vector3(2, 0, 10)
	var e := {"node": nd, "hist": [[0.0, Transform3D(Basis(), Vector3(0, 0, 10))], [1.0, Transform3D(Basis(), Vector3(2, 0, 10))]]}
	g.set("_clock", 1.0)
	var was: Vector3 = (g.call("_back", e, 0.25) as Transform3D) * nd.position
	_ok(was.distance_to(Vector3(1.5, 0, 10)) < 0.001 and (g.call("_back", e, 0.0) as Transform3D) == Transform3D.IDENTITY, "fiendens läge för 0,25 s sedan: %s" % [was])
	# kroppens form följer med bakåt: hukad (huvudet 1,1 m) för en sekund sedan, stående (1,8 m) nu
	var sa := [[Vector3(0, 1.0, 10), Vector3(0, 1.1, 10), 0.12, "head"]]
	var sb := [[Vector3(0, 1.7, 10), Vector3(0, 1.8, 10), 0.12, "head"]]
	e["hist"] = [[0.0, Transform3D(), sa], [1.0, Transform3D(), sb]]
	var then: Array = g.call("_segs_at", e, 0.25)
	var top_then: float = (then[0][1] as Vector3).y
	var top_old: float = ((g.call("_segs_at", e, 2.0) as Array)[0][1] as Vector3).y
	_ok(absf(top_then - 1.625) < 0.001 and absf(top_old - 1.1) < 0.001 and String(then[0][3]) == "head",
		"fiendens kropp för 0,25 s sedan (reser sig ur huk): huvudet %.3f m, äldst sparat %.2f m" % [top_then, top_old])
	nd.free()
	(g as Node).free()
	# spelen i katalogen (typen game): demonas game_data följer spelets manifest
	for pair: Array in [["game.framryckning", "res://demos/framryckning/demo.json"], ["game.pang", "res://demos/pang/demo.json"],
			["game.framryckning", "res://demos/genererat/tva_fiender/demo.json"], ["game.framryckning", "res://demos/krigsstigen/demo.json"], ["game.framryckning", "res://demos/genererat/sater_fiender/demo.json"], ["game.pang", "res://demos/genererat/min_lagenhet/demo.json"], ["game.ballonger", "res://demos/ballonger/demo.json"], ["game.ballonger", "res://demos/genererat/vinterballonger/demo.json"], ["game.skjutprylar", "res://demos/skjutprylar/demo.json"], ["game.skjutprylar", "res://demos/genererat/vinterburkar/demo.json"], ["game.pryljakt", "res://demos/pryljakt/demo.json"], ["game.pryljakt", "res://demos/genererat/burkjakt/demo.json"], ["game.nattronden", "res://demos/nattronden/demo.json"]]:
		var gm: Dictionary = Catalog.shared().get_entry(String(pair[0]))
		var dd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(pair[1])))
		var errs := PackedStringArray()
		Schema.validate(dd.get("game_data", {}), gm.get("params", {}), "game_data.", errs)
		_ok(not gm.is_empty() and errs.is_empty() and String(gm["_dir"]).path_join(String(gm["script"])) == String(dd["game"]), "%s i katalogen, demots game_data följer manifestet %s" % [pair[0], errs])
	# den genererade banan (text_to_game + rumsmallar): världen finns och validerar, en vy per rum, inga människor
	var gdemo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/genererat/min_lagenhet/demo.json"))
	var gw := "res://demos/genererat/min_lagenhet/worlds/" + String(gdemo.get("start_world", ""))
	var gld := WorldBuilder.load_doc(gw)
	var gerrs: Array = WorldBuilder.validate(gld[0]) if gld[0] is Dictionary else ["laddas inte"]
	_ok(gerrs.is_empty() and (gdemo["views"] as Array).size() == 3 and (gdemo["game_data"]["banor"] as Array).size() == 1, "genererad bana ur en mening: värld %s, %d vyer %s" % [gw.get_file(), (gdemo["views"] as Array).size(), gerrs])
	var bad_gd := PackedStringArray()
	Schema.validate({"waves": [{"name": "x", "enemies": [{"delay": 1.0}]}], "lives": 0}, Catalog.shared().get_entry("game.framryckning").get("params", {}), "game_data.", bad_gd)
	_ok(bad_gd.size() == 2, "fel game_data fångas (väg saknas, liv under 1): %s" % [bad_gd])


func _test_skjutprylar() -> void:
	var G := preload("res://content/games/skjutprylar/game.gd")
	var demo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/skjutprylar/demo.json"))
	var gd: Dictionary = demo["game_data"]
	var g: Object = G.new()
	g.call("setup", null, null, gd)
	var st: Dictionary = g.get("station")
	_ok(String(g.get("phase")) == "intro" and int(st[1]) != int(st[2]), "SKJUTPRYLAR: börjar med SPELARE 1, spelarna vid var sin station (%d, %d)" % [int(st[1]), int(st[2])])
	var ids1: Array = (gd["stations"] as Array)[int(st[1])]["targets"]
	var ids2: Array = (gd["stations"] as Array)[int(st[2])]["targets"]
	var fire := func(eid: String) -> void:
		g.set("phase", "live")
		g.call("shot", {"entity": eid, "kind": "x"})
	# fem träffar i följd: poängen, svitbonus 0+25+50+75+100 och 5/5 +500
	for k: int in 5:
		fire.call(String(ids1[k]))
	g.call("_finish_player")
	var sc: Dictionary = g.get("score")
	_ok(int(sc[1]) == 225 + 125 + 175 + 300 + 250 + 250 + 500 and int((g.get("best") as Dictionary)[1]) == 5, "fem av fem: målens poäng, svitbonus och +500 (%d)" % int(sc[1]))
	# spelare 2: ett redan fallet mål och den förstas station räknas inte, en miss bryter sviten
	g.call("_start_player", 2)
	fire.call(String(ids2[6]))
	fire.call(String(ids2[6]))
	fire.call(String(ids1[0]))
	fire.call("")
	fire.call(String(ids2[5]))
	_ok(int(sc[2]) == 275 + 100 and int((g.get("hits") as Dictionary)[2]) == 2 and int((g.get("shots") as Dictionary)[2]) == 5,
		"samma mål två gånger, fel station och bom ger inget; svit bara i följd (%d)" % int(sc[2]))
	g.call("_finish_player")
	g.call("_end_game")
	_ok(String(g.get("phase")) == "game_over" and String(g.get("over_title")) == "SPELARE 1 VINNER!", "slut: mest poäng vinner")
	g.set("phase", "game_over")
	g.call("click")
	_ok(String(g.get("phase")) == "game_over", "skott direkt på slutskärmen startar inte om")
	(g as Node).free()


## Text till spel (tools/text_to_game.py --selftest): meningarna i ROUTES blir rätt spel.
func _test_text_to_game() -> void:
	var out: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/text_to_game.py"), "--selftest"], out, true)
	if code == -1:
		print("  --   text_to_game: python3 saknas, hoppar över")
		return
	var text := "".join(out)
	_ok(code == 0 and text.contains("TEXT_TO_GAME 0 fel"), "text till spel: meningarna blir rätt spel %s" % [text.strip_edges().get_slice("\n", text.strip_edges().get_slice_count("\n") - 1)])
	# krigsstigen: fienderna går rakt mellan stoppen, så ingen sträcka får gå genom en bil, bänk eller vedlår
	out.clear()
	code = OS.execute("python3", [ProjectSettings.globalize_path("res://demos/krigsstigen/tools/mk_krigsstigen.py"), "--check"], out, true)
	text = "".join(out)
	_ok(code == 0 and text.contains("KRIGSSTIGEN_CHECK 0 fel"), "krigsstigen: ingen fiende går genom ett skydd %s" % [text.strip_edges().get_slice("\n", text.strip_edges().get_slice_count("\n") - 1)])


func _test_pryljakt() -> void:
	var G := preload("res://content/games/pryljakt/game.gd")
	var demo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/pryljakt/demo.json"))
	var gd: Dictionary = demo["game_data"]
	var g: Object = G.new()
	g.call("setup", null, null, gd)
	var ts: Array = gd["targets"]
	var ids: Array = (gd["stations"] as Array)[int((g.get("station") as Dictionary)[1])]["targets"]
	var pts_of := func(eid: String) -> int: return int((ts[ids.find(eid)] as Dictionary)["points"])
	_ok(String(g.get("phase")) == "intro" and not bool(g.call("can_shoot")), "PRYLJAKT: introt först, inga skott räknas då")
	g.call("step", 2.0)
	_ok(String(g.get("phase")) == "wait" and String(g.get("active")) == "" and bool(g.call("can_shoot")), "paus utan pil: skott räknas (för tidigt)")
	g.call("step", 2.5)
	var a1 := String(g.get("active"))
	_ok(String(g.get("phase")) == "live" and ids.has(a1) and is_equal_approx(float(g.get("active_s")), 5.0), "en pryl pekas ut, 5 s (%s)" % a1)
	# träff direkt: prylens poäng och full fartbonus; tiden krymper
	g.call("step", 1.0)
	g.call("shot", {"entity": a1})
	var sc: Dictionary = g.get("score")
	_ok(int(sc[1]) == int(pts_of.call(a1)) + 80 and (g.get("down") as Dictionary).has(a1) and String(g.get("phase")) == "result", "träff efter 1 av 5 s: poängen + fart 80 (%d)" % int(sc[1]))
	_ok(is_equal_approx(float(g.call("_time_for", 1)), 4.7), "tiden krymper 0,3 s per träff")
	# fel pryl: inget, den faller ändå
	g.call("step", 2.0)
	g.call("step", 2.5)
	var a2 := String(g.get("active"))
	var other := ""
	for id: Variant in ids:
		if String(id) != a2 and String(id) != a1:
			other = String(id)
			break
	g.call("shot", {"entity": other})
	_ok(int(sc[1]) == int(pts_of.call(a1)) + 80 and (g.get("down") as Dictionary).has(other) and int((g.get("hits") as Dictionary)[1]) == 1, "fel pryl: inga poäng, den faller ändå")
	# för tidigt: ingen utpekning går åt
	g.call("step", 2.0)
	var c := int((g.get("calls") as Dictionary)[1])
	g.call("shot", {"entity": ""})
	_ok(String(g.get("phase")) == "result" and int((g.get("calls") as Dictionary)[1]) == c, "skott före pilen: FÖR TIDIGT, ingen utpekning går åt")
	# för sent
	g.call("step", 2.0)
	g.call("step", 2.5)
	var a3 := String(g.get("active"))
	g.call("step", 4.8)
	_ok(String(g.get("phase")) == "live", "strax efter tiden: skott som redan small tas ännu emot")
	g.call("step", 0.5)
	_ok(a3 != "" and String(g.get("phase")) == "result" and not (g.get("down") as Dictionary).has(a3) and String(g.get("active")) == "", "tiden ute: FÖR SENT, prylen står kvar (%s)" % a3)
	# skjutbanan säger till sent: skottet bedöms vid sin verkliga tid (intercept ger åldern)
	var lag_hit := func(age: float, after: float) -> String:
		g.call("step", 2.0)
		g.call("step", 2.5)
		var a := String(g.get("active"))
		g.call("step", after)
		g.set("_shot_age", age)
		g.call("shot", {"entity": a})
		return a
	var h0 := int((g.get("hits") as Dictionary)[1])
	var a4: String = lag_hit.call(0.4, 4.9)
	_ok(int((g.get("hits") as Dictionary)[1]) == h0 + 1, "small före tiden, kom fram efter: träff (%s)" % a4)
	var c0 := int((g.get("calls") as Dictionary)[1])
	lag_hit.call(0.0, float(g.call("_time_for", 1)) + 0.2)
	_ok(int((g.get("hits") as Dictionary)[1]) == h0 + 1 and String(g.get("_center").text) == "FÖR SENT!", "small efter tiden: för sent")
	lag_hit.call(0.5, 0.2)
	_ok(String(g.get("_center").text) == "FÖR TIDIGT!" and int((g.get("calls") as Dictionary)[1]) == c0 + 1, "small innan pilen syntes: för tidigt, ingen utpekning går åt")
	# alla utpekningar gjorda: spelarens resultat, sedan spelare 2 vid sin station
	(g.get("calls") as Dictionary)[1] = int(g.call("_calls_max"))
	g.call("step", 2.0)
	_ok(String(g.get("phase")) == "player_result", "alla utpekningar: spelarens resultat")
	g.call("step", 2.5)
	_ok(int(g.get("player")) == 2 and String(g.get("phase")) == "intro" and int((g.get("calls") as Dictionary)[2]) == 0, "sedan spelare 2")
	(g as Node).free()


func _test_ballonger() -> void:
	var G := preload("res://content/games/ballonger/game.gd")
	var g: Object = G.new()
	g.call("setup", null, null, {})
	var bs: Array = g.get("balloons")
	_ok(bs.size() == 61 and String(g.get("phase")) == "intro", "POP THE BALLOON: 30 + 30 ballonger och en powerup, börjar med SPELARE 1 (%d)" % bs.size())
	# en spelplan med bara de ballonger provet behöver
	var mk := func(owner: int, x: float, y: float) -> Dictionary:
		var b: Dictionary = g.call("_make", owner, "player", "")
		b["x"] = x
		b["y"] = y
		return b
	var fresh := func(list: Array) -> void:
		g.set("balloons", list)
		g.set("phase", "live")
		g.set("turn_started", float(g.get("_clock")))
	g.set("player", 1)
	fresh.call([mk.call(1, 500.0, 400.0), mk.call(2, 900.0, 400.0)])
	var r: Dictionary = g.call("resolve_shot", 500.0, 400.0)
	var sc: Dictionary = g.get("score")
	var rem: Dictionary = g.get("remaining")
	_ok(r.get("result") == "pop" and int(sc[1]) == 200 and int(rem[1]) == 29 and String(g.get("phase")) == "result", "egen ballong: POP, 100 poäng och tidsbonus 5/s (%d), en kvar mindre" % int(sc[1]))
	fresh.call([mk.call(1, 500.0, 400.0), mk.call(2, 900.0, 400.0)])
	r = g.call("resolve_shot", 900.0, 400.0)
	_ok(r.get("result") == "wrong" and int((g.get("misses") as Dictionary)[1]) == 1, "bara motståndarens: FEL FÄRG och en miss")
	fresh.call([mk.call(1, 500.0, 400.0)])
	r = g.call("resolve_shot", 100.0, 600.0)
	_ok(r.get("result") == "miss" and int((g.get("misses") as Dictionary)[1]) == 2, "inget: MISS")
	# träffytan är ballongens form (smal nertill), plus kulhålets radie
	var e: Dictionary = mk.call(1, 500.0, 400.0)
	_ok(bool(g.call("_contains", e, 500.0, 400.0 + 24.0 * 1.15, 0.0)) and not bool(g.call("_contains", e, 500.0 + 24.0 * 1.15, 400.0, 0.0))
		and bool(g.call("_contains", e, 500.0 + 24.0, 400.0, 0.0)) and not bool(g.call("_contains", e, 500.0 + 0.8 * 24.0, 400.0 + 0.65 * 24.0, 0.0)),
		"träffytan: ballongens form (bredast 24 px, smal nertill) och kulhålet")
	# rörliga mål: prövas där ballongen var när det small
	g.set("_clock", 10.0)
	e["hist"] = [[9.0, 400.0, 400.0], [10.0, 500.0, 400.0]]
	_ok(bool(g.call("_contains", e, 450.0, 400.0, 0.5)) and not bool(g.call("_contains", e, 450.0, 400.0, 0.0)), "ballongen för 0,5 s sedan träffas, inte där den är nu")
	# tredje missen: nivån spelas klart (spelare 2 skjuter), sedan är spelet slut
	fresh.call([mk.call(1, 500.0, 400.0), mk.call(2, 900.0, 400.0)])
	g.call("resolve_shot", 10.0, 700.0)
	g.call("_after_result")
	var p2 := int(g.get("player"))
	g.set("phase", "result")
	g.call("_after_result")
	_ok(p2 == 2 and String(g.get("phase")) == "game_over" and String(g.get("over_title")) == "SPELARE 2 VINNER!", "tre missar: spelare 2 får sitt skott, sedan vinner hen (%s)" % String(g.get("over_title")))
	# tiden ute ger en miss
	g.call("reset_game")
	fresh.call([mk.call(1, 500.0, 400.0)])
	g.set("turn_started", float(g.get("_clock")) - 21.0)
	g.call("step", 0.016)
	_ok(int((g.get("misses") as Dictionary)[1]) == 1 and String(g.get("phase")) == "result", "20 sekunder utan skott: TIME OUT och en miss")
	# ett skott som small före tiden men kommer fram efter: räknas; ett som small efter: TIME OUT
	g.call("reset_game")
	fresh.call([mk.call(1, 500.0, 400.0)])
	g.set("turn_started", float(g.get("_clock")) - 20.2)
	g.call("step", 0.016)
	r = g.call("resolve_shot", 500.0, 400.0, 0.4)
	var late_ok: bool = r.get("result") == "pop"
	fresh.call([mk.call(1, 500.0, 400.0)])
	g.set("turn_started", float(g.get("_clock")) - 20.3)
	r = g.call("resolve_shot", 500.0, 400.0, 0.1)
	_ok(late_ok and r.get("result") == "timeout", "sent skott: smällen före tiden räknas, efter tiden blir det TIME OUT")
	# vinnarskärmen står kvar en stund: ett skott direkt efter börjar inte om
	g.call("_end", "SPELARE 1 VINNER!", "test")
	g.call("click")
	var kept := String(g.get("phase")) == "game_over"
	g.set("_clock", float(g.get("_clock")) + 5.0)
	g.call("click")
	_ok(kept and String(g.get("phase")) == "intro", "vinnarskärmen: skott direkt efter tas inte, efter fyra sekunder börjar det om")
	# blixten: egna ballonger inom 155 bildpunkter spricker
	g.call("reset_game")
	var pw: Dictionary = g.call("_make", 0, "power", "lightning")
	pw["x"] = 300.0
	pw["y"] = 300.0
	fresh.call([pw, mk.call(1, 400.0, 300.0), mk.call(1, 700.0, 300.0), mk.call(2, 350.0, 300.0)])
	r = g.call("resolve_shot", 300.0, 300.0)
	_ok(r.get("result") == "power" and int((g.get("remaining") as Dictionary)[1]) == 29 and int((g.get("remaining") as Dictionary)[2]) == 30, "blixten: en egen inom räckhåll spricker, motståndarens får vara")
	(g as Node).free()
	var bd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/ballonger/demo.json"))
	var bw: String = FileAccess.get_file_as_string("res://demos/ballonger/worlds/parken.json")
	_ok(not bw.contains("actor.spawn") and String(bd.get("game", "")) == "res://content/games/ballonger/game.gd", "ballongparken: inga människor, spelet är game.ballonger")
	# ballongspelet ur en mening (text_to_game): världen validerar, vinter, 15 var, grön mot gul
	var vd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://demos/genererat/vinterballonger/demo.json"))
	var vld := WorldBuilder.load_doc("res://demos/genererat/vinterballonger/worlds/parken.json")
	var verrs: Array = WorldBuilder.validate(vld[0]) if vld[0] is Dictionary else ["laddas inte"]
	_ok(verrs.is_empty() and String((vld[0] as Dictionary).get("season", "")) == "winter" and int(vd["game_data"]["balloons"]) == 15 and int(vd["game_data"]["misses"]) == 5,
		"ballongspel ur en mening: snöig park, 15 var, fem missar %s" % [verrs])


func _test_host_protocol() -> void:
	var CS := preload("res://engine/presentation/colorsafe.gd")
	# samma tal som skjutbanans colorsafe.apply_array: medium lyfter svart till 48/255, ren röd får grönt
	var black := CS.apply_color(Color(0, 0, 0), "medium")
	_ok(absf(black.r - 48.0 / 255.0) < 0.002 and absf(black.g - 48.0 / 255.0) < 0.002, "färglagret lyfter svart till golvet (48)")
	var red := CS.apply_color(Color(1, 0, 0), "medium")
	var want_g := 48.0 / 255.0 + 0.6 * (0.5 * 1.0 - 48.0 / 255.0)
	_ok(absf(red.r - 1.0) < 0.002 and absf(red.g - want_g) < 0.003, "ren röd får grönt så kameran ser den")
	_ok(CS.camera_level(Color(0.94, 0.47, 0.43)) > CS.camera_level(Color(1, 0, 0)) + 20.0, "läskburkens röd syns bättre än ren röd")
	_ok(CS.apply_color(Color(0.3, 0.4, 0.5), "off") == Color(0.3, 0.4, 0.5), "off ändrar inget")
	# protokollet: HIT köas med ytans mått, FREEZE sätter längden
	var RS := preload("res://engine/player/remote_shots.gd")
	var rs: Node = RS.new()
	rs.call("handle", "HIT 380 290 760 580 s1 1")
	rs.call("handle", "FREEZE 0.8")
	var pend: Array = rs.get("_pending")
	_ok(pend.size() == 1 and is_equal_approx(float((pend[0] as Array)[2]), 760.0) and bool((pend[0] as Array)[5]) and is_equal_approx(float(rs.get("freeze_s")), 0.8),
		"värdprotokollet: HIT köas med ytans mått, FREEZE sätter frysningen")
	_ok(is_zero_approx(float((pend[0] as Array)[6])), "en träff utan SHOT gäller spelet som det är (ålder 0)")
	# efter SHOT (fryst bild): träffen bär skottets ålder + projektorns fördröjning
	get_root().add_child(rs)
	rs.call("handle", "LAG 0.06")
	rs.call("handle", "SHOT 0 0.1")
	rs.call("handle", "HIT 100 100 760 580 s2")
	pend = rs.get("_pending")
	paused = false
	_ok(pend.size() == 2 and absf(float((pend[1] as Array)[6]) - 0.16) < 0.001, "träff efter SHOT: skottets ålder 0,1 + LAG 0,06 = %.2f s" % float((pend[1] as Array)[6]))
	# MISS (värden avgjorde att skottet inte tog något mål): spelet räknar en bom, världen skjuts inte
	var stub := GDScript.new()
	stub.source_code = "extends Node\nvar game: Object = null\nvar fired := 0\nfunc shoot_at(_s: Vector2, _q: bool = false, _a: float = 0.0) -> Dictionary:\n\tfired += 1\n\treturn {}\n"
	stub.reload()
	var fm: Node = stub.new()
	var sp: Node = preload("res://content/games/skjutprylar/game.gd").new()
	sp.call("setup", null, null, {"shots": 5, "stations": [{"view": 0, "targets": ["a"]}, {"view": 0, "targets": ["b"]}], "targets": [{"name": "A", "points": 100}]})
	sp.set("phase", "live")
	fm.set("game", sp)
	rs.set("main", fm)
	rs.call("handle", "MISS s3")
	pend = rs.get("_pending")
	rs.call("_fire", pend[2])
	_ok(int((sp.get("shots") as Dictionary)[1]) == 1 and int(fm.get("fired")) == 0 and String(sp.get("phase")) == "result",
		"värdprotokollet: MISS räknar ett skott som bom utan att världen skjuts")
	# DOT bär värdens mörkhet (graderade provhål, testShot darken); utan den helmörkt som förut
	var dctl := Control.new()
	rs.set("_dot_ctl", dctl)
	rs.call("handle", "DOT 10 10 760 580 2.4 0.25")
	rs.call("handle", "DOT 20 20 760 580")
	var dd: Array = rs.get("_dot_d")
	_ok(dd.size() == 2 and is_equal_approx(float(dd[0]), 0.25) and float(dd[1]) < 0.0, "DOT: mörkheten följer med (0,25), utan den helmörkt")
	rs.call("handle", "BLEND 0.08")
	_ok(is_equal_approx(float(rs.get("blend_s")), 0.08), "BLEND sätter frysbildens medelvärdesspann (0,08 s)")
	rs.call("handle", "DOTS CLEAR")
	_ok((rs.get("_dot_d") as Array).is_empty() and (rs.get("_dots") as Array).is_empty(), "DOTS CLEAR tömmer hål och mörkhet")
	rs.call("handle", "LEAN -0.6")
	_ok(is_equal_approx(float(rs.get("lean")), -0.6) and float(rs.get("lean_at")) > -50.0, "LEAN sparar lutningen och när den kom")
	rs.call("handle", "LEAN 7")
	_ok(is_equal_approx(float(rs.get("lean")), 1.0), "LEAN begränsas till -1..1")
	var st: Array = rs.get("_slot_t")
	var sc: Array = rs.get("_slot_cam")
	for k: int in 3:
		st.append(10.0 + 0.1 * k)
		sc.append(Transform3D(Basis.IDENTITY, Vector3(float(k), 0, 0)))
	var xf: Variant = rs.call("_cam_at", 10.12)
	_ok(xf != null and is_equal_approx((xf as Transform3D).origin.x, 1.0), "kamerans läge när skottet gick: den sparade bild som är närmast (10,1 s)")
	st.clear()
	sc.clear()
	rs.set("_dot_ctl", null)
	dctl.free()
	rs.set("main", null)
	sp.free()
	fm.free()
	rs.free()


func _test_break_helpers() -> void:
	var B := preload("res://engine/damage/breakables.gd")
	# vätska per variant: vinflaskan har vin, tallrikarna ingenting
	var vm := _read_json("res://content/kinds/home_vessel/manifest.json")
	var vb: Dictionary = vm.get("break", {})
	var wine: Dictionary = B._liquid_of(vb, 5)
	_ok(not wine.is_empty() and float((wine["color"] as Array)[0]) > float((wine["color"] as Array)[1]) * 3.0 and B._liquid_of(vb, 7).is_empty(),
		"vinflaskan rinner ut rött, tallrikarna har inget i sig")
	var rb: Dictionary = (_read_json("res://content/kinds/radiator/manifest.json") as Dictionary).get("break", {})
	_ok(bool(B._liquid_of(rb, 0).get("jet", false)), "elementet sprutar (vatten under tryck)")
	# det som sitter fast på något som faller följer med (muggens öra), det som står bredvid gör det inte
	var mug := AABB(Vector3(0, 0, 0), Vector3(0.08, 0.1, 0.08))
	var handle := AABB(Vector3(0.078, 0.02, 0.03), Vector3(0.012, 0.06, 0.02))
	var neighbour := AABB(Vector3(0.2, 0, 0), Vector3(0.08, 0.1, 0.08))
	var fell: Array[AABB] = [mug]
	_ok(B._attached_to(handle, fell) and not B._attached_to(neighbour, fell), "muggens öra följer med muggen, grannen står kvar")
	var a: ArrayMesh = B._puddle_mesh(42)
	var b: ArrayMesh = B._puddle_mesh(42)
	var av: PackedVector3Array = a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bv: PackedVector3Array = b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_ok(av == bv and av.size() > 30, "en pöl ser likadan ut varje gång (deterministisk)")


func _test_ricochet_rule() -> void:
	# PANG!:s studsregel (spelet, inte motorn): flackt mot metall studsar oftast, brant nästan aldrig, tyg aldrig
	var G: GDScript = load("res://content/games/pang/game.gd")
	var g: Object = G.new()
	g.set("per_room", 5)
	g.set("rooms", [{}, {}, {}, {}, {}])
	var nrm := Vector3.UP
	var flat := Vector3(cos(deg_to_rad(8.0)), -sin(deg_to_rad(8.0)), 0.0)
	var steep := Vector3(cos(deg_to_rad(80.0)), -sin(deg_to_rad(80.0)), 0.0)
	var n_flat := 0
	var n_steep := 0
	var n_soft := 0
	var leaves := true
	for i: int in 200:
		var base := {"material": "metal", "normal": nrm, "kind": "home_x", "depth": 0, "left": 0.0, "broke": false}
		var a: Dictionary = base.duplicate()
		a["shot"] = 10000 + i
		a["dir"] = flat
		var r: Dictionary = g.call("_deflect", a)
		if not r.is_empty():
			n_flat += 1
			leaves = leaves and (r["dir"] as Vector3).dot(nrm) > 0.0
		var b: Dictionary = base.duplicate()
		b["shot"] = 20000 + i
		b["dir"] = steep
		if not (g.call("_deflect", b) as Dictionary).is_empty():
			n_steep += 1
		var c: Dictionary = base.duplicate()
		c["shot"] = 30000 + i
		c["dir"] = flat
		c["material"] = "fabric"
		if not (g.call("_deflect", c) as Dictionary).is_empty():
			n_soft += 1
	_ok(n_flat > 100 and n_flat < 200, "flackt mot metall: studsar oftast men inte alltid (%d av 200)" % n_flat)
	_ok(n_steep < 12, "brant mot metall: nästan aldrig (%d av 200)" % n_steep)
	_ok(n_soft <= 2, "tyg studsar inte (utom en galen kula) (%d)" % n_soft)
	_ok(leaves, "studsen lämnar ytan")
	(g as Node).free()


func _test_fracture() -> void:
	var F := preload("res://engine/damage/fracture.gd")
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 0.1, 0.08)
	var s: Dictionary = F.from_arrays(box.get_mesh_arrays())
	var vol := 0.2 * 0.1 * 0.08
	var run := func(sd: int) -> Array:
		return F.voronoi(s, F.seeds(F.bounds(s), Vector3(0.02, 0.0, 0.04), 10, sd, 0.5, 0.4), {"mode": "solid"})
	var a: Array = run.call(7)
	var b: Array = run.call(7)
	var sum := 0.0
	var same := a.size() == b.size()
	for i: int in a.size():
		sum += float(a[i]["volume"])
		if same and not (a[i]["center"] as Vector3).is_equal_approx(b[i]["center"] as Vector3):
			same = false
	_ok(a.size() >= 6 and same, "en låda delas i bitar, likadant varje gång (%d bitar)" % a.size())
	_ok(absf(sum - vol) < vol * 0.03, "bitarnas volym är lådans (%.6f mot %.6f)" % [sum, vol])
	var panes: Array = F.pane(Vector2(0.5, 0.4), 0.004, Vector2(0.1, 0.05), 3, 0.8, Color(0.9, 0.95, 0.95, 0.2), Color(0.5, 0.7, 0.6))
	var area := 0.0
	for p: Dictionary in panes:
		area += float(p.get("area", 0.0))
	_ok(panes.size() > 20 and (area == 0.0 or absf(area - 0.2) < 0.01), "en glasruta spricker i många skärvor kring träffen (%d)" % panes.size())
	var mats := _read_json("res://engine/damage/break_materials.json")
	var mm: Dictionary = mats.get("materials", {})
	var al: Dictionary = mats.get("aliases", {})
	var bad: Array = []
	for k: String in al:
		if not mm.has(String(al[k])):
			bad.append(k)
	for d: String in ["home_tv", "home_vessel", "home_lamp", "home_shelf", "home_sofa"]:
		var man := _read_json("res://content/kinds/%s/manifest.json" % d)
		var brk: Dictionary = man.get("break", {})
		if brk.is_empty() or not mm.has(String(al.get(String(brk.get("material", "")), brk.get("material", "")))):
			bad.append(d)
	_ok(bad.is_empty(), "brottmaterialens alias och kindernas break-block pekar på kända material %s" % str(bad))


func _bad(base: Dictionary, mutate: Callable, what: String) -> void:
	var r: Dictionary = base.duplicate(true)
	mutate.call(r)
	var errs := WorldBuilder.validate(r)
	_ok(not errs.is_empty(), "avvisar %s %s" % [what, str(errs)])


func _ids_unique(lay: Dictionary) -> bool:
	var seen := {}
	for e in lay["entities"]:
		if seen.has(e["id"]):
			return false
		seen[e["id"]] = true
	return true


func _ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  ok   ", what)
	else:
		failed += 1
		print("  FEL  ", what)


func _read_json(path: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	return j.data


class FakeAudio:
	extends RefCounted
	var played: Array = []

	func play(sid: String, _where: Variant = "near", _db: float = -6.0) -> void:
		played.append(sid)


## Alla filer under dir (rekursivt) med en av ändelserna.
func _files(dir: String, exts: Array) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for sub in d.get_directories():
		out += _files(dir.path_join(sub), exts)
	for f in d.get_files():
		if f.get_extension() in exts:
			out.append(dir.path_join(f))
	return out
