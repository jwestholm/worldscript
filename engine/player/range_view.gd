extends RefCounted
## Skjutbanevy: kameran är skytten och bilden är duken. Skytten står wall_distance_m från duken; duken är
## screen_w_cm x screen_h_cm och dess nederkant sitter screen_bottom_cm över golvet (golvet = 0). Ögat sitter
## på eye_cm och tittar vinkelrätt mot duken. I dukens plan är skalan 1:1 (en meter i världen är en meter på
## duken); längre bort krymper allt med wall_distance / avstånd, precis som på banan.
##
## demo.json: "range": {"wall_distance_m": 6.3, "screen_w_cm": 90, "screen_h_cm": 70, "screen_bottom_cm": 105,
##   "eye_cm": 140}   (eye_cm utelämnat = dukens mitt, horisonten mitt i bilden)
## En vy: {"name": ..., "screen": [x, z], "toward": [x, z]} där screen är dukens mittpunkt på golvet i världen
## och toward en punkt som skytten tittar mot (bara riktningen räknas). Allt närmare skytten än duken syns
## inte (väggen och korridoren mellan skytten och duken), och skotten börjar i dukens plan.


static func geometry(demo: Dictionary) -> Dictionary:
	var r: Dictionary = demo.get("range", {})
	if r.is_empty():
		return {}
	var g := {
		"d": float(r.get("wall_distance_m", 6.3)),
		"w": float(r.get("screen_w_cm", 90.0)) / 100.0,
		"h": float(r.get("screen_h_cm", 70.0)) / 100.0,
		"bottom": float(r.get("screen_bottom_cm", 105.0)) / 100.0,
	}
	g["eye"] = float(r.get("eye_cm", (float(g["bottom"]) + float(g["h"]) * 0.5) * 100.0)) / 100.0
	# scale > 1: rummet syns mindre än 1:1 (hela det möblerade rummet ryms på duken). Skytten tittar
	# fortfarande med sina riktiga vinklar (samma horisont och perspektiv), bara längre bort i världen.
	g["scale"] = maxf(0.1, float(r.get("scale", 1.0)))
	# screen_on_floor: dukens nederkant är golvet i dukens plan (bilden blir rummets tvärsnitt från golvet
	# och uppåt, som när man står direkt innanför). Annars sitter duken 105 cm upp som på banan.
	g["on_floor"] = bool(r.get("screen_on_floor", false))
	# med screen_on_floor: dukens nederkant så här högt över golvet (smala rum med liten skala, där
	# tvärsnittet annars bara blir golv och möbler)
	g["floor_bottom"] = float(r.get("screen_bottom_m", 0.0))
	# view_m: kamerans avstånd till dukens plan i världen (vanligt foto: 3–4 m, ~45–50° synvinkel). Utelämnat =
	# wall_distance x scale, dvs skyttens riktiga vinklar. Ögat sitter då i rummets egen skala (eye_cm).
	g["view_m"] = float(r.get("view_m", 0.0))
	return g


static func _dist(g: Dictionary) -> float:
	var vm := float(g.get("view_m", 0.0))
	return vm if vm > 0.0 else float(g["d"]) * float(g.get("scale", 1.0))


## En vy kan ha egen skala ("scale" i vyn).
static func for_view(g: Dictionary, v: Dictionary) -> Dictionary:
	if g.is_empty() or not (v.has("scale") or v.has("screen_on_floor") or v.has("view_m") or v.has("screen_bottom_m")):
		return g
	var g2 := g.duplicate()
	g2["scale"] = maxf(0.1, float(v["scale"]))
	if v.has("screen_on_floor"):
		g2["on_floor"] = bool(v["screen_on_floor"])
	if v.has("view_m"):
		g2["view_m"] = float(v["view_m"])
	if v.has("screen_bottom_m"):
		g2["floor_bottom"] = float(v["screen_bottom_m"])
	return g2


## [kamerans position, punkt att titta mot] för en vy med "screen" och "toward"; [] om vyn inte är en dukvy.
static func pose(v: Dictionary, g: Dictionary, floor_y: float = 0.0) -> Array:
	if g.is_empty() or not v.has("screen"):
		return []
	var s: Array = v["screen"]
	var c := Vector2(float(s[0]), float(s[1]))
	var t: Array = v.get("toward", [c.x, c.y - 1.0])
	var dir := (Vector2(float(t[0]), float(t[1])) - c).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(0, -1)
	var p := c - dir * _dist(g)
	var y := floor_y + float(g["eye"])
	return [Vector3(p.x, y, p.y), Vector3(p.x + dir.x, y, p.y + dir.y)]


## Ställer kameran som skyttens öga genom duken (asymmetrisk frustum). Fönstrets form avgör om det syns lite
## mer på sidorna eller upptill; skalan i dukens plan är alltid 1:1 och hela duken syns.
static func apply(cam: Camera3D, g: Dictionary, aspect: float) -> void:
	var sc := float(g.get("scale", 1.0))
	var d := _dist(g)
	var near := maxf(0.05, d - 0.03)
	var k := near / d
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.near = near
	cam.far = maxf(cam.far, d + 60.0)
	var w := float(g["w"]) * sc
	var h := float(g["h"]) * sc
	if aspect >= w / h:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.size = h * k
	else:
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = w * k
	var eye := float(g["eye"])
	# dukens mitt i världen: på golvet = halva tvärsnittet; annars skalat kring ögat (1:1 när scale = 1)
	var mid := float(g.get("floor_bottom", 0.0)) + h * 0.5 if bool(g.get("on_floor", false)) else eye + (float(g["bottom"]) + float(g["h"]) * 0.5 - eye) * sc
	cam.frustum_offset = Vector2(0.0, (mid - eye) * k)


## Tillbaka till vanlig kamera.
static func clear(cam: Camera3D, fov: float = 70.0) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.near = 0.1
	cam.frustum_offset = Vector2.ZERO


## Strålen genom en skärmpunkt: [början i dukens plan, riktning]. Räknas här eftersom Camera3D:s
## project_ray_normal inte tar med frustum_offset (skotten hamnade för högt när ögat inte är dukens mitt).
static func ray(cam: Camera3D, g: Dictionary, screen: Vector2, vp_size: Vector2) -> Array:
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var hn := cam.size
	var wn := cam.size * aspect
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		wn = cam.size
		hn = cam.size / aspect
	var x := (screen.x / maxf(1.0, vp_size.x) - 0.5) * wn + cam.frustum_offset.x
	var y := (0.5 - screen.y / maxf(1.0, vp_size.y)) * hn + cam.frustum_offset.y
	var dir := (cam.global_transform.basis * Vector3(x, y, -cam.near)).normalized()
	var o := cam.global_position
	return [shot_origin(cam, g, o, dir), dir]


## Punkten i världen bakom en skärmpunkt, depth meter framför kameran (längs dess blickriktning). Som Camera3D:s
## project_position, men med frustum_offset (den tar inte med förskjutningen: i skjutbanevyn hamnade det som ett
## spel ställde på en skärmpunkt för högt). Vanlig perspektivkamera: project_position.
static func point(cam: Camera3D, screen: Vector2, vp_size: Vector2, depth: float) -> Vector3:
	if cam.projection != Camera3D.PROJECTION_FRUSTUM:
		return cam.project_position(screen, depth)
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var hn := cam.size
	var wn := cam.size * aspect
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		wn = cam.size
		hn = cam.size / aspect
	var x := (screen.x / maxf(1.0, vp_size.x) - 0.5) * wn + cam.frustum_offset.x
	var y := (0.5 - screen.y / maxf(1.0, vp_size.y)) * hn + cam.frustum_offset.y
	return cam.global_transform * (Vector3(x, y, -cam.near) * (depth / maxf(cam.near, 1e-4)))


## Skottet börjar i dukens plan (inte i ögat): väggar mellan skytten och duken träffas aldrig.
static func shot_origin(cam: Camera3D, g: Dictionary, o: Vector3, dir: Vector3) -> Vector3:
	var fwd := -cam.global_transform.basis.z
	var along := dir.dot(fwd)
	if along < 0.05:
		return o
	return o + dir * ((_dist(g) - 0.02) / along)


## Var på duken (i cm från nederkanten till vänster) en skärmpunkt hamnar; för att koppla skjutbanans
## träffkoordinater till spelet och tvärtom.
static func screen_point_cm(cam: Camera3D, g: Dictionary, screen: Vector2) -> Vector2:
	var o := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var fwd := -cam.global_transform.basis.z
	var sc := float(g.get("scale", 1.0))
	var p := o + dir * (_dist(g) / maxf(0.01, dir.dot(fwd)))
	var local := cam.global_transform.affine_inverse() * p
	var bottom := (float(g["bottom"]) - float(g["eye"])) * sc
	return Vector2((local.x / sc + float(g["w"]) * 0.5) * 100.0, (local.y - bottom) / sc * 100.0)
