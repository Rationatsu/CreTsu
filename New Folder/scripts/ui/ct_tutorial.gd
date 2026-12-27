class_name CtTutorial
extends RefCounted

const PENDING := "user://tutorial_pending.flag"
const STEPS := [
	["Selamat datang di CreTsu!", "Ini tur singkat. Kamu bisa melewatinya kapan saja dan membukanya lagi di Pengaturan > Tentang > Tutorial."],
	["1. Buat kanvas", "Di galeri, ketuk + lalu pilih ukuran dan jenis (Gambar / Animasi). Ketuk karya untuk membukanya."],
	["2. Menggambar", "Slider di kiri mengatur ukuran & opasitas kuas. Lingkaran warna di kanan atas memilih warna. Ketuk ikon kuas dua kali untuk memilih kuas."],
	["3. Menambah teks", "Pilih tool Teks, ketuk di mana saja pada kanvas, lalu ketuk tombol \"Tambahkan teks di sini?\". Teks dibuat sebagai layer baru."],
	["4. Layer & animasi", "Ikon lapisan membuka panel layer. Ikon film menyalakan mode animasi. Ekspor animasi bisa diberi watermark dengan ukuran yang bisa kamu atur."],
	["5. Musik & Asset", "Ikon disc di tengah atas membuka pemutar musik. Asset Hub berisi font, brush, dan template; yang sudah dipasang ada di tab Terpasang."],
	["6. Gestur", "Cubit dua jari = zoom, putar dua jari = putar kanvas. Ketuk dua jari = Undo, ketuk tiga jari = Redo."],
	["Selesai!", "Selamat berkarya. Semua karyamu tersimpan offline di folder CreTsu."],
]


static func pending() -> bool:
	return FileAccess.file_exists(PENDING)


static func set_pending() -> void:
	var f := FileAccess.open(PENDING, FileAccess.WRITE)
	if f != null:
		f.store_8(1)


static func mark_done() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))


static func open(host: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 95
	host.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.55)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(cc)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.SHEET, 22))
	cc.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	var vs := host.get_viewport().get_visible_rect().size
	body.custom_minimum_size.x = clampf(vs.x - 64.0, 260.0, 440.0)
	card.add_child(CtDialog._pad(body, 18, 16, 18, 16))
	var st := {"i": 0}
	st["show"] = func():
		for c in body.get_children():
			body.remove_child(c)
			c.queue_free()
		var i: int = st["i"]
		var step: Array = STEPS[i]
		body.add_child(CtDialog.label(CtI18n.t(step[0]), 24, CtTheme.TXT, true, false))
		body.add_child(CtDialog.label(CtI18n.t(step[1]), 16, CtTheme.fg(0.7), false, false))
		var dots := HBoxContainer.new()
		dots.alignment = BoxContainer.ALIGNMENT_CENTER
		dots.add_theme_constant_override("separation", 8)
		for k in STEPS.size():
			var d := Panel.new()
			d.custom_minimum_size = Vector2(8, 8)
			d.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.ACCENT if k == i else CtTheme.fg(0.25), 4))
			dots.add_child(d)
		body.add_child(dots)
		var last := i == STEPS.size() - 1
		body.add_child(_btn("Mulai berkarya" if last else "Lanjut", true, func():
			if last:
				mark_done()
				layer.queue_free()
			else:
				st["i"] = i + 1
				(st["show"] as Callable).call()))
		if not last:
			body.add_child(_btn("Lewati", false, func():
				mark_done()
				layer.queue_free()))
	(st["show"] as Callable).call()


static func _btn(text: String, primary: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 48
	b.add_theme_font_size_override("font_size", 17)
	var fill := CtTheme.ACCENT if primary else CtTheme.fg(0.1)
	for sn in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(sn, CtTheme.box(fill, 14))
	var col := Color.WHITE if primary else CtTheme.ACCENT
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, col)
	b.pressed.connect(cb)
	return b
