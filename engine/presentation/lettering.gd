extends RefCounted
## Bokstäver som penseldrag (motor): text + stil -> vektorbeskrivning (linjer, prickar, ytor i bildpunkter) som
## painter.gd målar på grafikkortet. Används för graffiti, skyltar, krita, handskrift.
##
## Stilen är text (content/graffiti_styles/*.json), se docs/graffiti.md. Fält:
##   form: "tag" | "bubble" | "block" | "scrawl" | "stencil" | "scratch"
##   width (enheter, bokstaven är 6 hög), advance, overlap, slant [min,max], bounce, jitter, rot, scale_jitter
##   connect (tag: bokstäverna binds ihop), flourish (svans på sista), underline, smooth (rundning, varv)
##   outline (enheter), shadow [dx, dy] (3D-skugga), highlight (glansstreck), drips [antal per bokstav, längd min, max]
##   soft (spraykant 0..1), grain (korn 0..1), mist (slöja 0..1), cap "round"|"box", taper (tunna ut i ändarna)
##   fill_split (två färger: övre/nedre), stars (glans-stjärnor), arrows (pilar på ändarna)
## Färger: {fill, fill2, outline, shadow, highlight} i [r,g,b].

const PX := 18.0 # bildpunkter per enhet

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


## -> {"w": px, "h": px, "ops": [...], "mid": px från överkanten till textens mitt}
static func build(text: String, st: Dictionary, cols: Dictionary, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var form: String = st.get("form", "scrawl")
	var chars := text.to_upper()
	var adv := float(st.get("advance", 5.2))
	var overlap := float(st.get("overlap", 0.0))
	var sl: Array = st.get("slant", [-0.05, 0.1])
	var slant := rng.randf_range(float(sl[0]), float(sl[1]))
	var bounce := float(st.get("bounce", 0.2))
	var jit := float(st.get("jitter", 0.1))
	var rotj := float(st.get("rot", 0.06))
	var scj := float(st.get("scale_jitter", 0.08))
	var smooth := int(st.get("smooth", 0))
	var letters: Array = [] # per bokstav: lista med streck (punkter i enheter, y uppåt)
	var x0 := 0.0
	var ci := 0
	for ch in chars:
		if ch == " ":
			x0 += adv * 0.6
			continue
		var strokes: Array = G.get(ch, G["-"])
		var sc := 1.0 + rng.randf_range(-scj, scj)
		if form == "bubble" and ci % 2 == 1:
			sc *= 1.0 - bounce * 0.4
		var jy := rng.randf_range(-bounce, bounce) * 1.6 + (sin(ci * 1.7) * bounce if form == "bubble" else 0.0)
		var rot := rng.randf_range(-rotj, rotj)
		var lst: Array = []
		# tag: smalare bokstäver, uppstaplar som sträcks, varje bokstav lite olika hög
		var sx := float(st.get("squeeze", 1.0))
		var stretch := float(st.get("stretch", 0.0)) * rng.randf_range(0.4, 1.0)
		for stroke in strokes:
			var pts: Array = []
			for q in stroke:
				var qy := float(q[1])
				if stretch > 0.0 and qy > 4.5:
					qy += (qy - 4.5) * stretch * 2.0
				var u := Vector2((float(q[0]) - 2.0) * sx, qy - 3.0).rotated(rot) * sc + Vector2(2.0, 3.0)
				u.x += u.y * slant + x0 + rng.randf_range(-jit, jit)
				u.y += jy + rng.randf_range(-jit, jit)
				pts.append(u)
			var wob := float(st.get("wobble", 0.0))
			if wob > 0.0:
				pts = _wobble(pts, wob, rng)
			if smooth > 0:
				pts = _chaikin(pts, smooth)
			lst.append(pts)
		letters.append(lst)
		x0 += (adv - overlap) * sc
		ci += 1
	# tag: bokstäverna binds ihop med en låg båge, sista får en svans, ibland en understrykning
	var extra: Array = []
	if bool(st.get("connect", false)) and letters.size() > 1:
		for li in letters.size() - 1:
			var la: Array = letters[li][-1]
			var lb: Array = letters[li + 1][0]
			var pa: Vector2 = la[-1]
			var pb: Vector2 = lb[0]
			if pa.distance_to(pb) < adv * 1.6 and rng.randf() < 0.7:
				extra.append(_chaikin([pa, (pa + pb) * 0.5 + Vector2(0, -0.8), pb], 2))
	if bool(st.get("flourish", false)) and not letters.is_empty():
		var last: Array = letters[-1][-1]
		var p0: Vector2 = last[-1]
		var prev: Vector2 = last[-2] if last.size() > 1 else p0 - Vector2(1, 0)
		var dir := (p0 - prev).normalized()
		var curl := [p0, p0 + dir * 1.5, p0 + dir * 2.4 + Vector2(0.6, -1.2), p0 + dir * 1.6 + Vector2(1.6, -2.0), p0 + Vector2(-x0 * 0.35, -1.6)]
		extra.append(_chaikin(curl, 2))
	if st.get("underline", 0.0) > 0.0 and rng.randf() < float(st["underline"]):
		var ul := [Vector2(-0.5, -1.2), Vector2(x0 * 0.5, -1.7), Vector2(x0 + 0.8, -1.0)]
		extra.append(_chaikin(ul, 2))
	# mått
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for l in letters:
		for s in l:
			for p in s:
				mn = mn.min(p)
				mx = mx.max(p)
	for s in extra:
		for p in s:
			mn = mn.min(p)
			mx = mx.max(p)
	if letters.is_empty():
		return {"w": 8, "h": 8, "ops": [], "mid": 4}
	var w_u := float(st.get("width", 0.5))
	var ol := float(st.get("outline", 0.0))
	var shd: Array = st.get("shadow", [0, 0])
	var drips: Array = st.get("drips", [0, 0, 0])
	var pad := w_u * 0.5 + ol + absf(float(shd[0])) + absf(float(shd[1])) + 1.2 + float(st.get("mist", 0.0)) * 1.5
	var drip_room := float(drips[2]) if float(drips[0]) > 0.0 else 0.0
	var W := int((mx.x - mn.x + pad * 2.0) * PX)
	var H := int((mx.y - mn.y + pad * 2.0 + drip_room) * PX)
	var org := Vector2(-mn.x + pad, mx.y + pad) # enhet -> bild: x' = (x + org.x)*PX, y' = (org.y - y)*PX
	var tf := func(p: Vector2) -> Array: return [snappedf((p.x + org.x) * PX, 0.1), snappedf((org.y - p.y) * PX, 0.1)]
	var ops: Array = []
	var fill: Array = cols.get("fill", [0.05, 0.05, 0.05])
	var outline: Array = cols.get("outline", [0.02, 0.02, 0.02])
	var shadow_c: Array = cols.get("shadow", [0.03, 0.03, 0.04])
	var hl: Array = cols.get("highlight", [0.95, 0.95, 0.92])
	var cap: String = st.get("cap", "round")
	var soft := float(st.get("soft", 0.35))
	var grain := float(st.get("grain", 0.3))
	var mist := float(st.get("mist", 0.0))
	var taper := float(st.get("taper", 0.0))
	var all: Array = []
	for l in letters:
		for s in l:
			all.append(s)
	all.append_array(extra)
	var line := func(pts: Array, wu: float, col: Array, a: float, sft: float, grn: float, tp: float) -> Dictionary:
		var pp: Array = []
		for p in pts:
			pp.append(tf.call(p))
		return {"t": "line", "pts": pp, "w": snappedf(wu * PX, 0.1), "col": [col[0], col[1], col[2], a], "cap": cap, "soft": sft, "grain": grn, "taper": tp}
	# lager nerifrån: slöja, 3D-skugga, kontur, fyllning, delad fyllning, glans
	if mist > 0.0:
		for s in all:
			ops.append(line.call(s, w_u * 3.2 + ol * 2.0, fill, 0.08 * mist, 1.0, 0.0, 0.0))
	if absf(float(shd[0])) + absf(float(shd[1])) > 0.0:
		var off := Vector2(float(shd[0]), float(shd[1]))
		for k in 3:
			for s in all:
				var moved: Array = []
				for p in s:
					moved.append((p as Vector2) + off * (k + 1) / 3.0)
				ops.append(line.call(moved, w_u + ol * 2.0, shadow_c, 1.0, soft * 0.5, grain * 0.5, taper))
	if ol > 0.0:
		for s in all:
			ops.append(line.call(s, w_u + ol * 2.0, outline, 1.0, soft * 0.6, grain * 0.6, taper))
	for s in all:
		ops.append(line.call(s, w_u, fill, 1.0, soft, grain, taper))
	if st.get("fill_split", false) and cols.has("fill2"):
		# nedre halvan i en annan färg: klipp strecken under mitten
		var midy := (mn.y + mx.y) * 0.5 - 0.4
		var f2: Array = cols["fill2"]
		for s in all:
			var seg: Array = []
			for p in s:
				if (p as Vector2).y < midy:
					seg.append(p)
				elif seg.size() > 1:
					ops.append(line.call(seg, w_u * 0.82, f2, 1.0, soft, grain, 0.0))
					seg = []
				else:
					seg = []
			if seg.size() > 1:
				ops.append(line.call(seg, w_u * 0.82, f2, 1.0, soft, grain, 0.0))
	if st.get("highlight", false):
		for s in all:
			if (s as Array).size() < 2 or rng.randf() < 0.4:
				continue
			var a0: Vector2 = s[0]
			var a1: Vector2 = s[1]
			var dir2 := (a1 - a0)
			if dir2.length() < 0.5:
				continue
			var nrm := Vector2(-dir2.y, dir2.x).normalized() * w_u * 0.25
			var b0 := a0.lerp(a1, 0.15) + nrm
			var b1 := a0.lerp(a1, 0.45) + nrm
			ops.append(line.call([b0, b1], w_u * 0.16, hl, 0.85, 0.2, 0.0, 0.6))
	if int(st.get("stars", 0)) > 0:
		for k in int(st["stars"]):
			var s: Array = all[rng.randi() % all.size()]
			var c: Vector2 = s[rng.randi() % s.size()] + Vector2(w_u * 0.2, w_u * 0.2)
			var r := w_u * rng.randf_range(0.35, 0.6)
			ops.append(line.call([c - Vector2(r, 0), c + Vector2(r, 0)], 0.12, hl, 0.9, 0.3, 0.0, 0.8))
			ops.append(line.call([c - Vector2(0, r * 1.4), c + Vector2(0, r * 1.4)], 0.12, hl, 0.9, 0.3, 0.0, 0.8))
	# rinningar: från lägsta punkterna rakt nedåt, slutar i en droppe
	if float(drips[0]) > 0.0:
		var n := int(round(float(drips[0]) * letters.size()))
		for k in n:
			var s: Array = all[rng.randi() % all.size()]
			var low: Vector2 = s[0]
			for p in s:
				if (p as Vector2).y < low.y:
					low = p
			low.x += rng.randf_range(-w_u * 0.3, w_u * 0.3)
			var ln := rng.randf_range(float(drips[1]), float(drips[2]))
			var dw := w_u * rng.randf_range(0.18, 0.35)
			var end := low + Vector2(rng.randf_range(-0.08, 0.08), -ln)
			ops.append(line.call([low, end], dw, fill, 0.95, 0.15, grain * 0.3, 0.0))
			var tp: Array = tf.call(end)
			ops.append({"t": "dot", "p": tp, "r": snappedf(dw * PX * 0.75, 0.1), "col": [fill[0], fill[1], fill[2], 0.95]})
	var mid_u := (mn.y + mx.y) * 0.5
	return {"w": W, "h": H, "ops": ops, "mid": (org.y - mid_u) * PX, "unit_m": 1.0 / (6.0 * PX)}


## Handens darr: dela strecken och flytta punkterna lite tvärs strecket (mjukt, inte brus).
static func _wobble(pts: Array, amt: float, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var ph := rng.randf() * TAU
	var fr := rng.randf_range(0.6, 1.4)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 0.7))
		var nrm := (b - a).orthogonal().normalized()
		for k in n:
			var t := float(k) / n
			var arc := float(out.size()) * 0.7
			out.append(a.lerp(b, t) + nrm * sin(arc * fr + ph) * amt * (0.6 + 0.4 * sin(arc * 2.3 + ph * 1.7)))
	out.append(pts[-1])
	return out


static func _chaikin(pts: Array, n: int) -> Array:
	var cur := pts
	for k in n:
		if cur.size() < 3:
			return cur
		var nx: Array = [cur[0]]
		for i in cur.size() - 1:
			var a: Vector2 = cur[i]
			var b: Vector2 = cur[i + 1]
			nx.append(a.lerp(b, 0.25))
			nx.append(a.lerp(b, 0.75))
		nx.append(cur[-1])
		cur = nx
	return cur


## Ett påhittat tagnamn (2-4 bokstäver, uttalbart eller förkortning som crews).
static func tag_name(rng: RandomNumberGenerator) -> String:
	var cons := "BDFGKLMNPRSTVZXK"
	var vow := "AEIOUY"
	if rng.randf() < 0.35:
		var s := ""
		for i in rng.randi_range(2, 4):
			s += cons[rng.randi() % cons.length()]
		return s
	var out := ""
	for i in rng.randi_range(2, 3):
		out += cons[rng.randi() % cons.length()] if i % 2 == 0 else vow[rng.randi() % vow.length()]
	if rng.randf() < 0.5:
		out += cons[rng.randi() % cons.length()]
	return out
