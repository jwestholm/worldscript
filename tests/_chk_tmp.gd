extends SceneTree
func _init() -> void:
	for k in ["rocking_chair", "curtains", "rug", "rural_house"]:
		print(k, " ", (load("res://content/kinds/%s/kind.gd" % k) as GDScript).can_instantiate())
	for p in ["res://content/kinds/_shared/haunt_node.gd", "res://content/generators/interior.furnish/generator.gd", "res://content/kinds/building_shell/kind.gd"]:
		print(p, " ", (load(p) as GDScript).can_instantiate())
	quit()
