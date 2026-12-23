extends RefCounted
## Graffiti: målad text som projiceras på väggen (Decal), så att färgen följer väggens yta, flagor och ljus.
## Lokalt: +z ut från väggen, origo på väggytan i textens mitt. Bilden målas av paint.gd (penseldrag,
## rinningar, sprayslöja) och delas mellan lika texter i samma stil.

const Paint = preload("res://content/kinds/graffiti/paint.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var c: Array = p["color"]
	var col := Color(c[0], c[1], c[2])
	var st := int(p["style"])
	var size: float = p["size"]
	var key := "graffiti:%s:%d:%s:%d" % [p["text"], st, col.to_html(false), int(e.get("variant", 0))]
	var res: Array = style.cached(key, func() -> Array:
		var r: Array = Paint.render(p["text"], st, col, 1.0, hash(key))
		var tex := ImageTexture.create_from_image(r[0])
		return [tex, r[1], r[2], r[3]])
	var w: float = float(res[1]) * size
	var h: float = float(res[2]) * size
	var mid_from_top: float = float(res[3]) * size
	var d := Decal.new()
	d.texture_albedo = res[0]
	d.size = Vector3(w, 0.3, h)
	d.rotation.x = PI * 0.5 # projicera längs -z, in i väggen
	# textens mitt i origo: bilden har plats för rinningar nedanför
	# bildens överkant pekar uppåt (+y) efter vridningen: textens mitt ligger mid_from_top under överkanten
	d.position = Vector3(0, mid_from_top - h * 0.5, 0)
	var dr := Node3D.new()
	dr.rotation.z = float(p["slant"])
	dr.add_child(d)
	root.add_child(dr)
	d.albedo_mix = 1.0
	d.modulate = Color(1, 1, 1, float(p.get("opacity", 0.92)))
	d.normal_fade = 0.6
	d.upper_fade = 0.0
	d.lower_fade = 0.0
	d.cull_mask = 1
	return root


## Hur bred texten blir i meter (för generatorn).
static func width_of(text: String, size: float) -> float:
	var units := 0.0
	for ch in text:
		units += 5.2 if ch != " " else 3.2
	return (units + 4.0) / 6.0 * size
