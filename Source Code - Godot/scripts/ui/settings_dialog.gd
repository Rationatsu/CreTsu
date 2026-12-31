class_name SettingsDialog
extends RefCounted

const TAB_ABOUT := 6
const TAB_EXPORT := 7
static var apply_brush: Callable
static var on_theme_changed: Callable
static var on_edit_ui: Callable
static var on_layout_changed: Callable
static var on_side_changed: Callable
static var cur: Dictionary = {}
static var cur_tab := 0


const TAB_GENERAL := 0
const TAB_CANVAS := 1
const TAB_GESTURE := 2
const TAB_BRUSH := 3
const TAB_USER := 4
const TAB_KEYS := 5
const TAB_AUDIO := 8
const TAB_STORAGE := 9
const TAB_PEN := 10
const TAB_LOOK := 11
const MAIN_TABS := [[TAB_GENERAL, "Umum"], [TAB_CANVAS, "Kanvas"], [TAB_GESTURE, "Gestur"], [TAB_AUDIO, "Audio"], [TAB_STORAGE, "Penyimpanan"]]
const PARENT := {3: TAB_CANVAS, 4: TAB_GENERAL, 5: TAB_GENERAL, 6: TAB_GENERAL, 7: TAB_STORAGE, 10: TAB_CANVAS, 11: TAB_GENERAL}
const CONTENT_W := 750.0
static var pal: Dictionary = {}
static var narrow := false
const NARROW_W := 600.0


static func _palette() -> Dictionary:
	var light := CtTheme.current == "light"
	return {"dim": CtTheme.fg(0.6), "line": CtTheme.fg(0.1), "ctl": CtTheme.fg(0.08), "edge": CtTheme.fg(0.16),
		"teal": Color("1F9AA5") if light else Color("2BAEB9"), "sel": Color("BFE4E8") if light else Color("2F6F7C")}


static func is_open() -> bool:
	if not cur.has("layer") or not is_instance_valid(cur["layer"]):
		return false
	var layer := cur["layer"] as Node
	return not layer.is_queued_for_deletion() and not layer.has_meta("closing")


static func close() -> void:
	if not is_open():
		return
	var layer := cur["layer"] as Node
	layer.set_meta("closing", true)
	var gal: Gallery = cur.get("gallery")
	if gal != null and is_instance_valid(gal):
		gal.refresh()
		gal._more_btn.text = CtI18n.t("Selengkapnya")
		_fade_gallery(gal, 1.0)
	var page: Control = cur["card"]
	var back: ColorRect = cur["back"]
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := page.create_tween().set_parallel(true)
	tw.tween_property(page, "modulate:a", 0.0, 0.16)
	tw.tween_property(back, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(layer.queue_free)


static func _fade_gallery(gal: Gallery, to: float) -> void:
	if gal.has_meta("fade"):
		var old: Tween = gal.get_meta("fade")
		if old != null and old.is_valid():
			old.kill()
	var tw := gal.create_tween().set_parallel(true)
	for c: Control in [gal._scroll, gal._empty, gal._actions]:
		tw.tween_property(c, "modulate:a", to, 0.18)
	gal.set_meta("fade", tw)


static func open(host: Node, canvas: DrawCanvas, tab := 0) -> void:
	if cur.has("layer") and is_instance_valid(cur["layer"]):
		(cur["layer"] as Node).queue_free()
	pal = _palette()
	var gal: Gallery = null
	var g_node = host.get("gallery")
	if g_node != null and is_instance_valid(g_node) and (g_node as Gallery).visible:
		gal = g_node as Gallery
	narrow = host.get_viewport().get_visible_rect().size.x < NARROW_W
	var layer := CanvasLayer.new()
	layer.layer = 70
	host.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color.TRANSPARENT
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(page)
	if gal == null:
		_editor_background(host, back, page)
	var d := {"layer": layer, "card": page, "back": back, "box": null, "gallery": gal}
	cur = d
	cur_tab = tab
	CtSwitch.tint = pal["teal"]
	CtSlider.tint = pal["teal"]

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	page.add_child(v)
	d["box"] = v
	if gal == null:
		var head := HBoxContainer.new()
		head.add_child(_button("‹  Kembali", func(): SettingsDialog.close()))
		v.add_child(CtDialog._pad(head, 12, 8, 12, 0))

	var tab_sc := ScrollContainer.new()
	tab_sc.set_meta("v_off", true)
	CtUi.scroller(tab_sc)
	tab_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	v.add_child(CtDialog._pad(tab_sc, 8, 4, 8, 0))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	tab_sc.add_child(tabs)
	var ind := {"x": 0.0, "w": 0.0, "tw": null}
	tabs.draw.connect(func(): tabs.draw_rect(Rect2(ind["x"], tabs.size.y - 3.0, ind["w"], 3.0), SettingsDialog.pal["teal"]))
	var rule := ColorRect.new()
	rule.color = pal["line"]
	rule.custom_minimum_size.y = 1
	var rule_box := CtDialog._pad(rule, 16, 0, 16, 0)
	v.add_child(rule_box)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	CtUi.scroller(sc)
	v.add_child(sc)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	var column := CtDialog._pad(body, 16, 16, 16, 24)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(column)

	var show_ref := [Callable()]
	var go := func(i: int): (show_ref[0] as Callable).call(i, true)
	var prev := [-1.0]
	var show_tab := func(i: int, animate: bool):
		SettingsDialog.cur_tab = i
		var main_tab: int = PARENT.get(i, i)
		var active: Button = null
		var order := 0.0
		for k in tabs.get_child_count():
			var c := tabs.get_child(k) as Button
			var on: bool = int(c.get_meta("tab")) == main_tab
			_paint_tab(c, on)
			if on:
				active = c
				order = k + (0.5 if i != main_tab else 0.0)
		for c in body.get_children():
			body.remove_child(c)
			c.queue_free()
		sc.scroll_vertical = 0
		_build_tab(host, body, canvas, d, i, go)
		if active != null:
			_move_indicator(tabs, tab_sc, ind, active, animate and prev[0] >= 0.0)
		if animate:
			_enter(body, -1.0 if order < prev[0] else 1.0)
		prev[0] = order
	show_ref[0] = show_tab
	for t in MAIN_TABS:
		var id: int = t[0]
		var b := Button.new()
		b.text = t[1]
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(72 if narrow else 96, 48)
		b.add_theme_font_size_override("font_size", 15 if narrow else 17)
		b.set_meta("tab", id)
		b.pressed.connect(func(): go.call(id))
		tabs.add_child(b)

	var fit := func():
		var side := int(maxf(12.0, (page.size.x - CONTENT_W) / 2.0))
		column.add_theme_constant_override("margin_left", side)
		column.add_theme_constant_override("margin_right", side)
		var rs := int(maxf(12.0, (page.size.x - CONTENT_W - 640.0) / 2.0))
		rule_box.add_theme_constant_override("margin_left", rs)
		rule_box.add_theme_constant_override("margin_right", rs)
		var now := page.size.x < NARROW_W
		if now != SettingsDialog.narrow:
			SettingsDialog.narrow = now
			show_tab.call(SettingsDialog.cur_tab, false)
		for c in tabs.get_children():
			if int(c.get_meta("tab")) == int(PARENT.get(SettingsDialog.cur_tab, SettingsDialog.cur_tab)):
				_move_indicator(tabs, tab_sc, ind, c, false)
	page.resized.connect(fit)
	fit.call_deferred()

	if gal != null:
		_attach_gallery(gal, page, layer)
	layer.tree_exiting.connect(func():
		if SettingsDialog.cur.get("layer") == layer:
			CtSwitch.tint = Color.TRANSPARENT
			CtSlider.tint = Color.TRANSPARENT)
	page.modulate.a = 0.0
	back.modulate.a = 0.0
	var tw := page.create_tween().set_parallel(true)
	tw.tween_property(page, "modulate:a", 1.0, 0.2)
	tw.tween_property(back, "modulate:a", 1.0, 0.2)
	show_tab.call(tab, true)


static func _editor_background(host: Node, back: ColorRect, page: Control) -> void:
	back.color = Gallery.BG
	back.add_child(load("res://scripts/ui/ct_wallpaper.gd").new())
	if int(Time.get_datetime_dict_from_system().get("month", 0)) == 12:
		var art := TextureRect.new()
		art.texture = load("res://assets/bg_winter.jpg") as Texture2D
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.modulate.a = 0.25
		back.add_child(art)
	var ed = host.get("editor")
	if ed != null and is_instance_valid(ed):
		var e := ed as Control
		page.offset_left = e.offset_left
		page.offset_top = e.offset_top
		page.offset_right = e.offset_right
		page.offset_bottom = e.offset_bottom


static func _move_indicator(tabs: HBoxContainer, tab_sc: ScrollContainer, ind: Dictionary, b: Button, animate: bool) -> void:
	await tabs.get_tree().process_frame
	if not is_instance_valid(tabs) or not is_instance_valid(b):
		return
	tab_sc.ensure_control_visible(b)
	if ind["tw"] != null:
		(ind["tw"] as Tween).kill()
		ind["tw"] = null
	var x0: float = ind["x"]
	var w0: float = ind["w"]
	var step := func(k: float):
		var e := CtMotion.bezier(0.2, 0.8, 0.2, 1.0, k)
		ind["x"] = lerpf(x0, b.position.x, e)
		ind["w"] = lerpf(w0, b.size.x, e)
		tabs.queue_redraw()
	if not animate:
		step.call(1.0)
		return
	var tw := tabs.create_tween()
	tw.tween_method(step, 0.0, 1.0, 0.3)
	ind["tw"] = tw


static func _enter(body: Control, dir: float) -> void:
	var items: Array = []
	for c in body.get_children():
		if c.is_queued_for_deletion():
			continue
		if c.has_meta("inner"):
			items.append_array(c.get_children().filter(func(n): return not n.is_queued_for_deletion()))
		else:
			items.append(c)
	items = items.filter(func(n): return not n.has_meta("anim"))
	for c in items:
		c.set_meta("anim", true)
		c.modulate.a = 0.0
	var tree := body.get_tree()
	await tree.process_frame
	await tree.process_frame
	var k := 0
	for c in items:
		if not is_instance_valid(c) or not c.is_inside_tree():
			continue
		var x: float = c.position.x
		var delay := minf(k, 14.0) * 0.022
		c.position.x = x + 28.0 * dir
		var tw: Tween = c.create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.2).set_delay(delay)
		tw.tween_property(c, "position:x", x, 0.32).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		k += 1


static func _attach_gallery(gal: Gallery, page: Control, layer: CanvasLayer) -> void:
	_fade_gallery(gal, 0.0)
	var fit := func():
		page.offset_left = gal.offset_left
		page.offset_top = gal.offset_top + gal._head.size.y
		page.offset_right = gal.offset_right
		page.offset_bottom = gal.offset_bottom
	gal._head.resized.connect(fit)
	gal.resized.connect(fit)
	fit.call_deferred()
	var shut := func(): SettingsDialog.close()
	gal._more_btn.text = CtI18n.t("Kembali")
	var header: Array = gal._tabs.get_child(0).get_children().filter(func(n): return n != gal._more_btn)
	for b: Button in header:
		b.pressed.connect(shut)
	layer.tree_exiting.connect(func():
		if not is_instance_valid(gal):
			return
		gal._head.resized.disconnect(fit)
		gal.resized.disconnect(fit)
		for b: Button in header:
			if is_instance_valid(b) and b.pressed.is_connected(shut):
				b.pressed.disconnect(shut)
		if SettingsDialog.cur.get("layer") == layer:
			gal._more_btn.text = CtI18n.t("Selengkapnya")
			for c: Control in [gal._scroll, gal._empty, gal._actions]:
				c.modulate.a = 1.0)


static func _paint_tab(b: Button, on: bool) -> void:
	var sb := CtTheme.box(Color.TRANSPARENT, 0)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, CtTheme.TXT if on else pal["dim"])


static func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(72, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 15)
	for st in ["normal", "hover", "pressed"]:
		var sb := CtTheme.box(pal["ctl"], 8, pal["edge"], 1)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, CtTheme.TXT)
	b.pressed.connect(cb)
	return b


static func _title(b: VBoxContainer, title: String, desc: String) -> void:
	b.add_child(CtDialog.label(title, 19 if narrow else 22, CtTheme.TXT, true, false))
	b.add_child(CtDialog._pad(CtDialog.label(desc, 15, pal["dim"], false, false), 0, 4, 0, 10 if narrow else 18))


static func _rule(b: VBoxContainer) -> void:
	var r := ColorRect.new()
	r.color = pal["line"]
	r.custom_minimum_size.y = 1
	b.add_child(r)


static func _line(b: VBoxContainer, title: String, desc: String) -> HBoxContainer:
	_rule(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.custom_minimum_size.y = 55
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 2)
	tv.add_child(CtDialog.label(title, 17, CtTheme.TXT, true, false))
	if desc != "":
		var dl := CtDialog.label(desc, 14, pal["dim"], false, false)
		tv.add_child(dl)
		h.set_meta("desc", dl)
	h.add_child(tv)
	b.add_child(CtDialog._pad(h, 0, 10 if narrow else 14, 0, 10 if narrow else 14))
	return h


static func _place(h: HBoxContainer, c: Control, stretch := false) -> void:
	if not narrow:
		h.add_child(c)
		return
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL if stretch else Control.SIZE_SHRINK_BEGIN
	h.get_child(0).add_child(CtDialog._pad(c, 0, 8, 0, 0))


static func _toggle_line(b: VBoxContainer, title: String, desc: String, key: String, canvas: DrawCanvas, after := Callable()) -> void:
	var h := _line(b, title, desc)
	var sw := CtSwitch.new(bool(CtSettings.g(key)))
	sw.toggled.connect(func(on: bool):
		_put(key, on, canvas)
		if after.is_valid():
			after.call())
	h.add_child(sw)


static func _slider_line(b: VBoxContainer, title: String, lo: float, hi: float, step: float, val: float, fmt: Callable, cb: Callable) -> void:
	var h := _line(b, title, fmt.call(val))
	var dl: Label = h.get_meta("desc")
	var s := CtSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(0.0 if narrow else 280.0, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(x: float):
		dl.text = fmt.call(x)
		cb.call(x))
	_place(h, s, true)


static func _select_line(host: Node, b: VBoxContainer, title: String, desc: String, options: Array, index: int, cb: Callable) -> void:
	var h := _line(b, title, desc)
	var pick := [index]
	var btn := _button(CtI18n.t(String(options[index])) + "   ▾", func(): pass)
	btn.pressed.connect(func():
		var items: Array = []
		for i in options.size():
			var idx := i
			items.append({"label": options[i], "checked": pick[0] == i, "cb": func():
				pick[0] = idx
				btn.text = CtI18n.t(String(options[idx])) + "   ▾"
				cb.call(idx)})
		var r := btn.get_global_rect()
		CtMenu.show(host, items, Vector2i(maxi(8, int(r.end.x) - 230), int(r.end.y) + 4), 230))
	_place(h, btn)


static func _nav_line(b: VBoxContainer, title: String, desc: String, cb: Callable) -> void:
	var h := _line(b, title, desc)
	h.add_child(_button("Buka", cb))


static func _build_tab(host: Node, body: VBoxContainer, canvas: DrawCanvas, d: Dictionary, i: int, go: Callable) -> void:
	match i:
		TAB_GENERAL: _tab_general(host, body, canvas, go)
		TAB_CANVAS: _tab_canvas(body, canvas, go)
		TAB_GESTURE: _tab_gesture(body, canvas)
		TAB_AUDIO: _tab_audio(body, canvas)
		TAB_STORAGE, TAB_EXPORT: _tab_storage(host, body, canvas, d, go)
		_:
			var parent: int = PARENT.get(i, TAB_GENERAL)
			var head := HBoxContainer.new()
			head.add_child(_button("‹  Kembali", func(): go.call(parent)))
			body.add_child(CtDialog._pad(head, 0, 0, 0, 12))
			var inner := VBoxContainer.new()
			inner.set_meta("inner", true)
			inner.add_theme_constant_override("separation", 6)
			body.add_child(inner)
			match i:
				TAB_BRUSH: CtBrushMaker.build(host, inner, canvas)
				TAB_USER: _user(host, inner, func(): go.call(TAB_USER))
				TAB_KEYS: _keyboard(host, inner, func(): go.call(TAB_KEYS))
				TAB_ABOUT: _about(host, inner, canvas)
				TAB_PEN: _pen(host, inner, canvas)
				TAB_LOOK: _graphics(host, inner, canvas)


static func _tab_general(host: Node, b: VBoxContainer, canvas: DrawCanvas, go: Callable) -> void:
	_title(b, "Pengaturan Umum", "Preferensi dasar untuk aplikasi dan ruang kerja")
	_select_line(host, b, "Bahasa Aplikasi", "Bahasa utama dalam aplikasi", CtI18n.NAMES, maxi(0, CtI18n.CODES.find(String(CtSettings.g("lang")))), func(i: int):
		CtSettings.set_v("lang", CtI18n.CODES[i])
		if on_theme_changed.is_valid():
			on_theme_changed.call())

	var th := _line(b, "Tema", "Tampilan antarmuka")
	var frame := PanelContainer.new()
	var fsb := CtTheme.box(pal["ctl"], 8, pal["edge"], 1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		fsb.set_content_margin(side, 3)
	frame.add_theme_stylebox_override("panel", fsb)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 2)
	frame.add_child(seg)
	var light := CtTheme.current == "light"
	for opt in [["Gelap", "dark", not light], ["Terang", "light", light]]:
		var id: String = opt[1]
		var on: bool = opt[2]
		var sb_btn := Button.new()
		sb_btn.text = opt[0]
		sb_btn.focus_mode = Control.FOCUS_NONE
		sb_btn.custom_minimum_size = Vector2(82, 40)
		sb_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		for st in ["normal", "hover", "pressed"]:
			sb_btn.add_theme_stylebox_override(st, CtTheme.box(pal["sel"] if on else Color.TRANSPARENT, 6))
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			sb_btn.add_theme_color_override(c, CtTheme.TXT if on else pal["dim"])
		sb_btn.pressed.connect(func():
			if on:
				return
			CtSettings.set_v("theme", id)
			CtTheme.apply(id)
			if on_theme_changed.is_valid():
				on_theme_changed.call())
		seg.add_child(sb_btn)
	_place(th, frame)

	var every := func() -> String:
		var sec := int(round(float(CtSettings.g("autosave_sec"))))
		if not bool(CtSettings.g("autosave_on")):
			return "Mati"
		return "Setiap %d menit" % (sec / 60) if sec % 60 == 0 and sec > 0 else "Setiap %d detik" % sec
	_toggle_line(b, "Simpan Otomatis", every.call(), "autosave_on", canvas, func(): go.call(TAB_GENERAL))

	var names: Array = CtCanvasSize.DEFAULTS.map(func(s: Vector2i): return "%d × %d px" % [s.x, s.y])
	_select_line(host, b, "Ukuran Kanvas Default", "Ukuran awal di Kanvas Kustom", names, CtCanvasSize.default_index(), func(i: int):
		CtSettings.set_v("def_canvas", i))
	_toggle_line(b, "Undo Dua Jari", "Ketuk layar dengan dua jari untuk membatalkan", "tap2_undo", canvas)
	var sens := clampf((2.5 - float(CtSettings.g("pen_curve"))) / 2.1, 0.0, 1.0) * 100.0
	_slider_line(b, "Sensitivitas Stylus", 0.0, 100.0, 1.0, round(sens), func(x: float): return "%d%%" % int(round(x)), func(x: float):
		_put("pen_curve", 2.5 - x / 100.0 * 2.1, canvas))
	_line(b, "Lokasi Penyimpanan", CtPaths.root())
	var ex := _line(b, "Lokasi Ekspor", CtPaths.auto_export_dir())
	ex.add_child(_button("Ubah", func():
		CtFolderPicker.open(host, CtPaths.auto_export_dir(), func(dir: String):
			CtSettings.set_v("export_auto_path", dir)
			go.call(TAB_GENERAL), Callable(), "Pilih folder ekspor otomatis")))
	_nav_line(b, "Tampilan", "Interface, tombol, grafis, dan performa", func(): go.call(TAB_LOOK))
	_nav_line(b, "Keyboard", "Pintasan tombol", func(): go.call(TAB_KEYS))
	_nav_line(b, "Pengguna", "Nama, waktu menggambar, dan tanda tangan", func(): go.call(TAB_USER))
	_nav_line(b, "Tentang CreTsu", "Versi, lisensi, dan dukungan", func(): go.call(TAB_ABOUT))
	_rule(b)
	b.add_child(CtDialog._pad(CtDialog.label("CreTsu %s • Semua data disimpan lokal" % CtSettings.version(), 13, pal["dim"], false, false), 0, 16, 0, 0))


static func _tab_canvas(b: VBoxContainer, canvas: DrawCanvas, go: Callable) -> void:
	_title(b, "Pengaturan Kanvas", "Perilaku kanvas dan alat gambar")
	var steps := func(x: float): return "%d langkah" % int(round(x))
	for pair in [["Batas Undo", "undo_limit"], ["Batas Redo", "redo_limit"]]:
		var key: String = pair[1]
		_slider_line(b, pair[0], 5.0, 100.0, 1.0, float(clampi(int(CtSettings.g(key)), 5, 100)), steps, func(x: float): CtSettings.set_v(key, int(round(x))))
	_toggle_line(b, "Zoom Halus", "Filter linear saat memperbesar", "smooth_zoom", canvas)
	_toggle_line(b, "Pola Transparan", "Kotak-kotak di belakang area kosong", "checker", canvas)
	_toggle_line(b, "Info Kanvas", "Tampilkan zoom dan ukuran", "show_info", canvas)
	_nav_line(b, "Pena & Stabilizer", "Tekanan, stylus, stabilizer, bucket", func(): go.call(TAB_PEN))
	_nav_line(b, "Brush", "Buat dan kelola kuas", func(): go.call(TAB_BRUSH))
	_rule(b)


static func _tab_gesture(b: VBoxContainer, canvas: DrawCanvas) -> void:
	_title(b, "Pengaturan Gestur", "Kontrol sentuh pada kanvas")
	_toggle_line(b, "Undo Dua Jari", "Ketuk dua jari untuk membatalkan", "tap2_undo", canvas)
	_toggle_line(b, "Redo Tiga Jari", "Ketuk tiga jari untuk mengulangi", "tap3_redo", canvas)
	_toggle_line(b, "Zoom Cubit", "Cubit dan geser dua jari", "pinch_zoom", canvas)
	_toggle_line(b, "Putar Kanvas", "Putar dengan dua jari", "rotate_view", canvas)
	_toggle_line(b, "QuickShape", "Tahan di akhir goresan untuk garis atau lingkaran", "qshape", canvas)
	_rule(b)


static func _tab_audio(b: VBoxContainer, canvas: DrawCanvas) -> void:
	_title(b, "Pengaturan Audio", "Musik dan suara notifikasi")
	_slider_line(b, "Volume Musik", 0.0, 1.0, 0.01, float(CtSettings.g("music_vol")), func(x: float): return "%d%%" % int(round(x * 100.0)), func(x: float):
		if CtMusic.inst != null:
			CtMusic.inst.set_volume(x)
		else:
			CtSettings.set_v("music_vol", x))
	_toggle_line(b, "Mini Player", "Disc musik di header", "music_mini", canvas, func():
		if CtMusic.inst != null:
			CtMusic.inst.apply_ui())
	_nav_line(b, "Pemutar Musik", "Pilih lagu, equalizer, dan suasana", func():
		close()
		if CtMusic.inst != null:
			CtMusic.inst.open_page())
	_toggle_line(b, "Notifikasi Baterai", "Peringatan saat baterai lemah", "bat_notify", canvas)
	_rule(b)


static func _tab_storage(host: Node, b: VBoxContainer, canvas: DrawCanvas, d: Dictionary, go: Callable) -> void:
	_title(b, "Penyimpanan", "Ekspor, cache, dan lokasi data")
	var inner := VBoxContainer.new()
	inner.set_meta("inner", true)
	inner.add_theme_constant_override("separation", 6)
	b.add_child(inner)
	var editing := false
	var ed = host.get("editor")
	if ed != null and is_instance_valid(ed):
		editing = (ed as Control).visible
	var refresh := func(): go.call(SettingsDialog.cur_tab)
	if editing:
		_export_tab(host, inner, canvas, d, refresh)
	else:
		_export_section(host, inner, refresh)


static func _put(key: String, v: Variant, canvas: DrawCanvas) -> void:
	CtSettings.set_v(key, v)
	CtSettings.apply(canvas)


static func _page(b: VBoxContainer, title: String, back_to: String, build: Callable, home: Callable) -> void:
	for c in b.get_children():
		c.queue_free()
	var g := CtUi.group(b)
	CtUi.button_row(g, "‹  " + back_to, false, home)
	CtUi.header(b, title)
	build.call()
	_enter(b, 1.0)


static func _pen(host: Node, b: VBoxContainer, canvas: DrawCanvas) -> void:
	var home := func(): _redraw(b, func(): _pen(host, b, canvas))
	var modes := ["Mati", "StreamLine", "Stabilization", "Tali (Rope)"]
	var g := CtUi.group(b)
	if CtPad.pen_detected():
		CtUi.info_row(g, "Sensitivitas tekanan pena", "Aktif otomatis")
	else:
		CtUi.switch_row(g, "Sensitivitas tekanan pena", CtSettings.g("pressure"), func(v: bool): _put("pressure", v, canvas))
	CtUi.footnote(b, "Ukuran goresan mengikuti tekanan pena/stylus.")
	var gs := CtUi.group(b)
	if CtPad.pen_detected():
		CtUi.info_row(gs, "Deteksi stylus otomatis", "Aktif otomatis")
	else:
		CtUi.switch_row(gs, "Deteksi stylus otomatis", CtSettings.g("pen_auto"), func(v: bool): _put("pen_auto", v, canvas))
	if CtPad.eraser_detected():
		CtUi.info_row(gs, "Ujung penghapus stylus", "Aktif otomatis")
	else:
		CtUi.switch_row(gs, "Ujung penghapus stylus", CtSettings.g("pen_eraser"), func(v: bool): _put("pen_eraser", v, canvas))
	CtUi.switch_row(gs, "Tolak telapak tangan", CtSettings.g("pen_palm"), func(v: bool): _put("pen_palm", v, canvas))
	CtUi.slider_row(gs, "Kurva tekanan stylus", 0.4, 2.5, 0.05, CtSettings.g("pen_curve"), func(x: float): return "%.2f" % x, func(x: float): _put("pen_curve", x, canvas))
	CtUi.footnote(b, "Stylus terdeteksi otomatis (tekanan aktif sendiri, tanpa menyalakan sakelar di atas). Ujung penghapus = membalik pena untuk menghapus. Telapak tangan tidak membatalkan goresan pena. Kurva kecil = lebih peka, besar = lebih keras.")
	var g2 := CtUi.group(b)
	CtUi.nav_row(g2, "Stabilizer", modes[clampi(int(CtSettings.g("stab_mode")), 0, 3)] if bool(CtSettings.g("stab_on")) else "Mati", func():
		_page(b, "Stabilizer", "Pen", func(): _pen_stab(host, b, canvas, modes), home))
	CtUi.nav_row(g2, "Kuas bulat", "Kekerasan %d%%" % int(float(CtSettings.g("hardness")) * 100), func():
		_page(b, "Kuas bulat", "Pen", func(): _pen_brush(b, canvas), home))
	CtUi.nav_row(g2, "Bucket", "Toleransi %d%%" % int(float(CtSettings.g("bucket_tol")) * 100), func():
		_page(b, "Bucket", "Pen", func(): _pen_bucket(b, canvas), home))


static func _redraw(b: VBoxContainer, build: Callable) -> void:
	for c in b.get_children():
		c.queue_free()
	build.call()
	_enter(b, -1.0)


static func _pen_stab(host: Node, b: VBoxContainer, canvas: DrawCanvas, modes: Array) -> void:
	var pct := func(x: float): return "%d%%" % int(x * 100)
	var g := CtUi.group(b)
	CtUi.switch_row(g, "Stabilizer aktif", CtSettings.g("stab_on"), func(v: bool): _put("stab_on", v, canvas))
	CtUi.choice_row(host, g, "Mode", modes, clampi(int(CtSettings.g("stab_mode")), 0, 3), func(i: int): _put("stab_mode", i, canvas))
	CtUi.slider_row(g, "Jumlah stabilisasi", 0.0, 1.0, 0.01, CtSettings.g("smoothing"), pct, func(x: float): _put("smoothing", x, canvas))
	CtUi.switch_row(g, "Kurva halus (Bezier)", CtSettings.g("stab_curve"), func(v: bool): _put("stab_curve", v, canvas))
	CtUi.footnote(b, "StreamLine: goresan mengekor di belakang pena. Stabilization: rata-rata beberapa titik terakhir. Tali: kuas ditarik tali, sudut tajam jadi mulus. Kurva halus menyambung titik dengan lengkung.")


static func _pen_brush(b: VBoxContainer, canvas: DrawCanvas) -> void:
	var pct := func(x: float): return "%d%%" % int(x * 100)
	var g := CtUi.group(b)
	CtUi.slider_row(g, "Kekerasan kuas", 0.05, 1.0, 0.01, CtSettings.g("hardness"), pct, func(x: float): _put("hardness", x, canvas))
	CtUi.footnote(b, "Kekerasan berlaku untuk kuas bulat bawaan. Kuas dari paket punya bentuknya sendiri.")


static func _pen_bucket(b: VBoxContainer, canvas: DrawCanvas) -> void:
	var pct := func(x: float): return "%d%%" % int(x * 100)
	var g := CtUi.group(b)
	CtUi.slider_row(g, "Toleransi warna", 0.0, 1.0, 0.01, CtSettings.g("bucket_tol"), pct, func(x: float): _put("bucket_tol", x, canvas))
	CtUi.footnote(b, "Bucket mengisi area yang warnanya mirip dengan titik yang diketuk. Semakin tinggi, semakin luas isiannya. Berlaku di dalam seleksi bila ada.")


static func _graphics(host: Node, b: VBoxContainer, canvas: DrawCanvas) -> void:
	var home := func(): _redraw(b, func(): _graphics(host, b, canvas))
	var theme_name: String = CtTheme.THEME_NAMES[maxi(0, CtTheme.THEME_IDS.find(String(CtSettings.g("theme"))))]
	var g := CtUi.group(b)
	CtUi.nav_row(g, "Tema & Bahasa", theme_name, func():
		_page(b, "Tema & Bahasa", "Tampilan", func(): _gfx_theme(host, b), home))
	CtUi.nav_row(g, "Interface", "", func():
		_page(b, "Interface", "Tampilan", func(): _gfx_interface(host, b, canvas), home))
	CtUi.nav_row(g, "Tombol yang ditampilkan", "", func():
		_page(b, "Tombol yang ditampilkan", "Tampilan", func(): _gfx_buttons(b), home))
	var g2 := CtUi.group(b)
	CtUi.nav_row(g2, "Grafis", "", func():
		_page(b, "Grafis", "Tampilan", func(): _gfx_graphics(host, b, canvas), home))
	CtUi.nav_row(g2, "Performa & Notifikasi", "Cache: " + ("RAM" if int(CtSettings.g("cache_mode")) == 1 else "Disk"), func():
		_page(b, "Performa & Notifikasi", "Tampilan", func(): _gfx_perf(host, b), home))
	var g3 := CtUi.group(b)
	CtUi.nav_row(g3, "Pengaturan lainnya", "", func():
		_page(b, "Pengaturan lainnya", "Tampilan", func(): _gfx_more(host, b, canvas), home))


static func _gfx_pad(host: Node, b: VBoxContainer, canvas: DrawCanvas, home: Callable) -> void:
	var redo := func(): _redraw(b, func(): _page(b, "Pengaturan drawing pad", "Pengaturan lainnya", func(): _gfx_pad(host, b, canvas, home), home))
	var g := CtUi.group(b)
	CtUi.info_row(g, "Layar sentuh", "Terdeteksi" if CtPad.touch_detected() else "Tidak terdeteksi")
	var feats: Array = []
	if CtPad.pen_detected():
		feats.append("tekanan")
		if CtPad.tilt_detected():
			feats.append("tilt")
		if CtPad.eraser_detected():
			feats.append("penghapus")
	CtUi.info_row(g, "Pena / drawing tablet / pen display", ("Terdeteksi · " + ", ".join(feats)) if CtPad.pen_detected() else "Belum terdeteksi")
	var drv := CtPad.drivers()
	if drv.size() > 0:
		CtUi.info_row(g, "Driver tablet", CtPad.current_driver())
	if CtPad.pen_detected() or CtPad.touch_detected():
		CtUi.footnote(b, "Perangkat yang terdeteksi otomatis diaktifkan sendiri dan tidak bisa dimatikan.")
	if CtPad.pen_detected():
		CtUi.footnote(b, "Pengaturan manual disembunyikan karena pena/tablet sudah terdeteksi otomatis.")
		return
	CtUi.footnote(b, "Gerakkan pena sekali di kanvas agar terdeteksi. Jika tidak terdeteksi atau tidak muncul, atur manual di bawah.")
	CtUi.header(b, "Pengaturan manual")
	var gm := CtUi.group(b)
	CtUi.choice_row(host, gm, "Tipe perangkat", CtPad.TYPES, clampi(int(CtSettings.g("pad_type")), 0, CtPad.TYPES.size() - 1), func(i: int):
		CtSettings.set_v("pad_type", i)
		if i == 4 or i == 5:
			CtSettings.set_v("pad_m_pressure", false)
		CtPad.sync_manual()
		redo.call())
	var model := String(CtSettings.g("pad_model"))
	CtUi.nav_row(gm, "Merek / model", model if model != "" else "Belum diisi", func():
		CtDialog.text_input(host, "Merek / model perangkat", model, func(t: String):
			CtSettings.set_v("pad_model", t.strip_edges())
			redo.call()))
	CtUi.switch_row(gm, "Mendukung tekanan", CtSettings.g("pad_m_pressure"), func(v: bool): CtSettings.set_v("pad_m_pressure", v))
	CtUi.switch_row(gm, "Mendukung kemiringan (tilt)", CtSettings.g("pad_m_tilt"), func(v: bool): CtSettings.set_v("pad_m_tilt", v))
	CtUi.switch_row(gm, "Ada ujung penghapus", CtSettings.g("pad_m_eraser"), func(v: bool):
		CtSettings.set_v("pad_m_eraser", v)
		CtPad.sync_manual())
	if drv.size() > 1:
		var di := maxi(0, drv.find(String(CtSettings.g("pad_driver"))))
		CtUi.choice_row(host, gm, "Driver tablet", drv, di, func(i: int):
			CtSettings.set_v("pad_driver", String(drv[i]))
			CtPad.apply_driver()
			redo.call())
	CtUi.button_row(gm, "Terapkan otomatis dari model", false, func():
		var nm := CtPad.auto_from_model(String(CtSettings.g("pad_model")))
		if nm == "":
			CtSettings.set_v("pad_type", maxi(1, int(CtSettings.g("pad_type"))))
			CtPad.sync_manual()
		redo.call())
	if CtPad.last_preset != "":
		CtUi.info_row(gm, "Preset diterapkan", CtPad.last_preset)
	CtUi.footnote(b, "Isi tipe dan model (misalnya Wacom Intuos, Huion Kamvas, XP-Pen, Samsung S Pen), lalu tekan Terapkan otomatis. Pengaturan tekanan, kurva, ujung penghapus, dan driver diisi sesuai model. Model yang tidak dikenal memakai pilihan manual di atas.")


static func _gfx_more(host: Node, b: VBoxContainer, canvas: DrawCanvas) -> void:
	var home_more := func(): _redraw(b, func(): _gfx_more(host, b, canvas))
	var gp := CtUi.group(b)
	var pad_sum := "Terdeteksi" if CtPad.pen_detected() else (CtPad.type_name() if CtPad.manual_active() else "")
	CtUi.nav_row(gp, "Pengaturan drawing pad", pad_sum, func():
		_page(b, "Pengaturan drawing pad", "Pengaturan lainnya", func(): _gfx_pad(host, b, canvas, home_more), home_more))
	var g := CtUi.group(b)
	CtUi.slider_row(g, "Batas undo", 5.0, 100.0, 1.0, float(clampi(int(CtSettings.g("undo_limit")), 5, 100)), func(x: float): return "%d langkah" % int(round(x)), func(x: float): CtSettings.set_v("undo_limit", int(round(x))))
	CtUi.slider_row(g, "Batas redo", 5.0, 100.0, 1.0, float(clampi(int(CtSettings.g("redo_limit")), 5, 100)), func(x: float): return "%d langkah" % int(round(x)), func(x: float): CtSettings.set_v("redo_limit", int(round(x))))
	CtUi.footnote(b, "Jumlah langkah undo dan redo yang disimpan. Bawaan: 30 (5-100). Pada kanvas yang sangat besar, batasnya otomatis diturunkan agar RAM tidak habis.")
	_side_section(host, b)


static func _side_section(host: Node, b: VBoxContainer) -> void:
	CtUi.header(b, "Slider ukuran & opasitas")
	var g := CtUi.group(b)
	var changed := func():
		if on_side_changed.is_valid():
			on_side_changed.call()
	CtUi.choice_row(host, g, "Posisi slider", ["Kiri", "Kanan", "Bawah"], CtSideBar.pos_setting(), func(i: int):
		CtSettings.set_v("pos_side", [])
		CtSettings.set_v("side_pos", i)
		changed.call())
	CtUi.slider_row(g, "Ukuran tombol", CtSideBar.SCALE_MIN, CtSideBar.SCALE_MAX, 0.05, CtSideBar.scale_setting(), func(x: float): return "%d%%" % int(round(x * 100.0)), func(x: float):
		CtSettings.set_v("side_size", x)
		changed.call())
	CtUi.footnote(b, "Berlaku untuk slider ukuran & opasitas, pipet, undo, dan redo. Mode Bawah memakai latar transparan. Di layar pendek, ukuran sisi kiri/kanan otomatis dibatasi agar semua tombol tetap terlihat.")


static func _gfx_theme(host: Node, b: VBoxContainer) -> void:
	var gt := CtUi.group(b)
	var cur := maxi(0, CtTheme.THEME_IDS.find(String(CtSettings.g("theme"))))
	CtUi.choice_row(host, gt, "Tema", CtTheme.THEME_NAMES, cur, func(i: int):
		CtSettings.set_v("theme", CtTheme.THEME_IDS[i])
		CtTheme.apply(CtTheme.THEME_IDS[i])
		if on_theme_changed.is_valid():
			on_theme_changed.call())
	CtUi.choice_row(host, gt, "Bahasa", CtI18n.NAMES, maxi(0, CtI18n.CODES.find(String(CtSettings.g("lang")))), func(i: int):
		CtSettings.set_v("lang", CtI18n.CODES[i])
		if on_theme_changed.is_valid():
			on_theme_changed.call())


static func _gfx_interface(host: Node, b: VBoxContainer, canvas: DrawCanvas) -> void:
	var Wall = load("res://scripts/ui/ct_wallpaper.gd")
	var gw := CtUi.group(b)
	CtUi.button_row(gw, "Custom image background", false, func():
		CtIO.pick_file(host, PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp,*.gif,*.mp4,*.webm,*.mkv,*.mov ; Gambar / GIF / Video"]), func(p: String):
			var main := host.get_tree().current_scene
			var msg: String = await Wall.apply_file(host, p)
			if main.has_method("_toast"):
				main._toast(msg)))
	CtUi.button_row(gw, "Hapus background", true, func():
		Wall.clear()
		host.get_tree().call_group("ct_wall", "reload"))
	CtUi.footnote(b, "GIF dan video diubah ke APNG (maks. %d frame). Audio video disimpan terpisah." % Wall.MAX_FRAMES)
	var gi := CtUi.group(b)
	var lays := ["Atas (header)", "Bawah", "Kanan", "Kiri", "Mengambang"]
	CtUi.choice_row(host, gi, "Tata letak tools", lays, clampi(int(CtSettings.g("tools_layout")), 0, 4), func(i: int):
		CtSettings.set_v("tools_layout", i)
		if on_layout_changed.is_valid():
			on_layout_changed.call())
	var pct := func(x: float): return "%d%%" % int(x * 100)
	CtUi.switch_row(gi, "Skala otomatis (sesuai layar & DPI)", CtSettings.g("ui_auto"), func(v: bool):
		CtSettings.set_v("ui_auto", v)
		CtSettings.apply(canvas))
	var us := CtUi.slider_row(gi, "Skala UI", 0.5, 2.0, 0.05, CtSettings.g("ui_pct"), pct, func(x: float): CtSettings.set_v("ui_pct", x))
	us.drag_ended.connect(func(changed: bool):
		if changed:
			CtSettings.apply(canvas))
	CtUi.button_row(gi, "Terapkan skala UI", false, func(): CtSettings.apply(canvas))
	CtUi.footnote(b, "Skala otomatis menyesuaikan ukuran UI dengan DPI dan ukuran layar. Slider Skala UI memperbesar/memperkecil di atas skala otomatis (100% = ukuran otomatis). Mengambang: geser panel tools lewat garis kecil di atasnya.")


static func _gfx_buttons(b: VBoxContainer) -> void:
	var gv := CtUi.group(b)
	for r in [["Bucket / isi warna", "ui_bucket"], ["Seleksi", "ui_select"], ["Transform", "ui_transform"], ["Animasi", "ui_anim"], ["Lapisan", "ui_layers"], ["Slider ukuran & opasitas", "ui_side"]]:
		var key: String = r[1]
		CtUi.switch_row(gv, r[0], CtSettings.g(key), func(v: bool):
			CtSettings.set_v(key, v)
			if on_layout_changed.is_valid():
				on_layout_changed.call())
	var ge := CtUi.group(b)
	CtUi.switch_row(ge, "UI mengambang: Home + 1 tombol alat (mulai ulang aplikasi)", CtSettings.g("ui_float"), func(v: bool): CtSettings.set_v("ui_float", v))
	CtUi.button_row(ge, "Edit UI (BETA) · Premium", false, func():
		if on_edit_ui.is_valid():
			on_edit_ui.call())
	CtUi.button_row(ge, "Reset posisi UI", false, func():
		for k in ["pos_side", "pos_layers", "pos_dock", "pos_fab", "pos_home"]:
			CtSettings.set_v(k, [])
		if on_layout_changed.is_valid():
			on_layout_changed.call())
	CtUi.footnote(b, "Edit UI membuka kanvas sementara 100x100 untuk memindahkan Home, tombol alat, slider, dan panel lapisan. Tekan Simpan jika sudah sesuai.")


static func _gfx_graphics(host: Node, b: VBoxContainer, canvas: DrawCanvas) -> void:
	var caps := [30, 60, 120, 0]
	var names: Array = caps.map(func(c): return "Tanpa batas" if c == 0 else "%d FPS" % c)
	var g := CtUi.group(b)
	CtUi.choice_row(host, g, "Batas FPS", names, maxi(0, caps.find(int(CtSettings.g("fps_cap")))), func(i: int): _put("fps_cap", caps[i], canvas))
	CtUi.switch_row(g, "Zoom halus (filter linear)", CtSettings.g("smooth_zoom"), func(v: bool): _put("smooth_zoom", v, canvas))
	CtUi.switch_row(g, "Pola kotak-kotak transparan", CtSettings.g("checker"), func(v: bool): _put("checker", v, canvas))
	CtUi.switch_row(g, "Tampilkan info zoom & ukuran", CtSettings.g("show_info"), func(v: bool): _put("show_info", v, canvas))
	CtUi.switch_row(g, "Mini player musik (disc di header)", CtSettings.g("music_mini"), func(v: bool):
		CtSettings.set_v("music_mini", v)
		if CtMusic.inst != null:
			CtMusic.inst.apply_ui())
	CtUi.footnote(b, "Matikan zoom halus untuk melihat piksel tajam saat zoom dekat.")


static func _as_fmt(x: float) -> String:
	var sec := int(round(x))
	if sec < 60:
		return "%d dtk" % sec
	var m := float(sec) / 60.0
	return ("%d mnt" % int(m)) if sec % 60 == 0 else ("%.1f mnt" % m)


static func _gfx_perf(host: Node, b: VBoxContainer) -> void:
	b.add_child(CtDialog.label("Mode performa", 15, CtTheme.TXT, true, false))
	var ref := {}
	var seg := CtUi.segmented(CtPerf.NAMES, CtPerf.chosen(), func(i: int):
		var prev := CtPerf.chosen()
		if i == 2 and prev != 2:
			var d := CtDialog._frame(host, "Mode Maksimal", "Mode ini memakai CPU dan GPU sekuat tenaga. Baterai bisa cepat habis dan perangkat bisa menjadi panas. Lanjutkan?", null)
			var on_cancel := func(): (ref["seg"] as Control).get_meta("select").call(prev)
			var on_ok := func():
				CtSettings.set_v("perf_mode", 2)
				CtPerf.apply()
			CtDialog.buttons(d, [["Batal", on_cancel], ["Lanjutkan", on_ok, "bold"]])
		else:
			CtSettings.set_v("perf_mode", i)
			CtPerf.apply())
	ref["seg"] = seg
	b.add_child(seg)
	CtUi.footnote(b, "Rendah: hemat baterai (30 FPS). Sedang: seimbang, bawaan (60 FPS). Maksimal: CPU dan GPU dipakai penuh. Saat baterai 20% atau kurang dan tidak diisi daya, otomatis dibatasi ke Rendah.")
	var ga := CtUi.group(b)
	CtUi.switch_row(ga, "Tampilkan FPS & info build", CtSettings.g("show_fps"), func(v: bool): CtSettings.set_v("show_fps", v))
	CtUi.switch_row(ga, "Kuas GPU (lebih ringan di HP/PC lemah)", CtSettings.g("gpu_brush"), func(v: bool): CtSettings.set_v("gpu_brush", v))
	CtUi.choice_row(host, ga, "Renderer GPU (prarender)", ["Otomatis", "OpenGL", "Vulkan"], clampi(int(CtSettings.g("gpu_api")), 0, 2), func(i: int):
		CtSettings.set_v("gpu_api", i)
		CtRenderer.apply_choice(host, i))
	CtUi.choice_row(host, ga, "GPU Stuffler", ["Otomatis", "Aktif", "Nonaktif"], clampi(int(CtSettings.g("stuffler")), 0, 2), func(i: int): CtSettings.set_v("stuffler", i))
	CtUi.footnote(b, "Renderer: sekarang %s. Otomatis mengikuti build; OpenGL lebih kompatibel, Vulkan lebih cepat di GPU modern (ganti renderer di PC perlu mulai ulang). GPU Stuffler: mode hemat untuk perangkat RAM 4 GB atau CPU/GPU kelas bawah yang lag saat menggambar; goresan ditampilkan tanpa menggabung ulang seluruh layer tiap frame. Otomatis menyalakannya sendiri di perangkat lemah." % CtRenderer.label_for_current())
	CtUi.switch_row(ga, "Simpan otomatis", CtSettings.g("autosave_on"), func(v: bool): CtSettings.set_v("autosave_on", v))
	CtUi.slider_row(ga, "Simpan otomatis tiap", 3.0, 600.0, 1.0, clampf(float(CtSettings.g("autosave_sec")), 3.0, 600.0), _as_fmt, func(x: float): CtSettings.set_v("autosave_sec", clampf(round(x), 3.0, 600.0)))
	CtUi.footnote(b, "Minimal 3 detik, maksimal 10 menit. Bawaan: 5 menit.")
	var gp := CtUi.group(b)
	CtUi.choice_row(host, gp, "Cache", ["Disk (default)", "RAM"], clampi(int(CtSettings.g("cache_mode")), 0, 1), func(i: int): CtSettings.set_v("cache_mode", i))
	CtUi.switch_row(gp, "Rekam time lapse", CtSettings.g("tl_enabled"), func(v: bool): CtSettings.set_v("tl_enabled", v))
	CtUi.button_row(gp, "Bersihkan cache", true, func():
		CtDialog.confirm(host, "Bersihkan cache?", "Riwayat time lapse semua karya akan dihapus.", "Bersihkan", func(): CtCache.clear_all(), true))
	CtUi.footnote(b, "Disk: frame time lapse disimpan di folder .Cache, hemat RAM dan tetap ada setelah aplikasi ditutup. RAM: lebih cepat tapi hilang saat aplikasi ditutup. Perubahan berlaku untuk rekaman berikutnya.")
	var gb := CtUi.group(b)
	CtUi.switch_row(gb, "Notifikasi baterai", CtSettings.g("bat_notify"), func(v: bool): CtSettings.set_v("bat_notify", v))
	CtUi.button_row(gb, "Tes notifikasi baterai", false, func():
		if CtBattery.instance != null:
			CtBattery.instance.test())
	CtUi.button_row(gb, "Tes notifikasi RAM / storage", false, func():
		CtBattery.alert("RAM hampir penuh", "Tersisa 180 MB. Tutup aplikasi lain atau kecilkan kanvas.", "ram"))
	if CtNotify.supported():
		var gr := CtUi.group(b)
		CtUi.switch_row(gr, "Pengingat jika 24 jam tidak membuka aplikasi", CtSettings.g("remind_on"), func(v: bool):
			CtSettings.set_v("remind_on", v)
			if v:
				CtNotify.request_permission()
				CtNotify.touch(String(CtSettings.g("remind_name")))
			else:
				CtNotify.disable())
		if OS.is_debug_build():
			CtUi.button_row(gr, "Tes pengingat sekarang (Debug)", false, func():
				CtBattery.alert("Tes pengingat", CtNotify.test(String(CtSettings.g("remind_name"))), "ram"))
			CtUi.button_row(gr, "Tes pengingat terjadwal 60 dtk (Debug)", false, func():
				CtBattery.alert("Tes pengingat", CtNotify.test(String(CtSettings.g("remind_name")), true), "ram"))


static func _gestures(_host: Node, b: VBoxContainer, canvas: DrawCanvas) -> void:
	var g := CtUi.group(b)
	CtUi.switch_row(g, "Putar kanvas dengan dua jari", CtSettings.g("rotate_view"), func(v: bool): _put("rotate_view", v, canvas))
	CtUi.switch_row(g, "QuickShape: tahan di akhir goresan kuas jadi garis/lingkaran", CtSettings.g("qshape"), func(v: bool): _put("qshape", v, canvas))
	CtUi.switch_row(g, "Cubit & geser dua jari untuk zoom", CtSettings.g("pinch_zoom"), func(v: bool): _put("pinch_zoom", v, canvas))
	CtUi.switch_row(g, "Ketuk dua jari = Undo", CtSettings.g("tap2_undo"), func(v: bool): _put("tap2_undo", v, canvas))
	CtUi.switch_row(g, "Ketuk tiga jari = Redo", CtSettings.g("tap3_redo"), func(v: bool): _put("tap3_redo", v, canvas))
	CtUi.footnote(b, "Kanvas: klik tengah / dua jari untuk geser, scroll untuk zoom.")


static func _keyboard(host: Node, b: VBoxContainer, refresh: Callable) -> void:
	var g := CtUi.group(b)
	var km := CtKeys.map()
	for a in CtKeys.ACTIONS:
		var id: String = a[0]
		var nm: String = a[1]
		var h := CtUi._row(g, nm)
		var cur := String(km.get(id, ""))
		var val := Label.new()
		val.text = cur if cur != "" else "—"
		val.add_theme_font_size_override("font_size", 15)
		val.add_theme_color_override("font_color", CtTheme.ACCENT)
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(val)
		CtUi.tap(h, func(): _capture(host, id, nm, refresh))
	CtUi.footnote(b, "Ketuk sebuah aksi lalu tekan kombinasi tombol baru di keyboard. Tombol yang sama di aksi lain otomatis dikosongkan.")
	var g2 := CtUi.group(b)
	CtUi.button_row(g2, "Setel ulang keyboard", true, func():
		CtKeys.reset()
		refresh.call())


static func _capture(host: Node, id: String, nm: String, refresh: Callable) -> void:
	var d := CtDialog._frame(host, "Ubah tombol", "Tekan kombinasi tombol untuk \"%s\"..." % nm, null)
	CtKeys.capture = func(s: String):
		CtKeys.capture = Callable()
		CtKeys.set_key(id, s)
		CtDialog.dismiss(d)
		refresh.call()
	CtDialog.buttons(d, [["Batal", func(): CtKeys.capture = Callable()], ["Kosongkan", func():
		CtKeys.capture = Callable()
		CtKeys.set_key(id, "")
		refresh.call(), "danger"]])


static func _user(host: Node, b: VBoxContainer, refresh: Callable) -> void:
	var g := CtUi.group(b)
	var nm := String(CtSettings.g("user_name"))
	CtUi.info_row(g, "Nama pengguna", nm if nm != "" else "Belum diisi")
	CtUi.info_row(g, "Total waktu menggambar", CtSettings.fmt_duration(float(CtSettings.g("draw_total_sec"))))
	CtUi.info_row(g, "Waktu menggambar hari ini", CtSettings.fmt_duration(float(CtSettings.g("draw_day_sec")) if String(CtSettings.g("draw_day")) == Time.get_date_string_from_system() else 0.0))
	CtUi.button_row(g, "Edit nama pengguna", false, func():
		CtNameFilter.ask(host, "Nama pengguna", String(CtSettings.g("user_name")), func(t: String):
			CtSettings.set_v("user_name", t)
			refresh.call()))
	CtUi.header(b, "Tanda tangan")
	var g2 := CtUi.group(b)
	CtUi.switch_row(g2, "Tanda tangan saat ekspor", CtSettings.g("sig_enabled"), func(v: bool): CtSettings.set_v("sig_enabled", v))
	CtUi.button_row(g2, "Import tanda tangan (PNG transparan)", false, func():
		CtIO.pick_file(host, PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Gambar"]), func(p: String):
			var err := CtSignature.import_from(p)
			if err != "":
				CtDialog.alert(host, "Gagal", CtDialog.label(err, 14, CtTheme.TXT))
			else:
				refresh.call()))
	if CtSignature.exists():
		CtUi.button_row(g2, "Hapus tanda tangan", true, func():
			CtSignature.clear()
			refresh.call())
		var pc := PanelContainer.new()
		pc.custom_minimum_size.y = 110
		pc.add_theme_stylebox_override("panel", CtTheme.box(Color(0.92, 0.92, 0.92), 10))
		var tr := TextureRect.new()
		tr.texture = CtSignature.texture()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pc.add_child(tr)
		b.add_child(CtDialog._pad(pc, 16, 8, 16, 4))
	CtUi.footnote(b, "Saat Ekspor PNG/JPG/JPEG/PSD muncul \"Before save, please place your signature\": geser tanda tangan ke posisi yang diinginkan lalu Ekspor. Gambar non-transparan otomatis dibuang latar putihnya.")
	_export_section(host, b, refresh)


static func _export_tab(host: Node, b: VBoxContainer, canvas: DrawCanvas, d: Dictionary, refresh: Callable) -> void:
	CtUi.header(b, "Ekspor sekarang")
	var g := CtUi.group(b)
	var run := func(cb: Callable):
		CtDialog.dismiss(d)
		cb.call()
	CtUi.button_row(g, "Gambar PNG", false, func(): run.call(host._export.bind("png")))
	CtUi.button_row(g, "Gambar JPG", false, func(): run.call(host._export.bind("jpg")))
	CtUi.button_row(g, "Photoshop PSD", false, func(): run.call(host._export.bind("psd")))
	CtUi.button_row(g, "Project .retsu", false, func(): run.call(host._export_retsu))
	if canvas.anim:
		CtUi.button_row(g, "Semua frame (PNG)", false, func(): run.call(host._export_frames))
	_export_section(host, b, refresh)


static func _export_section(host: Node, b: VBoxContainer, refresh: Callable) -> void:
	CtUi.header(b, "Ekspor")
	var g := CtUi.group(b)
	var modes := ["Manual export path", "Automatic export art path"]
	CtUi.choice_row(host, g, "Mode ekspor", modes, clampi(int(CtSettings.g("export_mode")), 0, 1), func(i: int):
		CtSettings.set_v("export_mode", i)
		refresh.call())
	var auto_dir := CtPaths.auto_export_dir()
	CtUi.button_row(g, "Ubah folder otomatis", false, func():
		CtFolderPicker.open(host, auto_dir, func(d: String):
			CtSettings.set_v("export_auto_path", d)
			refresh.call(), Callable(), "Pilih folder ekspor otomatis"))
	CtUi.button_row(g, "Kembalikan folder otomatis ke default", false, func():
		CtSettings.set_v("export_auto_path", "")
		refresh.call())
	CtUi.switch_row(g, "Salin gambar ke Pictures/CreTsu", CtSettings.g("export_pictures"), func(v: bool): CtSettings.set_v("export_pictures", v))
	CtUi.footnote(b, "Manual export path: setiap ekspor kamu memilih folder tujuan. Automatic export art path: hasil langsung disimpan ke folder default tanpa bertanya.")
	CtUi.footnote(b, "Folder otomatis saat ini: " + auto_dir)
	CtUi.header(b, "Data aplikasi")
	CtUi.footnote(b, CtI18n.t("Semua data disimpan di ") + CtPaths.root() + CtI18n.t("\n.System (nama pengguna, pengaturan, tanda tangan), Export, Brush, dan .Cache."))


static func _about(host: Node, b: VBoxContainer, canvas: DrawCanvas) -> void:
	var ic := TextureRect.new()
	ic.texture = load("res://assets/icon.png") as Texture2D
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(96, 96)
	b.add_child(CtDialog._pad(ic, 16, 10, 16, 0))
	var t := CtDialog.label("CreTsu", 30, CtTheme.TXT, true, false)
	b.add_child(CtDialog._pad(t, 16, 6, 16, 0))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.add_theme_font_size_override("normal_font_size", 14)
	rt.add_theme_font_size_override("bold_font_size", 14)
	rt.add_theme_color_override("default_color", CtUi.DIM)
	rt.text = "CreTsu It's my old project 2024 discontinued, and now I'm make it a new one. Reference: ProCraft (MIT License).\n[b]IT'S NOT PROCREATE![/b]"
	b.add_child(CtDialog._pad(rt, 16, 4, 16, 8))
	_source(b)
	var g := CtUi.group(b)
	var home := func(): _redraw(b, func(): _about(host, b, canvas))
	if not CtPremium.is_premium_active():
		var buy := CtUi.group(b)
		CtUi.button_row(buy, "Buy Premium", false, func(): OS.shell_open("https://rationatsu-art.itch.io/cretsu"))
	CtUi.nav_row(g, "Versi", CtSettings.version(), func():
		_page(b, "Versi", "Tentang", func(): CtUi.footnote(b, CtSettings.version_info()), home))
	CtUi.nav_row(g, "Lisensi", "MIT", func():
		_page(b, "Lisensi", "Tentang", func(): CtUi.footnote(b, CtSettings.license_text()), home))
	CtUi.nav_row(g, "Premium", (CtI18n.t("Aktif (%s)") % CtPremium.format_remaining(CtPremium.remaining_seconds())) if CtPremium.is_premium_active() else CtI18n.t("Gratis"), func(): CtPremium.open(host))
	CtUi.button_row(g, "Tutorial", false, func(): CtTutorial.open(host))
	CtUi.info_row(g, "Folder", CtPaths.root())
	CtUi.info_row(g, "Paket kuas", "%d kuas" % CtBrushes.list().size())
	CtUi.info_row(g, "Pengguna", String(CtSettings.g("user_name")))
	CtUi.footnote(b, "Impor/ekspor: PNG, JPG, JPEG, PSD (8-bit RGB, lapisan, grup, blend mode, opasitas). Ikon, panel lapisan, dan fitur galeri/animasi dipelajari dari ProCraft, © para kontributor ProCraft, dilisensikan di bawah MIT License (teks lisensi lengkap: lihat LICENSES/ProCraft-MIT.txt). Font Inter © The Inter Project Authors, SIL Open Font License 1.1.")
	_support(b)
	_game(b)
	var g2 := CtUi.group(b)
	CtUi.button_row(g2, "Setel ulang pengaturan", true, func():
		CtDialog.confirm(host, "Setel ulang?", "Semua pengaturan kembali ke bawaan.", "Setel ulang", func():
			CtSettings.reset()
			if canvas != null:
				CtSettings.apply(canvas), true))


const SOURCE_URL := "https://github.com/Rationatsu/CreTsu"


static func _source(b: VBoxContainer) -> void:
	CtUi.header(b, "Source Code")
	var g := CtUi.group(b)
	var h := CtUi._row(g, "GitHub\ngithub.com/Rationatsu/CreTsu", 58)
	var ic := TextureRect.new()
	ic.texture = CtTheme.icon("github")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(30, 30)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.modulate = CtTheme.TXT
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	h.move_child(ic, 0)
	(h.get_child(1) as Label).add_theme_font_size_override("font_size", 14)
	var go := CtDialog.label("›", 22, CtUi.DIM, false, false)
	go.autowrap_mode = TextServer.AUTOWRAP_OFF
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(go)
	CtUi.tap(h, func(): OS.shell_open(SOURCE_URL))


const PAYPAL_URL := "https://www.paypal.com/paypalme/hikarurationatsu"
const SOCIABUZZ_URL := "https://sociabuzz.com/rationatsu_art/support"


static func _support(b: VBoxContainer) -> void:
	CtUi.header(b, "Support")
	var g := CtUi.group(b)
	CtUi.button_row(g, "PayPal", false, func(): OS.shell_open(PAYPAL_URL))
	CtUi.button_row(g, "SociaBuzz", false, func(): OS.shell_open(SOCIABUZZ_URL))
	CtUi.footnote(b, "Dukungan kamu membantu CreTsu terus berkembang. Terima kasih!")


const GAME_URL := "https://rationatsu-art.itch.io/arskhy-rebirth"


static func _game(b: VBoxContainer) -> void:
	CtUi.header(b, "Game")
	var light := CtTheme.current == "light"
	var bg := Color("fee7fe") if light else Color("222222")
	var fg := Color("050505") if light else Color("eeeeee")
	var edge := Color(0, 0, 0, 0.15) if light else Color("363636")
	var pc := PanelContainer.new()
	pc.custom_minimum_size.y = 120
	pc.add_theme_stylebox_override("panel", CtTheme.box(bg, 10, edge, 2))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := CtDialog.label("Arskhy Rebirth", 22, fg, true, false)
	var by := CtDialog.label("by Rationatsu", 14, fg, false, false)
	var go := CtDialog.label("Buka di itch.io  ›", 14, fg, true, false)
	for l in [n, by, go]:
		(l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	pc.add_child(CtDialog._pad(v, 16, 10, 16, 10))
	CtUi.tap(pc, func(): OS.shell_open(GAME_URL))
	b.add_child(CtDialog._pad(pc, 16, 0, 16, 4))
