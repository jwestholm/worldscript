extends RefCounted
## Målar text i en bild som med pensel eller sprayburk: ett eget streckteckensnitt (handritade linjer), penselstämplar
## längs strecken med ojämn tjocklek och darr, rinningar nedåt, sprayslöja runt, eller ristade tunna streck.
## Stilar: 0 spray, 1 blod (tjock pensel, mycket rinningar), 2 hastig spray (lutande, tunn), 3 ristat (repor i färgen).

# Tecken på ett rutnät 0..4 (x) och 0..6 (y uppåt). Varje tecken: lista med streck, varje streck: punkter.
const G := {
	"A": [[[0, 0], [2, 6], [4, 0]], [[0.8, 2.3], [3.2, 2.3]]],
	"B": [[[0, 0], [0, 6], [3, 6], [3.8, 5], [3, 3.2], [0, 3.2]], [[3, 3.2], [4, 2], [3.2, 0], [0, 0]]],
	"C": [[[4, 5.2], [3, 6], [1, 6], [0, 4.5], [0, 1.5], [1, 0], [3, 0], [4, 0.8]]],
	"D": [[[0, 0], [0, 6], [2.5, 6], [4, 4.2], [4, 1.8], [2.5, 0], [0, 0]]],
	"E": [[[4, 6], [0, 6], [0, 0], [4, 0]], [[0, 3.1], [3, 3.1]]],
	"F": [[[4, 6], [0, 6], [0, 0]], [[0, 3.1], [3, 3.1]]],
	"G": [[[4, 5.2], [3, 6], [1, 6], [0, 4.5], [0, 1.5], [1, 0], [3, 0], [4, 1], [4, 2.6], [2.3, 2.6]]],
	"H": [[[0, 0], [0, 6]], [[4, 0], [4, 6]], [[0, 3], [4, 3]]],
	"I": [[[2, 0], [2, 6]], [[1, 6], [3, 6]], [[1, 0], [3, 0]]],
	"J": [[[3.5, 6], [3.5, 1.2], [2.6, 0], [1, 0], [0, 1.2]]],
	"K": [[[0, 0], [0, 6]], [[4, 6], [0, 2.4]], [[1.2, 3.4], [4, 0]]],
	"L": [[[0, 6], [0, 0], [4, 0]]],
	"M": [[[0, 0], [0, 6], [2, 2.6], [4, 6], [4, 0]]],
	"N": [[[0, 0], [0, 6], [4, 0], [4, 6]]],
	"O": [[[1, 0], [0, 1.5], [0, 4.5], [1, 6], [3, 6], [4, 4.5], [4, 1.5], [3, 0], [1, 0]]],
	"P": [[[0, 0], [0, 6], [3, 6], [4, 5], [4, 3.9], [3, 2.9], [0, 2.9]]],
	"Q": [[[1, 0], [0, 1.5], [0, 4.5], [1, 6], [3, 6], [4, 4.5], [4, 1.5], [3, 0], [1, 0]], [[2.5, 1.5], [4.3, -0.5]]],
	"R": [[[0, 0], [0, 6], [3, 6], [4, 5], [4, 3.9], [3, 2.9], [0, 2.9]], [[1.8, 2.9], [4, 0]]],
	"S": [[[4, 5.2], [3, 6], [1, 6], [0, 5], [0.4, 3.6], [3.6, 2.5], [4, 1], [3, 0], [1, 0], [0, 0.8]]],
	"T": [[[0, 6], [4, 6]], [[2, 6], [2, 0]]],
	"U": [[[0, 6], [0, 1.3], [1, 0], [3, 0], [4, 1.3], [4, 6]]],
	"V": [[[0, 6], [2, 0], [4, 6]]],
	"W": [[[0, 6], [1, 0], [2, 3.6], [3, 0], [4, 6]]],
	"X": [[[0, 6], [4, 0]], [[4, 6], [0, 0]]],
	"Y": [[[0, 6], [2, 3]], [[4, 6], [2, 3], [2, 0]]],
	"Z": [[[0, 6], [4, 6], [0, 0], [4, 0]]],
	"Å": [[[0, 0], [2, 5.2], [4, 0]], [[0.8, 2.1], [3.2, 2.1]], [[2, 6.1], [2.5, 6.6], [2, 7.1], [1.5, 6.6], [2, 6.1]]],
	"Ä": [[[0, 0], [2, 5.4], [4, 0]], [[0.8, 2.1], [3.2, 2.1]], [[1.1, 6.6], [1.2, 6.9]], [[2.9, 6.6], [3.0, 6.9]]],
	"Ö": [[[1, 0], [0, 1.3], [0, 4], [1, 5.3], [3, 5.3], [4, 4], [4, 1.3], [3, 0], [1, 0]], [[1.1, 6.4], [1.2, 6.8]], [[2.9, 6.4], [3.0, 6.8]]],
	"0": [[[1, 0], [0, 1.5], [0, 4.5], [1, 6], [3, 6], [4, 4.5], [4, 1.5], [3, 0], [1, 0]], [[3.6, 5], [0.4, 1]]],
	"1": [[[0.8, 4.6], [2.4, 6], [2.4, 0]], [[1, 0], [3.8, 0]]],
	"2": [[[0, 4.8], [1, 6], [3, 6], [4, 4.8], [3.6, 3.4], [0, 0], [4, 0]]],
	"3": [[[0, 5.2], [1, 6], [3, 6], [4, 5], [3, 3.3], [1.4, 3.3]], [[3, 3.3], [4, 2], [3.2, 0], [1, 0], [0, 0.8]]],
	"4": [[[3, 0], [3, 6], [0, 1.8], [4, 1.8]]],
	"5": [[[4, 6], [0.4, 6], [0, 3.4], [2.8, 3.6], [4, 2.4], [3.6, 0.6], [2.4, 0], [0.6, 0], [0, 0.8]]],
	"6": [[[3.6, 6], [1.6, 5.4], [0, 3], [0.2, 1], [1.4, 0], [3, 0], [4, 1.2], [3.8, 2.6], [2.4, 3.4], [0.4, 2.6]]],
	"7": [[[0, 6], [4, 6], [1.4, 0]], [[1, 3], [3.4, 3]]],
	"8": [[[2, 3.3], [0.5, 4.2], [0.7, 5.6], [2, 6], [3.3, 5.6], [3.5, 4.2], [2, 3.3], [0.2, 2.1], [0.6, 0.4], [2, 0], [3.4, 0.4], [3.8, 2.1], [2, 3.3]]],
	"9": [[[3.6, 3.4], [2, 2.8], [0.4, 3.6], [0.3, 5.2], [1.6, 6], [3, 5.8], [3.8, 4.4], [3.4, 1.6], [2, 0], [0.4, 0.2]]],
	"!": [[[2, 6], [2, 1.8]], [[2, 0.3], [2, 0]]],
	"?": [[[0, 4.8], [1, 6], [3, 6], [4, 4.8], [3.6, 3.6], [2, 2.6], [2, 1.6]], [[2, 0.3], [2, 0]]],
	"↓": [[[2, 6], [2, 0]], [[0.4, 1.8], [2, 0], [3.6, 1.8]]],
	"-": [[[0.5, 3], [3.5, 3]]],
	".": [[[2, 0.2], [2, 0]]],
	",": [[[2.2, 0.4], [1.6, -0.8]]],
	"|": [[[2, 0], [2, 6]]],
	"/": [[[0.2, -0.4], [3.8, 6.4]]],
	"+": [[[2, 0.8], [2, 5.2]], [[0, 3], [4, 3]]],
}

const PX := 22.0 # bildpunkter per rutnätsenhet


## -> [Image, bredd_m, höjd_m] för texten i storleken size_m (tecknets höjd).
static func render(text: String, style: int, col: Color, size_m: float, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var chars := text.to_upper()
	var adv := 5.2 if style != 2 else 4.6
	var units_w := 0.0
	for ch in chars:
		units_w += adv if ch != " " else 3.2
	var pad := 2.0
	var top := 9.0 if style == 1 else 3.0 # plats för rinningar nedåt (bilden: y nedåt)
	var w := int((units_w + pad * 2.0) * PX)
	var h := int((6.0 + pad + 1.6 + top) * PX)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(col.r, col.g, col.b, 0.0))
	var base_r: float = float({0: 1.15, 1: 1.6, 2: 0.8, 3: 0.32}.get(style, 1.0)) * PX * 0.28
	var brushes := _brushes(col, style)
	var x0 := pad
	var slant := rng.randf_range(-0.12, 0.18) if style != 2 else rng.randf_range(0.15, 0.35)
	var baseline_wave := rng.randf_range(0.0, 0.5)
	var ci := 0
	for ch in chars:
		if ch == " ":
			x0 += 3.2
			ci += 1
			continue
		var strokes: Array = G.get(ch, G["-"])
		var jx := rng.randf_range(-0.25, 0.25)
		var jy := rng.randf_range(-0.35, 0.35) + sin(ci * 0.7) * baseline_wave
		var sc := rng.randf_range(0.9, 1.1)
		var rot := rng.randf_range(-0.08, 0.08)
		for stroke in strokes:
			var pts: Array = []
			for q in stroke:
				var u := Vector2(float(q[0]) - 2.0, float(q[1]) - 3.0).rotated(rot) * sc + Vector2(2.0, 3.0)
				u.x += u.y * slant + x0 + jx + rng.randf_range(-0.12, 0.12)
				u.y += jy + rng.randf_range(-0.12, 0.12)
				# bildkoordinater: y nedåt, plats för rinningar under
				pts.append(Vector2(u.x * PX, (pad * 0.5 + 6.6 - u.y) * PX))
			_paint_stroke(img, pts, base_r, brushes, rng, style)
		x0 += adv
		ci += 1
	if style == 0 or style == 1 or style == 2:
		_drips(img, base_r, brushes, rng, style, h)
	var px_m := size_m / (6.0 * PX)
	return [img, w * px_m, h * px_m, (pad * 0.5 + 6.6 - 3.0) * PX * px_m] # sista: textens mitt räknat uppifrån


static func _brushes(col: Color, style: int) -> Array:
	var out: Array = []
	for r in [2, 3, 4, 6, 8, 11, 14, 18]:
		var d: int = int(r) * 2 + 1
		var b := Image.create(d, d, false, Image.FORMAT_RGBA8)
		var ri: int = int(r)
		for y in d:
			for x in d:
				var dd := Vector2(x - ri, y - ri).length() / ri
				var a := clampf(1.0 - dd, 0.0, 1.0)
				a = pow(a, 0.35) if style == 1 else (smoothstep(0.0, 0.6, a) if style != 3 else a)
				var c := col
				if style == 1:
					c = col.darkened(0.35 * dd) # blod: mörkare kanter där det torkat
				b.set_pixel(x, y, Color(c.r, c.g, c.b, a * (0.95 if style != 3 else 0.9)))
		out.append([r, b])
	# slöja: en stor, mycket svag fläck (sprayens dimma runt strecket)
	var mr := 9
	var mist := Image.create(mr * 2 + 1, mr * 2 + 1, false, Image.FORMAT_RGBA8)
	for y2 in mr * 2 + 1:
		for x2 in mr * 2 + 1:
			var dm := Vector2(x2 - mr, y2 - mr).length() / mr
			mist.set_pixel(x2, y2, Color(col.r, col.g, col.b, 0.07 * clampf(1.0 - dm, 0.0, 1.0)))
	out.append([-mr, mist])
	return out


static func _brush_for(brushes: Array, r: float) -> Array:
	var best: Array = brushes[0]
	for b in brushes:
		if int(b[0]) < 0:
			continue
		if absf(float(b[0]) - r) < absf(float(best[0]) - r):
			best = b
	return best


static func _stamp(img: Image, p: Vector2, r: float, brushes: Array) -> void:
	var b: Array = _brush_for(brushes, r)
	var bi: Image = b[1]
	var br: int = b[0]
	img.blend_rect(bi, Rect2i(0, 0, bi.get_width(), bi.get_height()), Vector2i(int(p.x) - br, int(p.y) - br))


static func _paint_stroke(img: Image, pts: Array, r0: float, brushes: Array, rng: RandomNumberGenerator, style: int) -> void:
	var press := rng.randf_range(0.85, 1.15)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ln := a.distance_to(b)
		var steps := maxi(1, int(ln / maxf(1.2, r0 * 0.35)))
		for s in steps + 1:
			var t := float(s) / steps
			var p := a.lerp(b, t)
			press = clampf(press + rng.randf_range(-0.06, 0.06), 0.6, 1.35)
			var r := r0 * press
			if style == 3:
				r = r0 * rng.randf_range(0.7, 1.2)
				p += Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
			_stamp(img, p, r, brushes)
			if style == 0 or style == 2:
				# sprayslöja: små prickar runt strecket
				if s % 2 == 0:
					var mist: Array = brushes[-1]
					var mi: Image = mist[1]
					var o := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r * 0.8
					img.blend_rect(mi, Rect2i(0, 0, mi.get_width(), mi.get_height()), Vector2i(int(p.x + o.x) + int(mist[0]), int(p.y + o.y) + int(mist[0])))
				if rng.randf() < 0.12:
					var o2 := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r * 2.2
					_stamp(img, p + o2, 1.0, brushes)


## Rinningar: från strecken längst ner rinner färgen nedåt och slutar i en droppe.
static func _drips(img: Image, r0: float, brushes: Array, rng: RandomNumberGenerator, style: int, h: int) -> void:
	var w := img.get_width()
	var n := int(w / (PX * (2.2 if style == 1 else 5.0)))
	for k in n:
		var x := rng.randi_range(int(PX), w - int(PX))
		# hitta färg i kolumnen (nedersta målade punkten)
		var y0 := -1
		for y in range(h - 1, 0, -2):
			if img.get_pixel(x, y).a > 0.5:
				y0 = y
				break
		if y0 < 0:
			continue
		var length := rng.randf_range(0.6, 1.0 if style != 1 else 7.0) * PX
		var r := r0 * rng.randf_range(0.25, 0.5)
		var y := float(y0)
		var xf := float(x)
		while y < y0 + length and y < h - r - 2:
			_stamp(img, Vector2(xf, y), r * (1.0 - 0.4 * (y - y0) / length), brushes)
			y += 1.5
			xf += rng.randf_range(-0.25, 0.25)
		_stamp(img, Vector2(xf, y), r * 1.3, brushes)
