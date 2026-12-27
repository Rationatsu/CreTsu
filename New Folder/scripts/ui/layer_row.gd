class_name LayerRow
extends Control

signal tapped(layer: CtLayer, kind: String, ctrl: bool)
signal blend_pressed(layer: CtLayer, anchor: Control)
signal visible_toggled(layer: CtLayer, on: bool)
signal action(layer: CtLayer, act: String)
signal chevron(layer: CtLayer)
signal lifted(layer: CtLayer)
signal dragged(layer: CtLayer, gy: float)
signal dropped(layer: CtLayer, gy: float)

const ACTION_W := 76.0

var layer: CtLayer
var kind := "layer"
var scroll: ScrollContainer
var _content: PanelContainer
var _actions: HBoxContainer
var _indicator: ColorRect
var _timer: Timer
var _open_w := 0.0
var _pressed := false
var _swiping := false
var _scrolling := false
var _lift := false
var _press_pos := Vector2.ZERO
var _start_x := 0.0


func setup(l: CtLayer, k: String, depth: int, st: Dictionary, vis_on: bool) -> void:
	layer = l
	kind = k
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	custom_minimum_size.y = {"layer": 62, "group": 48, "mask": 50}[k]
	var acts: Array = []
	if k == "mask":
		acts = [["delmask", "Hapus", CtTheme.DANGER]]
	else:
		acts = [["lock", "Buka" if l.locked else "Kunci", CtTheme.SWIPE], ["dup", "Duplikat", CtTheme.SWIPE], ["del", "Hapus", CtTheme.DANGER]]
	_open_w = ACTION_W * acts.size()
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 0)
	_actions.anchor_left = 1.0
	_actions.anchor_right = 1.0
	_actions.anchor_top = 0.0
	_actions.anchor_bottom = 1.0
	_actions.offset_left = -_open_w
	_actions.visible = false
	for a in acts:
		var b := Button.new()
		b.text = a[1]
		b.custom_minimum_size.x = ACTION_W
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var id: String = a[0]
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, CtTheme.box(a[2], 0))
		b.add_theme_color_override("font_color", CtTheme.TXT)
		b.pressed.connect(func():
			_set_x(0.0)
			action.emit(layer, id))
		_actions.add_child(b)
	add_child(_actions)
	_content = PanelContainer.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := CtTheme.ROW
	if st.get("selected", false):
		bg = CtTheme.ROW_SEL
	elif st.get("picked", false):
		bg = CtTheme.ROW_PICK
	elif st.get("owner", false):
		bg = CtTheme.ROW_OWNER
	_content.add_theme_stylebox_override("panel", CtTheme.box(bg, 8))
	add_child(_content)
	var ink := CtTheme.TXT if (st.get("selected", false) or st.get("picked", false)) else CtTheme.INK
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	_content.add_child(h)
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.custom_minimum_size.x = 6 + depth * 21 + (18 if l.clipped and k != "mask" else 0)
	h.add_child(pad)
	if l.clipped and k != "mask":
		var ci := TextureRect.new()
		ci.texture = CtTheme.icon("fittocanvas")
		ci.custom_minimum_size = Vector2(14, 14)
		ci.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ci.modulate = ink
		ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ci.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ci)
	if k == "group":
		var cb := Button.new()
		cb.flat = true
		cb.icon = CtTheme.icon("menuchevron")
		cb.add_theme_constant_override("icon_max_width", 14)
		cb.custom_minimum_size = Vector2(30, 30)
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cb.rotation_degrees = 0 if not l.expanded else 90
		cb.pivot_offset = Vector2(15, 15)
		cb.pressed.connect(func(): chevron.emit(layer))
		h.add_child(cb)
	else:
		h.add_child(_thumb(l, k))
	var nv := VBoxContainer.new()
	nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.add_theme_constant_override("separation", 0)
	var nl := Label.new()
	nl.text = "Mask" if k == "mask" else l.name
	nl.clip_text = true
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nl.add_theme_color_override("font_color", CtTheme.INK_DIM if (l.locked and not st.get("selected", false)) else ink)
	nv.add_child(nl)
	var tag := ""
	if k != "mask":
		if l.is_reference:
			tag = "Referensi"
		elif l.locked:
			tag = "Terkunci"
		elif l.alpha_lock:
			tag = "Alpha lock"
		elif l.is_vector:
			tag = "Vector"
	if tag != "":
		var tl := Label.new()
		tl.text = tag
		tl.add_theme_font_size_override("font_size", 12)
		tl.add_theme_color_override("font_color", ink)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nv.add_child(tl)
	h.add_child(nv)
	if k != "mask":
		var bb := Button.new()
		bb.text = CtTheme.blend_code(l.blend)
		bb.custom_minimum_size = Vector2(42, 40)
		bb.flat = true
		bb.add_theme_color_override("font_color", ink)
		bb.add_theme_color_override("font_hover_color", CtTheme.TXT)
		bb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bb.pressed.connect(func(): blend_pressed.emit(layer, bb))
		h.add_child(bb)
	var ck := CtCheck.new()
	ck.ink = ink
	ck.checked = vis_on
	ck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ck.toggled.connect(func(on: bool): visible_toggled.emit(layer, on))
	h.add_child(ck)
	var tail := Control.new()
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.custom_minimum_size.x = 4
	h.add_child(tail)
	_indicator = ColorRect.new()
	_indicator.color = CtTheme.ACCENT
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicator.visible = false
	add_child(_indicator)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_long_press)
	add_child(_timer)


func _thumb(l: CtLayer, k: String) -> Control:
	var holder := PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(44, 40) if k != "mask" else Vector2(40, 36)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_theme_stylebox_override("panel", CtTheme.box(Color(0.86, 0.86, 0.88), 4))
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = l.mask_texture if k == "mask" else l.texture
	holder.add_child(tr)
	return holder


func set_drop(mode: String) -> void:
	_indicator.visible = mode != ""
	if mode == "above":
		_indicator.position = Vector2(0, 0)
		_indicator.size = Vector2(size.x, 3)
	elif mode == "below":
		_indicator.position = Vector2(0, size.y - 3)
		_indicator.size = Vector2(size.x, 3)
	elif mode == "into":
		_indicator.position = Vector2(0, 0)
		_indicator.size = size
		_indicator.color = Color(CtTheme.ACCENT, 0.3)
		return
	_indicator.color = CtTheme.ACCENT


func _set_x(x: float) -> void:
	_content.position.x = x
	_actions.visible = x < -0.5


func _slide_to(x: float) -> void:
	var tw := create_tween()
	tw.tween_method(_set_x, _content.position.x, x, 0.14)


func _on_long_press() -> void:
	if _pressed and not _swiping and not _scrolling:
		_lift = true
		modulate.a = 0.5
		lifted.emit(layer)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			_pressed = true
			_swiping = false
			_scrolling = false
			_lift = false
			_press_pos = mb.position
			_start_x = _content.position.x
			_timer.start(0.5)
		else:
			_timer.stop()
			if not _pressed:
				return
			_pressed = false
			if _lift:
				_lift = false
				modulate.a = 1.0
				dropped.emit(layer, get_global_mouse_position().y)
			elif _swiping:
				_slide_to(-_open_w if _content.position.x < -_open_w * 0.4 else 0.0)
			elif not _scrolling:
				if _content.position.x < -1.0:
					_slide_to(0.0)
				else:
					tapped.emit(layer, kind, mb.ctrl_pressed or mb.shift_pressed)
	elif e is InputEventMouseMotion and _pressed:
		var mm := e as InputEventMouseMotion
		if _lift:
			dragged.emit(layer, get_global_mouse_position().y)
			return
		var d := mm.position - _press_pos
		if not _swiping and not _scrolling and d.length() > 10.0:
			_timer.stop()
			if absf(d.x) > absf(d.y):
				_swiping = true
			else:
				_scrolling = true
		if _swiping:
			_set_x(clampf(_start_x + d.x, -_open_w, 0.0))
		elif _scrolling and scroll != null:
			scroll.scroll_vertical -= int(mm.relative.y)
