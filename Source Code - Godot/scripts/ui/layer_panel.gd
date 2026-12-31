class_name LayerPanel
extends PanelContainer

var canvas: DrawCanvas
var wheel: CtWheel
var _swatches: HBoxContainer
signal color_picked(c: Color)
var _list: VBoxContainer
var _scroll: ScrollContainer
var _rows: Array[LayerRow] = []
var _drop_row: LayerRow
var _drop_mode := ""
var _bg_check: CtCheck
var _bg_swatch: Button


func _dock_box() -> StyleBox:
	var s := CtTheme.box(CtTheme.PANEL, 18, CtTheme.fg(0.12), 1)
	s.corner_radius_top_left = 70
	s.set_content_margin_all(10)
	return s


func fit_wheel(height: float) -> void:
	var d := clampf(height * 0.34, 110.0, 220.0)
	wheel.custom_minimum_size = Vector2(d, d)
	_swatches.visible = height >= 520.0


func setup(c: DrawCanvas) -> void:
	canvas = c
	add_theme_stylebox_override("panel", _dock_box())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	wheel = CtWheel.new()
	wheel.custom_minimum_size = Vector2(200, 200)
	wheel.color_changed.connect(func(c: Color): color_picked.emit(c))
	v.add_child(wheel)
	_swatches = HBoxContainer.new()
	_swatches.alignment = BoxContainer.ALIGNMENT_CENTER
	_swatches.add_theme_constant_override("separation", 6)
	v.add_child(_swatches)
	var arc := [0, 6, 10, 10, 6, 0]
	var cols := ["f7ecd2", "bd6650", "24899c", "62d6e8", "14222a", "f2c879"]
	for i in cols.size():
		var col := Color(cols[i])
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(32, 40)
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.position.y = arc[i]
		sw.size = Vector2(30, 28)
		for st in ["normal", "hover", "pressed"]:
			sw.add_theme_stylebox_override(st, CtTheme.box(col, 8, CtTheme.fg(0.25), 1))
		sw.pressed.connect(func():
			wheel.set_color(col)
			color_picked.emit(col))
		holder.add_child(sw)
		_swatches.add_child(holder)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Button.new()
	title.text = "Lapisan"
	title.icon = CtTheme.icon("menuchevron")
	title.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.add_theme_constant_override("icon_max_width", 12)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.custom_minimum_size.x = 0
	title.pressed.connect(func(): _title_menu(title))
	head.add_child(title)
	var plus := Button.new()
	plus.icon = CtTheme.icon("add")
	plus.add_theme_constant_override("icon_max_width", 22)
	plus.custom_minimum_size = Vector2(44, 38)
	plus.pressed.connect(func(): _plus_menu(plus))
	plus.focus_mode = Control.FOCUS_NONE
	plus.size_flags_horizontal = Control.SIZE_SHRINK_END
	CtTheme.center_icon_btn(plus)
	head.add_child(plus)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	CtUi.scroller(_scroll)
	v.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	_scroll.add_child(_list)
	_clip_btn = Button.new()
	_clip_btn.text = "Clipping"
	_clip_btn.icon = CtTheme.icon("fittocanvas")
	_clip_btn.add_theme_constant_override("icon_max_width", 18)
	_clip_btn.custom_minimum_size.y = 38
	_clip_btn.focus_mode = Control.FOCUS_NONE
	_clip_btn.toggle_mode = false
	_clip_btn.pressed.connect(func():
		var cl: CtLayer = canvas.current
		if cl != null and (cl.clipped or canvas.can_clip(cl)):
			canvas.set_prop(cl, "clipped", not cl.clipped))
	v.add_child(_clip_btn)
	var bgrow := PanelContainer.new()
	bgrow.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.ROW, 8))
	v.add_child(bgrow)
	var bh := HBoxContainer.new()
	bgrow.add_child(bh)
	var sp := Control.new()
	sp.custom_minimum_size.x = 6
	bh.add_child(sp)
	_bg_swatch = Button.new()
	_bg_swatch.custom_minimum_size = Vector2(44, 34)
	_bg_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bg_swatch.pressed.connect(func(): _bg_color_popup())
	bh.add_child(_bg_swatch)
	var bl := Label.new()
	bl.text = "Warna latar"
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(bl)
	_bg_check = CtCheck.new()
	_bg_check.toggled.connect(func(on: bool): canvas.set_bg_visible(on))
	bh.add_child(_bg_check)
	canvas.layers_changed.connect(refresh)
	visibility_changed.connect(func():
		if _stale and is_visible_in_tree():
			refresh())
	refresh()


var _clip_btn: Button


func _sync_clip_btn() -> void:
	if _clip_btn == null:
		return
	var cl: CtLayer = canvas.current
	var on := cl != null and cl.clipped
	_clip_btn.disabled = cl == null or (not on and not canvas.can_clip(cl))
	var sb := CtTheme.box(Color("2f7be8") if on else CtTheme.ROW, 8)
	for n in ["normal", "hover", "pressed", "disabled"]:
		_clip_btn.add_theme_stylebox_override(n, sb)
	_clip_btn.add_theme_color_override("font_color", Color.WHITE if on else CtTheme.TXT)
	_clip_btn.add_theme_color_override("icon_normal_color", Color.WHITE if on else CtTheme.TXT)


var _stale := false


func refresh() -> void:
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	_sync_clip_btn()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows.clear()
	for row in canvas.panel_rows():
		var l: CtLayer = row["layer"]
		var depth: int = row["depth"]
		var st := {"selected": l == canvas.current and not canvas.edit_mask,
			"picked": canvas.picked.has(l), "owner": l == canvas.current and canvas.edit_mask}
		_add_row(l, "group" if l.is_group else "layer", depth, st, l.visible)
		if l.mask != null and not l.is_group:
			var ms := {"selected": l == canvas.current and canvas.edit_mask, "picked": false, "owner": false}
			_add_row(l, "mask", depth, ms, true)
	_bg_swatch.add_theme_stylebox_override("normal", CtTheme.box(canvas.bg_color, 6, CtTheme.fg(0.3), 1))
	_bg_swatch.add_theme_stylebox_override("hover", CtTheme.box(canvas.bg_color, 6, CtTheme.TXT, 1))
	_bg_swatch.add_theme_stylebox_override("pressed", CtTheme.box(canvas.bg_color, 6, CtTheme.TXT, 1))
	_bg_check.checked = canvas.bg_visible


func _add_row(l: CtLayer, kind: String, depth: int, st: Dictionary, vis_on: bool) -> void:
	var r := LayerRow.new()
	r.scroll = _scroll
	r.setup(l, kind, depth, st, vis_on)
	r.tapped.connect(_on_tap)
	r.blend_pressed.connect(_blend_popup)
	r.visible_toggled.connect(func(lay: CtLayer, on: bool): canvas.set_prop(lay, "visible", on))
	r.chevron.connect(func(lay: CtLayer): canvas.toggle_expand(lay))
	r.action.connect(_on_action)
	r.dragged.connect(_on_drag)
	r.dropped.connect(_on_drop)
	_list.add_child(r)
	_rows.append(r)


func _on_tap(l: CtLayer, kind: String, ctrl: bool) -> void:
	if ctrl:
		canvas.toggle_pick(l)
		return
	if not canvas.picked.is_empty():
		canvas.clear_picks()
	var row := _row_of(l, kind)
	if kind == "mask":
		if canvas.current == l and canvas.edit_mask:
			_options_menu(l, "mask", row)
		else:
			canvas.select_mask(l)
	elif canvas.current == l and not canvas.edit_mask:
		_options_menu(l, kind, row)
	else:
		canvas.select_layer(l)


func _row_of(l: CtLayer, kind: String) -> LayerRow:
	for r in _rows:
		if r.layer == l and r.kind == kind:
			return r
	return null


func _on_action(l: CtLayer, act: String) -> void:
	match act:
		"lock": canvas.set_prop(l, "locked", not l.locked)
		"dup": canvas.duplicate_layer(l)
		"del": canvas.delete_layer(l)
		"delmask": canvas.delete_mask(l)


func _on_drag(l: CtLayer, gy: float) -> void:
	if _drop_row != null:
		_drop_row.set_drop("")
	_drop_row = null
	_drop_mode = ""
	for r in _rows:
		var rect := r.get_global_rect()
		if gy >= rect.position.y and gy <= rect.end.y and r.layer != l:
			var t := (gy - rect.position.y) / maxf(rect.size.y, 1.0)
			_drop_row = r
			if r.kind == "group" and t > 0.25 and t < 0.75:
				_drop_mode = "into"
			elif t < 0.5:
				_drop_mode = "above"
			else:
				_drop_mode = "below"
			r.set_drop(_drop_mode)
			break
	var sr := _scroll.get_global_rect()
	if gy < sr.position.y + 30:
		_scroll.scroll_vertical -= 12
	elif gy > sr.end.y - 30:
		_scroll.scroll_vertical += 12


func _on_drop(l: CtLayer, _gy: float) -> void:
	var tgt := _drop_row
	var mode := _drop_mode
	if tgt != null:
		tgt.set_drop("")
	_drop_row = null
	_drop_mode = ""
	if tgt == null:
		return
	canvas.move_layer_to(l, tgt.layer, mode)


func _menu_pos(anchor: Control, left := false) -> Vector2i:
	var r := anchor.get_global_rect()
	return Vector2i(int(r.position.x) - (230 if left else 0), int(r.end.y) if not left else int(r.position.y))


func _title_menu(anchor: Control) -> void:
	var has_pick := not canvas.picked.is_empty()
	var items: Array = [
		{"label": "Pilih semua", "icon": "gesturelayerselect", "cb": func(): canvas.pick_all()},
		null,
	]
	if has_pick:
		items.append({"label": "Jadikan grup", "icon": "folder-fill", "cb": func(): canvas.group_targets()})
		items.append({"label": "Gabung", "icon": "swipe-clear", "cb": func(): canvas.merge_picked()})
		items.append({"label": "Batal pilih", "cb": func(): canvas.clear_picks()})
		items.append(null)
	items.append({"label": "Duplikat", "icon": "copyduplicate", "cb": func(): canvas.duplicate_layer()})
	items.append(null)
	items.append({"label": "Hapus", "icon": "menuclear", "danger": true, "cb": func(): canvas.delete_layer()})
	CtMenu.show(get_tree().root, items, _menu_pos(anchor))


func _plus_menu(anchor: Control) -> void:
	var items: Array = [
		{"label": "Lapisan", "icon": "menunewlayer", "cb": func(): canvas.add_layer()},
		{"label": "Layer Vector", "icon": "add", "cb": func(): canvas.add_vector_layer()},
		{"label": "Folder", "icon": "folder-fill", "cb": func(): canvas.add_group()},
	]
	if not canvas.picked.is_empty():
		items.append({"label": "Jadikan grup", "icon": "folder-fill", "cb": func(): canvas.group_targets()})
	var p := _menu_pos(anchor)
	p.x -= 150
	CtMenu.show(get_tree().root, items, p, 190)


func _options_menu(l: CtLayer, kind: String, row: Control) -> void:
	var items: Array = []
	var unlocked := not l.locked
	var edit_cb := func(): _rename_popup(l, row)
	if kind == "group":
		if unlocked:
			items.append({"label": "Ganti nama", "cb": edit_cb})
			items.append({"label": "Bubarkan grup", "cb": func(): canvas.ungroup(l)})
			items.append({"label": "Ratakan grup", "cb": func(): canvas.flatten_group(l)})
	elif kind == "mask":
		items.append({"label": "Isi putih", "cb": func(): canvas.fill_layer(l)})
		items.append({"label": "Bersihkan (tampil semua)", "cb": func(): canvas.clear_layer(l)})
		items.append({"label": "Hapus mask", "danger": true, "cb": func(): canvas.delete_mask(l)})
	else:
		if l.is_vector:
			items.append({"label": "Jadikan raster", "cb": func(): canvas.rasterize_vector(l)})
		if unlocked:
			items.append({"label": "Ganti nama", "cb": edit_cb})
			items.append({"label": "Isi lapisan", "cb": func(): canvas.fill_layer(l)})
			items.append({"label": "Bersihkan", "cb": func(): canvas.clear_layer(l)})
			items.append({"label": "Alpha lock", "checked": l.alpha_lock, "cb": func(): canvas.set_prop(l, "alpha_lock", not l.alpha_lock)})
		if l.mask == null:
			items.append({"label": "Mask", "cb": func(): canvas.add_mask(l)})
		items.append({"label": "Clipping mask", "checked": l.clipped, "cb": func(): canvas.set_prop(l, "clipped", not l.clipped)})
		items.append({"label": "Referensi", "checked": l.is_reference, "cb": func(): canvas.set_prop(l, "is_reference", not l.is_reference)})
		if unlocked:
			items.append(null)
			items.append({"label": "Gabung ke bawah", "icon": "swipe-clear", "cb": func(): canvas.merge_down(l)})
		items.append({"label": "Masuk grup di atas", "cb": func(): canvas.enter_group_above(l)})
		items.append({"label": "Keluar grup", "cb": func(): canvas.leave_group(l)})
	if items.is_empty():
		return
	var r := row.get_global_rect()
	CtMenu.show(get_tree().root, items, Vector2i(int(r.position.x) - 238, int(r.position.y) - 10), 210)


func _rename_popup(l: CtLayer, row: Control) -> void:
	var p := CtPopup.new()
	var le := LineEdit.new()
	le.text = l.name
	le.custom_minimum_size = Vector2(240, 40)
	le.select_all_on_focus = true
	le.text_submitted.connect(func(s: String):
		p.hide()
		canvas.set_prop(l, "name", s))
	p.add_child(le)
	get_tree().root.add_child(p)
	p.popup_hide.connect(p.queue_free)
	var r := row.get_global_rect()
	p.popup(Rect2i(Vector2i(int(r.position.x) - 262, int(r.position.y)), Vector2i(260, 0)))
	le.grab_focus()


func _blend_popup(l: CtLayer, anchor: Control) -> void:
	var p := CtPopup.new()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(250, 0)
	v.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	var ol := Label.new()
	ol.text = "Opasitas"
	ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ol)
	var ov := Label.new()
	head.add_child(ov)
	v.add_child(head)
	var sl := CtSlider.new()
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 1
	sl.custom_minimum_size.y = 26
	sl.set_value_no_signal(l.opacity * 100.0)
	ov.text = "Maks" if l.opacity >= 0.995 else "%d%%" % int(l.opacity * 100.0)
	sl.drag_started.connect(func(): canvas.begin_change())
	sl.value_changed.connect(func(x: float):
		ov.text = "Maks" if x >= 99.5 else "%d%%" % int(x)
		canvas.set_opacity_live(l, x / 100.0))
	sl.drag_ended.connect(func(_c: bool): canvas.layers_changed.emit())
	v.add_child(sl)
	var scr := ScrollContainer.new()
	scr.custom_minimum_size = Vector2(250, 300)
	CtUi.scroller(scr)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	scr.add_child(col)
	v.add_child(scr)
	var btns: Array[Button] = []
	for i in CtLayer.BLEND_NAMES.size():
		var b := Button.new()
		b.text = CtLayer.BLEND_NAMES[i]
		b.icon = CtTheme.icon(CtLayer.blend_icon(i))
		b.add_theme_constant_override("icon_max_width", 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 36
		var idx := i
		b.pressed.connect(func():
			canvas.set_prop(l, "blend", idx)
			for k in btns.size():
				_style_blend_btn(btns[k], k == idx))
		btns.append(b)
		_style_blend_btn(b, i == l.blend)
		col.add_child(b)
	p.add_child(v)
	get_tree().root.add_child(p)
	p.popup_hide.connect(p.queue_free)
	var r := anchor.get_global_rect()
	p.popup(Rect2i(Vector2i(int(r.position.x) - 280, int(r.position.y) - 40), Vector2i(270, 0)))
	await get_tree().process_frame
	scr.scroll_vertical = maxi(0, l.blend * 36 - 130)


func _style_blend_btn(b: Button, on: bool) -> void:
	var s := CtTheme.box(CtTheme.ROW_SEL if on else Color.TRANSPARENT, 8)
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, s)
	var ink := CtTheme.TXT if on else CtTheme.INK
	for n in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(n, ink)


func _bg_color_popup() -> void:
	var p := CtPopup.new()
	var cp := ColorPicker.new()
	cp.color = canvas.bg_color
	cp.edit_alpha = false
	cp.color_modes_visible = false
	cp.can_add_swatches = false
	cp.presets_visible = false
	cp.color_changed.connect(func(c: Color):
		canvas.bg_color = c
		canvas._refresh_scene())
	p.popup_hide.connect(func():
		canvas.layers_changed.emit()
		p.queue_free())
	p.add_child(cp)
	get_tree().root.add_child(p)
	var r := _bg_swatch.get_global_rect()
	p.popup(Rect2i(Vector2i(int(r.position.x) - 300, int(r.position.y) - 330), Vector2i(0, 0)))
