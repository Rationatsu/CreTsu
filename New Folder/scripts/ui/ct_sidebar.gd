class_name CtSideBar
extends PanelContainer

enum Pos { LEFT, RIGHT, BOTTOM }

const SCALE_MIN := 0.6
const SCALE_MAX := 1.6

var size_slider: CtVSlider
var op_slider: CtVSlider
var pick: Button
var pick_box: CenterContainer
var undo: Button
var redo: Button
var _pick_hold: Control
var _body: BoxContainer
var _sig := ""


func setup(s: CtVSlider, o: CtVSlider, pick_btn: Button, u: Button, r: Button) -> void:
	size_slider = s
	op_slider = o
	pick = pick_btn
	undo = u
	redo = r
	pick_box = CenterContainer.new()
	_pick_hold = Control.new()
	_pick_hold.add_child(pick)
	pick_box.add_child(_pick_hold)
	pick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func pos_setting() -> int:
	return clampi(int(CtSettings.g("side_pos")), 0, 2)


static func scale_setting() -> float:
	return clampf(float(CtSettings.g("side_size")), SCALE_MIN, SCALE_MAX)


func arrange(avail: Vector2) -> void:
	var pos := pos_setting()
	var k := scale_setting()
	if pos != Pos.BOTTOM:
		k = minf(k, maxf(0.5, avail.y / 262.0))
	var sig := "%d|%.3f|%d|%d|%s" % [pos, k, int(avail.x), int(avail.y), CtTheme.current]
	if sig == _sig:
		return
	_sig = sig
	_detach()
	for b: Button in [undo, redo]:
		b.custom_minimum_size = Vector2(50, 36) * k
		b.add_theme_constant_override("icon_max_width", int(round(24 * k)))
		for st in ["normal", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for st in ["hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, CtTheme.box(CtTheme.fg(0.0 if st == "hover" else 0.14), int(10 * k)))
	_pick_hold.custom_minimum_size = Vector2(22, 22) * k
	pick.custom_minimum_size = Vector2(22, 22) * k
	size_slider.k = k
	op_slider.k = k
	size_slider.horizontal = pos == Pos.BOTTOM
	op_slider.horizontal = pos == Pos.BOTTOM
	if pos == Pos.BOTTOM:
		_arrange_bottom(k, avail)
	else:
		_arrange_side(k, avail)
	size_slider.queue_redraw()
	op_slider.queue_redraw()


func _detach() -> void:
	for n: Control in [size_slider, op_slider, pick_box, undo, redo]:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
	if _body != null:
		remove_child(_body)
		_body.queue_free()
		_body = null


func _style(bg: Color, radius: int, border: Color, l: float, t: float) -> void:
	var sb := CtTheme.box(bg, radius, border, 1)
	sb.content_margin_left = l
	sb.content_margin_right = l + (2.0 if l < 10.0 else 0.0)
	sb.content_margin_top = t
	sb.content_margin_bottom = t
	add_theme_stylebox_override("panel", sb)


func _arrange_side(k: float, avail: Vector2) -> void:
	_style(CtTheme.BAR, int(18 * k), CtTheme.fg(0.12), 6.0 * k, 9.0 * k)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", int(10 * k))
	add_child(_body)
	move_child(_body, 0)
	var fixed := (22.0 + 36.0 * 2.0 + 10.0 * 4.0 + 18.0) * k + 8.0
	var h := clampf((avail.y - fixed) / 2.0, 40.0, 190.0 * k)
	for s: CtVSlider in [size_slider, op_slider]:
		s.custom_minimum_size = Vector2(50.0 * k, h)
		s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		s.size_flags_vertical = Control.SIZE_FILL
	for n: Control in [size_slider, pick_box, op_slider, undo, redo]:
		_body.add_child(n)


func _arrange_bottom(k: float, avail: Vector2) -> void:
	_style(Color(CtTheme.BAR, 0.45), int(18 * k), CtTheme.fg(0.08), 9.0 * k, 6.0 * k)
	var one_row := avail.x >= 600.0 * k
	var width := minf(820.0 * maxf(1.0, k), avail.x - 32.0)
	for s: CtVSlider in [size_slider, op_slider]:
		s.custom_minimum_size = Vector2(120.0 * k, (50.0 if one_row else 38.0) * k)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_body = HBoxContainer.new() if one_row else VBoxContainer.new()
	_body.add_theme_constant_override("separation", int((10 if one_row else 6) * k))
	_body.custom_minimum_size.x = width
	add_child(_body)
	move_child(_body, 0)
	if one_row:
		for n: Control in [size_slider, pick_box, op_slider, undo, redo]:
			_body.add_child(n)
		return
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", int(28 * k))
	for n: Control in [undo, pick_box, redo]:
		top.add_child(n)
	for n: Control in [top, size_slider, op_slider]:
		_body.add_child(n)
