class_name CtSelection
extends RefCounted

enum Mode { AUTO, FREE, RECT, ELLIPSE }

var cv
var img: Image
var inv: Image
var active := false
var mode := Mode.AUTO
var subtract := false
var tolerance := 0.12
var _inv_dirty := true
var _view: TextureRect
var _tex: ImageTexture
var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _poly := PackedVector2Array()
var _spts := PackedVector2Array()
var _drag := false

const SHADER := """
shader_type canvas_item;
void fragment() {
	vec2 ts = 1.0 / vec2(textureSize(TEXTURE, 0));
	float m = texture(TEXTURE, UV).a;
	float e = 0.0;
	e = max(e, abs(m - texture(TEXTURE, UV + vec2(ts.x, 0.0)).a));
	e = max(e, abs(m - texture(TEXTURE, UV - vec2(ts.x, 0.0)).a));
	e = max(e, abs(m - texture(TEXTURE, UV + vec2(0.0, ts.y)).a));
	e = max(e, abs(m - texture(TEXTURE, UV - vec2(0.0, ts.y)).a));
	float st = step(0.5, fract((FRAGCOORD.x + FRAGCOORD.y) / 12.0));
	float shade = (1.0 - m) * (0.20 + 0.16 * step(0.5, fract((FRAGCOORD.x - FRAGCOORD.y) / 9.0)));
	float edge = step(0.5, e);
	COLOR = vec4(vec3(st) * edge, max(shade, edge * 0.95));
}
"""


func _init(canvas) -> void:
	cv = canvas


func _ensure() -> void:
	var sz: Vector2i = cv.doc_size
	if img == null or img.get_size() != sz:
		img = Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		_tex = ImageTexture.create_from_image(img)
	if _view == null:
		_view = TextureRect.new()
		_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_view.stretch_mode = TextureRect.STRETCH_SCALE
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sh := Shader.new()
		sh.code = SHADER
		var mat := ShaderMaterial.new()
		mat.shader = sh
		_view.material = mat
		_view.texture = _tex
		_view.visible = false
		cv.add_child(_view)


func layout(offset: Vector2, zoom: float, rot := 0.0) -> void:
	if _view == null:
		return
	_view.visible = active
	_view.position = offset
	_view.size = Vector2(cv.doc_size) * zoom
	_view.pivot_offset = Vector2.ZERO
	_view.rotation = rot


func clear() -> void:
	active = false
	_drag = false
	_poly.clear()
	if img != null:
		img.fill(Color(1, 1, 1, 0))
		_changed()
	if _view != null:
		_view.visible = false
	active = false


func _changed() -> void:
	_inv_dirty = true
	if _tex != null:
		_tex.update(img)
	cv.queue_redraw()


func _any() -> bool:
	return img.get_used_rect().size != Vector2i.ZERO


func press(p: Vector2) -> void:
	_ensure()
	_drag = true
	_a = p
	_b = p
	_poly = PackedVector2Array([p])
	_spts = PackedVector2Array([cv.to_screen(p)])
	if mode == Mode.AUTO:
		_drag = false
		_wand(Vector2i(p))


func drag(p: Vector2) -> void:
	if not _drag:
		return
	_b = p
	if mode == Mode.FREE and (_poly.is_empty() or _poly[_poly.size() - 1].distance_to(p) > maxf(0.5, 2.5 / maxf(cv.zoom, 0.05))):
		_poly.append(p)
		_spts.append(cv.to_screen(p))
	cv.queue_redraw()


func release(p: Vector2) -> void:
	if not _drag:
		return
	_drag = false
	_b = p
	var v := 0.0 if subtract else 1.0
	if not active and not subtract:
		img.fill(Color(1, 1, 1, 0))
	var c := Color(1, 1, 1, v)
	var r := Rect2i(Vector2i(Vector2(minf(_a.x, _b.x), minf(_a.y, _b.y)).round()), Vector2i((_a - _b).abs().round()))
	match mode:
		Mode.RECT:
			img.fill_rect(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())), c)
		Mode.ELLIPSE:
			_fill_ellipse(r, c)
		Mode.FREE:
			if _poly.is_empty() or _poly[_poly.size() - 1].distance_to(p) > 0.25:
				_poly.append(p)
			if _poly.size() >= 3:
				_fill_poly(_poly, c)
			else:
				cv.notice.emit("Lasso: gambar area tertutup (seret melingkar, jangan hanya tap).")
	_poly.clear()
	_spts.clear()
	_commit()


func cancel_drag() -> void:
	_drag = false
	_poly.clear()
	cv.queue_redraw()


func _commit() -> void:
	active = _any()
	_changed()
	if _view != null:
		_view.visible = active


func draw_preview(ci: CanvasItem) -> void:
	if not _drag:
		return
	var col := Color(0.0, 0.46, 0.99)
	var a: Vector2 = cv.to_screen(_a)
	var b: Vector2 = cv.to_screen(_b)
	match mode:
		Mode.RECT:
			ci.draw_polyline(PackedVector2Array([a, cv.to_screen(Vector2(_b.x, _a.y)), b, cv.to_screen(Vector2(_a.x, _b.y)), a]), col, 2.0)
		Mode.ELLIPSE:
			var rc := Rect2(_a, _b - _a).abs()
			var pts := PackedVector2Array()
			for i in 49:
				var t := TAU * i / 48.0
				pts.append(cv.to_screen(rc.get_center() + Vector2(cos(t) * rc.size.x * 0.5, sin(t) * rc.size.y * 0.5)))
			ci.draw_polyline(pts, col, 2.0)
		Mode.FREE:
			var pts2 := _spts
			if pts2.size() >= 2:
				ci.draw_polyline(pts2, col, 2.0)
				ci.draw_dashed_line(pts2[pts2.size() - 1], pts2[0], col, 1.5, 6.0)


func _fill_ellipse(r: Rect2i, c: Color) -> void:
	if r.size.x < 1 or r.size.y < 1:
		return
	var cx := r.position.x + r.size.x * 0.5
	var cy := r.position.y + r.size.y * 0.5
	var rx := r.size.x * 0.5
	var ry := r.size.y * 0.5
	for y in range(maxi(0, r.position.y), mini(img.get_height(), r.position.y + r.size.y)):
		var dy := (y + 0.5 - cy) / ry
		var t := 1.0 - dy * dy
		if t <= 0.0:
			continue
		var hw := rx * sqrt(t)
		var x0 := maxi(0, int(floor(cx - hw)))
		var x1 := mini(img.get_width(), int(ceil(cx + hw)))
		if x1 > x0:
			img.fill_rect(Rect2i(x0, y, x1 - x0, 1), c)


func _fill_poly(poly: PackedVector2Array, c: Color) -> void:
	var miny := INF
	var maxy := -INF
	for q in poly:
		miny = minf(miny, q.y)
		maxy = maxf(maxy, q.y)
	var y0 := maxi(0, int(floor(miny)))
	var y1 := mini(img.get_height() - 1, int(ceil(maxy)))
	if y1 < y0:
		return
	var rows: Array = []
	rows.resize(y1 - y0 + 1)
	for i in rows.size():
		rows[i] = PackedFloat32Array()
	var n := poly.size()
	for i in n:
		var p1 := poly[i]
		var p2 := poly[(i + 1) % n]
		if is_equal_approx(p1.y, p2.y):
			continue
		var ys := maxi(y0, int(ceil(minf(p1.y, p2.y) - 0.5)))
		var ye := mini(y1, int(ceil(maxf(p1.y, p2.y) - 0.5)) - 1)
		var k := (p2.x - p1.x) / (p2.y - p1.y)
		for y in range(ys, ye + 1):
			(rows[y - y0] as PackedFloat32Array).append(p1.x + (y + 0.5 - p1.y) * k)
	for y in range(y0, y1 + 1):
		var xs: PackedFloat32Array = rows[y - y0]
		xs.sort()
		var j := 0
		while j + 1 < xs.size():
			var xa := maxi(0, int(round(xs[j])))
			var xb := mini(img.get_width(), int(round(xs[j + 1])))
			if xb > xa:
				img.fill_rect(Rect2i(xa, y, xb - xa, 1), c)
			j += 2


func _wand(p: Vector2i) -> void:
	var w: int = cv.doc_size.x
	var h: int = cv.doc_size.y
	if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or cv.current == null or cv.current.is_group:
		return
	var src: Image = cv.current.image
	var d := src.get_data()
	var sd := img.get_data()
	if not active and not subtract:
		sd.fill(0)
	var val := 0 if subtract else 255
	var tol := int(tolerance * 255.0)
	var so := (p.y * w + p.x) * 4
	var sr := d[so]
	var sg := d[so + 1]
	var sb := d[so + 2]
	var sa := d[so + 3]
	var seen := PackedByteArray()
	seen.resize(w * h)
	var rgb := sa >= 8
	var stack: Array[Vector2i] = [p]
	while not stack.is_empty():
		var s: Vector2i = stack.pop_back()
		var x := s.x
		var y := s.y
		var row := y * w
		if seen[row + x] == 1:
			continue
		var o0 := (row + x) * 4
		if absi(d[o0 + 3] - sa) > tol or (rgb and (absi(d[o0] - sr) > tol or absi(d[o0 + 1] - sg) > tol or absi(d[o0 + 2] - sb) > tol)):
			continue
		var xl := x
		while xl > 0:
			var o := (row + xl - 1) * 4
			if seen[row + xl - 1] == 1 or absi(d[o + 3] - sa) > tol or (rgb and (absi(d[o] - sr) > tol or absi(d[o + 1] - sg) > tol or absi(d[o + 2] - sb) > tol)):
				break
			xl -= 1
		var xr := x
		while xr < w - 1:
			var o := (row + xr + 1) * 4
			if seen[row + xr + 1] == 1 or absi(d[o + 3] - sa) > tol or (rgb and (absi(d[o] - sr) > tol or absi(d[o + 1] - sg) > tol or absi(d[o + 2] - sb) > tol)):
				break
			xr += 1
		for xi in range(xl, xr + 1):
			var i := row + xi
			seen[i] = 1
			var q := i * 4
			sd[q] = 255
			sd[q + 1] = 255
			sd[q + 2] = 255
			sd[q + 3] = val
		for ny in [y - 1, y + 1]:
			if ny < 0 or ny >= h:
				continue
			var nrow: int = ny * w
			var inrun := false
			for xi in range(xl, xr + 1):
				var ok := false
				if seen[nrow + xi] == 0:
					var o2 := (nrow + xi) * 4
					ok = absi(d[o2 + 3] - sa) <= tol and (not rgb or (absi(d[o2] - sr) <= tol and absi(d[o2 + 1] - sg) <= tol and absi(d[o2 + 2] - sb) <= tol))
				if ok and not inrun:
					stack.append(Vector2i(xi, ny))
				inrun = ok
	img.set_data(w, h, false, Image.FORMAT_RGBA8, sd)
	_commit()


func _like(d: PackedByteArray, o: int, r: int, g: int, b: int, a: int, tol: int) -> bool:
	return absi(d[o + 3] - a) <= tol and (a < 8 or (absi(d[o] - r) <= tol and absi(d[o + 1] - g) <= tol and absi(d[o + 2] - b) <= tol))


func invert() -> void:
	_ensure()
	var d := img.get_data()
	for i in range(0, d.size(), 4):
		d[i] = 255
		d[i + 1] = 255
		d[i + 2] = 255
		d[i + 3] = 255 - d[i + 3]
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
	_commit()


func feather(px := 10) -> void:
	if not active:
		return
	var w := img.get_width()
	var h := img.get_height()
	var k := clampi(px, 2, 40)
	var small := img.duplicate() as Image
	small.resize(maxi(1, w / k), maxi(1, h / k), Image.INTERPOLATE_BILINEAR)
	small.resize(w, h, Image.INTERPOLATE_BILINEAR)
	img = small
	_tex = ImageTexture.create_from_image(img)
	if _view != null:
		_view.texture = _tex
	_commit()

func ensure_inv() -> void:
	pass


func clip(dst: Image, src: Image, rect: Rect2i) -> void:
	if not active or img == null:
		return
	var r := rect.intersection(Rect2i(Vector2i.ZERO, dst.get_size()))
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var o := src.get_region(r)
	o.blit_rect_mask(dst, img, r, Vector2i.ZERO)
	dst.blit_rect(o, Rect2i(Vector2i.ZERO, r.size), r.position)


func fill(color: Color) -> void:
	if not active or not cv._can_paint():
		return
	var l: CtLayer = cv.current
	cv._push(cv._make_px_entry(l, false, l.image))
	var f := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	f.fill(color)
	l.image.blend_rect_mask(f, img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	cv._flush()


func delete_pixels() -> void:
	if not active or not cv._can_paint():
		return
	var l: CtLayer = cv.current
	cv._push(cv._make_px_entry(l, false, l.image))
	var blank := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	l.image.blit_rect_mask(blank, img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	cv._flush()


func copy_to_new_layer() -> void:
	if not active or cv.current == null or cv.current.is_group:
		return
	var src: Image = cv.current.image
	cv.add_layer()
	var n: CtLayer = cv.current
	n.image.blit_rect_mask(src, img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	n.texture.update(n.image)
	cv._request_render()
	cv.notice.emit("Seleksi disalin ke lapisan baru.")
