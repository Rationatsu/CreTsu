class_name CtPen
extends RefCounted

var cv
var pts: Array = []
var closed := false
var _drag := false
var bar: Control


func press(p: Vector2) -> void:
	if pts.size() >= 3 and p.distance_to(pts[0]["p"]) * cv.zoom < 18.0:
		closed = true
		finish(bool(CtSettings.g("shape_fill")))
		return
	pts.append({"p": p, "hin": Vector2.ZERO, "hout": Vector2.ZERO})
	_drag = true


func drag(p: Vector2) -> void:
	if not _drag or pts.is_empty():
		return
	var a: Dictionary = pts.back()
	var h: Vector2 = p - a["p"]
	if h.length() * cv.zoom > 6.0:
		a["hout"] = h
		a["hin"] = -h


func release() -> void:
	_drag = false


func drop_dragging() -> void:
	if _drag and not pts.is_empty():
		pts.pop_back()
	_drag = false


func undo_point() -> void:
	if not pts.is_empty():
		pts.pop_back()
	closed = false
	cv.queue_redraw()


func clear() -> void:
	pts.clear()
	closed = false
	_drag = false
	if cv != null:
		cv.queue_redraw()


func flatten() -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	if n == 0:
		return out
	out.append(pts[0]["p"])
	var segs := n if closed else n - 1
	for i in segs:
		var a: Dictionary = pts[i]
		var b: Dictionary = pts[(i + 1) % n]
		var p0: Vector2 = a["p"]
		var p1: Vector2 = p0 + a["hout"]
		var p3: Vector2 = b["p"]
		var p2: Vector2 = p3 + b["hin"]
		var steps := clampi(int(p0.distance_to(p3) / 6.0), 8, 64)
		for s in range(1, steps + 1):
			out.append(p0.bezier_interpolate(p1, p2, p3, float(s) / steps))
	if closed and out.size() > 1:
		out.remove_at(out.size() - 1)
	return out


func finish(fill: bool) -> void:
	if pts.size() < 2:
		clear()
		return
	if fill:
		closed = true
	var flat := flatten()
	var n := CtShapes.ShapeNode.new()
	n.parts = [{"pts": flat, "closed": closed}]
	n.col = Color(cv.color, cv.brush_opacity)
	n.width = maxf(1.0, cv.eff_size())
	n.fill = fill
	clear()
	var img: Image = await CtShapes.render(cv, n)
	if cv.current != null and is_instance_valid(cv):
		CtShapes.apply_image(cv, img)


func draw_preview(c: Control) -> void:
	if pts.is_empty():
		return
	var flat := flatten()
	var sp := PackedVector2Array()
	for q in flat:
		sp.append(cv.to_screen(q))
	if closed and sp.size() > 1:
		sp.append(sp[0])
	if sp.size() >= 2:
		c.draw_polyline(sp, Color(0, 0, 0, 0.7), 3.0, true)
		c.draw_polyline(sp, Color(cv.color, 1.0), 1.5, true)
	for i in pts.size():
		var a: Dictionary = pts[i]
		var s: Vector2 = cv.to_screen(a["p"])
		if a["hout"] != Vector2.ZERO:
			var h1: Vector2 = cv.to_screen(a["p"] + a["hout"])
			var h2: Vector2 = cv.to_screen(a["p"] + a["hin"])
			c.draw_line(h2, h1, Color(1, 1, 1, 0.6), 1.0, true)
			c.draw_circle(h1, 4.0, Color("0A84FF"))
			c.draw_circle(h2, 4.0, Color("0A84FF"))
		c.draw_circle(s, 6.5 if i == 0 else 5.0, Color.WHITE if i != 0 else Color("34C759"))
		c.draw_arc(s, 6.5 if i == 0 else 5.0, 0.0, TAU, 20, Color(0, 0, 0, 0.8), 1.5)


func ensure_bar(host: Control) -> void:
	if bar != null and is_instance_valid(bar):
		return
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", CtMenu.light_box(18))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	pc.add_child(h)
	for d in [["✓ Garis", func(): finish(false)], ["◼ Isi", func(): finish(true)], ["↶ Titik", func(): undo_point()], ["✕ Batal", func(): clear()]]:
		var b := Button.new()
		b.text = d[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_color_override("font_color", CtTheme.ACCENT)
		b.pressed.connect(d[1])
		h.add_child(b)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar = pc
	host.add_child.call_deferred(pc)


func sync_visible(on: bool, host: Control) -> void:
	if on:
		ensure_bar(host)
		bar.visible = true
	else:
		if bar != null and is_instance_valid(bar):
			bar.visible = false
		if not pts.is_empty():
			pts.clear()
			closed = false
