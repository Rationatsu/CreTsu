class_name Gallery
extends Control

signal open_requested(id: String)
signal edit_video_requested
signal new_requested(doc_name: String, size: Vector2i, animated: bool)
signal import_requested(path: String)
signal settings_requested(tab: int)
signal asset_requested
signal music_requested

const PRESETS := [
	["Persegi", Vector2i(2048, 2048), "2048 × 2048px"],
	["4K", Vector2i(4096, 1714), "4096 × 1714px"],
	["A4", Vector2i(2480, 3508), "210 × 297mm"],
	["Foto 4 × 6", Vector2i(1800, 1200), "6″ × 4″"],
	["Kertas", Vector2i(3300, 2550), "11″ × 8.5″"],
	["Komik", Vector2i(1800, 2850), "6″ × 9.5″"],
]
const MAX_SIDE := 4096
const BIG_PIXELS := 1500 * 1500
const ONLINE_ENABLED := false
static var BG := Color(0.125, 0.125, 0.125)
const SEMIBOLD := "res://assets/fonts/Inter-SemiBold.ttf"

var _grid: GridContainer
var _empty: Label
var _scroll: ScrollContainer
var _pad: MarginContainer
var _stack := ""
var _select := false
var _sel := {}
var _title: Label
var _logo: TextureRect
var _back: Button
var _sel_btn: Button
var _more_btn: Button
var _head: MarginContainer
var _mid: CenterContainer
var _row2: CenterContainer
var _tabs: PanelContainer
var _set_btn: Button
var _battery: Control
var _top: GridContainer
var _bar: HBoxContainer
var _was_compact := false
var _actions: PanelContainer
var _unstack_btn: Button
var _toast: Label
var _file: FileDialog
var _animated := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_make_winter_bg()
	add_child(load("res://scripts/ui/ct_wallpaper.gd").new())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	_head = MarginContainer.new()
	v.add_child(_head)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 8)
	_head.add_child(hv)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	hv.add_child(h)
	_back = _flat_btn("<", func():
		_stack = ""
		_sel.clear()
		refresh())
	h.add_child(_back)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_font_override("font", load(SEMIBOLD))
	_title.add_theme_color_override("font_color", CtTheme.TXT)
	h.add_child(_title)
	_logo = TextureRect.new()
	_logo.texture = load("res://assets/logo_wide.png") as Texture2D
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(130, 44)
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_logo)
	CtUi.tap(_title, func():
		if _stack != "" and not _select:
			_text_dialog("Ganti nama tumpukan", _stack, func(nm: String):
				nm = nm.strip_edges()
				if nm == "" or nm == _stack:
					return
				for m in CtStore.list():
					if m.get("stack", "") == _stack:
						CtStore.set_stack(m["id"], nm)
				_stack = nm
				refresh()))
	_mid = CenterContainer.new()
	_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_mid)
	_tabs = PanelContainer.new()
	_tabs.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.05), 24, CtTheme.fg(0.14), 1))
	_mid.add_child(_tabs)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 0)
	_tabs.add_child(ph)
	var home := _flat_btn("Galeri", func():
		_stack = ""
		_select = false
		_sel.clear()
		refresh())
	home.add_theme_color_override("font_color", CtTheme.TXT)
	home.add_theme_stylebox_override("normal", CtTheme.box(CtTheme.fg(0.12), 20))
	home.flat = false
	ph.add_child(home)
	ph.add_child(_flat_btn("Aset", func(): asset_requested.emit()))
	ph.add_child(_flat_btn("Musik", func(): music_requested.emit()))
	_sel_btn = _flat_btn("Pilih", func():
		_select = not _select
		_sel.clear()
		refresh())
	ph.add_child(_sel_btn)
	_more_btn = _flat_btn("Selengkapnya", func():
		if SettingsDialog.is_open():
			SettingsDialog.close()
		else:
			_more_menu())
	ph.add_child(_more_btn)
	_battery = CtHome.BatteryChip.new()
	h.add_child(_battery)
	_set_btn = _soft_btn("Pengaturan  ▾", func(): CtHome.system_menu(self, _set_btn, func(): settings_requested.emit(0)))
	_set_btn.icon = CtTheme.icon("settings")
	_set_btn.add_theme_constant_override("icon_max_width", 20)
	h.add_child(_set_btn)
	_row2 = CenterContainer.new()
	hv.add_child(_row2)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	CtUi.scroller(_scroll)
	v.add_child(_scroll)
	_pad = MarginContainer.new()
	_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_pad)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	_pad.add_child(body)
	_top = GridContainer.new()
	_top.add_theme_constant_override("h_separation", 20)
	_top.add_theme_constant_override("v_separation", 12)
	body.add_child(_top)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 8)
	body.add_child(_bar)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	body.add_child(_grid)
	_empty = Label.new()
	_empty.text = "Belum ada karya.\nKetuk + untuk membuat kanvas."
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.add_theme_color_override("font_color", CtTheme.fg(0.4))
	_empty.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_empty.anchor_top = 0.82
	_empty.anchor_bottom = 0.82
	_empty.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_empty.grow_vertical = Control.GROW_DIRECTION_BOTH
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_empty)
	_actions = PanelContainer.new()
	_actions.add_theme_stylebox_override("panel", CtTheme.box(Color(0.09, 0.09, 0.1, 0.98), 0))
	_actions.anchor_top = 1.0
	_actions.anchor_bottom = 1.0
	_actions.anchor_right = 1.0
	_actions.offset_top = -64
	_actions.visible = false
	var ah := HBoxContainer.new()
	ah.alignment = BoxContainer.ALIGNMENT_CENTER
	ah.add_theme_constant_override("separation", 6)
	_actions.add_child(ah)
	for a in [["Tumpuk", "cardstack", "stack"], ["Keluarkan", "tabimport", "unstack"], ["Pratinjau", "preview", "preview"],
			["Bagikan", "menushare", "share"], ["Duplikat", "copyduplicate", "dup"], ["Hapus", "menuclear", "del"]]:
		var b := Button.new()
		b.text = a[0]
		b.icon = CtTheme.icon(a[1])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_constant_override("icon_max_width", 20)
		b.custom_minimum_size = Vector2(0, 46)
		var key: String = a[2]
		b.pressed.connect(func(): _bulk(key, b))
		if key == "del":
			b.add_theme_color_override("font_color", CtTheme.DANGER)
		if key == "unstack":
			_unstack_btn = b
		ah.add_child(b)
	add_child(_actions)
	_toast = Label.new()
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override("normal", CtTheme.box(Color(0.1, 0.1, 0.11, 0.95), 18))
	add_child(_toast)
	_file = FileDialog.new()
	_file.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file.access = FileDialog.ACCESS_FILESYSTEM
	_file.use_native_dialog = true
	_file.use_native_dialog = true
	_file.filters = PackedStringArray([CtIO.IMPORT_FILTER])
	_file.file_selected.connect(func(pth: String): import_requested.emit(pth))
	add_child(_file)
	resized.connect(_relayout)
	refresh()


func _flat_btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(86, 48)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", CtTheme.fg(0.65))
	b.pressed.connect(cb)
	return b


func _soft_btn(t: String, cb: Callable) -> Button:
	var b := _flat_btn(t, cb)
	b.flat = false
	b.custom_minimum_size = Vector2(44, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", CtTheme.TXT)
	for st in ["normal", "hover", "pressed"]:
		var sb := CtTheme.box(CtTheme.fg(0.08 if st == "normal" else 0.14), 12)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		b.add_theme_stylebox_override(st, sb)
	return b


func _compact() -> bool:
	return size.x < 1100.0 or size.y < 600.0


func _side() -> int:
	return 12 if _compact() else maxi(22, int((size.x - 1500.0) / 2.0))


func _relayout() -> void:
	var c := _compact()
	var m := _side()
	for s in ["left", "right"]:
		_head.add_theme_constant_override("margin_" + s, m)
		_pad.add_theme_constant_override("margin_" + s, m)
	_head.add_theme_constant_override("margin_top", 8 if c else 16)
	_head.add_theme_constant_override("margin_bottom", 8)
	_pad.add_theme_constant_override("margin_top", 4)
	var narrow := size.x < 760.0
	var host: Control = _row2 if narrow else _mid
	if _tabs.get_parent() != host:
		_tabs.reparent(host, false)
	_row2.visible = narrow
	for b: Button in _tabs.get_child(0).get_children():
		b.custom_minimum_size = Vector2(58, 40) if c else Vector2(92, 46)
		b.add_theme_font_size_override("font_size", 14 if c else 17)
	_set_btn.text = "" if c else CtI18n.t("Pengaturan") + "  ▾"
	_top.columns = 1 if size.x < 760.0 else 2
	var tw := 140.0 if c else 180.0
	_grid.columns = 1 if _list_view() else maxi(1, int((size.x - m * 2.0 + 16.0) / (tw + 16.0)))
	if c != _was_compact:
		_was_compact = c
		refresh.call_deferred()


func _list_view() -> bool:
	return bool(CtSettings.g("home_list"))


func say(t: String) -> void:
	_toast.text = "  " + CtI18n.t(t) + "  "
	_toast.visible = true
	_toast.size = Vector2.ZERO
	await get_tree().process_frame
	_toast.position = Vector2(maxf(8.0, (size.x - _toast.size.x) / 2.0), size.y - 130)
	await get_tree().create_timer(3.0).timeout
	_toast.visible = false


var _todo: Array = []
var _thumbs: Array = []
var _built := 0
var _view_key := ""
var _settle := 0


func _page_size() -> int:
	return [48, 30, 18][CtPerf.tier()]


func _build_more(n: int) -> void:
	while n > 0 and not _todo.is_empty():
		_grid.add_child((_todo.pop_front() as Callable).call())
		_built += 1
		n -= 1
	_settle = 2


func lazy_thumb(tr: TextureRect, id: String) -> void:
	var tex := CtStore.cached_thumb(id)
	if tex != null:
		tr.texture = tex
	else:
		_thumbs.append([tr, id])


func _process(_d: float) -> void:
	if not is_visible_in_tree():
		return
	if _settle > 0:
		_settle -= 1
	elif not _todo.is_empty():
		var bar := _scroll.get_v_scroll_bar()
		if bar.max_value - bar.page - bar.value < 500.0:
			_build_more(_page_size() / 2)
	var t0 := Time.get_ticks_usec()
	while not _thumbs.is_empty() and Time.get_ticks_usec() - t0 < 6000:
		var e: Array = _thumbs.pop_front()
		if is_instance_valid(e[0]):
			(e[0] as TextureRect).texture = CtStore.thumb(e[1])


func refresh() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_todo.clear()
	_thumbs.clear()
	_was_compact = _compact()
	_relayout()
	var items := CtStore.list().filter(func(m): return not m.get("video", false))
	_title.text = _stack
	_title.visible = _stack != ""
	_logo.visible = _stack == ""
	_back.visible = _stack != ""
	_sel_btn.text = "Selesai" if _select else "Pilih"
	_actions.visible = _select
	_unstack_btn.visible = _stack != ""
	_pad.add_theme_constant_override("margin_bottom", 84 if _select else 16)
	CtHome.fill_top(self, _top, items)
	_top.visible = _stack == "" and not _select
	CtHome.fill_bar(self, _bar)
	match int(CtSettings.g("home_sort")):
		1: items.sort_custom(func(a, b): return String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0)
		2: items.sort_custom(func(a, b):
			if bool(a.get("fav", false)) != bool(b.get("fav", false)):
				return bool(a.get("fav", false))
			return a["modified"] > b["modified"])
	var stacks := {}
	var singles: Array = []
	for m in items:
		var st: String = m.get("stack", "")
		if _stack != "":
			if st == _stack:
				singles.append(m)
		elif st != "":
			if not stacks.has(st):
				stacks[st] = []
			stacks[st].append(m)
		else:
			singles.append(m)
	_empty.visible = items.is_empty()
	for st in stacks:
		(stacks[st] as Array).sort_custom(_by_order)
		_todo.append(_stack_card.bind(st, stacks[st]))
	if _stack != "":
		singles.sort_custom(_by_order)
	for i in singles.size():
		_todo.append(_card.bind(singles[i], i + 1 if _stack != "" else 0))
	var key := "%s|%s|%s" % [_stack, CtSettings.g("home_sort"), _list_view()]
	var want := maxi(_page_size(), _built) if key == _view_key else _page_size()
	_view_key = key
	_built = 0
	_build_more(want)


static func _by_order(a: Dictionary, b: Dictionary) -> bool:
	var oa := int(a.get("order", 0))
	var ob := int(b.get("order", 0))
	if oa != ob:
		return oa < ob
	return String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0


func _thumb_box(tex: Texture2D, selected: bool) -> Control:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(0, 200)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := PanelContainer.new()
	var sb := CtTheme.box(Color(0.2, 0.2, 0.2), 10, CtTheme.ACCENT if selected else CtTheme.fg(0.9), 4 if selected else 2)
	tb.add_theme_stylebox_override("panel", sb)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb.add_child(tr)
	return tb


func _label(t: String, size := 15, dim := false, bold := false) -> Label:
	var l := Label.new()
	l.text = t
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size", size)
	if bold:
		l.add_theme_font_override("font", load(SEMIBOLD))
	l.add_theme_color_override("font_color", CtTheme.fg(0.45) if dim else CtTheme.fg(0.75))
	return l


func _click(pc: Control, cb: Callable) -> void:
	CtUi.tap(pc, cb)


func _stack_card(st: String, members: Array) -> Control:
	var ids: Array = members.map(func(m): return m["id"])
	var all_sel := _select and ids.all(func(i): return _sel.has(i))
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(170, 0)
	v.add_theme_constant_override("separation", 4)
	var tb := _thumb_box(null, all_sel)
	lazy_thumb(tb.get_child(0), ids[0])
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, 216)
	wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in [2, 1]:
		var back: Control = _thumb_box(null, false)
		if ids.size() > k:
			lazy_thumb(back.get_child(0), ids[k])
		back.modulate = Color(1, 1, 1, 0.75)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		back.offset_left = 9.0 * k
		back.offset_right = -9.0 * k
		back.offset_top = 7.0 * (2 - k)
		back.offset_bottom = -10.0
		wrap.add_child(back)
	tb.set_anchors_preset(Control.PRESET_FULL_RECT)
	tb.offset_top = 16.0
	wrap.add_child(tb)
	v.add_child(wrap)
	var n := _label(st, 15, false, true)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var s := _label("Tumpukan · %d karya" % members.size(), 12, true)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(s)
	tb.mouse_filter = Control.MOUSE_FILTER_PASS
	_click(v, func():
		if _select:
			for i in ids:
				if all_sel:
					_sel.erase(i)
				else:
					_sel[i] = true
			refresh()
		else:
			_stack = st
			refresh())
	return v


func _card(m: Dictionary, num := 0) -> Control:
	return CtHome.card(self, m, num, _list_view(), _compact())


func _toggle(id: String) -> void:
	if _sel.has(id):
		_sel.erase(id)
	else:
		_sel[id] = true
	refresh()


func _more_menu() -> void:
	var r := _more_btn.get_global_rect()
	CtMenu.show(self, [
		{"label": "Impor (PNG, JPG, PSD)", "icon": "tabimport", "cb": func():
			if OS.get_name() == "Android":
				var Media = load("res://scripts/ui/ct_media.gd")
				Media.open(self, Media.ALL, func(p: String): import_requested.emit(p), func(): _file.popup_centered(Vector2i(800, 500)))
			else:
				_file.popup_centered(Vector2i(800, 500))},
		{"label": "Edit video", "icon": "film", "cb": func(): edit_video_requested.emit()},
		null,
		{"label": "Pengaturan", "icon": "settings", "cb": func(): settings_requested.emit(0)},
		{"label": "Tentang", "icon": "infolayers", "cb": func(): settings_requested.emit(6)},
	], Vector2i(int(r.end.x) - 250, int(r.end.y) + 8), 250)


func _chip(t: String) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.10), 12))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", CtTheme.TXT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	return pc


func _row(title: String, chips: Array, cb: Callable, big := false) -> Control:
	var pc := PanelContainer.new()
	pc.custom_minimum_size.y = 56
	pc.add_theme_stylebox_override("panel", CtTheme.box(Color(0, 0, 0, 0), 0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(h)
	var m := Control.new()
	m.custom_minimum_size.x = 8
	h.add_child(m)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", CtTheme.TXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	for c in chips:
		var ch := _chip(c)
		ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ch)
	var m2 := Control.new()
	m2.custom_minimum_size.x = 8
	h.add_child(m2)
	_click(pc, cb)
	return pc


func _new_popover() -> void:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(35))
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 360
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Label.new()
	t.text = "Kanvas baru"
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_font_override("font", load(SEMIBOLD))
	t.add_theme_color_override("font_color", CtTheme.TXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cust := Button.new()
	cust.text = "+ Custom size"
	cust.add_theme_font_size_override("font_size", 14)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		cust.add_theme_color_override(k, CtTheme.ACCENT)
	cust.custom_minimum_size = Vector2(120, 34)
	cust.flat = true
	cust.focus_mode = Control.FOCUS_NONE
	cust.add_theme_stylebox_override("normal", CtTheme.box(CtTheme.fg(0.0), 8))
	cust.add_theme_stylebox_override("hover", CtTheme.box(CtTheme.fg(0.1), 8))
	cust.add_theme_stylebox_override("pressed", CtTheme.box(CtTheme.fg(0.1), 8))
	cust.pressed.connect(func():
		p.hide()
		_custom_dialog())
	head.add_child(cust)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 6)
	v.add_child(seg)
	var grp := ButtonGroup.new()
	for i in 2:
		var b := Button.new()
		b.text = ["Gambar", "Animasi"][i]
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = (i == 1) == _animated
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 36
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, CtTheme.TXT)
		b.add_theme_stylebox_override("normal", CtTheme.box(CtTheme.fg(0.08), 10))
		b.add_theme_stylebox_override("hover", CtTheme.box(CtTheme.fg(0.12), 10))
		b.add_theme_stylebox_override("pressed", CtTheme.box(Color(0, 0.463, 0.992), 10))
		b.add_theme_stylebox_override("hover_pressed", CtTheme.box(Color(0, 0.463, 0.992), 10))
		var idx := i
		b.pressed.connect(func(): _animated = idx == 1)
		seg.add_child(b)
	var make := func(nm: String, sz: Vector2i):
		p.hide()
		var cnt := CtStore.list().size() + 1
		_guard_big(sz, func(): new_requested.emit("%s %d" % [nm, cnt], sz, _animated))
	var scr := DisplayServer.window_get_size()
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", CtTheme.box(Color(0.188, 0.188, 0.188), 18))
	var sz_screen := Vector2i(clampi(scr.x, 64, MAX_SIDE), clampi(scr.y, 64, MAX_SIDE))
	sp.add_child(_row("Ukuran Layar", ["P3" if false else "sRGB", "%d × %dpx" % [sz_screen.x, sz_screen.y]], func(): make.call("Layar", sz_screen)))
	v.add_child(sp)
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", CtTheme.box(Color(0.188, 0.188, 0.188), 18))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	lp.add_child(lv)
	for i in PRESETS.size():
		var pr: Array = PRESETS[i]
		var sz: Vector2i = pr[1]
		var nm: String = pr[0]
		lv.add_child(_row(nm, ["sRGB", pr[2]], func(): make.call(nm, sz)))
		if i < PRESETS.size() - 1:
			var sep := HSeparator.new()
			sep.modulate = CtTheme.fg(0.12)
			lv.add_child(sep)
	v.add_child(lp)
	add_child(p)
	p.popup_hide.connect(p.queue_free)
	p.popup(Rect2i(Vector2i(int(size.x * 0.5) - 190, 20), Vector2i(0, 0)))
	await get_tree().process_frame
	if is_instance_valid(p):
		p.position = Vector2i(maxi(8, int((size.x - p.size.x) * 0.5)), maxi(8, int((size.y - p.size.y) * 0.5)))


func _guard_big(sz: Vector2i, go: Callable) -> void:
	if sz.x * sz.y > BIG_PIXELS:
		CtDialog.ios_confirm(self, "Warning", "It's may lag for some device want to continue?", "Cancel", "Continue", go)
	else:
		go.call()


func _custom_dialog() -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 260
	v.add_theme_constant_override("separation", 8)
	var sw := SpinBox.new()
	var sh := SpinBox.new()
	for s in [sw, sh]:
		s.min_value = 64
		s.max_value = MAX_SIDE
		s.suffix = "px"
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(s)
	var def: Vector2i = CtCanvasSize.DEFAULTS[CtCanvasSize.default_index()]
	sw.value = def.x
	sh.value = def.y
	CtDialog.custom(self, "Ukuran kustom", v, "Buat", func():
		var csz := Vector2i(int(sw.value), int(sh.value))
		_guard_big(csz, func(): new_requested.emit("Kustom %d" % (CtStore.list().size() + 1), csz, _animated)))


func _rename_dialog(m: Dictionary) -> void:
	_text_dialog("Ganti nama", m["name"], func(nm: String):
		CtStore.rename(m["id"], nm)
		refresh())


func _text_dialog(title: String, init: String, cb: Callable) -> void:
	CtDialog.text_input(self, title, init, func(nm: String):
		if nm != "":
			cb.call(nm))


func _preview(m: Dictionary) -> void:
	var tr := TextureRect.new()
	tr.texture = CtStore.thumb(m["id"])
	tr.custom_minimum_size = Vector2(380, 380)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	CtDialog.alert(self, m["name"], tr)


func _bulk(key: String, anchor: Control) -> void:
	var ids: Array = _sel.keys()
	if ids.is_empty():
		say("Pilih karya dulu.")
		return
	match key:
		"stack":
			_text_dialog("Nama tumpukan", "Tumpukan", func(nm: String):
				var base := 0
				for mm in CtStore.list():
					if mm.get("stack", "") == nm and not _sel.has(mm["id"]):
						base = maxi(base, int(mm.get("order", 0)) + 1)
				var metas: Array = ids.map(func(i): return CtStore.read_meta(i))
				metas.sort_custom(func(a, b): return String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0)
				for k in metas.size():
					CtStore.set_stack(String(metas[k]["id"]), nm, base + k)
				_end_select())
		"unstack":
			for i in ids:
				CtStore.set_stack(i, "")
			_end_select()
		"dup":
			for i in ids:
				CtStore.duplicate(i)
			_end_select()
		"preview":
			_preview(CtStore.read_meta(ids[0]))
		"share":
			if ids.size() != 1:
				say("Pilih satu karya untuk dibagikan.")
				return
			var id: String = ids[0]
			var r := anchor.get_global_rect()
			var items: Array = []
			for f in [["PNG", "png"], ["JPG", "jpg"], ["PSD (Photoshop)", "psd"]]:
				var fmt: String = f[1]
				items.append({"label": f[0], "icon": "menushare", "cb": func(): export_id(id, fmt)})
			CtMenu.show(self, items, Vector2i(int(r.position.x), int(r.position.y) - 170), 230)
		"del":
			CtDialog.confirm(self, "Hapus %d karya?" % ids.size(), "Tidak bisa dibatalkan.", "Hapus", func():
				for i in ids:
					CtStore.delete(i)
				_end_select(), true)


func export_id(id: String, fmt: String) -> void:
	var d := CtStore.load_doc(id)
	if d.is_empty():
		say("Gagal membaca karya.")
		return
	say("Menyiapkan %s..." % fmt.to_upper())
	await get_tree().process_frame
	var img := CtStore.flat_from_dict(d)
	var nm: String = CtStore.read_meta(id).get("name", "karya")
	CtIO.deliver(self, CtIO.encode(fmt, d, img), nm, fmt, say, id)


func _end_select() -> void:
	_select = false
	_sel.clear()
	if _stack != "" and CtStore.list().filter(func(m): return m.get("stack", "") == _stack).is_empty():
		_stack = ""
	refresh()


var _wbg: Control
var _wtex: TextureRect


func _make_winter_bg() -> void:
	if int(Time.get_datetime_dict_from_system().get("month", 0)) != 12:
		return
	var t := load("res://assets/bg_winter.jpg") as Texture2D
	if t == null:
		return
	_wbg = Control.new()
	_wbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wbg.clip_contents = true
	_wbg.modulate.a = 0.25
	add_child(_wbg)
	_wtex = TextureRect.new()
	_wtex.texture = t
	_wtex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wtex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wtex.stretch_mode = TextureRect.STRETCH_SCALE
	_wbg.add_child(_wtex)
	_wbg.resized.connect(_fit_winter_bg)
	_fit_winter_bg.call_deferred()


func _fit_winter_bg() -> void:
	if _wbg == null or _wtex == null:
		return
	var vs := _wbg.size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	if vs.y > vs.x:
		var ar := float(_wtex.texture.get_width()) / float(_wtex.texture.get_height())
		_wtex.position = Vector2.ZERO
		_wtex.size = Vector2(vs.y * ar, vs.y)
	else:
		_wtex.position = Vector2.ZERO
		_wtex.size = vs
