class_name CtExif
extends RefCounted


static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"orient": 1, "thumb": PackedByteArray()}
	return parse(f.get_buffer(mini(f.get_length(), 262144)))


static func parse(b: PackedByteArray) -> Dictionary:
	var out := {"orient": 1, "thumb": PackedByteArray()}
	if b.size() < 4 or b[0] != 0xFF or b[1] != 0xD8:
		return out
	var i := 2
	while i + 4 <= b.size() and b[i] == 0xFF:
		var marker := b[i + 1]
		var ln := (b[i + 2] << 8) | b[i + 3]
		if marker == 0xDA or ln < 2:
			break
		if marker == 0xE1 and i + 10 < b.size() and b[i + 4] == 0x45 and b[i + 5] == 0x78:
			_tiff(b.slice(i + 10, mini(i + 2 + ln, b.size())), out)
			break
		i += 2 + ln
	return out


static func _u16(t: PackedByteArray, o: int, le: bool) -> int:
	return t[o] | (t[o + 1] << 8) if le else (t[o] << 8) | t[o + 1]


static func _u32(t: PackedByteArray, o: int, le: bool) -> int:
	if le:
		return _u16(t, o, le) | (_u16(t, o + 2, le) << 16)
	return (_u16(t, o, le) << 16) | _u16(t, o + 2, le)


static func _tiff(t: PackedByteArray, out: Dictionary) -> void:
	if t.size() < 8:
		return
	var le := t[0] == 0x49
	var ifd := _u32(t, 4, le)
	var at := 0
	var ln := 0
	for page in 2:
		if ifd <= 0 or ifd + 2 > t.size():
			break
		var n := _u16(t, ifd, le)
		for k in n:
			var e := ifd + 2 + k * 12
			if e + 12 > t.size():
				return
			var tag := _u16(t, e, le)
			if tag == 0x0112 and page == 0:
				out["orient"] = _u16(t, e + 8, le)
			elif tag == 0x0201:
				at = _u32(t, e + 8, le)
			elif tag == 0x0202:
				ln = _u32(t, e + 8, le)
		var nx := ifd + 2 + n * 12
		ifd = _u32(t, nx, le) if nx + 4 <= t.size() else 0
	if at > 0 and ln > 0 and at + ln <= t.size():
		out["thumb"] = t.slice(at, at + ln)


static func apply(img: Image, orient: int) -> void:
	match orient:
		2: img.flip_x()
		3: img.rotate_180()
		4: img.flip_y()
		5:
			img.rotate_90(CLOCKWISE)
			img.flip_x()
		6: img.rotate_90(CLOCKWISE)
		7:
			img.rotate_90(COUNTERCLOCKWISE)
			img.flip_x()
		8: img.rotate_90(COUNTERCLOCKWISE)
