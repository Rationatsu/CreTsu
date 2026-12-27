class_name CtTrial
extends RefCounted

const DURATION := 7 * 86400
const CLOCK_TOL := 120
const FN := ".cretsu_sys"
static var _loaded := false
static var _synced_all := false
static var _start := 0
static var _last := 0
static var _expired := false
static var _saved_at := 0


static func _pass() -> String:
	return "CreTsuTrial|" + CtPremium.device_id()


static func _paths() -> Array[String]:
	var a: Array[String] = [ProjectSettings.globalize_path("user://cretsu_trial.dat")]
	if OS.get_name() == "Android":
		for p in [CtPaths.ANDROID_ROOT + "/Documents/CreTsu/" + FN, CtPaths.ANDROID_ROOT + "/Documents/" + FN, CtPaths.ANDROID_ROOT + "/" + FN, CtPaths.ANDROID_ROOT + "/Download/" + FN]:
			if not a.has(p):
				a.append(p)
	else:
		var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		if docs != "":
			a.append(docs.path_join(FN))
	return a


static var _bad := {}
const MAGIC := "CT2"


static func _xor(data: PackedByteArray) -> PackedByteArray:
	var key := _pass().sha256_buffer()
	var out := data.duplicate()
	for i in out.size():
		out[i] = out[i] ^ key[i % key.size()]
	return out


static func _tag(payload: PackedByteArray) -> String:
	var b := _pass().to_utf8_buffer()
	b.append_array(payload)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish().hex_encode().substr(0, 16)


static func _pack(d: Dictionary) -> PackedByteArray:
	var payload := JSON.stringify(d).to_utf8_buffer()
	var b := (MAGIC + _tag(payload)).to_ascii_buffer()
	b.append_array(_xor(payload))
	return b


static func _read(p: String) -> Dictionary:
	if _bad.has(p):
		return {}
	var raw := FileAccess.get_file_as_bytes(p)
	if raw.size() >= 19 and raw.slice(0, 3).get_string_from_ascii() == MAGIC:
		var tag := raw.slice(3, 19).get_string_from_ascii()
		var payload := _xor(raw.slice(19))
		if tag == _tag(payload):
			var v: Variant = JSON.parse_string(payload.get_string_from_utf8())
			if v is Dictionary:
				return v
		_bad[p] = true
		return {}
	if raw.size() >= 4 and raw.slice(0, 4).get_string_from_ascii() == "GDEC":
		var f := FileAccess.open_encrypted_with_pass(p, FileAccess.READ, _pass())
		if f != null:
			var v2: Variant = JSON.parse_string(f.get_as_text())
			if v2 is Dictionary:
				return v2
		_bad[p] = true
	return {}


static func _write_all() -> void:
	var d := {"device_id": CtPremium.device_id(), "start": _start, "last": _last, "expired": _expired}
	for p in _paths():
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_pack(d))
			f.close()
			_bad.erase(p)
	_saved_at = int(Time.get_unix_time_from_system())


static func _load() -> void:
	_loaded = true
	_synced_all = CtPaths.has_all_files()
	var now := int(Time.get_unix_time_from_system())
	var found := 0
	var bad := false
	_start = now
	_last = 0
	_expired = false
	for p in _paths():
		if not FileAccess.file_exists(p):
			continue
		var d := _read(p)
		if d.is_empty() or str(d.get("device_id", "")) != CtPremium.device_id():
			bad = true
			continue
		_start = mini(_start, int(d.get("start", now))) if found > 0 else int(d.get("start", now))
		_last = maxi(_last, int(d.get("last", 0)))
		_expired = _expired or bool(d.get("expired", false))
		found += 1
	if found == 0 and bad:
		_start = now - DURATION
		_expired = true
	if _last > 0 and now < _last - CLOCK_TOL:
		_expired = true
	if now >= _start + DURATION:
		_expired = true
	_last = maxi(_last, now)
	_write_all()


static func _ensure() -> void:
	if not _loaded or (not _synced_all and CtPaths.has_all_files()):
		_load()
		return
	var now := int(Time.get_unix_time_from_system())
	if now < _last - CLOCK_TOL or now >= _start + DURATION:
		if not _expired:
			_expired = true
			_write_all()
	elif now - _saved_at >= 60:
		_last = maxi(_last, now)
		_write_all()


static func start() -> void:
	_ensure()


static func trial_remaining() -> int:
	_ensure()
	if _expired:
		return 0
	return maxi(0, _start + DURATION - int(Time.get_unix_time_from_system()))


static var _al_val := false
static var _al_at := -100000


static func allowed() -> bool:
	var t := Time.get_ticks_msec()
	if t - _al_at < 2000:
		return _al_val
	_al_val = CtPremium.is_premium_active() or trial_remaining() > 0
	_al_at = t
	return _al_val


static func text() -> String:
	if CtPremium.is_premium_active():
		return "Brush Premium: terbuka (Premium)"
	var r := trial_remaining()
	if r <= 0:
		return "Brush Premium: trial habis, khusus Premium"
	var d := int(ceil(r / 86400.0))
	return "Brush Premium: trial gratis, sisa %d hari" % d
