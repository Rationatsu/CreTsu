class_name CtAmbient
extends Node

const RAW := "https://raw.githubusercontent.com/Rationatsu/Asset-Preload-For-Rationatsu/main/data/Musik/Soft%20Ambience/"
const TREE := "https://api.github.com/repos/Rationatsu/Asset-Preload-For-Rationatsu/git/trees/main?recursive=1"
const PREFIX := "data/Musik/Soft Ambience/"
const EXT := ["mp3", "ogg", "wav"]
const XFADE := 3.0
const FADE_ON := 1.2
const FADE_OFF := 0.7
const MAX_DL := 2
const CATS := {"Rain": "Hujan", "Nature": "Alam", "animal": "Hewan", "noise": "Noise", "transport": "Transportasi"}
const FALLBACK := [
	["Nature/waterfall.mp3", 551904], ["Nature/howling-wind.mp3", 522840], ["Nature/wind.mp3", 1606823], ["Nature/river.mp3", 3895214],
	["Nature/droplets.mp3", 798168], ["Nature/campfire.mp3", 3245619], ["Nature/walk-on-leaves.mp3", 310632], ["Nature/waves.mp3", 2347690],
	["Nature/jungle.mp3", 4077048], ["Nature/walk-on-gravel.mp3", 1148568], ["Nature/wind-in-trees.mp3", 1294948], ["Nature/walk-in-snow.mp3", 925248],
	["Rain/rain-on-car-roof.mp3", 245005], ["Rain/thunder.mp3", 2193449], ["Rain/rain-on-tent.mp3", 1494072], ["Rain/light-rain.mp3", 3775087],
	["Rain/rain-on-leaves.mp3", 697080], ["Rain/rain-on-umbrella.mp3", 1040122], ["Rain/rain-on-window.mp3", 838145], ["Rain/heavy-rain.mp3", 541741],
	["noise/white-noise.wav", 1676232], ["noise/pink-noise.wav", 1676972], ["noise/brown-noise.wav", 913096],
	["animal/wolf.mp3", 587749], ["animal/horse-gallop.mp3", 169968], ["animal/beehive.mp3", 978816], ["animal/sheep.mp3", 716640],
	["animal/birds.mp3", 2059536], ["animal/dog-barking.mp3", 226488], ["animal/crickets.mp3", 2841144], ["animal/crows.mp3", 775776],
	["animal/cat-purring.mp3", 450384], ["animal/seagulls.mp3", 519900], ["animal/woodpecker.mp3", 167784], ["animal/whale.mp3", 360552],
	["animal/owl.mp3", 97309], ["animal/chickens.mp3", 5017248], ["animal/frog.mp3", 1572960], ["animal/cows.mp3", 557928],
	["transport/rowing-boat.mp3", 597072], ["transport/inside-a-train.mp3", 1441920], ["transport/train.mp3", 1277043],
	["transport/airplane.mp3", 840264], ["transport/sailboat.mp3", 2186472], ["transport/submarine.mp3", 696408],
]

signal changed

var layers := {}
var catalog: Array = []
var catalog_state := 0
var _dl := {}
var _failed := {}
var _chk := 0.0
var session_left := 0.0
var session_min := 0


func _ready() -> void:
	set_process(false)


static func premium() -> bool:
	return CtPremium.is_premium_active()


static func base_dir() -> String:
	return CtMusic.ambient_dir()


static func local_path(rel: String) -> String:
	return base_dir().path_join(rel)


static func rel_of(path: String) -> String:
	return path.trim_prefix(base_dir()).trim_prefix("/")


static func cat_of(rel: String) -> String:
	var p := rel.split("/")
	return p[0] if p.size() > 1 else "Lainnya"


static func cat_name(cat: String) -> String:
	return CATS.get(cat, cat.capitalize())


static func pretty(file: String) -> String:
	return file.get_basename().replace("-", " ").replace("_", " ").capitalize()


static func installed() -> Array:
	var out: Array = []
	for f in CtMusic.list_audio(base_dir()):
		var rel := rel_of(String(f))
		out.append({"path": String(f), "rel": rel, "cat": cat_of(rel), "name": pretty(rel.get_file())})
	out.sort_custom(func(a, b): return a["cat"] < b["cat"] or (a["cat"] == b["cat"] and String(a["name"]) < String(b["name"])))
	return out


func is_installed(rel: String) -> bool:
	return FileAccess.file_exists(local_path(rel))


func remove(rel: String) -> void:
	set_on(local_path(rel), false)
	if layers.has(local_path(rel)):
		_drop(local_path(rel))
	DirAccess.remove_absolute(local_path(rel))
	changed.emit()


func volume_of(path: String) -> float:
	var d: Variant = CtSettings.g("amb_vols")
	if d is Dictionary and (d as Dictionary).has(rel_of(path)):
		return clampf(float((d as Dictionary)[rel_of(path)]), 0.0, 1.0)
	return 0.7


func set_volume(path: String, v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	var d: Dictionary = {}
	var cur: Variant = CtSettings.g("amb_vols")
	if cur is Dictionary:
		d = cur
	d[rel_of(path)] = v
	CtSettings.v["amb_vols"] = d
	if layers.has(path):
		(layers[path] as Layer).vol = v


func save_volumes() -> void:
	CtSettings.save_all()


func is_on(path: String) -> bool:
	return layers.has(path) and (layers[path] as Layer).want


func active_count() -> int:
	var n := 0
	for l in layers.values():
		if (l as Layer).want:
			n += 1
	return n


func toggle(path: String) -> bool:
	return set_on(path, not is_on(path))


func set_on(path: String, on: bool) -> bool:
	if not on:
		if layers.has(path):
			(layers[path] as Layer).want = false
		return true
	if not premium():
		return false
	var l: Layer = layers.get(path)
	if l == null:
		var s := CtMusic.load_stream(path)
		if s == null or s.get_length() <= 0.0:
			return false
		l = Layer.new(s, volume_of(path))
		add_child(l)
		layers[path] = l
	l.start()
	set_process(true)
	return true


func stop_all() -> void:
	for l in layers.values():
		(l as Layer).want = false


func _drop(path: String) -> void:
	var l: Layer = layers.get(path)
	if l != null:
		layers.erase(path)
		l.queue_free()


func start_session(mins: int) -> void:
	session_min = mins
	session_left = mins * 60.0
	set_process(true)


func _process(dt: float) -> void:
	if session_left > 0.0:
		session_left -= dt
		if session_left <= 0.0:
			session_left = 0.0
			session_min = 0
			stop_all()
			if CtBattery.instance != null:
				CtBattery.instance.notify_info("Sesi selesai", "Waktunya istirahat sebentar.")
	_chk += dt
	if _chk >= 5.0:
		_chk = 0.0
		if not layers.is_empty() and not premium():
			stop_all()
	var done: Array = []
	for k in layers:
		if (layers[k] as Layer).tick(dt):
			done.append(k)
	for k in done:
		_drop(String(k))
	if layers.is_empty() and _dl.is_empty() and session_left <= 0.0:
		set_process(false)
	_poll_dl()


class Layer extends Node:
	var stream: AudioStream
	var length := 0.0
	var vol := 0.7
	var want := false
	var gain := 0.0
	var simple := false
	var p: Array = []
	var cur := 0
	var xf := -1.0
	var xfd := 3.0

	func _init(s: AudioStream, v: float) -> void:
		stream = s
		vol = v
		length = s.get_length()
		xfd = clampf(length * 0.3, 0.4, CtAmbient.XFADE)
		simple = length < 1.5
		if simple:
			if s is AudioStreamMP3:
				(s as AudioStreamMP3).loop = true
			elif s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			elif s is AudioStreamWAV:
				(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
				(s as AudioStreamWAV).loop_end = int(length * (s as AudioStreamWAV).mix_rate)
		for i in (1 if simple else 2):
			var a := AudioStreamPlayer.new()
			a.stream = s
			a.volume_db = -80.0
			add_child(a)
			p.append(a)

	func start() -> void:
		want = true
		var a: AudioStreamPlayer = p[cur]
		if not a.playing and xf < 0.0:
			a.volume_db = -80.0
			a.play(0.0)

	func _db(g: float) -> float:
		return linear_to_db(maxf(vol * vol * gain * g, 0.00001))

	func tick(dt: float) -> bool:
		gain = move_toward(gain, 1.0 if want else 0.0, dt / (CtAmbient.FADE_ON if want else CtAmbient.FADE_OFF))
		if not want and gain <= 0.0:
			for a in p:
				(a as AudioStreamPlayer).stop()
			return true
		var a: AudioStreamPlayer = p[cur]
		if simple:
			if not a.playing:
				a.play(0.0)
			a.volume_db = _db(1.0)
			return false
		var b: AudioStreamPlayer = p[1 - cur]
		var ga := 1.0
		var gb := 0.0
		if not a.playing and xf < 0.0:
			a.play(0.0)
		var t := a.get_playback_position() + AudioServer.get_time_since_last_mix()
		if xf < 0.0 and length - t <= xfd:
			xf = 0.0
			b.volume_db = -80.0
			b.play(0.0)
		if xf >= 0.0:
			xf += dt
			var k := clampf(xf / xfd, 0.0, 1.0)
			ga = cos(k * PI * 0.5)
			gb = sin(k * PI * 0.5)
			if k >= 1.0:
				a.stop()
				cur = 1 - cur
				xf = -1.0
				var tmp := a
				a = b
				b = tmp
				ga = 1.0
				gb = 0.0
		a.volume_db = _db(ga)
		if gb > 0.0:
			b.volume_db = _db(gb)
		return false


func fetch_catalog(force := false) -> void:
	if catalog_state == 1 or (catalog_state >= 2 and not force):
		return
	catalog_state = 1
	var r := HTTPRequest.new()
	r.timeout = 20.0
	add_child(r)
	r.request_completed.connect(func(res: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		r.queue_free()
		var list: Array = []
		if res == HTTPRequest.RESULT_SUCCESS and code == 200:
			var d: Variant = JSON.parse_string(body.get_string_from_utf8())
			if d is Dictionary and (d as Dictionary).get("tree") is Array:
				for e in (d as Dictionary)["tree"]:
					var path := String((e as Dictionary).get("path", ""))
					if (e as Dictionary).get("type", "") == "blob" and path.begins_with(PREFIX) and path.get_extension().to_lower() in EXT:
						list.append([path.trim_prefix(PREFIX), int((e as Dictionary).get("size", 0))])
		catalog_state = 2
		if list.is_empty():
			list = FALLBACK.duplicate()
			catalog_state = 3
		catalog.clear()
		for e in list:
			var rel := String(e[0])
			catalog.append({"rel": rel, "cat": cat_of(rel), "name": pretty(rel.get_file()), "size": int(e[1])})
		catalog.sort_custom(func(a, b): return a["cat"] < b["cat"] or (a["cat"] == b["cat"] and String(a["name"]) < String(b["name"])))
		changed.emit())
	var h := PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: CreTsu"])
	if r.request(TREE, h) != OK:
		r.queue_free()
		catalog_state = 0


func dl_state(rel: String) -> int:
	if _dl.has(rel):
		return 1
	if is_installed(rel):
		return 2
	return 3 if _failed.has(rel) else 0


func dl_progress(rel: String) -> float:
	var r: HTTPRequest = _dl.get(rel)
	if r == null or not is_instance_valid(r):
		return -1.0
	var tot := r.get_body_size()
	return float(r.get_downloaded_bytes()) / float(tot) if tot > 0 else -1.0


func download(rel: String) -> void:
	if not premium() or _dl.has(rel) or is_installed(rel):
		return
	_failed.erase(rel)
	_dl[rel] = null
	set_process(true)
	_poll_dl()


func download_many(rels: Array) -> void:
	for r in rels:
		download(String(r))


func _poll_dl() -> void:
	var active := 0
	for k in _dl:
		if _dl[k] != null:
			active += 1
	for k in _dl.keys():
		if active >= MAX_DL:
			break
		if _dl[k] == null:
			_start_dl(String(k))
			active += 1


static func _enc(rel: String) -> String:
	var parts: PackedStringArray = []
	for s in rel.split("/"):
		parts.append(s.uri_encode())
	return "/".join(parts)


func _start_dl(rel: String) -> void:
	var r := HTTPRequest.new()
	r.timeout = 120.0
	r.use_threads = true
	add_child(r)
	_dl[rel] = r
	r.request_completed.connect(func(res: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		r.queue_free()
		var ok := res == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 1024
		if ok:
			var dest := local_path(rel)
			DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
			var tmp := dest + ".part"
			var f := FileAccess.open(tmp, FileAccess.WRITE)
			ok = f != null
			if ok:
				f.store_buffer(body)
				f.close()
				DirAccess.rename_absolute(tmp, dest)
				var chk := CtMusic.load_stream(dest)
				if chk == null or chk.get_length() <= 0.0:
					DirAccess.remove_absolute(dest)
					ok = false
		_dl.erase(rel)
		if not ok:
			_failed[rel] = true
		if CtBattery.instance != null and not ok:
			CtBattery.instance.notify_info("Ambient", CtI18n.t("Gagal mengunduh ") + pretty(rel.get_file()))
		changed.emit()
		_poll_dl())
	var err := r.request(RAW + _enc(rel))
	if err != OK:
		r.queue_free()
		_dl.erase(rel)
		_failed[rel] = true
		changed.emit()
