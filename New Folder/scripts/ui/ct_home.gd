class_name CtHome
extends RefCounted


static func _text(t: String, sz: int, a := 1.0, bold := false) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Color(CtTheme.TXT, a))
	if bold:
		l.add_theme_font_override("font", load(Gallery.SEMIBOLD))
	return l


static func _panel(bg: Color, radius: int, pad: int, border := Color.TRANSPARENT, bw := 0) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := CtTheme.box(bg, radius, border, bw)
	for s in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(s, pad)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func greeting() -> String:
	var h := int(Time.get_time_dict_from_system()["hour"])
	var w := "Selamat malam"
	if h >= 4 and h < 11:
		w = "Selamat pagi"
	elif h >= 11 and h < 15:
		w = "Selamat siang"
	elif h >= 15 and h < 18:
		w = "Selamat sore"
	var nm := String(CtSettings.g("user_name")).strip_edges()
	if nm.to_lower() == "faris":
		return "Oh Hi Sayangku Faris, mau gambar apa nih?"
	return "Hi, %s%s!" % [CtI18n.t(w), (", " + nm) if nm != "" else ""]


static func fill_top(g: Gallery, top: GridContainer, items: Array) -> void:
	for c in top.get_children():
		top.remove_child(c)
		c.queue_free()
	var cp := g._compact()
	var pad := 12 if cp else 22

	var new_box := _panel(CtTheme.fg(0.05), 18, pad, Color(CtTheme.ACCENT, 0.7), 2)
	new_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(new_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8 if cp else 18)
	new_box.add_child(v)
	v.add_child(_text("Mulai Kanvas Baru", 17 if cp else 24, 1.0, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8 if cp else 14)
	v.add_child(row)
	var make := func(nm: String, sz: Vector2i):
		g._guard_big(sz, func(): g.new_requested.emit("%s %d" % [nm, CtStore.list().size() + 1], sz, false))
	for it in [["Kustom" if cp else "Kanvas Kustom", "brush", g._custom_dialog],
			["1024 × 1024", "paper-square", make.bind("Persegi", Vector2i(1024, 1024))],
			["A4 / Poster", "paper-a4", make.bind("A4", Vector2i(2480, 3508))],
			["Buat Baru", "add", g._new_popover]]:
		var b := g._soft_btn(it[0], it[2])
		b.icon = CtTheme.icon(it[1])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 22 if cp else 30)
		b.add_theme_font_size_override("font_size", 11 if cp else 14)
		b.clip_text = true
		for st in ["normal", "hover", "pressed"]:
			var bs: StyleBoxFlat = b.get_theme_stylebox(st)
			bs.content_margin_left = 3
			bs.content_margin_right = 3
			bs.content_margin_top = 8 if cp else 18
			bs.content_margin_bottom = 8 if cp else 14
		b.custom_minimum_size = Vector2(0, 58 if cp else 100)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)

	var banner := _panel(CtTheme.fg(0.09), 18, 0)
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.clip_contents = true
	top.add_child(banner)
	var bh := HBoxContainer.new()
	banner.add_child(bh)
	var mc := MarginContainer.new()
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["left", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + s, pad + 4)
	bh.add_child(mc)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	mc.add_child(tv)
	for l: Label in [_text(greeting(), 20 if cp else 30, 1.0, true), _text("Selamat berkarya kembali!", 14 if cp else 18, 0.85),
			_text(CtI18n.t("%d proyek tersimpan") % items.size(), 12 if cp else 15, 0.55)]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(l)
	var art := TextureRect.new()
	art.texture = load("res://assets/home_art.png") as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(130, 100) if cp else Vector2(250, 180)
	art.size_flags_vertical = Control.SIZE_SHRINK_END
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(art)


static func fill_bar(g: Gallery, bar: HBoxContainer) -> void:
	for c in bar.get_children():
		bar.remove_child(c)
		c.queue_free()
	var t := _text("Karya Terakhir" if g._stack == "" else "Isi tumpukan", 17 if g._compact() else 24, 1.0, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	var names := ["Terbaru", "Nama", "Favorit"]
	var cur := clampi(int(CtSettings.g("home_sort")), 0, 2)
	var sort := g._soft_btn(names[cur] + "  ▾", func(): pass)
	sort.pressed.connect(func():
		var items: Array = []
		for i in names.size():
			items.append({"label": names[i], "icon": "donetick" if i == cur else "", "cb": func():
				CtSettings.set_v("home_sort", i)
				g.refresh()})
		var r := sort.get_global_rect()
		CtMenu.show(g, items, Vector2i(int(r.end.x) - 200, int(r.end.y) + 6), 200))
	bar.add_child(sort)
	var list := g._list_view()
	bar.add_child(g._soft_btn("Grid" if list else "List", func():
		CtSettings.set_v("home_list", not list)
		g.refresh()))


static func _date(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system()["bias"]) * 60
	var diff := (int(Time.get_unix_time_from_system()) + bias) / 86400 - (unix + bias) / 86400
	if diff <= 0:
		return CtI18n.t("Hari ini")
	if diff == 1:
		return CtI18n.t("Kemarin")
	var d := Time.get_date_dict_from_unix_time(unix + bias)
	return "%02d/%02d/%d" % [d["day"], d["month"], d["year"]]


static func card(g: Gallery, m: Dictionary, num: int, list: bool, cp: bool) -> Control:
	var id: String = m["id"]
	var picked: bool = g._select and g._sel.has(id)
	var pc := _panel(CtTheme.fg(0.06), 14, 8, CtTheme.ACCENT if picked else CtTheme.fg(0.12), 3 if picked else 1)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: BoxContainer = HBoxContainer.new() if list else VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	pc.add_child(box)
	var th := _panel(CtTheme.fg(0.08), 10, 0)
	th.custom_minimum_size = Vector2(72, 72) if list else Vector2(124 if cp else 164, 124 if cp else 180)
	th.mouse_filter = Control.MOUSE_FILTER_STOP
	var tr := TextureRect.new()
	tr.texture = CtStore.thumb(id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(tr)
	box.add_child(th)
	CtMotion.press_scale(th)
	CtUi.tap(th, func():
		if g._select:
			g._toggle(id)
		else:
			g.open_requested.emit(id))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 2)
	foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(foot)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	foot.add_child(tv)
	var n := _text(("%d. " % num if num > 0 else "") + String(m["name"]), 14, 1.0, true)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.mouse_filter = Control.MOUSE_FILTER_STOP
	CtUi.tap(n, func():
		if g._select:
			g._toggle(id)
		else:
			g._rename_dialog(m))
	tv.add_child(n)
	var info := "%d × %d • %s" % [m["w"], m["h"], _date(int(m.get("modified", 0)))]
	if m.get("anim", false):
		info = "%d frame • %s" % [m.get("frames", 1), _date(int(m.get("modified", 0)))]
	var s := _text(info, 11, 0.5)
	s.clip_text = true
	tv.add_child(s)
	var fav := bool(m.get("fav", false))
	var heart := g._flat_btn("♥" if fav else "♡", func():
		CtStore.set_fav(id, not fav)
		g.refresh())
	heart.custom_minimum_size = Vector2(32, 36)
	heart.add_theme_color_override("font_color", CtTheme.ACCENT if fav else CtTheme.fg(0.5))
	foot.add_child(heart)
	var more := g._flat_btn("⋯", func(): pass)
	more.custom_minimum_size = Vector2(32, 36)
	more.pressed.connect(func():
		var one := func(key: String):
			g._sel = {id: true}
			g._bulk(key, more)
		var r := more.get_global_rect()
		CtMenu.show(g, [
			{"label": "Ganti nama", "icon": "note", "cb": func(): g._rename_dialog(m)},
			{"label": "Pratinjau", "icon": "preview", "cb": func(): g._preview(m)},
			{"label": "Bagikan", "icon": "menushare", "cb": func(): one.call("share")},
			{"label": "Duplikat", "icon": "copyduplicate", "cb": func(): one.call("dup")},
			{"label": "Hapus", "icon": "menuclear", "cb": func(): one.call("del")},
		], Vector2i(int(r.end.x) - 210, int(r.position.y) - 100), 210))
	foot.add_child(more)
	return pc


static func _dir_bytes(path: String) -> int:
	var d := DirAccess.open(path)
	if d == null:
		return 0
	var total := 0
	for f in d.get_files():
		var fa := FileAccess.open(path.path_join(f), FileAccess.READ)
		if fa != null:
			total += fa.get_length()
	for sub in d.get_directories():
		total += _dir_bytes(path.path_join(sub))
	return total


static func _mb(b: float) -> String:
	if b < 1048576.0:
		return "%.0f KB" % (b / 1024.0)
	return "%.1f GB" % (b / 1073741824.0) if b >= 1073741824.0 else "%.0f MB" % (b / 1048576.0)


static func system_menu(g: Gallery, anchor: Control, see_more: Callable) -> void:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(35))
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 250
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var mi := OS.get_memory_info()
	var total := float(mi.get("physical", -1))
	var avail := float(mi.get("available", mi.get("free", -1)))
	v.add_child(_text("RAM perangkat", 12, 0.55))
	if total > 0.0 and avail >= 0.0:
		var used := maxf(0.0, total - avail)
		v.add_child(_text("%s / %s" % [_mb(used), _mb(total)], 17, 1.0, true))
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size.y = 6
		pb.value = used / total * 100.0
		pb.add_theme_stylebox_override("background", CtTheme.box(CtTheme.fg(0.12), 3))
		pb.add_theme_stylebox_override("fill", CtTheme.box(CtTheme.ACCENT, 3))
		v.add_child(pb)
	else:
		v.add_child(_text("Tidak terbaca", 15))
	v.add_child(_text("Penyimpanan dipakai karya", 12, 0.55))
	v.add_child(_text(_mb(float(_dir_bytes(CtPaths.root()))), 17, 1.0, true))
	v.add_child(g._soft_btn("See more", func():
		p.hide()
		see_more.call()))
	g.add_child(p)
	p.popup_hide.connect(p.queue_free)
	var r := anchor.get_global_rect()
	p.popup(Rect2i(Vector2i(maxi(8, int(r.end.x) - 280), int(r.end.y) + 8), Vector2i.ZERO))


class BatteryChip extends Control:
	var _t := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(70, 40)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _process(d: float) -> void:
		_t += d
		if _t >= 2.0:
			_t = 0.0
			queue_redraw()

	func _draw() -> void:
		var pct := CtBattery.last_pct
		var on := CtBattery.last_state != "batt"
		var y := size.y * 0.5
		var col := CtTheme.fg(0.8)
		draw_rect(Rect2(1, y - 6, 22, 12), col, false, 1.5)
		draw_rect(Rect2(24, y - 3, 2, 6), col)
		var fill := Color("34C759") if on or pct > CtBattery.LOW else Color("FF3B30")
		draw_rect(Rect2(3, y - 4, 18.0 * (1.0 if pct < 0 else pct / 100.0), 8), fill)
		var txt := "AC" if pct < 0 else ("%d%%%s" % [pct, "+" if on else ""])
		draw_string(get_theme_default_font(), Vector2(31, y + 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
