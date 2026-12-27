class_name CtMotion
extends RefCounted

const MENU_S := 0.3
const MENU_START := 0.001
const OPEN_S := 0.4
const CLOSE_S := 0.5
const ART_PRESSED := 0.87
const ART_PRESS_DELAY := 0.1


static func bezier(x1: float, y1: float, x2: float, y2: float, x: float) -> float:
	if x <= 0.0:
		return 0.0
	if x >= 1.0:
		return 1.0
	var t := x
	for i in 8:
		var cx := 3.0 * x1 * t * (1.0 - t) * (1.0 - t) + 3.0 * x2 * t * t * (1.0 - t) + t * t * t - x
		var dx := 3.0 * x1 * (1.0 - t) * (1.0 - t) + 6.0 * (x2 - x1) * t * (1.0 - t) + 3.0 * (1.0 - x2) * t * t
		if absf(dx) < 1e-6:
			break
		t = clampf(t - cx / dx, 0.0, 1.0)
	return 3.0 * y1 * t * (1.0 - t) * (1.0 - t) + 3.0 * y2 * t * t * (1.0 - t) + t * t * t


static func menu_open(t: float) -> float:
	return bezier(0.26, 1.22, 0.39, 1.01, t)


static func ease_in_out(t: float) -> float:
	return bezier(0.42, 0.0, 0.58, 1.0, t)


static func ease_in(t: float) -> float:
	return bezier(0.42, 0.0, 1.0, 1.0, t)


static func zoom_in(c: Control, seconds: float, from_scale: float) -> void:
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2.ONE * from_scale
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_method(func(t: float):
		var k := ease_in_out(t)
		c.scale = Vector2.ONE * lerpf(from_scale, 1.0, k)
		c.modulate.a = k, 0.0, 1.0, seconds)
	tw.tween_callback(func():
		c.scale = Vector2.ONE
		c.modulate.a = 1.0)


static func press_scale(c: Control) -> void:
	c.resized.connect(func(): c.pivot_offset = c.size / 2.0)
	var st := {"tw": null}
	var go := func(to: float, secs: float, delay: float):
		if st["tw"] != null:
			(st["tw"] as Tween).kill()
		var tw := c.create_tween()
		st["tw"] = tw
		if delay > 0.0:
			tw.tween_interval(delay)
		var from := c.scale.x
		tw.tween_method(func(t: float): c.scale = Vector2.ONE * lerpf(from, to, ease_in_out(t)), 0.0, 1.0, secs)
	c.gui_input.connect(func(e: InputEvent):
		var b := e as InputEventMouseButton
		if b == null or b.button_index != MOUSE_BUTTON_LEFT:
			return
		if b.pressed:
			go.call(ART_PRESSED, 0.15, ART_PRESS_DELAY)
		else:
			go.call(1.0, 0.25, 0.0))
	c.mouse_exited.connect(func(): go.call(1.0, 0.25, 0.0))


static func fade_in(c: CanvasItem, seconds := 0.3) -> Tween:
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_method(func(t: float): c.modulate.a = ease_in(t), 0.0, 1.0, seconds)
	return tw
