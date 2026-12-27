class_name CtSlider
extends Control

signal value_changed(v: float)
signal drag_started
signal drag_ended(changed: bool)

static var tint := Color.TRANSPARENT
var _tint := Color.TRANSPARENT
var min_value := 0.0
var max_value := 1.0
var step := 0.0
var value := 0.0:
	set(v):
		value = clampf(v, min_value, max_value)
		queue_redraw()
var _drag := false
var _moved := false


func _init() -> void:
	_tint = tint
	custom_minimum_size = Vector2(80, 30)
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_value_no_signal(v: float) -> void:
	value = v


func _frac() -> float:
	return 0.0 if max_value <= min_value else (value - min_value) / (max_value - min_value)


func _set_from_x(x: float) -> void:
	var f := clampf((x - 14.0) / maxf(1.0, size.x - 28.0), 0.0, 1.0)
	var v := lerpf(min_value, max_value, f)
	if step > 0.0:
		v = snappedf(v, step)
	if not is_equal_approx(v, value):
		value = v
		_moved = true
		value_changed.emit(v)


func _gui_input(e: InputEvent) -> void:
	var b := e as InputEventMouseButton
	if b != null and b.button_index == MOUSE_BUTTON_LEFT:
		if b.pressed:
			_drag = true
			_moved = false
			drag_started.emit()
			_set_from_x(b.position.x)
		elif _drag:
			_drag = false
			drag_ended.emit(_moved)
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		_set_from_x((e as InputEventMouseMotion).position.x)
		accept_event()


func _draw() -> void:
	var cy := size.y / 2.0
	var x0 := 14.0
	var x1 := size.x - 14.0
	var kx := lerpf(x0, x1, _frac())
	var tr := StyleBoxFlat.new()
	tr.bg_color = CtTheme.fg(0.18)
	tr.set_corner_radius_all(2)
	tr.anti_aliasing = true
	draw_style_box(tr, Rect2(Vector2(x0 - 2, cy - 2), Vector2(x1 - x0 + 4, 4)))
	var fl := StyleBoxFlat.new()
	fl.bg_color = _tint if _tint.a > 0.0 else CtTheme.ACCENT
	fl.set_corner_radius_all(2)
	fl.anti_aliasing = true
	draw_style_box(fl, Rect2(Vector2(x0 - 2, cy - 2), Vector2(kx - x0 + 2, 4)))
	draw_circle(Vector2(kx, cy + 1.5), 13.0, Color(0, 0, 0, 0.28), true, -1.0, true)
	draw_circle(Vector2(kx, cy), 13.0, _tint if _tint.a > 0.0 else CtTheme.TXT, true, -1.0, true)
