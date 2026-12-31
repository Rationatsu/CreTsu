class_name CtShapes
extends RefCounted

const HOLD_MS := 500
const SHAPE_NAMES := ["Garis", "Persegi", "Elips", "Panah", "Segitiga"]
const GRAD_NAMES := ["Linear", "Radial"]

var cv
var kind := ""
var active := false
var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _mv := Vector2.ZERO
var _t_move := 0
var _busy := false


func press(p: Vector2, k: String) -> void:
	if _busy:
		return
	kind = k
	active = true
	_a = p
	_b = p
	_mv = p
	_t_move = Time.get_ticks_msec()


func drag(p: Vector2) -> void:
	if not active:
		return
	_b = p
	if p.distance_to(_mv) > 3.0 / maxf(cv.zoom, 0.05):
		_mv = p
		_t_move = Time.get_ticks_msec()


func cancel() -> void:
	active = false


func _snapped() -> bool:
	return active and Time.get_ticks_msec() - _t_move >= HOLD_MS and _a.distance_to(_b) > 4.0


func _target() -> Vector2:
	if not _snapped():
		return _b
	var d := _b - _a
	var sk := int(CtSettings.g("shape_kind"))
	if kind == "grad" or (kind == "shape" and (sk == 0 or sk == 3)):
		var ang := roundf(d.angle() / (PI / 12.0)) * (PI / 12.0)
		return _a + Vector2.from_angle(ang) * d.length()
	var m := maxf(absf(d.x), absf(d.y))
	return _a + Vector2(signf(d.x) * m, signf(d.y) * m)


static func shape_parts(sk: int, a: Vector2, b: Vector2) -> Array:
	var out: Array = []
	var r := Rect2(a, Vector2.ZERO).expand(b)
	match sk:
		0:
			out.append({"pts": PackedVector2Array([a, b]), "closed": false})
		1:
			out.append({"pts": PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), "closed": true})
		2:
			var pts := PackedVector2Array()
			var c := r.get_center()
			for i in 72:
				var t := TAU * i / 72.0
				pts.append(c + Vector2(cos(t) * r.size.x * 0.5, sin(t) * r.size.y * 0.5))
			out.append({"pts": pts, "closed": true})
		3:
			out.append({"pts": PackedVector2Array([a, b]), "closed": false})
			var d := b - a
			var L := d.length()
			if L > 1.0:
				var u := d / L
				var hl := clampf(L * 0.25, 10.0, 120.0)
				out.append({"pts": PackedVector2Array([b - u.rotated(0.5) * hl, b, b - u.rotated(-0.5) * hl]), "closed": false})
		4:
			out.append({"pts": PackedVector2Array([Vector2(r.get_center().x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), "closed": true})
	return out


class ShapeNode extends Node2D:
	var parts: Array
	var col: Color
	var width: float
	var fill: bool

	func _draw() -> void:
		for p in parts:
			var pts: PackedVector2Array = p["pts"]
			if p["closed"]:
				if fill and pts.size() >= 3:
					draw_colored_polygon(pts, col)
				else:
					var cl := pts.duplicate()
					cl.append(pts[0])
					draw_polyline(cl, col, width, true)
			else:
				draw_polyline(pts, col, width, true)
				draw_circle(pts[0], width * 0.5, col)
				draw_circle(pts[pts.size() - 1], width * 0.5, col)


static func render(cv, node: Node2D) -> Image:
	var vp := SubViewport.new()
	vp.size = cv.doc_size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(node)
	cv.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	return img


func release() -> void:
	if not active:
		return
	var b := _target()
	var a := _a
	var k := kind
	active = false
	if a.distance_to(b) < 2.0:
		return
	_busy = true
	var img: Image = null
	if k == "grad":
		img = _grad_image(a, b)
	else:
		var n := ShapeNode.new()
		n.parts = shape_parts(int(CtSettings.g("shape_kind")), a, b)
		n.col = Color(cv.color, cv.brush_opacity)
		n.width = maxf(1.0, cv.eff_size())
		n.fill = bool(CtSettings.g("shape_fill")) and int(CtSettings.g("shape_kind")) != 0
		img = await render(cv, n)
	if img != null and cv.current != null and is_instance_valid(cv):
		apply_image(cv, img)
	_busy = false
	cv.queue_redraw()


func _grad_image(a: Vector2, b: Vector2) -> Image:
	var w: int = cv.doc_size.x
	var h: int = cv.doc_size.y
	var s := maxi(w, h)
	var c1 := Color(cv.color, cv.brush_opacity)
	var c2 := Color(c1.r, c1.g, c1.b, 0.0)
	if int(CtSettings.g("grad_mode")) == 1:
		c2 = Color(CtSettings.g("grad_c2"))
	var gr := Gradient.new()
	gr.set_color(0, c1)
	gr.set_color(1, c2)
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.width = s
	gt.height = s
	gt.fill = GradientTexture2D.FILL_RADIAL if int(CtSettings.g("grad_kind")) == 1 else GradientTexture2D.FILL_LINEAR
	gt.fill_from = a / float(s)
	gt.fill_to = b / float(s)
	var img := gt.get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img.get_region(Rect2i(0, 0, w, h))


static func apply_image(cv, img: Image) -> void:
	var l: CtLayer = cv.current
	if l == null or l.is_group or l.locked:
		return
	cv._push(cv._make_px_entry(l, false, l.image))
	var snap: Image = cv._entry_img(cv._undo.back())
	cv.sel.ensure_inv()
	l.image.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	if cv.sel.active:
		cv.sel.clip(l.image, snap, Rect2i(Vector2i.ZERO, l.image.get_size()))
	l.texture.update(l.image)
	cv._request_render()
	cv.painted.emit()
	cv.stroke_ended.emit()


func draw_preview(c: Control) -> void:
	if not active:
		return
	var b := _target()
	var sa: Vector2 = cv.to_screen(_a)
	var sb: Vector2 = cv.to_screen(b)
	var col := Color(cv.color, 0.9)
	if kind == "grad":
		c.draw_line(sa, sb, Color(0, 0, 0, 0.8), 3.0, true)
		c.draw_line(sa, sb, Color.WHITE, 1.5, true)
		if int(CtSettings.g("grad_kind")) == 1:
			c.draw_arc(sa, sa.distance_to(sb), 0.0, TAU, 64, Color(1, 1, 1, 0.7), 1.5, true)
		c.draw_circle(sa, 6.0, Color.WHITE)
		c.draw_circle(sb, 6.0, col)
	else:
		var sk := int(CtSettings.g("shape_kind"))
		var fill := bool(CtSettings.g("shape_fill")) and sk != 0
		var wpx := maxf(1.0, cv.eff_size() * cv.zoom)
		for p in shape_parts(sk, _a, b):
			var pts := PackedVector2Array()
			for q in p["pts"]:
				pts.append(cv.to_screen(q))
			if p["closed"]:
				if fill and pts.size() >= 3:
					c.draw_colored_polygon(pts, Color(col, 0.6))
				pts.append(pts[0])
			c.draw_polyline(pts, col, wpx, true)
	if _snapped():
		c.draw_string(ThemeDB.fallback_font, sb + Vector2(12, -12), "QuickShape", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	c.queue_redraw()



static func open_options(main, which: String) -> void:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(22))
	var w := minf(340.0, main.size.x - 16.0)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = w
	v.add_theme_constant_override("separation", 8)
	v.add_child(CtDialog.label({"grad": "Gradient", "shape": "Shape", "text": "Text"}[which], 20, CtTheme.TXT, true, false))
	var canvas: DrawCanvas = main.canvas
	var g := CtUi.group(v)
	if which == "grad":
		v.add_child(CtUi.segmented(GRAD_NAMES, int(CtSettings.g("grad_kind")), func(i: int): CtSettings.set_v("grad_kind", i)))
		v.add_child(CtUi.segmented(["Warna → Transparan", "Warna → Warna 2"], int(CtSettings.g("grad_mode")), func(i: int): CtSettings.set_v("grad_mode", i)))
		var cp := ColorPickerButton.new()
		cp.color = Color(CtSettings.g("grad_c2"))
		cp.custom_minimum_size.y = 36
		cp.edit_alpha = false
		cp.color_changed.connect(func(c: Color): CtSettings.set_v("grad_c2", c))
		v.add_child(CtDialog.label("Warna 2", 13, CtUi.DIM, false, false))
		v.add_child(cp)
		v.add_child(CtDialog.label("Seret di kanvas dari titik awal ke titik akhir. Tahan sebentar di akhir untuk mengunci sudut 15°.", 12, CtUi.DIM, false, false))
	elif which == "shape":
		v.add_child(CtUi.segmented(SHAPE_NAMES, int(CtSettings.g("shape_kind")), func(i: int): CtSettings.set_v("shape_kind", i)))
		CtUi.switch_row(g, "Isi (fill)", CtSettings.g("shape_fill"), func(on: bool): CtSettings.set_v("shape_fill", on))
		CtUi.slider_row(g, "Ketebalan garis", 0.0, 1.0, 0.005, main.size_slider.value, func(x: float): return "%.1f px" % main._size_from(x), func(x: float):
			main.size_slider.value = x
			canvas.brush_size = main._size_from(x))
		v.add_child(CtDialog.label("QuickShape: tahan sebentar di akhir seretan agar garis/panah terkunci ke 15°, atau persegi/elips/segitiga jadi proporsional.", 12, CtUi.DIM, false, false))
	else:
		v.add_child(CtDialog.label("Ketuk kanvas untuk menaruh teks. Teks dibuat sebagai layer baru.", 12, CtUi.DIM, false, false))
	CtUi.slider_row(g, "Opasitas", 0.02, 1.0, 0.01, main.op_slider.value, func(x: float): return "%d%%" % int(x * 100.0), func(x: float):
		main.op_slider.value = x
		canvas.brush_opacity = maxf(0.02, x))
	main.add_child(p)
	p.add_child(v)
	p.popup_hide.connect(p.queue_free)
	p.popup(Rect2i(Vector2i(8, 70), Vector2i(0, 0)))



static func font_for(path: String, bold: bool) -> Font:
	if path != "" and FileAccess.file_exists(path):
		var ff := FontFile.new()
		ff.data = FileAccess.get_file_as_bytes(path)
		return ff
	return load("res://assets/fonts/Inter-SemiBold.ttf" if bold else "res://assets/fonts/Inter-Regular.ttf")


static var _tp: Control


static func text_prompt(cv, local: Vector2, pos: Vector2) -> void:
	if is_instance_valid(_tp):
		_tp.queue_free()
	var panel := PanelContainer.new()
	var psb := CtTheme.box(Color(0.33, 0.33, 0.33, 0.92), 18)
	psb.content_margin_left = 10
	psb.content_margin_right = 10
	psb.content_margin_top = 10
	psb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", psb)
	var b := Button.new()
	b.text = "Tambahkan teks di sini?"
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	for st in ["normal", "hover", "pressed"]:
		var sb := CtTheme.box(Color(0.91, 0.91, 0.91), 10)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color(0.07, 0.07, 0.07))
	panel.add_child(b)
	cv.add_child(panel)
	var sz: Vector2 = panel.get_combined_minimum_size()
	panel.size = sz
	var x := clampf(local.x - sz.x * 0.5, 4.0, maxf(4.0, cv.size.x - sz.x - 4.0))
	var up := local.y - sz.y - 22.0 >= 4.0
	panel.position = Vector2(x, local.y - sz.y - 18.0 if up else local.y + 18.0)
	var tipx := clampf(local.x - x, 22.0, sz.x - 22.0)
	panel.draw.connect(func():
		var base := Color(0.33, 0.33, 0.33, 0.92)
		if up:
			panel.draw_colored_polygon(PackedVector2Array([Vector2(tipx - 12.0, sz.y - 2.0), Vector2(tipx + 12.0, sz.y - 2.0), Vector2(tipx, sz.y + 12.0)]), base)
		else:
			panel.draw_colored_polygon(PackedVector2Array([Vector2(tipx - 12.0, 2.0), Vector2(tipx + 12.0, 2.0), Vector2(tipx, -12.0)]), base))
	_tp = panel
	b.pressed.connect(func():
		panel.queue_free()
		text_at(cv, pos))
	cv.get_tree().create_timer(6.0).timeout.connect(func():
		if is_instance_valid(panel):
			panel.queue_free())


static func text_at(cv, pos: Vector2) -> void:
	var st := {"text": "", "size": int(CtSettings.g("txt_size")), "space": float(CtSettings.g("txt_space")), "align": int(CtSettings.g("txt_align")), "font": String(CtSettings.g("txt_font"))}
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 300
	v.add_theme_constant_override("separation", 8)
	var te := TextEdit.new()
	te.custom_minimum_size = Vector2(280, 90)
	te.placeholder_text = "Ketik teks..."
	te.text_changed.connect(func(): st["text"] = te.text)
	v.add_child(te)
	var g := CtUi.group(v)
	CtUi.slider_row(g, "Ukuran", 12.0, 600.0, 1.0, float(st["size"]), func(x: float): return "%d px" % int(x), func(x: float): st["size"] = int(x))
	CtUi.slider_row(g, "Spasi huruf", -5.0, 40.0, 0.5, float(st["space"]), func(x: float): return "%.1f" % x, func(x: float): st["space"] = x)
	v.add_child(CtUi.segmented(["Kiri", "Tengah", "Kanan"], int(st["align"]), func(i: int): st["align"] = i))
	var fl := CtDialog.label("Font: " + ("Inter" if st["font"] == "" else String(st["font"]).get_file()), 13, CtUi.DIM, false, false)
	v.add_child(fl)
	var inst := CtAssets.installed_fonts()
	if not inst.is_empty():
		var names: Array = ["Inter (bawaan)"]
		var sel := 0
		for i in inst.size():
			names.append(String(inst[i]).get_file())
			if inst[i] == st["font"]:
				sel = i + 1
		CtUi.choice_row(cv, g, "Font terpasang", names, sel, func(i: int):
			st["font"] = "" if i == 0 else inst[i - 1]
			fl.text = "Font: " + ("Inter" if i == 0 else String(inst[i - 1]).get_file()))
	CtUi.button_row(g, "Import font (.ttf / .otf)", false, func():
		CtIO.pick_file(cv, PackedStringArray(["*.ttf, *.otf ; Font"]), func(pth: String):
			var dir := CtPaths.system_dir().path_join("Fonts")
			DirAccess.make_dir_recursive_absolute(dir)
			var dst := dir.path_join(pth.get_file())
			var f := FileAccess.open(dst, FileAccess.WRITE)
			if f != null:
				f.store_buffer(FileAccess.get_file_as_bytes(pth))
				f.close()
				st["font"] = dst
				fl.text = "Font: " + dst.get_file()))
	if String(st["font"]) != "":
		CtUi.button_row(g, "Pakai font bawaan", false, func():
			st["font"] = ""
			fl.text = "Font: Inter")
	CtDialog.custom(cv, "Teks", v, "Tambah", func():
		var txt: String = st["text"]
		if txt.strip_edges() == "":
			return
		CtSettings.set_v("txt_size", st["size"])
		CtSettings.set_v("txt_space", st["space"])
		CtSettings.set_v("txt_align", st["align"])
		CtSettings.set_v("txt_font", st["font"])
		_commit_text(cv, pos, st))


static func _commit_text(cv, pos: Vector2, st: Dictionary) -> void:
	var fv := FontVariation.new()
	fv.base_font = font_for(String(st["font"]), false)
	fv.spacing_glyph = int(round(float(st["space"])))
	var ls := LabelSettings.new()
	ls.font = fv
	ls.font_size = int(st["size"])
	ls.font_color = Color(cv.color, cv.brush_opacity)
	var lb := Label.new()
	lb.label_settings = ls
	lb.text = st["text"]
	lb.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][int(st["align"])]
	lb.reset_size()
	var sz := lb.get_combined_minimum_size()
	lb.size = sz
	var ox := 0.0 if int(st["align"]) == 0 else (-sz.x * 0.5 if int(st["align"]) == 1 else -sz.x)
	lb.position = pos + Vector2(ox, -sz.y * 0.5)
	var holder := Node2D.new()
	holder.add_child(lb)
	var img: Image = await render(cv, holder)
	cv._begin_change()
	var n := CtLayer.new("Teks", false, cv.doc_size, Color(0, 0, 0, 0))
	n.image.copy_from(img)
	n.texture.update(n.image)
	cv._insert_above(cv.current, n)
	cv.current = n
	cv._after_struct()
