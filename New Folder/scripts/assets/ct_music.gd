class_name CtMusic
extends Node

const BANDS := [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
const PRESETS := {
	"Flat": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
	"Bass": [6, 5, 4, 2, 0, 0, 0, 0, 0, 0],
	"Vocal Boost": [-2, -1, 0, 2, 4, 4, 3, 1, 0, -1],
	"Pop": [-1, 0, 2, 3, 4, 3, 1, 0, -1, -2],
	"Jazz": [3, 2, 1, 2, -2, -2, 0, 1, 2, 3],
	"Classical": [4, 3, 3, 2, -1, -1, 0, 2, 3, 4],
	"Treble": [0, 0, 0, 0, 0, 1, 3, 5, 6, 6],
	"Rock": [5, 4, 2, 0, -1, 0, 2, 4, 5, 5],
	"Lo-fi": [3, 2, 1, 0, -1, -2, -3, -4, -6, -8],
}
const EXT := ["mp3", "ogg", "wav", "flac", "mid", "midi"]
const BUS := "CtMusic"

static var inst: CtMusic

var player: AudioStreamPlayer
var ambient: CtAmbient
var tracks: Array = []
var idx := -1
var shuffle := false
var loop_mode := 1
var cover: Texture2D
var cover_s: Texture2D
var sleep_min := 0
var sleep_left := 0.0
var _sheet: Texture2D
const SLEEP_STEPS := [0, 15, 30, 45, 60]
var disc: Control
var _pop: Control
var _paused := false
var _pos := 0.0


static func ambient_dir() -> String:
	var d := CtPaths.system_dir().path_join("Ambient")
	DirAccess.make_dir_recursive_absolute(d)
	return d


static func fix_path(d: String) -> String:
	if not d.begins_with("content://"):
		return d
	var i := d.find("/tree/")
	if i < 0:
		return d
	var t := d.substr(i + 6).uri_decode()
	var parts := t.split(":", true, 1)
	var vol := parts[0]
	var rest := parts[1] if parts.size() > 1 else ""
	var base := "/storage/emulated/0" if vol == "primary" else "/storage/" + vol
	return base.path_join(rest)


static func ls(dir: String) -> Array:
	var f: Array = Array(DirAccess.get_files_at(dir))
	var d: Array = Array(DirAccess.get_directories_at(dir))
	if f.is_empty() and d.is_empty() and OS.get_name() == "Android":
		var o: Array = []
		if OS.execute("ls", ["-1", "-p", dir], o, false) == 0 and o.size() > 0:
			for line in String(o[0]).split("\n", false):
				if line.ends_with("/"):
					d.append(line.trim_suffix("/"))
				else:
					f.append(line)
	return [f, d]


static func list_audio(dir: String, depth := 3) -> Array:
	var out: Array = []
	dir = fix_path(dir)
	if dir == "":
		return out
	var r := ls(dir)
	for f in r[0]:
		if String(f).get_extension().to_lower() in EXT:
			out.append(dir.path_join(f))
	if depth > 0:
		for sub in r[1]:
			var sn := String(sub)
			if not sn.begins_with(".") and sn != "Android":
				out.append_array(list_audio(dir.path_join(sn), depth - 1))
	out.sort_custom(func(x, y): return String(x).get_file().naturalnocasecmp_to(String(y).get_file()) < 0)
	return out


static func load_stream(path: String) -> AudioStream:
	var b := FileAccess.get_file_as_bytes(path)
	if b.is_empty():
		return null
	match path.get_extension().to_lower():
		"mp3":
			var s := AudioStreamMP3.new()
			s.data = b
			return s
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(b)
		"wav":
			return AudioStreamWAV.load_from_buffer(b)
	return null


func _ready() -> void:
	inst = self
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var bi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, BUS)
		AudioServer.add_bus_effect(bi, AudioEffectEQ10.new(), 0)
		AudioServer.add_bus_effect(bi, AudioEffectSpectrumAnalyzer.new(), 1)
		AudioServer.add_bus_effect(bi, AudioEffectStereoEnhance.new(), 2)
		AudioServer.add_bus_effect(bi, AudioEffectHardLimiter.new(), 3)
		AudioServer.set_bus_effect_enabled(bi, 1, false)
	player = AudioStreamPlayer.new()
	player.bus = BUS
	add_child(player)
	player.finished.connect(_on_finished)
	ambient = CtAmbient.new()
	add_child(ambient)
	apply_eq()
	set_volume(float(CtSettings.g("music_vol")))
	scan(String(CtSettings.g("music_dir")))
	if disc == null or not is_instance_valid(disc):
		disc = _make_disc()
	apply_ui()


func scan(dir: String) -> int:
	dir = fix_path(dir)
	tracks = list_audio(dir)
	idx = -1
	if dir != "":
		CtSettings.set_v("music_dir", dir)
	return tracks.size()


var _vol_db := 0.0
var _fade: Tween


func set_volume(v: float) -> void:
	CtSettings.set_v("music_vol", v)
	var db := linear_to_db(maxf(v, 0.0001))
	_vol_db = db
	if _fade != null:
		_fade.kill()
	player.volume_db = db


func playing() -> bool:
	return player.stream != null and player.playing and not _paused


func pos() -> float:
	return _pos if _paused else (player.get_playback_position() if player.stream != null else 0.0)


func seek_to(t: float) -> void:
	if player.stream == null:
		return
	if _paused:
		_pos = t
	else:
		player.seek(t)


var loading := false
var _thr: Thread
var _dec_path := ""
var _dec_res: Array = []
var _want := ""
var _cache := {}
var _cache_order: Array = []
var _pthr: Thread
var _pre_path := ""
var _pre_res: Array = []
var _next_idx := -1
var _fails := 0


static func open_stream(path: String) -> AudioStream:
	if CtDecode.supported(path.get_extension().to_lower()):
		return CtDecode.decode(path)
	return load_stream(path)


func _cache_put(path: String, res: Array) -> void:
	_cache_order.erase(path)
	_cache[path] = res
	_cache_order.append(path)
	while _cache_order.size() > 2:
		_cache.erase(_cache_order.pop_front())


func play_index(i: int) -> void:
	if tracks.is_empty():
		return
	idx = posmod(i, tracks.size())
	var path: String = tracks[idx]
	_want = path
	_next_idx = -1
	player.stop()
	_paused = false
	if _cache.has(path):
		loading = false
		_start(_cache[path], path)
		return
	cover = null
	cover_s = null
	loading = true
	if _thr != null:
		return
	_thr = Thread.new()
	_dec_path = path
	_thr.start(func(): _dec_res = [CtMusic.open_stream(path), CtMusic.read_cover(path)])


func _start(res: Array, path: String) -> void:
	_pos = 0.0
	player.stream = res[0]
	player.stream_paused = false
	_fade_in()
	player.play()
	_apply_cover(res[1])
	_preload()


func _fade_in() -> void:
	if _fade != null:
		_fade.kill()
	player.volume_db = _vol_db - 36.0
	_fade = create_tween()
	_fade.tween_property(player, "volume_db", _vol_db, 0.14)


func _preload() -> void:
	if _pthr != null or tracks.size() < 2 or loop_mode == 2:
		return
	if shuffle:
		_next_idx = randi() % tracks.size()
	elif idx + 1 >= tracks.size():
		if loop_mode == 0:
			return
		_next_idx = 0
	else:
		_next_idx = idx + 1
	var path: String = tracks[_next_idx]
	if _cache.has(path):
		return
	_pre_path = path
	_pthr = Thread.new()
	_pthr.start(func(): _pre_res = [CtMusic.open_stream(path), CtMusic.read_cover(path)])


func _poll_decode() -> void:
	if _pthr != null and not _pthr.is_alive():
		_pthr.wait_to_finish()
		_pthr = null
		if _pre_res.size() == 2 and _pre_res[0] != null:
			_cache_put(_pre_path, _pre_res)
		_pre_res = []
	if _thr == null or _thr.is_alive():
		return
	_thr.wait_to_finish()
	_thr = null
	var r := _dec_res
	var pth := _dec_path
	_dec_res = []
	if _want != pth:
		play_index(idx)
		return
	loading = false
	if r.size() < 2 or r[0] == null:
		_fails += 1
		if _fails < tracks.size() and tracks.size() > 1:
			next()
		return
	_fails = 0
	_cache_put(pth, r)
	_start(r, pth)


func toggle() -> void:
	if loading:
		return
	if player.stream == null:
		play_index(maxi(idx, 0))
	elif _paused:
		_paused = false
		if _fade != null:
			_fade.kill()
		if not player.playing:
			player.play(_pos)
		_fade_in()
	elif player.playing:
		_pos = player.get_playback_position()
		_paused = true
		if _fade != null:
			_fade.kill()
		_fade = create_tween()
		_fade.tween_property(player, "volume_db", _vol_db - 36.0, 0.12)
		_fade.tween_callback(func():
			if _paused:
				player.stop()
			player.volume_db = _vol_db)
	else:
		player.play()
		_fade_in()


func next() -> void:
	if tracks.is_empty():
		return
	var n := idx + 1
	if shuffle:
		n = _next_idx if _next_idx >= 0 else randi() % tracks.size()
	play_index(n)


func prev() -> void:
	if not tracks.is_empty():
		play_index(idx - 1)


func _on_finished() -> void:
	if _paused:
		return
	if tracks.is_empty():
		return
	if loop_mode == 2:
		play_index(idx)
		return
	if loop_mode == 0 and idx >= tracks.size() - 1 and not shuffle:
		return
	next()


func cycle_loop() -> void:
	loop_mode = (loop_mode + 1) % 3


func cycle_sleep() -> void:
	sleep_min = SLEEP_STEPS[(SLEEP_STEPS.find(sleep_min) + 1) % SLEEP_STEPS.size()]
	sleep_left = sleep_min * 60.0


func _process(dt: float) -> void:
	if _thr == null and _pthr == null and sleep_left <= 0.0:
		return
	_poll_decode()
	if sleep_left > 0.0:
		sleep_left -= dt
		if sleep_left <= 0.0:
			sleep_left = 0.0
			sleep_min = 0
			if playing():
				toggle()
			ambient.stop_all()


func sheet() -> Texture2D:
	if _sheet == null and ResourceLoader.exists("res://assets/default_cover_sheet.png"):
		_sheet = load("res://assets/default_cover_sheet.png")
	return _sheet


func frame_rect() -> Rect2:
	var i := int(Time.get_ticks_msec() / 83) % 52
	return Rect2((i % 7) * 224, (i / 7) * 224, 224, 224)


func _apply_cover(img: Variant) -> void:
	cover = null
	cover_s = null
	if img == null or not (img is Image) or (img as Image).is_empty():
		return
	var im := img as Image
	var a := CtMusic._square(im, 480)
	CtMusic._round(a, 26)
	cover = ImageTexture.create_from_image(a)
	var b := CtMusic._square(im, 96)
	CtMusic._round(b, 21)
	cover_s = ImageTexture.create_from_image(b)


static func _square(img: Image, size: int) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var s := mini(w, h)
	var sq := img.get_region(Rect2i((w - s) / 2, (h - s) / 2, s, s))
	sq.convert(Image.FORMAT_RGBA8)
	sq.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return sq


static func _round(img: Image, r: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for cx in 2:
		for cy in 2:
			for x in r:
				for y in r:
					var dx := float(r - x) - 0.5
					var dy := float(r - y) - 0.5
					var al := clampf(float(r) - sqrt(dx * dx + dy * dy) + 0.5, 0.0, 1.0)
					if al >= 1.0:
						continue
					var px := x if cx == 0 else w - 1 - x
					var py := y if cy == 0 else h - 1 - y
					var c := img.get_pixel(px, py)
					c.a *= al
					img.set_pixel(px, py, c)


static func read_cover(path: String) -> Image:
	if path.get_extension().to_lower() != "mp3":
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var h := f.get_buffer(10)
	if h.size() < 10 or h.slice(0, 3).get_string_from_ascii() != "ID3":
		return null
	var ver := int(h[3])
	var sz := ((h[6] & 0x7f) << 21) | ((h[7] & 0x7f) << 14) | ((h[8] & 0x7f) << 7) | (h[9] & 0x7f)
	sz = mini(sz, 16 * 1024 * 1024)
	var b := f.get_buffer(sz)
	var p := 0
	if (int(h[5]) & 0x40) != 0 and ver >= 3 and b.size() >= 4:
		if ver == 4:
			p = ((b[0] & 0x7f) << 21) | ((b[1] & 0x7f) << 14) | ((b[2] & 0x7f) << 7) | (b[3] & 0x7f)
		else:
			p = ((int(b[0]) << 24) | (int(b[1]) << 16) | (int(b[2]) << 8) | int(b[3])) + 4
	var hl := 6 if ver == 2 else 10
	while p + hl <= b.size() and b[p] != 0:
		var id := b.slice(p, p + (3 if ver == 2 else 4)).get_string_from_ascii()
		var fs := 0
		if ver == 2:
			fs = (int(b[p + 3]) << 16) | (int(b[p + 4]) << 8) | int(b[p + 5])
		elif ver == 4:
			fs = ((b[p + 4] & 0x7f) << 21) | ((b[p + 5] & 0x7f) << 14) | ((b[p + 6] & 0x7f) << 7) | (b[p + 7] & 0x7f)
		else:
			fs = (int(b[p + 4]) << 24) | (int(b[p + 5]) << 16) | (int(b[p + 6]) << 8) | int(b[p + 7])
		var st := p + hl
		var en := mini(st + fs, b.size())
		if fs <= 0 or en <= st:
			break
		if id == "APIC" or id == "PIC":
			var enc := int(b[st])
			var q := st + 1
			if ver == 2:
				q += 3
			else:
				while q < en and b[q] != 0:
					q += 1
				q += 1
			q += 1
			if enc == 1 or enc == 2:
				while q + 1 < en and not (b[q] == 0 and b[q + 1] == 0):
					q += 2
				q += 2
			else:
				while q < en and b[q] != 0:
					q += 1
				q += 1
			if q >= en:
				return null
			var data := b.slice(q, en)
			var img := Image.new()
			var err := ERR_FILE_UNRECOGNIZED
			if data.size() > 4 and data[0] == 0xFF and data[1] == 0xD8:
				err = img.load_jpg_from_buffer(data)
			elif data.size() > 4 and data[0] == 0x89 and data[1] == 0x50:
				err = img.load_png_from_buffer(data)
			elif data.size() > 12 and data[8] == 0x57:
				err = img.load_webp_from_buffer(data)
			return img if err == OK else null
		p = en
	return null


func title() -> String:
	if loading and idx >= 0 and idx < tracks.size():
		return CtI18n.t("Memuat… ") + String(tracks[idx]).get_file().get_basename()
	if idx >= 0 and idx < tracks.size():
		return String(tracks[idx]).get_file().get_basename()
	return "Belum ada lagu"


func play_ambient(path: String) -> void:
	ambient.toggle(path)



func eq_bands() -> Array:
	var v: Variant = CtSettings.g("eq_bands")
	if v is Array and (v as Array).size() == 10:
		return v
	var flat: Array = PRESETS["Flat"]
	return flat.duplicate()


func apply_eq() -> void:
	var bi := AudioServer.get_bus_index(BUS)
	var fx := AudioServer.get_bus_effect(bi, 0) as AudioEffectEQ10
	if fx == null:
		return
	var on := bool(CtSettings.g("eq_on"))
	AudioServer.set_bus_effect_enabled(bi, 0, on)
	var bass := float(CtSettings.g("eq_bass")) / 100.0
	var clar := float(CtSettings.g("eq_clarity")) / 100.0
	var tone := (float(CtSettings.g("eq_tone")) - 50.0) / 50.0
	var b := eq_bands()
	for i in 10:
		var g := float(b[i]) + tone * lerpf(-6.0, 6.0, float(i) / 9.0)
		if i < 4:
			g += bass * [8.0, 7.0, 5.0, 3.0][i]
		elif i >= 7:
			g += clar * [3.0, 5.0, 7.0][i - 7]
		fx.set_band_gain_db(i, clampf(g, -24.0, 24.0))
	var lim := float(CtSettings.g("eq_limiter")) / 100.0
	var hl := AudioServer.get_bus_effect(bi, 3) as AudioEffectHardLimiter
	if hl != null:
		hl.pre_gain_db = lim * 8.0
		hl.ceiling_db = -1.0
		AudioServer.set_bus_effect_enabled(bi, 3, lim > 0.0)
	var sur := float(CtSettings.g("eq_surround")) / 100.0
	var se := AudioServer.get_bus_effect(bi, 2) as AudioEffectStereoEnhance
	if se != null:
		se.pan_pullout = 1.0 + sur
		se.surround = sur * 0.6
		AudioServer.set_bus_effect_enabled(bi, 2, sur > 0.0)


func set_band(i: int, db: float) -> void:
	CtSettings.set_v("eq_profile", "Custom")
	var b := eq_bands()
	b[i] = db
	CtSettings.set_v("eq_bands", b)
	apply_eq()



func apply_ui() -> void:
	var on := bool(CtSettings.g("music_mini"))
	if disc != null:
		disc.visible = on
	if not on:
		player.stop()
		_paused = false
		ambient.stop_all()
		if _pop != null and is_instance_valid(_pop):
			_pop.queue_free()


func _make_disc() -> Control:
	var d := Disc.new()
	d.custom_minimum_size = Vector2(38, 38)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	CtUi.tap(d, func(): open_mini(d))
	return d


class Disc extends Control:
	func _draw() -> void:
		var tex := load("res://assets/compact-disk.png") as Texture2D
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2(5, 5), Vector2(28, 28)), false)


func attach_header(h: Control, host: Control = null) -> void:
	if disc == null or not is_instance_valid(disc):
		disc = _make_disc()
	if disc.get_parent() != null:
		disc.get_parent().remove_child(disc)
	if host == null:
		h.add_child(disc)
	else:
		var ov := Control.new()
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(ov)
		ov.add_child(disc)
		disc.anchor_left = 0.5
		disc.anchor_right = 0.5
		disc.anchor_top = 0.0
		disc.anchor_bottom = 0.0
		disc.offset_left = -19.0
		disc.offset_right = 19.0
		disc.offset_top = 4.0
		disc.offset_bottom = 42.0
	disc.visible = bool(CtSettings.g("music_mini"))


func spectrum() -> AudioEffectSpectrumAnalyzerInstance:
	var bi := AudioServer.get_bus_index(BUS)
	if bi < 0:
		return null
	return AudioServer.get_bus_effect_instance(bi, 1) as AudioEffectSpectrumAnalyzerInstance


func open_mini(anchor: Control) -> void:
	if _pop != null and is_instance_valid(_pop):
		_pop.queue_free()
		_pop = null
		return
	var bar := CtMusicUi.MiniBar.new(self)
	var sz := bar.total_size(get_viewport().get_visible_rect().size.x)
	bar.custom_minimum_size = sz
	bar.size = sz
	var vp := get_viewport().get_visible_rect().size
	var r := anchor.get_global_rect()
	bar.position = Vector2(clampf(r.get_center().x - sz.x / 2.0, 8.0, maxf(8.0, vp.x - sz.x - 8.0)), r.end.y + 8.0)
	bar.z_index = 100
	get_tree().root.add_child(bar)
	_pop = bar


func open_page() -> void:
	if _pop != null and is_instance_valid(_pop):
		_pop.queue_free()
		_pop = null
	var pg := CtMusicUi.Page.new(self)
	pg.z_index = 120
	get_tree().root.add_child(pg)


func import_folder(done: Callable) -> void:
	var start := String(CtSettings.g("music_dir"))
	if start == "" or not DirAccess.dir_exists_absolute(start):
		start = CtPaths.root()
	CtFolderPicker.open(self, start, func(d: String):
		d = CtMusic.fix_path(d)
		var n := scan(d)
		if CtBattery.instance != null:
			CtBattery.instance.notify_info("Musik", "%d lagu ditemukan" % n if n > 0 else "Tidak ada mp3/ogg/wav di folder ini")
		if n > 0:
			idx = 0
		if done.is_valid():
			done.call())


func open_playlist() -> void:
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(22))
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = minf(340.0, get_viewport().get_visible_rect().size.x - 16.0)
	v.add_child(CtDialog.label("Playlist (%d)" % tracks.size(), 18, CtTheme.TXT, true, false))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 300
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var l := VBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill_track_list(l, func(): p.hide())
	sc.add_child(l)
	v.add_child(sc)
	p.add_child(v)
	get_tree().root.add_child(p)
	p.popup_hide.connect(p.queue_free)
	p.popup(Rect2i(Vector2i(16, 70), Vector2i(0, 0)))


func fill_track_list(list: VBoxContainer, after: Callable) -> void:
	if tracks.is_empty():
		list.add_child(CtDialog.label("Belum ada lagu. Pilih folder musik (mp3/ogg/wav).", 13, CtUi.DIM, false, false))
	for i in tracks.size():
		var b := Button.new()
		b.text = ("▶ " if i == idx else "") + String(tracks[i]).get_file().get_basename()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		var k := i
		b.pressed.connect(func():
			play_index(k)
			after.call())
		list.add_child(b)


func open_eq() -> void:
	var pg := CtMusicUi.EqPage.new(self)
	pg.z_index = 130
	get_tree().root.add_child(pg)
