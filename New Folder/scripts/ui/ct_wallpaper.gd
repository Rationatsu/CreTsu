extends TextureRect

const LONG := 720
const MAX_FRAMES := 150
const SIG := [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

var _f: FileAccess
var _ihdr := PackedByteArray()
var _frames: Array = []
var _i := 0
var _wait := 0.0


static func dir() -> String:
	return CtPaths.system_dir().path_join("vd/bg/apng")


func _ready() -> void:
	add_to_group("ct_wall")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	modulate.a = 0.5
	reload()


func reload() -> void:
	_frames.clear()
	_f = null
	texture = null
	set_process(false)
	var p := dir().path_join("bg.apng")
	if not FileAccess.file_exists(p):
		return
	_f = FileAccess.open(p, FileAccess.READ)
	if _f == null:
		return
	_f.big_endian = true
	_f.seek(8)
	while _f.get_position() + 8 <= _f.get_length():
		var n := _f.get_32()
		var type := _f.get_buffer(4).get_string_from_ascii()
		var at := _f.get_position()
		if type == "IHDR":
			_ihdr = _f.get_buffer(n)
		elif type == "fcTL":
			_f.seek(at + 20)
			var num := _f.get_16()
			var den := _f.get_16()
			_frames.append([maxf(0.05, float(num) / (den if den > 0 else 100)), []])
		elif type == "IDAT" and not _frames.is_empty():
			_frames[-1][1].append([at, n])
		elif type == "fdAT" and not _frames.is_empty():
			_frames[-1][1].append([at + 4, n - 4])
		elif type == "IEND":
			break
		_f.seek(at + n + 4)
	_i = 0
	_show()
	set_process(_frames.size() > 1)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_wait -= delta
	if _wait <= 0.0:
		_i = (_i + 1) % _frames.size()
		_show()


func _show() -> void:
	if _frames.is_empty():
		return
	var data := PackedByteArray()
	for part in _frames[_i][1]:
		_f.seek(part[0])
		data.append_array(_f.get_buffer(part[1]))
	var png := PackedByteArray(SIG)
	png.append_array(_chunk("IHDR", _ihdr))
	png.append_array(_chunk("IDAT", data))
	png.append_array(_chunk("IEND", PackedByteArray()))
	var im := Image.new()
	if im.load_png_from_buffer(png) == OK:
		if texture is ImageTexture and Vector2i(texture.get_size()) == im.get_size() and texture.get_format() == im.get_format():
			(texture as ImageTexture).update(im)
		else:
			texture = ImageTexture.create_from_image(im)
	_wait = _frames[_i][0]


static func _be(values: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for v in values:
		for s in [24, 16, 8, 0]:
			out.append((int(v) >> s) & 0xFF)
	return out


static func _chunk(type: String, data: PackedByteArray) -> PackedByteArray:
	var body := type.to_ascii_buffer()
	body.append_array(data)
	var gz := body.compress(FileAccess.COMPRESSION_GZIP)
	var out := _be([data.size()])
	out.append_array(body)
	out.append_array(_be([gz.decode_u32(gz.size() - 8)]))
	return out


static func _fit(im: Image) -> Image:
	var k := minf(1.0, float(LONG) / maxi(im.get_width(), im.get_height()))
	if k < 1.0:
		im.resize(maxi(2, int(im.get_width() * k)), maxi(2, int(im.get_height() * k)))
	im.convert(Image.FORMAT_RGBA8)
	return im


static func _write(path: String, frames: Array) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null or frames.is_empty():
		return false
	f.store_buffer(PackedByteArray(SIG))
	var seq := 0
	var size := Vector2i.ZERO
	for i in frames.size():
		var e: Array = frames[i].call()
		var im: Image = e[0]
		if im == null:
			return false
		im = _fit(im)
		if i == 0:
			size = im.get_size()
		elif im.get_size() != size:
			im.resize(size.x, size.y)
		var png := im.save_png_to_buffer()
		var p := 8
		var data := PackedByteArray()
		while p + 8 <= png.size():
			var n := (png[p] << 24) | (png[p + 1] << 16) | (png[p + 2] << 8) | png[p + 3]
			var type := png.slice(p + 4, p + 8).get_string_from_ascii()
			if type == "IHDR" and i == 0:
				f.store_buffer(png.slice(p, p + n + 12))
				f.store_buffer(_chunk("acTL", _be([frames.size(), 0])))
			elif type == "IDAT":
				data.append_array(png.slice(p + 8, p + 8 + n))
			p += n + 12
		var ctl := _be([seq, size.x, size.y, 0, 0])
		var ms := clampi(int(float(e[1]) * 1000.0), 20, 60000)
		ctl.append_array(PackedByteArray([ms >> 8, ms & 0xFF, 0x03, 0xE8, 0, 0]))
		f.store_buffer(_chunk("fcTL", ctl))
		seq += 1
		if i == 0:
			f.store_buffer(_chunk("IDAT", data))
		else:
			var fd := _be([seq])
			fd.append_array(data)
			f.store_buffer(_chunk("fdAT", fd))
			seq += 1
	f.store_buffer(_chunk("IEND", PackedByteArray()))
	return true


static func apply_file(host: Node, path: String) -> String:
	var src := FileAccess.open(path, FileAccess.READ)
	if src == null:
		return "Berkas tidak bisa dibuka."
	var head := src.get_buffer(12)
	if head.size() < 12:
		return "Berkas rusak."
	src.close()
	DirAccess.make_dir_recursive_absolute(dir().path_join("audio"))
	var tmp := dir().path_join("bg.tmp")
	var wav_out := dir().path_join("audio/bg.wav")
	var frames: Array = []
	var junk := ""
	var wav := ""
	if head.slice(0, 3).get_string_from_ascii() == "GIF":
		var all := CtVideo.decode_gif(FileAccess.get_file_as_bytes(path))
		var step := maxi(1, ceili(float(all.size()) / MAX_FRAMES))
		for i in range(0, all.size(), step):
			var e: Dictionary = all[i]
			frames.append(func(): return [e["img"], float(e["delay"]) * step])
	else:
		var im := Image.new()
		var err := ERR_FILE_UNRECOGNIZED
		if head[0] == 0x89 and head[1] == 0x50:
			err = im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
		elif head[0] == 0xFF and head[1] == 0xD8:
			err = im.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path))
		elif head.slice(8, 12).get_string_from_ascii() == "WEBP":
			err = im.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
		if err == OK:
			frames.append(func(): return [im, 1.0])
		else:
			var res: Dictionary = await CtVimport.run(host, path, 10)
			var files: Array = res.get("frames", [])
			wav = String(res.get("wav", ""))
			if not files.is_empty():
				junk = String(files[0]).get_base_dir()
			for i in mini(files.size(), MAX_FRAMES):
				var p := String(files[i])
				frames.append(func(): return [Image.load_from_file(p), 0.1])
	var ok := _write(tmp, frames)
	if ok:
		clear()
		DirAccess.rename_absolute(tmp, dir().path_join("bg.apng"))
		if wav != "" and FileAccess.file_exists(wav):
			DirAccess.copy_absolute(wav, wav_out)
	if junk != "":
		for n in DirAccess.get_files_at(junk):
			DirAccess.remove_absolute(junk.path_join(n))
		DirAccess.remove_absolute(junk)
	host.get_tree().call_group("ct_wall", "reload")
	return "Wallpaper diterapkan." if ok else "Gagal membaca gambar/video."


static func clear() -> void:
	DirAccess.remove_absolute(dir().path_join("bg.apng"))
	DirAccess.remove_absolute(dir().path_join("audio/bg.wav"))
