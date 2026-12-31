class_name CtIO
extends RefCounted

const MIME := {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "psd": "image/vnd.adobe.photoshop", "retsu": "application/octet-stream"}
const IMPORT_FILTER := "*.png, *.jpg, *.jpeg, *.webp, *.psd, *.retsu, *.mp4, *.gif, *.mov, *.webm ; Gambar, PSD, .retsu, MP4 & GIF"


static func doc_from_image(img: Image, layer_name := "Gambar", cap := 0) -> Dictionary:
	img.convert(Image.FORMAT_RGBA8)
	var m := maxi(img.get_width(), img.get_height())
	var lim := mini(CtPsd.MAX_SIDE, cap) if cap > 0 else CtPsd.MAX_SIDE
	if m > lim:
		var k := float(lim) / m
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var l := CtPsd._layer_dict(layer_name, false)
	CtLayerPng.pack(img, l)
	var root := CtPsd._layer_dict("root", true)
	root["children"].append(l)
	return {"v": 1, "size": [img.get_width(), img.get_height()], "bg": "ffffffff", "bgv": true, "anim": false,
		"fps": 12, "onion_n": 2, "onion_op": 0.4, "playback": 0, "anim_bg": false, "anim_fg": false,
		"cur": [0], "root": root}


static func import_file(path: String, cap := 0) -> Dictionary:
	var ext := path.get_extension().to_lower()
	if ext == "retsu":
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			return {"error": "File .retsu tidak bisa dibaca."}
		f.get_var()
		var d = f.get_var()
		if not (d is Dictionary) or not (d as Dictionary).has("root"):
			return {"error": "File .retsu rusak atau bukan dari CreTsu."}
		return {"doc": d}
	if ext == "psd":
		var b := FileAccess.get_file_as_bytes(path)
		if b.is_empty():
			return {"error": "File tidak bisa dibaca."}
		return CtPsd.read(b)
	var img := load_image(path)
	if img == null:
		return {"error": "Gagal membuka gambar (format tidak dikenali atau file rusak)."}
	return {"doc": doc_from_image(img, path.get_file().get_basename(), cap)}


static func load_image(path: String) -> Image:
	var b := FileAccess.get_file_as_bytes(path)
	var im := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if b.size() > 8:
		if b[0] == 0x89 and b[1] == 0x50:
			err = im.load_png_from_buffer(b)
		elif b[0] == 0xFF and b[1] == 0xD8:
			err = im.load_jpg_from_buffer(b)
			if err == OK:
				CtExif.apply(im, CtExif.parse(b.slice(0, 262144))["orient"])
		elif b[0] == 0x52 and b[1] == 0x49:
			err = im.load_webp_from_buffer(b)
		elif b[0] == 0x42 and b[1] == 0x4D:
			err = im.load_bmp_from_buffer(b)
	if err != OK:
		im = Image.load_from_file(path)
	return null if im == null or im.is_empty() else im


static func encode(fmt: String, doc: Dictionary, img: Image) -> PackedByteArray:
	match fmt:
		"png":
			return img.save_png_to_buffer()
		"jpg", "jpeg":
			var flat := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
			flat.fill(Color.WHITE)
			var c := img.duplicate() as Image
			c.convert(Image.FORMAT_RGBA8)
			flat.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i.ZERO)
			flat.convert(Image.FORMAT_RGB8)
			return flat.save_jpg_to_buffer(0.92)
		"psd":
			return CtPsd.write(doc, img)
	return PackedByteArray()


static func deliver(_host: Node, bytes: PackedByteArray, base: String, fmt: String, done: Callable, proj_id := "") -> void:
	if bytes.is_empty():
		done.call("Gagal mengekspor.")
		return
	if OS.has_feature("web"):
		var fname := "%s.%s" % [_safe(base), fmt]
		JavaScriptBridge.download_buffer(bytes, fname, MIME[fmt])
		done.call(CtI18n.t("Diunduh: ") + fname)
		return
	resolve_dir(_host, func(dir: String):
		if dir == "":
			done.call("Ekspor dibatalkan.")
			return
		done.call(write_export(bytes, base, fmt, dir, proj_id)))


static func resolve_dir(host: Node, cb: Callable) -> void:
	if OS.has_feature("web") or int(CtSettings.g("export_mode")) == 1:
		cb.call(CtPaths.auto_export_dir())
		return
	var start := String(CtSettings.g("export_last_path"))
	if start == "":
		start = CtPaths.auto_export_dir()
	CtFolderPicker.open(host, start, func(d: String):
		CtSettings.set_v("export_last_path", d)
		cb.call(d), func(): cb.call(""), "Pilih folder ekspor")


static func write_export(bytes: PackedByteArray, base: String, fmt: String, out_dir := "", proj_id := "") -> String:
	CtPaths.ensure()
	var dir := out_dir if out_dir != "" else CtPaths.auto_export_dir()
	var note := ""
	var path := _write_unique(bytes, dir, base, fmt)
	if path == "" and dir != CtPaths.auto_export_dir():
		dir = CtPaths.auto_export_dir()
		path = _write_unique(bytes, dir, base, fmt)
		note = " (folder pilihan tidak bisa ditulis, disimpan ke folder otomatis)"
	var saved_ms := false
	if path == "" and OS.get_name() == "Android":
		saved_ms = _android_store(bytes, "%s.%s" % [_safe(base), fmt], MIME.get(fmt, "application/octet-stream"), "Documents/CreTsu/Export", false)
		if saved_ms:
			path = "Documents/CreTsu/Export/%s.%s" % [_safe(base), fmt]
	if path == "":
		return CtI18n.t("Gagal menulis ke: ") + dir
	_scan(path, MIME.get(fmt, "application/octet-stream"))
	var extra := ""
	if fmt in ["png", "jpg", "jpeg", "webp", "gif"] and bool(CtSettings.g("export_pictures")):
		var pic := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if OS.get_name() == "Android":
			if _android_store(bytes, "%s.%s" % [_safe(base), fmt], MIME[fmt], "Pictures/CreTsu", true):
				extra = "\nSalinan di Pictures/CreTsu"
			else:
				extra = "\n(Gagal menyalin ke Pictures)"
		elif pic != "":
			var pdir := pic.path_join("CreTsu")
			if pdir != dir:
				var pp := _write_unique(bytes, pdir, base, fmt)
				if pp != "":
					_scan(pp, MIME[fmt])
					extra = "\nSalinan di Pictures/CreTsu"
	CtStore.flush()
	if proj_id != "" and FileAccess.file_exists(CtPaths.project_file(proj_id)):
		var pb := FileAccess.get_file_as_bytes(CtPaths.project_file(proj_id))
		if not pb.is_empty():
			var rp := _write_unique(pb, dir, base, "retsu")
			if rp == "" and OS.get_name() == "Android" and _android_store(pb, "%s.retsu" % _safe(base), "application/octet-stream", "Documents/CreTsu/Export", false):
				extra += "\nProject .retsu ikut disimpan"
			elif rp != "":
				_scan(rp, "application/octet-stream")
				extra += "\nProject .retsu ikut disimpan"
	return CtI18n.t("Tersimpan: ") + path + note + extra


static func _write_unique(bytes: PackedByteArray, dir: String, base: String, ext: String) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var nm := _safe(base)
	var path := dir.path_join("%s.%s" % [nm, ext])
	var n := 2
	while FileAccess.file_exists(path):
		path = dir.path_join("%s %d.%s" % [nm, n, ext])
		n += 1
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(bytes)
	f.close()
	return path


static func _android_store(bytes: PackedByteArray, name: String, mime: String, rel_path: String, image: bool) -> bool:
	if not Engine.has_singleton("AndroidRuntime"):
		return false
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	var CV = JavaClassWrapper.wrap("android.content.ContentValues")
	var UR = JavaClassWrapper.wrap("android.net.Uri")
	if act == null or CV == null or UR == null:
		return false
	var res = act.getContentResolver()
	var vals = CV.call("ContentValues")
	vals.put("_display_name", name)
	vals.put("mime_type", mime)
	vals.put("relative_path", rel_path)
	var coll = UR.parse("content://media/external/images/media" if image else "content://media/external/file")
	var uri = res.insert(coll, vals)
	if uri == null:
		push_warning("MediaStore insert gagal: " + name)
		return false
	var os = res.openOutputStream(uri)
	if os == null:
		return false
	os.write(bytes)
	os.close()
	return true


static func _scan(path: String, mime: String) -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	var MS = JavaClassWrapper.wrap("android.media.MediaScannerConnection")
	if act == null or MS == null:
		return
	MS.scanFile(act, PackedStringArray([path]), PackedStringArray([mime]), null)


static func export_flow(host: Node, img: Image, doc: Dictionary, base: String, fmt: String, done: Callable, proj_id := "") -> void:
	if CtSettings.g("sig_enabled") and CtSignature.exists():
		CtSignature.place(host, img, done, func(out: Image):
			_encode_and_deliver(host, out, doc, base, fmt, done, proj_id))
	else:
		_encode_and_deliver(host, img, doc, base, fmt, done, proj_id)


static func _encode_and_deliver(host: Node, img: Image, doc: Dictionary, base: String, fmt: String, done: Callable, proj_id: String) -> void:
	var out := [PackedByteArray()]
	if CtPerf.tier() > 0:
		var card := CtBusy.open(host, CtI18n.t("Menyimpan project..."))
		while CtStore.busy():
			await host.get_tree().process_frame
		CtStore.flush()
		CtBusy.close(card)
	await CtBusy.run(host, func():
		if doc.has("root"):
			CtStore.pack_doc(doc["root"])
		out[0] = encode(fmt, doc, img), CtI18n.t("Mengekspor %s...") % fmt.to_upper())
	while CtStore.busy():
		await host.get_tree().process_frame
	CtStore.flush()
	deliver(host, out[0], base, fmt, done, proj_id)


static func pick_file(host: Node, filters: PackedStringArray, cb: Callable) -> void:
	var Media = load("res://scripts/ui/ct_media.gd")
	var exts: Array = []
	var media := true
	for f in filters:
		for e in f.split(";")[0].split(","):
			var x := e.strip_edges().trim_prefix("*.")
			exts.append(x)
			media = media and x in Media.ALL
	if media and OS.get_name() == "Android":
		Media.open(host, exts, cb, func(): _file_dialog(host, filters, cb))
		return
	_file_dialog(host, filters, cb)


static func _file_dialog(host: Node, filters: PackedStringArray, cb: Callable) -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.use_native_dialog = true
	fd.filters = filters
	fd.file_selected.connect(func(p: String):
		cb.call(p)
		fd.queue_free())
	fd.canceled.connect(fd.queue_free)
	host.add_child(fd)
	fd.popup_centered(Vector2i(800, 500))


static func export_name(s: String, package := false) -> String:
	var out := ""
	for ch in s:
		if ch.unicode_at(0) > 127 or ch.is_valid_int() or ch in " _-" or ch.to_lower() != ch.to_upper():
			out += ch
	out = out.strip_edges()
	if out == "":
		out = "Untitled Artwork"
	return out.replace(" ", "_") if package else out


static func _safe(s: String) -> String:
	return export_name(s)
