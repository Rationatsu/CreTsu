class_name CtWheel
extends Control

signal color_changed(c: Color)

var h := 0.0
var s := 0.0
var v := 0.0
var _drag := 0


func set_color(c: Color) -> void:
	if c.is_equal_approx(Color.from_hsv(h, s, v)):
		return
	if c.s > 0.001 and c.v > 0.001:
		h = c.h
	s = c.s
	v = c.v
	queue_redraw()


func _radius() -> float:
	return minf(size.x, size.y) * 0.5 - 2.0


func _tri() -> PackedVector2Array:
	var c := size * 0.5
	var r := _radius() * 0.76
	return PackedVector2Array([c + Vector2(-0.5, -0.866) * r, c + Vector2(r, 0), c + Vector2(-0.5, 0.866) * r])


func _draw() -> void:
	var c := size * 0.5
	var r := _radius()
	for i in 90:
		draw_arc(c, r * 0.91, TAU * i / 90.0, TAU * (i + 1.3) / 90.0, 3, Color.from_hsv(i / 90.0, 1, 1), r * 0.18, true)
	var t := _tri()
	draw_polygon(t, PackedColorArray([Color.WHITE, Color.from_hsv(h, 1, 1), Color.BLACK]))
	var p := t[0] * (v * (1.0 - s)) + t[1] * (v * s) + t[2] * (1.0 - v)
	draw_arc(p, 7.0, 0, TAU, 24, Color.WHITE, 2.0, true)
	draw_arc(c + Vector2.from_angle(h * TAU) * r * 0.91, r * 0.09, 0, TAU, 24, Color.WHITE, 2.0, true)


func _pick(p: Vector2) -> void:
	if _drag == 1:
		h = fposmod((p - size * 0.5).angle() / TAU, 1.0)
	else:
		var t := _tri()
		var d := (t[1].y - t[2].y) * (t[0].x - t[2].x) + (t[2].x - t[1].x) * (t[0].y - t[2].y)
		var a := ((t[1].y - t[2].y) * (p.x - t[2].x) + (t[2].x - t[1].x) * (p.y - t[2].y)) / d
		var b := ((t[2].y - t[0].y) * (p.x - t[2].x) + (t[0].x - t[2].x) * (p.y - t[2].y)) / d
		a = maxf(a, 0.0)
		b = maxf(b, 0.0)
		var sum := a + b
		if sum > 1.0:
			a /= sum
			b /= sum
		v = clampf(a + b, 0.0, 1.0)
		s = b / (a + b) if a + b > 0.0001 else 0.0
	queue_redraw()
	color_changed.emit(Color.from_hsv(h, s, v))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_drag = 1 if (e.position - size * 0.5).length() > _radius() * 0.8 else 2
			_pick(e.position)
		else:
			_drag = 0
		accept_event()
	elif e is InputEventMouseMotion and _drag != 0:
		_pick(e.position)
		accept_event()
