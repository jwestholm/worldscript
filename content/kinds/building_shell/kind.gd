extends RefCounted
## Byggnadsskal ur building.plan: väggar med öppningar, golv, innertak (platt, valv, undertak),
## fönster (karm, spröjs, glas, galler), trappor, entrétrappa och skärmtak, tak med pannor,
## brandhål, gavel och skorstenar. Färgscheman per rumstyp i manifestet.
## Endast presentation: kollision och gångytor finns redan i ctx.structure.

const Geo = preload("res://engine/presentation/geo.gd")
const RoofProfile = preload("res://content/kinds/_shared/roof_profile.gd")
const Reflections = preload("res://engine/presentation/reflections.gd")
const Rng = preload("res://engine/core/rng.gd")
const WALL_SHADER = preload("res://content/kinds/building_shell/wall.gdshader")
const FLOOR_SHADER = preload("res://content/kinds/building_shell/floor.gdshader")
const ROOF_SHADER = preload("res://content/kinds/building_shell/roof.gdshader")
const MARBLE_SHADER = preload("res://content/kinds/building_shell/marble.gdshader")
const FLOOR_MATS := {"concrete": 0, "linoleum": 1, "wood": 2, "tile": 3, "granite": 4}
const SILL_STREAK = preload("res://content/kinds/building_shell/sill_streak.gdshader")
const Structure = preload("res://engine/world/structure.gd")
const MODES := {"paint": 0, "facade": 1, "tile": 2, "plain": 3, "brick": 4, "wallpaper": 5, "beadboard": 6, "boards": 7, "board_ceiling": 8}

var _occ_v := PackedVector3Array() # ockluderare: väggarnas mittplan och golvbjälklagen (skymmer det bakom)
var _occ_i := PackedInt32Array()
var _bst := {} # byggnadens stilval (facade_mode, roof_mat ...)
var _variety := {} # andel innerväggar som är hela ("intact") eller frilagt tegel ("brick")


## Ytor med egna attribut (färg, custom0, uv, uv2) för väggshadern och golvshadern.
class Mesher:
	var st := SurfaceTool.new()
	var n := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)

	## Fyrhörning: hörn i ordningen c, c+u, c+u+v, c+v; framsida = u x v.
	func quad(c: Vector3, u: Vector3, v: Vector3, col: Color, cu: Color, uv: Vector2, uv2: Vector2) -> void:
		var nrm := u.cross(v).normalized()
		var pts := [c, c + u, c + u + v, c + v]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(nrm)
			st.set_color(col)
			st.set_custom(0, cu)
			st.set_uv(uv)
			st.set_uv2(uv2)
			st.add_vertex(pts[i])
		n += 1

	func tri(a: Vector3, b: Vector3, c: Vector3, nrm: Vector3, col: Color, cu: Color, uv: Vector2, uv2: Vector2) -> void:
		for q in [a, c, b]:
			st.set_normal(nrm)
			st.set_color(col)
			st.set_custom(0, cu)
			st.set_uv(uv)
			st.set_uv2(uv2)
			st.add_vertex(q)
		n += 1

	func commit(mesh: ArrayMesh, mat: Material) -> void:
		if n == 0:
			return
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


func node(e: Dictionary, p: Dictionary, style: Object, ctx: Object) -> Node3D:
	_variety = p.get("wall_variety", {})
	var spec: Dictionary = ctx.structure.buildings.get(e["data"]["building"], {})
	var root := Node3D.new()
	root.name = "Building"
	if spec.is_empty():
		return root
	var O := Vector3(e["x"], e["y"], e["z"])
	_occ_v = PackedVector3Array()
	_occ_i = PackedInt32Array()
	for w0 in spec.get("windows", []):
		(w0 as Dictionary).erase("intact")
	var schemes := _colors(p["schemes"])
	var bst: Dictionary = spec.get("style", {})
	_bst = bst
	if bst.has("wall_variety"):
		_variety = bst["wall_variety"]
	var rs := Geo.stream(hash(e["id"]))
	var walls := Mesher.new()
	var floors := Mesher.new()
	var ramps := Mesher.new()
	var trim := Geo.begin()   # karmar, galler, räcken, bjälkar (vertexfärg)
	var glass := Geo.begin()
	var dark := Geo.begin()   # mörka hål (oval glugg, sotiga bjälkar)
	var stone := Geo.begin()  # trappornas marmor (nötta steg, egen shader)
	var roofm := SurfaceTool.new()
	roofm.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof_n := [0]
	var g: float = spec["g"]
	var order: Array = spec["order"]
	var floors_d: Dictionary = spec["floors"]
	var top: Dictionary = floors_d[order[-1]]
	var eave_y: float = g + float(top["y"]) + float(top["h"]) + RoofProfile.EAVE_PAD
	var facade: Dictionary = schemes.get(bst.get("facade_scheme", "exterior"), schemes["exterior"])
	var facade_decay := float(bst.get("facade_decay", 0.35))
	var zones: Array = bst.get("facade_decay_zones", [])
	var origin: Vector2 = spec["origin"]
	var roof_holes: Array = []
	for h in (spec["roof"] as Dictionary).get("holes", []):
		roof_holes.append(RoofProfile.rect(h, origin))
	var lid: String = spec["lid"]
	var room_by_id := {}
	for r in spec["rooms"]:
		room_by_id[String(r["id"]).trim_prefix(lid + "/")] = r
	# ---------- väggar ----------
	for pc in spec["pieces"]:
		_wall_piece(walls, pc, O, schemes, facade, facade_decay, zones, origin, g, eave_y, spec)
	# taklist längs fasaden på översta våningen
	for pc in spec["pieces"]:
		if pc["kind"] != "wall" or (pc["scheme_a"] != "exterior" and pc["scheme_b"] != "exterior"):
			continue
		if absf(float(pc["y1"]) - eave_y) > 0.05:
			continue
		var outv := _out_dir(pc)
		var a: Vector2 = pc["a"]
		var b: Vector2 = pc["b"]
		var mid := (a + b) * 0.5 + outv * (float(pc["t"]) * 0.5 + 0.12)
		var half := (b - a).length() * 0.5 + 0.25
		var dirv := (b - a).normalized()
		var bs := Basis(Vector3(dirv.x, 0, dirv.y), Vector3.UP, Vector3(outv.x, 0, outv.y))
		Geo.box(trim, Vector3(mid.x, eave_y - 0.12, mid.y) - O, Vector3(half, 0.14, 0.14), (facade["upper"] as Color).darkened(0.08), bs)
		Geo.box(trim, Vector3(mid.x, eave_y - 0.4, mid.y) - O + Vector3(outv.x, 0, outv.y) * -0.05, Vector3(half, 0.05, 0.08), (facade["upper"] as Color).darkened(0.15), bs)
	# ---------- golv och innertak ----------
	for r in spec["rooms"]:
		var sc: Dictionary = schemes.get(r["scheme"], schemes.get(r["type"], schemes["room"]))
		var rect: Rect2 = r["rect"]
		var y: float = r["y"]
		var h: float = r["h"]
		var fid: String = r["floor"]
		var fholes: Array = []
		var choles: Array = []
		for s in spec["stairs"]:
			if s["to"] == fid:
				if s.has("winders"):
					fholes.append_array(s["holes"])
				else:
					fholes.append(s["rect"])
			if s["from"] == fid:
				if s.has("winders"):
					choles.append_array(s["holes"])
				else:
					choles.append(s["rect"])
		# Takhål skär det yttre taket och vindsbjälklaget. Rummets snedtak
		# kläs sammanhängande under dem. Trappöppningar går genom båda skikten.
		# ett öppet rum (ljusschakt) på våningen ovanför tar bort taket här under sig
		for ro: Dictionary in spec["rooms"]:
			if bool(ro.get("open", false)) and absf(float(ro["y"]) - (y + h)) < 0.6 and (ro["rect"] as Rect2).intersects(rect):
				choles.append((ro["rect"] as Rect2).intersection(rect))
		var attic_holes: Array = choles + roof_holes if fid == order[-1] else choles
		if not r.has("slope"):
			choles = attic_holes
		var fm: String = r["floor_mat"] if r["floor_mat"] != "" else String(sc.get("floor", "concrete"))
		r["sound_floor"] = fm # läses av ljudmotorn (fotsteg)
		var fcol: Color = (sc.get("floor_color", Color(0.5, 0.5, 0.5)) as Color).srgb_to_linear()
		# COLOR.a = 1 - fukt: ett fuktigt golv (källaren) har mer stående vatten
		fcol.a = 1.0 - clampf(float(sc.get("damp", 0.0)), 0.0, 1.0)
		var dust := clampf(float(r["decay"]) * 1.2, 0.0, 1.0)
		# custom0 = rummets rektangel i världen (x0, z0, x1, z1): golvshadern samlar smuts och flagor längs väggarna
		var rr := Color(rect.position.x, rect.position.y, rect.end.x, rect.end.y)
		for part in ([] if bool(r.get("open", false)) else _subtract(rect, fholes)):
			_hquad(floors, part, y, true, fcol, rr, Vector2(y, y + h), Vector2(FLOOR_MATS.get(fm, 0), dust), O)
			# bjälklaget skymmer våningen under (lite in från kanterna, så att det aldrig skymmer något som syns)
			var pr: Rect2 = (part as Rect2).grow(-0.05)
			if pr.size.x > 0.2 and pr.size.y > 0.2:
				_occ_quad(Vector3(pr.position.x, y - 0.06, pr.position.y) - O, Vector3(pr.size.x, 0, 0), Vector3(0, 0, pr.size.y))
		var ccol: Color = (sc.get("ceiling", Color(0.8, 0.79, 0.74)) as Color).srgb_to_linear()
		ccol.a = clampf(float(r["decay"]) * 0.9, 0.0, 1.0)
		var cu := Color(ccol.r, ccol.g, ccol.b, -100.0)
		var soot := 1.0 if r.get("burnt", false) else 0.0
		var ceil_kind: String = r["ceiling"]
		# ceiling "none": öppet upp mot himlen (parkeringshusets takdäck), inget tak och inget vindsbjälklag
		var ceil_parts: Array = [] if r.has("slope") or ceil_kind == "none" else _subtract(rect, choles)
		var ceiling_at := _ceiling_fn(ceil_kind, rect, y + h)
		if r.has("slope"):
			var slope: Dictionary = r["slope"]
			ceiling_at = func(x: float, z: float) -> float: return Structure.slope_height(slope, Vector2(x, z))
			var board_mode := 9.0 if slope["ridge_x"] else float(MODES["board_ceiling"])
			_sloped_panels(walls, rect, slope, choles, ccol, cu, Vector2(y, y + h), Vector2(board_mode, soot), O)
		elif ceil_kind == "vault":
			for part: Rect2 in ceil_parts:
				_vault(walls, part, y + h, ccol, cu, Vector2(y, y + h), Vector2(MODES["plain"], soot), O)
		else:
			var cmode := float(MODES["board_ceiling"]) if String(sc.get("ceiling_mode", "")) == "boards" else float(MODES["plain"])
			for part: Rect2 in ceil_parts:
				_hquad(walls, part, y + h, false, ccol, cu, Vector2(y, y + h), Vector2(cmode, soot), O)
			if ceil_kind == "dropped":
				_dropped(trim, dark, rect, y + h - 0.5, choles, rs, O, bool(r.get("loose_tiles", false)))
		# Samma takhöjd för kamera, inredning och händelser även efter scenbygget.
		ctx.structure.ceilings["%s:%s" % [e["data"]["building"], r["id"]]] = {"rect": rect, "y0": y, "y1": y + h, "at": ceiling_at}
		# vindsbjälklag ovanpå översta våningen (syns genom takhålen)
		if fid == order[-1]:
			var attic_parts := _subtract(rect, attic_holes) if r.has("slope") else ceil_parts
			for part: Rect2 in attic_parts:
				_hquad(floors, part, y + h + RoofProfile.EAVE_PAD, true, Color(0.18, 0.16, 0.14), Color(0, 0, 0, 0), Vector2(y + h, y + h + 3), Vector2(2, 1.0), O)
	# ---------- fönster ----------
	var bars_on: bool = bst.get("bars", true)
	var broken := float(bst.get("broken_glass", 0.45))
	var lights: Array = []
	var panes: Array = [] # glaset i varje fönster blir en egen spegelyta (motorns reflections)
	var room_type := {}
	var room_bars := {} # rummets "bars" (true/false) går före byggnadens: köket utan galler (zombierna klättrar in)
	var sashes: Array = [] # rum utan galler: bågarna (spröjs och bågram) är egna lösa föremål som slås in
	for r2 in spec["rooms"]:
		# rummens id har byggnadens prefix ("fasta/1_cellb0"), fönstrens inte
		var rid2 := str(r2["id"]).get_slice("/", str(r2["id"]).get_slice_count("/") - 1)
		room_type[rid2] = str(r2["type"])
		if r2.has("bars"):
			room_bars[rid2] = bool(r2["bars"])
	var shutter_share := float(bst.get("cell_shutters", 0.3))
	var streaks := Geo.begin()
	for i in spec["windows"].size():
		var wg := Geo.begin()
		var wbars: bool = room_bars.get(str((spec["windows"][i] as Dictionary).get("room", "")), bars_on)
		var sash: SurfaceTool = null
		if not wbars and room_bars.has(str((spec["windows"][i] as Dictionary).get("room", ""))):
			sash = Geo.begin()
			sashes.append([sash, i])
		_window(trim, wg, spec["windows"][i], O, wbars, broken, rs, i, sash)
		if bst.get("sill_streaks", true):
			_sill_streak(streaks, spec["windows"][i], O, wbars, rs)
		# fönsterluckor på insidan: borttagna i de flesta rum, kvar i en del celler (Läkartidningen 1999)
		var wd: Dictionary = spec["windows"][i]
		if String(room_type.get(str(wd.get("room", "")), "")) in ["cell", "isolation"] and rs.rng(0.0, 1.0) < shutter_share:
			_shutters(trim, wd, O, rs)
		panes.append([wg, spec["windows"][i]])
		lights.append(spec["windows"][i])
	# ---------- trappor och ramper ----------
	for s in spec["stairs"]:
		if s.get("type") == "ramp":
			var lane: Dictionary = s["lanes"][0]
			_ramp_prism(ramps, lane, lane["rect"], -float(lane["thickness"]), 0.0, O)
			for edge: Rect2 in s["edges"]:
				_ramp_prism(ramps, lane, edge, 0.0, s["edge_height"], O)
		else:
			_stairs(trim, stone, walls, schemes, s, O, origin, rs)
	for stp in spec.get("steps", []):
		_entrance(trim, stone, roofm, roof_n, stp, O, g, facade, rs, glass)
	# ---------- tak ----------
	var roof: Dictionary = spec["roof"]
	var tile_col := Color(0.42, 0.16, 0.10)
	if roof.has("color"):
		tile_col = Color(roof["color"][0], roof["color"][1], roof["color"][2])
	for blk in roof.get("blocks", []):
		var inner := RoofProfile.rect(blk["rect"], origin)
		var rr := inner.grow(RoofProfile.OVERHANG)
		var ridge := String(blk.get("ridge", "")) # "x" eller "z": sadeltak med nocken längs axeln; tomt = valmat
		# lift: frontespis, fasaden fortsätter upp genom takfoten så här högt innan gaveln börjar
		var lift := float(blk.get("lift", 0.0))
		_hip_roof(roofm, roof_n, trim, dark, rr, eave_y + lift, float(blk.get("pitch", 0.85)), roof_holes, tile_col, rs, O, ridge)
		if ridge != "":
			_gable_ends(walls, inner, rr, eave_y + lift, float(blk.get("pitch", 0.85)), ridge, facade, O, blk.get("ends", ["-", "+"]))
			if lift > 0.0 and ridge == "z":
				_lift_wall(walls, trim, glass, inner, eave_y, lift, float(blk.get("main_pitch", 0.78)), facade, O, blk.get("ends", ["-", "+"]), blk.get("window", [1.6, 1.25]))
	for gb in roof.get("gables", []):
		_gable(walls, dark, gb, O, origin, eave_y, facade, rs)
	for ch in roof.get("chimneys", []):
		var cx := float(ch[0]) + origin.x
		var cz := float(ch[1]) + origin.y
		var chh := float(ch[4])
		var chc := Color(0.50, 0.24, 0.16)
		if roof.has("chimney_color"):
			var cca: Array = roof["chimney_color"]
			chc = Color(float(cca[0]), float(cca[1]), float(cca[2]))
		Geo.box(trim, Vector3(cx, eave_y + chh * 0.5 + 0.5, cz) - O, Vector3(float(ch[2]) * 0.5, chh * 0.5 + 1.2, float(ch[3]) * 0.5), chc)
		Geo.box(trim, Vector3(cx, eave_y + chh + 1.75, cz) - O, Vector3(float(ch[2]) * 0.5 + 0.06, 0.08, float(ch[3]) * 0.5 + 0.06), chc.darkened(0.25))
	# runt huset: grusad stensockel/dropprand som täcker skarven mot terrängen
	var out_r: Rect2 = spec["outline"]
	var ty: float = spec["terrain_y"]
	var apron := float(_bst.get("apron_m", 1.8))
	if apron > 0.0:
		for part in _subtract(out_r.grow(apron), [out_r.grow(0.1)]):
			_hquad(floors, part, ty + 0.03, true, Color(0.30, 0.29, 0.27), Color(0, 0, 0, 0), Vector2(ty, ty + 3), Vector2(0, 0.7), O)
	if String(_bst.get("foundation", "")) == "stone":
		# gråstensgrund: huggna block i ett varv runt huset, från under marken upp till golvbjälklaget
		var fh := float(_bst.get("foundation_h", 0.55))
		var corners := [out_r.position, Vector2(out_r.end.x, out_r.position.y), out_r.end, Vector2(out_r.position.x, out_r.end.y)]
		var fs := Geo.stream(int(style.seed) * 31 + 7)
		for ci in 4:
			var a0: Vector2 = corners[ci]
			var a1: Vector2 = corners[(ci + 1) % 4]
			var dl := a0.distance_to(a1)
			var dv := (a1 - a0) / dl
			var nv := Vector2(dv.y, -dv.x)
			if nv.dot(out_r.get_center() - a0) > 0.0:
				nv = -nv
			var tpos := 0.0
			while tpos < dl:
				var bl := minf(fs.rng(0.5, 1.1), dl - tpos)
				var hh := fh + fs.rng(-0.06, 0.04)
				# utanför ytterväggens panel (väggen står mitt på konturen, foundation_out = hur långt ut stenarnas mitt ligger)
				var cc := a0 + dv * (tpos + bl * 0.5) + nv * float(_bst.get("foundation_out", 0.32))
				var gc := Color(0.5, 0.5, 0.48).darkened(fs.rng(0.0, 0.3)).lerp(Color(0.48, 0.44, 0.38), fs.rng(0.0, 0.4))
				# högerhänt bas (annars vänds boxens sidor ut och in på två av husets sidor); lite vridna, som lagda för hand
				var xa := Vector3(dv.x, 0, dv.y)
				if xa.cross(Vector3.UP).dot(Vector3(nv.x, 0, nv.y)) < 0.0:
					xa = -xa
				var bb := Basis(xa, Vector3.UP, xa.cross(Vector3.UP)).rotated(Vector3.UP, fs.rng(-0.05, 0.05))
				Geo.box(trim, Vector3(cc.x, ty + (hh - 0.4) * 0.5, cc.y) - O, Vector3(bl * 0.5 - 0.015, (hh + 0.4) * 0.5, 0.13 + fs.rng(0.0, 0.05)), gc, bb)
				tpos += bl
	# ---------- material ----------
	var mesh := ArrayMesh.new()
	walls.commit(mesh, style.cached("bshell_wall", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = WALL_SHADER
		m.set_shader_parameter("seed", float(style.seed % 97))
		return m))
	var floor_material: Material = style.cached("bshell_floor", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = FLOOR_SHADER
		return m)
	floors.commit(mesh, floor_material)
	if ramps.n > 0:
		ramps.commit(mesh, floor_material)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "concrete")
	Geo.commit(trim, mesh, style.aged_mat("bshell_trim", 0.7)) # karmar, socklar, lister: damm, fläckar, repor
	Geo.commit(dark, mesh, style.vc_mat("bshell_dark", 1.0))
	stone.generate_normals()
	Geo.commit(stone, mesh, style.cached("bshell_marble", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = MARBLE_SHADER
		m.set_shader_parameter("seed", float(style.seed % 89))
		# trähus: målade trästeg (stilens stair_paint, linjär färg)
		if String(_bst.get("stair_style", "")) == "wood":
			m.set_shader_parameter("wood", 1.0)
			var sp: Array = _bst.get("stair_paint", [0.16, 0.2, 0.24])
			m.set_shader_parameter("paint", Vector3(float(sp[0]), float(sp[1]), float(sp[2])))
		return m))
	if roof_n[0] > 0:
		roofm.index()
		roofm.commit(mesh)
		var rmat := String(roof.get("material", ""))
		mesh.surface_set_material(mesh.get_surface_count() - 1, style.cached("bshell_roof_" + rmat, func() -> ShaderMaterial:
			var m := ShaderMaterial.new()
			m.shader = ROOF_SHADER
			m.set_shader_parameter("metal", 1.0 if rmat == "metal" else 0.0)
			return m))
	Geo.commit(glass, mesh, style.cached("bshell_glass", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.6, 0.58, 0.35)
		m.roughness = 0.15
		m.metallic = 0.2
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	# ockluderare (motorns ocklusionsgallring): det som står bakom väggar och bjälklag ritas inte
	if not _occ_i.is_empty():
		var occ := ArrayOccluder3D.new()
		occ.set_arrays(_occ_v, _occ_i)
		var oi := OccluderInstance3D.new()
		oi.name = "Occluder"
		oi.occluder = occ
		root.add_child(oi)
	# smutsränderna under fönsterblecken
	var sm := ArrayMesh.new()
	streaks.commit(sm)
	if sm.get_surface_count() > 0:
		var smi := MeshInstance3D.new()
		smi.name = "SillStreaks"
		smi.mesh = sm
		var smat := ShaderMaterial.new()
		smat.shader = SILL_STREAK
		smi.material_override = smat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(smi)
	var wear := float(bst.get("glass_wear", 0.6))
	for pw in panes:
		var wm := ArrayMesh.new()
		(pw[0] as SurfaceTool).commit(wm)
		if wm.get_surface_count() == 0:
			continue
		var w: Dictionary = pw[1]
		var hz: bool = w["horizontal"]
		var outv := Vector3(0, 0, w["out"]) if hz else Vector3(w["out"], 0, 0)
		var c2: Vector2 = w["c"]
		var fc := Vector3(c2.x, (float(w["y0"]) + float(w["y1"])) * 0.5, c2.y) - O + outv * (float(w["t"]) * 0.12)
		var gmi := MeshInstance3D.new()
		gmi.mesh = wm
		Reflections.tag(gmi, fc, outv, Vector3.UP, Vector2(float(w["w"]), float(w["y1"]) - float(w["y0"])), "glass",
			{"wear": wear, "strength": float(bst.get("glass_reflect", 0.35)), "alpha": 0.3})
		root.add_child(gmi)
	for sp2 in sashes:
		var sm2 := ArrayMesh.new()
		Geo.commit(sp2[0] as SurfaceTool, sm2, style.aged_mat("bshell_trim", 0.7), "wood")
		if sm2.get_surface_count() == 0:
			continue
		# eget föremål (breakables: närmaste förälder med "entity"): kind window_sash, lösa trädelar
		var sn := Node3D.new()
		sn.name = "Sash%d" % int(sp2[1])
		sn.set_meta("entity", {"id": "%s/sash%d" % [String(e.get("id", "building")), int(sp2[1])], "kind": "window_sash",
			"variant": 0, "x": e["x"], "y": e["y"], "z": e["z"], "rot": 0.0})
		var smi2 := MeshInstance3D.new()
		smi2.mesh = sm2
		sn.add_child(smi2)
		root.add_child(sn)
	_interior_light(root, spec, O, style, eave_y, lights, bst)
	return root


static func _colors(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		var d: Dictionary = (src[k] as Dictionary).duplicate()
		for f in d:
			if typeof(d[f]) == TYPE_ARRAY and (d[f] as Array).size() == 3:
				d[f] = Color(d[f][0], d[f][1], d[f][2])
		out[k] = d
	return out


# ---------- väggbitar ----------

static func _out_dir(pc: Dictionary) -> Vector2:
	var hz: bool = pc["horizontal"]
	var sgn := -1.0 if pc["scheme_a"] == "exterior" else 1.0
	return Vector2(0, sgn) if hz else Vector2(sgn, 0)


func _side_attr(scheme_name: String, decay: float, burnt: bool, pc: Dictionary, schemes: Dictionary, facade: Dictionary,
		facade_decay: float, zones: Array, origin: Vector2, g: float, eave_y: float, along: float) -> Array:
	if scheme_name == "exterior":
		var d := facade_decay
		for zn in zones:
			if along >= float(zn[0]) + origin.x and along <= float(zn[1]) + origin.x:
				d = float(zn[2])
		var lo: Color = (facade["upper"] as Color).srgb_to_linear()
		lo.a = d
		var up: Color = (facade["upper"] as Color).srgb_to_linear()
		up.a = g - 0.05
		if String(_bst.get("facade_mode", "")) == "boards":
			# trähus: stående lockpanel i fasadens färg (COLOR.rgb), utan granitsockel
			var wc: Color = (facade["upper"] as Color).srgb_to_linear()
			wc.a = 0.0
			var wu := Color(wc.r, wc.g, wc.b, g - 5.0)
			return [wc, wu, Vector2(g - 0.6, eave_y), Vector2(MODES["boards"], 0.0)]
		return [lo, up, Vector2(g - 1.5, eave_y), Vector2(MODES["facade"], 0.4 if burnt else 0.0)]
	var sc: Dictionary = schemes.get(scheme_name, schemes["room"])
	var lo2: Color = (sc["lower"] as Color).srgb_to_linear()
	var mode: float = float(MODES.get(sc.get("mode", "paint"), 0))
	if mode == float(MODES["wallpaper"]):
		mode += clampf(float(sc.get("pattern", 0)), 0.0, 9.0) * 0.1
	# variation per vägg och sida: vissa väggar är hela (nymålade en gång), vissa har tappat putsen och visar teglet
	var mid: Vector2 = ((pc["a"] as Vector2) + (pc["b"] as Vector2)) * 0.5
	var u := float(absi(hash([snappedf(mid.x, 0.1), snappedf(mid.y, 0.1), snappedf(float(pc["fy"]), 0.1), scheme_name, decay])) % 10007) / 10007.0
	var share_intact := float(_variety.get("intact", 0.0))
	var share_brick := float(_variety.get("brick", 0.0))
	# trapphusets murade väggar är höga och syns länge i turen, och fuktiga väggar (källaren) flagnar alltid:
	# de lottas aldrig som hela (de blir annars kala)
	if u < share_intact and scheme_name != "stair" and float(sc.get("damp", 0.0)) <= 0.0:
		decay *= 0.25 # hel = nymålad en gång på 70-talet: lite flagor ändå
	elif u < share_intact + share_brick and mode == 0.0 and (pc["a"] as Vector2).distance_to(pc["b"]) > 2.2:
		mode = float(MODES["brick"])
	lo2.a = decay
	var up2: Color = (sc["upper"] as Color).srgb_to_linear()
	up2.a = float(pc["fy"]) + float(sc.get("dado", 1.4))
	# tapet: "paper" är bottnen (CUSTOM0.rgb), "lower" figuren; dado 0 = tapet hela vägen ner
	if mode >= 5.0 and mode < 6.0:
		up2 = (sc.get("paper", sc["upper"]) as Color).srgb_to_linear()
		up2.a = float(pc["fy"]) + float(sc.get("dado", 0.0))
		lo2 = (sc["lower"] as Color).srgb_to_linear()
		lo2.a = decay
		if float(sc.get("dado", 0.0)) > 0.0:
			lo2 = (sc.get("dado_color", sc["lower"]) as Color).srgb_to_linear()
			lo2.a = decay
	# UV2.y = sot (0 eller 1) + 2 * fukt i tiondelar (schemats "damp" 0..1: källarväggar som suger upp vatten)
	var damp := roundi(clampf(float(sc.get("damp", 0.0)), 0.0, 1.0) * 10.0)
	return [lo2, up2, Vector2(pc["fy"], pc["cy"]), Vector2(mode, (1.0 if burnt else 0.0) + 2.0 * float(damp))]


func _wall_piece(m: Mesher, pc: Dictionary, O: Vector3, schemes: Dictionary, facade: Dictionary, facade_decay: float,
		zones: Array, origin: Vector2, g: float, eave_y: float, _spec: Dictionary) -> void:
	var a: Vector2 = pc["a"]
	var b: Vector2 = pc["b"]
	var hz: bool = pc["horizontal"]
	var t: float = pc["t"]
	var y0: float = pc["y0"]
	var y1: float = pc["y1"]
	var along := (a.x + b.x) * 0.5 if hz else (a.y + b.y) * 0.5
	var sa := _side_attr(pc["scheme_a"], pc["decay_a"], pc["burnt"], pc, schemes, facade, facade_decay, zones, origin, g, eave_y, along)
	var sb := _side_attr(pc["scheme_b"], pc["decay_b"], pc["burnt"], pc, schemes, facade, facade_decay, zones, origin, g, eave_y, along)
	# kanter: ovan- och undersidan i puts, de lodräta ändarna (smygen i dörr- och fönsteröppningar) målade
	# som den invändiga sidan (bröstning, flagor, smuts), inte släta och ljusa
	var inner := sb if pc["scheme_a"] == "exterior" else sa
	var cap := [Color(0.78, 0.75, 0.68).srgb_to_linear(), Color(0.78, 0.75, 0.68, -100.0), inner[2], Vector2(MODES["plain"], inner[3].y)]
	cap[0].a = (inner[0] as Color).a
	var H := Vector3(0, y1 - y0, 0)
	# mittplanet som ockluderare (krympt lite, så att det aldrig skymmer något som syns i en springa)
	var e := 0.04
	if hz and absf(b.x - a.x) > 0.3 and y1 - y0 > 0.3:
		_occ_quad(Vector3(minf(a.x, b.x) + e, y0 + e, a.y) - O, Vector3(absf(b.x - a.x) - 2.0 * e, 0, 0), Vector3(0, y1 - y0 - 2.0 * e, 0))
	elif not hz and absf(b.y - a.y) > 0.3 and y1 - y0 > 0.3:
		_occ_quad(Vector3(a.x, y0 + e, minf(a.y, b.y) + e) - O, Vector3(0, 0, absf(b.y - a.y) - 2.0 * e), Vector3(0, y1 - y0 - 2.0 * e, 0))
	if hz:
		var x0 := minf(a.x, b.x)
		var x1 := maxf(a.x, b.x)
		var c := a.y
		var L := Vector3(x1 - x0, 0, 0)
		var za := c - t * 0.5
		var zb := c + t * 0.5
		m.quad(Vector3(x0, y0, za) - O, H, L, sa[0], sa[1], sa[2], sa[3])          # -z
		m.quad(Vector3(x0, y0, zb) - O, L, H, sb[0], sb[1], sb[2], sb[3])          # +z
		m.quad(Vector3(x0, y1, za) - O, Vector3(0, 0, t), L, cap[0], cap[1], cap[2], cap[3])  # topp
		m.quad(Vector3(x0, y0, za) - O, L, Vector3(0, 0, t), cap[0], cap[1], cap[2], cap[3])  # botten
		m.quad(Vector3(x0, y0, za) - O, Vector3(0, 0, t), H, inner[0], inner[1], inner[2], inner[3])  # -x
		m.quad(Vector3(x1, y0, za) - O, H, Vector3(0, 0, t), inner[0], inner[1], inner[2], inner[3])  # +x
	else:
		var z0 := minf(a.y, b.y)
		var z1 := maxf(a.y, b.y)
		var c2 := a.x
		var L2 := Vector3(0, 0, z1 - z0)
		var xa := c2 - t * 0.5
		var xb := c2 + t * 0.5
		m.quad(Vector3(xa, y0, z0) - O, L2, H, sa[0], sa[1], sa[2], sa[3])         # -x
		m.quad(Vector3(xb, y0, z0) - O, H, L2, sb[0], sb[1], sb[2], sb[3])         # +x
		m.quad(Vector3(xa, y1, z0) - O, L2, Vector3(t, 0, 0), cap[0], cap[1], cap[2], cap[3])
		m.quad(Vector3(xa, y0, z0) - O, Vector3(t, 0, 0), L2, cap[0], cap[1], cap[2], cap[3])
		m.quad(Vector3(xa, y0, z0) - O, H, Vector3(t, 0, 0), inner[0], inner[1], inner[2], inner[3])  # -z
		m.quad(Vector3(xa, y0, z1) - O, Vector3(t, 0, 0), H, inner[0], inner[1], inner[2], inner[3])  # +z


func _occ_quad(p: Vector3, u: Vector3, v: Vector3) -> void:
	var n := _occ_v.size()
	_occ_v.append_array([p, p + u, p + u + v, p + v])
	_occ_i.append_array([n, n + 1, n + 2, n, n + 2, n + 3])


## Horisontell yta: up = golv (normal +y), annars tak (normal -y).
static func _hquad(m: Mesher, r: Rect2, y: float, up: bool, col: Color, cu: Color, uv: Vector2, uv2: Vector2, O: Vector3) -> void:
	var c := Vector3(r.position.x, y, r.position.y) - O
	var ux := Vector3(r.size.x, 0, 0)
	var vz := Vector3(0, 0, r.size.y)
	if up:
		m.quad(c, vz, ux, col, cu, uv, uv2)
	else:
		m.quad(c, ux, vz, col, cu, uv, uv2)


## Rektanglarna delas vid gränsen mellan de olika takfallen och vid riktiga
## trappöppningar. På en höjdskillnad försluter en lodrät skiva hela kanten.
static func _sloped_panels(m: Mesher, r: Rect2, s: Dictionary, holes: Array, col: Color, cu: Color,
		uv: Vector2, uv2: Vector2, O: Vector3) -> void:
	var flats: Array = s.get("flat_areas", [])
	if flats.is_empty():
		for part: Rect2 in _subtract(r, holes):
			_sloped_ceiling(m, part, s, col, cu, uv, uv2, O)
		return
	var xs: Array[float] = [r.position.x, r.end.x]
	var zs: Array[float] = [r.position.y, r.end.y]
	for area: Rect2 in flats + holes:
		var cut := r.intersection(area)
		if not cut.has_area():
			continue
		for x: float in [cut.position.x, cut.end.x]:
			if x not in xs:
				xs.append(x)
		for z: float in [cut.position.y, cut.end.y]:
			if z not in zs:
				zs.append(z)
	xs.sort()
	zs.sort()
	var flat_y: float = s["flat_y"]
	for z: int in zs.size() - 1:
		for x: int in xs.size() - 1:
			var cell := Rect2(Vector2(xs[x], zs[z]), Vector2(xs[x + 1] - xs[x], zs[z + 1] - zs[z]))
			var mid := cell.get_center()
			var section := _ceiling_section(s, holes, mid)
			if section < 0:
				continue
			if section == 1:
				_hquad(m, cell, flat_y, false, col, cu, uv, uv2, O)
				_hquad(m, cell, flat_y, true, col, cu, uv, uv2, O)
			else:
				_sloped_ceiling(m, cell, s, col, cu, uv, uv2, O)
			if x + 2 < xs.size():
				var next := _ceiling_section(s, holes, Vector2((xs[x + 1] + xs[x + 2]) * 0.5, mid.y))
				if next >= 0 and section != next:
					_ceiling_joint(m, s, Vector2(cell.end.x, cell.position.y), cell.end,
						Vector3.RIGHT if next == 1 else Vector3.LEFT, col, cu, uv, uv2, O)
			if z + 2 < zs.size():
				var next := _ceiling_section(s, holes, Vector2(mid.x, (zs[z + 1] + zs[z + 2]) * 0.5))
				if next >= 0 and section != next:
					_ceiling_joint(m, s, Vector2(cell.position.x, cell.end.y), cell.end,
						Vector3.BACK if next == 1 else Vector3.FORWARD, col, cu, uv, uv2, O)


static func _ceiling_section(s: Dictionary, holes: Array, p: Vector2) -> int:
	for hole: Rect2 in holes:
		if hole.has_point(p):
			return -1
	return 1 if Structure.slope_is_flat(s, p) else 0


static func _ceiling_joint(m: Mesher, s: Dictionary, start: Vector2, finish: Vector2, normal: Vector3,
		col: Color, cu: Color, uv: Vector2, uv2: Vector2, O: Vector3) -> void:
	var a := start
	var b := finish
	var dir := b - a
	if Vector3(dir.x, 0, dir.y).cross(Vector3.UP).dot(normal) < 0.0:
		a = finish
		b = start
	# Skivan följer knävägg, takfall och plant mittparti även längs en och samma kant.
	var cuts := _slope_cuts(s, a, b)
	var flat_y: float = s["flat_y"]
	var attrs := Vector2(MODES["boards"], uv2.y)
	for i: int in cuts.size() - 1:
		var u: Vector2 = cuts[i]
		var v: Vector2 = cuts[i + 1]
		var lo_u := Structure.slope_base_height(s, u)
		var lo_v := Structure.slope_base_height(s, v)
		var p := Vector3(u.x, lo_u, u.y) - O
		var q := Vector3(v.x, lo_v, v.y) - O
		var high_p := Vector3(u.x, flat_y, u.y) - O
		var high_q := Vector3(v.x, flat_y, v.y) - O
		if flat_y - lo_v > 0.0001:
			m.tri(p, q, high_q, normal, col, cu, uv, attrs)
			m.tri(p, high_q, q, -normal, col, cu, uv, attrs)
		if flat_y - lo_u > 0.0001:
			m.tri(p, high_q, high_p, normal, col, cu, uv, attrs)
			m.tri(p, high_p, high_q, -normal, col, cu, uv, attrs)


## Brytpunkter för den ordinarie profilen längs ett takfält eller en lodrät skiva.
static func _slope_cuts(s: Dictionary, a: Vector2, b: Vector2) -> Array[Vector2]:
	var along_x: bool = s["ridge_x"]
	var first := a.y if along_x else a.x
	var last := b.y if along_x else b.x
	var lo: float = s["lo"]
	var hi: float = s["hi"]
	var run: float = s["run"]
	var fractions: Array[float] = [0.0, 1.0]
	if absf(first - last) > 0.0001:
		for level: float in [lo, lo + run, hi - run, hi]:
			var t := (level - first) / (last - first)
			if t > 0.00001 and t < 0.99999 and t not in fractions:
				fractions.append(t)
	fractions.sort()
	var points: Array[Vector2] = []
	for t: float in fractions:
		points.append(a.lerp(b, t))
	return points


static func _sloped_ceiling(m: Mesher, r: Rect2, s: Dictionary, col: Color, cu: Color, uv: Vector2, uv2: Vector2, O: Vector3) -> void:
	var along_x: bool = s["ridge_x"]
	var b := Vector2(r.position.x, r.end.y) if along_x else Vector2(r.end.x, r.position.y)
	var cuts := _slope_cuts(s, r.position, b)
	for i: int in cuts.size() - 1:
		var a: Vector2 = cuts[i]
		var end: Vector2 = cuts[i + 1]
		var c := Vector3(a.x, Structure.slope_base_height(s, a), a.y) - O
		var across := Vector3(end.x, Structure.slope_base_height(s, end), end.y) - O - c
		var lengthwise := Vector3(r.size.x, 0, 0) if along_x else Vector3(0, 0, r.size.y)
		var u := lengthwise if along_x else across
		var v := across if along_x else lengthwise
		# Brädorna syns från vinden och fångar regn när yttertaket har hål.
		m.quad(c, u, v, col, cu, uv, uv2)
		m.quad(c, v, u, col, cu, uv, uv2)


## Tunnvalv över korridoren (tvärs den korta sidan).
## Takytans höjd i rummet som funktion av (x, z): samma form som _vault och _dropped ritar.
static func _ceiling_fn(kind: String, r: Rect2, top_y: float) -> Callable:
	if kind == "vault":
		var along_x := r.size.x >= r.size.y
		var span := r.size.y if along_x else r.size.x
		var rise := minf(0.45, span * 0.18)
		return func(x: float, z: float) -> float:
			var t := clampf(((z - r.position.y) if along_x else (x - r.position.x)) / span, 0.0, 1.0)
			# valvet ritas i 8 raka bitar: följ dem, inte den släta kurvan (annars hamnar man bakom ytan)
			var ti := floorf(t * 8.0)
			var t0 := ti / 8.0
			var t1 := minf(ti + 1.0, 8.0) / 8.0
			var h0 := top_y - rise + rise * sin(PI * t0)
			var h1 := top_y - rise + rise * sin(PI * t1)
			return lerpf(h0, h1, (t - t0) * 8.0)
	if kind == "dropped":
		return func(_x: float, _z: float) -> float: return top_y - 0.5
	return func(_x: float, _z: float) -> float: return top_y


static func _vault(m: Mesher, r: Rect2, top_y: float, col: Color, cu: Color, uv: Vector2, uv2: Vector2, O: Vector3) -> void:
	var along_x := r.size.x >= r.size.y
	var span := r.size.y if along_x else r.size.x
	var rise := minf(0.45, span * 0.18)
	var seg := 8
	for i in seg:
		var t0 := float(i) / seg
		var t1 := float(i + 1) / seg
		var h0 := top_y - rise + rise * sin(PI * t0)
		var h1 := top_y - rise + rise * sin(PI * t1)
		if along_x:
			var za := r.position.y + span * t0
			var zb := r.position.y + span * t1
			var p0 := Vector3(r.position.x, h0, za) - O
			var p1 := Vector3(r.position.x, h1, zb) - O
			m.quad(p0, Vector3(r.size.x, 0, 0), p1 - p0, col, cu, uv, uv2)
		else:
			var xa := r.position.x + span * t0
			var xb := r.position.x + span * t1
			var q0 := Vector3(xa, h0, r.position.y) - O
			var q1 := Vector3(xb, h1, r.position.y) - O
			m.quad(q0, q1 - q0, Vector3(0, 0, r.size.y), col, cu, uv, uv2)
	# valvets anfang: smal list längs väggarna
	if along_x:
		m.quad(Vector3(r.position.x, top_y - rise, r.position.y) - O, Vector3(r.size.x, 0, 0), Vector3(0, 0, 0.02), col, cu, uv, uv2)


## Undertak (60-talsrenovering): plattor i raster, några saknas eller hänger snett.
## loose: de snedhängande plattorna ritas inte (rummet "loose_tiles": de läggs in som egna ceiling_tile, som rasar
## när de skjuts); hålen efter dem blir kvar.
static func _dropped(trim: SurfaceTool, dark: SurfaceTool, r: Rect2, y: float, holes: Array, rs: Rng.Stream, O: Vector3, loose: bool = false) -> void:
	var s := 0.6
	var nx := int(r.size.x / s)
	var nz := int(r.size.y / s)
	for ix in nx:
		for iz in nz:
			var cx := r.position.x + (ix + 0.5) * r.size.x / nx
			var cz := r.position.y + (iz + 0.5) * r.size.y / nz
			var skip := false
			for h in holes:
				if (h as Rect2).has_point(Vector2(cx, cz)):
					skip = true
			if skip:
				continue
			var k := rs.rng(0.0, 1.0)
			if k < 0.16:
				continue
			var tilt := Basis()
			var yy := y
			if k < 0.22:
				var a := rs.rng(0.3, 0.9)
				if loose:
					continue
				tilt = Basis(Vector3(1, 0, 0), a)
				yy -= 0.25
			var shade := Color(0.72, 0.70, 0.64).darkened(rs.rng(0.0, 0.3))
			Geo.box(trim, Vector3(cx, yy, cz) - O, Vector3(r.size.x / nx * 0.49, 0.008, r.size.y / nz * 0.49), shade, tilt)
	# skenor
	for ix in nx + 1:
		var x := r.position.x + ix * r.size.x / nx
		Geo.box(trim, Vector3(x, y - 0.01, r.get_center().y) - O, Vector3(0.012, 0.012, r.size.y * 0.5), Color(0.6, 0.6, 0.58))


# ---------- fönster ----------

func _window(trim: SurfaceTool, glass: SurfaceTool, w: Dictionary, O: Vector3, bars_on: bool, broken: float, rs: Rng.Stream, _i: int, sash: SurfaceTool = null) -> void:
	var c2: Vector2 = w["c"]
	var hz: bool = w["horizontal"]
	var ww: float = w["w"]
	var y0: float = w["y0"]
	var y1: float = w["y1"]
	var t: float = w["t"]
	var outv := Vector3(0, 0, w["out"]) if hz else Vector3(w["out"], 0, 0)
	var along := Vector3(1, 0, 0) if hz else Vector3(0, 0, 1)
	var bs := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	var c := Vector3(c2.x, (y0 + y1) * 0.5, c2.y) - O
	var hw := ww * 0.5
	var hh := (y1 - y0) * 0.5
	var frame := Color(0.82, 0.82, 0.78)
	if _bst.has("sash_color"):
		var sc0: Array = _bst["sash_color"]
		frame = Color(float(sc0[0]), float(sc0[1]), float(sc0[2]))
	var fc := c + outv * (t * 0.12)
	# foder: utvändigt (vitmålat, med krön och fönsterbleck) och invändigt (t.ex. lackad furu), på väggens ytor
	for side in [["casing_out", 1.0], ["casing_in", -1.0]]:
		if not _bst.has(side[0]):
			continue
		var cc0: Array = _bst[side[0]]
		var ccol := Color(float(cc0[0]), float(cc0[1]), float(cc0[2]))
		var sd: float = side[1]
		var oc := c + outv * sd * (t * 0.5 + 0.02)
		var cw := 0.1
		Geo.box(trim, oc + along * (hw + cw * 0.5), Vector3(cw * 0.5, hh + cw, 0.022), ccol, bs)
		Geo.box(trim, oc - along * (hw + cw * 0.5), Vector3(cw * 0.5, hh + cw, 0.022), ccol, bs)
		Geo.box(trim, oc + Vector3(0, hh + cw * 0.5, 0), Vector3(hw + cw, cw * 0.5, 0.022), ccol, bs)
		if sd > 0.0:
			Geo.box(trim, oc + outv * 0.03 + Vector3(0, hh + cw + 0.04, 0), Vector3(hw + cw + 0.05, 0.035, 0.05), ccol, bs) # krön
			Geo.box(trim, oc + outv * 0.03 - Vector3(0, hh + 0.03, 0), Vector3(hw + cw * 0.5, 0.022, 0.06), Color(0.55, 0.57, 0.56), bs) # bleck
		else:
			Geo.box(trim, oc - outv * 0.05 - Vector3(0, hh + 0.03, 0), Vector3(hw + cw + 0.03, 0.022, 0.09), ccol, bs) # fönsterbänk
			Geo.box(trim, oc - Vector3(0, hh + cw * 0.5 + 0.05, 0), Vector3(hw + cw, cw * 0.5, 0.022), ccol, bs)
	# karm
	Geo.box(trim, fc + along * (hw - 0.04), Vector3(0.04, hh, 0.05), frame, bs)
	Geo.box(trim, fc - along * (hw - 0.04), Vector3(0.04, hh, 0.05), frame, bs)
	Geo.box(trim, fc + Vector3(0, hh - 0.04, 0), Vector3(hw, 0.04, 0.05), frame, bs)
	Geo.box(trim, fc - Vector3(0, hh - 0.04, 0), Vector3(hw, 0.04, 0.05), frame, bs)
	var cols := 2
	var rows := 3 if w["type"] == "normal" else 2
	if w["type"] == "high":
		cols = 1
		rows = 2
	if sash == null:
		for ci in range(1, cols):
			Geo.box(trim, fc + along * (-hw + ww * ci / cols), Vector3(0.03, hh, 0.04), frame, bs)
		for ri in range(1, rows):
			Geo.box(trim, fc + Vector3(0, -hh + (y1 - y0) * ri / rows, 0), Vector3(hw, 0.025, 0.035), frame, bs)
	else:
		# lösa bågar: varje spröjs- och bågbit en egen låda (kortare än 1,4 m: längre delar räknas som vägg) som
		# lossnar och flyger in när någon kastar sig igenom; karmen i väggen sitter kvar
		var sf := fc - outv * 0.015
		var pw0 := ww / cols
		var ph0 := (y1 - y0) / rows
		for ci in cols:
			for ri in rows:
				var pc0 := sf + along * (-hw + pw0 * (ci + 0.5)) + Vector3(0, -hh + ph0 * (ri + 0.5), 0)
				var hx := pw0 * 0.5 - 0.04
				var hy := ph0 * 0.5 - 0.04
				# rutans båge: fyra ribbor runt glaset (de delas mellan grannrutorna, men lossnar var för sig)
				# glipor (2-4 mm) mellan ribborna: annars hänger de ihop till en del och lossnar inte
				Geo.box(sash, pc0 + Vector3(0, hy + 0.02, 0), Vector3(hx + 0.037, 0.018, 0.025), frame, bs)
				Geo.box(sash, pc0 - Vector3(0, hy + 0.02, 0), Vector3(hx + 0.037, 0.018, 0.025), frame, bs)
				Geo.box(sash, pc0 + along * (hx + 0.02), Vector3(0.018, hy - 0.003, 0.025), frame, bs)
				Geo.box(sash, pc0 - along * (hx + 0.02), Vector3(0.018, hy - 0.003, 0.025), frame, bs)
	# rutor: hela, saknade eller med en vass rest
	var pw := ww / cols
	var ph := (y1 - y0) / rows
	for ci in cols:
		for ri in rows:
			var pc := fc + along * (-hw + pw * (ci + 0.5)) + Vector3(0, -hh + ph * (ri + 0.5), 0)
			var k := rs.rng(0.0, 1.0)
			if k > broken:
				Geo.quad(glass, pc, along * pw * 0.45, Vector3(0, ph * 0.45, 0), Color(0.6, 0.65, 0.62, 0.35))
				# hela rutor (världskoordinater, glasets mitt och halva storleken) för händelser på glaset
				if not w.has("intact"):
					w["intact"] = []
				(w["intact"] as Array).append([pc + O, Vector2(pw * 0.45, ph * 0.45)])
			elif k > broken * 0.5:
				# krossad: ett taggigt hål, vassa skärvor kvar i ramen
				_shards(glass, pc, along, pw * 0.45, ph * 0.45, outv, rs, rs.rng(0.25, 0.75))
			elif rs.rng(0.0, 1.0) < 0.5:
				# utslagen: bara små tänder kvar längs kanten
				_shards(glass, pc, along, pw * 0.45, ph * 0.45, outv, rs, rs.rng(0.82, 0.92))
	# galler på utsidan
	if bars_on:
		var gc := c + outv * (t * 0.5 + 0.04)
		var iron := Color(0.72, 0.72, 0.70)
		var rust := Color(0.45, 0.25, 0.14)
		var nb := maxi(3, int(ww / 0.14))
		for bi in nb + 1:
			var bx := -hw + ww * bi / nb
			Geo.box(trim, gc + along * bx, Vector3(0.011, hh + 0.05, 0.011), iron.lerp(rust, rs.rng(0.0, 0.6)), bs)
		var nh := 3 if w["type"] == "normal" else 2
		for hi in nh:
			var hy := -hh + (y1 - y0) * (hi + 0.5) / nh
			Geo.box(trim, gc + Vector3(0, hy, 0) + outv * 0.012, Vector3(hw + 0.03, 0.02, 0.006), iron.lerp(rust, rs.rng(0.2, 0.8)), bs)
	# fönsterbleck ute, bänk inne
	Geo.box(trim, c + outv * (t * 0.5 + 0.05) - Vector3(0, hh + 0.03, 0), Vector3(hw + 0.05, 0.02, 0.09), Color(0.35, 0.36, 0.36), bs)
	Geo.box(trim, c - outv * (t * 0.5 - 0.05) - Vector3(0, hh + 0.02, 0), Vector3(hw + 0.08, 0.025, 0.12), Color(0.74, 0.72, 0.66), bs)



## En krossad ruta: glas kvar mellan ramen och ett taggigt hål. Längs varje stråle från hålets mitt (förskjuten,
## så hålet ligger åt något håll) slutar glaset en slumpad bit in, varannan som en lång spets: skärvor som pekar in
## mot hålet, olika för varje ruta. hole = hur stort hålet är (0..1; nära 1 bara tänder längs kanten).
static func _shards(glass: SurfaceTool, pc: Vector3, along: Vector3, hw: float, hh: float, outv: Vector3, rs: Rng.Stream, hole: float) -> void:
	var up := Vector3.UP
	var col := Color(0.6, 0.65, 0.62, 0.4)
	var cx := rs.rng(-0.45, 0.45) * hw
	var cy := rs.rng(-0.45, 0.45) * hh
	var n := 12 + int(rs.rng(0.0, 8.0))
	var a0 := rs.rng(0.0, TAU)
	var outer: Array = []
	var inner: Array = []
	var edge: Array = [] # vilken kant strålen når: Vector2(±1, 0) eller (0, ±1)
	for i in n:
		var ang := a0 + TAU * (float(i) + rs.rng(-0.3, 0.3)) / n
		var dx := cos(ang)
		var dy := sin(ang)
		# strålen från (cx, cy) till rutans kant
		var tx := ((hw if dx > 0.0 else -hw) - cx) / dx if absf(dx) > 1e-4 else 1e9
		var ty := ((hh if dy > 0.0 else -hh) - cy) / dy if absf(dy) > 1e-4 else 1e9
		var tk := minf(tx, ty)
		edge.append(Vector2(signf(dx), 0.0) if tx < ty else Vector2(0.0, signf(dy)))
		var f := hole + rs.rng(-0.12, 0.12)
		if i % 2 == 0:
			f -= rs.rng(0.1, 0.45) * (1.0 - hole * 0.6) # spets in mot hålet
		f = clampf(f, 0.08, 0.97)
		outer.append(pc + along * (cx + dx * tk) + up * (cy + dy * tk))
		inner.append(pc + along * (cx + dx * tk * f) + up * (cy + dy * tk * f))
	for i in n:
		var j := (i + 1) % n
		Geo.tri(glass, outer[i], outer[j], inner[j], outv, col)
		Geo.tri(glass, outer[i], inner[j], inner[i], outv, col)
		# strålarna når två olika kanter: hörnet emellan är också glas
		var ei: Vector2 = edge[i]
		var ej: Vector2 = edge[j]
		if ei != ej:
			var cs := ei + ej
			if absf(cs.x) > 0.5 and absf(cs.y) > 0.5:
				Geo.tri(glass, outer[i], pc + along * (cs.x * hw) + up * (cs.y * hh), outer[j], outv, col)


## Smutsränder på fasaden under fönsterblecket: en fyrkant tätt utanför putsen, från blecket och nedåt, som
## sill_streak.gdshader ritar ränderna på (slump, gallerstänger och längd i vertexfärgen).
static func _sill_streak(st: SurfaceTool, w: Dictionary, O: Vector3, bars_on: bool, rs: Rng.Stream) -> void:
	var c2: Vector2 = w["c"]
	var hz: bool = w["horizontal"]
	var ww := float(w["w"]) + 0.1
	var t := float(w["t"])
	var outv := Vector3(0, 0, w["out"]) if hz else Vector3(w["out"], 0, 0)
	var along := Vector3(1, 0, 0) if hz else Vector3(0, 0, 1)
	var top := float(w["y0"]) - 0.06
	var ln := minf(rs.rng(0.8, 1.5), maxf(0.3, top - 0.25))
	var nb := maxi(3, int(float(w["w"]) / 0.14)) if bars_on else 0
	var col := Color(rs.rng(0.0, 1.0), float(nb) / 64.0, ln / 2.0, 1.0)
	var c := Vector3(c2.x, top, c2.y) - O + outv * (t * 0.5 + 0.006)
	var a := c - along * ww * 0.5
	var b := c + along * ww * 0.5
	var down := Vector3(0, -ln, 0)
	# framsidan mot outv: välj ordning så att ytan vänder utåt
	var flip := along.cross(Vector3.UP).dot(outv) > 0.0
	var quad := [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [b + down, Vector2(1, 1)], [a + down, Vector2(0, 1)]]
	var order := [0, 2, 1, 0, 3, 2] if not flip else [0, 1, 2, 0, 2, 3]
	for k in order:
		st.set_color(col)
		st.set_normal(outv)
		st.set_uv(quad[k][1])
		st.add_vertex(quad[k][0])


## Inre fönsterluckor av trä (två blad, gångjärn i smygens kanter): stängda (bara springor ljus), en öppen,
## båda uppslagna mot väggen, eller ett blad som hänger snett i ett gångjärn.
static func _shutters(trim: SurfaceTool, w: Dictionary, O: Vector3, rs: Object) -> void:
	var c2: Vector2 = w["c"]
	var hz: bool = w["horizontal"]
	var ww: float = w["w"]
	var y0: float = w["y0"]
	var y1: float = w["y1"]
	var t: float = w["t"]
	var outv := Vector3(0, 0, w["out"]) if hz else Vector3(w["out"], 0, 0)
	var inv := -outv
	var along := Vector3(1, 0, 0) if hz else Vector3(0, 0, 1)
	var c := Vector3(c2.x, (y0 + y1) * 0.5, c2.y) - O + inv * (t * 0.5 + 0.025)
	var hh := (y1 - y0) * 0.5 + 0.03
	var lw := ww * 0.5 + 0.02
	var paint := Color(0.5, 0.55, 0.48).lerp(Color(0.42, 0.36, 0.28), rs.rng(0.0, 0.6))
	var mode: float = rs.rng(0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var hinge: Vector3 = c + along * side * lw
		var ang := 0.0 # 0 = stängd, PI/2 = rakt ut i rummet, ~PI = mot väggen
		if mode < 0.3:
			ang = rs.rng(0.0, 0.04)
		elif mode < 0.6:
			ang = rs.rng(0.0, 0.05) if side < 0.0 else rs.rng(1.2, 2.6)
		elif mode < 0.85:
			ang = rs.rng(2.6, 3.0)
		else:
			ang = rs.rng(0.3, 1.6)
		# bladets riktning från gångjärnet: in mot fönstrets mitt (stängt), vrids ut i rummet (öppet)
		var closed: Vector3 = -along * side
		var dir: Vector3 = (closed * cos(ang) + inv * sin(ang)).normalized()
		var nrm: Vector3 = dir.cross(Vector3.UP).normalized()
		var bs := Basis(dir, Vector3.UP, nrm)
		var droop := Vector3.ZERO
		if mode >= 0.85 and side > 0.0:
			bs = bs.rotated(nrm, 0.12)
			droop = Vector3(0, -0.06, 0)
		var mid := hinge + dir * (lw * 0.5) + droop
		Geo.box(trim, mid, Vector3(lw * 0.5 - 0.005, hh, 0.012), paint.darkened(rs.rng(0.0, 0.15)), bs)
		# fyllningar (relief) på båda sidor
		for k in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				Geo.box(trim, mid + Vector3(0, k * hh * 0.5, 0) + nrm * sz * 0.014, Vector3(lw * 0.5 - 0.06, hh * 0.38, 0.003), paint.darkened(0.12), bs)
		Geo.box(trim, hinge + Vector3(0, hh * 0.6, 0), Vector3(0.012, 0.05, 0.012), Color(0.25, 0.22, 0.2))
		Geo.box(trim, hinge - Vector3(0, hh * 0.6, 0), Vector3(0.012, 0.05, 0.012), Color(0.25, 0.22, 0.2))

# ---------- trappor ----------

## Gjuten platta eller kantbalk med lodräta sidor och samma lutning som gångytan.
static func _ramp_prism(m: Mesher, lane: Dictionary, r: Rect2, bottom: float, top: float, O: Vector3) -> void:
	var y := Structure.walk_plane_height(lane, r.position.x, r.position.y)
	var dx := Vector3(r.size.x, Structure.walk_plane_height(lane, r.end.x, r.position.y) - y, 0)
	var dz := Vector3(0, Structure.walk_plane_height(lane, r.position.x, r.end.y) - y, r.size.y)
	var c := Vector3(r.position.x, y + bottom, r.position.y) - O
	var up := Vector3.UP * (top - bottom)
	var col := Color(0.55, 0.54, 0.5).srgb_to_linear()
	var bounds := Color(r.position.x, r.position.y, r.end.x, r.end.y)
	var material := Vector2(FLOOR_MATS["concrete"], 0.25)
	m.quad(c + up, dz, dx, col, bounds, Vector2.ZERO, material)
	m.quad(c, dx, dz, col, bounds, Vector2.ZERO, material)
	m.quad(c, up, dx, col, bounds, Vector2.ZERO, material)
	m.quad(c + dz, dx, up, col, bounds, Vector2.ZERO, material)
	m.quad(c, dz, up, col, bounds, Vector2.ZERO, material)
	m.quad(c + dx, up, dz, col, bounds, Vector2.ZERO, material)


func _stairs(trim: SurfaceTool, stone: SurfaceTool, walls_m: Mesher, schemes: Dictionary, s: Dictionary, O: Vector3, origin: Vector2, rs: Object) -> void:
	var concrete := Color(0.55, 0.54, 0.5)
	var wood_st := String(_bst.get("stair_style", "")) == "wood"
	var soffit := Color(0.5, 0.46, 0.38) # målad brädbeklädnad under trästegen
	for ln in s["lanes"]:
		var r: Rect2 = ln["rect"]
		var axis: String = ln["axis"]
		var ya: float = ln["y0"]
		var yb: float = ln["y1"]
		var rise := yb - ya
		var n := maxi(2, ceili(rise / 0.18))
		var along_x := axis.ends_with("x")
		var run := r.size.x if along_x else r.size.y
		var neg := axis.begins_with("-")
		var width := r.size.y if along_x else r.size.x
		# gångstråket: folk går lite åt ena sidan (ledstången, svängen), samma för hela loppet
		var lane_u: float = 0.5 + rs.rng(-0.12, 0.12)
		for i in n:
			var top := ya + rise * (i + 1) / n
			var bot := ya + rise * i / n
			var d0 := run * float(i) / n
			var d1 := run * float(i + 1) / n
			_marble_step(stone, r, along_x, neg, d0, d1, width, top, bot, lane_u, rs, O)
			# stomme under steget (syns inte, men täcker glipor mot undersidan)
			var thick := 0.2
			var cpos: Vector3
			var half: Vector3
			if along_x:
				var x0 := (r.end.x - d1) if neg else (r.position.x + d0)
				cpos = Vector3(x0 + (d1 - d0) * 0.5, bot - 0.02 - thick * 0.5, r.get_center().y)
				half = Vector3((d1 - d0) * 0.5 + 0.01, thick * 0.5, r.size.y * 0.5)
			else:
				var z0 := (r.end.y - d1) if neg else (r.position.y + d0)
				cpos = Vector3(r.get_center().x, bot - 0.02 - thick * 0.5, z0 + (d1 - d0) * 0.5)
				half = Vector3(r.size.x * 0.5, thick * 0.5, (d1 - d0) * 0.5 + 0.01)
			if not wood_st:
				Geo.box(trim, cpos - O, half, concrete.darkened(0.2))
		if wood_st:
			# trähus: undersidan är en sluttande, målad brädbeklädnad längs hela loppet (inga trappsteg under)
			var dd := Vector3(run if along_x else 0.0, rise, 0.0 if along_x else run)
			if neg:
				dd = Vector3(-dd.x, dd.y, -dd.z)
			var start := Vector3(r.end.x if (neg and along_x) else r.position.x, ya, r.end.y if (neg and not along_x) else r.position.y)
			if along_x:
				start.z = r.get_center().y
			else:
				start.x = r.get_center().x
			var slope_l := dd.length()
			var ud := dd / slope_l
			var side := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
			var nn := ud.cross(side).normalized()
			if nn.y > 0.0:
				nn = -nn
			var bs2 := Basis(ud, -nn, ud.cross(-nn))
			var mid3 := start + dd * 0.5 + nn * (0.2 / maxf(-nn.y, 0.3) * 0.5)
			Geo.box(trim, mid3 - O, Vector3(slope_l * 0.5, 0.02, width * 0.5), soffit, bs2)
	if s.has("winders"):
		for tread: Dictionary in s["winders"]:
			_winder_tread(stone, tread, O, rs.f())
	elif s.has("landings"):
		for lg in s["landings"]:
			_marble_slab(stone, lg[0], float(lg[1]), O, rs)
	else:
		var lr: Rect2 = s["landing"]
		_marble_slab(stone, lr, float(s["mid"]), O, rs)
	# mellanvägg och räcken
	for wl in s["walls"]:
		if wl.size() > 4:
			_stair_side(trim, wl, O, origin, rs)
			continue
		var a: Vector2 = (wl[0] as Vector2) + origin
		var b: Vector2 = (wl[1] as Vector2) + origin
		var ya2: float = wl[2]
		var yb2: float = wl[3]
		var mid := (a + b) * 0.5
		var half_len := a.distance_to(b) * 0.5
		var dirv := (b - a).normalized()
		var bs := Basis(Vector3(dirv.x, 0, dirv.y), Vector3.UP, Vector3(dirv.x, 0, dirv.y).cross(Vector3.UP))
		if absf(ya2 - float(s["y1"])) < 0.05:
			# räcke runt trapphålet
			if String(_bst.get("stair_style", "")) == "wood":
				# trähus: vitmålat räcke med svarvade balusterdockor (tjockare mitt på), grova stolpar i hörnen
				var wc := Color(0.86, 0.84, 0.76)
				var hh2 := (yb2 - ya2) * 0.5
				Geo.box(trim, Vector3(mid.x, yb2, mid.y) - O, Vector3(half_len + 0.04, 0.035, 0.045), wc.darkened(0.05), bs)
				Geo.box(trim, Vector3(mid.x, ya2 + 0.06, mid.y) - O, Vector3(half_len, 0.03, 0.035), wc.darkened(0.1), bs)
				var nb2 := int(half_len * 2.0 / 0.13)
				for i in nb2 + 1:
					var q := a.lerp(b, float(i) / maxf(nb2, 1))
					var qc := Vector3(q.x, ya2 + hh2, q.y) - O
					Geo.box(trim, qc, Vector3(0.016, hh2, 0.016), wc, bs)
					Geo.box(trim, qc + Vector3(0, -hh2 * 0.25, 0), Vector3(0.026, hh2 * 0.28, 0.026), wc, bs)
					Geo.box(trim, qc + Vector3(0, hh2 * 0.45, 0), Vector3(0.022, 0.03, 0.022), wc.darkened(0.08), bs)
				for q2 in [a, b]:
					Geo.box(trim, Vector3(q2.x, ya2 + hh2 + 0.06, q2.y) - O, Vector3(0.06, hh2 + 0.06, 0.06), wc, bs)
					Geo.box(trim, Vector3(q2.x, yb2 + 0.14, q2.y) - O, Vector3(0.075, 0.03, 0.075), wc.darkened(0.06), bs)
			else:
				var iron := Color(0.12, 0.12, 0.12)
				Geo.box(trim, Vector3(mid.x, yb2, mid.y) - O, Vector3(half_len, 0.03, 0.03), Color(0.3, 0.2, 0.12), bs)
				var nb := int(half_len * 2.0 / 0.14)
				for i in nb + 1:
					var p := a.lerp(b, float(i) / maxf(nb, 1))
					Geo.box(trim, Vector3(p.x, (ya2 + yb2) * 0.5, p.y) - O, Vector3(0.009, (yb2 - ya2) * 0.5, 0.009), iron)
		else:
			# murade väggar: mellanväggen och trappans sidor (även under lopp B, så man inte ser in under trappan)
			# samma väggshader som rummen (trapphusets schema): bröstning, flagnande puts, smuts
			var ext := dirv * 0.06
			var pc := {"a": a - ext, "b": b + ext, "horizontal": absf(dirv.x) > absf(dirv.y), "t": 0.14,
				"y0": ya2, "y1": yb2, "scheme_a": "stair", "scheme_b": "stair",
				"decay_a": float(s.get("decay", 0.65)), "decay_b": float(s.get("decay", 0.65)),
				"burnt": false, "fy": ya2, "cy": yb2}
			if not pc["horizontal"]:
				pc["a"] = Vector2(mid.x, minf(a.y, b.y) - 0.06)
				pc["b"] = Vector2(mid.x, maxf(a.y, b.y) + 0.06)
			else:
				pc["a"] = Vector2(minf(a.x, b.x) - 0.06, mid.y)
				pc["b"] = Vector2(maxf(a.x, b.x) + 0.06, mid.y)
			_wall_piece(walls_m, pc, O, schemes, {}, 0.0, [], origin, 0.0, 0.0, {})
			if yb2 > float(s["y1"]) + 0.1 and yb2 < float(s["y1"]) + 1.5:
				Geo.box(trim, Vector3(mid.x, yb2 + 0.02, mid.y) - O, Vector3(half_len + 0.08, 0.025, 0.1), Color(0.3, 0.2, 0.12), bs)
	# släta, sneda undersidor på loppen
	for ln2 in s["lanes"]:
		var r2: Rect2 = ln2["rect"]
		var ax: String = ln2["axis"]
		var lo_y: float = float(ln2["y0"]) - 0.24
		var hi_y: float = float(ln2["y1"]) - 0.24
		var ax_x := ax.ends_with("x")
		var runl := r2.size.x if ax_x else r2.size.y
		var ang := atan2(hi_y - lo_y, runl)
		var c := Vector3(r2.get_center().x, (lo_y + hi_y) * 0.5 - 0.06, r2.get_center().y)
		var sgn := -1.0 if ax.begins_with("-") else 1.0
		var bsl: Basis
		var hh: Vector3
		if ax_x:
			bsl = Basis(Vector3(0, 0, 1), ang * sgn)
			hh = Vector3(runl * 0.5 / cos(ang), 0.06, r2.size.y * 0.5)
		else:
			bsl = Basis(Vector3(1, 0, 0), -ang * sgn)
			hh = Vector3(r2.size.x * 0.5, 0.06, runl * 0.5 / cos(ang))
		Geo.box(trim, c - O, hh, concrete.darkened(0.15), bsl)


## Ett marmorsteg som profil: steget delas i remsor över bredden; varje remsa har ett plansteg som är
## nött ned i mitten av gångstråket (mest nära nosen), en rundad nos som nötts av, och ett sättsteg ned
## till steget under. Vertexfärg till marble.gdshader: r = nötning (polerat), g = smuts (hörn, bakkant),
## b = stegets egen ton (lagade steg är ljusare/gulare).
## Trappans öppna sida i ett trähus: "panel" = mörkbetsad panelvägg med speglar under loppet,
## "rail" = lutande ledstång med svarvade dockor (spaljén) och stolpar i ändarna, längs loppets steg.
func _stair_side(trim: SurfaceTool, wl: Array, O: Vector3, origin: Vector2, rs: Object) -> void:
	var a: Vector2 = (wl[0] as Vector2) + origin
	var b: Vector2 = (wl[1] as Vector2) + origin
	var len := a.distance_to(b)
	if len < 0.02:
		return
	var dirv := (b - a) / len
	var bs := Basis(Vector3(dirv.x, 0, dirv.y), Vector3.UP, Vector3(dirv.x, 0, dirv.y).cross(Vector3.UP))
	var wood := Color(0.2, 0.1, 0.05) # linjärt: mörkbetsad furu
	var mid := (a + b) * 0.5
	if String(wl[4]) == "panel":
		var ya: float = wl[2]
		var yb: float = wl[3]
		var hh := (yb - ya) * 0.5
		Geo.box(trim, Vector3(mid.x, ya + hh, mid.y) - O, Vector3(len * 0.5, hh, 0.03), wood, bs)
		# speglar (fyllningar) i ramverk på båda sidor, och en list överst
		var np := maxi(1, int(len / 0.55))
		for i in np:
			var c := a.lerp(b, (i + 0.5) / np)
			for sd: float in [-1.0, 1.0]:
				var nrm := Vector3(dirv.x, 0, dirv.y).cross(Vector3.UP) * sd
				Geo.box(trim, Vector3(c.x, ya + hh, c.y) + nrm * 0.034 - O, Vector3(len * 0.5 / np - 0.06, hh - 0.08, 0.006), wood.lightened(0.12 + rs.rng(0.0, 0.06)), bs)
		Geo.box(trim, Vector3(mid.x, yb + 0.02, mid.y) - O, Vector3(len * 0.5 + 0.02, 0.025, 0.05), wood.darkened(0.2), bs)
		return
	# räcket: ledstången följer stegen 0,9 m över dem
	var h0: float = wl[5]
	var h1: float = wl[6]
	var rail_c := Color(0.36, 0.22, 0.1) # ådrad, lackad
	var bal_c := Color(0.42, 0.28, 0.14)
	var r0 := Vector3(a.x, float(wl[2]), a.y)
	var r1 := Vector3(b.x, float(wl[3]), b.y)
	var along := (r1 - r0)
	var rb := Basis(along.normalized(), Vector3.UP, along.normalized().cross(Vector3.UP).normalized())
	rb.y = rb.z.cross(rb.x).normalized()
	Geo.box(trim, (r0 + r1) * 0.5 - O, Vector3(along.length() * 0.5 + 0.04, 0.03, 0.04), rail_c, rb)
	Geo.box(trim, (r0 + r1) * 0.5 - Vector3(0, 0.84, 0) - O, Vector3(along.length() * 0.5, 0.025, 0.03), rail_c.darkened(0.15), rb)
	var nb := maxi(2, int(len / 0.14))
	for i in range(1, nb):
		var t := float(i) / nb
		var q := a.lerp(b, t)
		var fy := lerpf(h0, h1, t) + 0.06
		var ty := lerpf(float(wl[2]), float(wl[3]), t)
		var hh2 := (ty - fy) * 0.5
		var qc := Vector3(q.x, fy + hh2, q.y) - O
		# svarvad docka: smal, tjockare på mitten, ring nedtill och upptill
		Geo.box(trim, qc, Vector3(0.017, hh2, 0.017), bal_c, bs)
		Geo.box(trim, qc + Vector3(0, -hh2 * 0.15, 0), Vector3(0.028, hh2 * 0.3, 0.028), bal_c, bs)
		Geo.box(trim, qc + Vector3(0, hh2 * 0.62, 0), Vector3(0.024, 0.025, 0.024), bal_c.darkened(0.1), bs)
		Geo.box(trim, qc + Vector3(0, -hh2 * 0.62, 0), Vector3(0.024, 0.025, 0.024), bal_c.darkened(0.1), bs)
	# stolpar i ändarna: grova, med knopp
	for k: Array in [[a, h0, float(wl[2])], [b, h1, float(wl[3])]]:
		var pq: Vector2 = k[0]
		var yb3: float = float(k[2]) + 0.1
		var yb0: float = float(k[1]) - 0.05
		Geo.box(trim, Vector3(pq.x, (yb0 + yb3) * 0.5, pq.y) - O, Vector3(0.055, (yb3 - yb0) * 0.5, 0.055), rail_c.lightened(0.05), bs)
		Geo.box(trim, Vector3(pq.x, yb3 + 0.04, pq.y) - O, Vector3(0.04, 0.04, 0.04), rail_c, bs)


static func _marble_step(st: SurfaceTool, r: Rect2, along_x: bool, neg: bool, d0: float, d1: float, width: float, top: float, bot: float, lane_u: float, rs: Object, O: Vector3, outdoor := false) -> void:
	var cols := maxi(8, int(width / 0.08))
	var oa := 0.5 if outdoor else 1.0 # vertexfärgens alfa: 0.5 = utomhus (lav, mossa, väder)
	var depth := d1 - d0
	var tone: float = rs.f()
	var wear_k: float = rs.rng(0.7, 1.2)
	var chip: float = rs.f()
	# profilen längs djupet: t = 0 bakkant (d1, vid sättsteget ovanför) ... 1 nosen (d0); sedan nosen runt och ned
	var prof_t: Array[float] = [0.0, 0.25, 0.5, 0.7, 0.85, 0.94, 1.0]
	var nose_r := 0.018
	var to_world := func(dist: float, u: float, y: float) -> Vector3:
		var w := (u - 0.5) * width
		if along_x:
			var x := (r.end.x - dist) if neg else (r.position.x + dist)
			return Vector3(x, y, r.get_center().y + w) - O
		var z := (r.end.y - dist) if neg else (r.position.y + dist)
		return Vector3(r.get_center().x + w, y, z) - O
	# fram = mot nosen, nedför trappan (stegen stiger med avståndet, så nosen sitter vid d0)
	var fwd := (Vector3(1, 0, 0) if neg else Vector3(-1, 0, 0)) if along_x else (Vector3(0, 0, 1) if neg else Vector3(0, 0, -1))
	var rows: Array = [] # rows[k] = [ [pos, color], ... ] per profilpunkt
	for k in cols + 1:
		var u := float(k) / cols
		# nötningen: gaussisk kring gångstråket, djupast vid nosen; kanterna mot väggarna orörda
		var g := exp(-pow((u - lane_u) / 0.26, 2.0))
		var g2 := exp(-pow((u - (1.0 - lane_u)) / 0.2, 2.0)) * 0.35 # de som går åt andra hållet
		var wv := clampf((g + g2) * wear_k, 0.0, 1.2)
		var edge := 1.0 - smoothstep(0.0, 0.12, minf(u, 1.0 - u))
		var pts: Array = []
		for t in prof_t:
			var dip := wv * 0.014 * (0.35 + 0.65 * smoothstep(0.1, 0.95, t)) * sin(PI * clampf(t * 1.02, 0.0, 1.0) * 0.5 + 0.3)
			var y := top - dip
			var dist := d1 - t * (depth - nose_r)
			pts.append([to_world.call(dist, u, y), Color(wv * smoothstep(0.05, 0.6, t), edge * 0.8 + (1.0 - t) * 0.25, tone, oa)])
		# nosen: kvartscirkel, avnött (större radie där det är slitet), ibland en kantstöt
		var nr := nose_r + wv * 0.012
		var ny0 := top - wv * 0.014 * 0.95
		var chipped := chip < 0.35 and absf(u - fposmod(chip * 7.3, 1.0)) < 0.06
		for a in 4:
			var ang := (float(a) + 1.0) / 4.0 * PI * 0.5
			var dd := d0 + nr - sin(ang) * nr
			var yy := ny0 - nr + cos(ang) * nr
			if chipped:
				dd += 0.012
				yy -= 0.008
			pts.append([to_world.call(dd, u, yy), Color(wv * (1.0 - float(a) * 0.2), 0.3, tone, oa)])
		# sättsteget ned till steget under (lite indraget under nosen)
		pts.append([to_world.call(d0 + 0.012, u, top - 0.045), Color(0.0, 0.4, tone, oa)])
		pts.append([to_world.call(d0 + 0.012, u, bot - 0.02), Color(0.0, 0.85, tone, oa)])
		rows.append(pts)
	for k in cols:
		var ra: Array = rows[k]
		var rb: Array = rows[k + 1]
		for j in ra.size() - 1:
			_quad_vc(st, ra[j], rb[j], rb[j + 1], ra[j + 1], fwd)


## Stegets topp och lodräta sättsteg, med samma material som de raka loppen.
static func _winder_tread(st: SurfaceTool, tread: Dictionary, O: Vector3, tone: float) -> void:
	var points: PackedVector2Array = tread["poly"]
	var y: float = tread["y"]
	var base: float = tread["base"]
	var col := Color(0.16, 0.12, tone, 1.0)
	var top := PackedVector3Array()
	for p: Vector2 in points:
		top.append(Vector3(p.x, y, p.y) - O)
	for i: int in range(1, top.size() - 1):
		var a := top[0]
		var b := top[i]
		var c := top[i + 1]
		var reverse := (b - a).cross(c - a).y > 0.0
		for p: Vector3 in [a, c, b] if reverse else [a, b, c]:
			st.set_color(col)
			st.set_uv(Vector2(p.x + p.z, p.y))
			st.add_vertex(p)
	var ctr := Vector3.ZERO
	for p: Vector3 in top:
		ctr += p
	ctr /= float(top.size())
	var down := Vector3.DOWN * (y - base + 0.02)
	for i: int in top.size():
		var a := top[i]
		var b := top[(i + 1) % top.size()]
		_quad_vc(st, [a, col], [b, col], [b + down, col], [a + down, col], ((a + b) * 0.5 - ctr).normalized())


## Vilplanet: en marmorplatta med lätt nötning i gångstråket och smuts i hörnen.
static func _marble_slab(st: SurfaceTool, lr: Rect2, y: float, O: Vector3, rs: Object) -> void:
	var nx := maxi(4, int(lr.size.x / 0.15))
	var nz := maxi(4, int(lr.size.y / 0.15))
	var tone: float = rs.f()
	var grid: Array = []
	for iz in nz + 1:
		var row: Array = []
		for ix in nx + 1:
			var u := float(ix) / nx
			var v := float(iz) / nz
			var c2 := Vector2(u - 0.5, v - 0.5)
			var wv := exp(-c2.length_squared() / 0.08) * 0.8
			var edge := 1.0 - smoothstep(0.0, 0.1, minf(minf(u, 1.0 - u), minf(v, 1.0 - v)))
			var p := Vector3(lr.position.x + u * lr.size.x, y - wv * 0.006, lr.position.y + v * lr.size.y) - O
			row.append([p, Color(wv, edge * 0.9, tone, 1.0)])
		grid.append(row)
	for iz in nz:
		for ix in nx:
			_quad_vc(st, grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix], Vector3(0, 0, 1))


## Fyrhörning ur fyra [punkt, färg]: a→b längs bredden, a→d längs profilen. Framsidan vänds så att den pekar
## "upp och fram" (profilens riktning vriden ett kvarts varv i planet fram/upp; fram = f). Normalerna räknas
## sedan av generate_normals.
static func _quad_vc(st: SurfaceTool, a: Array, b: Array, c: Array, d: Array, f: Vector3) -> void:
	var pa: Vector3 = a[0]
	var pb: Vector3 = b[0]
	var pd: Vector3 = d[0]
	var t := pd - pa
	var want := Vector3.UP * t.dot(f) - f * t.y
	var n := (pb - pa).cross(pd - pa)
	# Godot: framsidan har cross(b-a, c-a) mot betraktaren negativ (medurs)
	var order: Array = [a, c, b, a, d, c] if n.dot(want) > 0.0 else [a, b, c, a, c, d]
	for q in order:
		var pp: Vector3 = q[0]
		st.set_color(q[1])
		st.set_uv(Vector2(pp.x + pp.z, pp.y))
		st.add_vertex(pp)


static func _is_spine(a: Vector2, b: Vector2, s: Dictionary) -> bool:
	var r: Rect2 = s["rect"]
	var m := (a + b) * 0.5
	return m.x > r.position.x + 0.2 and m.x < r.end.x - 0.2 and m.y > r.position.y + 0.2 and m.y < r.end.y - 0.2


func _entrance(trim: SurfaceTool, stone: SurfaceTool, roofm: SurfaceTool, roof_n: Array, stp: Dictionary, O: Vector3, g: float, facade: Dictionary, rs: Object, glass: SurfaceTool = null) -> void:
	var r: Rect2 = stp["rect"]
	var y0: float = stp["y0"]
	var y1: float = stp["y1"]
	var axis: String = stp["axis"]
	var n := maxi(2, ceili((y1 - y0) / 0.17))
	var along_x := axis.ends_with("x")
	var run := r.size.x if along_x else r.size.y
	var neg := axis.begins_with("-")
	var granite := Color(0.48, 0.48, 0.47)
	for i in n:
		var top := y0 + (y1 - y0) * (i + 1) / n
		# steg i: från låga änden räknat
		var d0 := run * float(i) / n
		var cpos: Vector3
		var half: Vector3
		var depth := run - d0
		if along_x:
			var x0 := (r.position.x) if neg else (r.position.x + d0)
			cpos = Vector3(x0 + depth * 0.5 if neg else r.position.x + d0 + depth * 0.5, (top + y0 - 0.2) * 0.5, r.get_center().y)
			if neg:
				cpos.x = r.position.x + depth * 0.5
			half = Vector3(depth * 0.5, (top - y0 + 0.2) * 0.5, r.size.y * 0.5)
		else:
			cpos = Vector3(r.get_center().x, (top + y0 - 0.2) * 0.5, (r.position.y + depth * 0.5) if neg else (r.position.y + d0 + depth * 0.5))
			half = Vector3(r.size.x * 0.5, (top - y0 + 0.2) * 0.5, depth * 0.5)
		# stommen sänks under stenen; själva stegen är nötta stenblock (samma profil och shader som trapphuset)
		Geo.box(trim, cpos - O - Vector3(0, 0.03, 0), half, granite.darkened(0.25))
		var w_st := r.size.y if along_x else r.size.x
		_marble_step(stone, r, along_x, neg, d0, run * float(i + 1) / n if i < n - 1 else run, w_st, top, top - (y1 - y0) / n, 0.5, rs, O, true)
	if stp.has("porch") and glass != null:
		_porch(trim, glass, roofm, roof_n, stp, O)
		return
	# skärmtak över dörren
	var door: Vector2 = stp["door"]
	var outv := Vector3(0, 0, 1)
	match axis:
		"-z":
			outv = Vector3(0, 0, 1)
		"z":
			outv = Vector3(0, 0, -1)
		"-x":
			outv = Vector3(1, 0, 0)
		"x":
			outv = Vector3(-1, 0, 0)
	var side := outv.cross(Vector3.UP)
	var w := (r.size.y if along_x else r.size.x) * 0.5 + 0.3
	var base := Vector3(door.x, y1 + 2.75, door.y) - O + outv * 0.3
	var bs := Basis(side, Vector3.UP, outv)
	var wood := Color(0.45, 0.40, 0.32)
	# konsoler av smide: en arm under taket, en sned stötta ner till väggen och en liten rundad sträva emellan
	var iron := Color(0.1, 0.095, 0.09)
	for sx in [-1.0, 1.0]:
		var c0: Vector3 = base + side * float(sx) * (w - 0.1)
		Geo.box(trim, c0 + outv * 0.7 - Vector3(0, 0.1, 0), Vector3(0.02, 0.03, 0.72), iron, bs)
		var ang := atan2(0.75, 1.1)
		var bd := Basis(side, ang) * bs
		Geo.box(trim, c0 + outv * 0.55 - Vector3(0, 0.1 + 0.375, 0), Vector3(0.018, 0.02, sqrt(1.1 * 1.1 + 0.75 * 0.75) * 0.5), iron, bd)
		Geo.box(trim, c0 + outv * 0.03 - Vector3(0, 0.45, 0), Vector3(0.03, 0.42, 0.03), iron, bs)
		Geo.box(trim, c0 + outv * 0.32 - Vector3(0, 0.2, 0), Vector3(0.012, 0.1, 0.012), iron, bs)
	Geo.box(trim, base + outv * 0.75, Vector3(w, 0.06, 0.8), (facade["upper"] as Color).darkened(0.3), bs)
	# litet plåttak
	var p0 := base + outv * 1.6 - side * (w + 0.1) + Vector3(0, 0.05, 0)
	var p1 := base + outv * 1.6 + side * (w + 0.1) + Vector3(0, 0.05, 0)
	var p2 := base + side * (w + 0.1) + Vector3(0, 0.55, 0)
	var p3 := base - side * (w + 0.1) + Vector3(0, 0.55, 0)
	_roof_quad(roofm, roof_n, p0, p1, p2, p3, Color(0.25, 0.3, 0.28, 0.6))
	if stp.get("boarded", true):
		_boarded(trim, Vector3(door.x, y1, door.y) - O + outv * 0.29, side, outv, hash(door))


## Entrén spikades igen när huset stängdes (1989); sedan dess har plankorna brutits loss av besökare. Kvar:
## en planka snett över dörrens övre hörn (över huvudhöjd), en som hänger i en spik längs karmen, ljusa spår
## och spikhål där plankor satt, och ett par plankor på trappan. Passagen är fri.
static func _boarded(trim: SurfaceTool, base: Vector3, side: Vector3, outv: Vector3, seed_i: int) -> void:
	var gray := Color(0.42, 0.4, 0.36)
	var dark := Color(0.26, 0.24, 0.21)
	var r := func(k: int) -> float: return float(absi(hash([seed_i, k])) % 1000) / 1000.0
	var bs := func(ang: float) -> Basis: return Basis(side, Vector3.UP, outv).rotated(outv, ang)
	var hw := 0.62
	# snett över övre hörnet, spikad i båda ändar
	var a: float = 0.55 + r.call(1) * 0.25
	Geo.box(trim, base + side * (hw * 0.45) + Vector3(0, 2.05, 0) + outv * 0.02, Vector3(0.55, 0.05, 0.012), gray, bs.call(a))
	# hänger i en spik vid karmen, svängd nedåt
	var hang := base - side * (hw - 0.04) + Vector3(0, 1.55, 0) + outv * 0.03
	var la := 0.65
	var ang: float = PI * 0.5 - 0.12 - r.call(2) * 0.25
	Geo.box(trim, hang + (side * cos(ang) - Vector3.UP * sin(ang)) * la * 0.5 * -1.0 + Vector3(0, 0, 0), Vector3(la * 0.5, 0.045, 0.012), dark, bs.call(-ang))
	# ljusa spår där plankor satt tvärs över (skyddad färg under), med spikhål
	for k in 3:
		var yk: float = 0.55 + k * 0.55 + (r.call(10 + k) - 0.5) * 0.1
		for sx in [-1.0, 1.0]:
			Geo.box(trim, base + side * sx * (hw + 0.07) + Vector3(0, yk, 0) + outv * 0.004, Vector3(0.07, 0.048, 0.002), Color(0.62, 0.58, 0.5))
			Geo.box(trim, base + side * sx * (hw + 0.07) + Vector3(0, yk, 0) + outv * 0.007, Vector3(0.006, 0.006, 0.002), Color(0.08, 0.07, 0.06))
	# lösa plankor på trappan och marken
	for k in 3:
		var p: Vector3 = base + outv * (0.6 + r.call(20 + k) * 1.2) + side * (r.call(30 + k) - 0.5) * 1.6 + Vector3(0, 0.02 - k * 0.17 * r.call(40 + k), 0)
		var yaw: float = r.call(50 + k) * PI
		Geo.box(trim, p, Vector3(0.6, 0.012, 0.05), gray.darkened(r.call(60 + k) * 0.3), Basis(Vector3.UP, yaw))


## Glasad farstukvist (trähus): bräder på golvet, panel nertill, småspröjsade fönster runt om, frostade
## sidoljus vid kvistens dörr (öppen, mot sidoväggen), valmat plåttak, vita räcken längs trappan.
func _porch(trim: SurfaceTool, glass: SurfaceTool, roofm: SurfaceTool, roof_n: Array, stp: Dictionary, O: Vector3) -> void:
	var pc: Dictionary = stp["porch"]
	var r: Rect2 = pc["rect"]
	var y: float = pc["y"]
	var sgn: float = pc["sgn"]
	var dw: float = pc["door_w"]
	var ca: Array = pc["color"]
	var col := Color(float(ca[0]), float(ca[1]), float(ca[2]))
	var ra: Array = pc["roof"]
	var rcol := Color(float(ra[0]), float(ra[1]), float(ra[2]), 0.6)
	var white := Color(0.9, 0.89, 0.85)
	var face := r.position.y if sgn > 0.0 else r.end.y
	var fz := r.end.y if sgn > 0.0 else r.position.y
	var x0 := r.position.x
	var x1 := r.end.x
	var ty: float = stp["y0"]
	var gc := Color(0.6, 0.65, 0.62, 0.3)
	var frost := Color(0.85, 0.87, 0.86, 0.75)
	# golv och sockel ner till marken
	Geo.box(trim, Vector3(r.get_center().x, y - 0.04, r.get_center().y) - O, Vector3(r.size.x * 0.5, 0.04, r.size.y * 0.5), Color(0.42, 0.36, 0.28))
	for i in int(r.size.x / 0.12):
		Geo.box(trim, Vector3(x0 + 0.06 + i * 0.12, y + 0.002, r.get_center().y) - O, Vector3(0.002, 0.002, r.size.y * 0.5), Color(0.3, 0.25, 0.2))
	var sk := (y - ty + 0.3) * 0.5
	Geo.box(trim, Vector3(r.get_center().x, ty - 0.3 + sk, fz) - O, Vector3(r.size.x * 0.5, sk, 0.03), col.darkened(0.1))
	Geo.box(trim, Vector3(x0, ty - 0.3 + sk, r.get_center().y) - O, Vector3(0.03, sk, r.size.y * 0.5), col.darkened(0.1))
	Geo.box(trim, Vector3(x1, ty - 0.3 + sk, r.get_center().y) - O, Vector3(0.03, sk, r.size.y * 0.5), col.darkened(0.1))
	# hörnstolpar
	var top := y + 2.4
	for cx: float in [x0, x1]:
		Geo.box(trim, Vector3(cx, (y + top) * 0.5, fz) - O, Vector3(0.06, (top - y) * 0.5, 0.06), white)
		Geo.box(trim, Vector3(cx, (y + top) * 0.5, face + sgn * 0.05) - O, Vector3(0.05, (top - y) * 0.5, 0.05), white)
	# väggar: tre sidor (vänster, höger, fram med dörröppning); [a, b] längs väggen, normal ut
	var sides: Array = [[Vector2(x0, face), Vector2(x0, fz), Vector3(-1, 0, 0)], [Vector2(x1, face), Vector2(x1, fz), Vector3(1, 0, 0)],
		[Vector2(x0, fz), Vector2(r.get_center().x - dw * 0.5 - 0.3, fz), Vector3(0, 0, sgn)], [Vector2(r.get_center().x + dw * 0.5 + 0.3, fz), Vector2(x1, fz), Vector3(0, 0, sgn)]]
	for si in sides.size():
		var sd: Array = sides[si]
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var n: Vector3 = sd[2]
		var L := a.distance_to(b)
		if L < 0.1:
			continue
		var dir := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
		var bs := Basis(dir, Vector3.UP, dir.cross(Vector3.UP) if dir.cross(Vector3.UP).dot(n) > 0.0 else -dir.cross(Vector3.UP))
		var mid := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5) - O
		# panel: stående pärlspont nertill med en list
		Geo.box(trim, mid + Vector3(0, y + 0.45, 0), Vector3(L * 0.5, 0.45, 0.025), col, bs)
		for k in int(L / 0.09):
			Geo.box(trim, mid + dir * (-L * 0.5 + 0.045 + k * 0.09) + n * 0.026 + Vector3(0, y + 0.45, 0), Vector3(0.004, 0.43, 0.003), col.darkened(0.12), bs)
		Geo.box(trim, mid + n * 0.03 + Vector3(0, y + 0.92, 0), Vector3(L * 0.5 + 0.02, 0.025, 0.045), white, bs)
		# fönster: spröjsade rutor (4 x 3 per meter ungefär), vit karm
		var wy0 := y + 0.95
		var wy1 := top - 0.12
		var cols := maxi(2, int(round(L / 0.3)))
		var rows := 4
		var gcol := frost if si >= 2 else gc
		for ci in cols:
			for ri in rows:
				var cc := mid + dir * (-L * 0.5 + (ci + 0.5) * L / cols) + Vector3(0, wy0 + (ri + 0.5) * (wy1 - wy0) / rows, 0)
				Geo.quad(glass, cc, dir * (L / cols * 0.46), Vector3(0, (wy1 - wy0) / rows * 0.46, 0), gcol)
		for ci in cols + 1:
			Geo.box(trim, mid + dir * (-L * 0.5 + ci * L / cols) + Vector3(0, (wy0 + wy1) * 0.5, 0), Vector3(0.018, (wy1 - wy0) * 0.5, 0.03), white, bs)
		for ri in rows + 1:
			Geo.box(trim, mid + Vector3(0, wy0 + ri * (wy1 - wy0) / rows, 0), Vector3(L * 0.5, 0.014 if ri > 0 and ri < rows else 0.03, 0.03), white, bs)
		Geo.box(trim, mid + Vector3(0, top - 0.05, 0), Vector3(L * 0.5 + 0.03, 0.06, 0.04), white, bs)
	# kvistens dörr: karm, överljus och ett blad som står öppet inåt mot sidan
	var dc := r.get_center().x
	for sx: float in [-1.0, 1.0]:
		Geo.box(trim, Vector3(dc + sx * (dw * 0.5 + 0.15), (y + top) * 0.5, fz) - O, Vector3(0.15, (top - y) * 0.5, 0.04), white)
	Geo.box(trim, Vector3(dc, y + 2.15, fz) - O, Vector3(dw * 0.5, 0.04, 0.04), white)
	Geo.quad(glass, Vector3(dc, y + 2.28, fz) - O, Vector3(dw * 0.46, 0, 0), Vector3(0, 0.07, 0), frost)
	var leaf_c := Vector3(dc - dw * 0.5 + 0.03, y + 1.05, fz - sgn * dw * 0.5) - O
	var lbs := Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))
	Geo.box(trim, leaf_c + Vector3(0, -0.5, 0), Vector3(0.025, 0.5, dw * 0.48), Color(0.55, 0.58, 0.58))
	Geo.box(trim, leaf_c + Vector3(0, 0.95, 0), Vector3(0.025, 0.07, dw * 0.48), Color(0.55, 0.58, 0.58))
	for sz2: float in [-1.0, 1.0]:
		Geo.box(trim, leaf_c + Vector3(0, 0.45, sz2 * (dw * 0.48 - 0.04)), Vector3(0.025, 0.45, 0.04), Color(0.55, 0.58, 0.58))
	Geo.quad(glass, leaf_c + Vector3(0.0, 0.45, 0), Vector3(0, 0, dw * 0.4), Vector3(0, 0.42, 0), gc)
	# valmat tak: framfall och två sidofall mot husväggen
	var ov := 0.3
	var ye := top + 0.02
	var run := r.size.y + ov
	var yr := ye + run * 0.6
	var e0 := Vector3(x0 - ov, ye, fz + sgn * ov) - O
	var e1 := Vector3(x1 + ov, ye, fz + sgn * ov) - O
	var b0 := Vector3(x0 - ov, ye, face) - O
	var b1 := Vector3(x1 + ov, ye, face) - O
	var rx0 := minf(x0 - ov + run, r.get_center().x)
	var rx1 := maxf(x1 + ov - run, r.get_center().x)
	var r0 := Vector3(rx0, yr, face) - O
	var r1 := Vector3(rx1, yr, face) - O
	_roof_quad(roofm, roof_n, e0, e1, r1, r0, rcol)
	_roof_quad(roofm, roof_n, e0, r0, b0, b0, rcol)
	_roof_quad(roofm, roof_n, e1, b1, r1, r1, rcol)
	roof_n[0] += 3
	Geo.box(trim, (e0 + e1) * 0.5 - Vector3(0, 0.06, 0), Vector3((x1 - x0) * 0.5 + ov, 0.06, 0.02), white)
	# vita räcken längs trappan
	var srect: Rect2 = stp["rect"]
	for sx3: float in [srect.position.x, srect.end.x]:
		var za := fz
		var zb := fz + sgn * srect.size.y
		Geo.box(trim, Vector3(sx3, ty + 0.9, zb) - O, Vector3(0.04, 0.5, 0.04), white)
		var a3 := Vector3(sx3, y + 0.9, za) - O
		var b3 := Vector3(sx3, ty + 0.95, zb) - O
		var dv := (b3 - a3).normalized()
		Geo.box(trim, (a3 + b3) * 0.5, Vector3(0.025, 0.03, a3.distance_to(b3) * 0.5), white, Basis(Vector3.RIGHT, dv.cross(Vector3.RIGHT) * -1.0, dv).orthonormalized())
		for k2 in int(srect.size.y / 0.15):
			var t2 := (float(k2) + 0.5) / int(srect.size.y / 0.15)
			var py := lerpf(y, ty, t2)
			Geo.box(trim, Vector3(sx3, py + 0.45, lerpf(za, zb, t2)) - O, Vector3(0.012, 0.45, 0.012), white)


static func _roof_quad(st: SurfaceTool, cnt: Array, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	var nrm := (p1 - p0).cross(p3 - p0).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var lc := col.srgb_to_linear()
	lc.a = col.a
	var uvs := [Vector2(0, 0), Vector2(p0.distance_to(p1), 0), Vector2(p0.distance_to(p1), p0.distance_to(p3)), Vector2(0, p0.distance_to(p3))]
	var pts := [p0, p1, p2, p3]
	var order := [0, 2, 1, 0, 3, 2] if (p1 - p0).cross(p3 - p0).y > 0.0 else [0, 1, 2, 0, 2, 3]
	for i in order:
		st.set_normal(nrm)
		st.set_color(lc)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])
	cnt[0] += 1


# ---------- tak ----------

## Valmat tak som höjdfält: h = takfot + lutning * min(avstånd till långsida, avstånd till gavel).
func _hip_roof(st: SurfaceTool, cnt: Array, trim: SurfaceTool, dark: SurfaceTool, r: Rect2, eave_y: float, pitch: float,
		holes: Array, tile: Color, rs: Rng.Stream, O: Vector3, ridge: String = "") -> void:
	var cell := 0.5
	var nx := maxi(2, int(r.size.x / cell))
	var nz := maxi(2, int(r.size.y / cell))
	var in_hole := func(x: float, z: float) -> bool:
		for h in holes:
			var hr: Rect2 = h
			var jag := 0.6 * sin(x * 2.3 + z * 1.7) + 0.4 * sin(z * 3.1 - x * 0.9)
			if hr.grow(jag).has_point(Vector2(x, z)):
				return true
		return false
	var under := Color(0.22, 0.17, 0.12)
	var ul := under.srgb_to_linear()
	# fyra exakta takytor (två trapetser, två trianglar): graterna och nocken blir raka linjer, inga sågtänder
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var hd := minf(r.size.x, r.size.y) * 0.5
	var y0 := eave_y - RoofProfile.EAVE_DROP
	var y1 := y0 + pitch * hd
	var faces: Array = []
	if ridge == "x":
		# sadeltak: två takfall längs x, nocken mitt över hela längden (gavlarna ritas av _gable_ends)
		var hz := r.size.y * 0.5
		var yr := y0 + pitch * hz
		var zm := (z0 + z1) * 0.5
		faces.append([Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, yr, zm), Vector3(x0, yr, zm)])
		faces.append([Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(x0, yr, zm), Vector3(x1, yr, zm)])
	elif ridge == "z":
		var hx := r.size.x * 0.5
		var yr2 := y0 + pitch * hx
		var xm := (x0 + x1) * 0.5
		faces.append([Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(xm, yr2, z1), Vector3(xm, yr2, z0)])
		faces.append([Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(xm, yr2, z0), Vector3(xm, yr2, z1)])
	elif r.size.x >= r.size.y:
		var zc := (z0 + z1) * 0.5
		faces.append([Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1 - hd, y1, zc), Vector3(x0 + hd, y1, zc)])
		faces.append([Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(x0 + hd, y1, zc), Vector3(x1 - hd, y1, zc)])
		faces.append([Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x0 + hd, y1, zc), Vector3(x0 + hd, y1, zc)])
		faces.append([Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1 - hd, y1, zc), Vector3(x1 - hd, y1, zc)])
	else:
		var xc := (x0 + x1) * 0.5
		faces.append([Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(xc, y1, z1 - hd), Vector3(xc, y1, z0 + hd)])
		faces.append([Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(xc, y1, z0 + hd), Vector3(xc, y1, z1 - hd)])
		faces.append([Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(xc, y1, z0 + hd), Vector3(xc, y1, z0 + hd)])
		faces.append([Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(xc, y1, z1 - hd), Vector3(xc, y1, z1 - hd)])
	var slope := sqrt(1.0 + pitch * pitch)
	for f in faces:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var c: Vector3 = f[2]
		var d: Vector3 = f[3]
		var nu := maxi(1, int(ceil(a.distance_to(b) / cell)))
		var nv := maxi(1, int(ceil(a.distance_to(d) / cell / slope * slope)))
		var eave_dir := (b - a).normalized()
		var nrm := (b - a).cross(d - a).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		var pt := func(u: float, v: float) -> Vector3:
			return a.lerp(b, u).lerp(d.lerp(c, u), v)
		for iv in nv:
			for iu in nu:
				var u0 := float(iu) / nu
				var u1 := float(iu + 1) / nu
				var v0 := float(iv) / nv
				var v1 := float(iv + 1) / nv
				var q := [pt.call(u0, v0), pt.call(u1, v0), pt.call(u1, v1), pt.call(u0, v1)]
				var cc: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
				if in_hole.call(cc.x, cc.z):
					continue
				var moss := clampf(0.3 + 0.5 * sin(cc.x * 0.3) * sin(cc.z * 0.5), 0.0, 1.0) * 0.8
				var lc := tile.srgb_to_linear()
				lc.a = moss
				# Godot: medurs framsida sett längs normalen
				var tri_order := [0, 2, 1, 0, 3, 2] if (q[1] - q[0]).cross(q[3] - q[0]).dot(nrm) > 0.0 else [0, 1, 2, 0, 2, 3]
				for k in tri_order:
					var pv: Vector3 = q[k]
					st.set_normal(nrm)
					st.set_color(lc)
					st.set_uv(Vector2((pv - a).dot(eave_dir), (pv.y - y0) / maxf(pitch, 0.01) * slope))
					st.add_vertex(pv - O)
				# undersida (syns från vinden)
				var under_order := [0, 1, 2, 0, 2, 3] if tri_order[1] == 2 else [0, 2, 1, 0, 3, 2]
				for k in under_order:
					var pv2: Vector3 = q[k]
					st.set_normal(-nrm)
					st.set_color(Color(ul.r, ul.g, ul.b, 0.0))
					st.set_uv(Vector2(pv2.x, pv2.z))
					st.add_vertex(pv2 - O - Vector3(0, 0.04, 0))
				cnt[0] += 2
	# takfot (fris) runt om
	var ec := Color(0.32, 0.24, 0.18)
	Geo.box(trim, Vector3(r.get_center().x, eave_y - 0.42, r.position.y) - O, Vector3(r.size.x * 0.5, 0.1, 0.03), ec)
	Geo.box(trim, Vector3(r.get_center().x, eave_y - 0.42, r.end.y) - O, Vector3(r.size.x * 0.5, 0.1, 0.03), ec)
	Geo.box(trim, Vector3(r.position.x, eave_y - 0.42, r.get_center().y) - O, Vector3(0.03, 0.1, r.size.y * 0.5), ec)
	Geo.box(trim, Vector3(r.end.x, eave_y - 0.42, r.get_center().y) - O, Vector3(0.03, 0.1, r.size.y * 0.5), ec)
	# brända sparrar över hålen
	for h in holes:
		var hr: Rect2 = (h as Rect2).intersection(r)
		if hr.get_area() < 0.5:
			continue
		var along_x := r.size.x >= r.size.y
		var n := int((hr.size.x if along_x else hr.size.y) / 0.9)
		for i in n + 1:
			if rs.rng(0.0, 1.0) < 0.35:
				continue
			var pos := (hr.position.x + i * 0.9) if along_x else (hr.position.y + i * 0.9)
			# sparre från takfot till nock på den ena sidan, ofta avbruten
			var side := 1.0 if rs.rng(0.0, 1.0) < 0.5 else -1.0
			var len_frac := rs.rng(0.35, 1.0)
			var depth_half := r.size.y * 0.5 if along_x else r.size.x * 0.5
			var c0: Vector3
			var c1: Vector3
			if along_x:
				var z_e := r.position.y if side < 0.0 else r.end.y
				var z_r := r.get_center().y
				c0 = Vector3(pos, eave_y - 0.3, z_e)
				c1 = Vector3(pos, eave_y - 0.3 + pitch * depth_half, z_r)
			else:
				var x_e := r.position.x if side < 0.0 else r.end.x
				c0 = Vector3(x_e, eave_y - 0.3, pos)
				c1 = Vector3(r.get_center().x, eave_y - 0.3 + pitch * depth_half, pos)
			c1 = c0.lerp(c1, len_frac)
			var mid := (c0 + c1) * 0.5
			var dirv := (c1 - c0).normalized()
			var side_v := dirv.cross(Vector3.UP).normalized()
			var bs := Basis(side_v, dirv.cross(side_v).normalized(), dirv)
			Geo.box(dark, mid - O, Vector3(0.05, 0.09, c0.distance_to(c1) * 0.5), Color(0.06, 0.05, 0.04), bs)


## Gavelspetsar under ett sadeltak: trianglar i fasadens material från takfoten upp till nocken, i båda ändar
## ("ends": "-" och/eller "+" längs nockens axel), plus vindskivor längs takkanten och ett litet vindsfönster.
## inner = huset (väggarnas linje), rr = taket med utsprång.
func _gable_ends(m: Mesher, inner: Rect2, rr: Rect2, eave_y: float, pitch: float, ridge: String, facade: Dictionary, O: Vector3, ends: Array) -> void:
	var attr := _side_attr("exterior", 0.0, false, {"a": Vector2.ZERO, "b": Vector2.ONE, "fy": 0.0, "cy": 0.0, "horizontal": true}, {}, facade, 0.0, [], Vector2.ZERO, eave_y - 6.0, eave_y + 8.0, 0.0)
	var col: Color = attr[0]
	var cu: Color = attr[1]
	var uv: Vector2 = attr[2]
	var uv2: Vector2 = attr[3]
	var y0 := eave_y - RoofProfile.EAVE_DROP
	var half := (inner.size.y if ridge == "x" else inner.size.x) * 0.5
	var hr := (rr.size.y if ridge == "x" else rr.size.x) * 0.5
	var trim_c: Color = Color(0.86, 0.85, 0.8).srgb_to_linear()
	for e in ends:
		var sgn := -1.0 if String(e) == "-" else 1.0
		if ridge == "x":
			var x := (inner.position.x if sgn < 0.0 else inner.end.x)
			var zm := inner.get_center().y
			var a := Vector3(x, eave_y - 0.6, inner.position.y) - O
			var b := Vector3(x, eave_y - 0.6, inner.end.y) - O
			var c := Vector3(x, y0 + pitch * half + 0.3, zm) - O
			# under takfoten är väggen redan ritad: bandet mellan väggtoppen och takfoten först
			var nrm := Vector3(sgn, 0, 0)
			if sgn > 0.0:
				m.tri(a, c, b, nrm, col, cu, uv, uv2)
			else:
				m.tri(a, b, c, nrm, col, cu, uv, uv2)
		else:
			var z := (inner.position.y if sgn < 0.0 else inner.end.y)
			var xm := inner.get_center().x
			var a2 := Vector3(inner.position.x, eave_y - 0.6, z) - O
			var b2 := Vector3(inner.end.x, eave_y - 0.6, z) - O
			var c2 := Vector3(xm, y0 + pitch * half + 0.3, z) - O
			var nrm2 := Vector3(0, 0, sgn)
			if sgn > 0.0:
				m.tri(a2, b2, c2, nrm2, col, cu, uv, uv2)
			else:
				m.tri(a2, c2, b2, nrm2, col, cu, uv, uv2)


## Frontespisens vägg: från takfoten upp till lyftet över hela blockets bredd, kinder på sidorna ner mot
## huvudtakets fall, ett spröjsat fönster (bredd, höjd) mitt på och en tandad panelkant under gavelspetsen.
func _lift_wall(m: Mesher, trim: SurfaceTool, glass: SurfaceTool, inner: Rect2, eave_y: float, lift: float, main_pitch: float, facade: Dictionary, O: Vector3, ends: Array, win: Array) -> void:
	var attr := _side_attr("exterior", 0.0, false, {"a": Vector2.ZERO, "b": Vector2.ONE, "fy": 0.0, "cy": 0.0, "horizontal": true}, {}, facade, 0.0, [], Vector2.ZERO, eave_y - 6.0, eave_y + 8.0, 0.0)
	var col: Color = attr[0]
	var cu: Color = attr[1]
	var uv: Vector2 = attr[2]
	var uv2: Vector2 = attr[3]
	var white := Color(0.9, 0.89, 0.84)
	var y0 := eave_y - 0.6
	var y1 := eave_y + lift - 0.6
	var dl := (lift + 0.25) / maxf(main_pitch, 0.2)
	for e in ends:
		var sgn := -1.0 if String(e) == "-" else 1.0
		var z := inner.end.y if sgn > 0.0 else inner.position.y
		var n := Vector3(0, 0, sgn)
		var a := Vector3(inner.position.x, y0, z) - O
		var b := Vector3(inner.end.x, y0, z) - O
		var c := Vector3(inner.end.x, y1, z) - O
		var d := Vector3(inner.position.x, y1, z) - O
		if sgn > 0.0:
			m.tri(a, b, c, n, col, cu, uv, uv2)
			m.tri(a, c, d, n, col, cu, uv, uv2)
		else:
			m.tri(a, c, b, n, col, cu, uv, uv2)
			m.tri(a, d, c, n, col, cu, uv, uv2)
		# kinder: trianglar från takfoten bakåt tills huvudtaket når lyftets höjd
		for side in [[inner.position.x, -1.0], [inner.end.x, 1.0]]:
			var x: float = side[0]
			var sn := Vector3(float(side[1]), 0, 0)
			var p0 := Vector3(x, y0 + 0.25, z) - O
			var p1 := Vector3(x, y1 + 0.6, z) - O
			var p2 := Vector3(x, y1 + 0.6, z - sgn * dl) - O
			if (p1 - p0).cross(p2 - p0).dot(sn) > 0.0:
				m.tri(p0, p1, p2, sn, col, cu, uv, uv2)
			else:
				m.tri(p0, p2, p1, sn, col, cu, uv, uv2)
		# fönster: vitt foder, mörka bågar, 2 x 5 rutor (tiodelat)
		var ww := float(win[0])
		var wh := float(win[1])
		var wc := Vector3(inner.get_center().x, (y0 + y1) * 0.5 + 0.35, z + sgn * 0.03) - O
		var fw := 0.09
		Geo.box(trim, wc + Vector3(-(ww * 0.5 + fw * 0.5), 0, 0), Vector3(fw * 0.5, wh * 0.5 + fw, 0.025), white)
		Geo.box(trim, wc + Vector3(ww * 0.5 + fw * 0.5, 0, 0), Vector3(fw * 0.5, wh * 0.5 + fw, 0.025), white)
		Geo.box(trim, wc + Vector3(0, wh * 0.5 + fw * 0.5, 0), Vector3(ww * 0.5 + fw, fw * 0.5, 0.025), white)
		Geo.box(trim, wc + Vector3(0, wh * 0.5 + fw + 0.04, sgn * 0.03), Vector3(ww * 0.5 + fw + 0.05, 0.035, 0.05), white)
		Geo.box(trim, wc - Vector3(0, wh * 0.5 + 0.03, -sgn * 0.03), Vector3(ww * 0.5 + fw * 0.5, 0.022, 0.06), Color(0.55, 0.57, 0.56))
		var sash := Color(0.16, 0.27, 0.27)
		var cols := 5
		var rows := 2
		for ci in cols + 1:
			Geo.box(trim, wc + Vector3(-ww * 0.5 + ww * ci / cols, 0, -sgn * 0.01), Vector3(0.018 if ci % cols != 0 else 0.03, wh * 0.5, 0.02), sash)
		for ri in rows + 1:
			Geo.box(trim, wc + Vector3(0, -wh * 0.5 + wh * ri / rows, -sgn * 0.01), Vector3(ww * 0.5, 0.018 if ri % rows != 0 else 0.03, 0.02), sash)
		for ci in cols:
			for ri in rows:
				var pc := wc + Vector3(-ww * 0.5 + ww * (ci + 0.5) / cols, -wh * 0.5 + wh * (ri + 0.5) / rows, -sgn * 0.02)
				Geo.quad(glass, pc, Vector3(sgn * ww / cols * 0.45, 0, 0), Vector3(0, wh / rows * 0.45, 0), Color(0.6, 0.65, 0.62, 0.35))
		# tandad panelkant: korta brädändar under lyftets överkant
		var nt := int(inner.size.x / 0.2)
		for k in nt:
			var tx := inner.position.x + (k + 0.5) * inner.size.x / nt
			Geo.box(trim, Vector3(tx, y1 + 0.52, z + sgn * 0.05) - O, Vector3(0.085, 0.07, 0.015), col.lerp(Color(0.4, 0.4, 0.38), 0.3))


## Svängd jugendgavel ovanför takfoten med en oval glugg.
func _gable(m: Mesher, dark: SurfaceTool, gb: Dictionary, O: Vector3, origin: Vector2, eave_y: float, facade: Dictionary, _rs: Rng.Stream) -> void:
	var x0 := float(gb["x0"]) + origin.x
	var x1 := float(gb["x1"]) + origin.x
	var z := float(gb["z"]) + origin.y
	var rise := float(gb.get("rise", 3.0))
	var sgn := 1.0 if String(gb.get("side", "+z")) == "+z" else -1.0
	var col: Color = (facade["upper"] as Color).srgb_to_linear()
	col.a = float(gb.get("decay", 0.75))
	var cu := Color(col.r, col.g, col.b, eave_y - 10.0)
	var seg := 14
	var thick := 0.45
	var yb := eave_y - 0.4
	for i in seg:
		var t0 := float(i) / seg
		var t1 := float(i + 1) / seg
		var xa := lerpf(x0, x1, t0)
		var xb := lerpf(x0, x1, t1)
		var ha := yb + rise * pow(sin(PI * t0), 0.55)
		var hb := yb + rise * pow(sin(PI * t1), 0.55)
		var zf := z + sgn * 0.02
		# framsida (två trianglar som fyrhörning)
		var pa := Vector3(xa, yb, zf) - O
		var pb := Vector3(xb, yb, zf) - O
		var pc := Vector3(xb, hb, zf) - O
		var pd := Vector3(xa, ha, zf) - O
		var nrm := Vector3(0, 0, sgn)
		if sgn > 0.0:
			m.tri(pa, pb, pc, nrm, col, cu, Vector2(yb, yb + rise), Vector2(1, 0))
			m.tri(pa, pc, pd, nrm, col, cu, Vector2(yb, yb + rise), Vector2(1, 0))
		else:
			m.tri(pa, pc, pb, nrm, col, cu, Vector2(yb, yb + rise), Vector2(1, 0))
			m.tri(pa, pd, pc, nrm, col, cu, Vector2(yb, yb + rise), Vector2(1, 0))
		# krön
		var top_c := Vector3((xa + xb) * 0.5, (ha + hb) * 0.5 + 0.06, z - sgn * thick * 0.5) - O
		var dirv := Vector3(xb - xa, hb - ha, 0).normalized()
		var bs := Basis(dirv, Vector3(0, 0, 1).cross(dirv).normalized() * -1.0, Vector3(0, 0, 1))
		Geo.box(dark, top_c, Vector3(Vector2(xb - xa, hb - ha).length() * 0.5 + 0.02, 0.06, thick * 0.5 + 0.05), Color(0.4, 0.3, 0.25), bs)
	# oval glugg
	var cx := (x0 + x1) * 0.5
	var cy := yb + rise * 0.48
	var ring := 16
	for i in ring:
		var a0 := TAU * i / ring
		var a1 := TAU * (i + 1) / ring
		var p0 := Vector3(cx + cos(a0) * 0.42, cy + sin(a0) * 0.6, z + sgn * 0.04) - O
		var p1 := Vector3(cx + cos(a1) * 0.42, cy + sin(a1) * 0.6, z + sgn * 0.04) - O
		var pc2 := Vector3(cx, cy, z + sgn * 0.04) - O
		if sgn > 0.0:
			Geo.tri(dark, pc2, p0, p1, Vector3(0, 0, sgn), Color(0.03, 0.03, 0.03))
		else:
			Geo.tri(dark, pc2, p1, p0, Vector3(0, 0, sgn), Color(0.03, 0.03, 0.03))


# ---------- ljus inomhus ----------

## Mörkt inomhus: en reflektionsprob per våning med eget (svagt) omgivningsljus, och dagsljus
## som faller in genom fönstren (svaga spotlights, inga skuggor).
func _interior_light(root: Node3D, spec: Dictionary, O: Vector3, style: Object, eave_y: float, windows: Array, bst: Dictionary) -> void:
	var g: float = spec["g"]
	var dk: float = style.dark
	var amb := float(bst.get("interior_ambient", 0.06)) * (1.0 - 0.75 * dk)
	# prober över rader av rum: omgivningsljuset inne blir svagt, fasaden utanför påverkas inte
	var sky_holes: Array = []
	for h in (spec["roof"] as Dictionary).get("holes", []):
		sky_holes.append(RoofProfile.rect(h, spec["origin"]))
	for room: Dictionary in spec["rooms"]:
		if sky_holes.is_empty():
			break
		if room["floor"] == spec["order"][-1] and room.has("slope"):
			var uncovered: Array = []
			for hole: Rect2 in sky_holes:
				uncovered.append_array(_subtract(hole, [room["rect"]]))
			sky_holes = uncovered
	for r in _probe_groups(spec["rooms"]):
		var rc0: Rect2 = (r["rect"] as Rect2).grow(0.16)
		# under ett takhål: egen prob med himmelsljus; resten av rummet förblir mörkt
		var parts: Array = [[rc0, 0.0]]
		if r["floor"] == spec["order"][-1]:
			var hit: Array = sky_holes.filter(func(hr: Rect2) -> bool: return hr.intersects(rc0))
			if not hit.is_empty():
				parts.clear()
				for q in _subtract(rc0, hit):
					parts.append([q, 0.0])
				for hr2 in hit:
					parts.append([(hr2 as Rect2).intersection(rc0), 1.0])
		for part in parts:
			var rc: Rect2 = part[0]
			if rc.size.x < 0.3 or rc.size.y < 0.3:
				continue
			var probe := ReflectionProbe.new()
			probe.size = Vector3(rc.size.x, float(r["h"]) + 0.25, rc.size.y)
			probe.position = Vector3(rc.get_center().x, float(r["y"]) + float(r["h"]) * 0.5, rc.get_center().y) - O
			probe.interior = true
			probe.update_mode = ReflectionProbe.UPDATE_ONCE
			probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
			var ac: Array = bst.get("interior_ambient_color", [0.62, 0.66, 0.72])
			probe.ambient_color = Color(ac[0], ac[1], ac[2])
			probe.ambient_color_energy = amb * (1.0 + 4.0 * float(part[1])) * (0.5 if float(r["y"]) < g - 1.0 else 1.0)
			probe.blend_distance = 0.05 if float(part[1]) == 0.0 else 1.0
			probe.intensity = float(bst.get("probe_reflect", 0.3))
			probe.max_distance = 30.0
			root.add_child(probe)
	var day := 1.0 - dk
	var fill := float(bst.get("window_fill", 0.9)) * day
	if fill <= 0.02:
		return
	var sky: Color = style.a("sky_horizon", Color(0.7, 0.75, 0.8))
	for w in windows:
		var c2: Vector2 = w["c"]
		var hz: bool = w["horizontal"]
		var inward := Vector3(0, 0, -float(w["out"])) if hz else Vector3(-float(w["out"]), 0, 0)
		var l := SpotLight3D.new()
		# himmelsljus inomhus är kallt och grått (ett fönster ser mest moln och himmel, inte horisontens färg)
		var wc: Array = bst.get("window_light_color", [0.66, 0.72, 0.8])
		l.light_color = Color(wc[0], wc[1], wc[2]).lerp(sky, 0.15)
		l.light_energy = fill * (0.55 if w["type"] == "basement" else 1.0)
		l.spot_range = 6.5
		l.spot_angle = 62.0
		l.spot_attenuation = 1.3
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 2.0
		l.add_to_group("ws_window_light") # (engine/presentation/light_life.gd: moln som drar förbi, bländning)
		var pos := Vector3(c2.x, float(w["y1"]) - 0.15, c2.y) + inward * (float(w["t"]) * 0.5 + 0.05) - O
		l.position = pos
		root.add_child(l)
		l.look_at_from_position(pos, pos + inward + Vector3(0, -0.55, 0), Vector3.UP)


## Slår ihop rum på samma våning till rader (samma z-intervall, angränsande i x, sedan tvärtom).
static func _probe_groups(rooms: Array) -> Array:
	var groups: Array = []
	for r in rooms:
		groups.append({"rect": r["rect"], "y": r["y"], "h": r["h"], "floor": r["floor"]})
	for pass_i in 2:
		var merged := true
		while merged:
			merged = false
			for i in groups.size():
				for j in range(i + 1, groups.size()):
					var a: Dictionary = groups[i]
					var b: Dictionary = groups[j]
					if a["floor"] != b["floor"]:
						continue
					var ra: Rect2 = a["rect"]
					var rb: Rect2 = b["rect"]
					var ok := false
					if pass_i == 0:
						ok = absf(ra.position.y - rb.position.y) < 0.01 and absf(ra.end.y - rb.end.y) < 0.01 and (absf(ra.end.x - rb.position.x) < 0.01 or absf(rb.end.x - ra.position.x) < 0.01)
					else:
						ok = absf(ra.position.x - rb.position.x) < 0.01 and absf(ra.end.x - rb.end.x) < 0.01 and (absf(ra.end.y - rb.position.y) < 0.01 or absf(rb.end.y - ra.position.y) < 0.01)
					if ok:
						a["rect"] = ra.merge(rb)
						groups.remove_at(j)
						merged = true
						break
				if merged:
					break
	return groups


## Rektangel minus hål -> rektanglar.
static func _subtract(r: Rect2, holes: Array) -> Array:
	var parts: Array = [r]
	for h in holes:
		var nxt: Array = []
		for q in parts:
			var qr: Rect2 = q
			var hr: Rect2 = (h as Rect2).intersection(qr)
			if hr.get_area() < 1e-4:
				nxt.append(qr)
				continue
			if hr.position.y > qr.position.y:
				nxt.append(Rect2(qr.position.x, qr.position.y, qr.size.x, hr.position.y - qr.position.y))
			if hr.end.y < qr.end.y:
				nxt.append(Rect2(qr.position.x, hr.end.y, qr.size.x, qr.end.y - hr.end.y))
			if hr.position.x > qr.position.x:
				nxt.append(Rect2(qr.position.x, hr.position.y, hr.position.x - qr.position.x, hr.size.y))
			if hr.end.x < qr.end.x:
				nxt.append(Rect2(hr.end.x, hr.position.y, qr.end.x - hr.end.x, hr.size.y))
		parts = nxt
	return parts
