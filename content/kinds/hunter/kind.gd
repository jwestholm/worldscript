extends RefCounted
## Jägare: procedurell humanoid (rig.gd) i rutig flanellskjorta, jeans, mössa och kängor,
## med jaktgevär på ryggen. Ersätts senare av MPFB-modell + CC0-animationer (se ADR).

const Rig = preload("res://content/kinds/hunter/rig.gd")


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var rig := Rig.new()
	rig.build(style, p)
	return rig
