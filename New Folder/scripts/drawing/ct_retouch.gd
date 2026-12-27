class_name CtRetouch
extends RefCounted

static var _masks := {}
static var _carry: Image
static var _smudge := false
static var _pos := Vector2.ZERO
static var _pm := PackedByteArray()
static var _work := 0


static func _mask(r: int, k := 1.0) -> Image:
	var key := Vector2i(r, int(k * 100.0))
	if _masks.has(key):
		return _masks[key]
	var n := r * 2
	var d := PackedByteArray()
	d.resize(n * n * 4)
	for y in n:
		for x in n:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length() / float(r)
			var a := clampf((1.0 - dist) / 0.55, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			var o := (y * n + x) * 4
			d[o] = 255
			d[o + 1] = 255
			d[o + 2] = 255
			d[o + 3] = int(a * k * 255.0)
	var im := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, d)
	if _masks.size() > 12:
		_masks.clear()
	_masks[key] = im
	return im


static func _rect(img: Image, p: Vector2, r: int) -> Array:
	var full := Rect2i(Vector2i(p) - Vector2i(r, r), Vector2i(r * 2, r * 2))
	return [full, full.intersection(Rect2i(Vector2i.ZERO, img.get_size()))]


static func begin(cv, p: Vector2, smudge: bool) -> void:
	_smudge = smudge
	_carry = null
	_pos = p
	_pm = PackedByteArray()
	dab(cv, p)


static func _radius(cv) -> int:
	return clampi(int(cv.eff_size() * 0.5), 2, 200)


static func dab(cv, p: Vector2) -> void:
	if _smudge:
		_smudge_dab(cv, p)
		return
	var img: Image = cv.current.image
	var r := _radius(cv)
	var rr := _rect(img, p, r)
	var full: Rect2i = rr[0]
	var cl: Rect2i = rr[1]
	if not cl.has_area():
		return
	img.convert(Image.FORMAT_RGBA8)
	var strength := clampf(cv.brush_opacity, 0.05, 1.0)
	_disk_origin = full.position
	_blur_dab(img, img.get_region(cl), cl, r, strength)


static func _smudge_dab(cv, p: Vector2) -> void:
	var img: Image = cv.current.image
	img.convert(Image.FORMAT_RGBA8)
	var r := _radius(cv)
	var full := Rect2i(Vector2i((p - Vector2(r, r)).round()), Vector2i(r * 2, r * 2))
	var n := mini(r * 2, 48)
	var reg := img.get_region(full)
	reg.premultiply_alpha()
	if n != r * 2:
		reg.resize(n, n, Image.INTERPOLATE_BILINEAR)
	var d := reg.get_data()
	if _pm.size() != d.size() or _work != n:
		_pm = d
		_work = n
		return
	var k := lerpf(0.6, 0.96, sqrt(clampf(cv.brush_opacity, 0.0, 1.0)))
	var m := _mask(n / 2).get_data()
	var carry := PackedByteArray()
	carry.resize(d.size())
	for o in range(0, d.size(), 4):
		var t := int(m[o + 3] * k)
		var u := 255 - t
		var cr := (d[o] * u + _pm[o] * t + 127) / 255
		var cg := (d[o + 1] * u + _pm[o + 1] * t + 127) / 255
		var cb := (d[o + 2] * u + _pm[o + 2] * t + 127) / 255
		var al := (d[o + 3] * u + _pm[o + 3] * t + 127) / 255
		carry[o] = cr
		carry[o + 1] = cg
		carry[o + 2] = cb
		carry[o + 3] = al
		if al > 0:
			d[o] = mini(255, cr * 255 / al)
			d[o + 1] = mini(255, cg * 255 / al)
			d[o + 2] = mini(255, cb * 255 / al)
		d[o + 3] = al
	_pm = carry
	var out := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, d)
	if n != r * 2:
		out.resize(r * 2, r * 2, Image.INTERPOLATE_BILINEAR)
	img.blit_rect_mask(out, _mask(r), Rect2i(0, 0, r * 2, r * 2), full.position)


static func _blur_dab(img: Image, under: Image, cl: Rect2i, r: int, strength: float) -> void:
	var kind := int(CtSettings.g("rt_kind"))
	var amt := clampf(float(CtSettings.g("rt_amount")), 0.05, 1.0)
	var f := int(round(float(r) / 3.2 * (0.5 + amt * 1.5) * (0.6 + strength * 0.8)))
	if kind == 1:
		f = int(f * 1.6)
	f = maxi(clampi(f, 3, 48), int(ceil(float(maxi(cl.size.x, cl.size.y)) / 40.0)))
	var w := maxi(1, cl.size.x / f)
	var h := maxi(1, cl.size.y / f)
	var b := under.duplicate() as Image
	b.premultiply_alpha()
	b.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var dat := b.get_data()
	var cnt := w * h
	var sr := 0
	var sg := 0
	var sb := 0
	var sa := 0
	for i in cnt:
		var o := i * 4
		sr += dat[o]
		sg += dat[o + 1]
		sb += dat[o + 2]
		sa += dat[o + 3]
	var ar := 0
	var ag := 0
	var ab := 0
	if sa > 1:
		ar = mini(255, int(float(sr) / sa * 255.0))
		ag = mini(255, int(float(sg) / sa * 255.0))
		ab = mini(255, int(float(sb) / sa * 255.0))
	for i in cnt:
		var o := i * 4
		var al := dat[o + 3]
		if al > 1:
			dat[o] = mini(255, dat[o] * 255 / al)
			dat[o + 1] = mini(255, dat[o + 1] * 255 / al)
			dat[o + 2] = mini(255, dat[o + 2] * 255 / al)
		else:
			dat[o] = ar
			dat[o + 1] = ag
			dat[o + 2] = ab
			dat[o + 3] = 0
	b = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, dat)
	b.resize(maxi(w, cl.size.x / 2), maxi(h, cl.size.y / 2), Image.INTERPOLATE_BILINEAR)
	b.resize(cl.size.x, cl.size.y, Image.INTERPOLATE_CUBIC)
	var dm := _disk(r).get_region(Rect2i(cl.position - _disk_origin, cl.size))
	img.blit_rect_mask(b, dm, Rect2i(Vector2i.ZERO, cl.size), cl.position)


static var _disks := {}
static var _disk_origin := Vector2i.ZERO


static func _disk(r: int) -> Image:
	var edge := clampf(float(CtSettings.g("rt_edge")), 0.4, 1.0)
	var dkey := r * 100 + int(edge * 100.0)
	if _disks.has(dkey):
		return _disks[dkey]
	var n := r * 2
	var d := PackedByteArray()
	d.resize(n * n * 4)
	for y in n:
		for x in n:
			var o := (y * n + x) * 4
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a := clampf((r * edge - dist) / maxf(1.0, r * edge * 0.35), 0.0, 1.0)
			if a > 0.0:
				a = a * a * (3.0 - 2.0 * a)
				d[o] = 255
				d[o + 1] = 255
				d[o + 2] = 255
				d[o + 3] = int(a * 255.0)
	var im := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, d)
	if _disks.size() > 12:
		_disks.clear()
	_disks[dkey] = im
	return im


static func stroke(cv, from: Vector2, to: Vector2) -> void:
	if _smudge:
		var sp := maxf(1.0, _radius(cv) * 0.18)
		var cnt := int(_pos.distance_to(to) / sp)
		if cnt > 12:
			cnt = 12
			sp = _pos.distance_to(to) / cnt
		for i in cnt:
			_pos = _pos.move_toward(to, sp)
			_smudge_dab(cv, _pos)
		return
	var step := maxf(1.0, cv.eff_size() * (0.12 if _smudge else 0.16))
	step = maxf(step, from.distance_to(to) / 14.0)
	var n := mini(int(from.distance_to(to) / step), 18)
	var t0 := Time.get_ticks_usec()
	for i in range(1, n + 1):
		dab(cv, from.lerp(to, float(i) / n))
		if Time.get_ticks_usec() - t0 > 9000:
			break
