class_name CtToolbar
extends PanelContainer

var cv
var toast: Callable
var _box: VBoxContainer
var _scroll: ScrollContainer
var _vertical := false
var bottom_pad := 0.0
var side_right := 0.0


func setup(canvas, toast_cb: Callable) -> void:
	cv = canvas
	toast = toast_cb
	add_theme_stylebox_override("panel", CtTheme.box(CtTheme.PANEL, 26))
	_scroll = ScrollContainer.new()
	add_child(_scroll)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(CtDialog._pad(_box, 12, 10, 12, 10))
	cv.tool_changed.connect(_rebuild)
	visible = false


var dock_rect: Callable


func _mode() -> int:
	match int(CtSettings.g("tools_layout")):
		2:
			return 2
		1, 3:
			return 0
		_:
			return 1


func _place() -> void:
	var par := get_parent() as Control
	var ed: Vector2 = par.size if par != null else get_viewport().get_visible_rect().size
	var mode := _mode()
	_vertical = mode == 2
	var want := _box.get_combined_minimum_size() + Vector2(24, 20)
	if _vertical:
		_scroll.custom_minimum_size = Vector2(want.x, minf(want.y, ed.y - 130.0))
	else:
		_scroll.custom_minimum_size = Vector2(minf(want.x, ed.x - 40.0), want.y)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if _vertical else ScrollContainer.SCROLL_MODE_AUTO
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if _vertical else ScrollContainer.SCROLL_MODE_DISABLED
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_KEEP_SIZE)
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END
	reset_size()
	var s := get_combined_minimum_size()
	size = s
	var pos := Vector2.ZERO
	match mode:
		0:
			pos = Vector2((ed.x - s.x) * 0.5, ed.y - s.y - 14.0 - bottom_pad)
		1:
			pos = Vector2((ed.x - s.x) * 0.5, 54.0)
		_:
			pos = Vector2(ed.x - s.x - 10.0 - side_right, 54.0 + maxf(0.0, (ed.y - 54.0 - s.y) * 0.5))
	if dock_rect.is_valid():
		var dr: Rect2 = dock_rect.call()
		if dr.size != Vector2.ZERO and Rect2(pos, s).grow(6.0).intersects(dr):
			match mode:
				0:
					pos.y = dr.position.y - s.y - 8.0
				1:
					pos.y = dr.end.y + 8.0
				_:
					pos.x = dr.position.x - s.x - 8.0
	position = pos


func relayout() -> void:
	if not visible:
		return
	if (_mode() == 2) != _vertical:
		_clear()
		_vertical = _mode() == 2
		match int(cv.tool):
			DrawCanvas.Tool.SELECT:
				_selection_bar()
			DrawCanvas.Tool.TRANSFORM:
				_transform_bar()
	await get_tree().process_frame
	if is_instance_valid(self):
		_place()


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _rebuild() -> void:
	_clear()
	_vertical = _mode() == 2
	match int(cv.tool):
		DrawCanvas.Tool.SELECT:
			visible = true
			_selection_bar()
		DrawCanvas.Tool.TRANSFORM:
			visible = true
			_transform_bar()
			cv.xf.begin()
		_:
			visible = false
	await get_tree().process_frame
	if is_instance_valid(self):
		_place()


func _modes(names: Array, idx: int, cb: Callable) -> void:
	if not _vertical:
		_box.add_child(CtUi.segmented(names, idx, cb))
		return
	for i in names.size():
		var n: int = i
		_box.add_child(_btn("", String(names[i]), n == idx, func():
			cb.call(n)
			_rebuild()))


func _btn(icon: String, text: String, on: bool, cb: Callable) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 42)
	if icon != "":
		b.icon = CtTheme.icon(icon)
		b.expand_icon = true
		CtTheme.center_icon_btn(b)
	else:
		b.text = text
	b.add_theme_color_override("icon_normal_color", CtTheme.ACCENT if on else CtTheme.INK)
	b.add_theme_color_override("font_color", CtTheme.ACCENT if on else CtTheme.INK)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := MarginContainer.new()
	w.add_child(b)
	CtUi.tap(w, cb)
	w.gui_input.connect(func(e: InputEvent):
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			b.modulate.a = 0.55 if mb.pressed else 1.0
		elif e is InputEventMouseMotion and b.modulate.a < 1.0 and w.get_viewport().get_mouse_position().distance_to(w.get_global_rect().get_center()) > 60.0:
			b.modulate.a = 1.0)
	w.mouse_exited.connect(func(): b.modulate.a = 1.0)
	return w


func _row() -> BoxContainer:
	var h: BoxContainer = VBoxContainer.new() if _vertical else HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	_box.add_child(h)
	return h


func _selection_bar() -> void:
	var sel: CtSelection = cv.sel
	_modes(["Automatic", "Freehand", "Rectangle", "Ellipse"], int(sel.mode), func(i: int): sel.mode = i as CtSelection.Mode)
	var r := _row()
	r.add_child(_btn("add", "", not sel.subtract, func():
		sel.subtract = false
		_rebuild()))
	r.add_child(_btn("", "−", sel.subtract, func():
		sel.subtract = true
		_rebuild()))
	r.add_child(_btn("invert", "", false, func(): sel.invert()))
	r.add_child(_btn("copyone", "", false, func(): sel.copy_to_new_layer()))
	r.add_child(_btn("", "Feather", false, func(): sel.feather(10)))
	r.add_child(_btn("colorfill", "", false, func(): sel.fill(cv.color)))
	r.add_child(_btn("menuclear", "", false, func(): sel.delete_pixels()))
	r.add_child(_btn("", "✕", false, func(): sel.clear()))


func _transform_bar() -> void:
	var xf: CtTransform = cv.xf
	_modes(["Freeform", "Uniform", "Distort", "Warp"], mini(int(xf.mode), 1), func(i: int):
		if i >= 2:
			toast.call("Distort & Warp belum tersedia di versi ini.")
			_rebuild()
			return
		xf.mode = i as CtTransform.Mode)
	var r := _row()
	r.add_child(_btn("", "Snap", xf.snap, func():
		xf.snap = not xf.snap
		_rebuild()))
	r.add_child(_btn("fliphorizontal", "", false, func(): xf.flip_h()))
	r.add_child(_btn("flipvertical", "", false, func(): xf.flip_v()))
	r.add_child(_btn("", "45°", false, func(): xf.rotate45()))
	r.add_child(_btn("fittocanvas", "", false, func(): xf.fit()))
	r.add_child(_btn("", "Reset", false, func(): xf.reset()))
	r.add_child(_btn("donetick", "", true, func():
		xf.commit()
		cv.tool = DrawCanvas.Tool.BRUSH))
	var f := _row()
	for d in [["Flip Kanan", "kanan"], ["Flip Kiri", "kiri"], ["Flip Atas", "atas"], ["Flip Bawah", "bawah"]]:
		var dir: String = d[1]
		f.add_child(_btn("", d[0], false, func(): _mirror(dir)))


func _mirror(dir: String) -> void:
	var xf: CtTransform = cv.xf
	if xf.active:
		await xf.commit()
	cv.mirror_half(dir)
	if cv.tool == DrawCanvas.Tool.TRANSFORM:
		xf.begin()
	toast.call("Flip %s" % dir)
