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
	return g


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
	var p := c - dir * float(g["d"])
	var y := floor_y + float(g["eye"])
	return [Vector3(p.x, y, p.y), Vector3(p.x + dir.x, y, p.y + dir.y)]


## Ställer kameran som skyttens öga genom duken (asymmetrisk frustum). Fönstrets form avgör om det syns lite
## mer på sidorna eller upptill; skalan i dukens plan är alltid 1:1 och hela duken syns.
static func apply(cam: Camera3D, g: Dictionary, aspect: float) -> void:
	var d := float(g["d"])
	var near := maxf(0.05, d - 0.03)
	var k := near / d
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.near = near
	cam.far = maxf(cam.far, 60.0)
	var w := float(g["w"])
	var h := float(g["h"])
	if aspect >= w / h:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.size = h * k
	else:
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = w * k
	var mid := float(g["bottom"]) + h * 0.5
	cam.frustum_offset = Vector2(0.0, (mid - float(g["eye"])) * k)


## Tillbaka till vanlig kamera.
static func clear(cam: Camera3D, fov: float = 70.0) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.near = 0.1
	cam.frustum_offset = Vector2.ZERO


## Skottet börjar i dukens plan (inte i ögat): väggar mellan skytten och duken träffas aldrig.
static func shot_origin(cam: Camera3D, g: Dictionary, o: Vector3, dir: Vector3) -> Vector3:
	var fwd := -cam.global_transform.basis.z
	var along := dir.dot(fwd)
	if along < 0.05:
		return o
	return o + dir * ((float(g["d"]) - 0.02) / along)


## Var på duken (i cm från nederkanten till vänster) en skärmpunkt hamnar; för att koppla skjutbanans
## träffkoordinater till spelet och tvärtom.
static func screen_point_cm(cam: Camera3D, g: Dictionary, screen: Vector2) -> Vector2:
	var o := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var fwd := -cam.global_transform.basis.z
	var p := o + dir * (float(g["d"]) / maxf(0.01, dir.dot(fwd)))
	var local := cam.global_transform.affine_inverse() * p
	var bottom := float(g["bottom"]) - float(g["eye"])
	return Vector2((local.x + float(g["w"]) * 0.5) * 100.0, (local.y - bottom) * 100.0)
