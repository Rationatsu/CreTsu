class_name CtVSlider
extends Control

signal value_changed(v: float)

const THUMB_H := 30.0
var value := 0.5:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
var horizontal := false
var k := 1.0
var text_fn: Callable
var _drag := false


func _init() -> void:
	custom_minimum_size = Vector2(50, 100)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var th := THUMB_H * k
	var pad := 3.0 * k
	draw_style_box(CtTheme.box(Color(0.40, 0.40, 0.40), int(16 * k)), Rect2(Vector2.ZERO, size))
	var run := (size.x if horizontal else size.y) - th - pad * 2.0
	var off := pad + run * (value if horizontal else 1.0 - value)
	var thumb := Rect2(off, pad, th, size.y - pad * 2.0) if horizontal else Rect2(pad, off, size.x - pad * 2.0, th)
	draw_style_box(CtTheme.box(Color(0.70, 0.70, 0.70), int(13 * k)), thumb)
	if not (_drag and text_fn.is_valid()):
		return
	if horizontal:
		_bubble(Vector2(off + th / 2.0, -40.0), false, true)
	else:
		var on_right := get_global_rect().get_center().x > get_viewport_rect().size.x * 0.5
		_bubble(Vector2(-12.0 if on_right else size.x + 12.0, off + th / 2.0 - 16.0), on_right)


func _bubble(at: Vector2, right_edge: bool, centered := false) -> void:
	var txt: String = text_fn.call(value)
	var font := get_theme_default_font()
	var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	var w := ts.x + 20.0
	if centered:
		at.x -= w / 2.0
	elif right_edge:
		at.x -= w
	draw_style_box(CtTheme.box(Color(0.1, 0.1, 0.11, 0.95), 16), Rect2(at, Vector2(w, 32)))
	draw_string(font, at + Vector2(10, 21), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (e as InputEventMouseButton).pressed
		if _drag:
			_set_from((e as InputEventMouseButton).position)
		queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		_set_from((e as InputEventMouseMotion).position)
		accept_event()


func _set_from(p: Vector2) -> void:
	var th := THUMB_H * k
	var span := maxf(1.0, (size.x if horizontal else size.y) - th - 6.0 * k)
	var t := clampf(((p.x if horizontal else p.y) - th / 2.0 - 3.0 * k) / span, 0.0, 1.0)
	value = t if horizontal else 1.0 - t
	value_changed.emit(value)
