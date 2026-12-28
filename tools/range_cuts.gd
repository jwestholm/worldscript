extends SceneTree
## Skär dukens plan genom något föremål? För varje dukvy i ett demo (views_by_world, range): bygger världen och
## letar efter föremål vars ytor går igenom kamerans närplan inom dukens bredd. Ett sådant föremål syns som en
## avskuren skiva (en ljus strimma från golv till tak när det är ett kylskåpshandtag). Flytta då dukens plan
## (vyns "screen") längre från föremålet, eller föremålet längre in.
##   godot4 --headless --audio-driver Dummy --path . --script res://tools/range_cuts.gd -- res://demos/x/demo.json [värld.json ...]
## Utskrift: en rad per avskuret föremål, sist "RANGE_CUTS n"; slutkod 1 om något skärs.

const WorldBuilder = preload("res://engine/pipeline/world_builder.gd")
const Style = preload("res://engine/presentation/style.gd")
const SceneBuilder = preload("res://engine/presentation/scene_builder.gd")
const RangeView = preload("res://engine/player/range_view.gd")

const SKIP_KINDS := ["building_shell"] # väggarna går alltid igenom planet, utanför duken

var found := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var ua := OS.get_cmdline_user_args()
	var demo_path: String = ua[0] if ua.size() > 0 else "res://demos/pang/demo.json"
	var only: Array = ua.slice(1)
	var demo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(demo_path))
	var g := RangeView.geometry(demo)
	if g.is_empty():
		print("inget range i demot")
		quit(0)
		return
	var vbw: Dictionary = demo.get("views_by_world", {}).duplicate()
	var base := demo_path.get_base_dir()
	# demots egen värld har vyerna i "views"
	var own := String(demo.get("start_world", demo.get("world", ""))).get_file()
	if own != "" and not vbw.has(own) and demo.has("views"):
		vbw[own] = demo["views"]
	for wname: String in vbw:
		if not only.is_empty() and not (wname in only):
			continue
		await _check_world(base.path_join(String(demo.get("worlds_dir", "worlds"))).path_join(wname), wname, vbw[wname], g)
	print("RANGE_CUTS %d" % found)
	quit(1 if found > 0 else 0)


func _check_world(path: String, wname: String, views: Array, g: Dictionary) -> void:
	var ld := WorldBuilder.load_doc(path)
	var res := WorldBuilder.build(ld[0], "")
	var st: Object = Style.make(res["doc"], "High", res["ctx"].rng.value)
	var scene := SceneBuilder.build(res["ctx"], res["layout"], st, {}, {}, false)
	var world: Node3D = scene["root"]
	root.add_child(world)
	await process_frame
	var objs: Node = world.get_node_or_null("Objects")
	if objs == null:
		world.queue_free()
		return
	var kinds := {}
	for e: Dictionary in res["layout"].get("entities", []):
		kinds[String(e["id"]).replace("/", "_").replace(":", "_")] = String(e.get("kind", ""))
	for v: Dictionary in views:
		if not v.has("screen"):
			continue
		var gv := RangeView.for_view(g, v)
		var s: Array = v["screen"]
		var c := Vector2(float(s[0]), float(s[1]))
		var t: Array = v.get("toward", [c.x, c.y - 1.0])
		var fwd := (Vector2(float(t[0]), float(t[1])) - c).normalized()
		var side := Vector2(-fwd.y, fwd.x)
		var half_w := float(gv["w"]) * float(gv["scale"]) * 0.5
		# närplanet ligger 3 cm framför duken (RangeView.apply), mot kameran
		var near_c := c - fwd * 0.03
		for ob: Node in objs.get_children():
			var kd := String(kinds.get(String(ob.name), ""))
			if kd in SKIP_KINDS:
				continue
			for mi: Node in ob.find_children("*", "MeshInstance3D", true, false):
				var m: MeshInstance3D = mi
				if m.mesh == null or not m.is_visible_in_tree():
					continue
				var bb := m.global_transform * m.get_aabb()
				var lo := INF
				var hi := -INF
				var slo := INF
				var shi := -INF
				for k: int in 8:
					var p := bb.get_endpoint(k)
					var q := Vector2(p.x, p.z) - near_c
					var dd := q.dot(fwd)
					lo = minf(lo, dd)
					hi = maxf(hi, dd)
					var sd := q.dot(side)
					slo = minf(slo, sd)
					shi = maxf(shi, sd)
				# platt på golvet (mattor): snittet ligger i bildens nederkant och syns inte
				if bb.size.y < 0.05:
					continue
				# över planet (en bit på båda sidor) och inom dukens bredd
				if lo < -0.005 and hi > 0.005 and shi > -half_w and slo < half_w and _cuts(m, near_c, fwd, side, half_w):
					found += 1
					print("%s / %s: %s (%s) skärs av dukens plan, %.2f m framför till %.2f m bakom" % [wname, String(v.get("name", "")), ob.name, kd, -lo, hi])
					break
	world.queue_free()
	await process_frame


## Trianglarna: går någon igenom planet med skärningen inom dukens bredd? (lådan ovan är bara ett förfilter)
static func _cuts(m: MeshInstance3D, c: Vector2, fwd: Vector2, side: Vector2, half_w: float) -> bool:
	var f := m.mesh.get_faces()
	var xf := m.global_transform
	for i: int in range(0, f.size() - 2, 3):
		var p := [xf * f[i], xf * f[i + 1], xf * f[i + 2]]
		var d := []
		for v: Vector3 in p:
			d.append((Vector2(v.x, v.z) - c).dot(fwd))
		for k: int in 3:
			var a: float = d[k]
			var b: float = d[(k + 1) % 3]
			if (a < -0.002 and b > 0.002) or (a > 0.002 and b < -0.002):
				var q: Vector3 = (p[k] as Vector3).lerp(p[(k + 1) % 3], a / (a - b))
				if absf((Vector2(q.x, q.z) - c).dot(side)) < half_w:
					return true
	return false
