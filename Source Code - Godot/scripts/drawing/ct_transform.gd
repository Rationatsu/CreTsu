class_name CtTransform
extends RefCounted

enum Mode { FREEFORM, UNIFORM, DISTORT, WARP }

var cv
var active := false
var mode := Mode.FREEFORM
var snap := true
var _l: CtLayer
var _fl: Image
var _tex: ImageTexture
var _w := 1.0
var _h := 1.0
var _c0 := Vector2.ZERO
var c := Vector2.ZERO
var sx := 1.0
var sy := 1.0
var rot := 0.0
var _kind := ""
var _hx := 0
var _hy := 0
var _last := Vector2.ZERO


func _init(canvas) -> void:
	cv = canvas


func begin() -> bool:
	if active:
		return true
	if cv.current != null and cv.current.is_vector:
		return false
	if not cv._can_paint():
		return false
	var l: CtLayer = cv.current
	var sel: CtSelection = cv.sel
	var r: Rect2i = sel.img.get_used_rect() if sel.active else l.image.get_used_rect()
	r = r.intersection(Rect2i(Vector2i.ZERO, l.image.get_size()))
	if r.size.x < 1 or r.size.y < 1:
		cv.notice.emit("Tidak ada isi untuk di-transform.")
		return false
	cv._push(cv._make_px_entry(l, false, l.image))
	_l = l
	_fl = Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	var blank := Image.create(l.image.get_width(), l.image.get_height(), false, Image.FORMAT_RGBA8)
	if sel.active:
		_fl.blit_rect_mask(l.image, sel.img, r, Vector2i.ZERO)
		l.image.blit_rect_mask(blank, sel.img, Rect2i(Vector2i.ZERO, l.image.get_size()), Vector2i.ZERO)
	else:
		_fl.blit_rect(l.image, r, Vector2i.ZERO)
		l.image.fill(Color(0, 0, 0, 0))
	l.texture.update(l.image)
	cv._request_render()
	_tex = ImageTexture.create_from_image(_fl)
	_w = r.size.x
	_h = r.size.y
	_c0 = Vector2(r.position) + Vector2(_w, _h) * 0.5
	reset()
	active = true
	return true


func reset() -> void:
	c = _c0
	sx = 1.0
	sy = 1.0
	rot = 0.0
	cv.queue_redraw()


func flip_h() -> void:
	sx = -sx
	cv.queue_redraw()


func flip_v() -> void:
	sy = -sy
	cv.queue_redraw()


func rotate45() -> void:
	rot += PI / 4.0
	cv.queue_redraw()


func fit() -> void:
	var s := minf(float(cv.doc_size.x) / _w, float(cv.doc_size.y) / _h)
	sx = s * signf(sx)
	sy = s * signf(sy)
	c = Vector2(cv.doc_size) * 0.5
	rot = 0.0
	cv.queue_redraw()


func cancel() -> void:
	if not active:
		return
	active = false
	_kind = ""
	if not cv._undo.is_empty() and cv._undo.back()["t"] == "px":
		var e: Dictionary = cv._undo.pop_back()
		(e["layer"] as CtLayer).image.copy_from(cv._entry_img(e))
		_l.texture.update(_l.image)
		cv._request_render()
		cv.history_changed.emit()
	cv.queue_redraw()


func commit() -> void:
	if not active:
		return
	active = false
	_kind = ""
	var vp := SubViewport.new()
	vp.size = cv.doc_size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sp := Sprite2D.new()
	sp.texture = _tex
	sp.centered = true
	sp.position = c
	sp.rotation = rot
	sp.scale = Vector2(sx, sy)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vp.add_child(sp)
	cv.add_child(vp)
	await RenderingServer.frame_post_draw
	var res := vp.get_texture().get_image()
	vp.queue_free()
	if res != null and not res.is_empty():
		res.convert(Image.FORMAT_RGBA8)
		_l.image.blend_rect(res, Rect2i(Vector2i.ZERO, res.get_size()), Vector2i.ZERO)
	_l.texture.update(_l.image)
	cv._request_render()
	cv.history_changed.emit()
	cv.queue_redraw()


func _to_screen(local: Vector2) -> Vector2:
	return cv.to_screen(c + Vector2(local.x * sx, local.y * sy).rotated(rot))


func _handles() -> Dictionary:
	var out := {}
	var hw := _w * 0.5
	var hh := _h * 0.5
	for hy in [-1, 0, 1]:
		for hx in [-1, 0, 1]:
			if hx == 0 and hy == 0:
				continue
			out["h:%d:%d" % [hx, hy]] = _to_screen(Vector2(hx * hw, hy * hh))
	var top := _to_screen(Vector2(0, -hh))
	var dir := (top - _to_screen(Vector2.ZERO)).normalized()
	out["rot"] = top + dir * 38.0
	return out


func press(p: Vector2) -> void:
	if not active and not begin():
		return
	_last = p
	_kind = ""
	var hs := _handles()
	for k in hs:
		if (hs[k] as Vector2).distance_to(p) < 24.0:
			_kind = k
			if k.begins_with("h:"):
				var parts: PackedStringArray = k.split(":")
				_hx = int(parts[1])
				_hy = int(parts[2])
			return
	var doc: Vector2 = cv.to_doc(p)
	var loc := (doc - c).rotated(-rot)
	if absf(loc.x) <= _w * 0.5 * absf(sx) and absf(loc.y) <= _h * 0.5 * absf(sy):
		_kind = "move"


func drag(p: Vector2) -> void:
	if not active or _kind == "":
		return
	var z: float = cv.zoom
	if _kind == "move":
		c += (p - _last).rotated(-cv.view_rot) / z
		if snap:
			var mid := Vector2(cv.doc_size) * 0.5
			if absf(c.x - mid.x) < 6.0 / z:
				c.x = mid.x
			if absf(c.y - mid.y) < 6.0 / z:
				c.y = mid.y
	elif _kind == "rot":
		var cs: Vector2 = cv.to_screen(c)
		rot = (p - cs).angle() + PI / 2.0 - cv.view_rot
		if snap:
			rot = snappedf(rot, deg_to_rad(15.0))
	else:
		var doc: Vector2 = cv.to_doc(p)
		var loc := (doc - c).rotated(-rot)
		var nx := sx
		var ny := sy
		if _hx != 0:
			nx = loc.x / (_hx * _w * 0.5)
		if _hy != 0:
			ny = loc.y / (_hy * _h * 0.5)
		if mode == Mode.UNIFORM:
			var s := maxf(absf(nx) if _hx != 0 else 0.0, absf(ny) if _hy != 0 else 0.0)
			nx = s * (1.0 if sx >= 0.0 else -1.0)
			ny = s * (1.0 if sy >= 0.0 else -1.0)
		sx = _min_mag(nx)
		sy = _min_mag(ny)
	_last = p
	cv.queue_redraw()


func release() -> void:
	_kind = ""


func _min_mag(v: float) -> float:
	if absf(v) < 0.02:
		return 0.02 if v >= 0.0 else -0.02
	return v


func draw(ci: CanvasItem) -> void:
	if not active:
		return
	var t := Transform2D(rot + cv.view_rot, Vector2(sx, sy) * cv.zoom, 0.0, cv.to_screen(c))
	ci.draw_set_transform_matrix(t)
	ci.draw_texture(_tex, Vector2(-_w, -_h) * 0.5)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	var pts := PackedVector2Array([_to_screen(Vector2(-_w, -_h) * 0.5), _to_screen(Vector2(_w, -_h) * 0.5),
		_to_screen(Vector2(_w, _h) * 0.5), _to_screen(Vector2(-_w, _h) * 0.5), _to_screen(Vector2(-_w, -_h) * 0.5)])
	var blue := Color(0.0, 0.46, 0.99)
	ci.draw_polyline(pts, blue, 2.0)
	var hs := _handles()
	var top: Vector2 = _to_screen(Vector2(0, -_h * 0.5))
	ci.draw_line(top, hs["rot"], blue, 1.5)
	for k in hs:
		var p: Vector2 = hs[k]
		ci.draw_circle(p, 9.0, Color.WHITE)
		ci.draw_arc(p, 9.0, 0.0, TAU, 20, blue, 2.0)
