class_name CtActions
extends RefCounted

static var _tab := 0


static func open(main) -> void:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(24))
	var w := minf(340.0, main.size.x - 16.0)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = w
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	body.custom_minimum_size.x = w - 8.0
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.scroll_deadzone = 6
	sc.custom_minimum_size = Vector2(w, minf(420.0, main.size.y - 150.0))
	sc.add_child(body)
	var names := ["Tambah", "Kanvas", "Bagikan", "Video", "Prefs", "Bantuan"]
	var icons := ["add", "fullscreen", "menushare", "tabvideo", "tabprefs", "infoabout"]
	var btns: Array[Button] = []
	var fill := func():
		for c in body.get_children():
			body.remove_child(c)
			c.queue_free()
		for i in btns.size():
			btns[i].modulate = CtTheme.ACCENT if i == _tab else Color.WHITE
		_fill(main, p, body, _tab)
		sc.scroll_vertical = 0
	for i in names.size():
		var b := Button.new()
		b.icon = CtTheme.icon(icons[i])
		b.tooltip_text = names[i]
		b.custom_minimum_size = Vector2(46, 42)
		b.focus_mode = Control.FOCUS_NONE
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 24)
		CtTheme.center_icon_btn(b)
		var idx := i
		b.pressed.connect(func():
			_tab = idx
			fill.call())
		btns.append(b)
		tabs.add_child(b)
	v.add_child(tabs)
	v.add_child(sc)
	main.add_child(p)
	p.popup_hide.connect(p.queue_free)
	fill.call()
	p.popup(Rect2i(Vector2i(8, 48), Vector2i(int(w) + 20, 0)))


static func _row(body: VBoxContainer, p: CtPopup, label: String, icon: String, cb: Callable, checked = null, danger := false, close := true) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", CtTheme.box(Color(0, 0, 0, 0), 12))
	pc.custom_minimum_size.y = 46
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(22, 22)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.modulate = CtTheme.DANGER if danger else CtMenu.TEXT
	if icon != "":
		ic.texture = CtTheme.icon(icon)
	h.add_child(ic)
	var l := CtDialog.label(label, 16, CtTheme.DANGER if danger else CtMenu.TEXT, false, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	if checked != null:
		var m := CtDialog.label("●" if checked else "○", 16, CtTheme.ACCENT, false, false)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(m)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(CtDialog._pad(h, 10, 4, 10, 4))
	CtUi.tap(pc, func():
		if close:
			p.close()
		cb.call())
	body.add_child(pc)


static func _head(body: VBoxContainer, t: String) -> void:
	body.add_child(CtDialog._pad(CtDialog.label(t.to_upper(), 11, CtTheme.fg(0.45), true, false), 14, 10, 8, 2))


static func _fill(main, p: CtPopup, body: VBoxContainer, tab: int) -> void:
	var cv: DrawCanvas = main.canvas
	match tab:
		0:
			_head(body, "Tambah")
			_row(body, p, "Impor berkas / .retsu", "tabimport", func(): main.file_dialog.popup_centered(Vector2i(800, 500)))
			_row(body, p, "Sisipkan foto", "tabimport", func(): main.file_dialog.popup_centered(Vector2i(800, 500)))
			_row(body, p, "Layer baru", "menunewlayer", func(): cv.add_layer())
			_head(body, "Seleksi")
			_row(body, p, "Salin ke layer baru", "copyone", func(): cv.sel.copy_to_new_layer())
			_row(body, p, "Potong", "menuclear", func():
				cv.sel.copy_to_new_layer()
				cv.sel.delete_pixels())
			_row(body, p, "Hapus piksel terpilih", "menuclear", func(): cv.sel.delete_pixels())
		1:
			_head(body, "Kanvas")
			_row(body, p, "Mode animasi", "film", func(): cv.set_anim(not cv.anim), cv.anim)
			_row(body, p, "Reference", "preview", func(): main._toggle_reference(), main.reference != null and is_instance_valid(main.reference))
			_row(body, p, "Flip horizontal", "fliphorizontal", func(): cv.flip_canvas(true))
			_row(body, p, "Flip vertikal", "flipvertical", func(): cv.flip_canvas(false))
			_row(body, p, "Ukuran kanvas (resize / crop)", "fittocanvas", func(): CtCanvasSize.open(main, cv, main._toast))
			var sym_names := ["mati", "cermin kiri-kanan", "cermin atas-bawah", "kuadran (4 arah)", "radial / mandala"]
			_row(body, p, CtI18n.t("Simetri: ") + CtI18n.t(sym_names[cv.sym_mode]), "copyduplicate", func():
				cv.sym_mode = (cv.sym_mode + 1) % 5
				cv.queue_redraw()
				main._toast(CtI18n.t("Simetri: ") + CtI18n.t(sym_names[cv.sym_mode]) + (CtI18n.t(" (%d segmen)") % cv.sym_n if cv.sym_mode == 4 else "")), cv.sym_mode > 0)
			if cv.sym_mode == 4:
				_row(body, p, "Segmen radial: %d" % cv.sym_n, "", func():
					cv.sym_n = 3 if cv.sym_n >= 12 else cv.sym_n + 1
					cv.queue_redraw()
					main._toast("Segmen radial: %d" % cv.sym_n))
			_row(body, p, "Pas ke layar", "fullscreen", func():
				cv._user_view = false
				cv.fit_view())
			_row(body, p, "Reset rotasi", "", func(): cv.reset_rotation())
			_row(body, p, "Zoom 100%", "", func(): cv.zoom_at(cv.size * 0.5, 1.0 / cv.zoom))
			_row(body, p, "Informasi kanvas", "infolayers", func(): main._toast("%d × %d px · %d layer" % [cv.doc_size.x, cv.doc_size.y, cv.flat_layers().size()]))
			var cl: CtLayer = cv.current
			if cl != null:
				_head(body, "Lapisan aktif")
				_row(body, p, "Clipping mask", "layers", func(): cv.set_prop(cl, "clipped", not cl.clipped), cl.clipped)
				_row(body, p, "Alpha lock", "layers", func(): cv.set_prop(cl, "alpha_lock", not cl.alpha_lock), cl.alpha_lock)
				_row(body, p, "Kunci lapisan", "layers", func(): cv.set_prop(cl, "locked", not cl.locked), cl.locked)
			_head(body, "Berkas")
			_row(body, p, "Simpan karya", "saveload", func():
				main._save_doc()
				main._toast("Tersimpan di galeri"))
			_row(body, p, "Kosongkan kanvas", "", func(): main._confirm_new(), null, true)
		2:
			_head(body, "Bagikan gambar")
			_row(body, p, "PNG", "menushare", func(): main._export("png"))
			_row(body, p, "JPG", "menushare", func(): main._export("jpg"))
			_row(body, p, "PSD", "menushare", func(): main._export("psd"))
			_row(body, p, "Project .retsu", "menushare", func(): main._export_retsu())
			if cv.anim:
				_row(body, p, "Animasi MP4 / GIF", "tabvideo", func(): CtVideo.open_export(main))
			_head(body, "Bagikan layer")
			_row(body, p, "Semua frame (PNG)", "tabvideo", func(): main._export_frames())
		3:
			_head(body, "Time-lapse")
			_row(body, p, "Putar", "play", func(): main.timelapse.open_replay(main))
			_row(body, p, "Export video", "tabvideo", func(): main._export_timelapse())
			_row(body, p, "Pengaturan time-lapse", "settings", func(): main.timelapse.open_settings(main))
		4:
			_head(body, "Preferensi")
			_row(body, p, "Pengaturan", "settings", func(): SettingsDialog.open(main, cv, 0))
			_row(body, p, "Asset Hub", "cardstack", func(): CtAssets.open(main))
			var tog := func():
				CtSettings.set_v("show_info", not bool(CtSettings.g("show_info")))
				main._refresh_info()
			_row(body, p, "Info di layar", "infolayers", tog, bool(CtSettings.g("show_info")), false, false)
		5:
			_head(body, "Bantuan")
			_row(body, p, "Tentang CreTsu", "infoabout", func(): SettingsDialog.open(main, cv, SettingsDialog.TAB_ABOUT))
			_row(body, p, "Gestur: 2 jari = Undo, 3 jari = Redo", "", func(): pass, null, false, false)
