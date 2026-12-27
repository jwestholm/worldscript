extends RefCounted
## Väggkontroll (motor): inget föremål får gå in i en vägg. Föremålets synliga geometri (meshernas hörnpunkter)
## prövas mot strukturens väggar.
##   check(objects, structure, skip) -> [{"id", "kind", "depth", "at": Vector3}], djupast först (--wall-check, tester)
##   fit(objects, structure, skip)   -> flyttar ut föremål som går in i en vägg (scenbyggaren gör det på alla),
##                                      kollisionen (väggar med ägare = entitetens id) flyttas med
## Noder med meta "in_wall" sitter i väggen med flit (dörrkarmar, genomföringar) och räknas inte; inte heller
## noder med meta "wall_fit" = false (t.ex. dörrblad, som rättas i sin egen kind).
## Räknar i nodernas egna transformer, så det fungerar innan scenen ligger i trädet.

const MIN_T := 0.12 # tunnare "väggar" är möblernas kollisionslådor och spärrar i stängda dörröppningar
const MAX_PUSH := 1.2


static func check(objects: Node, structure: Object, skip: Array = [], margin: float = 0.02, max_pts: int = 6000) -> Array:
	var out: Array = []
	var walls := _walls(structure)
	for nd in objects.get_children():
		if not nd is Node3D or not nd.has_meta("entity"):
			continue
		var e: Dictionary = nd.get_meta("entity")
		if String(e.get("kind", "")) in skip:
			continue
		var pts := _points(nd, max_pts, true)
		var near: Array = _near(pts, walls).filter(func(w: Dictionary) -> bool: return w["owner"] != e.get("id", ""))
		var hit := _deepest(pts, near, margin)
		if hit[0] > 0.0:
			out.append({"id": e.get("id", nd.name), "kind": e.get("kind", ""), "depth": hit[0], "at": hit[1],
				"local": (nd as Node3D).transform.affine_inverse() * (hit[1] as Vector3), "wall": hit[2]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["depth"]) > float(b["depth"]))
	return out


## Flyttar ut föremål ur väggarna (längs väggens normal, mot den sida föremålets mitt står på). -> antal flyttade
static func fit(objects: Node, structure: Object, skip: Array = [], margin: float = -0.005) -> int:
	var walls := _walls(structure)
	var moved := 0
	if walls.is_empty():
		return 0 # inga väggar (en stad, en skog): inget att flytta ut, och ingen anledning att samla hörn
	for nd in objects.get_children():
		if not nd is Node3D or not nd.has_meta("entity"):
			continue
		var e: Dictionary = nd.get_meta("entity")
		if String(e.get("kind", "")) in skip or nd.get_meta("wall_fit", true) == false:
			continue
		# först meshernas boxar (AABB:ns hörn, utan att läsa hörnpunkterna: surface_get_arrays väntar in
		# renderingstråden, ungefär en bildruta per yta). Boxen innehåller alla hörnpunkter: går den fri från
		# väggarna gör föremålet det också. Bara de som når in läses exakt.
		var box := _points(nd, 0, false, true)
		if box.is_empty():
			continue
		var near: Array = _near(box, walls).filter(func(w: Dictionary) -> bool: return w["owner"] != e.get("id", ""))
		if near.is_empty():
			continue
		var c3: Vector3 = (nd as Node3D).position
		if _fit_push(box, near, c3, margin).length() < 0.002:
			continue
		var pts := _points(nd, 1500, false)
		if pts.is_empty():
			continue
		var total := _fit_push(pts, near, c3, margin)
		if total.length() < 0.002:
			continue
		if total.length() > MAX_PUSH:
			push_warning("väggkontroll: %s skulle flyttas %.2f m, lämnas" % [e.get("id", ""), total.length()])
			continue
		(nd as Node3D).position += Vector3(total.x, 0, total.y)
		e["x"] = float(e["x"]) + total.x
		e["z"] = float(e["z"]) + total.y
		structure.move_owner(String(e.get("id", "")), Transform2D(0.0, total))
		moved += 1
	return moved


## Hur långt punkterna måste flyttas ut ur väggarna (några varv, väggarna kan knuffa åt olika håll).
static func _fit_push(pts: PackedVector3Array, near: Array, c3: Vector3, margin: float) -> Vector2:
	var total := Vector2.ZERO
	for it in 3:
		var push := Vector2.ZERO
		for w in near:
			push += _push(pts, w, Vector2(c3.x, c3.z) + total, total, margin)
		if push.length() < 0.001:
			break
		total += push
	return total


static func _walls(structure: Object) -> Array:
	var walls: Array = []
	for w in structure.walls:
		if float(w["t"]) >= MIN_T:
			walls.append(w)
	return walls


## Hur långt punkterna (förskjutna med off) måste flyttas ut ur väggen w, mot den sida mitten c står på.
static func _push(pts: PackedVector3Array, w: Dictionary, c: Vector2, off: Vector2, margin: float) -> Vector2:
	var a: Vector2 = w["a"]
	var b: Vector2 = w["b"]
	var d := b - a
	var L := d.length()
	if L < 0.01:
		return Vector2.ZERO
	var u := d / L
	var nrm := Vector2(-u.y, u.x)
	var side := signf((c - a).dot(nrm))
	if side == 0.0:
		side = 1.0
	var half := float(w["t"]) * 0.5
	var y0 := float(w["y0"]) + 0.02
	var y1 := float(w["y1"]) - 0.02
	var need := 0.0
	for p in pts:
		if p.y < y0 or p.y > y1:
			continue
		var q := Vector2(p.x, p.z) + off - a
		var s := q.dot(u)
		if s < 0.0 or s > L:
			continue
		var sd := q.dot(nrm) * side # positiv på mittens sida
		if sd < half + margin:
			need = maxf(need, half + margin - sd)
	return nrm * side * need


static func _deepest(pts: PackedVector3Array, near: Array, margin: float) -> Array:
	var best := 0.0
	var at := Vector3.ZERO
	var hitw := {}
	for w in near:
		var a2: Vector2 = w["a"]
		var b2: Vector2 = w["b"]
		var d := b2 - a2
		var L := d.length()
		if L < 0.01:
			continue
		var u := d / L
		var nrm := Vector2(-u.y, u.x)
		var half := float(w["t"]) * 0.5 - margin
		var y0 := float(w["y0"]) + 0.02
		var y1 := float(w["y1"]) - 0.05
		for p in pts:
			if p.y < y0 or p.y > y1:
				continue
			var q := Vector2(p.x, p.z) - a2
			var s := q.dot(u)
			if s < 0.02 or s > L - 0.02:
				continue
			var depth := half - absf(q.dot(nrm))
			if depth > best:
				best = depth
				at = p
				hitw = w
	return [best, at, hitw]


static func _near(pts: PackedVector3Array, walls: Array) -> Array:
	if pts.is_empty():
		return []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var box := Rect2(lo, hi - lo).grow(0.4)
	var near: Array = []
	for w in walls:
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		if box.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(0.01)):
			near.append(w)
	return near


## Hörnpunkterna i nodens meshar, i förälderns rum (= världen för entitetsnoder). all = även wall_fit=false.
## box = bara hörnen på varje mesh AABB (billigt, ingen läsning från renderingsservern).
static func _points(nd: Node3D, max_pts: int, all: bool, box: bool = false) -> PackedVector3Array:
	var pts := PackedVector3Array()
	_collect(nd, nd.transform, pts, max_pts, all, box)
	return pts


static func _collect(n: Node, xf: Transform3D, pts: PackedVector3Array, max_pts: int, all: bool, box: bool = false) -> void:
	if n.has_meta("in_wall"):
		return
	if not all and n.get_meta("wall_fit", true) == false:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible and box:
		var bb: AABB = (n as MeshInstance3D).mesh.get_aabb()
		for ci in 8:
			pts.append(xf * bb.get_endpoint(ci))
	elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
		var m: Mesh = (n as MeshInstance3D).mesh
		for si in m.get_surface_count():
			var arr: Array = m.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var stride := maxi(1, vs.size() / maxi(1, max_pts))
			for i in range(0, vs.size(), stride):
				pts.append(xf * vs[i])
	for c in n.get_children():
		if c is Node3D:
			_collect(c, xf * (c as Node3D).transform, pts, max_pts, all, box)
		else:
			_collect(c, xf, pts, max_pts, all, box)


## Dörrblad: svängintervallet [min, max] krymps så att bladet aldrig går in i en vägg (uppslaget mot väggen,
## snett hängande). Fasta blad (hängande, fallna) vrids mot stängt tills de går fria. door_nodes: id -> Hinge-nod
## (i trädet). -> antal ändrade dörrar
static func fit_doors(structure: Object, door_nodes: Dictionary, margin: float = 0.01) -> int:
	var walls := _walls(structure)
	var changed := 0
	for d in structure.doors:
		var hn: Node3D = door_nodes.get(d["id"])
		if hn == null:
			continue
		var sg := float(d.get("rot_sign", 1.0))
		var th0 := float(d["theta"])
		var pen := func(th: float) -> float:
			hn.rotation.y = sg * th
			var pts := PackedVector3Array()
			_collect(hn, hn.global_transform, pts, 800, true)
			return float(_deepest(pts, _near(pts, walls), margin)[0])
		var lo := float(d.get("min", th0))
		var hi := float(d.get("max", th0))
		var step := deg_to_rad(3.0)
		var did := false
		if d["fixed"]:
			# hängande/fallna blad rör sig inte: välj den vinkel närmast den tänkta där bladet går fritt
			# (annars den med minst intryck)
			if pen.call(th0) > 0.0:
				var best_th := th0
				var best_p: float = pen.call(th0)
				var span := maxf(absf(hi), absf(lo)) + deg_to_rad(30.0)
				for k in range(1, 60):
					for sgn in [-1.0, 1.0]:
						var th: float = th0 + sgn * step * k
						if absf(th) > span:
							continue
						var pv: float = pen.call(th)
						if pv < best_p - 0.0005:
							best_p = pv
							best_th = th
					if best_p <= 0.0:
						break
				d["theta"] = best_th
				did = true
		else:
			while hi > lo and pen.call(hi) > 0.0:
				hi = maxf(lo, hi - step)
			# stängt läge (min) sitter i öppningen och lämnas: en låst dörr ska kunna vara stängd
			if absf(hi - float(d.get("max", hi))) > 0.001 or absf(lo - float(d.get("min", lo))) > 0.001:
				d["max"] = hi
				d["min"] = lo
				d["theta"] = clampf(th0, lo, hi)
				did = true
		hn.rotation.y = sg * float(d["theta"])
		d["_shown"] = -99.0
		if did:
			changed += 1
	return changed
