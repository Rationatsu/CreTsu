class_name CtFilterUi
extends Control

var cv: DrawCanvas
var toast: Callable
var _strip: HBoxContainer
var _panel: PanelContainer
var _col: VBoxContainer
var _prev: TextureRect
var _cat := 0
var _base: Image
var _thumbs := {}
var _sel: Array = []
var _a := 0.5
var _b := 0.5
var _busy := false
var _dirty := false
var _gen := 0
var _layer: CtLayer
var _hi := -1

const CAT_LABELS := ["Semua", "Warna & Kontras", "Blur & Kabur", "Gaya & Artistik", "Cahaya & Efek", "Distorsi & Lensa"]
const ICONS := {0: "preview", 1: "studiocolor", 2: "invert", 3: "filter", 4: "colorfill", 18: "brush", 5: "cardstack", 6: "filter", 7: "eyedropper", 8: "blur", 9: "fittocanvas", 10: "swipe-clear", 11: "cardstack", 12: "selection", 13: "layers", 14: "search", 15: "smudge", 16: "fullscreen", 17: "transform", 19: "studiocolor", 20: "preview", 21: "invert", 22: "blur", 23: "blur", 24: "cardstack", 25: "brush", 26: "colorfill", 27: "layers", 28: "transform", 29: "cardstack", 30: "swipe-clear", 31: "blend-add", 32: "blend-screen", 33: "studiocolor", 34: "studiocolor", 35: "colorfill", 36: "preview", 37: "preview", 38: "blur", 39: "blur", 40: "cardstack", 41: "brush", 42: "swipe-clear", 43: "blend-add", 44: "cardstack", 45: "fullscreen", 46: "transform", 47: "transform", 48: "fittocanvas", 49: "blend-screen", 50: "blend-screen", 51: "blend-add"}


static func open(host: Control, canvas: DrawCanvas, toast_cb: Callable) -> void:
	var f := CtFilterUi.new()
	f.cv = canvas
	f.toast = toast_cb
	host.add_child(f)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cv.current == null or cv.current.is_group or cv.current.image == null:
		toast.call("Pilih sebuah lapisan gambar dulu.")
		queue_free()
		return
	_base = cv.current.image.duplicate()
	_prev = TextureRect.new()
	_prev.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prev.offset_top = 46
	_prev.offset_bottom = -270
	_prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prev.visible = false
	add_child(_prev)
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = 16
	_panel.offset_right = -16
	_panel.offset_bottom = -14
	var sb := CtTheme.box(Color(CtTheme.PANEL.r, CtTheme.PANEL.g, CtTheme.PANEL.b, 0.94), 26, Color(CtTheme.ACCENT.r, CtTheme.ACCENT.g, CtTheme.ACCENT.b, 0.55), 2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 16
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 6)
	_panel.add_child(CtDialog._pad(_col, 12, 8, 12, 10))
	_show_strip()


func _fit_height() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	_panel.offset_left = 16
	_panel.offset_right = -16
	_panel.offset_top = _panel.offset_bottom - _panel.get_combined_minimum_size().y


func _show_on_layer(out: Image) -> void:
	var l: CtLayer = cv.current
	if l == null or l.sprite == null or not is_instance_valid(l.sprite):
		return
	_layer = l
	l.sprite.texture = ImageTexture.create_from_image(out)
	l.sprite.scale = Vector2(l.image.get_size()) / Vector2(out.get_size())
	cv._request_render()


func _restore_layer() -> void:
	if _layer != null and _layer.sprite != null and is_instance_valid(_layer.sprite):
		_layer.sprite.texture = _layer.texture
		_layer.sprite.scale = Vector2.ONE
		cv._request_render()
	_layer = null


func _exit_tree() -> void:
	_restore_layer()


func _show_strip() -> void:
	_restore_layer()
	_sel = []
	_prev.visible = false
	_fit_height.call_deferred()
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var ic := TextureRect.new()
	ic.texture = CtTheme.icon("filter")
	ic.custom_minimum_size = Vector2(26, 26)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.modulate = CtTheme.TXT
	top.add_child(ic)
	var ttl := CtDialog.label("Filter & Efek", 19, CtTheme.TXT, true, false)
	ttl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ttl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ttl)
	var cnt := CtDialog.label("(%d)" % CtFilter.LIST.size(), 17, CtTheme.ACCENT, false, false)
	cnt.autowrap_mode = TextServer.AUTOWRAP_OFF
	cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(cnt)
	var sep := ColorRect.new()
	sep.color = CtTheme.fg(0.12)
	sep.custom_minimum_size = Vector2(1, 30)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sep)
	var chips_sc := ScrollContainer.new()
	chips_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chips_sc.scroll_deadzone = 6
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips_sc.add_child(chips)
	var cbtns: Array[Button] = []
	var paint := func():
		for k in cbtns.size():
			var on := k == _cat
			var st := CtTheme.box(CtTheme.ACCENT if on else CtTheme.fg(0.08), 20, CtTheme.fg(0.0 if on else 0.12), 1)
			for n in ["normal", "hover", "pressed"]:
				cbtns[k].add_theme_stylebox_override(n, st)
			cbtns[k].add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			var col := CtTheme.SHEET if on else CtTheme.TXT
			for n in ["font_color", "font_hover_color", "font_pressed_color"]:
				cbtns[k].add_theme_color_override(n, col)
	for i in CtFilter.CATS.size():
		var b := Button.new()
		b.text = CAT_LABELS[i] if i < CAT_LABELS.size() else String(CtFilter.CATS[i])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 16)
		var ci := i
		b.pressed.connect(func():
			_cat = ci
			paint.call()
			_fill())
		cbtns.append(b)
		chips.add_child(b)
	paint.call()
	top.add_child(chips_sc)
	var x := Button.new()
	x.text = "✕"
	x.custom_minimum_size = Vector2(44, 40)
	x.focus_mode = Control.FOCUS_NONE
	x.add_theme_font_size_override("font_size", 18)
	for n in ["normal", "hover", "pressed"]:
		x.add_theme_stylebox_override(n, CtTheme.box(CtTheme.fg(0.08), 14, CtTheme.fg(0.12), 1))
	x.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	x.add_theme_color_override("font_color", CtTheme.TXT)
	x.pressed.connect(queue_free)
	top.add_child(x)
	_col.add_child(top)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 114
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 6
	_col.add_child(sc)
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 10)
	sc.add_child(_strip)
	_fill()


func _fill() -> void:
	for c in _strip.get_children():
		_strip.remove_child(c)
		c.queue_free()
	for i in CtFilter.LIST.size():
		var f: Array = CtFilter.LIST[i]
		if _cat != 0 and int(f[1]) != _cat:
			continue
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(140, 104)
		var hi := (_hi == i) or (_hi < 0 and _strip.get_child_count() == 0)
		pc.add_theme_stylebox_override("panel", CtTheme.box(Color(CtTheme.ACCENT.r, CtTheme.ACCENT.g, CtTheme.ACCENT.b, 0.14) if hi else CtTheme.fg(0.07), 18, CtTheme.ACCENT if hi else CtTheme.fg(0.10), 2 if hi else 1))
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 6)
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fic := TextureRect.new()
		fic.texture = CtTheme.icon(String(ICONS.get(int(f[2]), "filter")))
		fic.custom_minimum_size = Vector2(34, 34)
		fic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fic.modulate = CtTheme.TXT
		fic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(fic)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(gap)
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(68, 52)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _thumbs.has(i):
			tr.texture = _thumbs[i]
		hb.add_child(tr)
		v.add_child(hb)
		var l := CtDialog.label(f[0], 14, CtTheme.TXT, false, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(l)
		pc.add_child(CtDialog._pad(v, 10, 10, 10, 8))
		var fi := i
		CtUi.tap(pc, func(): _pick(fi))
		_strip.add_child(pc)
		if not _thumbs.has(i):
			_make_thumb(i, tr)


func _make_thumb(i: int, tr: TextureRect) -> void:
	var small := _base.duplicate() as Image
	var k := 120.0 / maxf(small.get_width(), small.get_height())
	small.resize(maxi(8, int(small.get_width() * k)), maxi(8, int(small.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	var f: Array = CtFilter.LIST[i]
	var out := await CtFilter.apply(self, small, f, float(f[5]), float(f[6]), cv.color, k)
	if not is_instance_valid(self):
		return
	var t := ImageTexture.create_from_image(out)
	_thumbs[i] = t
	if is_instance_valid(tr):
		tr.texture = t


func _pick(i: int) -> void:
	_hi = i
	_sel = CtFilter.LIST[i]
	_a = float(_sel[5])
	_b = float(_sel[6])
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_col.add_child(CtDialog.label(_sel[0], 16, CtTheme.TXT, true, false))
	var g := CtUi.group(_col)
	if String(_sel[3]) != "":
		CtUi.slider_row(g, _sel[3], 0.0, 1.0, 0.01, _a, func(v: float): return "%d%%" % int(v * 100.0), func(v: float):
			_a = v
			_preview())
	if String(_sel[4]) != "":
		CtUi.slider_row(g, _sel[4], 0.0, 1.0, 0.01, _b, func(v: float): return "%d%%" % int(v * 100.0), func(v: float):
			_b = v
			_preview())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var back := Button.new()
	back.text = "Kembali"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_show_strip)
	var ok := Button.new()
	ok.text = "Terapkan"
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(_apply)
	row.add_child(back)
	row.add_child(ok)
	_col.add_child(row)
	_fit_height.call_deferred()
	_preview()


func _preview() -> void:
	if _busy:
		_dirty = true
		return
	_busy = true
	_dirty = false
	var small := _base.duplicate() as Image
	var k := minf(1.0, 640.0 / maxf(small.get_width(), small.get_height()))
	small.resize(maxi(8, int(small.get_width() * k)), maxi(8, int(small.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	var out := await CtFilter.apply(self, small, _sel, _a, _b, cv.color, k)
	_busy = false
	if not is_instance_valid(self):
		return
	if not _sel.is_empty():
		_show_on_layer(out)
	if _dirty:
		_preview()


func _apply() -> void:
	if _sel.is_empty() or _busy:
		return
	_busy = true
	var l: CtLayer = cv.current
	var out := await CtFilter.apply(self, _base, _sel, _a, _b, cv.color)
	_busy = false
	_restore_layer()
	if not is_instance_valid(self) or l == null or l.image == null:
		return
	if out.get_size() != l.image.get_size():
		toast.call("Gagal menerapkan filter.")
		return
	cv._push(cv._make_px_entry(l, false, l.image))
	cv._clip_src = cv._undo.back()["img"]
	l.image.copy_from(out)
	cv.sel.ensure_inv()
	if cv.sel.active:
		cv.sel.clip(l.image, cv._clip_src, Rect2i(Vector2i.ZERO, l.image.get_size()))
	cv._flush()
	cv.stroke_ended.emit()
	toast.call(CtI18n.t("Filter diterapkan: ") + String(_sel[0]))
	queue_free()
