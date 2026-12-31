extends Control

var editor: Control
var gallery: Gallery
var anim_bar: AnimBar
var anim_btn: Button
var cur_id := ""
var cur_name := ""
var _autosave: Timer
var _last_act_ms := 0
var _hud: Label
var _last_input_ms := 0
var _hud_t := 0.0
var _draw_flush := 0.0
var canvas: DrawCanvas
var layer_panel: LayerPanel
var color_btn: Button
var layers_btn: Button
var side_panel: CtSideBar
var size_slider: CtVSlider
var op_slider: CtVSlider
var undo_btn: Button
var redo_btn: Button
var tool_btns: Array[Button] = []
var toast: Label
var toolbar: CtToolbar
var dirty := false
var info: Label
var file_dialog: FileDialog
var _toast_tween: Tween
var header: HBoxContainer
var music: CtMusic
var bucket_btn: Button
var extra_btns := {}
var tools_btn: Button
var actions_btn: Button
var tools_box: BoxContainer
var dock: PanelContainer
var dock_col: VBoxContainer
var dock_grip: Control
var _dock_drag := false
var _dock_off := Vector2.ZERO
var row2: HBoxContainer
var bar_h := 46.0
var _floating := false
var _narrow := false
var _last_back_ms := -100000
var _exiting := false
var timelapse: CtTimelapse
var battery: CtBattery
const BACK_WINDOW_MS := 2000


func _ready() -> void:
	CtPad.apply_driver()
	add_child(preload("res://scripts/data/ct_watchdog.gd").new())
	CtI18n.install(get_tree())
	CtUi.install_scroll_patch(get_tree())
	CtTheme.apply(String(CtSettings.g("theme")))
	theme = CtTheme.make_theme()
	get_tree().root.theme = theme
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	CtSettings.apply_scale()
	get_tree().root.size_changed.connect(CtSettings.apply_scale)
	if OS.get_name() == "Android":
		_request_storage()
	_build_ui()
	timelapse = CtTimelapse.new()
	add_child(timelapse)
	timelapse.setup(canvas)
	battery = CtBattery.new()
	add_child(battery)
	canvas.color_picked.connect(func(c: Color):
		_set_color(Color(c, 1.0))
		battery.notify_color(Color(c, 1.0)))
	canvas.layers_changed.connect(_refresh_history)
	canvas.history_changed.connect(_refresh_history)
	canvas.view_changed.connect(_refresh_info)
	canvas.painted.connect(_hide_info)
	canvas.notice.connect(_toast)
	canvas.anim_changed.connect(_refresh_anim_ui)
	canvas.history_changed.connect(func(): dirty = true)
	canvas.painted.connect(func(): dirty = true)
	for sg in [canvas.painted, canvas.stroke_ended, canvas.history_changed, canvas.view_changed]:
		sg.connect(func(): _last_act_ms = Time.get_ticks_msec())
	SettingsDialog.on_theme_changed = _theme_changed
	SettingsDialog.on_layout_changed = func(): _apply_ui_visibility()
	SettingsDialog.on_edit_ui = _start_ui_editor
	SettingsDialog.on_side_changed = func():
		_fit_side()
		_place_dock()
	canvas.tool_changed.connect(_sync_tool_btns)
	canvas.new_document()
	layer_panel.setup(canvas)
	layer_panel.visible = false
	resized.connect(_place_panel)
	resized.connect(_place_dock)
	resized.connect(_relayout_editor)
	_place_panel()
	_refresh_history()
	_refresh_info()
	_make_gallery()
	CtSettings.apply(canvas)
	editor.visible = false
	CtNotify.request_permission.call_deferred()
	CtNotify.touch.call_deferred(cur_name)
	_autosave = Timer.new()
	_autosave.timeout.connect(_autosave_tick)
	add_child(_autosave)
	CtSettings.autosave_cb = _autosave_apply
	CtPerf.apply()
	_autosave_apply()
	var returning := CtSettings.onboarded()
	if not returning:
		var ob := CtOnboarding.new()
		add_child(ob)
		ob.finished.connect(func(restored: bool, found: bool):
			CtSettings.set_onboarded()
			if not restored:
				CtTutorial.set_pending()
			if restored and found:
				_theme_changed()
			elif restored:
				gallery.say("Kami tidak menemukan akun offline mu maaf!"))
	else:
		get_tree().create_timer(1.2).timeout.connect(_show_update_notice)
		var nyt := Timer.new()
		nyt.wait_time = 10.0
		nyt.autostart = true
		nyt.timeout.connect(_ny_tick)
		add_child(nyt)
		get_tree().create_timer(2.5).timeout.connect(_ny_tick)
		if CtTutorial.pending():
			get_tree().create_timer(3.2).timeout.connect(func(): CtTutorial.open(self))
		else:
			get_tree().create_timer(4.0).timeout.connect(func():
				if gallery.visible and not editor.visible:
					CtSupport.maybe_show(self))
	_check_incident.call_deferred()


func _ny_tick() -> void:
	if not CtNotify.ny_due():
		return
	CtNotify.ny_mark()
	CtNotify.ny_toast_now()
	var dlg := CtDialog._frame(self, "CreTsu", CtI18n.t("Diskon Game 100%!") + "\n" + CtNotify.NY_URL, null)
	CtDialog.buttons(dlg, [["Buka", func(): OS.shell_open(CtNotify.NY_URL), "bold"], ["Tutup", func(): pass]])


func _show_update_notice() -> void:
	if not CtSettings.update_notice():
		return
	var d := CtDialog._frame(self, "CreTsu", "HIII Thanks For Update My App! Feel Free to Promote My App!", null)
	CtDialog.buttons(d, [["Ok", func(): pass, "bold"]])


func _check_incident() -> void:
	var inc := CtIncident.pending()
	if inc.is_empty():
		return
	CtIncident.ask(self, inc, func(): _recover(inc), func():
		if editor.visible:
			_go_home())


func _recover(inc: Dictionary) -> void:
	var id := String(inc.get("id", ""))
	var ui := CtIncident.progress(self, "Memulihkan karya…")
	CtIncident.set_progress(ui, 0.12)
	await get_tree().create_timer(0.35).timeout
	var d := CtStore.load_doc(id)
	CtIncident.set_progress(ui, 0.55)
	await get_tree().create_timer(0.3).timeout
	if d.is_empty():
		CtIncident.clear()
		CtIncident.finish(ui)
		_toast("Karya tidak bisa dipulihkan.")
		return
	cur_id = id
	cur_name = String(CtStore.read_meta(id).get("name", inc.get("name", "Karya")))
	canvas.load_document(d)
	CtIncident.set_progress(ui, 0.9)
	await get_tree().create_timer(0.3).timeout
	_enter_editor()
	timelapse.begin(cur_id)
	CtIncident.set_progress(ui, 1.0)
	await get_tree().create_timer(0.45).timeout
	CtIncident.finish(ui)


func _make_gallery() -> void:
	gallery = Gallery.new()
	add_child(gallery)
	gallery.open_requested.connect(_open_doc)
	gallery.new_requested.connect(_new_doc)
	gallery.edit_video_requested.connect(func():
		if CtStore.list().any(func(m): return m.get("video", false)):
			CtDrafts.open(self)
		else:
			CtDrafts.new_project(self))
	gallery.import_requested.connect(_import_doc)
	gallery.asset_requested.connect(func(): CtAssets.open(self))
	gallery.music_requested.connect(func(): music.open_page())
	gallery.settings_requested.connect(func(t: int): SettingsDialog.open(self, canvas, t))
	_apply_safe_area()


func _new_doc(doc_name: String, size: Vector2i, animated: bool) -> void:
	if CtPerf.tier() >= 2 and maxi(size.x, size.y) > 2048:
		size = Vector2i((Vector2(size) * (2048.0 / maxi(size.x, size.y))).round())
		_toast.call_deferred("RAM kecil: ukuran kanvas dibatasi 2048 px.")
	cur_id = CtStore.new_id(doc_name)
	cur_name = doc_name
	canvas.new_document(size, animated)
	_enter_editor()
	_save_doc()
	timelapse.begin(cur_id)


var _importing := false


func _import_doc(path: String) -> void:
	if path.get_extension().to_lower() in CtVideo.VIDEO_EXT:
		CtVideo.import_video(self, path)
		return
	if _importing:
		return
	_importing = true
	CtCache.purge_ram()
	canvas.free_caches()
	CtStore.flush()
	var cap: int = [CtPsd.MAX_SIDE, 2560, 1600][CtPerf.tier()]
	var nm := path.get_file().get_basename()
	var id := CtStore.new_id(nm)
	var err := [""]
	await CtBusy.run(self, func():
		var r := CtIO.import_file(path, cap)
		if r.has("error"):
			err[0] = r["error"]
		else:
			CtStore.save_raw(id, nm, r["doc"]), CtI18n.t("Mengimpor..."))
	_importing = false
	if err[0] != "":
		gallery.say(err[0])
		return
	_open_doc(id)


var _opening := false


func _open_doc(id: String) -> void:
	if _opening:
		return
	_opening = true
	var wait := CanvasLayer.new()
	wait.layer = 100
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wait.add_child(dim)
	var txt := CtDialog.label("Membuka...", 18, Color.WHITE)
	txt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dim.add_child(txt)
	add_child(wait)
	await get_tree().process_frame
	await get_tree().process_frame
	var d := CtStore.load_doc(id)
	_opening = false
	wait.queue_free()
	if d.is_empty():
		_toast("Gagal membuka karya.")
		return
	cur_id = id
	cur_name = String(CtStore.read_meta(id).get("name", "Karya"))
	canvas.load_document(d)
	_enter_editor()
	timelapse.begin(cur_id)


func _enter_editor() -> void:
	dirty = false
	CtIncident.arm(cur_id, cur_name)
	gallery.visible = false
	editor.visible = true
	CtMotion.zoom_in(editor, CtMotion.OPEN_S, 0.85)
	layer_panel.visible = false
	_refresh_anim_ui()
	if canvas.anim:
		anim_bar.rebuild_now()
	_refresh_history()
	_refresh_info()


func _autosave_interval() -> float:
	return clampf(float(CtSettings.g("autosave_sec")), 3.0, 600.0)


func _autosave_apply() -> void:
	if _autosave == null:
		return
	if bool(CtSettings.g("autosave_on")):
		_autosave.start(_autosave_interval())
	else:
		_autosave.stop()


func _autosave_tick() -> void:
	if not bool(CtSettings.g("autosave_on")):
		_autosave.stop()
		return
	if not dirty or canvas == null:
		_autosave.start(_autosave_interval())
		return
	if canvas._drawing or not canvas._touches.is_empty():
		_autosave.start(4.0)
		return
	_save_doc(true)
	_autosave.start(_autosave_interval())


func _save_doc(background := false) -> void:
	if cur_id != "" and editor.visible and canvas.root != null and not canvas.playing:
		CtStore.save(cur_id, cur_name, canvas, background)
		dirty = false


func _go_home() -> void:
	if CtVideo.exporting or (timelapse != null and timelapse.busy):
		return
	canvas.stop_play()
	if canvas.xf.active:
		canvas.xf.commit()
	dirty = false
	CtIncident.clear()
	timelapse.end()
	editor.visible = false
	gallery.refresh()
	gallery.visible = true
	CtMotion.zoom_in(gallery, CtMotion.CLOSE_S, 1.12)


func _refresh_anim_ui() -> void:
	var was := anim_bar.visible
	anim_bar.visible = canvas.anim
	anim_btn.add_theme_color_override("icon_normal_color", CtTheme.ACCENT if canvas.anim else CtTheme.INK)
	canvas.offset_bottom = -_anim_h()
	if canvas.anim and not was:
		anim_bar.rebuild_now()
	_place_dock.call_deferred()


func _build_toolbar() -> void:
	toolbar = CtToolbar.new()
	editor.add_child(toolbar)
	toolbar.setup(canvas, _toast)


func _request_home() -> void:
	if CtVideo.exporting or (timelapse != null and timelapse.busy):
		return
	if not editor.visible:
		return
	if not dirty:
		_go_home()
		return
	var d := CtDialog._frame(self, "Art Ini Belum Kamu Save", "Yakin Mau Keluar?", null)
	_home_dlg = d
	CtDialog.buttons(d, [["Batal", func(): _home_dlg = {}], ["Simpan", func():
		_home_dlg = {}
		_save_doc()
		_go_home(), "bold"]])


var _home_dlg := {}
var home_btn: Button


func _flash_home() -> void:
	if home_btn == null:
		return
	home_btn.modulate = CtTheme.ACCENT
	create_tween().tween_property(home_btn, "modulate", Color.WHITE, 0.35)


func _theme_changed() -> void:
	_save_doc()
	var reopen := -1
	if SettingsDialog.cur.has("layer") and is_instance_valid(SettingsDialog.cur["layer"]):
		reopen = SettingsDialog.cur_tab
		(SettingsDialog.cur["layer"] as Node).queue_free()
	var was_editor := editor.visible
	var sz := size_slider.value
	var op := op_slider.value
	var layers_open := layer_panel.visible
	var tl := int(canvas.tool)
	var col := canvas.color
	editor.remove_child(canvas)
	editor.queue_free()
	gallery.queue_free()
	tool_btns.clear()
	CtTheme.apply(String(CtSettings.g("theme")))
	theme = CtTheme.make_theme()
	get_tree().root.theme = theme
	_build_ui()
	layer_panel.setup(canvas)
	layer_panel.visible = layers_open
	_place_panel()
	_make_gallery()
	size_slider.value = sz
	op_slider.value = op
	canvas.brush_size = _size_from(sz)
	canvas.brush_opacity = maxf(0.02, op)
	_set_color(col)
	canvas.tool = tl as DrawCanvas.Tool
	_sync_tool_btns()
	editor.visible = was_editor
	gallery.visible = not was_editor
	CtSettings.apply(canvas)
	_refresh_anim_ui()
	_refresh_history()
	_refresh_info()
	canvas.queue_redraw()
	if reopen >= 0:
		SettingsDialog.open(self, canvas, reopen)


func _update_hud(delta: float) -> void:
	var on := bool(CtSettings.g("show_fps"))
	if not on:
		if _hud != null:
			_hud.visible = false
		return
	if _hud == null:
		_hud = Label.new()
		_hud.z_index = 4000
		_hud.position = Vector2(8, bar_h + 4)
		_hud.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_hud.custom_minimum_size.x = 300
		_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud.add_theme_font_size_override("font_size", 11)
		_hud.add_theme_color_override("font_color", Color(1, 1, 0.4))
		_hud.add_theme_color_override("font_outline_color", Color.BLACK)
		_hud.add_theme_constant_override("outline_size", 4)
		add_child(_hud)
	_hud.visible = true
	_hud.position = Vector2(8, (editor.offset_top if editor != null else 0.0) + bar_h + 4.0)
	_hud.custom_minimum_size.x = minf(320.0, size.x - 16.0)
	_hud.size.x = _hud.custom_minimum_size.x
	_hud_t += delta
	if _hud_t >= 0.5:
		_hud_t = 0.0
		var fr := maxi(1, Engine.get_process_frames() - _hud_f0)
		_hud_f0 = Engine.get_process_frames()
		var cv := canvas
		_hud.text = "%d FPS | %s %s stf:%s | proc %.1f | in %.1f | stamp %.1f | drw %.1f ms | draw %d | vram %d MB" % [int(Engine.get_frames_per_second()), "DEBUG" if OS.is_debug_build() else "release", CtRenderer.label_for_current(), "on" if CtRenderer.stuffler_on() else "off", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, cv.pf_in / 1000.0 / fr, cv.pf_walk / 1000.0 / fr, cv.pf_draw / 1000.0 / fr, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)]
		cv.pf_in = 0
		cv.pf_walk = 0
		cv.pf_draw = 0


func _input(e: InputEvent) -> void:
	_fab_input(e)
	var kk := e as InputEventKey
	if kk != null:
		var fo := get_viewport().gui_get_focus_owner()
		if not (fo is LineEdit or fo is TextEdit):
			if kk.echo:
				get_viewport().set_input_as_handled()
				return
			if kk.pressed and (kk.keycode == KEY_SPACE or kk.keycode == KEY_ENTER or kk.keycode == KEY_KP_ENTER) and fo is BaseButton:
				fo.release_focus()
				get_viewport().set_input_as_handled()
				return
	if e is InputEventMouseMotion or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventKey:
		_last_input_ms = Time.get_ticks_msec()


func _update_idle_mode() -> void:
	var idle := Time.get_ticks_msec() - _last_input_ms > 2000 and not bool(CtSettings.g("show_fps")) and (canvas == null or not canvas.playing) and not CtVideo.exporting
	if OS.low_processor_usage_mode != idle:
		OS.low_processor_usage_mode = idle


func _process(delta: float) -> void:
	if _info_pending and Time.get_ticks_msec() - _info_ms >= 100:
		_refresh_info()
	_update_hud(delta)
	_update_idle_mode()
	if editor == null or canvas == null or not editor.visible or canvas.playing:
		return
	if Time.get_ticks_msec() - _last_act_ms > 60000:
		return
	var today := Time.get_date_string_from_system()
	if String(CtSettings.g("draw_day")) != today:
		CtSettings.v["draw_day"] = today
		CtSettings.v["draw_day_sec"] = 0.0
	CtSettings.v["draw_total_sec"] = float(CtSettings.v["draw_total_sec"]) + delta
	CtSettings.v["draw_day_sec"] = float(CtSettings.v["draw_day_sec"]) + delta
	_draw_flush += delta
	if _draw_flush >= 120.0:
		_draw_flush = 0.0
		CtSettings.save_all()
	if float(CtSettings.v["draw_day_sec"]) >= 36001.0 and String(CtSettings.v["draw_warned_day"]) != today:
		CtSettings.v["draw_warned_day"] = today
		CtSettings.save_all()
		var d := CtDialog._frame(self, "Tolong Stop", "Bro kamu sudah menggambar lebih dari 10 jam! Istirahat dulu! TwT I'm crying...", null)
		CtDialog.buttons(d, [["OK", Callable(), "bold"]])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_pressed()
	if what == NOTIFICATION_APPLICATION_RESUMED:
		CtSettings.reload()
		if CtNameFilter.tampered():
			_save_doc()
			get_tree().quit()
			return
		CtNotify.touch(cur_name)
	if what == NOTIFICATION_APPLICATION_RESUMED and OS.get_name() == "Android":
		_recheck_storage()
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		pass
	if what == NOTIFICATION_OS_MEMORY_WARNING and canvas != null:
		_low_memory()
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_doc()
		CtStore.flush()
		CtNotify.touch(cur_name, what == NOTIFICATION_WM_CLOSE_REQUEST)
		CtSettings.save_all()
		if what == NOTIFICATION_WM_CLOSE_REQUEST:
			CtIncident.clear()
			get_tree().quit()


func _low_memory() -> void:
	canvas.trim_memory()
	CtCache.purge_ram()
	CtStore._thumb_cache.clear()


func _on_back_pressed() -> void:
	if _exporting:
		return
	if CtImportLayer.inst != null and is_instance_valid(CtImportLayer.inst):
		CtImportLayer.inst.close()
		return
	if CtStudio.inst != null and is_instance_valid(CtStudio.inst):
		if not CtVideo.exporting:
			CtStudio.inst.close()
		return
	if CtDrafts.inst != null and is_instance_valid(CtDrafts.inst):
		CtDrafts.close_list()
		return
	if CtBrowser.is_open():
		CtBrowser.back()
		return
	if SettingsDialog.is_open():
		SettingsDialog.close()
		return
	if timelapse != null and timelapse.busy:
		return
	if _exiting:
		return
	if editor.visible:
		if not _home_dlg.is_empty() and is_instance_valid(_home_dlg["card"]):
			var d := _home_dlg
			_home_dlg = {}
			CtDialog.dismiss(d)
			_save_doc()
			_go_home()
			return
		_flash_home()
		_request_home()
		return
	var now := Time.get_ticks_msec()
	if now - _last_back_ms <= BACK_WINDOW_MS:
		_exit_app()
		return
	_last_back_ms = now
	_hint("Tekan Back sekali lagi untuk keluar")


func _curtain(text: String, bg_alpha: float) -> Dictionary:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.z_index = 4000
	var bg := ColorRect.new()
	bg.color = CtTheme.GALLERY_BG
	bg.color.a = bg_alpha
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lb := CtDialog.label(text, 30, CtTheme.TXT, true)
	lb.custom_minimum_size.x = clampf(size.x - 48.0, 240.0, 700.0)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.modulate.a = 0.0
	cc.add_child(lb)
	layer.add_child(cc)
	add_child(layer)
	return {"layer": layer, "bg": bg, "label": lb}


func _exit_app() -> void:
	if timelapse != null and timelapse.busy:
		return
	_exiting = true
	canvas.stop_play()
	if canvas.xf.active:
		canvas.xf.commit()
	_save_doc()
	CtIncident.clear()
	var c := _curtain("See You Next Time!", 0.0)
	var bg: ColorRect = c["bg"]
	var lb: Label = c["label"]
	var tw := create_tween()
	tw.tween_property(bg, "color:a", 1.0, 0.4)
	tw.tween_property(lb, "modulate:a", 1.0, 0.5)
	tw.tween_interval(0.9)
	tw.tween_property(lb, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): get_tree().quit())


func _hint(t: String) -> void:
	var l := Label.new()
	l.text = "  " + CtI18n.t(t) + "  "
	l.add_theme_stylebox_override("normal", CtTheme.box(Color(0.1, 0.1, 0.11, 0.95), 18))
	l.add_theme_color_override("font_color", Color(0.95, 0.95, 0.96))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 3000
	l.modulate.a = 0.0
	add_child(l)
	await get_tree().process_frame
	if not is_instance_valid(l):
		return
	l.position = Vector2((size.x - l.size.x) / 2.0, size.y - 70)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.2)
	tw.tween_interval(BACK_WINDOW_MS / 1000.0 - 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


var _doc_title: Label


func _pill_box() -> StyleBox:
	var s := CtTheme.box(CtTheme.BAR, 22, CtTheme.fg(0.14), 1)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s


func _pill(parent: Control) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _pill_box())
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	p.add_child(box)
	parent.add_child(p)
	return box


func _build_pills(bar: PanelContainer, h: HBoxContainer, unused: Array) -> void:
	bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.custom_minimum_size.y = 60
	var tools := h.get_children().filter(func(c): return not c in unused)
	for c in h.get_children():
		h.remove_child(c)
	for c in unused:
		c.queue_free()
	var gap := func():
		var g := Control.new()
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(g)
	gap.call()
	header = _pill(h)
	for c in tools:
		header.add_child(c)
	gap.call()
	_pill(h).add_child(_icon_btn("settings", func(): SettingsDialog.open(self, canvas, SettingsDialog.TAB_EXPORT)))
	if music != null and music.disc != null and is_instance_valid(music.disc):
		music.attach_header(header, null)
		header.move_child(music.disc, 0)


func _build_ui() -> void:
	editor = Control.new()
	editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(editor)
	if canvas == null:
		canvas = DrawCanvas.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.offset_top = bar_h
	editor.add_child(canvas)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.BAR, 0))
	bar.anchor_right = 1.0
	bar.custom_minimum_size.y = bar_h
	editor.add_child(bar)
	var bar_col := VBoxContainer.new()
	bar_col.add_theme_constant_override("separation", 0)
	bar.add_child(bar_col)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.custom_minimum_size.y = 46
	bar_col.add_child(h)
	row2 = HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 4)
	row2.custom_minimum_size.y = 46
	row2.visible = false
	bar_col.add_child(row2)
	header = h
	if CtMusic.inst != null and is_instance_valid(CtMusic.inst):
		music = CtMusic.inst
	else:
		music = CtMusic.new()
		get_tree().root.add_child.call_deferred(music)
	var m := Control.new()
	m.custom_minimum_size.x = 6
	h.add_child(m)
	var gb := _icon_btn("home", func(): _request_home())
	gb.custom_minimum_size = Vector2(48, 38)
	home_btn = gb
	h.add_child(gb)
	actions_btn = _icon_btn("actions", func(): _actions_menu())
	h.add_child(actions_btn)
	music.attach_header(h, null if bool(CtSettings.g("ui_float")) else bar)
	var title := Label.new()
	title.text = ""
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_theme_color_override("font_color", CtTheme.fg(0.55))
	h.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	tools_box = BoxContainer.new()
	tools_box.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for t in [["brush", DrawCanvas.Tool.BRUSH], ["erase", DrawCanvas.Tool.ERASER], ["selection", DrawCanvas.Tool.SELECT], ["transform", DrawCanvas.Tool.TRANSFORM]]:
		var b := _icon_btn(t[0], func(): pass)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = (int(canvas.tool) == int(t[1]))
		var tid: int = t[1]
		var tb := b
		b.pressed.connect(func():
			var was := canvas.tool == tid
			canvas.tool = tid as DrawCanvas.Tool
			if was and tid == DrawCanvas.Tool.BRUSH:
				_brush_popup(tb))
		b.add_theme_stylebox_override("pressed", CtTheme.box(CtTheme.fg(0.14), 10))
		b.add_theme_stylebox_override("hover_pressed", CtTheme.box(CtTheme.fg(0.14), 10))
		b.add_theme_color_override("icon_pressed_color", CtTheme.ACCENT)
		tool_btns.append(b)
		tools_box.add_child(b)
	bucket_btn = _icon_btn("colorfill", func(): pass)
	bucket_btn.toggle_mode = true
	bucket_btn.button_group = group
	bucket_btn.button_pressed = int(canvas.tool) == int(DrawCanvas.Tool.BUCKET)
	bucket_btn.pressed.connect(func(): canvas.tool = DrawCanvas.Tool.BUCKET)
	bucket_btn.add_theme_stylebox_override("pressed", CtTheme.box(CtTheme.fg(0.14), 10))
	bucket_btn.add_theme_stylebox_override("hover_pressed", CtTheme.box(CtTheme.fg(0.14), 10))
	bucket_btn.add_theme_color_override("icon_pressed_color", CtTheme.ACCENT)
	h.add_child(bucket_btn)
	h.move_child(bucket_btn, actions_btn.get_index() + 1)
	var at := bucket_btn.get_index() + 1
	tools_btn = _icon_btn("tools", func(): _tools_popup(tools_btn))
	h.add_child(tools_btn)
	h.move_child(tools_btn, at)
	at += 1
	for ex in [["eyedrop", "eyedropper"], ["smudge", "smudge"], ["blur", "blur"], ["filter", "filter"]]:
		var key: String = ex[0]
		var eb := _icon_btn(ex[1], func():
			var was := (key == "smudge" and canvas.tool == DrawCanvas.Tool.SMUDGE) or (key == "blur" and canvas.tool == DrawCanvas.Tool.BLUR)
			_use_tool(key)
			if was:
				CtRetouchUi.open(self, key == "smudge", extra_btns[key]))
		if key == "smudge" or key == "blur":
			eb.toggle_mode = true
			eb.button_group = group
			eb.add_theme_stylebox_override("pressed", CtTheme.box(CtTheme.fg(0.14), 10))
			eb.add_theme_stylebox_override("hover_pressed", CtTheme.box(CtTheme.fg(0.14), 10))
			eb.add_theme_color_override("icon_pressed_color", CtTheme.ACCENT)
		extra_btns[key] = eb
		h.add_child(eb)
		h.move_child(eb, at)
		at += 1
	anim_btn = _icon_btn("film", func(): canvas.set_anim(not canvas.anim))
	tools_box.add_child(anim_btn)
	layers_btn = _icon_btn("layers", func(): _toggle_layers())
	tools_box.add_child(layers_btn)
	h.add_child(tools_box)
	color_btn = Button.new()
	color_btn.custom_minimum_size = Vector2(34, 34)
	color_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	color_btn.pressed.connect(func(): _color_popup())
	h.add_child(color_btn)
	_set_color(Color.BLACK)
	var m2 := Control.new()
	m2.custom_minimum_size.x = 8
	h.add_child(m2)

	_floating = bool(CtSettings.g("ui_float"))
	if _floating:
		h.remove_child(home_btn)
		home_btn.z_index = 60
		editor.add_child(home_btn)
		bar_col.remove_child(h)
		bar.visible = false
		_build_fab(h)
	else:
		_build_pills(bar, h, [m, m2, title, sp])

	side_panel = CtSideBar.new()
	editor.add_child(side_panel)
	size_slider = CtVSlider.new()
	size_slider.value = 0.12
	size_slider.text_fn = func(v: float): return CtI18n.t("Ukuran") + " %d" % int(_size_from(v))
	size_slider.value_changed.connect(func(v: float):
		canvas.brush_size = _size_from(v)
		canvas.show_size_preview())
	var mod := Button.new()
	mod.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		mod.add_theme_stylebox_override(st, CtTheme.box(CtTheme.fg(0.0), 6, CtTheme.fg(0.55 if st == "normal" else 0.9), 2))
	mod.pressed.connect(func():
		canvas.eyedrop = true
		_toast("Ketuk kanvas untuk mengambil warna"))
	op_slider = CtVSlider.new()
	op_slider.value = 1.0
	op_slider.text_fn = func(v: float): return CtI18n.t("Opasitas") + " %d%%" % int(v * 100.0)
	op_slider.value_changed.connect(func(v: float): canvas.brush_opacity = maxf(0.02, v))
	undo_btn = _icon_btn("undo", func(): canvas.undo())
	redo_btn = _icon_btn("redo", func(): canvas.redo())
	for bt in [undo_btn, redo_btn]:
		bt.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bt.add_theme_color_override("icon_disabled_color", CtTheme.fg(0.22))
	side_panel.setup(size_slider, op_slider, mod, undo_btn, redo_btn)
	side_panel.pick_box.visible = not bool(CtSettings.g("ui_float"))
	side_panel.minimum_size_changed.connect(func(): _fit_side.call_deferred())
	editor.resized.connect(func(): _fit_side.call_deferred())
	_build_toolbar()
	_build_dock()
	if not resized.is_connected(_fit_side):
		resized.connect(_fit_side)
	_fit_side.call_deferred()
	canvas.brush_size = _size_from(0.12)
	CtTrial.start()
	_apply_brush(String(CtSettings.g("brush_id")))
	var trial_tm := Timer.new()
	trial_tm.wait_time = 20.0
	trial_tm.autostart = true
	trial_tm.timeout.connect(func():
		if not canvas.brush.is_empty() and bool(canvas.brush.get("lock", false)) and not CtTrial.allowed():
			_apply_brush("")
			_toast("Brushpack Premium sudah berakhir"))
	add_child(trial_tm)

	layer_panel = LayerPanel.new()
	editor.add_child(layer_panel)
	layer_panel.color_picked.connect(_set_color)
	editor.resized.connect(_place_panel)
	if not get_tree().node_added.is_connected(CtAnim.hook):
		get_tree().node_added.connect(CtAnim.hook)
	for b in find_children("*", "BaseButton", true, false):
		CtAnim.hook(b)
	for c in [editor, side_panel, dock]:
		CtAnim.fade_on_show(c)
	_build_edit_overlays()

	anim_bar = AnimBar.new()
	anim_bar.owner_main = self
	anim_bar.anchor_top = 1.0
	anim_bar.anchor_bottom = 1.0
	anim_bar.anchor_right = 1.0
	anim_bar.offset_top = -AnimBar.HEIGHT
	editor.add_child(anim_bar)
	anim_bar.setup(canvas)
	CtAnim.fade_on_show(anim_bar)
	anim_bar.visible = false
	_apply_ui_visibility()
	anim_bar.export_requested.connect(_export_frames)

	info = Label.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.modulate.a = 0.0
	info.anchor_left = 1.0
	info.anchor_right = 1.0
	info.offset_left = -12
	info.offset_right = -12
	info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info.add_theme_stylebox_override("normal", _pill_box())
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.offset_top = -40
	info.offset_bottom = -10
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", CtTheme.fg(0.4))
	editor.add_child(info)
	toast = Label.new()
	toast.visible = false
	toast.add_theme_stylebox_override("normal", CtTheme.box(Color(0.1, 0.1, 0.11, 0.95), 18))
	editor.add_child(toast)

	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.use_native_dialog = true
	file_dialog.use_native_dialog = true
	file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Gambar"])
	file_dialog.file_selected.connect(func(p: String): CtImportLayer.open(self, p))
	editor.add_child(file_dialog)


func _build_dock() -> void:
	dock = PanelContainer.new()
	dock.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.PANEL, 26))
	dock_col = VBoxContainer.new()
	dock_col.add_theme_constant_override("separation", 2)
	dock.add_child(CtDialog._pad(dock_col, 8, 4, 8, 6))
	dock_grip = Control.new()
	dock_grip.custom_minimum_size = Vector2(60, 18)
	dock_grip.mouse_filter = Control.MOUSE_FILTER_STOP
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.35), 3))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_grip.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	bar.custom_minimum_size = Vector2(38, 6)
	bar.size = Vector2(38, 6)
	bar.position = Vector2(11, 6)
	dock_grip.gui_input.connect(_dock_input)
	dock_col.add_child(dock_grip)
	dock.visible = false
	editor.add_child(dock)
	toolbar.dock_rect = func(): return dock.get_rect() if dock != null and dock.visible else Rect2()


func _dock_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_dock_drag = true
			_dock_off = editor.get_local_mouse_position() - dock.position
		elif _dock_drag:
			_dock_drag = false
			CtSettings.set_v("pos_dock", [])
			var ed := editor.size
			var s := dock.size
			CtSettings.set_v("dock_x", clampf(dock.position.x / maxf(1.0, ed.x - s.x), 0.0, 1.0))
			CtSettings.set_v("dock_y", clampf((dock.position.y - bar_h) / maxf(1.0, ed.y - bar_h - s.y), 0.0, 1.0))
			toolbar.relayout()
		dock_grip.accept_event()
	elif e is InputEventMouseMotion and _dock_drag:
		var ed := editor.size
		var p := editor.get_local_mouse_position() - _dock_off
		dock.position = Vector2(clampf(p.x, 0.0, maxf(0.0, ed.x - dock.size.x)), clampf(p.y, bar_h, maxf(bar_h, ed.y - dock.size.y)))
		dock_grip.accept_event()


func _place_dock() -> void:
	if dock == null or tools_box == null or not is_instance_valid(dock) or not is_instance_valid(header):
		return
	var lay := clampi(int(CtSettings.g("tools_layout")), 0, 4)
	var two_rows := lay == 0 and _narrow and not _floating
	row2.visible = two_rows
	bar_h = 0.0 if _floating else (106.0 if two_rows else 60.0)
	canvas.offset_top = bar_h
	(row2.get_parent().get_parent() as Control).custom_minimum_size.y = bar_h
	_fit_side()
	var want: Node = (row2 if two_rows else header) if lay == 0 else dock_col
	if tools_box.get_parent() != want:
		if tools_box.get_parent() != null:
			tools_box.get_parent().remove_child(tools_box)
		want.add_child(tools_box)
		if lay == 0 and not two_rows:
			header.move_child(tools_box, color_btn.get_index())
		elif lay != 0:
			dock_col.move_child(tools_box, dock_col.get_child_count() - 1)
	tools_box.vertical = lay == 2 or lay == 3
	dock.visible = lay != 0
	dock_grip.visible = lay == 4
	if lay == 0:
		_place_panel()
		toolbar.relayout()
		return
	await get_tree().process_frame
	if not is_instance_valid(dock):
		return
	dock.reset_size()
	var s := dock.get_combined_minimum_size()
	dock.size = s
	var ed := editor.size
	var bottom_pad := _bottom_stack()
	var mid_y := bar_h + maxf(0.0, (ed.y - bar_h - bottom_pad - s.y) * 0.5)
	match lay:
		1:
			dock.position = Vector2((ed.x - s.x) * 0.5, ed.y - s.y - 14.0 - bottom_pad)
		2:
			dock.position = Vector2(ed.x - s.x - 10.0 - (side_panel.size.x if _side_at(CtSideBar.Pos.RIGHT) else 0.0), mid_y)
		3:
			dock.position = Vector2((side_panel.size.x if _side_at(CtSideBar.Pos.LEFT) else 0.0) + 10.0, mid_y)
		_:
			dock.position = Vector2(float(CtSettings.g("dock_x")) * maxf(0.0, ed.x - s.x), bar_h + float(CtSettings.g("dock_y")) * maxf(0.0, ed.y - bar_h - s.y))
	_fit_side()
	_place_panel()
	_custom_pos("dock", dock)
	toolbar.relayout()


var _size_mem := {}
var _size_key := "draw"


func _swap_tool_size() -> void:
	if size_slider == null:
		return
	var k := "erase" if canvas.tool == DrawCanvas.Tool.ERASER else "draw"
	if k == _size_key:
		return
	_size_mem[_size_key] = size_slider.value
	_size_key = k
	if _size_mem.has(k):
		size_slider.value = float(_size_mem[k])
	canvas.brush_size = _size_from(size_slider.value)


func _sync_tool_btns() -> void:
	_swap_tool_size()
	var order := [DrawCanvas.Tool.BRUSH, DrawCanvas.Tool.ERASER, DrawCanvas.Tool.SELECT, DrawCanvas.Tool.TRANSFORM]
	for i in tool_btns.size():
		tool_btns[i].set_pressed_no_signal(int(order[i]) == int(canvas.tool))
	if bucket_btn != null:
		bucket_btn.set_pressed_no_signal(int(canvas.tool) == int(DrawCanvas.Tool.BUCKET))
	if extra_btns.has("smudge"):
		(extra_btns["smudge"] as Button).set_pressed_no_signal(int(canvas.tool) == int(DrawCanvas.Tool.SMUDGE))
		(extra_btns["blur"] as Button).set_pressed_no_signal(int(canvas.tool) == int(DrawCanvas.Tool.BLUR))


func _apply_ui_visibility() -> void:
	if bucket_btn == null:
		return
	_sync_edit_mode()
	if CtSettings.g("pos_side") is Array and (CtSettings.g("pos_side") as Array).is_empty() and side_panel != null:
		_fit_side.call_deferred()
	if dock != null and CtSettings.g("pos_dock") is Array and (CtSettings.g("pos_dock") as Array).is_empty():
		_place_dock.call_deferred()
	_place_panel.call_deferred()
	bucket_btn.visible = bool(CtSettings.g("ui_bucket"))
	tool_btns[0].visible = bool(CtSettings.g("ui_brush"))
	tool_btns[1].visible = bool(CtSettings.g("ui_erase"))
	for k in extra_btns:
		(extra_btns[k] as Button).visible = bool(CtSettings.g("ui_" + String(k)))
	tool_btns[2].visible = bool(CtSettings.g("ui_select"))
	tool_btns[3].visible = bool(CtSettings.g("ui_transform"))
	anim_btn.visible = bool(CtSettings.g("ui_anim"))
	layers_btn.visible = bool(CtSettings.g("ui_layers"))
	if not layers_btn.visible and layer_panel != null:
		layer_panel.visible = false
	side_panel.visible = bool(CtSettings.g("ui_side"))
	_place_dock.call_deferred()


func _run_action(a: String) -> void:
	if not editor.visible:
		return
	match a:
		"undo":
			canvas.undo()
		"redo":
			canvas.redo()
		"size_down":
			size_slider.value = maxf(0.0, size_slider.value - 0.02)
			canvas.brush_size = _size_from(size_slider.value)
			canvas.show_size_preview()
		"size_up":
			size_slider.value = minf(1.0, size_slider.value + 0.02)
			canvas.brush_size = _size_from(size_slider.value)
			canvas.show_size_preview()
		"tool_brush":
			canvas.tool = DrawCanvas.Tool.BRUSH
		"tool_eraser":
			canvas.tool = DrawCanvas.Tool.ERASER
		"tool_select":
			canvas.tool = DrawCanvas.Tool.SELECT
		"tool_transform":
			canvas.tool = DrawCanvas.Tool.TRANSFORM
		"tool_bucket":
			canvas.tool = DrawCanvas.Tool.BUCKET
		"toggle_layers":
			if layers_btn.visible:
				_toggle_layers()
		"save":
			_save_doc()
			_toast("Tersimpan di galeri")
		"fit":
			canvas._user_view = false
			canvas.fit_view()
		"zoom_in":
			canvas.zoom_at(canvas.size * 0.5, 1.2)
		"zoom_out":
			canvas.zoom_at(canvas.size * 0.5, 1.0 / 1.2)
		"tool_smudge":
			canvas.tool = DrawCanvas.Tool.SMUDGE
		"tool_hand":
			canvas.tool = DrawCanvas.Tool.HAND
		"tool_shape":
			canvas.tool = DrawCanvas.Tool.SHAPE
		"tool_text":
			canvas.tool = DrawCanvas.Tool.TEXT
		"op_down":
			op_slider.value = maxf(0.02, op_slider.value - 0.05)
			canvas.brush_opacity = op_slider.value
		"op_up":
			op_slider.value = minf(1.0, op_slider.value + 0.05)
			canvas.brush_opacity = op_slider.value
		"new_layer":
			canvas.add_layer()
		"flip_h":
			canvas.flip_canvas(true)
		"brush_panel":
			if tool_btns.size() > 0:
				_brush_popup(tool_btns[0])


func _anim_h() -> float:
	return AnimBar.HEIGHT if canvas.anim else 0.0


func _bottom_stack() -> float:
	var h := _anim_h()
	if _side_at(CtSideBar.Pos.BOTTOM) and (CtSettings.g("pos_side") as Array).is_empty():
		h += side_panel.size.y + 8.0
	return h


func _side_at(p: int) -> bool:
	return side_panel != null and side_panel.visible and CtSideBar.pos_setting() == p


func _fit_side() -> void:
	if side_panel == null or not is_instance_valid(side_panel):
		return
	var ed := editor.size
	if ed.x <= 0.0 or ed.y <= 0.0:
		ed = size
	var avail := Vector2(ed.x, ed.y - bar_h - _anim_h() - 16.0)
	side_panel.arrange(avail)
	side_panel.set_anchors_preset(Control.PRESET_TOP_LEFT, true)
	var s := side_panel.get_combined_minimum_size()
	side_panel.size = s
	var y := bar_h + 8.0 + maxf(0.0, (avail.y - s.y) * 0.5)
	match CtSideBar.pos_setting():
		CtSideBar.Pos.LEFT:
			side_panel.position = Vector2(0.0, y)
		CtSideBar.Pos.RIGHT:
			side_panel.position = Vector2(ed.x - s.x, y)
		_:
			side_panel.position = Vector2(floorf((ed.x - s.x) * 0.5), ed.y - _anim_h() - s.y - 8.0)
	_custom_pos("side", side_panel)
	var bs := _bottom_stack()
	var lift := bs
	if dock != null and dock.visible and int(CtSettings.g("tools_layout")) == 1:
		lift += dock.size.y + 14.0
	info.offset_top = -40.0 - lift
	info.offset_bottom = -10.0 - lift
	var ix := -12.0 - (s.x if _side_at(CtSideBar.Pos.RIGHT) else 0.0)
	info.offset_left = ix
	info.offset_right = ix
	if toolbar != null:
		toolbar.bottom_pad = bs
		toolbar.side_right = s.x if _side_at(CtSideBar.Pos.RIGHT) else 0.0


func _size_from(v: float) -> float:
	if not canvas.brush.is_empty() and canvas.brush.has("max_px"):
		return maxf(1.0, lerpf(float(canvas.brush["min_px"]), float(canvas.brush["max_px"]), v))
	return 1.0 + 199.0 * v * v


func _icon_btn(icon_name: String, cb: Callable) -> Button:
	var b := Button.new()
	b.icon = CtTheme.icon(icon_name)
	b.add_theme_constant_override("icon_max_width", 24)
	b.custom_minimum_size = Vector2(44, 38)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.expand_icon = false
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	CtTheme.center_icon_btn(b)
	return b


func _place_panel() -> void:
	if layer_panel == null:
		return
	var pv := size
	var par := layer_panel.get_parent() as Control
	if par != null and par.size.x > 0.0 and par.size.y > 0.0:
		pv = par.size
	var w := minf(300.0, maxf(180.0, pv.x - 16.0))
	var shift := 0.0
	if dock != null and dock.visible and int(CtSettings.g("tools_layout")) == 2:
		shift = dock.size.x + 10.0
	if _side_at(CtSideBar.Pos.RIGHT):
		shift += side_panel.size.x + 4.0
	if pv.x - w - 8 - shift < 8.0:
		shift = 0.0
	var x := clampf(pv.x - w - 8 - shift, 4.0, maxf(4.0, pv.x - w - 4.0))
	var top := minf(bar_h + 8.0, pv.y * 0.3)
	var avail := pv.y - top - maxf(48.0, _bottom_stack() + 8.0 if canvas != null else 0.0)
	var h := clampf(avail, minf(120.0, avail), 760.0)
	layer_panel.fit_wheel(h)
	layer_panel.custom_minimum_size = Vector2.ZERO
	layer_panel.position = Vector2(x, top)
	layer_panel.size = Vector2(w, h)
	_custom_pos("layers", layer_panel)


var _panel_tw: Tween


func _toggle_layers() -> void:
	_place_panel()
	var show := not layer_panel.visible
	var x := layer_panel.position.x
	var off := get_viewport_rect().size.x
	if _panel_tw != null and _panel_tw.is_valid():
		_panel_tw.kill()
	if show:
		_panel_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		layer_panel.wheel.set_color(canvas.color)
		layer_panel.position.x = off
		layer_panel.visible = true
		_panel_tw.tween_property(layer_panel, "position:x", x, 0.25)
	else:
		layer_panel.visible = false
	layers_btn.add_theme_color_override("icon_normal_color", CtTheme.ACCENT if layer_panel.visible else CtTheme.INK)


func _set_color(c: Color) -> void:
	canvas.color = c
	if layer_panel != null and is_instance_valid(layer_panel) and layer_panel.wheel != null:
		layer_panel.wheel.set_color(c)
	for s in ["normal", "hover", "pressed"]:
		color_btn.add_theme_stylebox_override(s, CtTheme.box(c, 17, CtTheme.fg(0.8), 2))


func _apply_brush(id: String) -> void:
	canvas.brush = CtBrushes.by_id(id)
	if canvas.brush.is_empty():
		id = ""
	canvas._stamp_key = ""
	canvas._stamp_cache.clear()
	if size_slider != null and canvas.brush.has("max_px"):
		size_slider.value = float(canvas.brush["paint_size"])
		op_slider.value = float(canvas.brush["paint_op"])
		canvas.brush_opacity = maxf(0.02, op_slider.value)
	if size_slider != null:
		canvas.brush_size = _size_from(size_slider.value)
	CtSettings.set_v("brush_id", id)


var _def_thumb: ImageTexture


func _default_thumb() -> ImageTexture:
	if _def_thumb != null:
		return _def_thumb
	var w := 300
	var hh := 64
	var img := Image.create(w, hh, false, Image.FORMAT_RGBA8)
	for x in range(10, w - 10):
		var t := float(x - 10) / float(w - 20)
		var cy := hh * 0.5 + sin(t * TAU) * 9.0
		var th := 1.0 + 7.0 * sin(t * PI)
		for y in range(maxi(0, int(cy - th - 1)), mini(hh, int(cy + th + 2))):
			var a := clampf(th + 0.5 - absf(float(y) - cy), 0.0, 1.0)
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	_def_thumb = ImageTexture.create_from_image(img)
	return _def_thumb


func _brush_popup(_anchor: Control) -> void:
	if layer_panel != null and layer_panel.visible:
		_toggle_layers()
	var vp := get_viewport_rect().size
	var p := CtPopup.new()
	var pb := CtTheme.box(Color(CtTheme.PANEL.r, CtTheme.PANEL.g, CtTheme.PANEL.b, 0.94), 26, Color(CtTheme.ACCENT.r, CtTheme.ACCENT.g, CtTheme.ACCENT.b, 0.55), 2)
	pb.content_margin_left = 14
	pb.content_margin_right = 14
	pb.content_margin_top = 14
	pb.content_margin_bottom = 12
	pb.shadow_color = Color(0, 0, 0, 0.35)
	pb.shadow_size = 16
	p.add_theme_stylebox_override("panel", pb)
	var w := clampf(vp.x * 0.42, 230.0, 310.0)
	var ph := maxf(260.0, vp.y - bar_h * 2.0 - 24.0)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(w, ph - 26.0)
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var all: Array = [{"id": "", "name": "Round (Default)", "set": "Dasar"}]
	all.append_array(CtBrushes.list())

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var hs := Control.new()
	hs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hs)
	var add_b := _icon_btn("add", func(): SettingsDialog.open(self, canvas, 3))
	if add_b.icon == null:
		add_b.icon = null
		add_b.text = "+"
	var find_b := _icon_btn("search", func(): pass)
	if find_b.icon == null:
		find_b.text = "⌕"
	for hb in [add_b, find_b]:
		hb.custom_minimum_size = Vector2(40, 36)
		head.add_child(hb)
	v.add_child(head)
	var search := LineEdit.new()
	search.placeholder_text = "Cari kuas"
	search.clear_button_enabled = true
	search.visible = false
	v.add_child(search)
	find_b.pressed.connect(func():
		search.visible = not search.visible
		if search.visible:
			search.grab_focus()
		else:
			search.text = ""
			search.text_changed.emit(""))

	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	v.add_child(body)
	var rail_sc := ScrollContainer.new()
	rail_sc.custom_minimum_size = Vector2(0, 40)
	rail_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var rail := HBoxContainer.new()
	rail.add_theme_constant_override("separation", 8)
	rail_sc.add_child(rail)
	body.add_child(rail_sc)
	var list_sc := ScrollContainer.new()
	list_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CtUi.scroller(list_sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	list_sc.add_child(col)
	body.add_child(list_sc)

	var atur := ScrollContainer.new()
	atur.size_flags_vertical = Control.SIZE_EXPAND_FILL
	atur.visible = false
	CtUi.scroller(atur)
	var ag := VBoxContainer.new()
	ag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atur.add_child(ag)
	v.add_child(atur)
	var g := CtUi.group(ag)
	CtUi.slider_row(g, "Ketebalan", 0.0, 1.0, 0.005, size_slider.value, func(x: float): return "%.1f px" % _size_from(x), func(x: float):
		size_slider.value = x
		canvas.brush_size = _size_from(x))
	CtUi.slider_row(g, "Opasitas", 0.02, 1.0, 0.01, op_slider.value, func(x: float): return "%d%%" % int(x * 100.0), func(x: float):
		op_slider.value = x
		canvas.brush_opacity = maxf(0.02, x))
	CtUi.slider_row(g, "Jarak", 0.2, 4.0, 0.05, canvas.brush_jarak, func(x: float): return "%d%%" % int(x * 100.0), func(x: float): canvas.brush_jarak = x)
	CtUi.slider_row(g, "Opacity awal", 0.0, 1.0, 0.01, canvas.brush_op_start, func(x: float): return "%d%%" % int(x * 100.0), func(x: float): canvas.brush_op_start = x)
	CtUi.slider_row(g, "Opacity akhir", 0.0, 1.0, 0.01, canvas.brush_op_end, func(x: float): return "%d%%" % int(x * 100.0), func(x: float): canvas.brush_op_end = x)

	var st := {"cat": "Semua", "limit": 20}
	var cats: Array = ["Semua", "Dasar"] + CtBrushes.sets()
	var rail_btns := {}
	var rail_lbs := {}
	var fill: Callable
	fill = func():
		for k in rail_btns:
			var on: bool = k == st["cat"]
			(rail_btns[k] as PanelContainer).add_theme_stylebox_override("panel", CtTheme.box(CtTheme.ACCENT if on else CtTheme.fg(0.08), 20, CtTheme.fg(0.0 if on else 0.12), 1))
			(rail_lbs[k] as Label).add_theme_color_override("font_color", CtTheme.SHEET if on else CtTheme.TXT)
		for c in col.get_children():
			col.remove_child(c)
			c.queue_free()
		if not st.get("keep_scroll", false):
			list_sc.scroll_vertical = 0
		var q := search.text.strip_edges().to_lower()
		var sel_id := String(CtSettings.g("brush_id"))
		var shown := 0
		for r in all:
			if st["cat"] != "Semua" and String(r.get("set", "")) != st["cat"]:
				continue
			if q != "" and not String(r["name"]).to_lower().contains(q):
				continue
			shown += 1
			if shown > int(st["limit"]):
				var more := PanelContainer.new()
				more.custom_minimum_size.y = 44
				more.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.08), 16))
				var ml := CtDialog.label("Muat lebih banyak", 14, CtTheme.ACCENT, true, true)
				ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
				more.add_child(ml)
				CtUi.tap(more, func():
					st["limit"] = int(st["limit"]) + 30
					var keep := list_sc.scroll_vertical
					st["fill"].call()
					list_sc.scroll_vertical = keep)
				col.add_child(more)
				break
			var rid: String = r["id"]
			var on_sel := rid == sel_id
			var pc := PanelContainer.new()
			pc.custom_minimum_size.y = 92
			var cs := CtTheme.box(Color(CtTheme.ACCENT.r, CtTheme.ACCENT.g, CtTheme.ACCENT.b, 0.14) if on_sel else CtTheme.fg(0.07), 18, CtTheme.ACCENT if on_sel else CtTheme.fg(0.10), 2 if on_sel else 1)
			pc.add_theme_stylebox_override("panel", cs)
			var vb := VBoxContainer.new()
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_theme_constant_override("separation", 2)
			var th := TextureRect.new()
			th.custom_minimum_size = Vector2(0, 52)
			th.size_flags_vertical = Control.SIZE_EXPAND_FILL
			th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			th.mouse_filter = Control.MOUSE_FILTER_IGNORE
			th.texture = _default_thumb() if rid == "" else CtBrushes.thumb(r)
			th.modulate = CtTheme.TXT
			vb.add_child(th)
			var is_lock := CtBrushes.locked(r)
			var l := CtDialog.label(("🔒 " if is_lock else "") + String(r["name"]), 15, CtTheme.TXT, true, true)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.custom_minimum_size.y = 22
			vb.add_child(l)
			pc.add_child(CtDialog._pad(vb, 10, 8, 10, 8))
			CtUi.tap(pc, func():
				if is_lock:
					CtDialog.confirm(self, "Fitur Premium", "Trial 7 hari brush Premium sudah habis. Buka halaman Premium sekarang?", "Buka Premium", func(): CtPremium.open(self))
					return
				_apply_brush(rid)
				st["keep_scroll"] = true
				st["fill"].call())
			col.add_child(pc)
		if shown == 0:
			col.add_child(CtDialog.label("Tidak ada kuas", 14, CtUi.DIM, false, true))
	st["fill"] = fill
	for cn in cats:
		var chip := PanelContainer.new()
		var lb := CtDialog.label(cn, 14, CtTheme.TXT, true, false)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.autowrap_mode = TextServer.AUTOWRAP_OFF
		chip.add_child(CtDialog._pad(lb, 16, 7, 16, 7))
		var name_s: String = cn
		CtUi.tap(chip, func():
			st["cat"] = name_s
			st["limit"] = 20
			st["keep_scroll"] = false
			fill.call())
		rail_btns[cn] = chip
		rail_lbs[cn] = lb
		rail.add_child(chip)
	search.text_changed.connect(func(_t: String):
		st["keep_scroll"] = false
		fill.call())
	fill.call()

	var tabs := PanelContainer.new()
	tabs.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.06), 18, CtTheme.fg(0.12), 1))
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 4)
	tabs.add_child(CtDialog._pad(trow, 4, 4, 4, 4))
	var tab_pcs: Array = []
	var tab_lbs: Array = []
	var set_tab := func(i: int):
		body.visible = i == 0
		atur.visible = i == 1
		for k in 2:
			var on := k == i
			(tab_pcs[k] as PanelContainer).add_theme_stylebox_override("panel", CtTheme.box(Color(CtTheme.ACCENT.r, CtTheme.ACCENT.g, CtTheme.ACCENT.b, 0.35) if on else Color(0, 0, 0, 0), 14, CtTheme.ACCENT if on else Color(0, 0, 0, 0), 1))
			(tab_lbs[k] as Label).add_theme_color_override("font_color", CtTheme.TXT if on else CtTheme.INK_DIM)
	var ti := 0
	for tn in ["Kuas", "Atur"]:
		var tp := PanelContainer.new()
		tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tl := CtDialog.label(tn, 16, CtTheme.TXT, true, true)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tp.add_child(CtDialog._pad(tl, 8, 8, 8, 8))
		var idx := ti
		CtUi.tap(tp, func(): set_tab.call(idx))
		tab_pcs.append(tp)
		tab_lbs.append(tl)
		trow.add_child(tp)
		ti += 1
	set_tab.call(0)
	v.add_child(tabs)

	add_child(p)
	p.popup_hide.connect(p.queue_free)
	p.slide = true
	p.anchor_rect = Rect2(Vector2(vp.x, bar_h), Vector2.ZERO)
	p.popup(Rect2i(Vector2i(0, 0), Vector2i(0, 0)))


func _use_tool(id: String) -> void:
	match id:
		"transform":
			canvas.tool = DrawCanvas.Tool.TRANSFORM
		"select", "wand", "lasso":
			canvas.tool = DrawCanvas.Tool.SELECT
			if id == "wand":
				canvas.sel.mode = 0 as CtSelection.Mode
			elif id == "lasso":
				canvas.sel.mode = 1 as CtSelection.Mode
			toolbar._rebuild()
		"brush":
			canvas.tool = DrawCanvas.Tool.BRUSH
		"erase":
			canvas.tool = DrawCanvas.Tool.ERASER
		"bucket":
			canvas.tool = DrawCanvas.Tool.BUCKET
		"flip_h":
			canvas.flip_canvas(true)
		"flip_v":
			canvas.flip_canvas(false)
		"smudge":
			canvas.tool = DrawCanvas.Tool.SMUDGE
			if extra_btns.has("smudge") and not (extra_btns["smudge"] as Button).visible:
				CtRetouchUi.open(self, true, tools_btn)
		"blur":
			canvas.tool = DrawCanvas.Tool.BLUR
			if extra_btns.has("blur") and not (extra_btns["blur"] as Button).visible:
				CtRetouchUi.open(self, false, tools_btn)
		"gradient":
			canvas.tool = DrawCanvas.Tool.GRADIENT
			CtShapes.open_options(self, "grad")
		"shape":
			canvas.tool = DrawCanvas.Tool.SHAPE
			CtShapes.open_options(self, "shape")
		"liquify":
			canvas.tool = DrawCanvas.Tool.LIQUIFY
			CtLiquify.open_options(self)
		"guide":
			var gm := (canvas.guide_mode + 1) % 5
			canvas.set_guide_mode(gm)
			_toast(["Pemandu mati", "Pemandu: isometrik", "Pemandu: perspektif 1 titik", "Pemandu: perspektif 2 titik (geser titik hilang)", "Pemandu: perspektif 3 titik (geser titik hilang)"][gm])
		"pen":
			canvas.tool = DrawCanvas.Tool.PEN
			_toast("Pen: ketuk = titik, seret = kurva. Tekan titik hijau untuk menutup.")
		"text":
			canvas.tool = DrawCanvas.Tool.TEXT
			CtShapes.open_options(self, "text")
		"eyedrop":
			canvas.eyedrop = true
			_toast("Ketuk kanvas untuk mengambil warna")
		"filter":
			CtFilterUi.open(editor, canvas, _toast)
	_sync_tool_btns()


func _tools_popup(anchor: Control) -> void:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(26))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(330, minf(520.0, size.y - 90.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	p.add_child(sc)
	var defs := [
		["transform", "Transform", "transform"], ["wand", "Tongkat Ajaib", "selection"], ["lasso", "Lasso", "selection"],
		["filter", "Filter", "filter"], ["brush", "Kuas", "brush"], ["erase", "Penghapus", "erase"],
		["smudge", "Smudge", "smudge"], ["blur", "Blur", "blur"], ["bucket", "Bucket", "colorfill"],
		["flip_h", "Flip Horizontal", "fliphorizontal"], ["flip_v", "Flip Vertical", "flipvertical"],
		["eyedrop", "Pipet", "eyedropper"], ["select", "Seleksi", "selection"], ["anim", "Animasi", "film"],
		["gradient", "Gradient", "studiocolor"], ["shape", "Shape", "selection"], ["text", "Teks", "swipe-duplicate"], ["liquify", "Liquify", "smudge"], ["pen", "Pen / Bezier", "brush"], ["guide", "Pemandu", "studiocolor"]]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for d in defs:
		var id: String = d[0]
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(100, 76)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.07), 14))
		var c := VBoxContainer.new()
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := TextureRect.new()
		ic.texture = CtTheme.icon(d[2])
		ic.custom_minimum_size = Vector2(28, 28)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.modulate = CtTheme.INK
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ic)
		var lb := CtDialog.label(d[1], 12, CtTheme.TXT, false, true)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(lb)
		pc.add_child(c)
		CtUi.tap(pc, func():
			p.close()
			if id == "anim":
				canvas.set_anim(not canvas.anim)
			else:
				_use_tool(id))
		grid.add_child(pc)
	v.add_child(grid)
	CtUi.header(v, "Tampil di toolbar")
	var g := CtUi.group(v)
	for r in [["Kuas", "ui_brush"], ["Penghapus", "ui_erase"], ["Seleksi", "ui_select"], ["Transform", "ui_transform"], ["Bucket", "ui_bucket"],
			["Pipet", "ui_eyedrop"], ["Smudge", "ui_smudge"], ["Blur", "ui_blur"], ["Filter", "ui_filter"], ["Animasi", "ui_anim"], ["Lapisan", "ui_layers"]]:
		var key: String = r[1]
		CtUi.switch_row(g, r[0], bool(CtSettings.g(key)), func(on: bool):
			CtSettings.set_v(key, on)
			_apply_ui_visibility())
	add_child(p)
	p.popup_hide.connect(p.queue_free)
	var rr := anchor.get_global_rect()
	p.slide = true
	p.anchor_rect = rr
	p.popup(Rect2i(Vector2i(maxi(8, int(rr.position.x) - 140), int(rr.end.y) + 8), Vector2i(0, 0)))


func _color_popup() -> void:
	var p := CtPopup.new()
	var panel := CtColorPanel.new()
	panel.disc_px = clampf(size.y - 420.0, 190.0, 300.0)
	panel.setup(canvas.color)
	panel.color_changed.connect(_set_color)
	p.add_child(CtDialog._pad(panel, 6, 4, 6, 4))
	add_child(p)
	p.popup_hide.connect(func():
		panel.commit()
		p.queue_free())
	var r := color_btn.get_global_rect()
	p.slide = true
	p.anchor_rect = r
	p.popup(Rect2i(Vector2i(int(r.end.x) - 350, int(r.end.y) + 6), Vector2i(0, 0)))


var reference: CtReference


func _toggle_reference() -> void:
	if reference != null and is_instance_valid(reference):
		reference.queue_free()
		reference = null
	else:
		reference = CtReference.open(editor, canvas)


func _actions_menu() -> void:
	CtActions.open(self)


func _actions_menu_old() -> void:
	var items: Array = [
		{"header": "Berkas"},
		{"label": "Impor gambar / .retsu", "icon": "tabimport", "cb": func():
			if OS.get_name() == "Android":
				var Media = load("res://scripts/ui/ct_media.gd")
				Media.open(self, Media.IMG, func(p: String): CtImportLayer.open(self, p), func(): file_dialog.popup_centered(Vector2i(800, 500)))
			else:
				file_dialog.popup_centered(Vector2i(800, 500))},
		{"label": "Simpan karya", "icon": "saveload", "cb": func():
			_save_doc()
			_toast("Tersimpan di galeri")},
		{"header": "Ekspor"},
		{"label": "Gambar PNG", "icon": "menushare", "cb": func(): _export("png")},
		{"label": "Gambar JPG", "icon": "menushare", "cb": func(): _export("jpg")},
		{"label": "Photoshop PSD", "icon": "menushare", "cb": func(): _export("psd")},
		{"label": "Project .retsu", "icon": "menushare", "cb": func(): _export_retsu()},
		{"label": "Semua frame (PNG)", "icon": "tabvideo", "disabled": not canvas.anim, "cb": func(): _export_frames()},
		{"header": "Time-lapse"},
		{"label": "Putar", "icon": "play", "cb": func(): timelapse.open_replay(self)},
		{"label": "Export video", "icon": "tabvideo", "cb": func(): _export_timelapse()},
		{"label": "Pengaturan", "icon": "settings", "cb": func(): timelapse.open_settings(self)},
		{"header": "Kanvas"},
		{"label": "Mode animasi", "icon": "film", "checked": canvas.anim, "cb": func(): canvas.set_anim(not canvas.anim)},
		{"label": "Pas ke layar", "icon": "fullscreen", "cb": func():
			canvas._user_view = false
			canvas.fit_view()},
		{"label": "Reset rotasi", "cb": func(): canvas.reset_rotation()},
		{"label": "Zoom 100%", "cb": func(): canvas.zoom_at(canvas.size * 0.5, 1.0 / canvas.zoom)},
		{"header": "Lainnya"},
		{"label": "Pengaturan", "icon": "settings", "cb": func(): SettingsDialog.open(self, canvas, 0)},
		{"label": "Tentang", "icon": "infolayers", "cb": func(): SettingsDialog.open(self, canvas, SettingsDialog.TAB_ABOUT)},
		null,
		{"label": "Kosongkan kanvas", "danger": true, "cb": func(): _confirm_new()},
	]
	CtMenu.show(self, items, Vector2i(8, 48), 260)


func _confirm_new() -> void:
	CtDialog.confirm(self, "Kosongkan kanvas?", "Gambar saat ini akan hilang.", "Kosongkan", func(): canvas.new_document(canvas.doc_size, canvas.anim), true)


func _export_frames() -> void:
	CtIO.resolve_dir(self, func(d: String):
		if d == "":
			_toast("Ekspor dibatalkan.")
			return
		_toast("Mengekspor frame...")
		_toast(await canvas.export_frames(d)))


func _export_timelapse() -> void:
	timelapse.open_dialog(self, func(fps: int, dur: int):
		if fps < 0:
			_toast("Belum ada cukup riwayat untuk time lapse. Gambar dulu.")
			return
		CtIO.resolve_dir(self, func(d: String):
			if d == "":
				_toast("Ekspor dibatalkan.")
				return
			_toast(await timelapse.export_to(d, cur_name, fps, dur))))


func _relayout_editor() -> void:
	var narrow := size.x < 820.0
	if narrow != _narrow:
		_narrow = narrow
		_place_dock()
	_apply_safe_area()


func _apply_safe_area() -> void:
	var l := 0.0
	var t := 0.0
	var r := 0.0
	var b := 0.0
	if OS.has_feature("mobile"):
		var win := DisplayServer.window_get_size()
		var sa := DisplayServer.get_display_safe_area()
		if sa.size.x > 0 and sa.size.y > 0:
			var f := maxf(0.01, get_tree().root.content_scale_factor)
			l = maxf(0.0, sa.position.x) / f
			t = maxf(0.0, sa.position.y) / f
			r = maxf(0.0, win.x - sa.end.x) / f
			b = maxf(0.0, win.y - sa.end.y) / f
	for n in [editor, gallery]:
		if n != null and is_instance_valid(n):
			var c := n as Control
			c.set_anchors_preset(Control.PRESET_FULL_RECT)
			c.offset_left = l
			c.offset_top = t
			c.offset_right = -r
			c.offset_bottom = -b


func _request_storage() -> void:
	if CtPaths.using_fallback():
		get_tree().on_request_permissions_result.connect(func(_p: String, _g: bool): _recheck_storage())
		get_tree().root.focus_entered.connect(_recheck_storage, CONNECT_ONE_SHOT)
		CtPaths.request_storage()


func _recheck_storage() -> void:
	if not CtPaths.using_fallback():
		return
	CtPaths.reset()
	if CtPaths.using_fallback():
		return
	CtPaths.copy_missing(CtPaths.fallback_dir(), CtPaths.root())
	CtSettings.reload()
	CtBrushes.reload_custom()
	if gallery != null and is_instance_valid(gallery):
		gallery.refresh()
		gallery.say("Data dipindah ke Documents/CreTsu")


var _exporting := false


func _export(fmt: String) -> void:
	if _exporting:
		return
	_exporting = true
	var busy := CtBusy.open(self, CtI18n.t("Menyiapkan %s...") % fmt.to_upper())
	await get_tree().process_frame
	await get_tree().process_frame
	var img := await canvas.render_image()
	var doc := canvas.serialize(true) if fmt == "psd" else {}
	_save_doc(true)
	CtBusy.close(busy)
	_exporting = false
	CtIO.export_flow(self, img, doc, cur_name, fmt, _toast, cur_id)


func _export_retsu() -> void:
	_save_doc()
	CtStore.flush()
	var bytes := FileAccess.get_file_as_bytes(CtPaths.project_file(cur_id))
	CtIO.deliver(self, bytes, cur_name, "retsu", _toast)


func _toast(t: String) -> void:
	toast.text = "  " + CtI18n.t(t) + "  "
	toast.visible = true
	toast.size = Vector2.ZERO
	await get_tree().process_frame
	var lift := _bottom_stack() if editor.visible else 0.0
	toast.move_to_front()
	toast.position = Vector2((size.x - toast.size.x) / 2.0, size.y - 70 - lift)
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = CtMotion.fade_in(toast)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func(): toast.visible = false)


func _refresh_history() -> void:
	undo_btn.disabled = not canvas.can_undo()
	redo_btn.disabled = not canvas.can_redo()


var _info_ms := 0
var _hud_f0 := 0
var _info_pending := false


func _refresh_info() -> void:
	var now := Time.get_ticks_msec()
	if now - _info_ms < 100:
		_info_pending = true
		return
	_info_ms = now
	_info_pending = false
	info.visible = CtSettings.g("show_info")
	if _doc_title != null and is_instance_valid(_doc_title):
		_doc_title.text = "%s\n%d × %d px" % [cur_name, canvas.doc_size.x, canvas.doc_size.y]
	var txt := "%d%%  ·  %d × %d px" % [int(canvas.zoom * 100.0), canvas.doc_size.x, canvas.doc_size.y]
	if txt != info.text:
		info.text = txt
		_flash_info()


var _info_tw: Tween


func _flash_info() -> void:
	_hide_info()
	info.modulate.a = 1.0
	_info_tw = create_tween()
	_info_tw.tween_interval(1.2)
	_info_tw.tween_property(info, "modulate:a", 0.0, 0.3)


func _hide_info() -> void:
	if _info_tw != null:
		_info_tw.kill()
	info.modulate.a = 0.0


var _key_act := ""
var _key_act_ms := 0


func _unhandled_key_input(event: InputEvent) -> void:
	if CtStudio.inst != null:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	if k.echo:
		get_viewport().set_input_as_handled()
		return
	if CtKeys.capture.is_valid():
		if CtKeys.is_modifier(k):
			return
		if k.keycode == KEY_ESCAPE:
			CtKeys.capture = Callable()
			return
		CtKeys.capture.call(CtKeys.label(k))
		get_viewport().set_input_as_handled()
		return
	var act := CtKeys.action_for(k)
	if act != "":
		var now := Time.get_ticks_msec()
		if act == _key_act and now - _key_act_ms < 150:
			get_viewport().set_input_as_handled()
			return
		_key_act = act
		_key_act_ms = now
		_run_action(act)
		get_viewport().set_input_as_handled()


var _ov := {}
var _edit_pill: Control


func _movable(key: String) -> Control:
	match key:
		"side":
			return side_panel
		"layers":
			return layer_panel
		"dock":
			return dock
		"fab":
			return fab_btn
		"home":
			return home_btn
	return null


func _custom_pos(key: String, c: Control) -> void:
	if c == null or not is_instance_valid(c) or not c.visible:
		return
	var a: Variant = CtSettings.g("pos_" + key)
	if not (a is Array) or (a as Array).size() != 2:
		return
	var ed := editor.size
	var sz := c.size
	c.set_anchors_preset(Control.PRESET_TOP_LEFT, true)
	var mx := maxf(0.0, ed.x - sz.x)
	var tl := 0.0 if key in ["fab", "home"] else bar_h
	var my := maxf(tl, ed.y - sz.y)
	c.position = Vector2(clampf(float(a[0]) * mx, 0.0, mx), clampf(tl + float(a[1]) * maxf(1.0, ed.y - tl - sz.y), tl, my))


func _build_edit_overlays() -> void:
	for key in ["side", "layers", "dock", "fab", "home"]:
		var c := _movable(key)
		if c == null:
			continue
		var ov := Control.new()
		ov.mouse_filter = Control.MOUSE_FILTER_STOP
		ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ov.z_index = 100
		ov.visible = false
		ov.draw.connect(func():
			ov.draw_rect(Rect2(Vector2.ZERO, ov.size), Color(0.18, 0.5, 1.0, 0.22))
			ov.draw_rect(Rect2(Vector2.ZERO, ov.size), Color(0.35, 0.65, 1.0, 0.95), false, 2.0))
		var lb := Label.new()
		lb.text = "✥"
		lb.add_theme_font_size_override("font_size", 22)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ov.add_child(lb)
		var st := {"drag": false, "off": Vector2.ZERO}
		ov.gui_input.connect(func(e: InputEvent):
			var mb := e as InputEventMouseButton
			if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					c.set_anchors_preset(Control.PRESET_TOP_LEFT, true)
					st["drag"] = true
					st["off"] = editor.get_local_mouse_position() - c.position
				elif st["drag"]:
					st["drag"] = false
					var ed := editor.size
					var fx := clampf(c.position.x / maxf(1.0, ed.x - c.size.x), 0.0, 1.0)
					var tl2 := 0.0 if key in ["fab", "home"] else bar_h
					var fy := clampf((c.position.y - tl2) / maxf(1.0, ed.y - tl2 - c.size.y), 0.0, 1.0)
					CtSettings.set_v("pos_" + key, [fx, fy])
				ov.accept_event()
			elif e is InputEventMouseMotion and st["drag"]:
				var ed2 := editor.size
				var p: Vector2 = editor.get_local_mouse_position() - st["off"]
				var tl3 := 0.0 if key in ["fab", "home"] else bar_h
				c.position = Vector2(clampf(p.x, 0.0, maxf(0.0, ed2.x - c.size.x)), clampf(p.y, tl3, maxf(tl3, ed2.y - c.size.y)))
				ov.accept_event())
		c.add_child(ov)
		_ov[key] = ov
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", CtTheme.box(Color(0.1, 0.1, 0.11, 0.95), 22))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var tt := Label.new()
	tt.text = "Edit UI (BETA)"
	hb.add_child(tt)
	for spec in [["Reset", 0], ["Batal", 1], ["Simpan", 2]]:
		var bt := Button.new()
		bt.text = spec[0]
		bt.focus_mode = Control.FOCUS_NONE
		var mode: int = spec[1]
		bt.pressed.connect(func():
			if mode == 0:
				for k in ["pos_side", "pos_layers", "pos_dock", "pos_fab", "pos_home"]:
					CtSettings.set_v(k, [])
				_apply_ui_visibility()
			else:
				_end_ui_editor(mode == 2))
		hb.add_child(bt)
	pill.add_child(CtDialog._pad(hb, 12, 6, 8, 6))
	pill.visible = false
	pill.z_index = 120
	editor.add_child(pill)
	pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pill.offset_bottom = -16
	_edit_pill = pill


func _sync_edit_mode() -> void:
	if _ov.is_empty():
		return
	var on := _ui_session
	for k in _ov:
		(_ov[k] as Control).visible = on
	_edit_pill.visible = on


var fab_btn: Button
var fab_panel: PanelContainer
var _fab_scroll: ScrollContainer
var _fab_row: Control


func _build_fab(h: Control) -> void:
	_fab_row = h
	fab_btn = Button.new()
	fab_btn.icon = CtTheme.icon("tools")
	fab_btn.add_theme_constant_override("icon_max_width", 26)
	fab_btn.custom_minimum_size = Vector2(46, 46)
	fab_btn.focus_mode = Control.FOCUS_NONE
	fab_btn.z_index = 60
	for st in ["normal", "hover", "pressed", "focus"]:
		fab_btn.add_theme_stylebox_override(st, CtTheme.box(Color(0.12, 0.12, 0.13, 0.96), 23, Color(1, 1, 1, 0.25), 2))
	CtTheme.center_icon_btn(fab_btn)
	fab_btn.pressed.connect(_toggle_fab)
	editor.add_child(fab_btn)
	fab_panel = PanelContainer.new()
	fab_panel.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.PANEL, 24))
	fab_panel.z_index = 59
	fab_panel.visible = false
	_fab_scroll = ScrollContainer.new()
	_fab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_fab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fab_scroll.add_child(h)
	fab_panel.add_child(CtDialog._pad(_fab_scroll, 8, 4, 8, 4))
	editor.add_child(fab_panel)
	editor.resized.connect(_place_fab)
	_place_fab.call_deferred()


func _place_fab() -> void:
	if fab_btn == null:
		return
	var ed := editor.size
	var ha: Variant = CtSettings.g("pos_home")
	if ha is Array and (ha as Array).size() == 2:
		_custom_pos("home", home_btn)
	else:
		home_btn.position = Vector2(8.0, 8.0)
	var a: Variant = CtSettings.g("pos_fab")
	if a is Array and (a as Array).size() == 2:
		_custom_pos("fab", fab_btn)
	else:
		fab_btn.position = Vector2(ed.x - fab_btn.size.x - 8.0, 8.0)
	if fab_panel.visible:
		_pos_fab_panel()


func _toggle_fab() -> void:
	if fab_panel.visible:
		fab_panel.visible = false
		return
	fab_panel.visible = true
	_pos_fab_panel()


func _pos_fab_panel() -> void:
	var ed := editor.size
	var want := _fab_row.get_combined_minimum_size().x
	_fab_scroll.custom_minimum_size = Vector2(minf(want, ed.x - 40.0), 46)
	fab_panel.reset_size()
	await get_tree().process_frame
	if not fab_panel.visible:
		return
	var s := fab_panel.size
	var fr := fab_btn.get_rect()
	var x := clampf(fr.end.x - s.x, 6.0, maxf(6.0, ed.x - s.x - 6.0))
	var y := fr.end.y + 6.0 if fr.get_center().y < ed.y * 0.5 else fr.position.y - s.y - 6.0
	fab_panel.position = Vector2(x, clampf(y, 4.0, maxf(4.0, ed.y - s.y - 4.0)))


func _fab_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or fab_panel == null or not fab_panel.visible:
		return
	if fab_panel.get_global_rect().has_point(mb.global_position) or fab_btn.get_global_rect().has_point(mb.global_position):
		return
	for n in get_tree().root.get_children():
		if n is CanvasLayer and (n as CanvasLayer).layer == 100:
			return
	if canvas.get_global_rect().has_point(mb.global_position):
		fab_panel.visible = false


var _ui_session := false
var _ui_snap := {}
const UI_KEYS := ["pos_side", "pos_layers", "pos_dock", "pos_fab", "pos_home"]


func _start_ui_editor() -> void:
	if not CtPremium.is_premium_active():
		CtDialog.confirm(self, "Fitur Premium", "Edit UI (BETA) khusus Premium. Buka halaman Premium sekarang?", "Buka Premium", func(): CtPremium.open(self))
		return
	if SettingsDialog.cur.has("layer") and is_instance_valid(SettingsDialog.cur["layer"]):
		(SettingsDialog.cur["layer"] as Node).queue_free()
	if editor.visible:
		_save_doc()
	_ui_snap.clear()
	for k in UI_KEYS:
		_ui_snap[k] = CtSettings.g(k)
	cur_id = ""
	cur_name = "Edit UI"
	canvas.new_document(Vector2i(100, 100), false)
	_ui_session = true
	dirty = false
	gallery.visible = false
	editor.visible = true
	if fab_panel != null:
		fab_panel.visible = false
	layer_panel.visible = true
	_refresh_anim_ui()
	_refresh_history()
	_refresh_info()
	_apply_ui_visibility()
	_place_panel()
	_place_fab()


func _end_ui_editor(save: bool) -> void:
	if not _ui_session:
		return
	if not save:
		for k in UI_KEYS:
			CtSettings.set_v(k, _ui_snap.get(k, []))
	_ui_session = false
	dirty = false
	cur_id = ""
	layer_panel.visible = false
	if fab_panel != null:
		fab_panel.visible = false
	editor.visible = false
	gallery.refresh()
	gallery.visible = true
	_apply_ui_visibility()
	_place_fab()
	_fit_side.call_deferred()
	_toast("Tata letak UI tersimpan" if save else "Perubahan UI dibatalkan")

