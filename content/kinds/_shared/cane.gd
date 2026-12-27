extends RefCounted
## Rottingram, flätning och lösa dynor för sittmöbler. Ryggen vetter mot -z.
const F = preload("res://content/kinds/_shared/furn.gd")

const CUSHION := Color(0.13, 0.24, 0.44)
const CANE := Color(0.68, 0.46, 0.25)


## Två diagonala riktningar växlar över och under vid varje korsning.
## point(u, v) anger ytan i meter, normal anger riktningen ut ur den.
static func weave(st: SurfaceTool, size: Vector2, point: Callable, normal: Vector3,
		color: Color, spacing: float = 0.043, radius: float = 0.003) -> void:
	var count: int = ceili((size.x + size.y) / spacing)
	for slope: float in [-1.0, 1.0]:
		for i: int in range(-count, count + 1):
			var offset: float = float(i) * spacing
			# u = offset + slope * v, klippt till panelens båda kanter.
			var a: float = maxf(0.0, offset - size.x if slope < 0.0 else -offset)
			var b: float = minf(size.y, offset if slope < 0.0 else size.x - offset)
			if b - a < 0.001:
				continue
			var segments: int = maxi(1, ceili((b - a) * 4.0 / spacing))
			var strand: Array = []
			for j: int in range(segments + 1):
				var v: float = lerpf(a, b, float(j) / segments)
				var u: float = offset + slope * v
				var crossing: float = cos(TAU * v / spacing)
				var p: Vector3 = point.call(u, v)
				strand.append(p + normal * (slope * radius * 1.15 * crossing))
			F.rod(st, strand, radius, color.lightened(0.08) if slope > 0.0 else color, 5)


static func frame(surfaces: Dictionary, width: float, depth: float, seats: int, cushion: Color) -> void:
	var wood: SurfaceTool = surfaces["wood"]
	var cloth: SurfaceTool = surfaces["cloth"]
	var hw: float = width * 0.5 - 0.038
	var hd: float = depth * 0.5 - 0.052
	var skirt: Callable = func(u: float, v: float) -> Vector3:
		return Vector3(u - hw, 0.22 + v, hd + 0.026 * sin(PI * u / (2.0 * hw)))
	var back: Callable = func(u: float, v: float) -> Vector3:
		var arch: float = sin(PI * u / (2.0 * hw))
		var t: float = v / 0.47
		return Vector3(u - hw, 0.41 + v + 0.09 * t * arch, -hd - 0.035 * arch - 0.06 * t)
	for panel: Array in [[skirt, 0.15], [back, 0.47]]:
		var point: Callable = panel[0]
		var height: float = panel[1]
		weave(wood, Vector2(hw * 2.0, height), point, Vector3.BACK, CANE)
		for y: float in [0.0, height]:
			var rail: Array = []
			for i: int in range(17):
				rail.append(point.call(hw * float(i) / 8.0, y))
			F.rod(wood, rail, 0.017, CANE.darkened(0.1), 9)
	for side: float in [-1.0, 1.0]:
		var edge: float = 0.0 if side < 0.0 else hw * 2.0
		F.rod(wood, [Vector3(side * (hw + 0.02), 0.016, -hd + 0.035),
			back.call(edge, 0.0), back.call(edge, 0.47)], 0.021, CANE, 9)
		var arm: Array = [Vector3(side * (hw + 0.025), 0.016, hd - 0.025),
			Vector3(side * hw, 0.37, hd), Vector3(side * hw, 0.61, hd - 0.045)]
		for i: int in range(1, 13):
			var t: float = float(i) / 12.0
			arm.append(Vector3(side * (hw + 0.012 * sin(PI * t)), 0.61 + 0.055 * sin(PI * t) + 0.09 * t, lerpf(hd - 0.045, -hd - 0.036, t)))
		F.rod(wood, arm, 0.021, CANE, 9)
		F.rod(wood, [Vector3(side * hw, 0.35, -hd), Vector3(side * hw, 0.35, hd)], 0.016, CANE, 8)
	var pitch: float = hw * 2.0 / seats
	for i: int in range(seats):
		var x: float = -hw + pitch * (float(i) + 0.5)
		var fabric: Callable = func(q: Vector3) -> Color: return _jacquard(q, cushion)
		F.cushion(cloth, Vector3(x, 0.408, 0.043), Vector3(pitch * 0.5 - 0.009, 0.061, hd - 0.05), 0.04,
			{"col": cushion, "col_fn": fabric, "dens": 63.0, "puff": 0.013})
		F.cushion(cloth, Vector3(x, 0.613, -hd + 0.045), Vector3(pitch * 0.5 - 0.014, 0.153, 0.06), 0.045,
			{"col": cushion, "col_fn": fabric, "dens": 63.0, "puff_z": 0.018, "basis": Basis(Vector3.RIGHT, -0.15)})


static func _jacquard(q: Vector3, base: Color) -> Color:
	var x: float = absf(fposmod(q.x + 0.055, 0.11) - 0.055) / 0.055
	var y: float = absf(fposmod(q.y + q.z + 0.055, 0.11) - 0.055) / 0.055
	var diamond: float = x + y
	var gold: Color = Color(0.78, 0.6, 0.29)
	var motif: float = 1.0 - smoothstep(0.09, 0.27, absf(diamond - 0.66))
	var center: float = 1.0 - smoothstep(0.10, 0.29, diamond)
	return base.lerp(gold, maxf(motif * 0.72, center))
