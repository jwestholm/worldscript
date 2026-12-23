extends RefCounted
## Skuggfigur som entitet (stående, t.ex. i en värld). Händelseregissören skapar den direkt ur figure.gd.


func node(_e: Dictionary, _p: Dictionary, _style: Object, _ctx: Object) -> Node3D:
	return preload("res://content/kinds/shadow_figure/figure.gd").new()
