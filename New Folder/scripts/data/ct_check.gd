class_name CtCheck
extends Control

signal toggled(on: bool)

var checked := true:
	set(v):
		checked = v
		queue_redraw()
var ink := CtTheme.INK:
	set(v):
		ink = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(44, 44)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var r := Rect2(size / 2.0 - Vector2(10, 10), Vector2(20, 20))
	if checked:
		draw_style_box(CtTheme.box(ink, 5), r)
		var dark := Color(0.12, 0.12, 0.13)
		var p := r.position
		draw_polyline(PackedVector2Array([p + Vector2(5, 10.5), p + Vector2(8.6, 14), p + Vector2(15, 6.5)]), dark, 2.2, true)
	else:
		draw_style_box(CtTheme.box(Color.TRANSPARENT, 5, ink, 2), r)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (e as InputEventMouseButton).pressed:
		checked = not checked
		toggled.emit(checked)
		accept_event()
