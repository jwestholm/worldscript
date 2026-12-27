extends RefCounted
## Fiende: jägarens rigg (content/kinds/hunter/rig.gd) i blågrått stadskamouflage med hjälm och geväret i händerna.
## Inte mörka kläder med flit: på en skjutbana ska kameran se kulhålen i figuren (skjutbanans färgguide).

const Rig = preload("res://content/kinds/hunter/rig.gd")
const DEFAULTS := {"outfit": "urban", "hat": "helmet", "carry": "hands", "rifle": true}


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var q := DEFAULTS.duplicate()
	q.merge(p, true)
	var rig := Rig.new()
	rig.build(style, q)
	return rig
