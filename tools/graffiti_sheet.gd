extends SceneTree
## Provark för graffitistilarna: målar varje stil med några texter och sparar en bild.
##   godot4 --audio-driver Dummy --path . --script res://tools/graffiti_sheet.gd -- <ut.png>

const Lettering = preload("res://engine/presentation/lettering.gd")
const Painter = preload("res://engine/presentation/painter.gd")
const Catalog = preload("res://engine/core/catalog.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_path := "user://graffiti_sheet.png"
	var ua := OS.get_cmdline_user_args()
	if ua.size() > 0:
		out_path = ua[0]
	var cat: Object = Catalog.shared()
	var styles: Array = cat.of_type("graffiti_style")
	var painter: Node = Painter.new()
	root.add_child(painter)
	var texts := {"tag": ["MIC", "ZEKO", "AFDA"], "throwup": ["NMS", "KRAX"], "piece": ["SÄTER", "ROTA"], "message": ["GÅ HEM", "DÖ", "VÄND DIG OM"],
		"stencil": ["VI SER DIG"], "scratch": ["RUM 13", "1989"]}
	var rows: Array = []
	for st in styles:
		var cat_n: String = st.get("category", "tag")
		var list: Array = texts.get(cat_n, ["TEST"])
		var row: Array = []
		for i in list.size():
			var pals: Array = st.get("palettes", [{}])
			var spec: Dictionary = Lettering.build(list[i], st, pals[i % pals.size()], hash(st["id"]) + i)
			var holder := [null]
			painter.request(st["id"] + str(i), spec, func(t: Texture2D) -> void: holder[0] = t)
			row.append(holder)
		rows.append([st["id"], row])
	while painter.pending() > 0:
		await process_frame
	# ark: varje rad en stil, bilderna skalade till 120 px höjd på en väggfärgad bakgrund
	var H := 130
	var W := 1500
	var sheet := Image.create(W, H * rows.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.62, 0.6, 0.55))
	for r in rows.size():
		var x := 10
		for h in rows[r][1]:
			var tex: Texture2D = h[0]
			if tex == null:
				continue
			var img := tex.get_image()
			img.clear_mipmaps()
			var sc := float(H - 10) / img.get_height()
			if img.get_width() * sc > 600:
				sc = 600.0 / img.get_width()
			img.resize(maxi(1, int(img.get_width() * sc)), maxi(1, int(img.get_height() * sc)))
			sheet.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(x, r * H + 5))
			x += img.get_width() + 20
		print("%s" % rows[r][0])
	sheet.save_png(out_path)
	print("SHEET ", out_path)
	quit()
