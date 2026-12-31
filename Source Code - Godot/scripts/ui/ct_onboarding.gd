class_name CtOnboarding
extends Control

signal finished(restored: bool, found: bool)

const VIDEO := "res://assets/intro_bg.ogv"
const SEMIBOLD := "res://assets/fonts/Inter-SemiBold.ttf"
const PAGES := [
	["Hi! Wellcome at CreTsu!", ""],
	["CreTsu", "CreTsu adalah aplikasi menggambar untuk membuat ilustrasi, sketsa, dan animasi sederhana langsung dari perangkatmu. Ada lapisan (layer), banyak kuas, mode animasi, serta impor/ekspor PNG, JPG, dan PSD. Semua karyamu tersimpan offline di folder CreTsu."],
	["1. Buat kanvas & menggambar", "Di galeri, ketuk + lalu pilih ukuran dan jenis (Gambar / Animasi). Geser slider di kiri untuk ukuran & opasitas kuas, ketuk lingkaran warna di kanan atas untuk memilih warna, dan ketuk ikon kuas dua kali untuk memilih kuas."],
	["2. Gestur", "Cubit dua jari untuk zoom, putar dua jari untuk memutar kanvas. Ketuk dua jari = Undo, ketuk tiga jari = Redo."],
	["3. Lapisan, animasi & simpan", "Ikon lapisan membuka panel layer, ikon film menyalakan mode animasi. Karya tersimpan otomatis tiap 5 menit (bisa diatur di Pengaturan); buka menu aksi untuk ekspor PNG / JPG / PSD."],
	["Siap mulai?", "Pilih salah satu untuk melanjutkan."],
]

var _page := 0
var _body: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if ResourceLoader.exists(VIDEO) and CtPerf.tier() < 2:
		var vp := VideoStreamPlayer.new()
		vp.stream = load(VIDEO)
		vp.expand = true
		vp.autoplay = true
		vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ar := AspectRatioContainer.new()
		ar.ratio = 1.0
		ar.stretch_mode = AspectRatioContainer.STRETCH_FIT
		ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ar.add_child(vp)
		add_child(ar)
		vp.finished.connect(func(): vp.play())
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var card := PanelContainer.new()
	var cbox := CtTheme.box(Color(CtTheme.GALLERY_BG, 0.7), 20)
	cbox.content_margin_left = 18
	cbox.content_margin_right = 18
	cbox.content_margin_top = 16
	cbox.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", cbox)
	c.add_child(card)
	_body = VBoxContainer.new()
	_body.custom_minimum_size.x = clampf(get_viewport_rect().size.x - 48.0, 280.0, 520.0)
	_body.add_theme_constant_override("separation", 14)
	card.add_child(_body)
	var src := CtDialog.label("Sources Art : x/Twitter", 12, Color(0, 0, 0, 0.5), false, false)
	src.mouse_filter = Control.MOUSE_FILTER_IGNORE
	src.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	src.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	src.grow_vertical = Control.GROW_DIRECTION_BEGIN
	src.offset_right = -16
	src.offset_bottom = -12
	add_child(src)
	_show()


func _show() -> void:
	for ch in _body.get_children():
		ch.queue_free()
		_body.remove_child(ch)
	var pg: Array = PAGES[_page]
	if _page == 0:
		var logo := CtDialog.label("CreTsu", 20, CtTheme.ACCENT, true)
		_body.add_child(logo)
	var title := CtDialog.label(CtI18n.t(pg[0]) if _page != 0 else pg[0], 34 if _page == 0 else 26, CtTheme.TXT, true)
	_body.add_child(title)
	if pg[1] != "":
		_body.add_child(CtDialog.label(CtI18n.t(pg[1]), 16, CtTheme.fg(0.7)))
	if _page == 0:
		_body.add_child(_lang_dropdown())
	if _page == PAGES.size() - 1:
		_body.add_child(_btn("User Baru", true, _new_user))
		_body.add_child(_btn("User Lama", false, _old_user))
	else:
		_body.add_child(_dots())
		_body.add_child(_btn("Lanjut", true, func():
			_page += 1
			_show()))
	if _page > 0:
		_body.add_child(_btn("Kembali", false, func():
			_page -= 1
			_show(), true))


const LANGS := [["id", "Indonesia"], ["en", "English"], ["su", "Sunda"], ["zh", "中文 (Mandarin)"], ["ja", "日本語 (Japanese)"]]


func _lang_dropdown() -> Control:
	var cur := 0
	for i in LANGS.size():
		if LANGS[i][0] == CtI18n.lang():
			cur = i
	var b := Button.new()
	b.text = "%s  ▾" % LANGS[cur][1]
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 50
	b.add_theme_font_size_override("font_size", 17)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, CtTheme.box(CtTheme.fg(0.1), 12))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, CtTheme.TXT)
	b.pressed.connect(func(): _open_lang_menu(b))
	return b


func _open_lang_menu(anchor: Control) -> void:
	var vp := get_viewport().get_visible_rect().size
	var r := anchor.get_global_rect()
	var row_h := 52.0
	var full := LANGS.size() * row_h + 8.0
	var below := vp.y - r.end.y - 12.0
	var above := r.position.y - 12.0
	var down := below >= minf(full, 200.0) or below >= above
	var h := minf(full, maxf(row_h * 2.0, below if down else above))
	var catcher := Control.new()
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(func(e: InputEvent):
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed:
			catcher.queue_free())
	add_child(catcher)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.SHEET, 14))
	panel.custom_minimum_size = Vector2(r.size.x, h)
	panel.size = Vector2(r.size.x, h)
	panel.position = Vector2(r.position.x, r.end.y + 6.0 if down else r.position.y - h - 6.0)
	catcher.add_child(panel)
	var sc := ScrollContainer.new()
	CtUi.scroller(sc)
	panel.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	for i in LANGS.size():
		var code: String = LANGS[i][0]
		var row := Button.new()
		row.text = ("✓  " if code == CtI18n.lang() else "     ") + String(LANGS[i][1])
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		row.custom_minimum_size.y = row_h
		row.add_theme_font_size_override("font_size", 17)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			row.add_theme_color_override(k, CtTheme.TXT)
		row.pressed.connect(func():
			CtSettings.set_v("lang", code)
			catcher.queue_free()
			_show())
		vb.add_child(row)


func _dots() -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	for i in PAGES.size():
		var d := Panel.new()
		d.custom_minimum_size = Vector2(8, 8)
		d.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.ACCENT if i == _page else CtTheme.fg(0.25), 4))
		h.add_child(d)
	return h


func _btn(text: String, primary: bool, cb: Callable, plain := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 52 if not plain else 40
	b.add_theme_font_size_override("font_size", 17)
	var fill := CtTheme.ACCENT if primary else (CtTheme.fg(0.0) if plain else CtTheme.fg(0.1))
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, CtTheme.box(fill, 14))
	var col := Color.WHITE if primary else (CtTheme.fg(0.55) if plain else CtTheme.ACCENT)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, col)
	b.pressed.connect(cb)
	return b


var _name := ""
var _old := false
var _found := false


func _new_user() -> void:
	CtNameFilter.ask(self, "Isi nama user", "", func(nm: String):
		if nm == "":
			_new_user()
			return
		_name = nm
		_old = false
		CtSettings.set_v("user_name", nm)
		_perm_page())


func _old_user() -> void:
	_old = true
	_perm_page()


func _clear() -> void:
	for ch in _body.get_children():
		_body.remove_child(ch)
		ch.queue_free()


func _perm_page() -> void:
	_clear()
	_body.add_child(CtDialog.label("Anuu...", 30, CtTheme.TXT, true))
	_body.add_child(CtDialog.label("Kami meminta izin dulu untuk membaca storage ya, supaya karya, kuas, dan hasil export bisa disimpan dan dibaca lagi.", 16, CtTheme.fg(0.7)))
	_body.add_child(_btn("Izinkan", true, _ask_perm))


func _ask_perm() -> void:
	if OS.get_name() != "Android":
		_after_perm()
		return
	var st := {"done": false}
	var fin := func():
		if st["done"] or not is_instance_valid(self) or not is_inside_tree():
			return
		st["done"] = true
		_after_perm()
	get_tree().on_request_permissions_result.connect(func(_p: String, _g: bool): fin.call(), CONNECT_ONE_SHOT)
	CtPaths.request_storage()
	get_tree().create_timer(20.0).timeout.connect(func(): fin.call())


func _after_perm() -> void:
	var old_root := CtPaths.fallback_dir()
	CtPaths.reset()
	if not CtPaths.using_fallback() and CtPaths.root() != old_root:
		CtPaths.copy_missing(old_root, CtPaths.root())
	CtSettings.reload()
	if _old:
		_found = CtSettings.restore_offline()
		if CtNameFilter.tampered():
			get_tree().quit()
			return
	else:
		CtSettings.set_v("user_name", _name)
	_folder_page()


func _folder_page() -> void:
	_clear()
	_body.add_child(CtDialog.label("SIP!", 30, CtTheme.TXT, true))
	_body.add_child(CtDialog.label("Sekarang mau disimpan di mana hasil export kamu dan file gambar .retsu kamu? Pilih folder lalu ketuk \"Izinkan folder ini\".", 16, CtTheme.fg(0.7)))
	_body.add_child(_btn("Pilih folder", true, func():
		CtFolderPicker.open(self, CtPaths.root(), func(d: String):
			CtSettings.set_v("export_auto_path", d)
			CtSettings.set_v("export_last_path", d)
			CtSettings.set_v("export_mode", 1)
			_perf_page(), Callable(), "Pilih folder simpan")))
	_body.add_child(_btn("Pakai folder CreTsu bawaan", false, _perf_page))


func _perf_page() -> void:
	_clear()
	_body.add_child(CtDialog.label("Performance", 28, CtTheme.TXT, true))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 300.0, 160.0, 380.0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	sc.add_child(col)
	var g := CtUi.group(col)
	CtUi.switch_row(g, "Timelapse", CtSettings.g("tl_enabled"), func(v: bool): CtSettings.set_v("tl_enabled", v))
	CtUi.switch_row(g, "Stabilizer", CtSettings.g("stab_on"), func(v: bool): CtSettings.set_v("stab_on", v))
	CtUi.switch_row(g, "GPU", CtSettings.g("gpu_brush"), func(v: bool): CtSettings.set_v("gpu_brush", v))
	var rams := [256, 512, 1024, 2048]
	col.add_child(CtDialog.label("RAM allocation", 14, CtTheme.fg(0.7), false, false))
	col.add_child(CtUi.segmented(["256 MB", "512 MB", "1 GB", "2 GB"], maxi(0, rams.find(int(CtSettings.g("ram_mb")))), func(i: int): CtSettings.set_v("ram_mb", rams[i])))
	col.add_child(CtDialog.label("CPU cores", 14, CtTheme.fg(0.7), false, false))
	col.add_child(CtUi.segmented(["1", "2", "3", "4", "5", "6", "7", "8"], CtPerf.cores() - 1, func(i: int): CtSettings.set_v("cores", i + 1)))
	_body.add_child(_btn("Next", true, _sig_page))


func _sig_page() -> void:
	_clear()
	_body.add_child(CtDialog.label("Upload your signature", 26, CtTheme.TXT, true))
	_body.add_child(CtDialog.label("Your signature is stamped on the corner of every image you export, so your work is always marked as yours. Use a transparent PNG (or a dark signature on a white background). You can change or remove it later in Settings.", 15, CtTheme.fg(0.7)))
	_body.add_child(_btn("Upload signature", true, func():
		CtIO.pick_file(self, PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Gambar"]), func(p: String):
			var err := CtSignature.import_from(p)
			if err != "":
				CtDialog.alert(self, "Gagal", CtDialog.label(err, 14, CtTheme.TXT))
			else:
				_final_page())))
	_body.add_child(_btn("I don't have signature digital image", false, func():
		CtSettings.set_v("sig_enabled", false)
		_final_page()))


func _final_page() -> void:
	_clear()
	_body.add_child(CtDialog.label("All set!", 32, CtTheme.TXT, true))
	_body.add_child(_btn("Save And Restart", true, func():
		var tree := get_tree()
		_done(_old, _found if _old else true)
		tree.create_timer(0.4).timeout.connect(func(): CtPerf.restart(tree))))


func _done(restored: bool, found: bool) -> void:
	finished.emit(restored, found)
	queue_free()
