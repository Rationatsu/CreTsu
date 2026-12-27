class_name CtBrushMaker
extends RefCounted

const FILTERS := ["Creation", "Bawaan", "Semua"]

const SECTIONS := [
	["Fade (awal / akhir goresan)", [
		["s", "Ketebalan awal", "st_thick", 0.0, 1.0], ["s", "Ketebalan akhir", "en_thick", 0.0, 1.0],
		["s", "Opasitas awal", "st_op", 0.0, 1.0], ["s", "Opasitas akhir", "en_op", 0.0, 1.0],
		["s", "Durasi awal", "st_dur", 0.01, 5.0], ["s", "Durasi akhir", "en_dur", 0.01, 5.0],
		["t", "Force fade end", "force_fade"], ["t", "Custom force fade", "cff"],
		["s", "Panjang awal", "cff_start", 0.0, 1.0], ["s", "Panjang akhir", "cff_end", 0.0, 1.0]]],
	["Blur", [
		["s", "Derajat blur", "blur_deg", 0.0, 1.0], ["s", "Blur awal", "st_blur", 0.0, 1.0],
		["s", "Blur tengah", "mid_blur", 0.0, 1.0], ["s", "Blur akhir", "en_blur", 0.0, 1.0],
		["s", "Jitter blur", "j_blur", 0.0, 1.0]]],
	["Bentuk", [
		["s", "Opasitas pola", "pat_op", 0.0, 1.0], ["t", "Saturasi opasitas", "op_sat"],
		["t", "Kurangi opasitas", "dec_op"], ["a", "Sudut awal", "init_angle", -180.0, 180.0],
		["s", "Aspek", "aspect", -1.0, 1.0], ["t", "Garis tepi (outline)", "outline"], ["s", "Tebal garis tepi", "outline_w", 0.05, 0.4], ["t", "Anti-aliasing", "aa"], ["s", "Dot", "dot", 0.0, 1.0],
		["t", "Add opacity", "add_op"], ["t", "Constant opacity", "const_op"],
		["t", "Spacing untuk < 3 px", "sp_lt3"], ["t", "Maks spacing untuk tebal 30 px", "max_sp30"]]],
	["Jitter", [
		["s", "Jitter posisi", "j_pos", 0.0, 1.0], ["t", "Posisi hanya vertikal", "j_pos_v"],
		["s", "Jitter spasi", "j_spacing", 0.0, 1.0], ["s", "Jitter sudut", "j_angle", 0.0, 1.0],
		["s", "Jitter hue", "j_hue", 0.0, 1.0], ["s", "Jitter saturasi", "j_sat", 0.0, 1.0],
		["s", "Jitter kecerahan", "j_bright", 0.0, 1.0], ["t", "Warna jitter per partikel", "j_cpp"]]],
	["Hamburan partikel", [
		["t", "Ukuran partikel absolut", "abs_ps"], ["s", "Ukuran partikel", "ps", 0.01, 1.0],
		["i", "Kepadatan partikel", "pdens", 1.0, 20.0], ["s", "Deviasi partikel", "pdev", 0.0, 1.0],
		["t", "Sudut berdasar pusat", "ang_center"], ["t", "Jitter tebal per partikel", "j_thick_pp"]]],
	["Dinamis (tekanan)", [
		["c", "Kurva tekanan → ukuran", "pc_size", 0.3, 3.0], ["c", "Kurva tekanan → opasitas", "pc_op", 0.3, 3.0]]],
	["Pengaturan", [
		["i", "Tebal minimum (px)", "min_px", 1.0, 200.0], ["i", "Tebal maksimum (px)", "max_px", 1.0, 1000.0],
		["t", "Tambah layer vektor", "vec_layer"], ["t", "Matikan prediksi goresan", "no_pred"]]],
]


static func build(host: Node, body: VBoxContainer, _canvas: DrawCanvas) -> void:
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 6)
	var filter := [0]
	var refill := func(): _fill(host, holder, filter[0])
	body.add_child(CtUi.segmented(FILTERS, 0, func(i: int):
		filter[0] = i
		refill.call()))
	var g := CtUi.group(body)
	CtUi.button_row(g, "+ Buat kuas baru", false, func(): _edit(host, CtBrushes.new_from({}), refill))
	CtUi.button_row(g, "Impor kuas (.brushset / .brush)...", false, func():
		CtIO.pick_file(host, PackedStringArray(["*.brushset, *.brush, *.zip ; Kuas"]), func(p: String):
			var r := CtProcreate.import_file(p)
			if String(r["error"]) != "":
				CtDialog.alert(host, "Gagal impor", CtDialog.label(String(r["error"]), 14, CtTheme.TXT))
			else:
				CtDialog.alert(host, "Berhasil", CtDialog.label("%d kuas ditambahkan ke set Creation." % int(r["count"]), 14, CtTheme.TXT))
				refill.call()))
	CtUi.button_row(g, "Impor kuas dari gambar kode QR (CreTsu / ibisPaint Beta)...", false, func():
		CtIO.pick_file(host, PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Gambar QR"]), func(p: String):
			var im := Image.load_from_file(p)
			var bytes := CtQr.decode(im) if im != null and not im.is_empty() else PackedByteArray()
			if CtIbis.is_ibis(bytes):
				_ibis_import(host, bytes, refill)
			else:
				_qr_import(host, bytes.get_string_from_utf8(), refill)))
	CtUi.button_row(g, "Impor kuas dari teks kode QR (tempel)...", false, func():
		CtDialog.text_input(host, "Tempel kode kuas", "", func(t: String): _qr_import(host, t, refill)))
	body.add_child(holder)
	CtUi.footnote(body, "Kuas Creation tersimpan di CreTsu/.System/Brushes. Ketuk kuas bawaan untuk membuat salinan yang bisa diubah.")
	refill.call()


static func _fill(host: Node, holder: VBoxContainer, f: int) -> void:
	for c in holder.get_children():
		c.queue_free()
	var rows: Array = []
	match f:
		0:
			rows = CtBrushes.custom()
		1:
			rows = CtBrushes._builtin()
		_:
			rows = CtBrushes.list()
	rows = rows.filter(func(x): return not CtBrushes.locked(x))
	if rows.is_empty():
		holder.add_child(CtDialog.label("Belum ada kuas Creation. Ketuk \"+ Buat kuas baru\".", 14, CtUi.DIM, false, false))
		return
	var refill := func(): _fill(host, holder, f)
	for b in rows:
		var bb: Dictionary = b
		var pc := PanelContainer.new()
		pc.custom_minimum_size.y = 52
		pc.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.06), 12))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var th := TextureRect.new()
		th.custom_minimum_size = Vector2(150, 40)
		th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		th.texture = CtBrushes.thumb(bb)
		h.add_child(th)
		var l := CtDialog.label(String(bb["name"]), 15, CtTheme.TXT, false, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
		if bb.get("custom", false):
			var tag := CtDialog.label("Creation", 12, CtTheme.ACCENT, true, false)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(tag)
		pc.add_child(CtDialog._pad(h, 8, 4, 10, 4))
		CtUi.tap(pc, func(): _edit(host, bb, refill))
		holder.add_child(pc)


static func _edit(host: Node, src: Dictionary, on_done: Callable) -> void:
	var existing: bool = src.get("custom", false)
	var d: Dictionary = src.duplicate() if existing else CtBrushes.new_from(src)
	d.erase("set")
	d.erase("custom")
	d["shape"] = CtBrushes._load_shape(d)
	for k in CtBrushes.EXTRA:
		if not d.has(k):
			d[k] = CtBrushes.EXTRA[k]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = 340
	var prev := TextureRect.new()
	prev.custom_minimum_size = Vector2(320, 84)
	prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var pp := PanelContainer.new()
	pp.add_theme_stylebox_override("panel", CtTheme.box(Color(0.06, 0.07, 0.08), 12))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	pv.add_child(prev)
	var pad := Pad.new()
	pad.d = d
	pad.custom_minimum_size = Vector2(320, 90)
	pv.add_child(pad)
	var hint := HBoxContainer.new()
	var hl := CtDialog.label("Coba goresan di sini (langsung ikut pengaturan)", 11, CtUi.DIM, false, false)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_child(hl)
	var clr := Button.new()
	clr.text = "Hapus"
	clr.focus_mode = Control.FOCUS_NONE
	clr.pressed.connect(func(): pad.clear())
	hint.add_child(clr)
	pv.add_child(hint)
	pp.add_child(pv)
	v.add_child(pp)
	var refresh := func():
		prev.texture = CtBrushes.preview(d, 320, 84)
		pad.queue_redraw()
	refresh.call()
	var name_le := LineEdit.new()
	name_le.text = String(d["name"])
	name_le.placeholder_text = "Nama kuas"
	name_le.custom_minimum_size.y = 38
	v.add_child(name_le)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(340, clampf(host.get_viewport().get_visible_rect().size.y - 480.0, 140.0, 460.0))
	CtUi.scroller(sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	sc.add_child(col)
	v.add_child(sc)
	var g := CtUi.group(col)
	CtUi.switch_row(g, "Bentuk bulat (tanpa tekstur)", bool(d.get("round", false)), func(b: bool):
		d["round"] = b
		d["shape"] = CtBrushes._load_shape(d)
		refresh.call())
	CtUi.button_row(g, "Impor bentuk dari gambar (PNG/JPG)...", false, func():
		CtIO.pick_file(host, PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Gambar"]), func(p: String):
			var fn := CtBrushes.import_shape(String(d["id"]), p)
			if fn != "":
				d["shape_png"] = fn
				d["round"] = false
				d["frames"] = 1
				d["shape"] = CtBrushes._load_shape(d)
				refresh.call()))
	CtUi.switch_row(g, "Ikuti arah goresan", bool(d.get("follow", false)), func(b: bool):
		d["follow"] = b
		refresh.call())
	var g2 := CtUi.group(col)
	var pct := func(x: float): return "%d%%" % int(x * 100)
	var rows := [
		["Ukuran bawaan", "paint_size", 0.02, 1.0], ["Opasitas bawaan", "paint_op", 0.05, 1.0],
		["Spasi", "spacing", 0.01, 1.0], ["Kekerasan (bentuk bulat)", "hardness", 0.0, 1.0],
		["Flow", "flow", 0.05, 1.0], ["Tekanan → ukuran", "p_size", 0.0, 1.0],
		["Tekanan → opasitas", "p_opacity", 0.0, 1.0], ["Stabilisasi kuas", "smooth", 0.0, 1.0],
		["Jitter ukuran", "j_size", 0.0, 1.0], ["Jitter opasitas", "j_op", 0.0, 1.0],
		["Hamburan (scatter)", "scatter", 0.0, 2.0]]
	for r in rows:
		var key: String = r[1]
		CtUi.slider_row(g2, r[0], r[2], r[3], 0.01, clampf(float(d.get(key, 0.0)), r[2], r[3]), pct, func(x: float):
			d[key] = x
			refresh.call())
	for sec in SECTIONS:
		col.add_child(CtDialog.label(String(sec[0]), 13, CtUi.DIM, true, false))
		var gs := CtUi.group(col)
		for r in sec[1]:
			var kind: String = r[0]
			var key: String = r[2]
			if kind == "t":
				CtUi.switch_row(gs, r[1], bool(d.get(key, CtBrushes.EXTRA.get(key, false))), func(b: bool):
					d[key] = b
					refresh.call())
			else:
				var lo := float(r[3])
				var hi := float(r[4])
				var stp := 1.0 if kind in ["a", "i"] else 0.01
				var fmt: Callable = pct
				if kind == "a":
					fmt = func(x: float): return "%d°" % int(x)
				elif kind == "i":
					fmt = func(x: float): return "%d" % int(x)
				elif kind == "c":
					fmt = func(x: float): return "%.1f" % x
				CtUi.slider_row(gs, r[1], lo, hi, stp, clampf(float(d.get(key, CtBrushes.EXTRA.get(key, lo))), lo, hi), fmt, func(x: float):
					d[key] = int(x) if kind == "i" else x
					refresh.call())
	col.add_child(CtDialog.label("Mode jitter warna", 13, CtUi.DIM, true, false))
	col.add_child(CtUi.segmented(["Pola", "Titik ujung", "Goresan"], int(d.get("jc_mode", 0)), func(i: int): d["jc_mode"] = i))
	col.add_child(CtDialog.label("Bentuk fade", 13, CtUi.DIM, true, false))
	col.add_child(CtUi.segmented(["Halus", "Linear"], int(d.get("fade_shape", 0)), func(i: int): d["fade_shape"] = i))
	col.add_child(CtDialog.label("Blending", 13, CtUi.DIM, true, false))
	col.add_child(CtUi.segmented(["Normal", "Kali", "Layar", "Tambah"], int(d.get("blend", 0)), func(i: int): d["blend"] = i))
	if existing:
		var g3 := CtUi.group(col)
		CtUi.button_row(g3, "Ekspor sebagai .brush", false, func():
			var msg := CtBrushes.export_file(d)
			CtDialog.alert(host, "Ekspor kuas", CtDialog.label(msg, 14, CtTheme.TXT)))
		CtUi.button_row(g3, "Ekspor sebagai kode QR", false, func(): _qr_export(host, d))
		if String(d.get("ibis_raw", "")) != "":
			CtUi.button_row(g3, "Salin data mentah ibisPaint (untuk pemetaan)", false, func():
				DisplayServer.clipboard_set(String(d["ibis_raw"])))
		CtUi.button_row(g3, "Hapus kuas ini", true, func():
			CtBrushes.delete_custom(String(d["id"]))
			on_done.call())
	CtDialog.custom(host, "Brush Maker", v, "Simpan", func():
		var nm := name_le.text.strip_edges()
		d["name"] = nm if nm != "" else "Kuas Creation"
		CtBrushes.save_custom(d)
		on_done.call())



static func _live(d: Dictionary, w: int, h: int) -> ImageTexture:
	var shape: Array = d.get("shape", [])
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var base_d := lerpf(4.0, h * 0.8, clampf(float(d.get("paint_size", 0.15)), 0.0, 1.0))
	var sp := maxf(1.0, base_d * float(d.get("spacing", 0.1)))
	var op0 := clampf(float(d.get("paint_op", 1.0)), 0.0, 1.0)
	var x := w * 0.06
	var guard := 0
	var ps := clampf(float(d.get("p_size", 0.5)), 0.0, 1.0)
	var po := clampf(float(d.get("p_opacity", 0.3)), 0.0, 1.0)
	while x < w * 0.94 and guard < 1500:
		guard += 1
		var t := (x - w * 0.06) / (w * 0.88)
		var p := sin(t * PI)
		var dd := base_d * lerpf(1.0 - ps * 0.8, 1.0, p) * (1.0 - float(d.get("j_size", 0.0)) * rng.randf())
		var op := lerpf(1.0 - po * 0.7, 1.0, p) * float(d.get("flow", 1.0)) * op0 * (1.0 - float(d.get("j_op", 0.0)) * rng.randf())
		var di := maxi(2, int(dd))
		var y := h * 0.5 + sin(t * TAU) * h * 0.2 + (rng.randf() - 0.5) * float(d.get("scatter", 0.0)) * base_d
		var st := CtBrushes._ink_stamp(shape, di, clampf(op, 0.0, 1.0), float(d.get("hardness", 0.7)))
		var dst := Vector2i(int(x - di * 0.5), int(y - di * 0.5))
		img.blend_rect(st, Rect2i(Vector2i.ZERO, st.get_size()), dst)
		x += sp
	return ImageTexture.create_from_image(img)


class Pad extends Control:
	var d: Dictionary
	var img: Image
	var tex: ImageTexture
	var last := Vector2.ZERO
	var down := false
	var rng := RandomNumberGenerator.new()

	func clear() -> void:
		img = null
		queue_redraw()

	func _ensure() -> void:
		var sz := Vector2i(maxi(8, int(size.x)), maxi(8, int(size.y)))
		if img == null or img.get_size() != sz:
			img = Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
			tex = ImageTexture.create_from_image(img)

	func _stamp(pos: Vector2) -> void:
		var base_d := lerpf(4.0, 56.0, clampf(float(d.get("paint_size", 0.15)), 0.0, 1.0))
		var dd := base_d * (1.0 - float(d.get("j_size", 0.0)) * rng.randf())
		var op := float(d.get("flow", 1.0)) * clampf(float(d.get("paint_op", 1.0)), 0.0, 1.0) * (1.0 - float(d.get("j_op", 0.0)) * rng.randf())
		var di := maxi(2, int(dd))
		var off := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * float(d.get("scatter", 0.0)) * base_d
		var st := CtBrushes._ink_stamp(d.get("shape", []), di, clampf(op, 0.0, 1.0), float(d.get("hardness", 0.7)))
		var q := pos + off - Vector2(di, di) * 0.5
		img.blend_rect(st, Rect2i(Vector2i.ZERO, st.get_size()), Vector2i(int(q.x), int(q.y)))

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			down = mb.pressed
			if down:
				_ensure()
				last = mb.position
				_stamp(last)
				tex.update(img)
				queue_redraw()
			accept_event()
		var mm := e as InputEventMouseMotion
		if mm != null and down and img != null:
			var base_d := lerpf(4.0, 56.0, clampf(float(d.get("paint_size", 0.15)), 0.0, 1.0))
			var sp := maxf(1.0, base_d * float(d.get("spacing", 0.1)))
			var dist := last.distance_to(mm.position)
			var n := int(dist / sp)
			for i in n:
				last = last.move_toward(mm.position, sp)
				_stamp(last)
			tex.update(img)
			queue_redraw()
			accept_event()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.11, 0.13), true)
		if tex != null and img != null:
			draw_texture(tex, Vector2.ZERO)


static func _qr_payload(d: Dictionary) -> String:
	var c := d.duplicate()
	for k in ["shape", "set", "custom", "shape_png", "id", "base", "ibis_raw"]:
		c.erase(k)
	c["round"] = true
	c["frames"] = 0
	for k in c.keys():
		if c[k] is float:
			c[k] = snappedf(c[k], 0.001)
	var raw := JSON.stringify(c).to_utf8_buffer()
	var z := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return "CT1:%d:%s" % [raw.size(), Marshalls.raw_to_base64(z)]


static func _qr_export(host: Node, d: Dictionary) -> void:
	var txt := _qr_payload(d)
	var q := CtQr.encode(txt.to_utf8_buffer())
	if q.is_empty():
		CtDialog.alert(host, "Ekspor QR", CtDialog.label("Data kuas terlalu besar untuk satu kode QR.", 14, CtTheme.TXT))
		return
	var card: Image = await _card(host, String(d.get("name", "Kuas")), CtQr.to_image(q, 8, 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(card)
	tr.custom_minimum_size = Vector2(300, 300.0 * card.get_height() / card.get_width())
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(tr)
	var note := "Kuas bentuk gambar diekspor sebagai bulat (gambar tidak muat di QR). Gunakan .brush untuk bentuk gambar." if not bool(d.get("round", false)) else "Bagikan gambar ini, lalu impor lewat menu Impor QR."
	v.add_child(CtDialog.label(note, 12, CtUi.DIM, false, true))
	var g := CtUi.group(v)
	CtUi.button_row(g, "Simpan gambar QR", false, func():
		var msg := CtIO.write_export(card.save_png_to_buffer(), "QR " + String(d.get("name", "kuas")), "png")
		CtDialog.alert(host, "Tersimpan", CtDialog.label(msg, 14, CtTheme.TXT)))
	CtUi.button_row(g, "Salin kode teks", false, func():
		DisplayServer.clipboard_set(txt))
	CtDialog.alert(host, CtI18n.t("Kode QR: ") + String(d.get("name", "")), v)


static func _card(host: Node, brush_name: String, qr: Image) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 28
	col.offset_right = -28
	col.offset_top = 22
	col.offset_bottom = -22
	col.add_theme_constant_override("separation", 14)
	bg.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/icon.png")
	logo.custom_minimum_size = Vector2(52, 52)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(logo)
	var t1 := Label.new()
	t1.text = "CreTsu Brush"
	t1.add_theme_font_size_override("font_size", 38)
	t1.add_theme_color_override("font_color", Color.BLACK)
	t1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(t1)
	col.add_child(head)
	var t2 := Label.new()
	t2.text = brush_name
	t2.add_theme_font_size_override("font_size", 30)
	t2.add_theme_color_override("font_color", Color.BLACK)
	t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t2)
	var quiet := Image.create(qr.get_width() + 64, qr.get_height() + 64, false, Image.FORMAT_RGB8)
	quiet.fill(Color.WHITE)
	quiet.blit_rect(qr, Rect2i(Vector2i.ZERO, qr.get_size()), Vector2i(32, 32))
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(quiet)
	tr.custom_minimum_size = Vector2(0, 440)
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	col.add_child(tr)
	var t3 := Label.new()
	t3.text = "©RationatsuDev %d CreTsu" % int(Time.get_datetime_dict_from_system()["year"])
	t3.add_theme_font_size_override("font_size", 26)
	t3.add_theme_color_override("font_color", Color.BLACK)
	col.add_child(t3)
	host.add_child(vp)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGB8)
	return img


static func _ibis_import(host: Node, bytes: PackedByteArray, done: Callable) -> void:
	var r := CtIbis.parse(bytes)
	if not bool(r.get("ok", false)):
		CtDialog.alert(host, "Gagal impor", CtDialog.label("Kode QR ibisPaint tidak bisa dibaca.", 14, CtTheme.TXT))
		return
	var d: Dictionary = r["brush"]
	CtDialog.text_input(host, "Nama kuas (ibisPaint Beta)", "ibisPaint (Beta)", func(nm: String):
		d["name"] = nm.strip_edges() if nm.strip_edges() != "" else "ibisPaint (Beta)"
		CtBrushes.save_custom(d)
		CtDialog.alert(host, "Berhasil (Beta)", CtDialog.label("Kuas ibisPaint ditambahkan. Pemetaan parameter masih sebagian, silakan sesuaikan di Brush Maker.", 14, CtTheme.TXT))
		done.call())


static func _qr_import(host: Node, txt: String, done: Callable) -> void:
	var t := txt.strip_edges()
	var err := "Kode QR tidak dikenali atau gambar tidak jelas."
	if t.begins_with("CT1:"):
		var parts := t.split(":", true, 2)
		if parts.size() == 3:
			var z := Marshalls.base64_to_raw(parts[2])
			var raw := z.decompress(int(parts[1]), FileAccess.COMPRESSION_DEFLATE)
			if raw.size() > 0:
				var r := CtBrushes.import_text(raw.get_string_from_utf8())
				if String(r["error"]) == "":
					CtDialog.alert(host, "Berhasil", CtDialog.label("Kuas ditambahkan ke set Creation.", 14, CtTheme.TXT))
					done.call()
					return
				err = String(r["error"])
	CtDialog.alert(host, "Gagal impor", CtDialog.label(err, 14, CtTheme.TXT))
