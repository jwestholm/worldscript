extends RefCounted

const Builder = preload("res://content/kinds/car/builder.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Builder.new().build(String(e.get("id", "")), p, style)
