class_name CtVimport
extends RefCounted

const LONG := 720


static func _save(im: Image, dir: String, out: Array) -> void:
	var k := minf(1.0, float(LONG) / maxi(im.get_width(), im.get_height()))
	if k < 1.0:
		im.resize(maxi(2, int(im.get_width() * k)), maxi(2, int(im.get_height() * k)))
	var p := dir.path_join("%06d.jpg" % out.size())
	if im.save_jpg(p, 0.85) == OK:
		out.append(p)


static func run(host: Node, path: String, fps: int) -> Dictionary:
	var tree := host.get_tree()
	var dir := "user://vframes/%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]
	DirAccess.make_dir_recursive_absolute(dir)
	if OS.get_name() == "Android" and path.get_extension().to_lower() != "gif":
		path = await _local_copy(tree, path, dir)
	var frames: Array = []
	var wav := dir.path_join("audio.wav")
	var ui := CtIncident.progress(host, "Mengimpor video...")
	var ff := CtVideo._ffmpeg()
	if path.get_extension().to_lower() == "gif":
		for e in CtVideo.decode_gif(FileAccess.get_file_as_bytes(path)):
			_save(e["img"], dir, frames)
	elif ff != "":
		var g := ProjectSettings.globalize_path(dir)
		await CtVideo._run_ff(tree, ff, ["-y", "-i", path, "-vf", "fps=%d,scale='min(%d,iw)':-2" % [fps, LONG], "-q:v", "3", "-start_number", "0", g.path_join("%06d.jpg")])
		CtIncident.set_progress(ui, 0.8)
		await CtVideo._run_ff(tree, ff, ["-y", "-i", path, "-vn", "-ac", "2", "-ar", "44100", "-c:a", "pcm_s16le", ProjectSettings.globalize_path(wav)])
		var names := Array(DirAccess.get_files_at(dir)).filter(func(n): return String(n).ends_with(".jpg"))
		names.sort()
		for n in names:
			frames.append(dir.path_join(n))
	elif OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var MMR = JavaClassWrapper.wrap("android.media.MediaMetadataRetriever")
		var BB = JavaClassWrapper.wrap("java.nio.ByteBuffer")
		if MMR != null and BB != null:
			var r = MMR.call("MediaMetadataRetriever")
			r.setDataSource(path)
			var meta: Variant = r.extractMetadata(9)
			var dur := str(meta).to_int() if meta != null else 0
			var cnt := ceili(dur * fps / 1000.0)
			for i in cnt:
				var bmp = r.getFrameAtTime(int(i * 1000000.0 / fps), 3)
				if bmp == null:
					continue
				var w: int = bmp.getWidth()
				var h: int = bmp.getHeight()
				var buf = BB.allocate(w * h * 4)
				bmp.copyPixelsToBuffer(buf)
				var arr = buf.array()
				if arr != null:
					_save(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, PackedByteArray(arr)), dir, frames)
				bmp.recycle()
				CtIncident.set_progress(ui, 0.8 * (i + 1) / cnt)
				await tree.process_frame
			r.release()
			await _android_audio(tree, path, wav)
	CtIncident.finish(ui)
	if path.begins_with(ProjectSettings.globalize_path(dir)):
		DirAccess.remove_absolute(path)
	return {"frames": frames, "wav": wav if FileAccess.file_exists(wav) else ""}


static func _local_copy(tree: SceneTree, path: String, dir: String) -> String:
	var src := FileAccess.open(path, FileAccess.READ)
	if src == null:
		return path
	var out := dir.path_join("source.mp4")
	var dst := FileAccess.open(out, FileAccess.WRITE)
	if dst == null:
		return path
	var n := 0
	while true:
		var chunk := src.get_buffer(1 << 20)
		if chunk.is_empty():
			break
		dst.store_buffer(chunk)
		n += 1
		if n % 8 == 0:
			await tree.process_frame
	dst.close()
	return ProjectSettings.globalize_path(out)


static func _wav_header(f: FileAccess, bytes: int, rate: int, ch: int) -> void:
	f.seek(0)
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + bytes)
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(ch)
	f.store_32(rate)
	f.store_32(rate * ch * 2)
	f.store_16(ch * 2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(bytes)


static func _android_audio(tree: SceneTree, path: String, wav: String) -> void:
	var EX = JavaClassWrapper.wrap("android.media.MediaExtractor")
	var MC = JavaClassWrapper.wrap("android.media.MediaCodec")
	var BI = JavaClassWrapper.wrap("android.media.MediaCodec$BufferInfo")
	var BB = JavaClassWrapper.wrap("java.nio.ByteBuffer")
	if EX == null or MC == null or BI == null or BB == null:
		return
	var ex = EX.call("MediaExtractor")
	ex.setDataSource(path)
	var fmt = null
	var mime := ""
	for i in int(ex.getTrackCount()):
		var t = ex.getTrackFormat(i)
		var m := String(t.getString("mime"))
		if m.begins_with("audio/"):
			ex.selectTrack(i)
			fmt = t
			mime = m
			break
	if fmt == null:
		ex.release()
		return
	var dec = MC.createDecoderByType(mime)
	if dec == null:
		ex.release()
		return
	dec.configure(fmt, null, null, 0)
	dec.start()
	var info = BI.call("MediaCodec$BufferInfo")
	var rate := int(fmt.getInteger("sample-rate"))
	var ch := int(fmt.getInteger("channel-count"))
	var f := FileAccess.open(wav, FileAccess.WRITE)
	_wav_header(f, 0, rate, ch)
	var total := 0
	var eos := false
	var idle := 0
	var loops := 0
	while idle < 30:
		if not eos:
			var i: int = dec.dequeueInputBuffer(5000)
			if i >= 0:
				var n: int = ex.readSampleData(dec.getInputBuffer(i), 0)
				if n < 0:
					dec.queueInputBuffer(i, 0, 0, 0, 4)
					eos = true
				else:
					dec.queueInputBuffer(i, 0, n, ex.getSampleTime(), 0)
					ex.advance()
		var o: int = dec.dequeueOutputBuffer(info, 5000)
		if o == -2:
			var of = dec.getOutputFormat()
			rate = int(of.getInteger("sample-rate"))
			ch = int(of.getInteger("channel-count"))
		elif o >= 0:
			idle = 0
			var ob = dec.getOutputBuffer(o)
			var sz: int = ob.remaining() if ob != null else 0
			if sz > 0:
				var tmp = BB.allocate(sz)
				tmp.put(ob)
				f.store_buffer(PackedByteArray(tmp.array()))
				total += sz
			dec.releaseOutputBuffer(o, false)
		elif eos:
			idle += 1
		loops += 1
		if loops % 40 == 0:
			await tree.process_frame
	_wav_header(f, total, rate, ch)
	f.close()
	dec.stop()
	dec.release()
	ex.release()
	if total == 0 or ch > 2:
		DirAccess.remove_absolute(wav)
