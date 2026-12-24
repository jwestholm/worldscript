extends RefCounted
## Svalor runt ett hus (se swallow_flock.gd). Läser husets fönster och ytterkontur ur strukturen.
const Flock = preload("res://content/kinds/swallows/swallow_flock.gd")


func node(e: Dictionary, p: Dictionary, _style: Object, ctx: Object) -> Node3D:
	var f: Node3D = Flock.new()
	var wins: Array = []
	var rect := Rect2()
	if ctx != null and ctx.get("structure") != null:
		var bs: Dictionary = ctx.structure.buildings
		var key: String = String(p.get("building", ""))
		var b: Dictionary = bs.get(key, bs.values()[0] if not bs.is_empty() else {})
		for w in b.get("windows", []):
			var c: Vector2 = w["c"]
			# källarfönster och fönster nära marken: inte
			if float(w["y0"]) < ctx.height(c.x, c.y) + 0.8:
				continue
			wins.append(w)
			rect = Rect2(c, Vector2.ZERO) if rect.size == Vector2.ZERO and rect.position == Vector2.ZERO else rect.expand(c)
	f.setup(int(p.get("count", 14)), wins, rect, p, absi(hash(String(e.get("id", "svalor")))), ctx)
	return f
