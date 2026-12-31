class_name CtAssets
extends RefCounted

static var API_KEY := _load_key()
const BASE_URL := "https://rationatsu.base44.app/functions"
const EP_ALL := "https://rationatsu.base44.app/functions/getCreTsuAssets"
const EP_FONT := "https://rationatsu.base44.app/functions/getCreTsuAssets?category=font"
const EP_BRUSH_PACK := "https://rationatsu.base44.app/functions/getCreTsuAssets?category=brush_pack"
const EP_ART_TEMPLATE := "https://rationatsu.base44.app/functions/getCreTsuAssets?category=art_template"
const EP_DETAIL := "https://rationatsu.base44.app/functions/getCreTsuAssetDetail?id={asset_id}"
const CATS := ["", "font", "brush_pack", "art_template", "installed"]
const CAT_NAMES := ["Semua", "Font", "Brush", "Template", "Terpasang"]

static var _thumbs := {}


static func endpoint(cat: String) -> String:
	match cat:
		"font":
			return EP_FONT
		"brush_pack":
			return EP_BRUSH_PACK
		"art_template":
			return EP_ART_TEMPLATE
	return EP_ALL


class Req extends RefCounted:
	var node: HTTPRequest
	var cb: Callable

	var url := ""
	var guard: WeakRef

	func done(result: int, code: int, h: PackedStringArray, body: PackedByteArray) -> void:
		for line in h:
			var low := line.to_lower()
			if low.begins_with("content-disposition:"):
				CtAssets._cd[url] = {"name": CtAssets._cd_name(line)}
		var ok := result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
		if is_instance_valid(node):
			node.queue_free()
		if guard != null and guard.get_ref() == null:
			return
		if cb.is_valid():
			cb.call(ok, code, body)


static func http_get(host: Node, url: String, cb: Callable, guard: Node = null) -> void:
	var r := HTTPRequest.new()
	r.timeout = 40.0
	r.use_threads = true
	host.add_child(r)
	var q := Req.new()
	q.node = r
	q.cb = cb
	q.url = url
	if guard != null:
		q.guard = weakref(guard)
	r.set_meta("req", q)
	r.request_completed.connect(q.done)
	var headers := PackedStringArray(["Accept: application/json"])
	if url.begins_with(BASE_URL):
		headers.append("x-api-key: " + API_KEY)
	if r.request(url, headers) != OK:
		r.queue_free()
		cb.call(false, 0, PackedByteArray())


static func _parse(body: PackedByteArray) -> Dictionary:
	var v = JSON.parse_string(body.get_string_from_utf8())
	return v if v is Dictionary else {}


static func _img(b: PackedByteArray) -> Image:
	var im := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if b.size() > 8:
		if b[0] == 0x89 and b[1] == 0x50:
			err = im.load_png_from_buffer(b)
		elif b[0] == 0xFF and b[1] == 0xD8:
			err = im.load_jpg_from_buffer(b)
		elif b[0] == 0x52 and b[1] == 0x49:
			err = im.load_webp_from_buffer(b)
	return im if err == OK and not im.is_empty() else null



const S_BG := Color("#1b2229")
const S_HEAD := Color("#202a33")
const S_CARD := Color("#222c35")
const S_LINE := Color("#36434e")
const S_TXT := Color("#f1f4f6")
const S_DIM := Color("#8b98a3")
const S_ACC := Color("#2fc4d6")


const UI := 1.35


static func _lbl(t: String, size: int, color: Color, bold := false) -> Label:
	var l := CtDialog.label(t, roundi(size * UI), color, bold, false)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


static func _flat(t: String, size: int, color: Color, bg := Color.TRANSPARENT, border := Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", roundi(size * UI))
	b.custom_minimum_size.y = 40
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, color)
	var sb := CtTheme.box(bg, 6, border, 1 if border.a > 0.0 else 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	return b


static func _tab_style(b: Button, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.border_color = S_ACC if on else Color.TRANSPARENT
	sb.border_width_bottom = 2
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, S_TXT if on else S_DIM)


static func open(main: Node) -> void:
	_tq.clear()
	_t_active = 0
	var layer := CanvasLayer.new()
	layer.layer = 90
	main.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = S_BG
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	back.add_child(load("res://scripts/ui/ct_wallpaper.gd").new())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var page := CtDialog._pad(v, 0, 0, 0, 4)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(page)
	var ed = main.get("editor")
	if ed != null and is_instance_valid(ed):
		for side in ["offset_left", "offset_top", "offset_right", "offset_bottom"]:
			page.set(side, ed.get(side))
	var width: float = main.get_viewport().get_visible_rect().size.x
	var gutter := int(clampf(width * 0.05, 8.0, 80.0))
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", CtTheme.box(S_HEAD, 0))
	v.add_child(head)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	head.add_child(CtDialog._pad(top, 8, 4, 8, 4))
	var x := _flat("←", 18, S_TXT)
	x.pressed.connect(layer.queue_free)
	top.add_child(x)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo_wide.png") as Texture2D
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(120, 40)
	top.add_child(logo)
	var th := HFlowContainer.new()
	th.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.alignment = FlowContainer.ALIGNMENT_CENTER
	top.add_child(th)
	var search := LineEdit.new()
	search.placeholder_text = "Cari kuas, font, template..."
	search.clear_button_enabled = true
	search.custom_minimum_size = Vector2(minf(260.0, width * 0.3), 42)
	search.add_theme_font_size_override("font_size", 17)
	search.add_theme_color_override("font_color", S_TXT)
	search.add_theme_color_override("font_placeholder_color", S_DIM)
	search.add_theme_stylebox_override("normal", CtTheme.box(S_CARD, 6, S_LINE, 1))
	search.add_theme_stylebox_override("focus", CtTheme.box(S_CARD, 6, S_ACC, 1))
	top.add_child(search)
	var line := ColorRect.new()
	line.color = S_LINE
	line.custom_minimum_size.y = 1
	v.add_child(CtDialog._pad(line, gutter, 0, gutter, 0))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(_lbl("Toko Aset", 19, S_TXT, true))
	var status := _lbl("", 12, S_DIM)
	status.clip_text = true
	titles.add_child(status)
	var bar := HBoxContainer.new()
	bar.add_child(titles)
	var sort := _flat("Default ▾", 12, S_TXT, S_CARD, S_LINE)
	sort.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(sort)
	v.add_child(CtDialog._pad(bar, gutter, 2, gutter, 2))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 6
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	var lm := CtDialog._pad(list, gutter, 0, gutter, 8)
	lm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(lm)
	var filter := func(t: String):
		var q := t.strip_edges().to_lower()
		for c in list.get_children():
			var cards: Array = c.get_children() if c is GridContainer else [c]
			for card in cards:
				card.visible = q == "" or String(card.get_meta("q", "")).contains(q)
	search.text_changed.connect(filter)
	var st := {"cat": 0, "az": false, "arr": []}
	var render := func():
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
		var arr: Array = (st["arr"] as Array).duplicate()
		if st["az"]:
			arr.sort_custom(func(p, q): return String(p.get("title", "")).naturalnocasecmp_to(String(q.get("title", ""))) < 0)
		var cols := clampi(int((width - gutter * 2) / 230.0), 1, 4)
		for group in [["brush_pack", "Koleksi Kuas"], ["font", "Font"], ["art_template", "Template"], ["", "Lainnya"]]:
			var part := arr.filter(func(a):
				var c := String(a.get("category", ""))
				return c == group[0] if group[0] != "" else not c in ["brush_pack", "font", "art_template"])
			if part.is_empty():
				continue
			list.add_child(_lbl(group[1], 15, S_TXT, true))
			var grid := GridContainer.new()
			grid.columns = cols
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 10)
			list.add_child(grid)
			for a in part:
				var it := _item(main, a, status)
				it.set_meta("q", (String(a.get("title", "")) + " " + String(a.get("description", "")) + " " + String(a.get("author", ""))).to_lower())
				grid.add_child(it)
		filter.call(search.text)
	var load_cat := func(cat: String):
		st["cat"] = cat
		st["arr"] = []
		search.text = ""
		_drop_cb(sc)
		for c in list.get_children():
			c.queue_free()
		status.text = "Memuat..."
		if cat == "installed":
			_installed_rows(main, list, status, layer, sc)
			return
		http_get(main, endpoint(cat), func(ok: bool, code: int, body: PackedByteArray):
			if String(st["cat"]) != cat:
				return
			var d := _parse(body)
			if not ok or String(d.get("status", "")) != "success":
				status.text = "Gagal memuat (HTTP %d). Periksa koneksi internet." % code
				return
			st["arr"] = d.get("assets", [])
			if cat in ["palette", "texture", "model_3d"]:
				st["arr"] = (st["arr"] as Array).filter(func(a): return String(a.get("category", "")) == cat)
			status.text = "%d aset" % (st["arr"] as Array).size()
			render.call(), list)
	var cats := [["Semua", ""], ["Kuas", "brush_pack"], ["Font", "font"], ["Template", "art_template"], ["Palet Warna", "palette"], ["Tekstur", "texture"], ["Model 3D", "model_3d"], ["Koleksi Saya", "installed"]]
	for pair in cats:
		var t := _flat(pair[0], 12, S_DIM)
		_tab_style(t, pair[1] == "")
		t.pressed.connect(func():
			for c in th.get_children():
				_tab_style(c, c == t)
			load_cat.call(pair[1]))
		th.add_child(t)
	sort.pressed.connect(func():
		st["az"] = not st["az"]
		sort.text = "A–Z ▾" if st["az"] else "Default ▾"
		if String(st["cat"]) != "installed" and not (st["arr"] as Array).is_empty():
			render.call())
	v.add_child(sc)
	load_cat.call("")


static func _item(main: Node, a: Dictionary, status: Label) -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", CtTheme.box(S_CARD, 8, S_LINE, 1))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	pc.add_child(CtDialog._pad(col, 8, 8, 8, 8))
	var frame := PanelContainer.new()
	frame.clip_contents = true
	var is_font := String(a.get("category", "")) == "font"
	frame.add_theme_stylebox_override("panel", CtTheme.box(Color("#f4f4f2"), 6))
	frame.custom_minimum_size.y = 108
	col.add_child(frame)
	var th := TextureRect.new()
	th.custom_minimum_size = Vector2(0, 108)
	th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(th)
	if is_font and String(a.get("file_url", "")) != "":
		var pv := _lbl("Aa Bb 123", 22, Color("#20262c"))
		pv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pv.clip_text = true
		frame.add_child(pv)
		_font_preview(main, String(a["file_url"]), pv)
	var url := String(a.get("thumbnail_url", ""))
	if url != "":
		var cp := "user://cache/asset_thumbs/%s.png" % url.md5_text()
		if _thumbs.has(url):
			th.texture = _thumbs[url]
		elif FileAccess.file_exists(cp):
			var cim := Image.load_from_file(cp)
			if cim != null and not cim.is_empty():
				_thumbs[url] = ImageTexture.create_from_image(cim)
				th.texture = _thumbs[url]
		else:
			_thumb_fetch(main, url, func(ok: bool, _c: int, body: PackedByteArray):
				var im := _img(body) if ok else null
				if im != null and is_instance_valid(th):
					DirAccess.make_dir_recursive_absolute("user://cache/asset_thumbs")
					im.save_png(cp)
					var t := ImageTexture.create_from_image(im)
					_thumbs[url] = t
					th.texture = t, th)
	var tl := _lbl(String(a.get("title", "Asset")), 13, S_TXT, true)
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(tl)
	var kb := int(a.get("file_size_kb", 0))
	var meta := _lbl("%s • %s" % [String(a.get("author", "-")), ("%.1f MB" % (kb / 1024.0)) if kb >= 1024 else "%d KB" % kb], 11, S_DIM)
	meta.clip_text = true
	col.add_child(meta)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var kind: String = {"font": "Font", "brush_pack": "Kuas", "art_template": "Template"}.get(String(a.get("category", "")), "Aset")
	var chip := _flat(kind, 11, S_TXT, Color.TRANSPARENT, S_LINE)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chip)
	var free := bool(a.get("is_free", true))
	var price := _lbl("Gratis" if free else "%d Thoin" % int(a.get("price_thoin", 0)), 12, S_ACC)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.clip_text = true
	row.add_child(price)
	var b := _flat("Unduh", 11, S_TXT, Color("#2b3742"), S_LINE)
	b.disabled = not free
	b.pressed.connect(func(): _install(main, a, b, status))
	row.add_child(b)
	return pc


static func _font_preview(main: Node, url: String, lbl: Label) -> void:
	var cp := "user://cache/asset_fonts/%s.bin" % url.md5_text()
	var apply := func(bytes: PackedByteArray):
		if not is_instance_valid(lbl):
			return
		var fb := bytes
		if fb.size() > 4 and fb[0] == 0x50 and fb[1] == 0x4B:
			var tmp := ProjectSettings.globalize_path("user://assets_tmp/pv.zip")
			DirAccess.make_dir_recursive_absolute(tmp.get_base_dir())
			var f := FileAccess.open(tmp, FileAccess.WRITE)
			f.store_buffer(bytes)
			f.close()
			var z := ZIPReader.new()
			fb = PackedByteArray()
			if z.open(tmp) == OK:
				for e in z.get_files():
					if e.get_extension().to_lower() in ["ttf", "otf"]:
						fb = z.read_file(e)
						break
				z.close()
		if fb.is_empty():
			return
		var ff := FontFile.new()
		ff.data = fb
		lbl.add_theme_font_override("font", ff)
	if FileAccess.file_exists(cp):
		apply.call(FileAccess.get_file_as_bytes(cp))
		return
	http_get(main, url, func(ok: bool, _c: int, body: PackedByteArray):
		if not ok or body.size() > 8000000:
			return
		DirAccess.make_dir_recursive_absolute("user://cache/asset_fonts")
		var f := FileAccess.open(cp, FileAccess.WRITE)
		if f != null:
			f.store_buffer(body)
			f.close()
		apply.call(body), lbl)


static func _install(main: Node, a: Dictionary, btn: Button, status: Label) -> void:
	btn.disabled = true
	btn.text = "..."
	var id := String(a.get("id", ""))
	var wb = weakref(btn)
	var ws = weakref(status)
	http_get(main, EP_DETAIL.replace("{asset_id}", id.uri_encode()), func(ok: bool, _c: int, body: PackedByteArray):
		var d := _parse(body) if ok else {}
		var det: Dictionary = d.get("asset", d) if d.get("asset", d) is Dictionary else {}
		var furl := String(det.get("file_url", a.get("file_url", "")))
		if furl == "":
			if ws.get_ref(): ws.get_ref().text = "File asset tidak tersedia."
			if wb.get_ref(): wb.get_ref().text = "Unduh"
			if wb.get_ref(): wb.get_ref().disabled = false
			return
		if ws.get_ref(): ws.get_ref().text = CtI18n.t("Mengunduh ") + String(a.get("title", "")) + "..."
		http_get(main, furl, func(ok2: bool, code: int, data: PackedByteArray):
			if not ok2 or data.is_empty():
				if ws.get_ref(): ws.get_ref().text = "Unduhan gagal (HTTP %d)." % code
				if wb.get_ref(): wb.get_ref().text = "Coba lagi"
				if wb.get_ref(): wb.get_ref().disabled = false
				return
			var msg := _save_and_apply(main, a, furl, data)
			if ws.get_ref(): ws.get_ref().text = msg
			if wb.get_ref(): wb.get_ref().text = "Terpasang"
			main._toast(msg)))


static func fonts_dir() -> String:
	return CtPaths.system_dir().path_join("Fonts")


static func templates_dir() -> String:
	return CtPaths.system_dir().path_join("Templates")


static func installed_fonts() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(fonts_dir()):
		return out
	for f in DirAccess.get_files_at(fonts_dir()):
		if f.get_extension().to_lower() in ["ttf", "otf"]:
			out.append(fonts_dir().path_join(f))
	return out


const PAGE := 5
const FILE_EXT := ["retsu", "psd", "png", "jpg", "jpeg", "webp", "ttf", "otf"]


static func _drop_cb(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	var cb: Callable = sc.get_meta("pack_cb", Callable())
	if cb.is_valid() and bar.value_changed.is_connected(cb):
		bar.value_changed.disconnect(cb)
	sc.set_meta("pack_cb", Callable())


static func _installed_packs() -> Array:
	var out: Array = []
	var fonts := installed_fonts()
	if not fonts.is_empty():
		out.append({"name": "Font", "files": fonts})
	var td := templates_dir()
	if DirAccess.dir_exists_absolute(td):
		for d in DirAccess.get_directories_at(td):
			var fs: Array = _walk(td.path_join(d)).filter(func(x): return String(x).get_extension().to_lower() in FILE_EXT)
			if not fs.is_empty():
				out.append({"name": d, "files": fs})
		var loose: Array = []
		for f in DirAccess.get_files_at(td):
			if f.get_extension().to_lower() in FILE_EXT:
				loose.append(td.path_join(f))
		if not loose.is_empty():
			out.append({"name": "Lainnya", "files": loose})
	return out


static func _installed_rows(main: Node, list: VBoxContainer, status: Label, layer: Node, sc: ScrollContainer) -> void:
	_drop_cb(sc)
	var packs := _installed_packs()
	if packs.is_empty():
		status.text = "Belum ada asset terpasang."
		return
	status.text = "%d paket terpasang" % packs.size()
	for p in packs:
		var pk: Dictionary = p
		var row := _simple_row("📁 %s · %d item" % [pk["name"], (pk["files"] as Array).size()], "Buka", func(): _open_pack(main, list, status, layer, sc, pk))
		row.set_meta("q", String(pk["name"]).to_lower())
		list.add_child(row)


static func _open_pack(main: Node, list: VBoxContainer, status: Label, layer: Node, sc: ScrollContainer, pk: Dictionary) -> void:
	_drop_cb(sc)
	for c in list.get_children():
		c.queue_free()
	sc.scroll_vertical = 0
	var files: Array = pk["files"]
	status.text = "📁 %s · %d item" % [pk["name"], files.size()]
	list.add_child(_simple_row("⬅ Semua paket", "Kembali", func(): _installed_rows(main, list, status, layer, sc)))
	var st := {"n": 0}
	var more := func():
		var end := mini(int(st["n"]) + PAGE, files.size())
		for i in range(int(st["n"]), end):
			list.add_child(_file_row(main, String(files[i]), layer))
		st["n"] = end
	more.call()
	var bar := sc.get_v_scroll_bar()
	var chk := func(_v: float):
		if int(st["n"]) < files.size() and bar.value + bar.page >= bar.max_value - 120.0:
			more.call()
	bar.value_changed.connect(chk)
	sc.set_meta("pack_cb", chk)
	var fill := func():
		for _i in 4:
			await sc.get_tree().process_frame
			if not is_instance_valid(sc) or int(st["n"]) >= files.size():
				return
			if bar.max_value <= bar.page + 40.0:
				more.call()
			else:
				return
	fill.call()


static func _file_row(main: Node, f: String, layer: Node) -> Control:
	var ext := f.get_extension().to_lower()
	var is_font := ext in ["ttf", "otf"]
	var is_img := ext in ["png", "jpg", "jpeg", "webp"]
	var cap := ("Font · " if is_font else (CtI18n.t("Gambar · ") if is_img else "Template · ")) + f.get_file()
	var row := _simple_row(cap, "Pakai" if is_font else ("Layer" if is_img else "Buka"), func():
		if is_font:
			CtSettings.set_v("txt_font", f)
			main._toast("Font dipakai di tool Teks.")
		elif is_img and main.canvas.root != null and main.editor.visible:
			CtImportLayer.open(main, f)
			layer.queue_free()
		else:
			main._import_doc(f)
			layer.queue_free())
	if is_img:
		var im := CtIO.load_image(f)
		if im != null:
			im.resize(48, maxi(1, int(48.0 * im.get_height() / im.get_width())), Image.INTERPOLATE_BILINEAR)
			var tr := TextureRect.new()
			tr.texture = ImageTexture.create_from_image(im)
			tr.custom_minimum_size = Vector2(48, 48)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var hb := (row.get_child(0) as Control).get_child(0) as HBoxContainer
			hb.add_child(tr)
			hb.move_child(tr, 0)
	return row


static func _audio_tab(main: Node, list: VBoxContainer, status: Label, ambient: bool) -> void:
	var m: CtMusic = main.music
	if ambient:
		var files := CtMusic.list_audio(CtMusic.ambient_dir())
		status.text = "Ambient: %d file. Taruh mp3/ogg/wav di folder Ambient CreTsu." % files.size()
		for f in files:
			list.add_child(_simple_row("🌿 " + String(f).get_file().get_basename(), "Putar/Stop", func(): m.play_ambient(f)))
		return
	status.text = "Musik: %d lagu" % m.tracks.size()
	list.add_child(_simple_row("📁 Import folder musik", "Pilih", func():
		m.import_folder(func():
			if is_instance_valid(list):
				for c in list.get_children():
					c.queue_free()
				_audio_tab(main, list, status, false))))
	list.add_child(_simple_row("🎚 Equalizer", "Buka", func(): m.open_eq()))
	var tl := VBoxContainer.new()
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.fill_track_list(tl, func(): status.text = CtI18n.t("Memutar: ") + m.title())
	list.add_child(tl)


static func _walk(dir: String) -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_walk(dir.path_join(d)))
	return out


static func _simple_row(text: String, btn: String, cb: Callable) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.07), 14))
	var h := HBoxContainer.new()
	pc.add_child(CtDialog._pad(h, 12, 8, 10, 8))
	var l := CtDialog.label(text, 14, CtTheme.TXT, false, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = 60
	h.add_child(l)
	var b := Button.new()
	b.text = btn
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", CtTheme.ACCENT)
	b.pressed.connect(cb)
	h.add_child(b)
	return pc


static func _unzip(zip_path: String, dest: String) -> Array:
	var out: Array = []
	var z := ZIPReader.new()
	if z.open(zip_path) != OK:
		return out
	DirAccess.make_dir_recursive_absolute(dest)
	for e in z.get_files():
		if e.ends_with("/") or e.get_file().begins_with(".") or e.begins_with("__MACOSX"):
			continue
		var p := dest.path_join(e.get_file())
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(z.read_file(e))
			f.close()
			out.append(p)
	z.close()
	return out


static var _cd: Dictionary = {}
static var _tq: Array = []
static var _t_active := 0
const MAX_THUMB := 3


static func _cd_name(line: String) -> String:
	var i := line.to_lower().find("filename*=")
	if i >= 0:
		var v := line.substr(i + 10).split(";")[0].strip_edges()
		var q := v.find("''")
		return (v.substr(q + 2) if q >= 0 else v).uri_decode().get_file().validate_filename()
	i = line.to_lower().find("filename=")
	if i >= 0:
		return line.substr(i + 9).split(";")[0].strip_edges().trim_prefix('"').trim_suffix('"').get_file().validate_filename()
	return ""


static func _thumb_fetch(main: Node, url: String, cb: Callable, guard: Node) -> void:
	_tq.append([main, url, cb, weakref(guard)])
	_thumb_pump()


static func _thumb_pump() -> void:
	while _t_active < MAX_THUMB and not _tq.is_empty():
		var j: Array = _tq.pop_front()
		var m: Node = j[0]
		if not is_instance_valid(m):
			continue
		_t_active += 1
		var cb: Callable = j[2]
		var ref: WeakRef = j[3]
		http_get(m, String(j[1]), func(ok: bool, c: int, body: PackedByteArray):
			_t_active = maxi(0, _t_active - 1)
			if ref.get_ref() != null:
				cb.call(ok, c, body)
			_thumb_pump())


static func _file_name(a: Dictionary, url: String) -> String:
	var n := ""
	if _cd.has(url):
		n = String((_cd[url] as Dictionary).get("name", ""))
	if n == "":
		n = url.split("?")[0].split("#")[0].get_file().uri_decode().validate_filename()
	if n == "" or not n.contains("."):
		var exts := {"font": "ttf", "brush_pack": "brushset", "art_template": "retsu"}
		var ext: String = exts.get(String(a.get("category", "")), "bin")
		n = CtIO.export_name(String(a.get("title", "asset"))) + "." + ext
	return n


static func _save_and_apply(main: Node, a: Dictionary, url: String, data: PackedByteArray) -> String:
	var cat := String(a.get("category", ""))
	var tmp := ProjectSettings.globalize_path("user://assets_tmp")
	DirAccess.make_dir_recursive_absolute(tmp)
	var fname := _file_name(a, url)
	var is_zip := data.size() > 4 and data[0] == 0x50 and data[1] == 0x4B
	var path := tmp.path_join(fname)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Gagal menyimpan file asset."
	f.store_buffer(data)
	f.close()
	var files: Array = [path]
	if is_zip and cat != "brush_pack":
		var dest := fonts_dir() if cat == "font" else templates_dir().path_join(CtIO.export_name(String(a.get("title", "asset"))))
		files = _unzip(path, dest)
		DirAccess.remove_absolute(path)
	elif cat == "font":
		DirAccess.make_dir_recursive_absolute(fonts_dir())
		var fp := fonts_dir().path_join(fname)
		DirAccess.copy_absolute(path, fp)
		DirAccess.remove_absolute(path)
		files = [fp]
	elif cat == "art_template":
		var td := templates_dir()
		DirAccess.make_dir_recursive_absolute(td)
		var tp := td.path_join(fname)
		DirAccess.copy_absolute(path, tp)
		DirAccess.remove_absolute(path)
		files = [tp]
	match cat:
		"font":
			var fonts: Array = files.filter(func(x): return String(x).get_extension().to_lower() in ["ttf", "otf"])
			if fonts.is_empty():
				return "Tidak ada file font di asset ini."
			CtSettings.set_v("txt_font", fonts[0])
			return "%d font terpasang. Pilih di tool Teks > Font." % fonts.size()
		"brush_pack":
			var cnt := 0
			var err := ""
			var r := CtProcreate.import_file(path)
			cnt = int(r.get("count", 0))
			err = String(r.get("error", ""))
			if cnt == 0 and is_zip:
				for x in _unzip(path, tmp.path_join("bp")):
					var r2 := CtProcreate.import_file(x)
					cnt += int(r2.get("count", 0))
					DirAccess.remove_absolute(x)
			CtBrushes.reload_custom()
			DirAccess.remove_absolute(path)
			return "%d brush ditambahkan ke daftar kuas." % cnt if cnt > 0 else (err if err != "" else "Tidak ada brush yang terbaca.")
		"art_template":
			var docs: Array = files.filter(func(x): return String(x).get_extension().to_lower() in ["retsu", "psd"])
			var imgs: Array = files.filter(func(x): return String(x).get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"])
			if docs.size() == 1 and imgs.is_empty():
				main._import_doc(docs[0])
				return "Template terpasang dan dibuka."
			if docs.is_empty() and imgs.is_empty():
				return "Tidak ada file template yang dikenali."
			return "%d file terpasang. Buka tab Terpasang, ketuk gambar untuk impor sebagai layer." % files.size()
	return "Asset diunduh."


static func _load_key() -> String:
	var c := ConfigFile.new()
	if c.load("res://secrets.cfg") != OK:
		return ""
	return String(c.get_value("assets", "api_key", ""))
