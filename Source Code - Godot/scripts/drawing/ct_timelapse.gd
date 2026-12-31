class_name CtTimelapse
extends Node

const FPS := 30
const HOLD_SEC := 3
const RES_W := [1280, 1920, 2560]
const RES_NAMES := ["720p", "1080p", "2K"]
const QUALITY_NAMES := ["Low", "Good", "Studio", "Lossless"]
const QUALITY_JPG := [0.6, 0.8, 0.92, 1.0]
const QUALITY_CRF := [28, 22, 18, 12]
const QUALITY_BPS := [3000000, 8000000, 16000000, 32000000]
signal _enc_done(code: int)
var busy := false

var cv: DrawCanvas
var id := ""
var _t: Timer
var _last := PackedByteArray()
var _dims := Vector2i.ZERO


func setup(canvas: DrawCanvas) -> void:
	cv = canvas
	_t = Timer.new()
	_t.one_shot = true
	_t.wait_time = 0.2
	_t.timeout.connect(capture)
	add_child(_t)
	cv.painted.connect(_poke)
	cv.stroke_ended.connect(_on_stroke)
	cv.history_changed.connect(_poke)


func begin(doc_id: String) -> void:
	id = doc_id
	_last = PackedByteArray()
	_dims = Vector2i.ZERO
	var n := CtCache.count(id)
	if n == 0:
		_t.start(0.4)
		return
	_last = CtCache.frame(id, n - 1)
	_dims = _size_of(CtCache.frame(id, 0))


func end() -> void:
	flush_now()
	id = ""


func frame_count() -> int:
	return CtCache.count(id) if id != "" else 0


func _poke() -> void:
	if id != "" and bool(CtSettings.g("tl_enabled")):
		_t.start()


func _on_stroke() -> void:
	if id == "" or not bool(CtSettings.g("tl_enabled")):
		return
	_t.start(0.15)


func flush_now() -> void:
	if id != "" and not _t.is_stopped():
		_t.stop()
		capture(true)


func _jq() -> float:
	return QUALITY_JPG[clampi(int(CtSettings.g("tl_quality")), 0, 3)]


func _enc(img: Image) -> PackedByteArray:
	var q := _jq()
	var b := img.save_jpg_to_buffer(q)
	while b.size() > CtCache.MAX_FRAME and q > 0.2:
		q -= 0.15
		b = img.save_jpg_to_buffer(q)
	var im := img
	var guard := 0
	while b.size() > CtCache.MAX_FRAME and guard < 8 and mini(im.get_width(), im.get_height()) > 64:
		im = im.duplicate()
		im.resize(int(im.get_width() * 0.8), int(im.get_height() * 0.8), Image.INTERPOLATE_BILINEAR)
		b = im.save_jpg_to_buffer(0.5)
		guard += 1
	return b


func _out_size() -> Vector2i:
	var d := _dims if _dims != Vector2i.ZERO else Vector2i(1280, 720)
	var sh: float = [720.0, 1080.0, 1440.0][clampi(int(CtSettings.g("tl_res")), 0, 2)]
	var side := float(RES_W[clampi(int(CtSettings.g("tl_res")), 0, 2)])
	var k: float = minf(sh / minf(d.x, d.y), side / maxf(d.x, d.y))
	return Vector2i(maxi(2, int(round(d.x * k / 2.0)) * 2), maxi(2, int(round(d.y * k / 2.0)) * 2))


func _size_of(b: PackedByteArray) -> Vector2i:
	var im := Image.new()
	if b.is_empty() or im.load_jpg_from_buffer(b) != OK:
		return Vector2i.ZERO
	return im.get_size()


var _enc_busy := false
var _last_cap_ms := 0


func _low_end() -> bool:
	var ram := int(OS.get_memory_info().get("physical", -1))
	return CtPerf.level() == 0 or (ram > 0 and ram < 2500000000)


func capture(sync := false) -> void:
	if id == "" or cv == null or cv.root == null or not bool(CtSettings.g("tl_enabled")):
		return
	if cv.playing or (cv.xf != null and cv.xf.active) or (not sync and (cv._drawing or _enc_busy)):
		_t.start(0.8)
		return
	var now := Time.get_ticks_msec()
	var gap := 500 * clampi(int(cv.doc_size.x) * int(cv.doc_size.y) / 2000000, 1, 4)
	if _low_end():
		gap *= 3
	if not sync and now - _last_cap_ms < gap:
		_t.start(maxf(0.05, (gap - (now - _last_cap_ms)) / 1000.0))
		return
	_last_cap_ms = now
	var side := float(RES_W[clampi(int(CtSettings.g("tl_res")), 0, 2)])
	var fit := minf(1.0, side / maxf(cv.doc_size.x, cv.doc_size.y))
	var maxw := int(cv.doc_size.x * fit)
	if _low_end():
		maxw = mini(maxw, 640)
	var img := cv.cover_image(maxi(64, maxw))
	if img == null or img.is_empty():
		return
	if _dims == Vector2i.ZERO:
		_dims = img.get_size()
	elif img.get_size() != _dims:
		img.resize(_dims.x, _dims.y, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	if sync:
		_store(id, _enc(img))
		return
	_enc_busy = true
	var did := id
	WorkerThreadPool.add_task(func():
		var b := _enc(img)
		_store_deferred.call_deferred(did, b))


func _store_deferred(did: String, b: PackedByteArray) -> void:
	_enc_busy = false
	if did == id:
		_store(did, b)


func _store(did: String, b: PackedByteArray) -> void:
	if b.is_empty() or b == _last:
		return
	_last = b
	CtCache.add(did, b)


func _sheet(host: Node, title: String, sub: String) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 150
	host.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.55)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.SHEET, 22))
	card.custom_minimum_size.x = 340
	cc.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(CtDialog._pad(v, 18, 16, 18, 16))
	v.add_child(CtDialog.label(title, 18, CtTheme.TXT, true, false))
	if sub != "":
		v.add_child(CtDialog.label(sub, 12, CtUi.DIM, false, false))
	return {"layer": layer, "box": v}


func _btn_row(v: VBoxContainer, names: Array, cbs: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(cbs[i])
		row.add_child(b)
	v.add_child(row)


func open_dialog(host: Node, start: Callable) -> void:
	flush_now()
	var n := frame_count()
	if n < 2:
		start.call(-1, -1)
		return
	var s := _sheet(host, "Time-lapse video", "%d frame terekam (%s)." % [n, _fmt_dur(float(n) / FPS)])
	var v: VBoxContainer = s["box"]
	var layer: CanvasLayer = s["layer"]
	var st := {"mode": clampi(int(CtSettings.g("tl_mode")), 0, 1)}
	v.add_child(CtUi.segmented(["Full length", "30 seconds"], st["mode"], func(i: int): st["mode"] = i))
	v.add_child(CtDialog.label("Kualitas: %s · Resolusi: %s · 30 FPS (ubah di Pengaturan time-lapse)" % [QUALITY_NAMES[clampi(int(CtSettings.g("tl_quality")), 0, 3)], RES_NAMES[clampi(int(CtSettings.g("tl_res")), 0, 2)]], 12, CtUi.DIM, false, false))
	_btn_row(v, ["Batal", "Export"], [
		func(): layer.queue_free(),
		func():
			CtSettings.set_v("tl_mode", st["mode"])
			layer.queue_free()
			start.call(FPS, 0 if st["mode"] == 0 else 30)])


func _fmt_dur(sec: float) -> String:
	var t := int(round(sec))
	return "%d:%02d" % [t / 60, t % 60]


func open_settings(host: Node) -> void:
	var s := _sheet(host, "Pengaturan time-lapse", "Berlaku untuk rekaman berikutnya.")
	var v: VBoxContainer = s["box"]
	var layer: CanvasLayer = s["layer"]
	var g := CtUi.group(v)
	CtUi.switch_row(g, "Rekam time-lapse", CtSettings.g("tl_enabled"), func(on: bool): CtSettings.set_v("tl_enabled", on))
	v.add_child(CtDialog.label("Kualitas", 13, CtUi.DIM, false, false))
	v.add_child(CtUi.segmented(QUALITY_NAMES, clampi(int(CtSettings.g("tl_quality")), 0, 3), func(i: int): CtSettings.set_v("tl_quality", i)))
	v.add_child(CtDialog.label("Resolusi", 13, CtUi.DIM, false, false))
	v.add_child(CtUi.segmented(RES_NAMES, clampi(int(CtSettings.g("tl_res")), 0, 2), func(i: int): CtSettings.set_v("tl_res", i)))
	_btn_row(v, ["Selesai"], [func(): layer.queue_free()])


func open_replay(host: Node) -> void:
	flush_now()
	var n := frame_count()
	if n < 2:
		return
	var did := id
	var layer := CanvasLayer.new()
	layer.layer = 150
	host.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.92)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	layer.add_child(vb)
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tr)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = n - 1
	sl.step = 1
	vb.add_child(sl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var play := Button.new()
	play.text = "Jeda"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := Button.new()
	close.text = "Tutup"
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(play)
	row.add_child(close)
	var tm := Timer.new()
	tm.wait_time = 1.0 / FPS
	layer.add_child(tm)
	var st := {"i": 0, "playing": true, "spf": maxi(1, int(ceil(float(n) / (FPS * 30.0))))}
	var goto := func(i: int):
		st["i"] = i
		var im := Image.new()
		if im.load_jpg_from_buffer(CtCache.frame(did, i)) == OK:
			tr.texture = ImageTexture.create_from_image(im)
		sl.set_value_no_signal(i)
	tm.timeout.connect(func():
		if not st["playing"]:
			return
		var nx: int = int(st["i"]) + int(st["spf"])
		if nx >= n - 1:
			nx = n - 1
			st["playing"] = false
			play.text = "Ulangi"
		goto.call(nx))
	sl.value_changed.connect(func(v: float): goto.call(int(v)))
	play.pressed.connect(func():
		if int(st["i"]) >= n - 1:
			goto.call(0)
			st["playing"] = true
		else:
			st["playing"] = not st["playing"]
		play.text = "Jeda" if st["playing"] else "Putar")
	close.pressed.connect(func(): layer.queue_free())
	goto.call(0)
	tm.start()


func _ffmpeg() -> String:
	if OS.get_name() == "Android" or OS.has_feature("web"):
		return ""
	var exe := "ffmpeg.exe" if OS.get_name() == "Windows" else "ffmpeg"
	for c in [OS.get_executable_path().get_base_dir().path_join(exe), "ffmpeg"]:
		if OS.execute(c, ["-version"], []) == 0:
			return c
	return ""


func _block(text: String) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 160
	get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.7)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var l := CtDialog.label(text, 18, Color.WHITE, true)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(l)
	return {"layer": layer, "label": l}


func export_to(dir: String, doc_name: String, fps: int, dur: int) -> String:
	if OS.has_feature("web"):
		return "Time lapse belum didukung di versi web."
	if busy:
		return "Export sedang berjalan."
	flush_now()
	var n := CtCache.count(id)
	if n < 2:
		return "Belum ada cukup riwayat untuk time lapse."
	if _dims == Vector2i.ZERO:
		_dims = _size_of(CtCache.frame(id, 0))
	if _dims == Vector2i.ZERO:
		return "Frame time lapse rusak."
	busy = true
	var ov := _block("Mengekspor time lapse...\nJangan tutup atau keluar dari aplikasi")
	await get_tree().process_frame
	CtPaths.ensure()
	DirAccess.make_dir_recursive_absolute(dir)
	var nm := CtIO.export_name(doc_name)
	var hold := fps * HOLD_SEC
	var body := n if dur <= 0 else maxi(2, fps * dur - hold)
	var m := body + hold
	var dur_s := float(m) / fps
	var did := id
	var osz := _out_size()
	if OS.get_name() == "Android":
		var tmpv := ProjectSettings.globalize_path("user://tl_tmp.mp4")
		DirAccess.remove_absolute(tmpv)
		var ok: bool = await _android_mp4(tmpv, dur_s, n, m, osz, Callable(), body)
		if ok and FileAccess.get_file_as_bytes(tmpv).size() > 2000:
			var outp := _unique(dir, nm, "mp4")
			DirAccess.copy_absolute(tmpv, outp)
			CtIO._android_store(FileAccess.get_file_as_bytes(tmpv), outp.get_file(), "video/mp4", "Movies/CreTsu", false)
			DirAccess.remove_absolute(tmpv)
			(ov["layer"] as CanvasLayer).queue_free()
			busy = false
			return CtI18n.t("Tersimpan: ") + outp
		DirAccess.remove_absolute(tmpv)
	var tmp := ProjectSettings.globalize_path("user://tl_tmp.avi")
	var err := await write_avi(tmp, m, func(i: int):
		var src := mini(n - 1, int(round(float(i) * (n - 1) / maxf(1.0, body - 1.0))))
		return CtCache.frame(did, src), _dims.x, _dims.y, 1)
	var msg := ""
	if err != "":
		msg = err
	else:
		var ff := _ffmpeg()
		if ff == "":
			var p := _unique(dir, nm, "avi")
			DirAccess.copy_absolute(tmp, p)
			msg = CtI18n.t("Encoder MP4 tidak tersedia/gagal di perangkat ini. Tersimpan sebagai AVI:") + " " + p
		else:
			var out := _unique(dir, nm, "mp4")
			var vf := "setpts=PTS*%f,fps=%d,scale=%d:%d,format=yuv420p" % [dur_s / m, fps, osz.x, osz.y]
			var args := ["-y", "-i", tmp, "-vf", vf, "-c:v", "libx264", "-preset", "veryfast", "-crf", str(QUALITY_CRF[clampi(int(CtSettings.g("tl_quality")), 0, 3)]), "-movflags", "+faststart", "-an", out]
			var th := Thread.new()
			th.start(func():
				var o := []
				var code := OS.execute(ff, args, o, true)
				call_deferred("emit_signal", "_enc_done", code))
			var code: int = await _enc_done
			th.wait_to_finish()
			msg = CtI18n.t("Tersimpan: ") + out if code == 0 else CtI18n.t("Gagal membuat MP4 (ffmpeg kode %d).") % code
	DirAccess.remove_absolute(tmp)
	(ov["layer"] as CanvasLayer).queue_free()
	busy = false
	return msg


func _compose(b: PackedByteArray, osz: Vector2i) -> PackedByteArray:
	var im := Image.new()
	if b.is_empty() or im.load_jpg_from_buffer(b) != OK:
		return PackedByteArray()
	im.convert(Image.FORMAT_RGBA8)
	im.resize(osz.x, osz.y, Image.INTERPOLATE_BILINEAR)
	return im.get_data()


func _android_mp4(path: String, dur: float, n: int, m: int, osz: Vector2i, getter := Callable(), body := 0) -> bool:
	var MC = JavaClassWrapper.wrap("android.media.MediaCodec")
	var MF = JavaClassWrapper.wrap("android.media.MediaFormat")
	var MM = JavaClassWrapper.wrap("android.media.MediaMuxer")
	var BI = JavaClassWrapper.wrap("android.media.MediaCodec$BufferInfo")
	var BM = JavaClassWrapper.wrap("android.graphics.Bitmap")
	var CF = JavaClassWrapper.wrap("android.graphics.Bitmap$Config")
	var PT = JavaClassWrapper.wrap("android.graphics.Paint")
	var BB = JavaClassWrapper.wrap("java.nio.ByteBuffer")
	if MC == null or MF == null or MM == null or BI == null or BM == null or CF == null or PT == null or BB == null:
		return false
	var fmt = MF.createVideoFormat("video/avc", osz.x, osz.y)
	if fmt == null:
		return false
	fmt.setInteger("color-format", 0x7F000789)
	fmt.setInteger("bitrate", QUALITY_BPS[clampi(int(CtSettings.g("tl_quality")), 0, 3)])
	fmt.setInteger("frame-rate", clampi(int(round(float(m) / dur)), 1, 60))
	fmt.setInteger("i-frame-interval", 1)
	var codec = MC.createEncoderByType("video/avc")
	if codec == null:
		return false
	codec.configure(fmt, null, null, 1)
	var surface = codec.createInputSurface()
	var muxer = MM.call("MediaMuxer", path, 0)
	var info = BI.call("MediaCodec$BufferInfo")
	var cfg = CF.valueOf("ARGB_8888")
	var bmp = BM.createBitmap(osz.x, osz.y, cfg)
	var paint = PT.call("Paint")
	if surface == null or muxer == null or info == null or bmp == null or paint == null:
		return false
	codec.start()
	var st := {"track": -1, "started": false, "first": true, "k": 0, "step": dur * 1000000.0 / m}
	var did := id
	var span := body if body > 0 else m
	for i in m:
		var src := mini(n - 1, int(round(float(i) * (n - 1) / maxf(1.0, span - 1.0))))
		var px: PackedByteArray = getter.call(i) if getter.is_valid() else _compose(CtCache.frame(did, src), osz)
		if px.is_empty():
			continue
		bmp.copyPixelsFromBuffer(BB.wrap(px))
		var canvas = surface.lockHardwareCanvas()
		if canvas == null:
			return false
		canvas.drawBitmap(bmp, 0.0, 0.0, paint)
		surface.unlockCanvasAndPost(canvas)
		_drain(codec, muxer, info, st, 10)
		if i % 3 == 2:
			await get_tree().process_frame
	codec.signalEndOfInputStream()
	var idle := 0
	while int(st["k"]) < m and idle < 30:
		var before := int(st["k"])
		_drain(codec, muxer, info, st, 100)
		idle = idle + 1 if int(st["k"]) == before else 0
		await get_tree().process_frame
	codec.stop()
	codec.release()
	if bool(st["started"]):
		muxer.stop()
	muxer.release()
	return bool(st["started"]) and int(st["k"]) > 0


func _drain(codec, muxer, info, st: Dictionary, wait_ms: int) -> void:
	while true:
		var idx: int = codec.dequeueOutputBuffer(info, wait_ms * 1000)
		if idx == -1:
			return
		if idx == -2:
			st["track"] = muxer.addTrack(codec.getOutputFormat())
			muxer.start()
			st["started"] = true
			continue
		if idx < 0:
			continue
		var buf = codec.getOutputBuffer(idx)
		var sz: int = buf.remaining() if buf != null else 0
		var is_cfg: bool = bool(st["first"]) and sz < 256
		st["first"] = false
		if bool(st["started"]) and sz > 0 and not is_cfg:
			info.call("set", 0, sz, int(float(st["k"]) * float(st["step"])), 1)
			muxer.writeSampleData(int(st["track"]), buf, info)
			st["k"] = int(st["k"]) + 1
		codec.releaseOutputBuffer(idx, false)


func _unique(dir: String, nm: String, ext: String) -> String:
	var path := dir.path_join("%s.%s" % [nm, ext])
	var k := 2
	while FileAccess.file_exists(path):
		path = dir.path_join("%s %d.%s" % [nm, k, ext])
		k += 1
	return path


static func _fcc(f: FileAccess, s: String) -> void:
	f.store_buffer(s.to_ascii_buffer())


static func write_avi(path: String, n: int, getter: Callable, w: int, h: int, fps: int) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return CtI18n.t("Gagal menulis: ") + path
	_fcc(f, "RIFF")
	f.store_32(0)
	_fcc(f, "AVI ")
	_fcc(f, "LIST")
	f.store_32(192)
	_fcc(f, "hdrl")
	_fcc(f, "avih")
	f.store_32(56)
	f.store_32(int(1000000.0 / fps))
	f.store_32(0)
	f.store_32(0)
	f.store_32(0x10)
	f.store_32(n)
	f.store_32(0)
	f.store_32(1)
	f.store_32(w * h * 3)
	f.store_32(w)
	f.store_32(h)
	for i in 4:
		f.store_32(0)
	_fcc(f, "LIST")
	f.store_32(116)
	_fcc(f, "strl")
	_fcc(f, "strh")
	f.store_32(56)
	_fcc(f, "vids")
	_fcc(f, "MJPG")
	f.store_32(0)
	f.store_16(0)
	f.store_16(0)
	f.store_32(0)
	f.store_32(1)
	f.store_32(fps)
	f.store_32(0)
	f.store_32(n)
	f.store_32(w * h * 3)
	f.store_32(0xFFFFFFFF)
	f.store_32(0)
	f.store_16(0)
	f.store_16(0)
	f.store_16(w)
	f.store_16(h)
	_fcc(f, "strf")
	f.store_32(40)
	f.store_32(40)
	f.store_32(w)
	f.store_32(h)
	f.store_16(1)
	f.store_16(24)
	_fcc(f, "MJPG")
	f.store_32(w * h * 3)
	for i in 4:
		f.store_32(0)
	_fcc(f, "LIST")
	var movi_size_pos := f.get_position()
	f.store_32(0)
	var movi_start := f.get_position()
	_fcc(f, "movi")
	var idx := PackedInt32Array()
	for i in n:
		var b: PackedByteArray = getter.call(i)
		idx.append(int(f.get_position()) - movi_start)
		idx.append(b.size())
		_fcc(f, "00dc")
		f.store_32(b.size())
		f.store_buffer(b)
		if b.size() % 2 == 1:
			f.store_8(0)
		if i % 25 == 24:
			await Engine.get_main_loop().process_frame
	var movi_end := f.get_position()
	_fcc(f, "idx1")
	f.store_32(n * 16)
	for i in n:
		_fcc(f, "00dc")
		f.store_32(0x10)
		f.store_32(idx[i * 2])
		f.store_32(idx[i * 2 + 1])
	var end := f.get_position()
	f.seek(4)
	f.store_32(end - 8)
	f.seek(movi_size_pos)
	f.store_32(movi_end - movi_start)
	f.close()
	return ""
