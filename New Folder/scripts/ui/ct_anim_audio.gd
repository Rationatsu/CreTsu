class_name CtAnimAudio
extends Node

const FILTER := "*.mp3, *.ogg, *.wav ; Audio"
const MAX_BYTES := 20 * 1048576

var canvas: DrawCanvas
var _players: Array[AudioStreamPlayer] = []
var _last := -1


func setup(c: DrawCanvas) -> void:
	canvas = c
	canvas.play_stepped.connect(_on_step)
	canvas.anim_changed.connect(_on_anim_changed)


static func sniff(b: PackedByteArray) -> String:
	if b.size() < 12:
		return ""
	var head := b.slice(0, 4).get_string_from_ascii()
	if head == "RIFF" and b.slice(8, 12).get_string_from_ascii() == "WAVE":
		return "wav"
	if head == "OggS":
		return "ogg"
	if b.slice(0, 3).get_string_from_ascii() == "ID3" or (b[0] == 0xFF and (b[1] & 0xE0) == 0xE0 and (b[1] & 0x06) != 0):
		return "mp3"
	return ""


static func stream_of(clip: Dictionary) -> AudioStream:
	var data: PackedByteArray = clip["data"]
	match String(clip["ext"]):
		"mp3":
			var s := AudioStreamMP3.new()
			s.data = data
			return s
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(data)
		"wav":
			return AudioStreamWAV.load_from_buffer(data)
	return null


func import_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "File audio tidak bisa dibaca."
	if f.get_length() > MAX_BYTES:
		return "File audio terlalu besar (maksimal 20 MB)."
	var data := f.get_buffer(f.get_length())
	var ext := sniff(data)
	var probe := stream_of({"ext": ext, "data": data})
	if probe == null or probe.get_length() <= 0.0:
		return "Format tidak didukung. Pakai MP3, OGG, atau WAV."
	var nm := path.get_file().get_basename().uri_decode()
	if nm == "" or nm.is_valid_int() or nm.contains(":"):
		nm = "Audio %d" % (canvas.audio.size() + 1)
	canvas.add_audio(nm, ext, data)
	return ""


func play_clip(clip: Dictionary) -> void:
	var s := stream_of(clip)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = linear_to_db(maxf(0.0001, float(clip["vol"])))
	add_child(p)
	_players.append(p)
	p.finished.connect(func():
		_players.erase(p)
		p.queue_free())
	p.play()


func stop_all() -> void:
	for p in _players:
		p.stop()
		p.queue_free()
	_players.clear()


func _on_anim_changed() -> void:
	if not canvas.playing:
		stop_all()
		_last = -1


func _on_step(step: int) -> void:
	if step < _last:
		stop_all()
		_last = -1
	var seq := canvas._play_seq
	for clip in canvas.audio:
		var at := CtAnimAudio.start_of(canvas, clip, seq)
		if at > _last and at <= step:
			play_clip(clip)
	_last = step


static func start_of(cv: DrawCanvas, clip: Dictionary, seq: Array) -> int:
	if clip.has("t"):
		return int(clip["t"])
	return seq.find(cv.audio_frame(clip))


static func prepare(cv: DrawCanvas, seq: Array) -> Array:
	var out: Array = []
	for clip in cv.audio:
		var at := start_of(cv, clip, seq)
		var s := stream_of(clip)
		if at >= 0 and s != null:
			out.append({"stream": s, "time": float(at) / maxi(1, cv.fps), "vol": float(clip["vol"])})
	for tr: Dictionary in cv.tracks:
		var wav := String(tr.get("wav", ""))
		if wav != "" and tr.get("visible", true) and FileAccess.file_exists(wav):
			var fps := float(maxi(1, cv.fps))
			out.append({"stream": AudioStreamWAV.load_from_file(wav), "time": int(tr["start"]) / fps, "vol": 1.0,
				"from": float(tr.get("a_off", 0.0)), "dur": int(tr["len"]) / fps})
	return out


static func mix_pcm(clips: Array, seconds: float, rate: int) -> PackedByteArray:
	var total := int(ceil(seconds * rate))
	if total <= 0 or clips.is_empty():
		return PackedByteArray()
	var mix := PackedFloat32Array()
	mix.resize(total * 2)
	for clip in clips:
		var s: AudioStream = clip["stream"]
		var start := int(float(clip["time"]) * rate)
		var from := float(clip.get("from", 0.0))
		var left := mini(total - start, int(minf(float(clip.get("dur", INF)), s.get_length() - from) * rate))
		var vol := float(clip["vol"])
		var pb := s.instantiate_playback()
		pb.start(from)
		var w := start * 2
		while left > 0:
			var chunk := pb.mix_audio(1.0, mini(4096, left))
			if chunk.is_empty():
				break
			for v in chunk:
				mix[w] += v.x * vol
				mix[w + 1] += v.y * vol
				w += 2
			left -= chunk.size()
		pb.stop()
	var pcm := PackedByteArray()
	pcm.resize(total * 4)
	for i in mix.size():
		pcm.encode_s16(i * 2, int(clampf(mix[i], -1.0, 1.0) * 32767.0))
	return pcm


static func save_wav(pcm: PackedByteArray, rate: int, path: String) -> bool:
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.stereo = true
	out.mix_rate = rate
	out.data = pcm
	return out.save_to_wav(path) == OK
