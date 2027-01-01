extends Node3D
## Tillståndet använder samma del-id:n som världsdokumentet.

var coach: Node3D
var dirty := false
var broken_windows: Array = []
var broken_lights: Array = []
var wheel_radius: float
var wheel_x: float
var wheelbase: float

var hinges := {}
var wheels := {}
var _motion := {}


## 0 stängd, 1 helt öppen. Avbruten animation fortsätter från dörrens aktuella vinkel.
func set_door(id: String, amount: float, duration_s: float = 0.35) -> bool:
	var hinge: Node3D = hinges.get(id)
	if hinge == null or not is_finite(amount):
		return false
	if _motion.has(id):
		(_motion[id] as Tween).kill()
		_motion.erase(id)
	# Framåt är +Z, så bilens vänstra sida har positivt X.
	var angle := clampf(amount, 0.0, 1.0) * _door_limit(id)
	if duration_s <= 0.0 or not is_inside_tree():
		hinge.rotation.y = angle
	else:
		var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(hinge, "rotation:y", angle, duration_s)
		_motion[id] = tween
		tween.finished.connect(func() -> void: _motion.erase(id))
	return true


func get_state() -> Dictionary:
	var doors := {}
	var flats: Array = []
	for id: String in hinges:
		doors[id] = clampf((hinges[id] as Node3D).rotation.y / _door_limit(id), 0.0, 1.0)
	for id: String in wheels:
		if bool(wheels[id]["flat"]):
			flats.append(id)
	return {"dirty": dirty, "doors": doors, "flat_tires": flats,
		"broken_windows": broken_windows.duplicate(), "broken_lights": broken_lights.duplicate()}


func on_breakable_hit(hit: Dictionary) -> void:
	if not hit["broke"]:
		return
	var surface: String = hit["surface"]
	var id := surface.get_slice("_", 1)
	match surface.get_slice("_", 0):
		"tyre":
			puncture(id)
		"glass":
			if not id in broken_windows:
				broken_windows.append(id)
		"lens":
			if not id in broken_lights:
				broken_lights.append(id)


func _settle_suspension() -> void:
	# Anpassa karossens höjd, krängning och nigning efter hjulens fyra stödhöjder.
	var drop := wheel_radius * 0.24
	var fl := drop if wheels["fl"]["flat"] else 0.0
	var fr := drop if wheels["fr"]["flat"] else 0.0
	var rl := drop if wheels["rl"]["flat"] else 0.0
	var rr := drop if wheels["rr"]["flat"] else 0.0
	coach.rotation.z = atan2((fr + rr - fl - rl) * 0.5, 2.0 * wheel_x)
	coach.rotation.x = atan2((fl + fr - rl - rr) * 0.5, wheelbase)
	coach.position.y = -(fl + fr + rl + rr) * 0.25


func puncture(id: String) -> void:
	if not wheels.has(id):
		return
	var wheel: Dictionary = wheels[id]
	if wheel["flat"]:
		return
	wheel["flat"] = true
	(wheel["tyre"] as MeshInstance3D).mesh = wheel["deflated"]
	(wheel["hub"] as Node3D).position.y = wheel_radius * 0.76
	_settle_suspension()


static func _door_limit(id: String) -> float:
	return -1.12 if id.ends_with("l") else 1.12
