class_name CtDrafts
extends ColorRect

static var inst: CtDrafts

var main: Node
var _grid: HFlowContainer


static func open(host: Node) -> void:
	if inst != null and is_instance_valid(inst):
		inst.refresh()
		return
	var d := CtDrafts.new()
	d.main = host
	inst = d
	host.add_child(d)


static func is_video(id: String) -> bool:
	return id != "" and bool(CtStore.read_meta(id).get("video", false))


static func new_project(host: Node) -> void:
	host._new_doc("Video", Vector2i(1280, 720), true)
	CtStore._rewrite_meta(host.cur_id, func(m: Dictionary): m["video"] = true)
	host.canvas.fps = 24
	host._save_doc()
	close_list()
	CtStudio.open(host)


static func close_list() -> void:
	if inst != null and is_instance_valid(inst):
		inst.queue_free()
	inst = null


func _ready() -> void:
	color = Color("14171f")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(_button("‹ Beranda", close_list))
	var title := CtDialog.label("Draft Video", 18, Color.WHITE, true, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("+ Proyek baru", func(): new_project(main)))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(_grid)
	refresh()


func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 40)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, CtTheme.box(Color("1a1e28"), 9, Color("3a4050"), 1))
	b.pressed.connect(cb)
	return b


func refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for meta: Dictionary in CtStore.list():
		if meta.get("video", false):
			_grid.add_child(_card(meta))
	if CtStore.list().all(func(x): return not x.get("video", false)):
		_grid.add_child(CtDialog.label("Belum ada draft. Ketuk \"+ Proyek baru\".", 14, CtUi.DIM, false, false))


func _card(meta: Dictionary) -> Control:
	var id: String = meta["id"]
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 180
	var tb := TextureButton.new()
	tb.texture_normal = CtStore.thumb(id)
	tb.ignore_texture_size = true
	tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	tb.custom_minimum_size = Vector2(180, 130)
	tb.mouse_filter = Control.MOUSE_FILTER_PASS
	tb.pressed.connect(func():
		close_list()
		await main._open_doc(id)
		if main.editor.visible:
			CtStudio.open(main))
	v.add_child(tb)
	v.add_child(CtDialog.label(String(meta["name"]), 15, Color.WHITE, true, false))
	var row := HBoxContainer.new()
	row.add_child(_button("Ubah nama", func(): _rename(id, String(meta["name"]))))
	row.add_child(_button("Hapus", func(): CtDialog.confirm(main, "Hapus draft?", String(meta["name"]), "Hapus", func(): _delete(id), true)))
	v.add_child(row)
	return v


func _rename(id: String, old: String) -> void:
	var e := LineEdit.new()
	e.text = old
	e.custom_minimum_size.x = 260
	CtDialog.custom(main, "Ubah nama", e, "Simpan", func():
		if e.text.strip_edges() != "":
			CtStore.rename(id, e.text.strip_edges())
			refresh())


static func purge(id: String) -> void:
	var dirs := {}
	for tr: Dictionary in CtStore.load_doc(id).get("tracks", []):
		var fr: Array = tr.get("frames", [])
		if not fr.is_empty() and fr[0] is String:
			dirs[String(fr[0]).get_base_dir()] = true
	for d: String in dirs:
		CtVideo._rm_dir(d)
	CtStore.delete(id)


func _delete(id: String) -> void:
	purge(id)
	refresh()
