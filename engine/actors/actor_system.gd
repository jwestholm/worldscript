extends RefCounted
## Skapar aktörer ur de byggda noderna (gruppen "Actors") och kör deras beteenden.

const Catalog = preload("res://engine/core/catalog.gd")
const Schema = preload("res://engine/core/schema.gd")
const Actor = preload("res://engine/actors/actor.gd")

var actors := {}


func setup(world_root: Node3D, ctx: Object) -> void:
	actors.clear()
	var cat: Object = Catalog.shared()
	var group := world_root.get_node_or_null("Actors")
	if group == null:
		return
	for n in group.get_children():
		var e: Dictionary = n.get_meta("entity", {})
		if e.is_empty():
			continue
		var a := Actor.new(e, n, ctx)
		var bid: String = cat.resolve(String(e.get("data", {}).get("behavior", "")), "behavior")
		if bid != "":
			a.behavior = cat.instance(bid)
			var params := Schema.with_defaults(e["data"].get("behavior_params", {}), cat.get_entry(bid).get("params", {}))
			a.behavior.setup(a, params)
		actors[a.id] = a


func get_actor(id: String) -> Object:
	return actors.get(id, null)


func tick(delta: float, player_pos: Vector3) -> void:
	for id in actors:
		actors[id].tick(delta, player_pos)
