extends CanvasLayer

const IMG := ["png", "jpg", "jpeg", "webp"]
const ALL := ["png", "jpg", "jpeg", "webp", "gif", "mp4", "mov", "webm", "mkv"]
const THUMB_DIR := "user://thumbs"


static func _scan(dir: String, exts: Array, out: Array, depth := 0) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension().to_lower() in exts:
			var p := dir.path_join(f)
			var fa := FileAccess.open(p, FileAccess.READ)
			out.append([FileAccess.get_modified_time(p), p, fa.get_length() if fa != null else 0])
	if depth < 3:
		for s in d.get_directories():
			if not s.begins_with("."):
				_scan(dir.path_join(s), exts, out, depth + 1)


const TABS := ["Kamera", "Unduhan", "Screenshots", "Karya Saya", "Referensi"]
const SORTS := ["Terbaru diubah", "Terlama diubah", "Nama A–Z", "Nama Z–A", "Ukuran terbesar", "Jenis file"]
const C_BG := Color("#111318")
const C_CARD := Color("#1b1f27")
const C_LINE := Color("#2c3340")
const C_ACC := Color("#29b6e8")
const C_BTN := Color("#0a84c6")


static func _tab_of(p: String, dl: String, dcim: String) -> int:
	var low := p.to_lower()
	if "screenshot" in low:
		return 2
	if "/cretsu/" in low:
		return 3
	if p.begins_with(dl):
		return 1
	if p.begins_with(dcim):
		return 0
	return 4


static func _sorted(list: Array, mode: int) -> Array:
	var out := list.duplicate()
	match mode:
		0: out.sort_custom(func(a, b): return a[0] > b[0])
		1: out.sort_custom(func(a, b): return a[0] < b[0])
		2: out.sort_custom(func(a, b): return String(a[1]).get_file().naturalnocasecmp_to(String(b[1]).get_file()) < 0)
		3: out.sort_custom(func(a, b): return String(a[1]).get_file().naturalnocasecmp_to(String(b[1]).get_file()) > 0)
		4: out.sort_custom(func(a, b): return a[2] > b[2])
		5: out.sort_custom(func(a, b):
			var x := String(a[1]).get_extension().to_lower()
			var y := String(b[1]).get_extension().to_lower()
			return x < y if x != y else a[0] > b[0])
	return out


static func _btn(t: String, bg: Color, border := Color.TRANSPARENT, radius := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(52, 48)
	b.add_theme_font_size_override("font_size", 18)
	_paint(b, bg, border, radius)
	return b


static func _paint(b: Button, bg: Color, border: Color, radius := 24) -> void:
	var sb := CtTheme.box(bg, radius, border, 1 if border.a > 0.0 else 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)


static func open(host: Node, exts: Array, cb: Callable, other: Callable) -> void:
	var p: CanvasLayer = (load("res://scripts/ui/ct_media.gd") as GDScript).new()
	p._exts = exts
	p._cb = cb
	p._other = other
	p.layer = 100
	host.get_tree().root.add_child(p)


static func make_thumb(path: String, mtime: int, side: int) -> Image:
	var cache := THUMB_DIR.path_join("%s_%d_%d.webp" % [path.md5_text(), mtime, side])
	if FileAccess.file_exists(cache):
		var c := Image.new()
		if c.load_webp_from_buffer(FileAccess.get_file_as_bytes(cache)) == OK:
			return c
	var img: Image = null
	var orient := 1
	if path.get_extension().to_lower() in ["jpg", "jpeg"]:
		var ex := CtExif.read(path)
		orient = ex["orient"]
		var tb: PackedByteArray = ex["thumb"]
		if not tb.is_empty():
			var t := Image.new()
			if t.load_jpg_from_buffer(tb) == OK and maxi(t.get_width(), t.get_height()) >= 150:
				img = t
	if img == null:
		img = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	var k := float(side) / maxi(img.get_width(), img.get_height())
	if k < 1.0:
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)))
	CtExif.apply(img, orient)
	img.save_webp(cache, true, 0.8)
	return img


static func _reap(tree: SceneTree, task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)


var _exts: Array
var _cb: Callable
var _other: Callable
var _files: Array = []
var _items: Array = []
var _tab := 0
var _sort_mode := 0
var _shown := 0
var _side := 320
var _page := 36
var _settle := 0
var _dirty := true
var _scan_task := -1
var _scan_out: Array = []
var _task := -1
var _job: Button
var _job_out: Array = []
var _sel_cell: Button
var _sc: ScrollContainer
var _grid: GridContainer
var _status: Label
var _count: Label
var _ok: Button
var _sort_btn: Button
var _tabs: HBoxContainer
var _check: Label
var _sb_off: StyleBoxFlat
var _sb_on: StyleBoxFlat


func _ready() -> void:
	var tier := CtPerf.tier()
	_side = [320, 240, 180][tier]
	_page = [36, 24, 18][tier]
	DirAccess.make_dir_recursive_absolute(THUMB_DIR)
	_build()
	_fit()
	_status.text = "Memindai foto..."
	var dirs: Array = []
	for kind in [OS.SYSTEM_DIR_DCIM, OS.SYSTEM_DIR_PICTURES, OS.SYSTEM_DIR_MOVIES, OS.SYSTEM_DIR_DOWNLOADS]:
		var dir := OS.get_system_dir(kind)
		if not dir in dirs:
			dirs.append(dir)
	var out := _scan_out
	var exts := _exts
	_scan_task = WorkerThreadPool.add_task(func():
		var old := DirAccess.get_files_at(THUMB_DIR)
		if old.size() > 2000:
			for f in old:
				DirAccess.remove_absolute(THUMB_DIR.path_join(f))
		for d in dirs:
			_scan(d, exts, out))


func _exit_tree() -> void:
	for t in [_scan_task, _task]:
		if t >= 0:
			_reap(get_tree(), t)
	_scan_task = -1
	_task = -1


func _build() -> void:
	var back := ColorRect.new()
	back.color = C_BG
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var page := CtDialog._pad(v, 16, 10, 16, 10)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(page)

	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Label.new()
	title.text = "Import dari Galeri"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	top.add_child(title)
	var x := _btn("✕", Color.TRANSPARENT)
	x.pressed.connect(queue_free)
	top.add_child(x)
	v.add_child(HSeparator.new())

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	v.add_child(bar)
	var tsc := ScrollContainer.new()
	tsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tsc.set_meta("v_off", true)
	tsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tsc.custom_minimum_size.y = 50
	bar.add_child(tsc)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	tsc.add_child(_tabs)
	_sort_btn = _btn("", Color.TRANSPARENT, C_LINE)
	bar.add_child(_sort_btn)
	var folder := _btn("", Color.TRANSPARENT, C_LINE)
	folder.icon = CtTheme.icon("folder-fill")
	folder.expand_icon = true
	folder.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	folder.custom_minimum_size.x = 64
	folder.tooltip_text = "Buka file manager"
	folder.pressed.connect(func():
		queue_free()
		_other.call())
	bar.add_child(folder)

	_sc = ScrollContainer.new()
	_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sc.set_meta("h_off", true)
	_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sc.scroll_deadzone = 6
	v.add_child(_sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sc.add_child(list)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	list.add_child(_grid)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 18)
	_status.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	list.add_child(_status)
	_sc.resized.connect(_fit)
	_sc.get_v_scroll_bar().value_changed.connect(func(_v: float): _dirty = true)
	v.add_child(HSeparator.new())

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 18)
	_count.add_theme_color_override("font_color", Color.WHITE)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.clip_text = true
	foot.add_child(_count)
	var cancel := _btn("Batal", Color.TRANSPARENT, C_LINE, 12)
	cancel.pressed.connect(queue_free)
	foot.add_child(cancel)
	_ok = _btn("Import", C_BTN, Color.TRANSPARENT, 12)
	_ok.pressed.connect(func():
		if _sel_cell != null:
			var path: String = _sel_cell.get_meta("p")
			queue_free()
			_cb.call(path))
	foot.add_child(_ok)

	_sb_off = CtTheme.box(C_CARD, 14, C_LINE, 1)
	_sb_on = CtTheme.box(C_CARD, 14, C_ACC, 4)
	_check = Label.new()
	_check.text = " ✓ "
	_check.add_theme_font_size_override("font_size", 20)
	_check.add_theme_color_override("font_color", Color.BLACK)
	_check.add_theme_stylebox_override("normal", CtTheme.box(C_ACC, 16))

	for i in TABS.size():
		var t := _btn(TABS[i], Color.TRANSPARENT, C_LINE)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		t.pressed.connect(func():
			_tab = i
			_show_tab())
		_tabs.add_child(t)
	var menu := PopupMenu.new()
	menu.add_theme_font_size_override("font_size", 20)
	menu.add_theme_constant_override("v_separation", 16)
	for i in SORTS.size():
		menu.add_item(SORTS[i], i)
	menu.id_pressed.connect(func(id: int):
		_sort_mode = id
		_show_tab())
	add_child(menu)
	_sort_btn.pressed.connect(func():
		var r := _sort_btn.get_global_rect()
		var k: float = get_tree().root.content_scale_factor
		menu.popup(Rect2i(Vector2i(Vector2(r.position.x, r.end.y) * k), Vector2i.ZERO)))
	_select(null)


func _fit() -> void:
	var w: float = _sc.size.x if _sc.size.x > 0.0 else get_viewport().get_visible_rect().size.x - 32.0
	_grid.columns = clampi(int((w + 12.0) / 212.0), 2, 8)
	_dirty = true
	_settle = 2


func _show_tab() -> void:
	_select(null)
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_shown = 0
	for i in _tabs.get_child_count():
		_paint(_tabs.get_child(i), Color("#27425c") if i == _tab else Color.TRANSPARENT, C_LINE)
	_sort_btn.text = String(SORTS[_sort_mode]) + "  ▾"
	var dl := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	var dcim := OS.get_system_dir(OS.SYSTEM_DIR_DCIM)
	_items = _sorted(_files.filter(func(e): return _tab_of(e[1], dl, dcim) == _tab), _sort_mode)
	_sc.scroll_vertical = 0
	_status.text = ""
	if _items.is_empty():
		_status.text = "Tidak ada media. Cek izin penyimpanan." if _files.is_empty() else "Folder ini kosong."
	_add_page()


func _add_page() -> void:
	for i in range(_shown, mini(_shown + _page, _items.size())):
		var p: String = _items[i][1]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(0, 144)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.clip_text = true
		b.set_meta("p", p)
		b.set_meta("t", _items[i][0])
		if not p.get_extension().to_lower() in IMG:
			b.text = p.get_file()
		_style(b, false)
		b.pressed.connect(_select.bind(b))
		_grid.add_child(b)
	_shown = mini(_shown + _page, _items.size())
	_settle = 2
	_dirty = true


func _style(b: Button, on: bool) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _sb_on if on else _sb_off)


func _select(b: Button) -> void:
	if _sel_cell != null and is_instance_valid(_sel_cell):
		_style(_sel_cell, false)
		_sel_cell.remove_child(_check)
	_sel_cell = b
	if b != null:
		_style(b, true)
		b.add_child(_check)
		_check.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_check.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_check.offset_right = -8
		_check.offset_top = 8
	_count.text = "1 file dipilih" if b != null else "0 file dipilih"
	_ok.disabled = b == null
	_ok.modulate.a = 0.5 if b == null else 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _check != null and is_instance_valid(_check) and _check.get_parent() == null:
		_check.free()


func _process(_d: float) -> void:
	if _scan_task >= 0:
		if WorkerThreadPool.is_task_completed(_scan_task):
			WorkerThreadPool.wait_for_task_completion(_scan_task)
			_scan_task = -1
			_files = _scan_out
			_show_tab()
		return
	if _settle > 0:
		_settle -= 1
		return
	var bar := _sc.get_v_scroll_bar()
	if _shown < _items.size() and bar.max_value - bar.page - bar.value < 400.0:
		_add_page()
		return
	_pump()


func _pump() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _job != null and is_instance_valid(_job):
			if _job_out[0] != null:
				_job.icon = ImageTexture.create_from_image(_job_out[0])
			else:
				_job.text = String(_job.get_meta("p")).get_file()
		_job_out = []
		_dirty = true
	if not _dirty:
		return
	_dirty = false
	var top := float(_sc.scroll_vertical)
	var view := _sc.size.y
	var best: Button = null
	var best_d := INF
	for c: Button in _grid.get_children():
		var y := c.position.y
		if y + c.size.y < top - view or y > top + view * 2.0:
			c.icon = null
		elif c.icon == null and c.text == "" and absf(y - top) < best_d:
			best = c
			best_d = absf(y - top)
	if best == null:
		return
	_job = best
	var out := [null]
	_job_out = out
	var path: String = best.get_meta("p")
	var mtime: int = best.get_meta("t")
	var side := _side
	_task = WorkerThreadPool.add_task(func(): out[0] = make_thumb(path, mtime, side))
