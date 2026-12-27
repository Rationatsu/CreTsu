class_name CtSignature
extends RefCounted


static func exists() -> bool:
	return FileAccess.file_exists(CtPaths.signature_file())


static func load_image() -> Image:
	var img := Image.load_from_file(CtPaths.signature_file())
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


static func import_from(path: String) -> String:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return "Gagal membuka gambar tanda tangan."
	img.convert(Image.FORMAT_RGBA8)
	var m := maxi(img.get_width(), img.get_height())
	if m > 1024:
		var k := 1024.0 / m
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var d := img.get_data()
	var has_alpha := false
	for i in range(3, d.size(), 4):
		if d[i] < 250:
			has_alpha = true
			break
	if not has_alpha:
		for i in range(0, d.size(), 4):
			var lum := maxi(d[i], maxi(d[i + 1], d[i + 2]))
			d[i + 3] = clampi(int((255 - lum) * 1.6), 0, 255)
			d[i] = 0
			d[i + 1] = 0
			d[i + 2] = 0
		img = Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
	CtPaths.ensure()
	if img.save_png(CtPaths.signature_file()) != OK:
		return "Gagal menyimpan tanda tangan."
	return ""


static func clear() -> void:
	if exists():
		DirAccess.remove_absolute(CtPaths.signature_file())


static func texture() -> Texture2D:
	var i := load_image()
	return ImageTexture.create_from_image(i) if i != null else null


class Preview extends Control:
	var base_tex: Texture2D
	var sig_tex: Texture2D
	var sx := 0.82
	var sy := 0.9
	var sw := 0.22
	var _drag := false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.8, 0.8, 0.8))
		draw_texture_rect(base_tex, r, false)
		var w := size.x * sw
		var h := w * sig_tex.get_height() / float(sig_tex.get_width())
		var c := Vector2(sx * size.x, sy * size.y)
		var sr := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
		draw_texture_rect(sig_tex, sr, false)
		draw_rect(sr, Color(0.0, 0.46, 0.99, 0.9), false, 1.5)

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if _drag:
				_move(mb.position)
		var mm := e as InputEventMouseMotion
		if mm != null and _drag:
			_move(mm.position)

	func _move(p: Vector2) -> void:
		sx = clampf(p.x / size.x, 0.0, 1.0)
		sy = clampf(p.y / size.y, 0.0, 1.0)
		queue_redraw()


static func place(host: Node, img: Image, notify: Callable, on_ok: Callable) -> void:
	notify.call("Before save, please place your signature")
	var sig := load_image()
	if sig == null:
		on_ok.call(img)
		return
	var vp := host.get_viewport().get_visible_rect().size
	var pw := minf(340.0, vp.x - 80.0)
	var ph := clampf(pw * img.get_height() / float(img.get_width()), 120.0, maxf(160.0, vp.y - 360.0))
	var prev := Preview.new()
	prev.custom_minimum_size = Vector2(pw, ph)
	prev.base_tex = ImageTexture.create_from_image(img)
	prev.sig_tex = ImageTexture.create_from_image(sig)
	prev.sx = float(CtSettings.g("sig_x"))
	prev.sy = float(CtSettings.g("sig_y"))
	prev.sw = float(CtSettings.g("sig_w"))
	prev.clip_contents = true
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.add_child(CtDialog.label("Before save, please place your signature", 14, CtUi.DIM, false))
	v.add_child(prev)
	var g := CtUi.group(v)
	var skip := [false]
	CtUi.slider_row(g, "Ukuran tanda tangan", 0.05, 0.6, 0.01, prev.sw, func(x: float): return "%d%%" % int(x * 100), func(x: float):
		prev.sw = x
		prev.queue_redraw())
	CtUi.switch_row(g, "Ekspor tanpa tanda tangan", false, func(b: bool): skip[0] = b)
	CtDialog.custom(host, "Tempatkan tanda tangan", v, "Ekspor", func():
		CtSettings.v["sig_x"] = prev.sx
		CtSettings.v["sig_y"] = prev.sy
		CtSettings.v["sig_w"] = prev.sw
		CtSettings.save_all()
		if skip[0]:
			on_ok.call(img)
			return
		var out := img.duplicate() as Image
		out.convert(Image.FORMAT_RGBA8)
		var w := maxi(1, int(out.get_width() * prev.sw))
		var h := maxi(1, int(float(sig.get_height()) * w / sig.get_width()))
		var s2 := sig.duplicate() as Image
		s2.resize(w, h, Image.INTERPOLATE_LANCZOS)
		var pos := Vector2i(int(prev.sx * out.get_width() - w * 0.5), int(prev.sy * out.get_height() - h * 0.5))
		out.blend_rect(s2, Rect2i(0, 0, w, h), pos)
		on_ok.call(out))
