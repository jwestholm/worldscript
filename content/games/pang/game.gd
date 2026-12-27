extends CanvasLayer
## PANG! (spelregler, inte motor): fem skott per rum, gör så dyr skada som möjligt.
## Allt räknas i kronor: det som går sönder ersätts, det som bara skadas lagas, och det
## som faller och går sönder efteråt är kedjereaktioner. Fakturan kommer efter varje rum.
## Reglerna är skjutbanans PANG! (content/games/pang_damage.py där); grafiken är WorldScripts.
##
## Demot: "game": "res://content/games/pang/game.gd", "game_data": {"shots": 5,
##   "rooms": [{"name": "Vardagsrummet", "view": 0, "wall": "Tapet"}, ...]}
## Priser och namn kommer från kindernas "break": value_sek(_by_variant), name(_by_variant).

const REPAIR_SHARE := 0.2   # det som skadas men inte går sönder: lagas för en del av priset
const FALL_SHARE := 0.35    # något som ramlar ner skadas (om det inte går sönder helt)
const NO_REPAIR := ["glass", "mirror", "bulb", "porcelain", "ceramic", "screen", "stone"]
## Tyg, papper och växter får hål: man byter överdraget, inte hela soffan eller sängen.
const TEAR := ["fabric", "cloth", "paper", "plant"]
const TEAR_SHARE := 0.15

var main: Node = null
var _hit_kr := {} # entitet -> [skottnummer, det skottet har kostat]
var brk: Node = null
var data: Dictionary = {}
var rooms: Array = []
var room_i := 0
var per_room := 5
var shots := 0
var total := 0
var room_total := 0
var lines: Array = []          # rummets fakturarader {entity, name, kr, note}
var charged := {}              # entitets-id -> kronor hittills
var full := {}                 # entitets-id -> helt ersatt
var _bar: Label
var _feed: Control
var _invoice: PanelContainer
var _invoice_text: RichTextLabel
var _over_t := -1.0
var _walls := 0
var _bar_wait := false
var _recent: Array = [] # [skärmposition, tid] för de senaste siffrorna, så att de inte hamnar på varandra
var _done := false


func setup(main_node: Node, breakables: Node, game_data: Dictionary) -> void:
	main = main_node
	brk = breakables
	data = game_data
	per_room = int(data.get("shots", 5))
	rooms = data.get("rooms", [{"name": "Rummet", "view": 0}])
	if _bar == null:
		_build_ui()
		_prewarm_fonts()
	for sig: String in ["struck", "broke", "fell"]:
		var cb := Callable(self, "_on_" + sig)
		if brk.is_connected(sig, cb):
			continue
		brk.connect(sig, cb)
	# --view N på kommandoraden börjar i det rum som har den vyn (för att prova ett rum direkt)
	var want := -1
	if "cli" in main:
		want = int((main.get("cli") as Dictionary).get("view", 0))
	if want > 0:
		for k: int in rooms.size():
			if int((rooms[k] as Dictionary).get("view", -1)) == want:
				room_i = k
	_start_room(room_i)


func can_shoot() -> bool:
	if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
		return false
	return shots < per_room and not _invoice.visible and not _done


## Klick när man inte kan skjuta: vidare från fakturan.
func click() -> void:
	if _invoice.visible:
		_invoice.visible = false
		if room_i + 1 < rooms.size():
			_start_room(room_i + 1)
		else:
			_final()


func shot(_hit: Dictionary) -> void:
	shots += 1
	_update_bar()
	if shots >= per_room:
		_over_t = 3.2 # låt det som faller hinna landa innan fakturan kommer


func _process(delta: float) -> void:
	if _bar_wait and brk != null and bool(brk.call("is_ready")):
		_bar_wait = false
		_update_bar()
	if _over_t > 0.0:
		_over_t -= delta
		if _over_t <= 0.0:
			_show_invoice()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode in [KEY_ENTER, KEY_SPACE] and (_invoice.visible or _done):
		if _done:
			_done = false
			_reset_all()
		else:
			click()


# ------------------------------------------------------------ regler

func _on_struck(info: Dictionary) -> void:
	if bool(info.get("broke", false)) or bool(info.get("piece", false)):
		return # räknas i _on_broke; lösa bitar är redan betalda
	var id := String(info.get("entity", ""))
	if String(info.get("kind", "")) == "" or info.get("kind", "") == "building_shell" or id == "":
		var room: Dictionary = rooms[room_i]
		_walls += 1
		_charge("wall", String(room.get("wall", "Väggen")), int(room.get("wall_sek", 150)), "%d hål" % _walls if _walls > 1 else "hål", info.get("at", Vector3.ZERO) as Vector3)
		return
	var price := _price(info)
	_charge_hit(info, id, int(round(price * REPAIR_SHARE)), "lagas", price)


func _on_broke(info: Dictionary) -> void:
	var id := String(info.get("entity", ""))
	if id == "":
		return
	var price := _price(info)
	var mat := String(info.get("material", ""))
	var chain := String(info.get("cause", "shot")) != "shot"
	if not chain and mat in TEAR:
		# ett hål i tyget lagas; ett skott genom flera lager (täcke, bäddmadrass, madrass) räknas en gång
		_charge_hit(info, id, maxi(1, int(round(price * TEAR_SHARE))), "lagas", price)
		return
	var share := _part_share(info)
	if share > 0.0 and not chain:
		# en utbytbar del (ugnsluckans glas, vitrinskåpets glasdörr, garderobens spegel): delen byts, inte allt
		_charge_hit(info, id, maxi(1, int(round(price * share))), "ny del", price)
		return
	if chain:
		_charge(id, _name(info), price, "kedjereaktion", info.get("at", Vector3.ZERO) as Vector3, price)
	elif mat in NO_REPAIR:
		_charge_hit(info, id, price, "ersätts", price)
	else:
		_charge_hit(info, id, int(round(price * 0.5)), "lagas", price)


## Ett skott kostar ett föremål en gång: går kulan genom glaset och in i ugnen räknas det dyraste av de två.
func _charge_hit(info: Dictionary, id: String, kr: int, note: String, price: int) -> void:
	var sn := int(info.get("shot", -1))
	var prev: Array = _hit_kr.get(id, [-2, 0])
	if int(prev[0]) == sn:
		var extra := kr - int(prev[1])
		_hit_kr[id] = [sn, maxi(kr, int(prev[1]))]
		if extra > 0:
			_charge(id, _name(info), extra, note, info.get("at", Vector3.ZERO) as Vector3, price)
		return
	_hit_kr[id] = [sn, kr]
	_charge(id, _name(info), kr, note, info.get("at", Vector3.ZERO) as Vector3, price)


func _on_fell(info: Dictionary) -> void:
	var id := String(info.get("entity", ""))
	if id == "" or float(info.get("speed", 0.0)) < 1.5:
		return
	var price := _price(info)
	_charge(id, _name(info), int(round(price * FALL_SHARE)), "föll", info.get("at", Vector3.ZERO) as Vector3, price)


## Lägger till på fakturan; ett föremål kostar aldrig mer än att ersätta det.
func _charge(id: String, name: String, kr: int, note: String, at: Vector3, cap: int = -1) -> void:
	if kr <= 0 or bool(full.get(id, false)):
		return
	var before := int(charged.get(id, 0))
	if cap > 0:
		kr = mini(kr, cap - before)
		if before + kr >= cap:
			full[id] = true
	if kr <= 0:
		return
	charged[id] = before + kr
	room_total += kr
	total += kr
	var merged := false
	for l: Dictionary in lines:
		if l["entity"] == id:
			l["kr"] = int(l["kr"]) + kr
			l["note"] = "ersätts" if bool(full.get(id, false)) and note != "kedjereaktion" else note
			merged = true
	if not merged:
		lines.append({"entity": id, "name": name, "kr": kr, "note": note})
	_pop(at, "+%s kr" % _kr(kr), note)
	_update_bar()


func _price(info: Dictionary) -> int:
	var b: Dictionary = brk.break_of({"kind": info.get("kind", ""), "variant": info.get("variant", 0)})
	if b.has("value_sek"):
		return int(b["value_sek"])
	# äldre kinder utan "break": priset från demot (game_data.prices), annars ett schablonbelopp
	return int((data.get("prices", {}) as Dictionary).get(String(info.get("kind", "")), 300))


## Andel av priset när just den här ytan går sönder (kindens break.part_share), annars 0.
func _part_share(info: Dictionary) -> float:
	var b: Dictionary = brk.break_of({"kind": info.get("kind", ""), "variant": info.get("variant", 0)})
	return float((b.get("part_share", {}) as Dictionary).get(String(info.get("surface", "")), 0.0))


func _name(info: Dictionary) -> String:
	var b: Dictionary = brk.break_of({"kind": info.get("kind", ""), "variant": info.get("variant", 0)})
	var names: Array = b.get("name_by_variant", [])
	var v := int(info.get("variant", 0))
	if v < names.size():
		return String(names[v])
	if b.has("name"):
		return String(b["name"])
	var dn: Dictionary = data.get("names", {})
	if dn.has(String(info.get("kind", ""))):
		return String(dn[String(info.get("kind", ""))])
	return String(info.get("kind", "sak")).trim_prefix("home_").replace("_", " ").capitalize()


# ------------------------------------------------------------ rum

func _start_room(i: int) -> void:
	room_i = i
	shots = 0
	room_total = 0
	_walls = 0
	lines.clear()
	var room: Dictionary = rooms[i]
	if main != null and main.has_method("set_view"):
		main.call("set_view", int(room.get("view", i)))
	_update_bar()
	_pop_center(String(room.get("name", "")), "%d skott. Gör det dyrt." % per_room)


func _reset_all() -> void:
	total = 0
	charged.clear()
	_hit_kr.clear()
	full.clear()
	_start_room(0)


func _show_invoice() -> void:
	var room: Dictionary = rooms[room_i]
	var t := "[font_size=34][b]FAKTURA[/b][/font_size]\n[font_size=18]%s[/font_size]\n\n" % String(room.get("name", ""))
	var sorted := lines.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["kr"]) > int(b["kr"]))
	if sorted.is_empty():
		t += "[color=#8a8a8a]Inget gick sönder.[/color]\n"
	else:
		t += "[table=2]"
		for l: Dictionary in sorted:
			t += "[cell expand=4]%s  [color=#8a8a8a](%s)[/color][/cell][cell expand=1][right]%s kr[/right][/cell]" % [l["name"], l["note"], _kr(int(l["kr"]))]
		t += "[/table]\n"
	t += "\n[b]Summa rummet: %s kr[/b]\nTotalt: %s kr\n\n[color=#9a9a9a]Klicka för %s[/color]" % [_kr(room_total), _kr(total),
		"nästa rum" if room_i + 1 < rooms.size() else "slutsumman"]
	_invoice_text.text = t
	_invoice.visible = true


func _final() -> void:
	_invoice_text.text = "[font_size=34][b]SLUTFAKTURA[/b][/font_size]\n\n[font_size=26]%s kr[/font_size]\n\n%d rum, %d skott.\n\n[color=#9a9a9a]Enter: spela igen[/color]" % [_kr(total), rooms.size(), rooms.size() * per_room]
	_invoice.visible = true
	_done = true


# ------------------------------------------------------------ skärm

## Tecknen ritas första gången de syns (en bildruta på 25–35 ms per ny storlek och kontur):
## visa alla storlekar och tecken en gång, osynligt, när rummet laddas.
func _prewarm_fonts() -> void:
	var chars := "0123456789 +-.,:!()●○ abcdefghijklmnopqrstuvwxyzåäöABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖé"
	for spec: Array in [[20, 5], [22, 6], [40, 8], [18, 0], [20, 0], [26, 0], [34, 0]]:
		var l := Label.new()
		l.text = chars
		l.add_theme_font_size_override("font_size", int(spec[0]))
		if int(spec[1]) > 0:
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
			l.add_theme_constant_override("outline_size", int(spec[1]))
		l.modulate.a = 0.01
		_feed.add_child(l)
		get_tree().create_timer(0.5).timeout.connect(l.queue_free)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.custom_minimum_size = Vector2(900, 0)
	r.add_theme_font_size_override("normal_font_size", 18)
	r.add_theme_font_size_override("bold_font_size", 20)
	r.text = "[b]%s[/b] %s [font_size=34][b]%s[/b][/font_size] [font_size=26]%s[/font_size] [font_size=18][b]%s[/b][/font_size]" % [chars, chars, chars, chars, chars]
	r.modulate.a = 0.01
	_feed.add_child(r)
	get_tree().create_timer(0.5).timeout.connect(r.queue_free)


func _build_ui() -> void:
	layer = 5
	_bar = Label.new()
	_bar.position = Vector2(18, 14)
	_bar.add_theme_font_size_override("font_size", 22)
	_bar.add_theme_color_override("font_color", Color(1, 1, 1))
	_bar.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_bar.add_theme_constant_override("outline_size", 6)
	add_child(_bar)
	_feed = Control.new()
	_feed.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	_invoice = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.96, 0.93, 0.96)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	sb.shadow_size = 18
	sb.shadow_color = Color(0, 0, 0, 0.35)
	_invoice.add_theme_stylebox_override("panel", sb)
	_invoice.set_anchors_preset(Control.PRESET_CENTER)
	_invoice.custom_minimum_size = Vector2(520, 0)
	_invoice_text = RichTextLabel.new()
	_invoice_text.bbcode_enabled = true
	_invoice_text.fit_content = true
	_invoice_text.custom_minimum_size = Vector2(520, 0)
	_invoice_text.add_theme_color_override("default_color", Color(0.12, 0.12, 0.12))
	_invoice_text.add_theme_font_size_override("normal_font_size", 18)
	_invoice_text.add_theme_font_size_override("bold_font_size", 20)
	_invoice_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_invoice.add_child(_invoice_text)
	_invoice.visible = false
	_invoice.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			if _done:
				_done = false
				_invoice.visible = false
				_reset_all()
			else:
				click())
	add_child(_invoice)
	_invoice.resized.connect(func() -> void:
		_invoice.position = (get_viewport().get_visible_rect().size - _invoice.size) * 0.5)


func _update_bar() -> void:
	if _bar == null or rooms.is_empty():
		return
	var room: Dictionary = rooms[room_i]
	var dots := ""
	for k: int in per_room:
		dots += "●" if k >= shots else "○"
	_bar.text = "PANG!   %s   %s   Skada: %s kr" % [String(room.get("name", "")), dots, _kr(total)]
	if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
		_bar.text += "   (laddar ...)"
		_bar_wait = true


## Flytande "+399 kr" där det gick sönder.
func _pop(at: Vector3, text: String, note: String) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(at):
		return
	var l := Label.new()
	l.text = text if note == "" else "%s  %s" % [text, note]
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3) if note != "kedjereaktion" else Color(1.0, 0.5, 0.3))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	_feed.add_child(l)
	var sp := cam.unproject_position(at) + Vector2(-30, -20)
	var now := Time.get_ticks_msec()
	_recent = _recent.filter(func(r: Array) -> bool: return now - int(r[1]) < 900)
	var moved := true
	while moved:
		moved = false
		for r: Array in _recent:
			if (r[0] as Vector2).distance_to(sp) < 26.0:
				sp.y -= 28.0
				moved = true
	_recent.append([sp, now])
	l.position = sp
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 60.0, 1.6).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tw.tween_callback(l.queue_free)


func _pop_center(title: String, sub: String) -> void:
	var l := Label.new()
	l.text = title + "\n" + sub
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	_feed.add_child(l)
	l.size = Vector2(get_viewport().get_visible_rect().size.x, 120)
	l.position = Vector2(0, get_viewport().get_visible_rect().size.y * 0.35)
	var tw := l.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


static func _kr(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var n := s.length()
	for i: int in n:
		out += s[i]
		var left := n - 1 - i
		if left > 0 and left % 3 == 0:
			out += " "
	return out
