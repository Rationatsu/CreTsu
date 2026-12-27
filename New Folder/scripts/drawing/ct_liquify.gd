class_name CtLiquify
extends RefCounted

const MAX_R := 200.0


static func radius(cv) -> float:
	return clampf(cv.eff_size() * 0.5, 12.0, MAX_R)


static func begin(cv, p: Vector2) -> void:
	if int(CtSettings.g("liq_mode")) != 0:
		_apply(cv, p, Vector2.ZERO)


static func stroke(cv, a: Vector2, b: Vector2) -> void:
	var mode := int(CtSettings.g("liq_mode"))
	var r := radius(cv)
	if mode == 0:
		var d := b - a
		if d.length() < 1.0:
			return
		_apply(cv, b, d)
	else:
		if a.distance_to(b) < r * 0.12:
			return
		_apply(cv, b, Vector2.ZERO)


static func _apply(cv, c: Vector2, delta: Vector2) -> void:
	var img: Image = cv.current.image
	var W := img.get_width()
	var H := img.get_height()
	var r := radius(cv)
	var rect := Rect2i(int(c.x - r) - 1, int(c.y - r) - 1, int(r * 2.0) + 3, int(r * 2.0) + 3).intersection(Rect2i(0, 0, W, H))
	if rect.size.x < 2 or rect.size.y < 2:
		return
	var mode := int(CtSettings.g("liq_mode"))
	var st := float(CtSettings.g("liq_str"))
	var src := img.get_data()
	var dst := src.duplicate()
	var x0 := rect.position.x
	var y0 := rect.position.y
	var r2 := r * r
	for y in range(y0, y0 + rect.size.y):
		var dy := float(y) - c.y
		for x in range(x0, x0 + rect.size.x):
			var dx := float(x) - c.x
			var d2 := dx * dx + dy * dy
			if d2 >= r2:
				continue
			var f := 1.0 - sqrt(d2) / r
			f = f * f * (3.0 - 2.0 * f)
			var sx: float
			var sy: float
			if mode == 0:
				sx = float(x) - delta.x * f
				sy = float(y) - delta.y * f
			elif mode == 1:
				var k := 1.0 - st * 0.35 * f
				sx = c.x + dx * k
				sy = c.y + dy * k
			else:
				var k2 := 1.0 + st * 0.35 * f
				sx = c.x + dx * k2
				sy = c.y + dy * k2
			var ix := clampi(int(roundf(sx)), 0, W - 1)
			var iy := clampi(int(roundf(sy)), 0, H - 1)
			var so := (iy * W + ix) * 4
			var o := (y * W + x) * 4
			dst[o] = src[so]
			dst[o + 1] = src[so + 1]
			dst[o + 2] = src[so + 2]
			dst[o + 3] = src[so + 3]
	img.set_data(W, H, false, Image.FORMAT_RGBA8, dst)
	if cv.sel.active and cv._clip_src != null:
		cv.sel.clip(img, cv._clip_src, rect)
	cv._flush()


static func open_options(main) -> void:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(22))
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = minf(340.0, main.size.x - 16.0)
	v.add_theme_constant_override("separation", 8)
	v.add_child(CtDialog.label("Liquify", 20, CtTheme.TXT, true, false))
	v.add_child(CtUi.segmented(["Dorong", "Bloat", "Pinch"], int(CtSettings.g("liq_mode")), func(i: int): CtSettings.set_v("liq_mode", i)))
	var g := CtUi.group(v)
	var canvas: DrawCanvas = main.canvas
	CtUi.slider_row(g, "Ukuran kuas", 0.0, 1.0, 0.005, main.size_slider.value, func(x: float): return "%.0f px" % main._size_from(x), func(x: float):
		main.size_slider.value = x
		canvas.brush_size = main._size_from(x))
	CtUi.slider_row(g, "Kekuatan (Bloat/Pinch)", 0.1, 1.0, 0.01, float(CtSettings.g("liq_str")), func(x: float): return "%d%%" % int(x * 100.0), func(x: float): CtSettings.set_v("liq_str", x))
	v.add_child(CtDialog.label("Seret di layer aktif untuk mengubah bentuk. Ketuk/tahan untuk Bloat atau Pinch.", 12, CtUi.DIM, false, false))
	main.add_child(p)
	p.add_child(v)
	p.popup_hide.connect(p.queue_free)
	p.popup(Rect2i(Vector2i(8, 70), Vector2i(0, 0)))
