class_name CtSwitch
extends Control

signal toggled(on: bool)

const W := 51.0
const H := 31.0
const OFF := Color("39393D")
const ON := Color("34C759")

static var tint := Color.TRANSPARENT
var _tint := Color.TRANSPARENT
var on := false
var _k := 0.0
var _s := 0.0
var _tw: Tween


func _init(initial := false) -> void:
	_tint = tint
	on = initial
	_k = 1.0 if initial else 0.0
	custom_minimum_size = Vector2(W, H)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_on(v: bool, animate := true) -> void:
	if v == on:
		return
	on = v
	if _tw:
		_tw.kill()
	if not animate:
		_k = 1.0 if on else 0.0
		queue_redraw()
		return
	var from := _k
	var to := 1.0 if on else 0.0
	_tw = create_tween()
	_tw.tween_method(func(t: float):
		_k = lerpf(from, to, CtMotion.bezier(0.3, 0.0, 0.2, 1.0, t))
		_s = sin(PI * t)
		queue_redraw(), 0.0, 1.0, 0.33)
	_tw.tween_callback(func():
		_s = 0.0
		queue_redraw())


var _press := Vector2.ZERO
var _down := false


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			_press = mb.position
			_down = true
		elif _down:
			_down = false
			if mb.position.distance_to(_press) < 24.0:
				set_on(not on)
				toggled.emit(on)
		accept_event()
	elif e is InputEventMouseMotion and _down:
		if (e as InputEventMouseMotion).position.distance_to(_press) >= 24.0:
			_down = false
		accept_event()


func _draw() -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = OFF.lerp(_tint if _tint.a > 0.0 else ON, _k)
	track.set_corner_radius_all(int(H / 2))
	track.anti_aliasing = true
	draw_style_box(track, Rect2(Vector2.ZERO, Vector2(W, H)))
	var kw := 27.0 * (1.0 + 0.35 * _s)
	var kx := lerpf(2.0, W - 2.0 - kw, _k)
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0.25)
	shadow.set_corner_radius_all(14)
	shadow.anti_aliasing = true
	draw_style_box(shadow, Rect2(Vector2(kx, 3.0), Vector2(kw, 27)))
	var knob := StyleBoxFlat.new()
	knob.bg_color = CtTheme.TXT
	knob.set_corner_radius_all(14)
	knob.anti_aliasing = true
	draw_style_box(knob, Rect2(Vector2(kx, 2.0), Vector2(kw, 27)))
