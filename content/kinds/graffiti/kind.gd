extends RefCounted
## Graffiti: en text i en graffitistil, projicerad på väggen (Decal) så att färgen följer väggens yta, flagor
## och ljus. Lokalt: +z ut från väggen, origo på väggytan i textens mitt.
## Bokstäverna blir penseldrag i motorns lettering.gd; bilden målas på grafikkortet av painter.gd efter
## bygget (meta "paint_job"), och delas mellan lika texter i samma stil.

const Lettering = preload("res://engine/presentation/lettering.gd")
const Catalog = preload("res://engine/core/catalog.gd")


static func spec_for(p: Dictionary) -> Dictionary:
	var cat: Object = Catalog.shared()
	var st: Dictionary = cat.get_entry(cat.resolve(String(p.get("style_id", "graffiti_style.message")), "graffiti_style"))
	var pals: Array = st.get("palettes", [{}])
	var pal: Dictionary = pals[int(p.get("palette", 0)) % pals.size()]
	return Lettering.build(String(p["text"]), st, pal, int(p.get("seed", 1)))


## Storlek i meter (bredd, höjd) för en text i en stil.
static func size_of(p: Dictionary) -> Vector2:
	var sp := spec_for(p)
	var k: float = float(sp["unit_m"]) * float(p.get("size", 0.25))
	return Vector2(float(sp["w"]) * k, float(sp["h"]) * k)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var key := "graffiti:%s:%s:%d:%d" % [p["text"], p.get("style_id", ""), int(p.get("palette", 0)), int(p.get("seed", 1))]
	var sp: Dictionary = style.cached(key, func() -> Dictionary: return spec_for(p))
	var k: float = float(sp["unit_m"]) * float(p["size"])
	var w: float = float(sp["w"]) * k
	var h: float = float(sp["h"]) * k
	var mid_from_top: float = float(sp["mid"]) * k
	var d := Decal.new()
	d.size = Vector3(w, 0.3, h)
	d.rotation.x = PI * 0.5 # projicera längs -z, in i väggen
	# textens mitt i origo (bilden har plats för rinningar nedanför)
	d.position = Vector3(0, mid_from_top - h * 0.5, 0)
	d.set_meta("paint_job", {"key": key, "spec": sp, "prop": "texture_albedo"})
	var dr := Node3D.new()
	dr.rotation.z = float(p["slant"])
	dr.add_child(d)
	root.add_child(dr)
	d.albedo_mix = 1.0
	# sprayfärg på en gammal vägg är aldrig helt vit: damm och år drar ner den
	d.modulate = Color(0.8, 0.79, 0.76, float(p.get("opacity", 0.92)))
	d.normal_fade = 0.6
	d.upper_fade = 0.0
	d.lower_fade = 0.0
	d.cull_mask = 1
	d.sorting_offset = float(e.get("variant", 0)) * 0.01
	return root
