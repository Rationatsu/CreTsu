class_name CtProcreate
extends RefCounted

static func import_file(path: String) -> Dictionary:
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.size() < 4:
		return {"count": 0, "error": "File kosong atau tidak terbaca."}
	if raw[0] == 0x50 and raw[1] == 0x4B:
		return _import_zip(path)
	return CtBrushes.import_text(raw.get_string_from_utf8())


static func _import_zip(path: String) -> Dictionary:
	var zr := ZIPReader.new()
	if zr.open(path) != OK:
		return {"count": 0, "error": "Gagal membuka file kuas."}
	var files := zr.get_files()
	var n := 0
	for f in files:
		if not f.ends_with("Brush.archive") or f.contains("Reset/"):
			continue
		var dir := f.substr(0, f.length() - "Brush.archive".length())
		var shape: Image = null
		if files.has(dir + "Shape.png"):
			shape = Image.new()
			if shape.load_png_from_buffer(zr.read_file(dir + "Shape.png")) != OK:
				shape = null
		if not _convert(zr.read_file(f), shape).is_empty():
			n += 1
	zr.close()
	if n == 0:
		return {"count": 0, "error": "Tidak ada kuas yang bisa dibaca di file ini."}
	return {"count": n, "error": ""}


static func _deref(objs: Array, v: Variant) -> Variant:
	if v is Dictionary and (v as Dictionary).has("__uid"):
		var i := int(v["__uid"])
		return objs[i] if i < objs.size() else null
	return v


static func _num(objs: Array, root: Dictionary, key: String, def: float) -> float:
	var v = _deref(objs, root.get(key, def))
	return float(v) if (v is int or v is float) else def


static func _convert(bytes: PackedByteArray, shape: Image) -> Dictionary:
	var arc = CtBplist.parse(bytes)
	if not (arc is Dictionary) or not (arc as Dictionary).has("$objects"):
		return {}
	var objs: Array = arc["$objects"]
	var top = arc.get("$top", {})
	var root = _deref(objs, (top as Dictionary).get("root")) if top is Dictionary else null
	if not (root is Dictionary):
		return {}
	var d := CtBrushes.new_from({})
	d["id"] = CtBrushes.new_id()
	var nm = _deref(objs, root.get("name"))
	d["name"] = String(nm).strip_edges() if nm is String and String(nm).strip_edges() != "" else "Kuas impor"
	d["spacing"] = maxf(0.04, _num(objs, root, "plotSpacing", 0.1))
	d["p_size"] = clampf(_num(objs, root, "dynamicsPressureSize", 0.5), 0.0, 1.0)
	d["p_opacity"] = clampf(_num(objs, root, "dynamicsPressureOpacity", 0.3), 0.0, 1.0)
	d["smooth"] = clampf(_num(objs, root, "plotSmoothing", 0.0), 0.0, 1.0)
	d["follow"] = bool(_deref(objs, root.get("shapeAzimuth", false))) or _num(objs, root, "shapeRotation", 0.0) >= 0.5
	d["j_size"] = clampf(_num(objs, root, "dynamicsJitterSize", 0.0), 0.0, 1.0)
	d["j_op"] = clampf(_num(objs, root, "dynamicsJitterOpacity", 0.0), 0.0, 1.0)
	d["scatter"] = 0.0
	d["paint_size"] = clampf(_num(objs, root, "paintSize", 0.15), 0.02, 1.0)
	d["paint_op"] = clampf(_num(objs, root, "paintOpacity", 1.0), 0.05, 1.0)
	var inverted := bool(_deref(objs, root.get("shapeInverted", false)))
	if shape != null and not shape.is_empty():
		var sq := shape.duplicate() as Image
		sq.convert(Image.FORMAT_L8)
		sq.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		sq.convert(Image.FORMAT_RGBA8)
		var data := sq.get_data()
		for i in range(0, data.size(), 4):
			var a := data[i]
			data[i + 3] = 255 - a if inverted else a
			data[i] = 255
			data[i + 1] = 255
			data[i + 2] = 255
		sq = Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, data)
		CtPaths.ensure()
		var fn := "%s.png" % d["id"]
		sq.save_png(CtPaths.brushes_dir().path_join(fn))
		d["shape_png"] = fn
		d["round"] = false
		d["frames"] = 1
	else:
		d["round"] = true
		var gp := String(_deref(objs, root.get("bundledShapePath", "")))
		d["hardness"] = 0.05 if gp.contains("Ultra-Soft") else (0.3 if gp.contains("Soft") else 0.8)
	CtBrushes.save_custom(d)
	return d
