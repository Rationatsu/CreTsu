class_name CtDialog
extends RefCounted

static var CARD := Color("2B2B2D")
static var LINE := Color(1, 1, 1, 0.14)


static func shell(host: Node, card_style: StyleBox, min_w := 280.0, dim := 0.45) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 70
	host.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, dim)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", card_style)
	card.custom_minimum_size.x = min_w
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	_animate_in(card, back, dim)
	return {"layer": layer, "card": card, "box": box, "back": back}


static func _animate_in(card: Control, back: ColorRect, dim: float) -> void:
	card.modulate.a = 0.0
	back.color.a = 0.0
	await card.get_tree().process_frame
	if not is_instance_valid(card):
		return
	card.pivot_offset = card.size / 2.0
	var tw := card.create_tween()
	tw.tween_method(func(t: float):
		var k := CtMotion.bezier(0.2, 0.8, 0.5, 1.0, t)
		card.scale = Vector2.ONE * lerpf(1.12, 1.0, k)
		card.modulate.a = clampf(t * 3.0, 0.0, 1.0)
		back.color.a = dim * k, 0.0, 1.0, 0.25)


static func dismiss(d: Dictionary) -> void:
	var card: Control = d["card"]
	var layer: CanvasLayer = d["layer"]
	if not is_instance_valid(card):
		return
	var tw := card.create_tween()
	tw.tween_method(func(t: float):
		card.scale = Vector2.ONE * lerpf(1.0, 0.94, t)
		card.modulate.a = 1.0 - t
		(d["back"] as ColorRect).color.a = 0.45 * (1.0 - t), 0.0, 1.0, 0.15)
	tw.tween_callback(layer.queue_free)


static func label(t: String, size: int, color: Color, bold := false, center := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", load("res://assets/fonts/Inter-SemiBold.ttf"))
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _pad(c: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(c)
	return m


static func buttons(d: Dictionary, buttons: Array) -> void:
	var box: VBoxContainer = d["box"]
	var sep := ColorRect.new()
	sep.color = LINE
	sep.custom_minimum_size.y = 1
	box.add_child(sep)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	box.add_child(row)
	for i in buttons.size():
		if i > 0:
			var vs := ColorRect.new()
			vs.color = LINE
			vs.custom_minimum_size.x = 1
			row.add_child(vs)
		var spec: Array = buttons[i]
		var kind: String = spec[2] if spec.size() > 2 else "normal"
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 46
		var col := CtTheme.DANGER if kind == "danger" else CtTheme.ACCENT
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, col)
		if kind != "normal":
			b.add_theme_font_override("font", load("res://assets/fonts/Inter-SemiBold.ttf"))
		for st in ["normal", "hover"]:
			b.add_theme_stylebox_override(st, CtTheme.box(Color(0, 0, 0, 0), 0))
		b.add_theme_stylebox_override("pressed", CtTheme.box(CtTheme.fg(0.08), 0))
		var cb: Callable = spec[1]
		b.pressed.connect(func():
			dismiss(d)
			if cb.is_valid():
				cb.call())
		row.add_child(b)


static func _frame(host: Node, title: String, message: String, content: Control) -> Dictionary:
	var d := shell(host, CtTheme.box(CARD, 16))
	var box: VBoxContainer = d["box"]
	var top := VBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	if title != "":
		top.add_child(label(title, 17, CtTheme.TXT, true))
	if message != "":
		top.add_child(label(message, 14, CtTheme.fg(0.65)))
	if content != null:
		top.add_child(content)
	box.add_child(_pad(top, 20, 20, 20, 18))
	return d


static func confirm(host: Node, title: String, message: String, ok_text: String, on_ok: Callable, danger := false) -> void:
	var d := _frame(host, title, message, null)
	buttons(d, [["Batal", Callable()], [ok_text, on_ok, "danger" if danger else "bold"]])


static func ios_confirm(host: Node, title: String, message: String, cancel_text: String, ok_text: String, on_ok: Callable) -> void:
	var d := shell(host, CtTheme.box(Color(0.17, 0.17, 0.18, 0.96), 14), 270.0)
	var top := VBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.add_child(label(title, 17, CtTheme.TXT, true))
	top.add_child(label(message, 13, CtTheme.fg(0.75)))
	(d["box"] as VBoxContainer).add_child(_pad(top, 18, 18, 18, 16))
	buttons(d, [[cancel_text, Callable()], [ok_text, on_ok, "bold"]])


static func alert(host: Node, title: String, content: Control) -> void:
	var d := _frame(host, title, "", content)
	buttons(d, [["Selesai", Callable(), "bold"]])


static func custom(host: Node, title: String, content: Control, ok_text: String, on_ok: Callable) -> void:
	var d := _frame(host, title, "", content)
	buttons(d, [["Batal", Callable()], [ok_text, on_ok, "bold"]])


static func text_input(host: Node, title: String, init: String, on_ok: Callable) -> void:
	var le := LineEdit.new()
	le.text = init
	le.custom_minimum_size = Vector2(240, 38)
	le.add_theme_stylebox_override("normal", CtTheme.box(CtTheme.fg(0.1), 10))
	le.add_theme_stylebox_override("focus", CtTheme.box(CtTheme.fg(0.14), 10, CtTheme.ACCENT, 1))
	var d := _frame(host, title, "", le)
	buttons(d, [["Batal", Callable()], ["Simpan", func(): on_ok.call(le.text.strip_edges()), "bold"]])
	le.grab_focus.call_deferred()
	le.select_all.call_deferred()
