class_name CtMenu
extends RefCounted

static var PANEL := Color(0.149, 0.149, 0.149, 1.0)
static var TEXT := Color.WHITE
static var TEXT_DIM := Color(1, 1, 1, 0.3)


static func light_box(radius := 28) -> StyleBoxFlat:
	var sb := CtTheme.box(PANEL, radius)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func show(host: Node, items: Array, at: Vector2i, width := 240) -> CtPopup:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", light_box())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.custom_minimum_size.x = width
	var est := 0.0
	for it in items:
		if it == null:
			var sep := HSeparator.new()
			sep.modulate = CtTheme.fg(0.15)
			v.add_child(sep)
			est += 9.0
			continue
		if it.has("header"):
			var hl := CtDialog.label(String(it["header"]).to_upper(), 11, CtTheme.fg(0.45), true, false)
			v.add_child(CtDialog._pad(hl, 14, 10, 8, 2))
			est += 30.0
			continue
		est += 48.0
		var b := Button.new()
		var label: String = it["label"]
		if it.get("checked", null) != null:
			label += "   " + ("●" if it["checked"] else "○")
		b.text = label
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 48
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = it.get("disabled", false)
		b.icon = CtTheme.icon(it["icon"]) if it.get("icon", "") != "" else CtTheme.blank_icon()
		b.add_theme_constant_override("icon_max_width", 22)
		b.add_theme_font_size_override("font_size", 17)
		var col := CtTheme.DANGER if it.get("danger", false) else TEXT
		for c in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(c, col)
		for c in ["font_disabled_color", "icon_disabled_color"]:
			b.add_theme_color_override(c, TEXT_DIM)
		var hov := CtTheme.box(CtTheme.fg(0.08), 12)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", CtTheme.box(CtTheme.fg(0.16), 12))
		b.add_theme_stylebox_override("normal", CtTheme.box(Color(0, 0, 0, 0), 12))
		var cb: Callable = it["cb"]
		b.pressed.connect(func():
			p.hide()
			cb.call())
		v.add_child(b)
	var sc := ScrollContainer.new()
	var vh := host.get_viewport().get_visible_rect().size.y
	sc.custom_minimum_size = Vector2(width, minf(est + 4.0, vh - 80.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 6
	sc.add_child(v)
	p.add_child(sc)
	host.add_child(p)
	p.popup_hide.connect(p.queue_free)
	p.popup(Rect2i(at, Vector2i(width + 20, 0)))
	return p
