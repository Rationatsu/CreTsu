class_name AnimBar
extends Control

signal export_requested

const HEIGHT := 96.0
const THUMB_H := 44.0

var canvas: DrawCanvas
var play_btn: Button
var _card_box: PanelContainer
var _count: Button
var _strip: HBoxContainer
var _scroll: ScrollContainer
var _cache := {}
var _timer: Timer
var _pop: CtPopup
var audio: CtAnimAudio
var owner_main: Node


func setup(c: DrawCanvas) -> void:
	canvas = c
	audio = CtAnimAudio.new()
	add_child(audio)
	audio.setup(c)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_box = PanelContainer.new()
	var sb := CtTheme.box(CtTheme.BAR, 22, CtTheme.fg(0.08), 1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 8
	_card_box.add_theme_stylebox_override("panel", sb)
	add_child(_card_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_card_box.add_child(v)

	_count = Button.new()
	_count.focus_mode = Control.FOCUS_NONE
	_count.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_count.add_theme_font_size_override("font_size", 11)
	_count.add_theme_color_override("font_color", CtTheme.fg(0.5))
	for st in ["normal", "hover", "pressed"]:
		var e := CtTheme.box(Color(0, 0, 0, 0), 8)
		e.content_margin_left = 10
		e.content_margin_right = 10
		e.content_margin_top = 0
		e.content_margin_bottom = 0
		_count.add_theme_stylebox_override(st, e)
	_count.pressed.connect(_settings)
	v.add_child(_count)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	play_btn = _round("play", CtTheme.ACCENT, Color.WHITE, func(): _toggle_play())
	h.add_child(play_btn)
	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.set_meta("v_off", true)
	_scroll.custom_minimum_size.y = THUMB_H + 6.0
	h.add_child(_scroll)
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 4)
	_scroll.add_child(_strip)
	h.add_child(_round("add", CtTheme.fg(0.10), CtTheme.TXT, func(): canvas.add_frame()))
	var snd := _round("note", Color(0, 0, 0, 0), CtTheme.TXT, func(): _audio_panel())
	h.add_child(snd)
	h.add_child(_round("clapper", Color(0, 0, 0, 0), CtTheme.TXT, func(): CtStudio.open(owner_main)))
	var more := _round("more", Color(0, 0, 0, 0), CtTheme.TXT, func(): pass)
	more.pressed.connect(func(): _frame_menu(more))
	h.add_child(more)

	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.25
	_timer.timeout.connect(_rebuild)
	add_child(_timer)
	canvas.painted.connect(_dirty)
	canvas.layers_changed.connect(_dirty)
	canvas.history_changed.connect(_dirty)
	canvas.anim_changed.connect(_on_anim_changed)
	resized.connect(_fit)
	_card_box.minimum_size_changed.connect(func(): _fit.call_deferred())


func _round(icon_name: String, bg: Color, fg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.icon = CtTheme.icon(icon_name)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_constant_override("icon_max_width", 20)
	b.custom_minimum_size = Vector2(42, 42)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for st in ["normal", "hover", "pressed"]:
		var col := bg if st != "pressed" else bg.blend(CtTheme.fg(0.14))
		b.add_theme_stylebox_override(st, CtTheme.box(col, 21))
	for n in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(n, fg)
	CtTheme.center_icon_btn(b)
	b.pressed.connect(cb)
	return b


func _fit() -> void:
	if canvas.root == null or _strip == null:
		return
	var want := _strip.get_combined_minimum_size().x
	var room := maxf(60.0, size.x - 16.0 - 16.0 - (42.0 * 5.0 + 8.0 * 5.0))
	_scroll.custom_minimum_size.x = clampf(want, 60.0, minf(room, 620.0))
	var s := _card_box.get_combined_minimum_size()
	_card_box.size = s
	_card_box.position = Vector2(floorf((size.x - s.x) * 0.5), size.y - s.y - 8.0)


func _toggle_play() -> void:
	if canvas.playing:
		canvas.stop_play()
	else:
		canvas.play()


func _on_anim_changed() -> void:
	play_btn.icon = CtTheme.icon("pause" if canvas.playing else "play")
	_update_count()
	if not canvas.playing:
		_dirty()


func _update_count() -> void:
	if canvas.root == null or canvas.frames().is_empty():
		return
	_count.text = "%d / %d  ·  %d fps" % [canvas.frame_index() + 1, canvas.frames().size(), canvas.fps]


func _dirty() -> void:
	if not visible or canvas.playing or canvas.root == null:
		return
	if canvas.current != null:
		_cache.erase(canvas._frame_of(canvas.current))
	_timer.start()


func rebuild_now() -> void:
	_cache.clear()
	_rebuild()


func _rebuild() -> void:
	if canvas.root == null or not visible:
		return
	for c in _strip.get_children():
		_strip.remove_child(c)
		c.queue_free()
	var fr := canvas.frames()
	for k in _cache.keys():
		if not fr.has(k):
			_cache.erase(k)
	var cur := canvas.frame_index()
	for i in fr.size():
		_strip.add_child(_card(fr[i], i, i == cur))
	_update_count()
	_fit()
	await get_tree().process_frame
	if cur < _strip.get_child_count():
		_scroll.ensure_control_visible(_strip.get_child(cur))


func _card(f: CtLayer, i: int, sel: bool) -> Control:
	var aspect := float(canvas.doc_size.x) / maxf(1.0, canvas.doc_size.y)
	var w := clampf(THUMB_H * aspect, 30.0, 78.0)
	if not _cache.has(f):
		_cache[f] = ImageTexture.create_from_image(canvas.frame_thumb(f, int(w) * 2))
	var pc := PanelContainer.new()
	var sb := CtTheme.box(Color(0, 0, 0, 0), 8, CtTheme.ACCENT if sel else CtTheme.fg(0.12), 2 if sel else 1)
	sb.set_content_margin_all(3)
	pc.add_theme_stylebox_override("panel", sb)
	var tr := TextureRect.new()
	tr.texture = _cache[f]
	tr.custom_minimum_size = Vector2(w, THUMB_H)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate.a = 1.0 if sel else 0.6
	pc.add_child(tr)
	if f.hold > 0:
		var lb := Label.new()
		lb.text = "+%d" % f.hold
		lb.size_flags_horizontal = Control.SIZE_SHRINK_END
		lb.size_flags_vertical = Control.SIZE_SHRINK_END
		lb.add_theme_font_size_override("font_size", 10)
		lb.add_theme_color_override("font_color", Color.WHITE)
		lb.add_theme_stylebox_override("normal", CtTheme.box(Color(0, 0, 0, 0.65), 5))
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(lb)
	for clip in canvas.audio:
		if canvas.audio_frame(clip) == i:
			var mark := TextureRect.new()
			mark.texture = CtTheme.icon("note")
			mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mark.custom_minimum_size = Vector2(12, 12)
			mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			mark.self_modulate = CtTheme.ACCENT
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pc.add_child(mark)
			break
	CtUi.tap(pc, func():
		canvas.stop_play()
		if canvas.frame_index() == i:
			_frame_menu(pc)
		else:
			canvas.select_frame(i))
	return pc


func _frame_menu(anchor: Control) -> void:
	canvas.stop_play()
	var items: Array = [
		{"label": "Duplikat frame", "icon": "copyduplicate", "cb": func(): canvas.duplicate_frame()},
		{"label": "Geser ke kiri", "icon": "menuchevron", "cb": func(): canvas.move_frame(-1)},
		{"label": "Geser ke kanan", "icon": "menuchevron", "cb": func(): canvas.move_frame(1)},
		{"label": "Hapus frame", "icon": "menuclear", "cb": func(): canvas.delete_frame()},
		null,
		{"label": "Pengaturan animasi", "icon": "settings", "cb": func(): _settings.call_deferred()},
	]
	var r := anchor.get_global_rect()
	var p := CtMenu.show(self, items, Vector2i(int(r.get_center().x) - 110, int(r.position.y)), 220)
	p.place_above = _card_box.get_global_rect().position.y - 6.0


func _audio_panel() -> void:
	canvas.stop_play()
	if _pop != null and is_instance_valid(_pop):
		_pop.queue_free()
	_pop = CtPopup.new()
	_pop.add_theme_stylebox_override("panel", CtMenu.light_box(22))
	var pop := _pop
	var vp := get_viewport_rect().size
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = minf(340.0, vp.x - 48.0)
	v.add_theme_constant_override("separation", 6)
	_pop.add_child(v)
	v.add_child(CtDialog.label("Audio & SFX", 17, CtTheme.TXT, true))
	var g := CtUi.group(v)
	CtUi.button_row(g, "Import audio / sound effect", false, func():
		pop.hide()
		CtIO.pick_file(self, PackedStringArray([CtAnimAudio.FILTER]), func(p: String):
			var err := audio.import_file(p)
			if err != "":
				canvas.notice.emit(err)
				return
			rebuild_now()
			_audio_panel()))
	CtUi.footnote(v, "MP3, OGG, atau WAV. Suara mulai diputar di frame yang sedang dipilih.")
	if not canvas.audio.is_empty():
		var sc := ScrollContainer.new()
		sc.custom_minimum_size.y = minf(196.0 * canvas.audio.size(), maxf(120.0, _card_box.get_global_rect().position.y - 170.0))
		CtUi.scroller(sc)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 6)
		sc.add_child(list)
		v.add_child(sc)
		var last := canvas.frames().size()
		for clip: Dictionary in canvas.audio:
			var cg := CtUi.group(list)
			var row := CtUi._row(cg, String(clip["name"]))
			var name_lb: Label = row.get_child(0)
			name_lb.autowrap_mode = TextServer.AUTOWRAP_OFF
			name_lb.clip_text = true
			name_lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			row.add_child(_small("Putar", CtTheme.ACCENT, func():
				audio.stop_all()
				audio.play_clip(clip)))
			row.add_child(_small("Hapus", CtTheme.DANGER, func():
				audio.stop_all()
				canvas.remove_audio(clip)
				rebuild_now()
				_audio_panel.call_deferred()))
			if last > 1:
				CtUi.slider_row(cg, "Mulai di frame", 1, last, 1, canvas.audio_frame(clip) + 1, func(x: float): return "%d" % x, func(x: float): canvas.set_audio_frame(clip, int(x) - 1))
			CtUi.slider_row(cg, "Volume", 0, 100, 1, float(clip["vol"]) * 100.0, func(x: float): return "%d%%" % x, func(x: float):
				clip["vol"] = x / 100.0
				canvas.history_changed.emit())
	add_child(_pop)
	_pop.popup_hide.connect(func():
		audio.stop_all()
		rebuild_now())
	_pop.place_above = _card_box.get_global_rect().position.y - 6.0
	_pop.popup(Rect2i(Vector2i(int((vp.x - v.custom_minimum_size.x - 32.0) * 0.5), 4), Vector2i(0, 0)))
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(pop):
		pop.reset_size()
		pop.position.y = maxf(4.0, pop.place_above - pop.size.y)


func _small(t: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, col)
	b.pressed.connect(cb)
	return b


func _settings() -> void:
	if _pop != null and is_instance_valid(_pop):
		_pop.queue_free()
	_pop = CtPopup.new()
	_pop.add_theme_stylebox_override("panel", CtMenu.light_box(22))
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 340
	v.add_theme_constant_override("separation", 6)
	_pop.add_child(v)
	v.add_child(CtDialog.label("Pengaturan animasi", 17, CtTheme.TXT, true))
	var g := CtUi.group(v)
	CtUi.slider_row(g, "Frame per detik", 1, 60, 1, canvas.fps, func(x: float): return "%d" % x, func(x: float):
		canvas.fps = int(x)
		_update_count())
	CtUi.slider_row(g, "Onion skin (frame tiap sisi)", 0, 12, 1, canvas.onion_n, func(x: float): return "Mati" if x == 0 else "%d" % x, func(x: float):
		canvas.onion_n = int(x)
		canvas.anim_refresh())
	CtUi.slider_row(g, "Opasitas onion skin", 0, 100, 1, canvas.onion_op * 100.0, func(x: float): return "%d%%" % x, func(x: float):
		canvas.onion_op = x / 100.0
		canvas.anim_refresh())
	CtUi.slider_row(g, "Tahan frame ini (frame tambahan)", 0, 60, 1, canvas.hold_of_current(), func(x: float): return "Tidak" if x == 0 else "+%d" % x, func(x: float): canvas.set_hold(int(x)))
	var g2 := CtUi.group(v)
	CtUi.choice_row(self, g2, "Pemutaran", ["Ulang (loop)", "Bolak-balik", "Sekali"], canvas.playback, func(i: int): canvas.playback = i)
	CtUi.switch_row(g2, "Frame pertama selalu tampil (latar)", canvas.anim_bg, func(on: bool):
		canvas.anim_bg = on
		canvas.anim_refresh())
	CtUi.switch_row(g2, "Frame terakhir selalu tampil (depan)", canvas.anim_fg, func(on: bool):
		canvas.anim_fg = on
		canvas.anim_refresh())
	var g3 := CtUi.group(v)
	CtUi.button_row(g3, "Ekspor semua frame (PNG)", false, func():
		_pop.hide()
		export_requested.emit())
	add_child(_pop)
	_pop.popup_hide.connect(func(): rebuild_now())
	var top := _card_box.get_global_rect().position.y - 6.0
	_pop.place_above = top
	var vp := get_viewport_rect().size
	_pop.popup(Rect2i(Vector2i(int((vp.x - 372.0) * 0.5), 4), Vector2i(0, 0)))
