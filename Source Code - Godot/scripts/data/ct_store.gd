class_name CtStore
extends RefCounted

const LEGACY_ROOT := "user://gallery"
static var _migrated := false


static func new_id(doc_name := "Karya") -> String:
	var base := CtPaths.safe(doc_name)
	var id := base
	var n := 2
	while FileAccess.file_exists(CtPaths.project_file(id)):
		id = "%s %d" % [base, n]
		n += 1
	return id


static var _task := -1
static var _task_id := ""


static func busy() -> bool:
	return _task >= 0 and not WorkerThreadPool.is_task_completed(_task)


static func flush() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_task_id = ""


static func pack_doc(l: Dictionary) -> void:
	if l.has("_img"):
		var im: Image = l["_img"]
		l.erase("_img")
		CtLayerPng.pack(im, l)
	if l.has("_mask"):
		l["mask"] = (l["_mask"] as Image).save_png_to_buffer()
		l.erase("_mask")
	for c in l.get("children", []):
		pack_doc(c)


static func _readable(id: String) -> String:
	if id == _task_id:
		flush()
	var p := CtPaths.project_file(id)
	if FileAccess.file_exists(p):
		return p
	if FileAccess.file_exists(p + ".tmp"):
		return p + ".tmp"
	return p


static func _read_header(id: String) -> Dictionary:
	var f := FileAccess.open(_readable(id), FileAccess.READ)
	if f == null:
		return {}
	var h = f.get_var()
	return h if h is Dictionary else {}


static func _write(id: String, header: Dictionary, doc: Dictionary) -> void:
	flush()
	_meta_cache.erase(id)
	_write_file(CtPaths.project_file(id), header, doc)


static func _write_file(path: String, header: Dictionary, doc: Dictionary) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		CtBattery.alert.call_deferred("Gagal menyimpan", "Tidak bisa menulis file (kode %d). Periksa izin atau ruang penyimpanan." % FileAccess.get_open_error(), "error")
		return
	f.store_var(header)
	f.store_var(doc)
	var werr := f.get_error()
	f.close()
	if werr != OK:
		DirAccess.remove_absolute(tmp)
		CtBattery.alert.call_deferred("Gagal menyimpan", "Penulisan terhenti (kode %d). Ruang penyimpanan mungkin penuh." % werr, "error")
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.copy_absolute(tmp, path)
		DirAccess.remove_absolute(tmp)


static func list() -> Array:
	flush()
	_migrate_legacy()
	var out: Array = []
	var d := DirAccess.open(CtPaths.root())
	if d == null:
		return out
	for fn in d.get_files():
		if fn.get_extension().to_lower() != "retsu":
			continue
		var m := read_meta(fn.get_basename())
		if not m.is_empty():
			out.append(m)
	out.sort_custom(func(a, b): return a["modified"] > b["modified"])
	return out


static var _meta_cache := {}


static func read_meta(id: String) -> Dictionary:
	var mt := FileAccess.get_modified_time(_readable(id))
	var hit = _meta_cache.get(id)
	if hit != null and hit[0] == mt:
		return (hit[1] as Dictionary).duplicate(true)
	var m := _read_meta_raw(id)
	if mt > 0 and not m.is_empty():
		_meta_cache[id] = [mt, m.duplicate(true)]
	return m


static func cached_thumb(id: String) -> Texture2D:
	if not _thumb_cache.has(id):
		return null
	var key := "%s:%d" % [id, FileAccess.get_modified_time(_readable(id))]
	return _thumb_cache[id][1] if _thumb_cache[id][0] == key else null


static func _read_meta_raw(id: String) -> Dictionary:
	var h := _read_header(id)
	var m = h.get("meta", {})
	if m is Dictionary and not (m as Dictionary).is_empty():
		var mm: Dictionary = m
		mm["id"] = id
		return mm
	return {}


static func save(id: String, doc_name: String, canvas: DrawCanvas, background := false) -> void:
	flush()
	var old := read_meta(id)
	var meta := {"id": id, "name": doc_name, "modified": int(Time.get_unix_time_from_system()),
		"w": canvas.doc_size.x, "h": canvas.doc_size.y, "anim": canvas.anim,
		"frames": canvas.root.children.size()}
	if old.has("stack"):
		meta["stack"] = old["stack"]
	if old.has("fav"):
		meta["fav"] = old["fav"]
	if old.has("order"):
		meta["order"] = old["order"]
	var cover: Image = null
	if old.get("video", false):
		meta["video"] = true
		for tr: Dictionary in canvas.tracks:
			var fr: Array = tr.get("frames", [])
			if not fr.is_empty() and fr[0] is String:
				var im := Image.load_from_file(fr[0])
				if im != null:
					im.resize(360, maxi(1, 360 * im.get_height() / im.get_width()))
					cover = im
					break
	var job := {}
	if cover == null:
		if canvas.anim:
			cover = canvas.cover_image()
		else:
			job = canvas.thumb_job()
	var doc := canvas.serialize(true)
	var path := CtPaths.project_file(id)
	_meta_cache.erase(id)
	var work := func():
		pack_doc(doc["root"])
		var th: Image = cover if cover != null else DrawCanvas.compose_thumb(job)
		_write_file(path, {"meta": meta, "thumb": th.save_png_to_buffer()}, doc)
	if background and not OS.has_feature("web"):
		_task_id = id
		_task = WorkerThreadPool.add_task(work)
	else:
		work.call()


static func load_doc(id: String) -> Dictionary:
	var f := FileAccess.open(_readable(id), FileAccess.READ)
	if f == null:
		return {}
	f.get_var()
	var v = f.get_var()
	return v if v is Dictionary else {}


static var _thumb_cache := {}


static func thumb(id: String) -> Texture2D:
	var key := "%s:%d" % [id, FileAccess.get_modified_time(_readable(id))]
	if _thumb_cache.has(id) and _thumb_cache[id][0] == key:
		return _thumb_cache[id][1]
	var b = _read_header(id).get("thumb", PackedByteArray())
	if b is PackedByteArray and not (b as PackedByteArray).is_empty():
		var img := Image.new()
		if img.load_png_from_buffer(b) == OK and not img.is_empty():
			var lim: int = [360, 260, 180][CtPerf.tier()]
			if img.get_width() > lim:
				img.resize(lim, maxi(1, img.get_height() * lim / img.get_width()), Image.INTERPOLATE_BILINEAR)
			var tex := ImageTexture.create_from_image(img)
			_thumb_cache[id] = [key, tex]
			return tex
	return null


static func _rewrite_meta(id: String, mod: Callable) -> void:
	var h := _read_header(id)
	var d := load_doc(id)
	if h.is_empty() or d.is_empty():
		return
	var m: Dictionary = h["meta"]
	mod.call(m)
	_write(id, h, d)


static func set_fav(id: String, on: bool) -> void:
	flush()
	var f := FileAccess.open(_readable(id), FileAccess.READ)
	if f == null:
		return
	var h = f.get_var()
	if not (h is Dictionary) or not ((h as Dictionary).get("meta") is Dictionary):
		return
	var rest := f.get_buffer(f.get_length() - f.get_position())
	f.close()
	h["meta"]["fav"] = on
	var path := CtPaths.project_file(id)
	var w := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if w == null:
		return
	w.store_var(h)
	w.store_buffer(rest)
	var ok := w.get_error() == OK
	w.close()
	if ok:
		DirAccess.rename_absolute(path + ".tmp", path)


static func rename(id: String, new_name: String) -> void:
	flush()
	var nid := id
	if CtPaths.safe(new_name) != id:
		nid = new_id(new_name)
	_rewrite_meta(id, func(m: Dictionary):
		m["name"] = new_name
		m["id"] = nid)
	if nid != id:
		DirAccess.rename_absolute(CtPaths.project_file(id), CtPaths.project_file(nid))
		CtCache.rename(id, nid)


static func delete(id: String) -> void:
	flush()
	_meta_cache.erase(id)
	DirAccess.remove_absolute(CtPaths.project_file(id))
	CtCache.clear(id)


static func duplicate(id: String) -> void:
	flush()
	var m := read_meta(id)
	if m.is_empty():
		return
	var nid := new_id(String(m["name"]) + " salinan")
	DirAccess.copy_absolute(CtPaths.project_file(id), CtPaths.project_file(nid))
	_rewrite_meta(nid, func(mm: Dictionary):
		mm["id"] = nid
		mm["name"] = String(mm["name"]) + " salinan"
		mm["modified"] = int(Time.get_unix_time_from_system()))


static func set_stack(id: String, stack: String, order := -1) -> void:
	flush()
	var src := _readable(id)
	var f := FileAccess.open(src, FileAccess.READ)
	if f == null:
		return
	var h = f.get_var()
	if not (h is Dictionary) or not ((h as Dictionary).get("meta") is Dictionary):
		f.close()
		return
	var rest := f.get_buffer(f.get_length() - f.get_position())
	f.close()
	var m: Dictionary = (h as Dictionary)["meta"]
	if stack == "":
		m.erase("stack")
		m.erase("order")
	else:
		m["stack"] = stack
		if order >= 0:
			m["order"] = order
	var path := CtPaths.project_file(id)
	var tmp := path + ".tmp"
	var w := FileAccess.open(tmp, FileAccess.WRITE)
	if w == null:
		return
	w.store_var(h)
	w.store_buffer(rest)
	var werr := w.get_error()
	w.close()
	if werr != OK:
		DirAccess.remove_absolute(tmp)
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.copy_absolute(tmp, path)
		DirAccess.remove_absolute(tmp)


static func flat_image(id: String) -> Image:
	var d := load_doc(id)
	return flat_from_dict(d) if not d.is_empty() else null


static func flat_from_dict(d: Dictionary) -> Image:
	var sz: Array = d["size"]
	var img := Image.create(sz[0], sz[1], false, Image.FORMAT_RGBA8)
	img.fill(Color.html(d.get("bg", "ffffffff")) if d.get("bgv", true) else Color(0, 0, 0, 0))
	var layers: Array = []
	_flat(d["root"], layers, 1.0, d.get("anim", false))
	for e in layers:
		var r := CtLayerPng.rect_image(e[0])
		if r.is_empty():
			continue
		var im: Image = r["img"]
		var m := Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
		m.fill(Color(1, 1, 1, e[1]))
		img.blend_rect_mask(im, m, Rect2i(Vector2i.ZERO, im.get_size()), r["pos"])
	return img


static func save_raw(id: String, doc_name: String, d: Dictionary) -> void:
	var img := flat_from_dict(d)
	var th := img.duplicate() as Image
	th.resize(360, maxi(1, int(360.0 * th.get_height() / th.get_width())), Image.INTERPOLATE_BILINEAR)
	var sz: Array = d["size"]
	var meta := {"id": id, "name": doc_name, "modified": int(Time.get_unix_time_from_system()),
		"w": sz[0], "h": sz[1], "anim": d.get("anim", false), "frames": d["root"]["children"].size()}
	_write(id, {"meta": meta, "thumb": th.save_png_to_buffer()}, d)


static func _flat(l: Dictionary, out: Array, op: float, only_first: bool) -> void:
	var kids: Array = l["children"]
	if only_first and l.get("name", "") == "root" and not kids.is_empty():
		kids = [kids[0]]
	for c in kids:
		if not c.get("visible", true) or c.get("is_reference", false):
			continue
		var o: float = op * float(c.get("opacity", 1.0))
		if c["group"]:
			_flat(c, out, o, false)
		elif c.has("png"):
			out.append([c, o])


static func export_png(id: String) -> String:
	var img := flat_image(id)
	if img == null:
		return "Gagal mengekspor."
	var nm: String = String(read_meta(id).get("name", id))
	return CtIO.write_export(img.save_png_to_buffer(), nm, "png")


static func _migrate_legacy() -> void:
	if _migrated:
		return
	_migrated = true
	var d := DirAccess.open(LEGACY_ROOT)
	if d == null:
		return
	for id in d.get_directories():
		var base := LEGACY_ROOT + "/" + id
		var mf := FileAccess.open(base + "/meta.json", FileAccess.READ)
		var df := FileAccess.open(base + "/doc.ctsu", FileAccess.READ)
		if mf == null or df == null:
			continue
		var meta = JSON.parse_string(mf.get_as_text())
		var doc = df.get_var()
		if not (meta is Dictionary) or not (doc is Dictionary):
			continue
		var nm := String((meta as Dictionary).get("name", "Karya"))
		var nid := new_id(nm)
		(meta as Dictionary)["id"] = nid
		var tb := FileAccess.get_file_as_bytes(base + "/thumb.png")
		_write(nid, {"meta": meta, "thumb": tb}, doc)
		for fn in DirAccess.open(base).get_files():
			DirAccess.remove_absolute(base + "/" + fn)
		DirAccess.remove_absolute(base)
