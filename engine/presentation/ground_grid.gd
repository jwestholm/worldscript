extends RefCounted
## Markrutnät från terrängbygget (presentation): höjd som den ritas, krontäthet och närmaste yta
## per hörn. Dekor läser härifrån i stället för att fråga världskontexten igen.

var x0 := 0.0
var step := 1.0
var n := 0
var h := PackedFloat32Array()
var canopy := PackedFloat32Array()
var stype: Array = []        # ytans typ per hörn ("" = ingen)
var sdist := PackedFloat32Array()
var swidth := PackedFloat32Array()
var sarea := PackedByteArray()


func _cell(x: float, z: float) -> Array:
	var fx := clampf((x - x0) / step, 0.0, float(n - 1) - 0.001)
	var fz := clampf((z - x0) / step, 0.0, float(n - 1) - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	return [ix, iz, fx - ix, fz - iz]


func _bilin(a: PackedFloat32Array, c: Array) -> float:
	var i: int = c[1] * n + c[0]
	var u: float = c[2]
	var v: float = c[3]
	return lerpf(lerpf(a[i], a[i + 1], u), lerpf(a[i + n], a[i + n + 1], u), v)


func height(x: float, z: float) -> float:
	return _bilin(h, _cell(x, z))


func canopy_at(x: float, z: float) -> float:
	return _bilin(canopy, _cell(x, z))


## Som WorldContext.nearest_surface: [typ, signerat avstånd, bredd, område?].
## Avståndet interpoleras när alla fyra hörn har samma yta.
func surface(x: float, z: float) -> Array:
	var c := _cell(x, z)
	var i: int = c[1] * n + c[0]
	var t: String = stype[i]
	var same: bool = stype[i + 1] == t and stype[i + n] == t and stype[i + n + 1] == t
	var k := i
	if not same:
		k = (c[1] + (1 if c[3] > 0.5 else 0)) * n + c[0] + (1 if c[2] > 0.5 else 0)
		t = stype[k]
	var d := _bilin(sdist, c) if same else sdist[k]
	return [t, d, swidth[k], sarea[k] == 1]
