extends RefCounted
## Mått som delas av planlösningen och det ritade byggnadsskalet.

const OVERHANG := 0.55
const EAVE_PAD := 0.30
const EAVE_DROP := 0.35
const LINING_GAP := 0.03


static func rect(coords: Array, origin := Vector2.ZERO) -> Rect2:
	var a := Vector2(coords[0], coords[1])
	var b := Vector2(coords[2], coords[3])
	return Rect2(origin + a, b - a)


## Fotavtrycket där takfallet ligger minst på den önskade höjden.
## Ett sadeltak dras in tvärs nocken, ett valmat tak från alla fyra sidor.
static func cover_at(block: Dictionary, eaves: float, y: float) -> Rect2:
	var bounds := rect(block["rect"]).grow(OVERHANG)
	var need := y - (eaves + float(block.get("lift", 0.0)) - EAVE_DROP)
	if need <= 0.0:
		return bounds
	var pitch := float(block.get("pitch", 0.85))
	if pitch <= 0.0:
		return Rect2()
	var inset := need / pitch
	var ridge: String = block.get("ridge", "")
	if ridge != "z":
		bounds = bounds.grow_individual(0.0, -inset, 0.0, -inset)
	if ridge != "x":
		bounds = bounds.grow_individual(-inset, 0.0, -inset, 0.0)
	return bounds if bounds.size.x > 0.0 and bounds.size.y > 0.0 else Rect2()


## Minsta höjden av ett obrutet takfall över en rektangel.
static func lowest_over(block: Dictionary, eaves: float, area: Rect2) -> float:
	var bounds := rect(block["rect"]).grow(OVERHANG)
	var dx := minf(area.position.x - bounds.position.x, bounds.end.x - area.end.x)
	var dz := minf(area.position.y - bounds.position.y, bounds.end.y - area.end.y)
	var ridge: String = block.get("ridge", "")
	var inset := dz if ridge == "x" else (dx if ridge == "z" else minf(dx, dz))
	return eaves + float(block.get("lift", 0.0)) - EAVE_DROP + float(block.get("pitch", 0.85)) * maxf(0.0, inset)
