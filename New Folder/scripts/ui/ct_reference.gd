class_name CtReference
extends PanelContainer

const HOLD_SEC := 1.0

var cv: DrawCanvas
var _clip: Control
var _tex: TextureRect
var _img: Image
var _img_tex: Texture2D
var _cur_img: Image
var _mode := 1
var _drag := false
var _seg: Control
var _row: HBoxContainer
var _t: Timer
var _hold: Timer
var _zoom := 1.0
var _pan := Vector2.ZERO
var _touches := {}
var _press := false
var _press_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _picking := false
var _pick_pos := Vector2.ZERO
var _rs := false


static func open(host: Control, canvas: DrawCanvas) -> CtReference:
	var r := CtReference.new()
	r.cv = canvas
	host.add_child(r)
	return r


func _ready() -> void:
	z_index = 50
	add_theme_stylebox_override("panel", CtMenu.light_box(20))
	custom_minimum_size = Vector2(200, 210)
	size = Vector2(300, 270)
	position = Vector2(12, 60)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var top := HBoxContainer.new()
	var title := CtDialog.label("Reference", 16, CtTheme.TXT, true, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(title)
	for d in [["Clear", func(): _clear()], ["Import", func(): _import()], ["✕", func(): queue_free()]]:
		var b := Button.new()
		b.text = d[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_color_override("font_color", CtTheme.ACCENT)
		b.pressed.connect(d[1])
		top.add_child(b)
	v.add_child(top)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clip.custom_minimum_size = Vector2(100, 80)
	_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	_clip.gui_input.connect(_clip_input)
	_clip.resized.connect(_apply)
	_clip.draw.connect(_draw_overlay)
	_tex = TextureRect.new()
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_tex)
	v.add_child(_clip)
	var row := HBoxContainer.new()
	_row = row
	_set_seg(0)
	var grip := Label.new()
	grip.text = "◢"
	grip.custom_minimum_size = Vector2(40, 40)
	grip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grip.add_theme_font_size_override("font_size", 22)
	grip.add_theme_color_override("font_color", CtTheme.ACCENT)
	grip.mouse_filter = Control.MOUSE_FILTER_STOP
	grip.gui_input.connect(_grip_input)
	row.add_child(grip)
	v.add_child(row)
	_mode = 0
	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = HOLD_SEC
	_hold.timeout.connect(_begin_pick)
	add_child(_hold)
	_t = Timer.new()
	_t.wait_time = 2.0
	_t.timeout.connect(_tick)
	add_child(_t)
	_t.start()
	_refresh()


func _set_seg(idx: int) -> void:
	if _seg != null and is_instance_valid(_seg):
		_row.remove_child(_seg)
		_seg.queue_free()
	_seg = CtUi.segmented(["Canvas", "Image"], idx, func(i: int):
		_mode = i
		_reset_view()
		_refresh())
	_seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.add_child(_seg)
	_row.move_child(_seg, 0)


func _tick() -> void:
	if _mode == 0 and not cv._drawing and not _picking:
		_refresh()


func _clear() -> void:
	_img = null
	_img_tex = null
	_reset_view()
	_refresh()


func _reset_view() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO


func _refresh() -> void:
	if _mode == 0:
		if cv.root != null:
			_cur_img = cv.cover_image(480)
			_tex.texture = ImageTexture.create_from_image(_cur_img)
	else:
		_cur_img = _img
		_tex.texture = _img_tex
	_apply()


func _apply() -> void:
	if _tex == null or _clip == null:
		return
	var tex := _tex.texture
	if tex == null:
		_tex.size = Vector2.ZERO
		return
	var tsz := Vector2(tex.get_size())
	var avail := _clip.size
	if tsz.x <= 0.0 or tsz.y <= 0.0 or avail.x <= 0.0 or avail.y <= 0.0:
		return
	var fit := minf(avail.x / tsz.x, avail.y / tsz.y)
	var disp := tsz * fit * _zoom
	var maxp := ((disp - avail) * 0.5).max(Vector2.ZERO)
	_pan = _pan.clamp(-maxp, maxp)
	_tex.size = disp
	_tex.position = (avail - disp) * 0.5 + _pan
	_clip.queue_redraw()


func _zoom_at(pos: Vector2, factor: float) -> void:
	if _tex == null or _tex.size.x <= 0.0:
		return
	var uv := (pos - _tex.position) / _tex.size
	_zoom = clampf(_zoom * factor, 0.3, 10.0)
	_apply()
	var avail := _clip.size
	_pan = pos - uv * _tex.size - (avail - _tex.size) * 0.5
	_apply()


func _import() -> void:
	CtIO.pick_file(self, PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Gambar"]), func(p: String):
		var im := _load_image(p)
		if im == null:
			if CtBattery.instance != null:
				CtBattery.instance.notify_info("Reference", "Gagal membuka gambar")
			return
		_img = im
		_img_tex = ImageTexture.create_from_image(im)
		_mode = 1
		_set_seg(1)
		_reset_view()
		_refresh())


func _load_image(p: String) -> Image:
	var b := FileAccess.get_file_as_bytes(p)
	var im := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if b.size() > 8:
		if b[0] == 0x89 and b[1] == 0x50:
			err = im.load_png_from_buffer(b)
		elif b[0] == 0xFF and b[1] == 0xD8:
			err = im.load_jpg_from_buffer(b)
		elif b[0] == 0x52 and b[1] == 0x49:
			err = im.load_webp_from_buffer(b)
		elif b[0] == 0x42 and b[1] == 0x4D:
			err = im.load_bmp_from_buffer(b)
	if err != OK:
		im = Image.load_from_file(p)
		if im == null:
			return null
	if im.is_empty():
		return null
	im.convert(Image.FORMAT_RGBA8)
	var m := maxi(im.get_width(), im.get_height())
	if m > 2048:
		var k := 2048.0 / m
		im.resize(maxi(1, int(im.get_width() * k)), maxi(1, int(im.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	return im


func _clip_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(mb.position, 1.15)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(mb.position, 1.0 / 1.15)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _touches.size() >= 2:
					return
				_press = true
				_press_pos = mb.position
				_last_pos = mb.position
				_hold.start(HOLD_SEC)
			else:
				_hold.stop()
				if _picking:
					_pick_pos = mb.position
					_finish_pick()
				_press = false
		_clip.accept_event()
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		_last_pos = mm.position
		if _touches.size() >= 2:
			return
		if _picking:
			_pick_pos = mm.position
			_clip.queue_redraw()
		elif _press:
			if (mm.position - _press_pos).length() > 12.0:
				_hold.stop()
				_pan += mm.relative
				_apply()
		_clip.accept_event()
	elif e is InputEventMagnifyGesture:
		var mg := e as InputEventMagnifyGesture
		_zoom_at(mg.position, mg.factor)
		_clip.accept_event()
	elif e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() >= 2:
				_hold.stop()
				_picking = false
				_press = false
				_clip.queue_redraw()
		else:
			_touches.erase(st.index)
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		if _touches.size() >= 2 and _touches.has(sd.index):
			var keys: Array = _touches.keys()
			var a0: Vector2 = _touches[keys[0]]
			var b0: Vector2 = _touches[keys[1]]
			_touches[sd.index] = sd.position
			var a1: Vector2 = _touches[keys[0]]
			var b1: Vector2 = _touches[keys[1]]
			var d0 := a0.distance_to(b0)
			var d1 := a1.distance_to(b1)
			var c0 := (a0 + b0) * 0.5
			var c1 := (a1 + b1) * 0.5
			if d0 > 4.0:
				_zoom_at(c1, d1 / d0)
			_pan += c1 - c0
			_apply()
			_clip.accept_event()
		elif _touches.has(sd.index):
			_touches[sd.index] = sd.position


func _begin_pick() -> void:
	if _cur_img == null or _touches.size() >= 2:
		return
	_picking = true
	_pick_pos = _last_pos
	_clip.queue_redraw()


func _finish_pick() -> void:
	_picking = false
	if cv != null:
		cv.color_picked.emit(Color(_sample(_pick_pos), 1.0))
	_clip.queue_redraw()


func _sample(pos: Vector2) -> Color:
	if _cur_img == null or _tex == null or _tex.size.x <= 0.0:
		return Color.BLACK
	var uv := ((pos - _tex.position) / _tex.size).clamp(Vector2.ZERO, Vector2.ONE)
	var x := clampi(int(uv.x * _cur_img.get_width()), 0, _cur_img.get_width() - 1)
	var y := clampi(int(uv.y * _cur_img.get_height()), 0, _cur_img.get_height() - 1)
	return _cur_img.get_pixel(x, y)


func _draw_overlay() -> void:
	if not _picking:
		return
	CtPin.draw(_clip, _pick_pos, _sample(_pick_pos))


func _grip_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_rs = (e as InputEventMouseButton).pressed
		accept_event()
	elif e is InputEventMouseMotion and _rs:
		var host := get_parent() as Control
		var lim := host.size - position if host != null else Vector2(4000, 4000)
		size = (size + (e as InputEventMouseMotion).relative).max(custom_minimum_size).min(lim)
		accept_event()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (e as InputEventMouseButton).pressed
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		position += (e as InputEventMouseMotion).relative
		accept_event()
