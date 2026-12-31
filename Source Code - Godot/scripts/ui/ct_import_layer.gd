class_name CtImportLayer
extends CanvasLayer

const SHADER := "res://assets/shaders/import_fx.gdshader"
const FITS := ["Pas", "Penuh", "Stretch", "Asli"]
const FILTERS := ["Asli", "Hitam Putih", "Monokrom", "Sepia", "Invert", "Noir", "Vintage", "Hangat", "Dingin", "Poster", "Line art"]

static var inst: CtImportLayer

var main: Node
var cv: DrawCanvas
var src: Image
var original: Image
var base := Vector2.ONE
var base0 := Vector2.ONE
var _mini: ImageTexture
var _sliders: VBoxContainer
var _under_img: Image
var layer_name := "Gambar"
var fit := 0
var scale_f := 1.0
var move := Vector2.ZERO
var clip := false
var opacity := 1.0
var p := {"mode": 0, "amount": 1.0, "threshold": 0.5, "brightness": 0.0, "contrast": 0.0, "saturation": 0.0}

var _mat: ShaderMaterial
var _stage: Control
var _paper: Control
var _checker: TextureRect
var _under: TextureRect
var _photo: TextureRect
var _controls: VBoxContainer
var _thumbs: Array[TextureRect] = []
var _chips: Array[PanelContainer] = []
var _busy := false


static func open(host: Node, path: String) -> void:
	var canvas: DrawCanvas = host.canvas
	if canvas == null or canvas.root == null or inst != null or not canvas.layer_room():
		return
	var tier := CtPerf.tier()
	var doc := canvas.doc_size
	var cap := clampi(int(maxi(doc.x, doc.y) * 1.5), 1024, [4096, 3072, 2048][tier])
	var job := canvas.thumb_job(mini([720, 540, 400][tier], doc.x))
	var out := [null, Vector2.ONE, null]
	await CtBusy.run(host, func():
		var im := CtIO.load_image(path)
		if im == null:
			return
		im.convert(Image.FORMAT_RGBA8)
		out[1] = Vector2(im.get_size())
		var k := float(cap) / maxi(im.get_width(), im.get_height())
		if k < 1.0:
			im.resize(maxi(1, int(im.get_width() * k)), maxi(1, int(im.get_height() * k)), Image.INTERPOLATE_BILINEAR)
		out[0] = im
		out[2] = DrawCanvas.compose_thumb(job), CtI18n.t("Membuka gambar..."))
	if inst != null:
		return
	var img: Image = out[0]
	if img == null:
		canvas.notice.emit("Gagal membuka gambar.")
		return
	var w := CtImportLayer.new()
	w.main = host
	w.cv = canvas
	w.original = img
	w.src = img
	w.base = out[1]
	w.base0 = out[1]
	w._under_img = out[2]
	w.layer_name = path.get_file().get_basename()
	w.layer = 100
	w.fit = 3 if w.base.x <= doc.x and w.base.y <= doc.y else 0
	inst = w
	host.get_tree().root.add_child(w)


func close() -> void:
	if inst == self:
		inst = null
	queue_free()


func _exit_tree() -> void:
	if inst == self:
		inst = null


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	var win := get_viewport().get_visible_rect().size
	var wide := win.x > win.y * 1.15

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var sheet := PanelContainer.new()
	var sb := CtTheme.box(CtTheme.SHEET, 20)
	sb.set_content_margin_all(10)
	sheet.add_theme_stylebox_override("panel", sb)
	var sz := Vector2(minf(win.x - 16.0, 960.0 if wide else 760.0), win.y - 16.0)
	sheet.size = sz
	sheet.position = ((win - sz) * 0.5).floor()
	add_child(sheet)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	sheet.add_child(root)

	var nav := HBoxContainer.new()
	nav.add_child(_nav_button("Batal", false, close))
	var title := CtDialog.label("Insert image as layer", 16, CtTheme.TXT, true, true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	nav.add_child(title)
	nav.add_child(_nav_button("Set as Layer", true, _apply))
	root.add_child(nav)

	var body: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	_stage = Control.new()
	_stage.clip_contents = true
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_stage)
	_paper = Control.new()
	_paper.clip_contents = true
	_paper.gui_input.connect(_on_paper_input)
	_stage.add_child(_paper)
	_checker = TextureRect.new()
	_checker.texture = cv._make_checker()
	_checker.stretch_mode = TextureRect.STRETCH_TILE
	_under = TextureRect.new()
	_under.texture = ImageTexture.create_from_image(_under_img)
	_under_img = null
	_photo = TextureRect.new()
	_photo.material = _mat
	for t: TextureRect in [_checker, _under, _photo]:
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper.add_child(t)
	_stage.resized.connect(_layout)

	var sc := ScrollContainer.new()
	sc.set_meta("h_off", true)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if wide:
		sc.custom_minimum_size.x = minf(340.0, win.x * 0.44)
	else:
		sc.size_flags_stretch_ratio = 1.2
	body.add_child(sc)
	_controls = VBoxContainer.new()
	_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.add_theme_constant_override("separation", 8)
	sc.add_child(_controls)

	_refresh_source()
	_build_controls()

	sheet.pivot_offset = sz * 0.5
	sheet.scale = Vector2(0.94, 0.94)
	sheet.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(sheet, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(sheet, "modulate:a", 1.0, 0.14)


func _nav_button(text: String, bold: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(92, 40)
	var box := CtTheme.box(CtTheme.ACCENT if bold else Color(0, 0, 0, 0), 12)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, box)
	for col in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(col, Color.WHITE if bold else CtTheme.ACCENT)
	b.pressed.connect(cb)
	return b


func _build_controls() -> void:
	for c in _controls.get_children():
		_controls.remove_child(c)
		c.queue_free()
	_thumbs.clear()
	_chips.clear()

	CtUi.header(_controls, "Ukuran gambar")
	_controls.add_child(CtUi.segmented(FITS.map(func(s): return CtI18n.t(s)), fit, func(i: int):
		fit = i
		scale_f = 1.0
		move = Vector2.ZERO
		_build_controls.call_deferred()
		_layout()))

	var row := HFlowContainer.new()
	for item in [["Putar 90°", _rotate], ["Balik ↔", _flip.bind(true)], ["Balik ↕", _flip.bind(false)], ["Reset", _reset]]:
		var b := Button.new()
		b.text = item[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 36
		var box := CtTheme.box(CtTheme.GROUP, 10)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, box)
		b.pressed.connect(item[1])
		row.add_child(b)
	_controls.add_child(row)

	CtUi.header(_controls, "Filter")
	var strip := ScrollContainer.new()
	strip.set_meta("v_off", true)
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.custom_minimum_size.y = 96
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	strip.add_child(chips)
	_controls.add_child(strip)
	if _mini == null:
		var mini_img := src.duplicate() as Image
		var k := 96.0 / maxi(mini_img.get_width(), mini_img.get_height())
		mini_img.resize(maxi(1, int(mini_img.get_width() * k)), maxi(1, int(mini_img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
		_mini = ImageTexture.create_from_image(mini_img)
	var mini_tex := _mini
	for i in FILTERS.size():
		var chip := PanelContainer.new()
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := TextureRect.new()
		t.texture = mini_tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(62, 58)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = _mat.shader
		m.set_shader_parameter("mode", i)
		t.material = m
		v.add_child(t)
		var l := CtDialog.label(CtI18n.t(FILTERS[i]), 11, CtTheme.TXT, false, true)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		chip.add_child(v)
		chips.add_child(chip)
		_chips.append(chip)
		var idx := i
		CtUi.tap(chip, func(): _set_filter(idx))
	_paint_chips()

	_sliders = VBoxContainer.new()
	_sliders.add_theme_constant_override("separation", 8)
	_controls.add_child(_sliders)
	_build_sliders()


func _build_sliders() -> void:
	for c in _sliders.get_children():
		_sliders.remove_child(c)
		c.queue_free()
	var pct := func(x: float): return "%d%%" % int(round(x))
	var signed := func(x: float): return "%+d" % int(round(x))
	var g := CtUi.group(_sliders)
	CtUi.slider_row(g, "Skala", 10, 300, 1, scale_f * 100.0, pct, func(x: float):
		scale_f = x / 100.0
		_layout())
	if int(p["mode"]) != 0:
		CtUi.slider_row(g, "Kekuatan", 0, 100, 1, p["amount"] * 100.0, pct, func(x: float): _set_p("amount", x / 100.0))
	if int(p["mode"]) in [2, 10]:
		CtUi.slider_row(g, "Ambang", 0, 100, 1, p["threshold"] * 100.0, pct, func(x: float): _set_p("threshold", x / 100.0))
	var g2 := CtUi.group(_sliders)
	CtUi.slider_row(g2, "Kecerahan", -100, 100, 1, p["brightness"] * 200.0, signed, func(x: float): _set_p("brightness", x / 200.0))
	CtUi.slider_row(g2, "Kontras", -100, 100, 1, p["contrast"] * 100.0, signed, func(x: float): _set_p("contrast", x / 100.0))
	CtUi.slider_row(g2, "Saturasi", -100, 100, 1, p["saturation"] * 100.0, signed, func(x: float): _set_p("saturation", x / 100.0))
	CtUi.slider_row(g2, "Opasitas", 1, 100, 1, opacity * 100.0, pct, func(x: float):
		opacity = x / 100.0
		_mat.set_shader_parameter("opacity", opacity))
	var g3 := CtUi.group(_sliders)
	CtUi.switch_row(g3, "Clipping ke layer bawah", clip, func(on: bool): clip = on)
	CtUi.footnote(_sliders, "Geser gambar di pratinjau untuk mengatur posisi.")


func _set_p(key: String, v: float) -> void:
	p[key] = v
	_mat.set_shader_parameter(key, v)


func _set_filter(i: int) -> void:
	p["mode"] = i
	p["amount"] = 1.0
	p["threshold"] = 0.5
	for k in p:
		_mat.set_shader_parameter(k, p[k])
	_paint_chips()
	_build_sliders.call_deferred()


func _paint_chips() -> void:
	for i in _chips.size():
		var on := i == int(p["mode"])
		var box := CtTheme.box(CtTheme.GROUP, 10, CtTheme.ACCENT if on else Color(0, 0, 0, 0), 2)
		box.set_content_margin_all(4)
		_chips[i].add_theme_stylebox_override("panel", box)


func _refresh_source() -> void:
	var prev := src
	var side: float = [1024.0, 768.0, 512.0][CtPerf.tier()]
	var k := side / maxi(src.get_width(), src.get_height())
	if k < 1.0:
		prev = src.duplicate() as Image
		prev.resize(maxi(1, int(src.get_width() * k)), maxi(1, int(src.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	_photo.texture = ImageTexture.create_from_image(prev)
	_layout()


func _rotate() -> void:
	src = src.duplicate() as Image
	src.rotate_90(CLOCKWISE)
	base = Vector2(base.y, base.x)
	_mini = null
	_refresh_source()
	_build_controls.call_deferred()


func _flip(horizontal: bool) -> void:
	_mini = null
	src = src.duplicate() as Image
	if horizontal:
		src.flip_x()
	else:
		src.flip_y()
	_refresh_source()
	_build_controls.call_deferred()


func _reset() -> void:
	src = original
	base = base0
	_mini = null
	scale_f = 1.0
	move = Vector2.ZERO
	opacity = 1.0
	clip = false
	p = {"mode": 0, "amount": 1.0, "threshold": 0.5, "brightness": 0.0, "contrast": 0.0, "saturation": 0.0}
	for k in p:
		_mat.set_shader_parameter(k, p[k])
	_mat.set_shader_parameter("opacity", 1.0)
	_refresh_source()
	_build_controls.call_deferred()


func target_rect() -> Rect2:
	var doc := Vector2(cv.doc_size)
	var img := base
	var sz := img
	match fit:
		0: sz = img * minf(doc.x / img.x, doc.y / img.y)
		1: sz = img * maxf(doc.x / img.x, doc.y / img.y)
		2: sz = doc
	sz = (sz * scale_f).round().max(Vector2.ONE)
	return Rect2(((doc - sz) * 0.5 + move).round(), sz)


func _view_k() -> float:
	var doc := Vector2(cv.doc_size)
	return maxf(0.001, minf((_stage.size.x - 12.0) / doc.x, (_stage.size.y - 12.0) / doc.y))


func _layout() -> void:
	if _stage == null or _photo == null:
		return
	var k := _view_k()
	var paper := Vector2(cv.doc_size) * k
	_paper.position = ((_stage.size - paper) * 0.5).floor()
	_paper.size = paper
	_checker.size = paper
	_under.size = paper
	var r := target_rect()
	_photo.position = r.position * k
	_photo.size = r.size * k


func _on_paper_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		move += (e as InputEventMouseMotion).relative / _view_k()
		_layout()


func _needs_fx() -> bool:
	return int(p["mode"]) != 0 or p["brightness"] != 0.0 or p["contrast"] != 0.0 or p["saturation"] != 0.0


func _apply() -> void:
	if _busy:
		return
	var r := Rect2i(target_rect())
	var vis := r.intersection(Rect2i(Vector2i.ZERO, cv.doc_size))
	if not vis.has_area():
		cv.notice.emit("Gambar di luar kanvas.")
		return
	_busy = true
	var card := CtBusy.open(main, CtI18n.t("Memasang layer..."))
	card.layer = 130
	await get_tree().process_frame
	await get_tree().process_frame
	var out := [null]
	var img := src
	await CtBusy.run(main, func():
		var k := Vector2(img.get_size()) / Vector2(r.size)
		var from := Rect2i(Vector2i((Vector2(vis.position - r.position) * k).floor()), Vector2i((Vector2(vis.size) * k).ceil()))
		from = from.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var part := img.get_region(from)
		if part.get_size() != vis.size:
			part.resize(vis.size.x, vis.size.y, Image.INTERPOLATE_LANCZOS)
		out[0] = part)
	var part: Image = out[0]
	if _needs_fx():
		part = await _render_fx(part)
	if cv.xf.active:
		cv.xf.commit()
	cv.add_image_layer(part, vis.position, layer_name, opacity, clip)
	CtBusy.close(card)
	cv.notice.emit("Diimpor sebagai layer.")
	close()


func _render_fx(img: Image) -> Image:
	var vp := SubViewport.new()
	vp.size = img.get_size()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sh := Shader.new()
	sh.code = _mat.shader.code.replace("shader_type canvas_item;", "shader_type canvas_item;\nrender_mode blend_disabled;")
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in p:
		m.set_shader_parameter(k, p[k])
	var s := Sprite2D.new()
	s.centered = false
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = m
	vp.add_child(s)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var res := vp.get_texture().get_image()
	res.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	return res
