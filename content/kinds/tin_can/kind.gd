extends RefCounted
## Burkar att skjuta på (skjutbanans "Skjutprylar"): 0 miniburk 5 x 8 cm, 1 läskburk 33 cl 6,6 x 11,5 cm,
## 2 guldburk (läskburk i blank guldlack), 3 bönburk XXL 10 x 15 cm i plåt med räfflor och pappersetikett,
## 4 sardinburk 12,5 x 8 x 3,5 cm med dragring. Lackad kropp (ytan "alu"), blank plåt i topp och botten
## ("steel"), etiketten "paper": brottmaterialen ger buckla, knuff och klonk. Origo mitt under burken;
## data.lift_m lyfter den (står på ett bord), data.color byter lackens färg.

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")

# ljusa lacker (skjutbanans kamera ser inte mörkt eller rent rött): som originalets färger
const DEFAULTS := [Color8(95, 165, 220), Color8(240, 125, 112), Color8(245, 195, 70), Color8(140, 190, 105), Color8(160, 190, 202)]
const SILVER := Color(0.82, 0.83, 0.84)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 1)), 0, 4)
	var col: Color = H.color_param(p.get("color", []), DEFAULTS[v])
	var key := "tin_can:%d:%s" % [v, col.to_html(false)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, style)) if style != null and style.has_method("cached") else _build(v, col, style)
	var root := Node3D.new()
	root.add_child(H.mi(mesh, Vector3(0, float(p.get("lift_m", 0.0)), 0)))
	return root


static func _build(v: int, col: Color, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var mats := {}
	match v:
		0: _drink(parts, mats, col, style, 0.025, 0.08, false)
		1: _drink(parts, mats, col, style, 0.033, 0.115, false)
		2: _drink(parts, mats, col, style, 0.033, 0.115, true)
		3: _beans(parts, mats, col, style)
		4: _sardines(parts, mats, col, style)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


## Dryckesburk: kupad botten, rak kropp, insnävd hals, lock med kant och öppningsflik.
static func _drink(parts: PG.Parts, mats: Dictionary, col: Color, style: Object, r: float, h: float, gold: bool) -> void:
	var body := parts.get_st("alu")
	var neck := h - r * 0.55
	var prof := [Vector2(r * 0.78, h * 0.02), Vector2(r * 0.93, 0.0), Vector2(r, h * 0.05), Vector2(r, neck),
		Vector2(r * 0.9, neck + r * 0.3), Vector2(r * 0.83, h - r * 0.06)]
	# färgbanden: lacken med en ljusare rand (tryck), silver nertill och i halsen
	var light := col.lerp(Color.WHITE, 0.45)
	H.revolve(body, prof, [SILVER, col, col.lerp(light, 0.0) if gold else light, SILVER, SILVER], 28)
	var band := parts.get_st("alu")
	H.revolve(band, [Vector2(r * 1.001, h * 0.42), Vector2(r * 1.001, h * 0.52)], [light], 28)
	mats["alu"] = H.gloss_mat(style, "can_gold" if gold else "can_paint", 0.22 if gold else 0.32, 0.6, 0.7 if gold else 0.15)
	# locket: plåtskiva lite nedsänkt i kanten (falsen), öppningsflik
	var top := parts.get_st("steel")
	var rim := h - r * 0.02
	H.revolve(top, [Vector2(r * 0.83, h - r * 0.06), Vector2(r * 0.84, rim), Vector2(r * 0.79, rim), Vector2(r * 0.76, h - r * 0.12),
		Vector2(0.0, h - r * 0.12)], SILVER, 28)
	H.rbox(top, Vector3(0, h - r * 0.1, r * 0.3), Vector3(r * 0.16, r * 0.02, r * 0.3), r * 0.015, SILVER.darkened(0.1))
	mats["steel"] = H.gloss_mat(style, "can_steel", 0.25, 0.0, 0.85)


## Bönburk i plåt: räfflad kropp, falsade kanter, pappersetikett runt om.
static func _beans(parts: PG.Parts, mats: Dictionary, col: Color, style: Object) -> void:
	var r := 0.05
	var h := 0.15
	var steel := parts.get_st("steel")
	var prof: Array = [Vector2(0.0, 0.003), Vector2(r * 0.96, 0.003), Vector2(r * 1.02, 0.0), Vector2(r * 1.03, 0.008), Vector2(r, 0.012)]
	var y := 0.012
	while y < h - 0.015:
		prof.append(Vector2(r * 0.985, y + 0.004))
		prof.append(Vector2(r, y + 0.008))
		y += 0.008
	prof.append_array([Vector2(r * 1.03, h - 0.008), Vector2(r * 1.02, h), Vector2(r * 0.96, h - 0.003), Vector2(0.0, h - 0.003)])
	H.revolve(steel, prof, SILVER, 30, Vector3.ZERO, Vector3.UP, false, 25.0)
	mats["steel"] = H.gloss_mat(style, "can_steel", 0.3, 0.0, 0.85)
	var pa := parts.get_st("paper")
	var cream := Color(0.95, 0.93, 0.86)
	var ys := [0.022, 0.04, 0.075, 0.1, 0.128]
	var lp: Array = [Vector2(r * 1.002, ys[0])]
	for yy: float in ys:
		lp.append(Vector2(r * 1.012, yy))
	lp.append(Vector2(r * 1.002, ys[ys.size() - 1]))
	H.revolve(pa, lp, [cream, col, cream, col, col, cream, cream], 30, Vector3.ZERO, Vector3.UP, true, 30.0)
	mats["paper"] = H.gloss_mat(style, "label", 0.7)


## Sardinburk: låg, rundad rektangel som ligger ner, lack runt om, blankt lock med dragring.
static func _sardines(parts: PG.Parts, mats: Dictionary, col: Color, style: Object) -> void:
	var body := parts.get_st("alu")
	H.rbox(body, Vector3(0, 0.0165, 0), Vector3(0.0625, 0.0165, 0.04), 0.012, col, Basis(), 4, 4)
	mats["alu"] = H.gloss_mat(style, "can_paint", 0.32, 0.6, 0.15)
	var top := parts.get_st("steel")
	H.rbox(top, Vector3(0, 0.0335, 0), Vector3(0.058, 0.0015, 0.036), 0.01, SILVER, Basis(), 4, 2)
	# dragringen: en platt ring vid ena kortsidan
	PG.oval_ring(top, Vector3(-0.042, 0.0365, 0), Vector3.RIGHT, Vector3.BACK, 0.009, 0.007, 0.0015, SILVER.darkened(0.08), 20, 5)
	mats["steel"] = H.gloss_mat(style, "can_steel", 0.25, 0.0, 0.85)
