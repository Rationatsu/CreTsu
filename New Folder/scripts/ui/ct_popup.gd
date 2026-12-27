class_name CtPopup
extends PanelContainer

signal popup_hide

var _layer: CanvasLayer
var _backdrop: Control
var _closing := false
var _done := false
var place_above := INF
var slide := false
var anchor_rect := Rect2()
var _slide_from := Vector2.ZERO


func _init() -> void:
	add_theme_stylebox_override("panel", CtMenu.light_box())


func popup(rect: Rect2i) -> void:
	var tree := get_tree()
	for n in tree.get_nodes_in_group("ct_popup"):
		if n != self and is_instance_valid(n):
			(n as Control).hide()
	add_to_group("ct_popup")
	_layer = CanvasLayer.new()
	_layer.layer = 100
	tree.root.add_child(_layer)
	_backdrop = Control.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_backdrop_input)
	_layer.add_child(_backdrop)
	reparent(_backdrop, false)
	position = Vector2(rect.position)
	if rect.size.x > 0:
		custom_minimum_size.x = maxf(custom_minimum_size.x, float(rect.size.x))
	modulate.a = 0.0
	var from := _backdrop.get_local_mouse_position()
	await tree.process_frame
	if not is_inside_tree() or _done:
		return
	if place_above != INF:
		position.y = place_above - size.y
	var vp := _backdrop.size
	if slide:
		_slide_in(vp)
		return
	position = position.clamp(Vector2(4, 4), (vp - size - Vector2(4, 4)).max(Vector2(4, 4)))
	pivot_offset = (from - position).clamp(Vector2.ZERO, size)
	scale = Vector2.ONE * CtMotion.MENU_START
	modulate.a = 1.0
	var tw := create_tween()
	tw.tween_method(func(t: float): scale = Vector2.ONE * lerpf(CtMotion.MENU_START, 1.0, CtMotion.menu_open(t)), 0.0, 1.0, CtMotion.MENU_S)


func _slide_in(vp: Vector2) -> void:
	var ar := anchor_rect
	var cx := ar.get_center().x / maxf(1.0, vp.x)
	var top := maxf(4.0, ar.end.y + 8.0) if ar.get_center().y < vp.y * 0.5 else 4.0
	var fin := Vector2.ZERO
	if cx < 0.33:
		fin = Vector2(ar.end.x + 8.0, (vp.y - size.y) * 0.5)
		_slide_from = Vector2(-size.x - 8.0, fin.y)
	elif cx > 0.67:
		fin = Vector2(ar.position.x - size.x - 8.0, (vp.y - size.y) * 0.5)
		_slide_from = Vector2(vp.x + 8.0, fin.y)
	else:
		fin = Vector2((vp.x - size.x) * 0.5, top)
		_slide_from = Vector2(fin.x, vp.y + 8.0)
	fin = fin.clamp(Vector2(4, 4), (vp - size - Vector2(4, 4)).max(Vector2(4, 4)))
	position = _slide_from
	modulate.a = 1.0
	var tw := create_tween()
	tw.tween_method(func(t: float): position = _slide_from.lerp(fin, CtMotion.bezier(0.2, 0.8, 0.5, 1.0, t)), 0.0, 1.0, CtMotion.MENU_S + 0.1)


func _backdrop_input(e: InputEvent) -> void:
	var b := e as InputEventMouseButton
	if b != null and b.pressed:
		close()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and _layer != null:
		close()


func close() -> void:
	if _closing or _done:
		return
	_closing = true
	if slide:
		var from := position
		var tw0 := create_tween()
		tw0.tween_method(func(t: float): position = from.lerp(_slide_from, CtMotion.bezier(0.5, 0.0, 0.8, 0.2, t)), 0.0, 1.0, CtMotion.MENU_S)
		tw0.tween_callback(hide)
		return
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var k := CtMotion.bezier(0.2, 0.8, 0.5, 1.0, t)
		scale = Vector2.ONE * lerpf(1.0, 0.8, k)
		modulate.a = 1.0 - k, 0.0, 1.0, CtMotion.MENU_S)
	tw.tween_callback(hide)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible and _layer != null and not _done:
		_done = true
		popup_hide.emit()
		if is_instance_valid(_layer):
			_layer.queue_free.call_deferred()
