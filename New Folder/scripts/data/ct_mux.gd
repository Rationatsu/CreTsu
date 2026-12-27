class_name CtMux
extends RefCounted

const AAC_FRAME := 1024


static func _wrap(name: String) -> Variant:
	return JavaClassWrapper.wrap(name)


static func _java_error() -> bool:
	return JavaClassWrapper.has_method("get_exception") and JavaClassWrapper.get_exception() != null


static func android_mp4(tree: SceneTree, path: String, osz: Vector2i, fps: int, total: int, getter: Callable,
		pcm: PackedByteArray, rate: int, progress: Callable, wrap := Callable()) -> bool:
	if not wrap.is_valid():
		wrap = _wrap
	var J := {}
	for c in ["android.media.MediaCodec", "android.media.MediaFormat", "android.media.MediaMuxer",
			"android.media.MediaCodec$BufferInfo", "android.graphics.Bitmap", "android.graphics.Bitmap$Config",
			"android.graphics.Paint", "java.nio.ByteBuffer"]:
		var k: String = c.get_slice(".", c.get_slice_count(".") - 1)
		J[k] = wrap.call(c)
		if J[k] == null:
			return false
	var st := {"v": -1, "a": -1, "started": false, "vk": 0, "vfirst": true, "ak": 0, "afirst": true,
		"fed": 0, "eos": false, "fail": false, "step": 1000000.0 / fps, "rate": rate, "pcm": pcm, "J": J}

	var vf = J["MediaFormat"].createVideoFormat("video/avc", osz.x, osz.y)
	if vf == null:
		return false
	vf.setInteger("color-format", 0x7F000789)
	vf.setInteger("bitrate", clampi(int(osz.x * osz.y * fps * 0.15), 4000000, 40000000))
	vf.setInteger("frame-rate", clampi(fps, 1, 60))
	vf.setInteger("i-frame-interval", 0)
	var video = J["MediaCodec"].createEncoderByType("video/avc")
	if video == null:
		return false
	video.configure(vf, null, null, 1)
	if _java_error():
		video.release()
		return false
	var surface = video.createInputSurface()
	var muxer = J["MediaMuxer"].call("MediaMuxer", path, 0)
	var info = J["MediaCodec$BufferInfo"].call("MediaCodec$BufferInfo")
	var bmp = J["Bitmap"].createBitmap(osz.x, osz.y, J["Bitmap$Config"].valueOf("ARGB_8888"))
	var paint = J["Paint"].call("Paint")
	if surface == null or muxer == null or info == null or bmp == null or paint == null:
		video.release()
		return false
	st["muxer"] = muxer
	st["info"] = info
	video.start()

	var audio = null
	if not pcm.is_empty():
		audio = _start_aac(st, rate)
		if audio == null:
			video.stop()
			video.release()
			muxer.release()
			return false

	var ok := true
	for i in total:
		var px: PackedByteArray = getter.call(i)
		if px.is_empty():
			ok = false
			break
		bmp.copyPixelsFromBuffer(J["ByteBuffer"].wrap(px))
		var cv = surface.lockHardwareCanvas()
		if cv == null:
			ok = false
			break
		cv.drawBitmap(bmp, 0.0, 0.0, paint)
		surface.unlockCanvasAndPost(cv)
		_drain_video(video, audio, st, 0)
		if audio != null and bool(st["started"]):
			_write_audio(audio, st, 16)
		progress.call(float(i + 1) / total)
		await tree.process_frame
	if ok:
		video.signalEndOfInputStream()
		var idle := 0
		while int(st["vk"]) < total and idle < 30:
			var before := int(st["vk"])
			_drain_video(video, audio, st, 100)
			idle = idle + 1 if int(st["vk"]) == before else 0
			await tree.process_frame
		while audio != null and bool(st["started"]) and not bool(st.get("adone", false)):
			_write_audio(audio, st, 32)
			await tree.process_frame
	ok = ok and not bool(st["fail"]) and bool(st["started"]) and int(st["vk"]) > 0 and (pcm.is_empty() or int(st["ak"]) > 0)
	video.stop()
	video.release()
	if audio != null:
		audio.stop()
		audio.release()
	if bool(st["started"]):
		muxer.stop()
	muxer.release()
	surface.release()
	return ok and not _java_error()


static func _start_aac(st: Dictionary, rate: int) -> Variant:
	var J: Dictionary = st["J"]
	var f = J["MediaFormat"].createAudioFormat("audio/mp4a-latm", rate, 2)
	if f == null:
		return null
	f.setInteger("aac-profile", 2)
	f.setInteger("bitrate", 192000)
	f.setInteger("max-input-size", AAC_FRAME * 4)
	var a = J["MediaCodec"].createEncoderByType("audio/mp4a-latm")
	if a == null:
		return null
	a.configure(f, null, null, 1)
	if _java_error():
		a.release()
		return null
	a.start()
	for attempt in 100:
		_feed_aac(a, st)
		var idx: int = a.dequeueOutputBuffer(st["info"], 10000)
		if idx == -2:
			st["aformat"] = a.getOutputFormat()
			return a
		if idx >= 0:
			break
	a.stop()
	a.release()
	return null


static func _feed_aac(a, st: Dictionary) -> void:
	if bool(st["eos"]):
		return
	var idx: int = a.dequeueInputBuffer(10000)
	if idx < 0:
		return
	var pcm: PackedByteArray = st["pcm"]
	var from := int(st["fed"])
	var pts := int(from / 4 * 1000000.0 / int(st["rate"]))
	if from >= pcm.size():
		a.queueInputBuffer(idx, 0, 0, pts, 4)
		st["eos"] = true
		return
	var chunk := pcm.slice(from, mini(pcm.size(), from + AAC_FRAME * 4))
	var buf = a.getInputBuffer(idx)
	buf.clear()
	buf.put(chunk)
	a.queueInputBuffer(idx, 0, chunk.size(), pts, 0)
	st["fed"] = from + chunk.size()


static func _write_audio(a, st: Dictionary, budget: int) -> void:
	if bool(st.get("adone", false)):
		return
	var info = st["info"]
	for n in budget:
		_feed_aac(a, st)
		var idx: int = a.dequeueOutputBuffer(info, 10000)
		if idx < 0:
			st["aidle"] = int(st.get("aidle", 0)) + 1
			if int(st["aidle"]) >= 30:
				st["adone"] = true
				return
			continue
		st["aidle"] = 0
		var buf = a.getOutputBuffer(idx)
		var sz: int = buf.remaining() if buf != null else 0
		if bool(st["afirst"]):
			st["afirst"] = false
		elif sz > 0:
			var pts := int(int(st["ak"]) * AAC_FRAME * 1000000.0 / int(st["rate"]))
			info.call("set", 0, sz, pts, 1)
			st["muxer"].writeSampleData(int(st["a"]), buf, info)
			st["ak"] = int(st["ak"]) + 1
		a.releaseOutputBuffer(idx, false)
		if bool(st["eos"]) and int(st["ak"]) * AAC_FRAME * 4 >= (st["pcm"] as PackedByteArray).size() + AAC_FRAME * 8:
			st["adone"] = true
			return


static func _drain_video(video, audio, st: Dictionary, wait_ms: int) -> void:
	var info = st["info"]
	var muxer = st["muxer"]
	while true:
		var idx: int = video.dequeueOutputBuffer(info, wait_ms * 1000)
		if idx == -1:
			return
		if idx == -2:
			st["v"] = muxer.addTrack(video.getOutputFormat())
			if audio != null:
				st["a"] = muxer.addTrack(st["aformat"])
			muxer.start()
			if _java_error():
				st["fail"] = true
				return
			st["started"] = true
			continue
		if idx < 0:
			continue
		var buf = video.getOutputBuffer(idx)
		var sz: int = buf.remaining() if buf != null else 0
		var is_cfg: bool = bool(st["vfirst"]) and sz < 256
		st["vfirst"] = false
		if bool(st["started"]) and sz > 0 and not is_cfg:
			info.call("set", 0, sz, int(int(st["vk"]) * float(st["step"])), 1)
			muxer.writeSampleData(int(st["v"]), buf, info)
			st["vk"] = int(st["vk"]) + 1
		video.releaseOutputBuffer(idx, false)


static func write_avi(tree: SceneTree, path: String, n: int, getter: Callable, size: Vector2i, fps: int,
		pcm: PackedByteArray, rate: int, progress: Callable) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var has_a := not pcm.is_empty()
	var samples := pcm.size() / 4
	var tag := func(s: String): f.store_buffer(s.to_ascii_buffer())
	var put := func(vals: Array):
		for v in vals:
			f.store_32(v)
	tag.call("RIFF")
	put.call([0])
	tag.call("AVI LIST")
	put.call([4 + 64 + 124 + (100 if has_a else 0)])
	tag.call("hdrlavih")
	put.call([56, int(1000000.0 / fps), 0, 0, 0x110, n, 0, 2 if has_a else 1, size.x * size.y * 3, size.x, size.y, 0, 0, 0, 0])
	tag.call("LIST")
	put.call([116])
	tag.call("strlstrh")
	put.call([56])
	tag.call("vidsMJPG")
	put.call([0, 0, 0, 1, fps, 0, n, size.x * size.y * 3, 0xFFFFFFFF, 0, 0, size.x | (size.y << 16)])
	tag.call("strf")
	put.call([40, 40, size.x, size.y, 1 | (24 << 16)])
	tag.call("MJPG")
	put.call([size.x * size.y * 3, 0, 0, 0, 0])
	if has_a:
		tag.call("LIST")
		put.call([92])
		tag.call("strlstrh")
		put.call([56])
		tag.call("auds")
		put.call([0, 0, 0, 0, 1, rate, 0, samples, rate * 4, 0xFFFFFFFF, 4, 0, 0])
		tag.call("strf")
		put.call([16, 1 | (2 << 16), rate, rate * 4, 4 | (16 << 16)])
	tag.call("LIST")
	var movi_size_pos := f.get_position()
	put.call([0])
	var movi := f.get_position()
	tag.call("movi")
	var index: Array = []
	var chunk := func(id: String, b: PackedByteArray):
		index.append([id, f.get_position() - movi, b.size()])
		tag.call(id)
		f.store_32(b.size())
		f.store_buffer(b)
		if b.size() % 2 == 1:
			f.store_8(0)
	for i in n:
		var b: PackedByteArray = getter.call(i)
		if b.is_empty():
			return false
		chunk.call("00dc", b)
		if has_a:
			var from := int(float(i) * rate / fps) * 4
			var to := pcm.size() if i == n - 1 else int(float(i + 1) * rate / fps) * 4
			chunk.call("01wb", pcm.slice(from, to))
		progress.call(float(i + 1) / n)
		if i % 8 == 7:
			await tree.process_frame
	var movi_end := f.get_position()
	tag.call("idx1")
	put.call([index.size() * 16])
	for e in index:
		tag.call(e[0])
		put.call([0x10, e[1], e[2]])
	var end := f.get_position()
	f.seek(4)
	f.store_32(end - 8)
	f.seek(movi_size_pos)
	f.store_32(movi_end - movi)
	var ok := f.get_error() == OK
	f.close()
	return ok
