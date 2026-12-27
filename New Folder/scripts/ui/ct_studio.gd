class_name CtStudio
extends Control

const ROW := 46.0
const LINE := Color("272b37")
const SVG := {
	"import": "<path d='M12 3v12m-5-5 5 5 5-5'/><path d='M4 15v4a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-4'/>",
	"zin": "<circle cx='11' cy='11' r='7'/><path d='m20 20-4-4M8 11h6M11 8v6'/>",
	"zout": "<circle cx='11' cy='11' r='7'/><path d='m20 20-4-4M8 11h6'/>",
	"undo": "<path d='M9 14 4 9l5-5'/><path d='M4 9h10.5a5.5 5.5 0 0 1 0 11H11'/>",
	"redo": "<path d='m15 14 5-5-5-5'/><path d='M20 9H9.5a5.5 5.5 0 0 0 0 11H13'/>",
	"prev": "<path d='M19 20 9 12l10-8z'/><path d='M5 19V5'/>",
	"next": "<path d='m5 4 10 8-10 8z'/><path d='M19 5v14'/>",
	"play": "<path d='m7 4 13 8-13 8z'/>",
	"pause": "<path d='M8 5v14M16 5v14'/>",
	"copy": "<rect x='8' y='8' width='13' height='13' rx='2'/><path d='M4 16a2 2 0 0 1-1-2V5a2 2 0 0 1 2-2h9a2 2 0 0 1 2 1'/>",
	"trash": "<path d='M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M10 11v6M14 11v6'/>",
	"gear": "<path d='M12.2 2h-.4a2 2 0 0 0-2 2v.2a2 2 0 0 1-1 1.7l-.4.3a2 2 0 0 1-2 0l-.2-.1a2 2 0 0 0-2.700.7l-.2.4a2 2 0 0 0 .7 2.700l.2.1a2 2 0 0 1 1 1.700v.5a2 2 0 0 1-1 1.700l-.2.1a2 2 0 0 0-.7 2.700l.2.4a2 2 0 0 0 2.700.7l.2-.1a2 2 0 0 1 2 0l.4.3a2 2 0 0 1 1 1.700v.2a2 2 0 0 0 2 2h.4a2 2 0 0 0 2-2v-.2a2 2 0 0 1 1-1.700l.4-.3a2 2 0 0 1 2 0l.2.1a2 2 0 0 0 2.700-.7l.2-.4a2 2 0 0 0-.7-2.700l-.2-.1a2 2 0 0 1-1-1.700v-.5a2 2 0 0 1 1-1.700l.2-.1a2 2 0 0 0 .7-2.700l-.2-.4a2 2 0 0 0-2.700-.7l-.2.1a2 2 0 0 1-2 0l-.4-.3a2 2 0 0 1-1-1.700V4a2 2 0 0 0-2-2z'/><circle cx='12' cy='12' r='3'/>",
	"plus": "<circle cx='12' cy='12' r='10'/><path d='M8 12h8M12 8v8'/>",
	"back": "<path d='m15 18-6-6 6-6'/>",
}
const LEFT := 0.0
const PX_MIN := 0.5
const PX_MAX := 60.0
const RULER := 30.0
const COLORS := {"base": "1d6e50", "audio": "4a2ea0", "video": "2b3a55", "image": "7a4a1f", "text": "6b5200", "rect": "1d6fc4", "circle": "1d6fc4"}
const PALETTE := ["ffffffff", "000000ff", "ff453aff", "ff9f0aff", "ffd60aff", "30d158ff", "0a84ffff", "bf5af2ff"]

static var inst: CtStudio

var main: Node
var cv: DrawCanvas
var comp: CtComposer
var time := 0.0
var playing := false
var sel := -1
var sel_audio: Dictionary = {}
var px := 8.0
var _scroll_y := 0.0
var _seq: Array = []
var _base_tex := {}
var _timeline: Control
var _view: TextureRect
var _time_lb: Label
var _play_btn: Button
var _undo: Array = []
var _redo: Array = []
var _drag := ""
var _drag_from := Vector2.ZERO
var _drag_val := 0.0
var _moved := false
var _last_t := -1
var _tap := false
var _zoomed := false
var _end0 := 0
var _side: PanelContainer
var _side_body: HFlowContainer
var _tabs: Array[Button] = []
var _bar: HBoxContainer
var _gaps: Array[Control] = []
var _dur_lb: Label
var _round: ShaderMaterial
var _touches := {}
var _vplayers := {}
var _pinch := false
static var _importing := false


static func open(host: Node) -> void:
	if inst != null and is_instance_valid(inst):
		return
	var s := CtStudio.new()
	s.main = host
	s.cv = host.canvas
	inst = s
	host.add_child(s)


func _ready() -> void:
	cv.stop_play()
	if cv.xf.active:
		cv.xf.commit()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("14171f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	add_child(v)

	var head := Control.new()
	head.custom_minimum_size.y = 54
	v.add_child(head)
	var title := CtDialog.label("Studio Experimental", 16, Color.WHITE, true, false)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(title)
	var back := _st_btn("back", close)
	back.text = "Draft" if CtDrafts.is_video(main.cur_id) else "Kanvas"
	back.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.add_theme_constant_override("h_separation", 6)
	back.offset_right = 120
	back.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	back.offset_left = 8
	back.offset_top = -20
	back.offset_bottom = 20
	head.add_child(back)
	var exp := _btn("Export", func():
		playing = false
		_stop_audio()
		CtVideo.open_export(main))
	exp.flat = false
	for st in ["normal", "hover", "pressed"]:
		exp.add_theme_stylebox_override(st, CtTheme.box(Color("1a1e28"), 9, Color("3a4050"), 1))
	exp.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	exp.offset_left = -88
	exp.offset_right = -14
	exp.offset_top = -17
	exp.offset_bottom = 17
	head.add_child(exp)
	v.add_child(_line())

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	v.add_child(mid)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	left.add_theme_constant_override("separation", 4)
	mid.add_child(left)

	var dark := PanelContainer.new()
	dark.add_theme_stylebox_override("panel", CtTheme.box(Color("101116"), 0))
	dark.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(dark)
	var stage := MarginContainer.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for m in ["margin_top", "margin_bottom"]:
		stage.add_theme_constant_override(m, 12)
	dark.add_child(stage)
	_view = TextureRect.new()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_view.gui_input.connect(_view_input)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform vec2 sz = vec2(100.0); void fragment() { vec2 q = abs(UV * sz - sz * 0.5) - sz * 0.5 + 16.0; COLOR.a *= 1.0 - smoothstep(-0.7, 0.7, length(max(q, vec2(0.0))) - 16.0); }"
	_round = ShaderMaterial.new()
	_round.shader = sh
	_view.material = _round
	_view.resized.connect(_fit_round)
	stage.add_child(_view)

	left.add_child(_line())
	var times := HBoxContainer.new()
	times.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(times)
	_time_lb = CtDialog.label("", 14, Color.WHITE, false, false)
	_dur_lb = CtDialog.label("", 14, Color(1, 1, 1, 0.45), false, false)
	for lb in [_time_lb, _dur_lb]:
		lb.autowrap_mode = TextServer.AUTOWRAP_OFF
	times.add_child(_st_btn("zout", func(): _zoom(0.75)))
	times.add_child(_time_lb)
	times.add_child(_dur_lb)
	times.add_child(_st_btn("zin", func(): _zoom(1.33)))
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 0)
	left.add_child(_bar)
	_gaps.clear()
	var gear := _st_btn("gear", func(): pass)
	gear.pressed.connect(func(): _settings_menu(gear))
	var add := _st_btn("plus", func(): pass)
	add.pressed.connect(func(): _add_menu(add))
	_play_btn = _st_btn("play", _toggle_play)
	for group in [[_st_btn("undo", func(): _history(_undo, _redo)), _st_btn("redo", func(): _history(_redo, _undo))],
			[_st_btn("prev", func(): _seek(0.0)), _play_btn, _st_btn("next", func(): _seek(length() - 1))],
			[_st_btn("copy", _duplicate), _st_btn("trash", _delete), gear, add]]:
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_gaps.append(gap)
		_bar.add_child(gap)
		for b in group:
			_bar.add_child(b)
	var last := Control.new()
	last.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gaps.append(last)
	_bar.add_child(last)

	_side = PanelContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_stylebox_override("panel", CtTheme.box(Color("14171f"), 0, LINE, 1))
	mid.add_child(_side)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 0)
	_side.add_child(sv)
	var tabs := HBoxContainer.new()
	tabs.custom_minimum_size.y = 56
	sv.add_child(tabs)
	_tabs.clear()
	for n in ["Media", "Efek", "Teks", "Audio", "Filter"]:
		var tb := _btn(n, _show_tab.bind(n))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tb)
		_tabs.append(tb)
	sv.add_child(_line())
	_side_body = HFlowContainer.new()
	sv.add_child(_side_body)
	_mark_tab("Media")
	_show_home()
	v.add_child(_line())

	_timeline = Control.new()
	_timeline.clip_contents = true
	_timeline.draw.connect(_draw_timeline)
	_timeline.gui_input.connect(_timeline_input)
	v.add_child(_timeline)
	resized.connect(_layout)
	_layout.call_deferred()

	_seq = cv.play_sequence()
	var k := minf(1.0, 720.0 / maxi(cv.doc_size.x, cv.doc_size.y))
	var psize := Vector2i(maxi(2, int(cv.doc_size.x * k)), maxi(2, int(cv.doc_size.y * k)))
	await cv.render_video_frames(_seq, func(i: int, img: Image):
		img.resize(psize.x, psize.y, Image.INTERPOLATE_BILINEAR)
		_base_tex[i] = ImageTexture.create_from_image(img))
	comp = CtComposer.new()
	add_child(comp)
	comp.setup(psize, cv.doc_size, cv.tracks)
	_view.texture = comp.get_texture()
	_fit_round()
	_refresh()


func close() -> void:
	playing = false
	_stop_audio()
	inst = null
	main._save_doc()
	queue_free()
	if CtDrafts.is_video(main.cur_id):
		var id: String = main.cur_id
		var empty := cv.tracks.is_empty() and cv.audio.is_empty()
		main._go_home()
		if empty:
			CtStore.delete(id)
			main.gallery.refresh()
		CtDrafts.open(main)


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(42, 40)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b


func _icon(n: String, cb: Callable) -> Button:
	var b := _btn("", cb)
	b.icon = CtTheme.icon(n)
	b.add_theme_constant_override("icon_max_width", 22)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	return b


func _line() -> ColorRect:
	var l := ColorRect.new()
	l.color = LINE
	l.custom_minimum_size.y = 1
	return l


func _st_icon(n: String) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='white' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>" + SVG[n] + "</svg>", 3.0)
	return ImageTexture.create_from_image(img)


func _st_btn(n: String, cb: Callable) -> Button:
	var b := _btn("", cb)
	b.icon = _st_icon(n)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 22)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(36, 40)
	return b


func _fit_round() -> void:
	if comp == null:
		return
	var doc := Vector2(comp.size)
	_round.set_shader_parameter("sz", doc * minf(_view.size.x / doc.x, _view.size.y / doc.y))


func length() -> int:
	return CtStudio.length_of(cv, cv.play_sequence().size())


static func length_of(canvas: DrawCanvas, drawing: int) -> int:
	var n := drawing
	for tr in canvas.tracks:
		n = maxi(n, int(tr["start"]) + int(tr["len"]))
	if not canvas.tracks.is_empty():
		var seq := canvas.play_sequence()
		for clip in canvas.audio:
			var s := CtAnimAudio.stream_of(clip)
			if s != null:
				n = maxi(n, CtAnimAudio.start_of(canvas, clip, seq) + int(ceil(s.get_length() * canvas.fps)))
	return maxi(n, 1)


func _refresh() -> void:
	if comp == null:
		return
	var t := int(time)
	comp.show_at(t, _base_tex.get(_seq[mini(t, _seq.size() - 1)]))
	var fps := maxi(1, cv.fps)
	_time_lb.text = "%02d:%02d:%02d" % [t / fps / 60, (t / fps) % 60, t % fps]
	_dur_lb.text = " /  %02d:%02d" % [length() / fps / 60, (length() / fps) % 60]
	_timeline.queue_redraw()


func _seek(t: float) -> void:
	time = clampf(t, 0.0, length() - 1)
	if playing:
		playing = false
		_stop_audio()
		_play_btn.icon = _st_icon("play")
	_refresh()


func _toggle_play() -> void:
	playing = not playing
	_play_btn.icon = _st_icon("pause" if playing else "play")
	if not playing:
		_stop_audio()
		return
	if int(time) >= length() - 1:
		time = 0.0
	_last_t = int(time) - 1


func _video_audio() -> void:
	for tr: Dictionary in cv.tracks:
		var id := int(tr["id"])
		var on: bool = String(tr.get("wav", "")) != "" and tr.get("visible", true) and int(time) >= int(tr["start"]) and int(time) < int(tr["start"]) + int(tr["len"])
		if on and not _vplayers.has(id):
			var p := AudioStreamPlayer.new()
			p.stream = AudioStreamWAV.load_from_file(tr["wav"])
			add_child(p)
			p.play(float(tr.get("a_off", 0.0)) + (time - int(tr["start"])) / maxi(1, cv.fps))
			_vplayers[id] = p
		elif not on and _vplayers.has(id):
			(_vplayers[id] as Node).queue_free()
			_vplayers.erase(id)


func _stop_audio() -> void:
	for p: Node in _vplayers.values():
		p.queue_free()
	_vplayers.clear()
	main.anim_bar.audio.stop_all()


func _process(delta: float) -> void:
	if not playing or comp == null:
		return
	OS.low_processor_usage_mode = false
	main._last_input_ms = Time.get_ticks_msec()
	var seq := cv.play_sequence()
	for clip in cv.audio:
		var at := CtAnimAudio.start_of(cv, clip, seq)
		if at > _last_t and at <= int(time):
			main.anim_bar.audio.play_clip(clip)
	_video_audio()
	_last_t = int(time)
	time += delta * cv.fps
	if time >= length():
		time = length() - 1
		_toggle_play()
	_refresh()



func _snapshot() -> Array:
	var a: Array = []
	for tr in cv.tracks:
		a.append(_copy(tr))
	return a


func _push() -> void:
	_undo.append(_snapshot())
	if _undo.size() > 40:
		_undo.pop_front()
	_redo.clear()


func _changed() -> void:
	cv.history_changed.emit()
	_refresh()


func _history(from: Array, to: Array) -> void:
	if from.is_empty():
		return
	to.append(_snapshot())
	cv.tracks.assign(from.pop_back())
	for id in comp._items:
		comp._items[id].queue_free()
	comp._items.clear()
	comp._video.clear()
	sel = -1
	_changed()



func _track() -> Dictionary:
	for tr in cv.tracks:
		if int(tr["id"]) == sel:
			return tr
	return {}


func _new_id() -> int:
	var n := 1
	for tr in cv.tracks:
		n = maxi(n, int(tr["id"]) + 1)
	if comp != null:
		for id in comp._items:
			n = maxi(n, int(id) + 1)
	return n


func _add(type: String, extra: Dictionary) -> void:
	_push()
	var tr := {"id": _new_id(), "type": type, "name": "", "start": int(time), "len": maxi(cv.fps * 3, length() - int(time)),
		"visible": true, "x": 0.5, "y": 0.5, "scale": 0.5, "opacity": 1.0, "color": "ffffffff"}
	tr.merge(extra, true)
	cv.tracks.append(tr)
	sel = int(tr["id"])
	_changed()


func _add_menu(anchor: Control) -> void:
	var items := [
		{"label": "Gambar", "icon": "add", "cb": func(): _pick("*.png, *.jpg, *.jpeg, *.webp ; Gambar", _import_image)},
		{"label": "Video", "icon": "film", "cb": func(): _pick("*.mp4, *.mov, *.webm, *.gif ; Video", _import_video)},
		{"label": "Audio / SFX", "icon": "note", "cb": func(): _pick(CtAnimAudio.FILTER, _import_audio)},
		{"label": "Teks", "icon": "add", "cb": func(): _ask_text("Teks baru", "", func(t: String): _add("text", {"name": t, "text": t}))},
		{"label": "Kotak", "icon": "add", "cb": func(): _add("rect", {"name": "Kotak", "color": "0a84ffff", "scale": 0.3})},
		{"label": "Lingkaran", "icon": "add", "cb": func(): _add("circle", {"name": "Lingkaran", "color": "ff453aff", "scale": 0.3})},
	]
	var r := anchor.get_global_rect()
	_popup(items, Vector2(r.end.x - 230.0, r.position.y))


func _popup(items: Array, at: Vector2) -> void:
	var x := clampf(at.x, 8.0, maxf(8.0, size.x - 250.0))
	var p := CtMenu.show(self, items, Vector2i(int(x), int(at.y)), 220)
	p.place_above = at.y - 6.0


func _settings_menu(anchor: Control) -> void:
	var r := anchor.get_global_rect()
	_popup([
		{"label": "Settings", "icon": "settings", "cb": _props_video},
		{"label": "Another will added soon", "disabled": true, "cb": func(): pass},
	], Vector2(r.position.x - 110.0, r.end.y))


func _layer_menu(row: Dictionary, at: Vector2) -> void:
	var items: Array = []
	if row.has("tr"):
		var tr: Dictionary = row["tr"]
		var shown: bool = tr.get("visible", true)
		items = [
			{"label": "Sembunyikan" if shown else "Tampilkan", "icon": "preview", "cb": func():
				_push()
				tr["visible"] = not shown
				_changed()},
			{"label": "Atur lapisan", "icon": "settings", "cb": _props},
			{"label": "Pisah di sini", "icon": "copyduplicate", "cb": _split},
			{"label": "Tambah keyframe", "icon": "add", "cb": _add_key},
			{"label": "Hapus semua keyframe", "icon": "menuclear", "cb": _clear_keys},
			{"label": "Naikkan lapisan", "icon": "infolayers", "cb": _reorder.bind(1)},
			{"label": "Turunkan lapisan", "icon": "infolayers", "cb": _reorder.bind(-1)},
			{"label": "Duplikat", "icon": "copyduplicate", "cb": _duplicate},
			{"label": "Hapus", "icon": "menuclear", "danger": true, "cb": _delete},
		]
	else:
		items = [{"label": "Hapus", "icon": "menuclear", "danger": true, "cb": _delete}]
	_popup(items, at)


func _layout() -> void:
	var wide := size.x > size.y
	if not _zoomed and cv.fps > 0:
		_zoomed = true
		px = clampf(size.x * (0.17 if wide else 0.23) / cv.fps, 0.5, 30.0)
	_side.visible = wide
	for i in _gaps.size():
		_gaps[i].size_flags_stretch_ratio = 1.0 if not wide else [1.0, 2.0, 1.0, 1.0][i]
	_bar.add_theme_constant_override("separation", 6 if wide else 0)
	for c in _bar.get_children():
		if c is Button:
			c.size_flags_horizontal = Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
		else:
			c.visible = wide
	_play_btn.flat = wide
	for st in ["normal", "hover", "pressed"]:
		if wide:
			_play_btn.remove_theme_stylebox_override(st)
			_play_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		else:
			var circle := CtTheme.box(Color("262b38"), 20)
			circle.content_margin_left = 0
			circle.content_margin_right = 0
			_play_btn.add_theme_stylebox_override(st, circle)
	if not wide:
		_play_btn.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		_play_btn.custom_minimum_size = Vector2(40, 40)
	_timeline.custom_minimum_size.y = clampf(size.y * (0.36 if wide else 0.34), 140.0, 420.0)
	_refresh()


func _zoom(f: float) -> void:
	px = clampf(px * f, PX_MIN, PX_MAX)
	_refresh()
	_timeline.queue_redraw()


func _show_home() -> void:
	for c in _side_body.get_children():
		c.queue_free()
	var b := _btn("Tambah", _show_all)
	b.icon = _st_icon("import")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(120, 96)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.flat = false
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, CtTheme.box(Color("1a1e28"), 12, Color("3a4050"), 1))
	_side_body.add_child(b)


func _show_all() -> void:
	for c in _side_body.get_children():
		c.queue_free()
	for n in ["Media", "Teks", "Audio", "Efek"]:
		for it in _tab_items(n):
			var b := _btn(it[0], it[1])
			b.flat = false
			b.custom_minimum_size = Vector2(110, 52)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, CtTheme.box(Color("1a1e28"), 10, Color("3a4050"), 1))
			_side_body.add_child(b)


func _mark_tab(n: String) -> void:
	for b in _tabs:
		b.add_theme_color_override("font_color", Color.WHITE if b.text == n else Color(1, 1, 1, 0.45))


func _show_tab(n: String) -> void:
	_mark_tab(n)
	for c in _side_body.get_children():
		c.queue_free()
	for it in _tab_items(n):
		_side_body.add_child(_btn(it[0], it[1]))
	if n == "Filter":
		_side_body.add_child(CtDialog.label("Segera hadir", 13, CtUi.DIM, false, false))


func _tab_items(n: String) -> Array:
	return {
		"Media": [["+ Gambar", func(): _pick("*.png, *.jpg, *.jpeg, *.webp ; Gambar", _import_image)],
			["+ Video", func(): _pick("*.mp4, *.mov, *.webm, *.gif ; Video", _import_video)]],
		"Efek": [["+ Kotak", func(): _add("rect", {"name": "Kotak", "color": "0a84ffff", "scale": 0.3})],
			["+ Lingkaran", func(): _add("circle", {"name": "Lingkaran", "color": "ff453aff", "scale": 0.3})]],
		"Teks": [["+ Teks", func(): _ask_text("Teks baru", "", func(t: String): _add("text", {"name": t, "text": t}))]],
		"Audio": [["+ Audio / SFX", func(): _pick(CtAnimAudio.FILTER, _import_audio)]],
		"Filter": [],
	}[n]
func _props_video() -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 290
	var g := CtUi.group(v)
	CtUi.slider_row(g, "Frame per detik", 1, 60, 1, cv.fps, func(x: float): return "%d" % x, func(x: float):
		cv.fps = int(x)
		_changed())
	CtDialog.custom(self, "Pengaturan video", v, "Selesai", func(): pass)


func _pick(filter: String, cb: Callable) -> void:
	CtIO.pick_file(self, PackedStringArray([filter]), cb)


func _import_image(path: String) -> void:
	var im := CtIO.load_image(path)
	if im == null:
		main._toast("Gagal membuka gambar.")
		return
	var k := minf(1.0, 1280.0 / maxi(im.get_width(), im.get_height()))
	im.resize(maxi(1, int(im.get_width() * k)), maxi(1, int(im.get_height() * k)))
	_add("image", {"name": path.get_file(), "data": im.save_png_to_buffer(), "scale": 0.6})


func _import_video(path: String) -> void:
	if _importing:
		return
	_importing = true
	var r: Dictionary = await CtVimport.run(main, path, maxi(1, cv.fps))
	_importing = false
	var frames: Array = r["frames"]
	if frames.is_empty():
		main._toast("Gagal mengimpor: tidak ada frame yang terbaca.")
		return
	var clip := {"name": path.get_file(), "frames": frames, "len": frames.size(), "scale": 1.0, "wav": r["wav"], "a_off": 0.0}
	if CtDrafts.is_video(main.cur_id) and cv.tracks.is_empty() and cv.audio.is_empty():
		var sz := Image.load_from_file(frames[0]).get_size()
		var fps := cv.fps
		cv.new_document(sz, true)
		cv.fps = fps
		clip.merge({"id": 1, "type": "video", "start": 0, "visible": true, "x": 0.5, "y": 0.5, "opacity": 1.0, "color": "ffffffff"})
		cv.tracks.append(clip)
		main._save_doc()
		inst = null
		queue_free()
		CtStudio.open(main)
		return
	_add("video", clip)


func _import_audio(path: String) -> void:
	var err: String = main.anim_bar.audio.import_file(path)
	if err != "":
		main._toast(err)
		return
	var clip: Dictionary = cv.audio.back()
	clip["t"] = int(time)
	_changed()


func _ask_text(title: String, old: String, cb: Callable) -> void:
	var e := LineEdit.new()
	e.text = old
	e.custom_minimum_size.x = 260
	CtDialog.custom(self, title, e, "OK", func():
		if e.text.strip_edges() != "":
			cb.call(e.text.strip_edges()))
	e.grab_focus.call_deferred()


func _delete() -> void:
	if sel == -2 and not sel_audio.is_empty():
		_stop_audio()
		cv.remove_audio(sel_audio)
		sel_audio = {}
		sel = -1
		_refresh()
		return
	var tr := _track()
	if tr.is_empty():
		main._toast("Pilih lapisan dulu. Lapisan gambar tidak bisa dihapus.")
		return
	_push()
	cv.tracks.erase(tr)
	comp._items[int(tr["id"])].visible = false
	sel = -1
	_changed()


func _duplicate() -> void:
	var tr := _track()
	if tr.is_empty():
		return
	_push()
	var c := _copy(tr)
	c["id"] = _new_id()
	c["x"] = float(c["x"]) + 0.05
	c["y"] = float(c["y"]) + 0.05
	for k: Dictionary in c.get("keys", []):
		k["x"] = float(k["x"]) + 0.05
		k["y"] = float(k["y"]) + 0.05
	cv.tracks.append(c)
	sel = int(c["id"])
	_changed()


func _props() -> void:
	var tr := _track()
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 290
	if tr.is_empty():
		_props_video()
		return
	_push()
	var g := CtUi.group(v)
	var apply := func(key: String, val: Variant):
		tr[key] = val
		_changed()
	var local := _local(tr)
	var cur := func(key: String) -> float: return CtComposer.value(tr, local, key)
	var put := func(key: String, val: float):
		_set_val(tr, key, val)
		_changed()
	var pct := func(x: float): return "%d%%" % int(x)
	var sec := func(x: float): return "%.1f s" % (x / 10.0)
	var fps := float(maxi(1, cv.fps))
	CtUi.slider_row(g, "Ukuran", 5, 300, 1, cur.call("scale") * 100.0, pct, func(x: float): put.call("scale", x / 100.0))
	CtUi.slider_row(g, "Posisi X", -20, 120, 1, cur.call("x") * 100.0, pct, func(x: float): put.call("x", x / 100.0))
	CtUi.slider_row(g, "Posisi Y", -20, 120, 1, cur.call("y") * 100.0, pct, func(x: float): put.call("y", x / 100.0))
	CtUi.slider_row(g, "Rotasi", -180, 180, 1, cur.call("rot"), func(x: float): return "%d°" % int(x), func(x: float): put.call("rot", x))
	CtUi.slider_row(g, "Opasitas", 0, 100, 1, cur.call("opacity") * 100.0, pct, func(x: float): put.call("opacity", x / 100.0))
	CtUi.slider_row(g, "Fade in", 0, 50, 1, float(tr.get("fade_in", 0)) / fps * 10.0, sec, func(x: float): apply.call("fade_in", int(round(x / 10.0 * fps))))
	CtUi.slider_row(g, "Fade out", 0, 50, 1, float(tr.get("fade_out", 0)) / fps * 10.0, sec, func(x: float): apply.call("fade_out", int(round(x / 10.0 * fps))))
	if tr["type"] in ["text", "rect", "circle"]:
		var colors := HFlowContainer.new()
		for hex in PALETTE:
			var b := Button.new()
			b.custom_minimum_size = Vector2(32, 32)
			b.focus_mode = Control.FOCUS_NONE
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, CtTheme.box(Color.html(hex), 16, Color(0.5, 0.5, 0.5), 1))
			b.pressed.connect(func(): apply.call("color", hex))
			colors.add_child(b)
		v.add_child(colors)
	if tr["type"] == "text":
		var e := LineEdit.new()
		e.text = String(tr["text"])
		e.text_changed.connect(func(t: String):
			tr["name"] = t
			apply.call("text", t))
		v.add_child(e)
	CtDialog.custom(self, "Atur lapisan", v, "Selesai", func(): pass)



static func _copy(tr: Dictionary) -> Dictionary:
	var c := tr.duplicate()
	if c.has("keys"):
		c["keys"] = (c["keys"] as Array).duplicate(true)
	return c


func _local(tr: Dictionary) -> int:
	return clampi(int(time) - int(tr["start"]), 0, maxi(0, int(tr["len"]) - 1))


func _key_at(tr: Dictionary) -> Dictionary:
	var t := _local(tr)
	var keys: Array = tr.get("keys", [])
	for k: Dictionary in keys:
		if int(k["t"]) == t:
			return k
	var nk := {"t": t}
	for p in ["x", "y", "scale", "rot", "opacity"]:
		nk[p] = CtComposer.value(tr, t, p)
	keys.append(nk)
	keys.sort_custom(func(a, b): return int(a["t"]) < int(b["t"]))
	tr["keys"] = keys
	return nk


func _set_val(tr: Dictionary, key: String, val: float) -> void:
	if (tr.get("keys", []) as Array).is_empty():
		tr[key] = val
	else:
		_key_at(tr)[key] = val


func _add_key() -> void:
	var tr := _track()
	if tr.is_empty():
		return
	_push()
	_key_at(tr)
	_changed()
	main._toast("Keyframe ditambahkan. Geser waktu lalu ubah posisi atau ukuran.")


func _clear_keys() -> void:
	var tr := _track()
	if tr.is_empty():
		return
	_push()
	for p in ["x", "y", "scale", "rot", "opacity"]:
		tr[p] = CtComposer.value(tr, _local(tr), p)
	tr.erase("keys")
	_changed()


func _split() -> void:
	var tr := _track()
	if tr.is_empty():
		return
	var at := int(time) - int(tr["start"])
	if at <= 0 or at >= int(tr["len"]):
		main._toast("Geser garis merah ke tengah lapisan dulu.")
		return
	_push()
	var b := _copy(tr)
	b["id"] = _new_id()
	b["start"] = int(tr["start"]) + at
	b["len"] = int(tr["len"]) - at
	b["fade_in"] = 0
	for k: Dictionary in b.get("keys", []):
		k["t"] = int(k["t"]) - at
	if tr["type"] == "video":
		var frames: Array = tr["frames"]
		b["frames"] = frames.slice(mini(at, frames.size() - 1))
		tr["frames"] = frames.slice(0, at)
		b["a_off"] = float(tr.get("a_off", 0.0)) + float(at) / maxi(1, cv.fps)
	tr["len"] = at
	tr["fade_out"] = 0
	cv.tracks.insert(cv.tracks.find(tr) + 1, b)
	sel = int(b["id"])
	_changed()


func _reorder(dir: int) -> void:
	var tr := _track()
	var i := cv.tracks.find(tr)
	var j := i + dir
	if tr.is_empty() or j < 0 or j >= cv.tracks.size():
		return
	_push()
	cv.tracks.remove_at(i)
	cv.tracks.insert(j, tr)
	_changed()



func _view_input(e: InputEvent) -> void:
	var tr := _track()
	if tr.is_empty() or comp == null:
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = "view" if (e as InputEventMouseButton).pressed else ""
		if _drag == "view":
			_push()
	elif e is InputEventMouseMotion and _drag == "view":
		var doc := Vector2(comp.size)
		var shown := doc * minf(_view.size.x / doc.x, _view.size.y / doc.y)
		var d := (e as InputEventMouseMotion).relative / shown
		_set_val(tr, "x", clampf(CtComposer.value(tr, _local(tr), "x") + d.x, -0.2, 1.2))
		_set_val(tr, "y", clampf(CtComposer.value(tr, _local(tr), "y") + d.y, -0.2, 1.2))
		_changed()


func _rows() -> Array:
	var out: Array = [{"kind": "base", "name": "Gambar (frame by frame)", "start": 0, "len": _seq.size()}]
	for tr in cv.tracks:
		out.append({"kind": String(tr["type"]), "name": String(tr["name"]), "start": int(tr["start"]), "len": int(tr["len"]), "tr": tr})
	var seq := cv.play_sequence()
	for clip in cv.audio:
		var s := CtAnimAudio.stream_of(clip)
		out.append({"kind": "audio", "name": String(clip["name"]), "start": CtAnimAudio.start_of(cv, clip, seq),
			"len": int(ceil(s.get_length() * cv.fps)) if s != null else 1, "clip": clip})
	return out


func _x_of(frame: float) -> float:
	var mid := LEFT + (_timeline.size.x - LEFT) * (0.15 if size.x > size.y else 0.36)
	return mid + (frame - time) * px


func _rect_of(row: Dictionary, i: int) -> Rect2:
	return Rect2(_x_of(row["start"]), RULER + i * ROW - _scroll_y + 3.0, maxf(6.0, row["len"] * px), ROW - 6.0)


func _draw_timeline() -> void:
	var font := get_theme_default_font()
	var rows := _rows()
	var w := _timeline.size.x
	for i in rows.size():
		var row: Dictionary = rows[i]
		var r := _rect_of(row, i)
		var on: bool = (row.has("tr") and int(row["tr"]["id"]) == sel) or (row.has("clip") and sel == -2 and row["clip"] == sel_audio)
		var col := Color(COLORS[row["kind"]])
		if row.has("tr") and not row["tr"].get("visible", true):
			col.a = 0.35
		_timeline.draw_line(Vector2(0, r.end.y + 3.0), Vector2(w, r.end.y + 3.0), LINE, 1.0)
		if on:
			var o := r.grow_individual(12, 1, 12, 1)
			_timeline.draw_style_box(CtTheme.box(Color.WHITE, 8), o)
			_timeline.draw_style_box(CtTheme.box(col, 6), r.grow_individual(0, -2, 0, -2))
			for hx in [o.position.x + 4.0, o.end.x - 8.0]:
				for dx in [0.0, 3.5]:
					_timeline.draw_line(Vector2(hx + dx, o.get_center().y - 6), Vector2(hx + dx, o.get_center().y + 6), Color("8a8f9a"), 1.3)
		else:
			_timeline.draw_style_box(CtTheme.box(col, 8, col.lightened(0.15), 1), r)
		if row.has("tr"):
			for k: Dictionary in row["tr"].get("keys", []):
				var c := Vector2(_x_of(int(row["start"]) + int(k["t"])), r.end.y - 7.0)
				if c.x >= r.position.x and c.x <= r.end.x:
					_timeline.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)]), Color("ffd60a"))
		var tx := maxf(r.position.x, LEFT) + 10.0
		if r.end.x - tx > 20.0:
			_timeline.draw_string(font, Vector2(tx, r.get_center().y + 5.0), row["name"], HORIZONTAL_ALIGNMENT_LEFT, r.end.x - tx - 4.0, 13, Color(1, 1, 1, 0.92))
	_timeline.draw_rect(Rect2(0, 0, w, RULER - 1.0), Color("14171f"))
	_timeline.draw_line(Vector2(0, RULER - 1.0), Vector2(w, RULER - 1.0), LINE, 1.0)
	var fps := maxi(1, cv.fps)
	var secs := 1 if px * fps >= 45.0 else 5
	var total := int(ceil((w - _x_of(0)) / (px * fps))) + 1
	for n in range(0, total):
		var x := _x_of(n * fps)
		if n % secs == 0 and x > -30.0 and x < w:
			_timeline.draw_string(font, Vector2(x, 19), "%ds" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.5))
		for q in range(1, 8):
			var tx := _x_of((n + q / 8.0) * fps)
			var h := 8.0 if q == 4 else 4.0
			if px * fps >= 90.0 or q % 2 == 0:
				_timeline.draw_line(Vector2(tx, 15.0 - h / 2.0), Vector2(tx, 15.0 + h / 2.0), Color(1, 1, 1, 0.22), 1.0)
	_timeline.draw_line(Vector2(_x_of(time), 0), Vector2(_x_of(time), _timeline.size.y), Color("ff453a"), 2.0)


func _timeline_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
			if _touches.size() == 2:
				_pinch = true
				if not _moved and _drag in ["move", "trim", "trim_l"]:
					_undo.pop_back()
				_drag = ""
				_tap = false
		else:
			_touches.erase(t.index)
			if _touches.is_empty():
				_pinch = false
		return
	if e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		if _touches.size() == 2 and _touches.has(sd.index):
			var p: Array = _touches.values()
			var before: float = (p[0] as Vector2).distance_to(p[1])
			_touches[sd.index] = sd.position
			p = _touches.values()
			if before > 10.0:
				_zoom((p[0] as Vector2).distance_to(p[1]) / before)
		return
	if _pinch:
		return
	if e is InputEventMouseButton:
		var m := e as InputEventMouseButton
		if m.pressed and m.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			px = clampf(px * (1.15 if m.button_index == MOUSE_BUTTON_WHEEL_UP else 0.87), PX_MIN, PX_MAX)
			_refresh()
		if m.button_index != MOUSE_BUTTON_LEFT:
			return
		if m.pressed:
			_press(m.position)
		else:
			if not _moved and _drag in ["move", "trim", "trim_l"]:
				_undo.pop_back()
			_drag = ""
			if _tap and not _moved:
				var p := _timeline.global_position + m.position
				var rows := _rows()
				var i := int((m.position.y - RULER + _scroll_y) / ROW)
				if i >= 0 and i < rows.size():
					_layer_menu(rows[i], p)
			_tap = false
	elif e is InputEventMagnifyGesture:
		px = clampf(px * (e as InputEventMagnifyGesture).factor, PX_MIN, PX_MAX)
		_refresh()
	elif e is InputEventMouseMotion and _drag != "":
		var d := (e as InputEventMouseMotion).position - _drag_from
		_moved = _moved or d.length() > 6.0
		if not _moved:
			return
		var frames := int(round(d.x / px))
		var tr := _track()
		match _drag:
			"scrub":
				_scroll_y = clampf(_scroll_y - (e as InputEventMouseMotion).relative.y, 0.0, maxf(0.0, _rows().size() * ROW + RULER - _timeline.size.y))
				_seek(_drag_val - d.x / px)
			"move":
				if sel == -2:
					sel_audio["t"] = maxi(0, int(_drag_val) + frames)
				else:
					tr["start"] = maxi(0, int(_drag_val) + frames)
				_changed()
			"trim_l":
				var old := int(tr["start"])
				tr["start"] = clampi(int(_drag_val) + frames, 0, _end0 - 1)
				for k: Dictionary in tr.get("keys", []):
					k["t"] = int(k["t"]) - (int(tr["start"]) - old)
				tr["len"] = _end0 - int(tr["start"])
				_changed()
			"trim":
				tr["len"] = maxi(1, int(_drag_val) + frames)
				if tr["type"] == "video":
					tr["len"] = mini(tr["len"], (tr["frames"] as Array).size())
				_changed()


func _press(p: Vector2) -> void:
	_drag_from = p
	_moved = false
	_drag = "scrub"
	_drag_val = time
	_tap = false
	var i := int((p.y - RULER + _scroll_y) / ROW)
	var rows := _rows()
	if p.y < RULER or i < 0 or i >= rows.size():
		return
	var row: Dictionary = rows[i]
	var r := _rect_of(row, i)
	if not r.grow_individual(14, 0, 14, 0).has_point(p):
		sel = -1
		_refresh()
		return
	if i == 0:
		sel = -1
		_refresh()
		main._toast("Lapisan gambar terkunci dan tidak bisa dihapus.")
		return
	_tap = true
	if row.has("clip"):
		if sel == -2 and sel_audio == row["clip"]:
			_drag = "move"
			_drag_val = row["start"]
		sel = -2
		sel_audio = row["clip"]
	else:
		var id := int(row["tr"]["id"])
		if sel == id:
			_push()
			_drag = "trim" if p.x > r.end.x - 18.0 else "move"
			if p.x < r.position.x + 18.0 and row["kind"] != "video" and r.size.x > 40.0:
				_drag = "trim_l"
			_drag_val = row["len"] if _drag == "trim" else row["start"]
			_end0 = int(row["start"]) + int(row["len"])
		sel = id
	_refresh()
