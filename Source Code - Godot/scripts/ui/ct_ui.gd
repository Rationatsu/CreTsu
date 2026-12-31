class_name CtUi
extends RefCounted

static var GROUP := Color("2C2C2E")
static var SEP := Color(1, 1, 1, 0.1)
static var DIM := Color(1, 1, 1, 0.5)


static func tap(c: Control, cb: Callable, thresh := 10.0) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := {"p": Vector2.ZERO, "d": false, "s": Vector2i.ZERO}
	var on_input := func(e: InputEvent):
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := e as InputEventMouseButton
			if mb.pressed:
				st["p"] = mb.global_position
				st["s"] = _scroll_of(c)
				st["d"] = true
			elif st["d"]:
				st["d"] = false
				if mb.global_position.distance_to(st["p"]) < thresh and _scroll_of(c) == st["s"]:
					cb.call()
		elif e is InputEventMouseMotion and st["d"] and (e as InputEventMouseMotion).global_position.distance_to(st["p"]) >= thresh:
			st["d"] = false
	c.gui_input.connect(on_input)


static func _scroll_of(n: Node) -> Vector2i:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return Vector2i((p as ScrollContainer).scroll_horizontal, (p as ScrollContainer).scroll_vertical)
		p = p.get_parent()
	return Vector2i.ZERO


static func scroller(sc: ScrollContainer) -> void:
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.scroll_deadzone = 6


static func install_scroll_patch(tree: SceneTree) -> void:
	tree.node_added.connect(func(n: Node):
		if n is ScrollContainer:
			var sc := n as ScrollContainer
			if sc.scroll_deadzone > 6:
				sc.scroll_deadzone = 6
			if sc.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and not sc.has_meta("h_off"):
				sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			if sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and not sc.has_meta("v_off"):
				sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		elif n is Panel or n is PanelContainer or n is TextureRect or n is ColorRect or n is Button:
			if (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP and _in_scroll(n):
				(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS)


static func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


static func header(parent: Control, t: String) -> void:
	var l := CtDialog.label(t.to_upper(), 12, DIM, false, false)
	parent.add_child(CtDialog._pad(l, 16, 10, 16, 2))


static func footnote(parent: Control, t: String) -> void:
	var l := CtDialog.label(t, 12, DIM, false, false)
	parent.add_child(CtDialog._pad(l, 16, 0, 16, 6))


static func group(parent: Control) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", CtTheme.box(GROUP, 12))
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	parent.add_child(pc)
	return v


static func _sep(g: VBoxContainer) -> void:
	if g.get_child_count() == 0:
		return
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	var r := ColorRect.new()
	r.color = SEP
	r.custom_minimum_size.y = 1
	m.add_child(r)
	g.add_child(m)


static func _row(g: VBoxContainer, label: String, min_h := 48) -> HBoxContainer:
	_sep(g)
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = min_h
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", CtTheme.TXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	g.add_child(CtDialog._pad(h, 16, 0, 14, 0))
	return h


static func switch_row(g: VBoxContainer, label: String, on: bool, cb: Callable) -> CtSwitch:
	var h := _row(g, label)
	var s := CtSwitch.new(on)
	s.toggled.connect(func(v: bool): cb.call(v))
	h.add_child(s)
	return s


static func slider_row(g: VBoxContainer, label: String, lo: float, hi: float, step: float, val: float, fmt: Callable, cb: Callable) -> CtSlider:
	_sep(g)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var top := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", CtTheme.TXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)
	var vl := Label.new()
	vl.add_theme_font_size_override("font_size", 15)
	vl.add_theme_color_override("font_color", DIM)
	top.add_child(vl)
	v.add_child(top)
	var s := CtSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.custom_minimum_size.y = 34
	vl.text = fmt.call(val)
	s.value_changed.connect(func(x: float):
		vl.text = fmt.call(x)
		cb.call(x))
	v.add_child(s)
	g.add_child(CtDialog._pad(v, 16, 10, 8, 4))
	return s


static func choice_row(host: Node, g: VBoxContainer, label: String, options: Array, index: int, cb: Callable) -> void:
	var h := _row(g, label)
	var val := Label.new()
	val.text = options[index]
	val.add_theme_font_size_override("font_size", 16)
	val.add_theme_color_override("font_color", DIM)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(val)
	var ch := TextureRect.new()
	ch.texture = CtTheme.icon("menuchevron")
	ch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ch.custom_minimum_size = Vector2(14, 14)
	ch.modulate = DIM
	ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ch)
	var cur := [index]
	tap(h, func():
		var items: Array = []
		for i in options.size():
			var idx := i
			items.append({"label": options[i], "checked": cur[0] == i, "cb": func():
				cur[0] = idx
				val.text = options[idx]
				cb.call(idx)})
		var r := h.get_global_rect()
		CtMenu.show(host, items, Vector2i(int(r.end.x) - 230, int(r.end.y)), 220))


static func nav_row(g: VBoxContainer, label: String, summary: String, cb: Callable) -> void:
	var h := _row(g, label, 52)
	if summary != "":
		var val := Label.new()
		val.text = summary
		val.add_theme_font_size_override("font_size", 16)
		val.add_theme_color_override("font_color", DIM)
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(val)
	var ch := TextureRect.new()
	ch.texture = CtTheme.icon("menuchevron")
	ch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ch.custom_minimum_size = Vector2(14, 14)
	ch.modulate = DIM
	ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ch)
	tap(h, cb)


static func button_row(g: VBoxContainer, label: String, danger: bool, cb: Callable) -> void:
	var h := _row(g, label)
	var l: Label = h.get_child(0)
	l.add_theme_color_override("font_color", CtTheme.DANGER if danger else CtTheme.ACCENT)
	tap(h, cb)


static func info_row(g: VBoxContainer, label: String, value: String) -> void:
	var h := _row(g, label)
	var v := Label.new()
	v.text = value
	v.add_theme_font_size_override("font_size", 16)
	v.add_theme_color_override("font_color", DIM)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)


static func segmented(names: Array, index: int, cb: Callable) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.08), 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	pc.add_child(h)
	var btns: Array[Button] = []
	var paint := func(sel: int):
		for k in btns.size():
			var on := k == sel
			var sb := CtTheme.box(Color(0.39, 0.39, 0.40) if on else Color(0, 0, 0, 0), 8)
			for st in ["normal", "hover", "pressed", "focus"]:
				btns[k].add_theme_stylebox_override(st, sb if st != "focus" else StyleBoxEmpty.new())
			var col := CtTheme.TXT if on else CtTheme.fg(0.75)
			for c in ["font_color", "font_hover_color", "font_pressed_color"]:
				btns[k].add_theme_color_override(c, col)
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 32
		b.add_theme_font_size_override("font_size", 14)
		var idx := i
		b.pressed.connect(func():
			paint.call(idx)
			cb.call(idx))
		btns.append(b)
		h.add_child(b)
	paint.call(index)
	pc.set_meta("select", paint)
	return pc
