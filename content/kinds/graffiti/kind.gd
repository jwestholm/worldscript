extends RefCounted
## Graffiti: text som ligger på väggen (lokalt +z ut från väggen). En kärna och en svag sprayslöja.


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var c: Array = p["color"]
	var col := Color(c[0], c[1], c[2])
	var size: float = p["size"]
	var font: Font = style.cached("graffiti_font:%d" % int(p["style"]), func() -> Font:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["DejaVu Sans", "Liberation Sans", "Noto Sans", "Sans"])
		f.font_weight = 900 if int(p["style"]) != 1 else 500
		f.font_italic = int(p["style"]) == 2
		return f)
	for layer in 2:
		var l := Label3D.new()
		l.text = p["text"]
		l.font = font
		l.font_size = 64
		l.pixel_size = size / 64.0
		l.shaded = true
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		l.rotation.z = float(p["slant"])
		if layer == 0:
			l.modulate = Color(col.r, col.g, col.b, 0.22)
			l.outline_modulate = Color(col.r, col.g, col.b, 0.12)
			l.outline_size = 22
			l.position.z = 0.001
		else:
			l.modulate = Color(col.r, col.g, col.b, 0.92)
			l.outline_size = 0
			l.position.z = 0.003
		root.add_child(l)
	return root
