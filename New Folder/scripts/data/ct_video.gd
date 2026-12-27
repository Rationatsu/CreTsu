class_name CtVideo
extends RefCounted

const LONG_SIDE := [1280, 1920, 2560, 3840]
const RES_NAMES := ["720p", "1080p", "2K", "4K"]
const POS_NAMES := ["Atas kiri", "Atas kanan", "Bawah kiri", "Bawah kanan"]
const VIDEO_EXT := ["mp4", "mov", "webm", "mkv", "gif"]
const WM_DEFAULT := "res://assets/watermark.png"
const MAX_TASKS := 4

static var exporting := false


static func wm_user_path() -> String:
	return CtPaths.signature_dir().path_join("watermark.png")


static func watermark_image() -> Image:
	var img: Image = null
	if FileAccess.file_exists(wm_user_path()):
		img = Image.load_from_file(wm_user_path())
	if img == null or img.is_empty():
		img = Image.load_from_file(WM_DEFAULT) if FileAccess.file_exists(WM_DEFAULT) else null
	if img == null:
		var tex := load(WM_DEFAULT) as Texture2D
		img = tex.get_image() if tex != null else null
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func import_watermark(path: String) -> String:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return "Gagal membuka gambar watermark."
	img.convert(Image.FORMAT_RGBA8)
	var m := maxi(img.get_width(), img.get_height())
	if m > 600:
		var k := 600.0 / m
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	CtPaths.ensure()
	DirAccess.make_dir_recursive_absolute(CtPaths.signature_dir())
	return "" if img.save_png(wm_user_path()) == OK else "Gagal menyimpan watermark."


static func finish_frame(img: Image, osz: Vector2i, wm: Image, pos: int) -> void:
	if img.get_size() != osz:
		img.resize(osz.x, osz.y, Image.INTERPOLATE_LANCZOS if osz.x < img.get_width() else Image.INTERPOLATE_BILINEAR)
	if wm == null:
		return
	var ww := maxi(8, int(osz.x * clampf(float(CtSettings.g("wm_size")), 5.0, 60.0) / 100.0))
	var hh := maxi(1, int(float(wm.get_height()) * ww / wm.get_width()))
	var w2 := wm.duplicate() as Image
	w2.resize(ww, hh, Image.INTERPOLATE_LANCZOS)
	var mg := int(osz.x * 0.03)
	var x := mg if pos in [0, 2] else osz.x - ww - mg
	var y := mg if pos in [0, 1] else osz.y - hh - mg
	img.blend_rect(w2, Rect2i(0, 0, ww, hh), Vector2i(x, y))


static func out_size(doc: Vector2i, long_side: int) -> Vector2i:
	var k := float(long_side) / maxi(doc.x, doc.y)
	return Vector2i(maxi(2, int(round(doc.x * k / 2.0)) * 2), maxi(2, int(round(doc.y * k / 2.0)) * 2))


static func _ffmpeg() -> String:
	if OS.get_name() == "Android" or OS.has_feature("web"):
		return ""
	var exe := "ffmpeg.exe" if OS.get_name() == "Windows" else "ffmpeg"
	for c in [OS.get_executable_path().get_base_dir().path_join(exe), "ffmpeg"]:
		if OS.execute(c, ["-version"], []) == 0:
			return c
	return ""


static func _run_ff(tree: SceneTree, ff: String, args: Array) -> int:
	var st := {"code": -999, "done": false}
	var th := Thread.new()
	th.start(func():
		var o := []
		st["code"] = OS.execute(ff, args, o, true)
		st["done"] = true)
	while not st["done"]:
		await tree.process_frame
	th.wait_to_finish()
	return int(st["code"])



static func open_export(main: Node) -> void:
	var cv: DrawCanvas = main.canvas
	if not cv.anim:
		main._toast("Mode animasi belum aktif.")
		return
	var limited := (CtStudio.inst != null or not cv.tracks.is_empty()) and not CtPremium.is_premium_active()
	if limited and CtVquota.remaining() <= 0:
		CtDialog.confirm(main, "Fitur Premium", "Kuota export video bulan ini (2 kali) sudah habis. Export tanpa batas ada di CreTsu Premium.", "Buka Premium", func(): CtPremium.open(main))
		return
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 300
	if limited:
		v.add_child(CtDialog.label("Sisa export video bulan ini: %d dari 2" % CtVquota.remaining(), 13, CtUi.DIM, false, false))
	v.add_theme_constant_override("separation", 8)
	v.add_child(CtDialog.label("Export", 13, CtUi.DIM, false, false))
	v.add_child(CtUi.segmented(RES_NAMES, clampi(int(CtSettings.g("vid_res")), 0, 3), func(i: int): CtSettings.set_v("vid_res", i)))
	v.add_child(CtDialog.label("Frame rate", 13, CtUi.DIM, false, false))
	v.add_child(CtUi.segmented(["30 fps", "60 fps"], clampi(int(CtSettings.g("vid_fps")), 0, 1), func(i: int): CtSettings.set_v("vid_fps", i)))
	v.add_child(CtDialog.label("as", 13, CtUi.DIM, false, false))
	v.add_child(CtUi.segmented(["MP4", "GIF"], clampi(int(CtSettings.g("vid_fmt")), 0, 1), func(i: int): CtSettings.set_v("vid_fmt", i)))
	var g := CtUi.group(v)
	CtUi.switch_row(g, "Add watermark", CtSettings.g("wm_on"), func(on: bool): CtSettings.set_v("wm_on", on))
	CtUi.choice_row(main, g, "Position", POS_NAMES, clampi(int(CtSettings.g("wm_pos")), 0, 3), func(i: int): CtSettings.set_v("wm_pos", i))
	CtUi.slider_row(g, "Ukuran watermark", 5.0, 60.0, 1.0, clampf(float(CtSettings.g("wm_size")), 5.0, 60.0), func(x: float): return "%d%%" % int(x), func(x: float): CtSettings.set_v("wm_size", int(x)))
	CtUi.button_row(g, "Import own watermark", false, func():
		CtIO.pick_file(main, PackedStringArray(["*.png, *.webp, *.jpg, *.jpeg ; Gambar"]), func(p: String):
			var err := import_watermark(p)
			main._toast(err if err != "" else "Watermark diganti.")))
	if FileAccess.file_exists(wm_user_path()):
		CtUi.button_row(g, "Reset watermark", true, func():
			DirAccess.remove_absolute(wm_user_path())
			main._toast("Watermark bawaan dipakai."))
	CtDialog.custom(main, "Export animation", v, "Export", func():
		if CtStudio.inst != null:
			_save_video(main)
		else:
			_ask_studio(main))


static func _ask_studio(main: Node) -> void:
	var d := CtDialog._frame(main, "Lanjut ke tahap editor video?",
		"Tambahkan teks, gambar, video, dan audio ke animasimu di Studio Experimental. Pilih \"Gak Dulu\" untuk langsung simpan ke galeri.", null)
	CtDialog.buttons(d, [["Gak Dulu", func(): _save_video(main)], ["Lanjutkan ke editor video", func(): _to_studio(main), "bold"]])


static func _to_studio(main: Node) -> void:
	var ui := CtIncident.progress(main, "Membuka editor video…")
	var tree := main.get_tree()
	for i in 5:
		CtIncident.set_progress(ui, (i + 1) * 0.2)
		await tree.create_timer(1.0).timeout
		if i == 2:
			CtStudio.open(main)
	CtIncident.finish(ui)


static func _save_video(main: Node) -> void:
		CtIO.resolve_dir(main, func(d: String):
			if d == "":
				main._toast("Ekspor dibatalkan.")
				return
			main._toast("Mengekspor animasi...")
			main._toast(await export_anim(main, d)))


static func _overlay(tree: SceneTree) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 160
	tree.root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.75)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	v.add_child(CtDialog.label("Mengekspor video...", 17, Color.WHITE, true))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(260, 10)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", CtTheme.box(Color(1, 1, 1, 0.18), 5))
	bar.add_theme_stylebox_override("fill", CtTheme.box(CtTheme.ACCENT, 5))
	v.add_child(bar)
	return {"layer": layer, "bar": bar}


static func export_anim(main: Node, out_dir: String) -> String:
	if exporting:
		return "Export sedang berjalan."
	var limited: bool = CtStudio.inst != null or not (main.canvas as DrawCanvas).tracks.is_empty()
	if limited and CtVquota.remaining() <= 0:
		return "Kuota export video bulan ini sudah habis. Export tanpa batas khusus Premium."
	exporting = true
	var tree := main.get_tree()
	var ov := _overlay(tree)
	var preview: SubViewport = CtStudio.inst.comp if CtStudio.inst != null else null
	if preview != null:
		preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var res: String = await _export(main, out_dir, ov["bar"])
	(ov["layer"] as CanvasLayer).queue_free()
	if is_instance_valid(preview):
		preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	exporting = false
	if limited and res.begins_with(CtI18n.t("Tersimpan: ")):
		CtVquota.consume()
	return res


static func _save_frame(img: Image, osz: Vector2i, wm: Image, pos: int, path: String) -> void:
	finish_frame(img, osz, wm, pos)
	match path.get_extension():
		"jpg":
			img.save_jpg(path, 0.97)
		"png":
			img.save_png(path)
		_:
			var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
			if f != null:
				f.store_buffer(img.get_data())


static func _render(cv: DrawCanvas, source: Callable, seq: Array, tmp: String, ext: String, osz: Vector2i, wm: Image, pos: int, bar: ProgressBar, upto: float) -> void:
	var uniq := {}
	for i in seq:
		uniq[i] = true
	var tasks: Array[int] = []
	var count := [0]
	var sink := func(idx: int, img: Image):
		tasks.append(WorkerThreadPool.add_task(_save_frame.bind(img, osz, wm, pos, tmp.path_join("u_%d.%s" % [idx, ext]))))
		count[0] += 1
		bar.value = upto * 100.0 * count[0] / uniq.size()
		while tasks.size() > MAX_TASKS:
			while not WorkerThreadPool.is_task_completed(tasks[0]):
				await cv.get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(tasks.pop_front())
	await source.call(seq, sink)
	for t in tasks:
		while not WorkerThreadPool.is_task_completed(t):
			await cv.get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(t)


static func _render_layered(cv: DrawCanvas, draw_seq: Array, times: Array, sink: Callable) -> void:
	var comp := CtComposer.new()
	cv.get_tree().root.add_child(comp)
	comp.setup(cv.doc_size, cv.doc_size, cv.tracks)
	var cache := {"i": -1, "tex": null}
	for t: int in times:
		var di: int = draw_seq[mini(t, draw_seq.size() - 1)]
		if cache["i"] != di:
			cache["i"] = di
			await cv.render_video_frames([di], func(_i: int, img: Image): cache["tex"] = ImageTexture.create_from_image(img))
		comp.show_at(t, cache["tex"])
		OS.low_processor_usage_mode = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := comp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		await sink.call(t, img)
	comp.queue_free()


static func _export(main: Node, out_dir: String, bar: ProgressBar) -> String:
	var cv: DrawCanvas = main.canvas
	var tree := main.get_tree()
	var long_side: int = LONG_SIDE[clampi(int(CtSettings.g("vid_res")), 0, 3)]
	var fps_out: int = [30, 60][clampi(int(CtSettings.g("vid_fps")), 0, 1)]
	var gif := int(CtSettings.g("vid_fmt")) == 1
	var wm: Image = watermark_image() if bool(CtSettings.g("wm_on")) else null
	var pos := clampi(int(CtSettings.g("wm_pos")), 0, 3)
	var seq: Array = cv.play_sequence()
	var draw_seq := seq
	var layered := not cv.tracks.is_empty()
	if layered:
		seq = range(CtStudio.length_of(cv, draw_seq.size()))
	var n := seq.size()
	if n < 1:
		return "Tidak ada frame untuk diekspor."
	var tmp := ProjectSettings.globalize_path("user://vid_tmp")
	_rm_dir(tmp)
	DirAccess.make_dir_recursive_absolute(tmp)
	var src_fps := maxi(1, cv.fps)
	var nm := String(main.cur_name) if main.cur_name != "" else "CreTsu"
	var ff := _ffmpeg()
	var android := OS.get_name() == "Android"
	var osz := out_size(cv.doc_size, mini(long_side, 1280) if (gif and ff == "") else long_side)

	var rate := int(AudioServer.get_mix_rate())
	var mixed := [PackedByteArray()]
	var mix_task := -1
	if not cv.audio.is_empty() or cv.tracks.any(func(t): return String(t.get("wav", "")) != ""):
		var clips := CtAnimAudio.prepare(cv, draw_seq)
		var secs := float(n) / src_fps
		mix_task = WorkerThreadPool.add_task(func(): mixed[0] = CtAnimAudio.mix_pcm(clips, secs, rate))

	var ext := "gif" if gif else "mp4"
	var tmpf := ProjectSettings.globalize_path("user://vid_out." + ext)
	DirAccess.remove_absolute(tmpf)
	var kind := "png" if gif else "jpg"
	var source := func(s: Array, sink: Callable):
		if layered:
			await _render_layered(cv, draw_seq, s, sink)
		else:
			await cv.render_video_frames(s, sink)
	await _render(cv, source, seq, tmp, kind, osz, wm, pos, bar, 0.5)
	if mix_task >= 0:
		while not WorkerThreadPool.is_task_completed(mix_task):
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(mix_task)
	var pcm: PackedByteArray = mixed[0]
	var has_audio := not pcm.is_empty()
	var wav := tmp.path_join("audio.wav")
	if has_audio:
		CtAnimAudio.save_wav(pcm, rate, wav)
	var progress := func(x: float): bar.value = 50.0 + x * 50.0
	var ok := false

	if ff != "" or gif:
		for i in n:
			DirAccess.copy_absolute(tmp.path_join("u_%d.%s" % [seq[i], kind]), tmp.path_join("f_%04d.%s" % [i + 1, kind]))

	if ff != "":
		var args: Array = ["-y", "-framerate", str(src_fps), "-i", tmp.path_join("f_%04d." + kind)]
		if gif:
			args += ["-vf", "fps=%d,split[a][b];[a]palettegen[p];[b][p]paletteuse" % mini(fps_out, 50), "-loop", "0", tmpf]
		else:
			if has_audio:
				args += ["-i", wav]
			args += ["-vf", "fps=%d,format=yuv420p" % fps_out, "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-movflags", "+faststart"]
			args += ["-c:a", "aac", "-b:a", "192k", "-shortest"] if has_audio else ["-an"]
			args.append(tmpf)
		ok = await _run_ff(tree, ff, args) == 0
	elif gif:
		ok = await _gif_encode(tree, tmp, n, osz, mini(fps_out, src_fps), src_fps, tmpf)
	elif android:
		var total := maxi(1, int(round(float(n) * fps_out / src_fps)))
		var sizes: Array = [osz]
		if maxi(osz.x, osz.y) > 1280:
			sizes.append(out_size(cv.doc_size, 1280))
		for sz: Vector2i in sizes:
			var cache := {"k": -1, "px": PackedByteArray()}
			var getter := func(i: int) -> PackedByteArray:
				var k: int = seq[mini(n - 1, int(float(i) * n / total))]
				if k != cache["k"]:
					cache["k"] = k
					var im := Image.load_from_file(tmp.path_join("u_%d.jpg" % k))
					var px := PackedByteArray()
					if im != null:
						im.convert(Image.FORMAT_RGBA8)
						if sz != im.get_size():
							im.resize(sz.x, sz.y, Image.INTERPOLATE_BILINEAR)
						px = im.get_data()
					cache["px"] = px
				return cache["px"]
			DirAccess.remove_absolute(tmpf)
			ok = await CtMux.android_mp4(tree, tmpf, sz, fps_out, total, getter, pcm, rate, progress)
			if ok:
				break

	var fallback := false
	if not ok and not gif:
		fallback = true
		ext = "avi"
		tmpf = ProjectSettings.globalize_path("user://vid_out.avi")
		var jpg := func(i: int) -> PackedByteArray:
			return FileAccess.get_file_as_bytes(tmp.path_join("u_%d.jpg" % seq[i]))
		ok = await CtMux.write_avi(tree, tmpf, n, jpg, osz, src_fps, pcm, rate, progress)

	var res := ""
	var mime: String = {"gif": "image/gif", "mp4": "video/mp4", "avi": "video/x-msvideo"}[ext]
	if ok and FileAccess.file_exists(tmpf):
		var outp := _unique(out_dir, nm, ext)
		if DirAccess.copy_absolute(tmpf, outp) != OK and not android:
			res = CtI18n.t("Gagal menulis: ") + outp
		else:
			if android:
				CtIO._android_store(FileAccess.get_file_as_bytes(tmpf), outp.get_file(), mime, "Pictures/CreTsu" if gif else "Movies/CreTsu", false)
			res = CtI18n.t("Tersimpan: ") + outp
			if fallback:
				res += "\n" + CtI18n.t("Encoder MP4 tidak tersedia, jadi disimpan sebagai AVI.")
	else:
		res = "Gagal membuat %s di perangkat ini." % ext.to_upper()
	if ok and gif and has_audio:
		var wout := _unique(out_dir, nm, "wav")
		if DirAccess.copy_absolute(wav, wout) == OK:
			if android:
				CtIO._android_store(FileAccess.get_file_as_bytes(wav), wout.get_file(), "audio/wav", "Music/CreTsu", false)
			res += "\n" + CtI18n.t("Audio disimpan terpisah: ") + wout
	DirAccess.remove_absolute(tmpf)
	_rm_dir(tmp)
	return res


static func _unique(dir: String, nm: String, ext: String) -> String:
	var base := CtIO.export_name(nm)
	var p := dir.path_join("%s.%s" % [base, ext])
	var i := 2
	while FileAccess.file_exists(p):
		p = dir.path_join("%s_%d.%s" % [base, i, ext])
		i += 1
	return p


static func _rm_dir(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	DirAccess.remove_absolute(d)



class BitW:
	var out := PackedByteArray()
	var buf := 0
	var nb := 0

	func put(code: int, bits: int) -> void:
		buf |= code << nb
		nb += bits
		while nb >= 8:
			out.append(buf & 255)
			buf >>= 8
			nb -= 8

	func flush() -> void:
		if nb > 0:
			out.append(buf & 255)
		buf = 0
		nb = 0


static func _lzw(idx: PackedByteArray) -> PackedByteArray:
	var w := BitW.new()
	var dict := {}
	var nxt := 258
	var bits := 9
	var maxc := 511
	w.put(256, bits)
	var prefix := int(idx[0])
	for i in range(1, idx.size()):
		var c := int(idx[i])
		var key := (prefix << 8) | c
		if dict.has(key):
			prefix = dict[key]
			continue
		w.put(prefix, bits)
		if nxt > maxc and bits < 12:
			bits += 1
			maxc = (1 << bits) - 1
		if nxt < 4096:
			dict[key] = nxt
			nxt += 1
		else:
			w.put(256, bits)
			dict.clear()
			nxt = 258
			bits = 9
			maxc = 511
		prefix = c
	w.put(prefix, bits)
	w.put(257, bits)
	w.flush()
	return w.out


static func _u16(f: FileAccess, v: int) -> void:
	f.store_8(v & 255)
	f.store_8((v >> 8) & 255)


static func _gif_encode(tree: SceneTree, dir: String, n: int, osz: Vector2i, eff_fps: int, src_fps: int, path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer("GIF89a".to_utf8_buffer())
	_u16(f, osz.x)
	_u16(f, osz.y)
	f.store_8(0xF7)
	f.store_8(0)
	f.store_8(0)
	for r in 6:
		for g in 6:
			for b in 6:
				f.store_8(r * 51)
				f.store_8(g * 51)
				f.store_8(b * 51)
	for i in 40:
		var v := int(i * 255.0 / 39.0)
		f.store_8(v)
		f.store_8(v)
		f.store_8(v)
	f.store_buffer(PackedByteArray([0x21, 0xFF, 0x0B]))
	f.store_buffer("NETSCAPE2.0".to_utf8_buffer())
	f.store_buffer(PackedByteArray([3, 1, 0, 0, 0]))
	var total := maxi(1, int(round(float(n) * eff_fps / src_fps)))
	var delay := maxi(2, int(round(100.0 / eff_fps)))
	for i in total:
		var k := mini(n - 1, int(float(i) * n / total))
		var im := Image.load_from_file(dir.path_join("f_%04d.png" % (k + 1)))
		if im == null or im.is_empty():
			continue
		im.convert(Image.FORMAT_RGBA8)
		var d := im.get_data()
		var idx := PackedByteArray()
		idx.resize(osz.x * osz.y)
		var j := 0
		for p in range(0, d.size(), 4):
			var a := d[p + 3]
			var r := d[p]
			var g := d[p + 1]
			var b := d[p + 2]
			if a < 255:
				r = (r * a + 255 * (255 - a)) / 255
				g = (g * a + 255 * (255 - a)) / 255
				b = (b * a + 255 * (255 - a)) / 255
			idx[j] = ((r + 25) / 51) * 36 + ((g + 25) / 51) * 6 + ((b + 25) / 51)
			j += 1
		f.store_buffer(PackedByteArray([0x21, 0xF9, 4, 0]))
		_u16(f, delay)
		f.store_buffer(PackedByteArray([0, 0]))
		f.store_8(0x2C)
		_u16(f, 0)
		_u16(f, 0)
		_u16(f, osz.x)
		_u16(f, osz.y)
		f.store_8(0)
		f.store_8(8)
		var z := _lzw(idx)
		var o := 0
		while o < z.size():
			var m := mini(255, z.size() - o)
			f.store_8(m)
			f.store_buffer(z.slice(o, o + m))
			o += m
		f.store_8(0)
		await tree.process_frame
	f.store_8(0x3B)
	f.close()
	return true



static func import_video(main: Node, path: String) -> void:
	main._toast("Mengimpor animasi...")
	var frames: Array[Image] = []
	var fps := 12
	var ext := path.get_extension().to_lower()
	if ext == "gif":
		var r := decode_gif(FileAccess.get_file_as_bytes(path))
		var tot := 0.0
		for e in r:
			frames.append(e["img"])
			tot += float(e["delay"])
		if not frames.is_empty() and tot > 0.0:
			fps = clampi(int(round(frames.size() / tot)), 1, 30)
	else:
		frames = await _extract_frames(main, path, fps)
	if frames.is_empty():
		main._toast("Gagal mengimpor: tidak ada frame yang terbaca.")
		return
	var sz := frames[0].get_size()
	var k := minf(1.0, (640.0 if frames.size() > 120 else 1280.0) / maxi(sz.x, sz.y))
	sz = Vector2i(maxi(2, int(sz.x * k)), maxi(2, int(sz.y * k)))
	main._new_doc(path.get_file().get_basename(), sz, true)
	var cv: DrawCanvas = main.canvas
	cv.fps = fps
	for i in frames.size():
		if i > 0:
			cv.add_frame()
		var im := frames[i]
		im.convert(Image.FORMAT_RGBA8)
		if im.get_size() != sz:
			im.resize(sz.x, sz.y, Image.INTERPOLATE_BILINEAR)
		var l: CtLayer = cv.current
		l.image.copy_from(im)
		l.texture.update(l.image)
		if i % 8 == 7:
			await main.get_tree().process_frame
	cv.free_caches()
	main._save_doc()
	main._toast("%d frame diimpor (%d fps)." % [frames.size(), fps])


static func _extract_frames(main: Node, path: String, fps: int) -> Array[Image]:
	var out: Array[Image] = []
	var ff := _ffmpeg()
	if ff != "":
		var tmp := ProjectSettings.globalize_path("user://vid_in")
		_rm_dir(tmp)
		DirAccess.make_dir_recursive_absolute(tmp)
		var vf := "fps=%d,scale='min(1280,iw)':-2" % fps
		await _run_ff(main.get_tree(), ff, ["-y", "-i", path, "-vf", vf, tmp.path_join("i_%04d.png")])
		for fn in DirAccess.get_files_at(tmp):
			var im := Image.load_from_file(tmp.path_join(fn))
			if im != null and not im.is_empty():
				out.append(im)
		_rm_dir(tmp)
		return out
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var MMR = JavaClassWrapper.wrap("android.media.MediaMetadataRetriever")
		var BB = JavaClassWrapper.wrap("java.nio.ByteBuffer")
		if MMR == null or BB == null:
			return out
		var r = MMR.call("MediaMetadataRetriever")
		r.setDataSource(path)
		var dur_ms := int(r.extractMetadata(9))
		var cnt := maxi(1, int(dur_ms * fps / 1000.0))
		for i in cnt:
			var bmp = r.getFrameAtTime(int(i * 1000000.0 / fps), 2)
			if bmp == null:
				continue
			var w: int = bmp.getWidth()
			var h: int = bmp.getHeight()
			var buf = BB.allocate(w * h * 4)
			bmp.copyPixelsToBuffer(buf)
			buf.rewind()
			var arr = buf.array()
			if arr != null:
				var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, PackedByteArray(arr))
				var lim := 640.0 if cnt > 120 else 1280.0
				if maxi(w, h) > lim:
					var s := lim / maxi(w, h)
					im.resize(int(w * s), int(h * s))
				out.append(im)
			if i % 4 == 3:
				await main.get_tree().process_frame
		r.release()
	return out


static func decode_gif(b: PackedByteArray) -> Array:
	var res: Array = []
	if b.size() < 13 or b.slice(0, 3).get_string_from_ascii() != "GIF":
		return res
	var W := b.decode_u16(6)
	var H := b.decode_u16(8)
	var fl := b[10]
	var p := 13
	var gct := PackedByteArray()
	if fl & 0x80:
		var sz := 3 * (1 << ((fl & 7) + 1))
		gct = b.slice(p, p + sz)
		p += sz
	var canvas := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var delay := 0.1
	var tr := -1
	var disp := 0
	while p < b.size():
		var t := b[p]
		p += 1
		if t == 0x3B:
			break
		if t == 0x21:
			var lab := b[p]
			p += 1
			if lab == 0xF9 and b[p] >= 4:
				var pk := b[p + 1]
				disp = (pk >> 2) & 7
				delay = maxf(0.02, b.decode_u16(p + 2) / 100.0)
				tr = b[p + 4] if (pk & 1) else -1
			while p < b.size() and b[p] != 0:
				p += b[p] + 1
			p += 1
		elif t == 0x2C:
			var ix := b.decode_u16(p)
			var iy := b.decode_u16(p + 2)
			var iw := b.decode_u16(p + 4)
			var ih := b.decode_u16(p + 6)
			var pk := b[p + 8]
			p += 9
			var ct := gct
			if pk & 0x80:
				var sz := 3 * (1 << ((pk & 7) + 1))
				ct = b.slice(p, p + sz)
				p += sz
			var mcs := int(b[p])
			p += 1
			var data := PackedByteArray()
			while p < b.size() and b[p] != 0:
				data.append_array(b.slice(p + 1, p + 1 + b[p]))
				p += b[p] + 1
			p += 1
			var prev: Image = canvas.duplicate() if disp == 3 else null
			var idx := _lzw_decode(data, mcs, iw * ih)
			var inter := (pk & 0x40) != 0
			var rows: Array = []
			if inter:
				for st in [[0, 8], [4, 8], [2, 4], [1, 2]]:
					for y in range(st[0], ih, st[1]):
						rows.append(y)
			for i in mini(idx.size(), iw * ih):
				var c := idx[i]
				if c == tr or c * 3 + 2 >= ct.size():
					continue
				var x := i % iw
				var y: int = rows[i / iw] if inter else i / iw
				canvas.set_pixel(ix + x, iy + y, Color8(ct[c * 3], ct[c * 3 + 1], ct[c * 3 + 2]))
			res.append({"img": canvas.duplicate(), "delay": delay})
			if disp == 2:
				canvas.fill_rect(Rect2i(ix, iy, iw, ih), Color(0, 0, 0, 0))
			elif disp == 3 and prev != null:
				canvas = prev
			disp = 0
			tr = -1
		else:
			break
	return res


static func _lzw_decode(data: PackedByteArray, mcs: int, want: int) -> PackedByteArray:
	var out := PackedByteArray()
	var clear := 1 << mcs
	var eoi := clear + 1
	var prefix := PackedInt32Array()
	prefix.resize(4096)
	var suffix := PackedByteArray()
	suffix.resize(4096)
	var bits := mcs + 1
	var nxt := eoi + 1
	var old := -1
	var first := 0
	var buf := 0
	var nb := 0
	var pos := 0
	while out.size() < want:
		while nb < bits and pos < data.size():
			buf |= int(data[pos]) << nb
			pos += 1
			nb += 8
		if nb < bits:
			break
		var code := buf & ((1 << bits) - 1)
		buf >>= bits
		nb -= bits
		if code == clear:
			bits = mcs + 1
			nxt = eoi + 1
			old = -1
			continue
		if code == eoi:
			break
		if old == -1:
			out.append(code)
			old = code
			first = code
			continue
		var inc := code
		var stack := PackedByteArray()
		if code >= nxt:
			stack.append(first)
			code = old
		while code >= clear:
			stack.append(suffix[code])
			code = prefix[code]
		first = code
		stack.append(first)
		stack.reverse()
		out.append_array(stack)
		if nxt < 4096:
			prefix[nxt] = old
			suffix[nxt] = first
			nxt += 1
			if nxt == (1 << bits) and bits < 12:
				bits += 1
		old = inc
	return out
