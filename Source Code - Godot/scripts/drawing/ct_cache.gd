class_name CtCache
extends RefCounted

const RAM_MAX := 500
const DISK_MAX := 6000
const MAX_FRAME := 409600
const MAGIC := "HEXDT1"
const PREFIX := "frame-"
static var _ram := {}
static var _idx := {}


static func use_disk() -> bool:
	return int(CtSettings.g("cache_mode")) == 0 or CtPerf.tier() >= 2


static func _ensure_dir() -> void:
	var d := CtPaths.system_dir().path_join("Canvas")
	if not DirAccess.dir_exists_absolute(d):
		DirAccess.make_dir_recursive_absolute(d)
	var nm := d.path_join(".nomedia")
	if not FileAccess.file_exists(nm):
		var f := FileAccess.open(nm, FileAccess.WRITE)
		if f != null:
			f.close()


static func _open_append(path: String) -> FileAccess:
	_ensure_dir()
	if not FileAccess.file_exists(path):
		var c := FileAccess.open(path, FileAccess.WRITE)
		if c == null:
			return null
		c.store_buffer(MAGIC.to_ascii_buffer())
		c.close()
	return FileAccess.open(path, FileAccess.READ_WRITE)


static func _scan(id: String) -> Dictionary:
	var ix := {"o": PackedInt64Array(), "l": PackedInt64Array(), "end": MAGIC.length()}
	var path := CtPaths.hexdt_file(id)
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ix
	var total := f.get_length()
	var pos := MAGIC.length()
	while pos + 4 <= total:
		f.seek(pos)
		var l := int(f.get_32())
		if l <= 0 or pos + 4 + l > total:
			break
		(ix["o"] as PackedInt64Array).append(pos + 4)
		(ix["l"] as PackedInt64Array).append(l)
		pos += 4 + l
	ix["end"] = pos
	f.close()
	return ix


static func _ix(id: String) -> Dictionary:
	if not _idx.has(id):
		_migrate(id)
		_idx[id] = _scan(id)
	return _idx[id]


static func _append_raw(id: String, bytes: PackedByteArray) -> bool:
	var ix := _ix(id)
	var f := _open_append(CtPaths.hexdt_file(id))
	if f == null:
		return false
	f.seek(int(ix["end"]))
	f.store_32(bytes.size())
	f.store_buffer(bytes)
	var ok := f.get_error() == OK
	f.close()
	if ok:
		(ix["o"] as PackedInt64Array).append(int(ix["end"]) + 4)
		(ix["l"] as PackedInt64Array).append(bytes.size())
		ix["end"] = int(ix["end"]) + 4 + bytes.size()
	return ok


static func _migrate(id: String) -> void:
	var olds := [
		CtPaths.cache_dir().path_join("timelapse").path_join(CtPaths.safe(id)),
		CtPaths.legacy_timelapse_dir(id),
		CtPaths.canvas_dir(id)]
	for old in olds:
		if not DirAccess.dir_exists_absolute(old):
			continue
		var nums := {}
		for fn in DirAccess.get_files_at(old):
			var b := fn.get_basename().trim_prefix(PREFIX)
			if fn.get_extension().to_lower() in ["jpg", "und"] and b.is_valid_int():
				nums[int(b)] = fn
		var keys := nums.keys()
		keys.sort()
		if not keys.is_empty():
			_idx[id] = _scan(id)
			for k in keys:
				var bytes := FileAccess.get_file_as_bytes(old.path_join(nums[k]))
				if not bytes.is_empty():
					_append_raw(id, bytes)
			_idx.erase(id)
		_rm_dir(old)


static func count(id: String) -> int:
	if use_disk():
		return (_ix(id)["o"] as PackedInt64Array).size()
	return (_ram.get(id, []) as Array).size()


static func add(id: String, bytes: PackedByteArray) -> void:
	if use_disk():
		if count(id) >= DISK_MAX:
			_thin(id)
		_append_raw(id, bytes)
		return
	var a: Array = _ram.get(id, [])
	a.append(bytes)
	var tot := 0
	for x in a:
		tot += (x as PackedByteArray).size()
	if a.size() > RAM_MAX or tot > CtPerf.cache_bytes():
		var t: Array = []
		for i in a.size():
			if i % 2 == 0 or i == a.size() - 1:
				t.append(a[i])
		a = t
	_ram[id] = a


static func _thin(id: String) -> void:
	var n := count(id)
	var keep: Array = []
	for i in n:
		if i % 2 == 0 or i == n - 1:
			keep.append(frame(id, i))
	var path := CtPaths.hexdt_file(id)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(MAGIC.to_ascii_buffer())
	for b in keep:
		f.store_32((b as PackedByteArray).size())
		f.store_buffer(b)
	f.close()
	DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(tmp, path)
	_idx.erase(id)


static func frame(id: String, i: int) -> PackedByteArray:
	if use_disk():
		var ix := _ix(id)
		var o: PackedInt64Array = ix["o"]
		if i < 0 or i >= o.size():
			return PackedByteArray()
		var f := FileAccess.open(CtPaths.hexdt_file(id), FileAccess.READ)
		if f == null:
			return PackedByteArray()
		f.seek(o[i])
		var b := f.get_buffer(int((ix["l"] as PackedInt64Array)[i]))
		f.close()
		return b
	var a: Array = _ram.get(id, [])
	return a[i] if i >= 0 and i < a.size() else PackedByteArray()


static func clear(id: String) -> void:
	_ram.erase(id)
	_idx.erase(id)
	DirAccess.remove_absolute(CtPaths.hexdt_file(id))
	_rm_dir(CtPaths.canvas_dir(id))
	_rm_dir(CtPaths.legacy_timelapse_dir(id))
	DirAccess.remove_absolute(CtPaths.artwork_dir(id))


static func purge_ram() -> void:
	_ram.clear()
	_idx.clear()


static func clear_all() -> void:
	_ram.clear()
	_idx.clear()
	var root := CtPaths.root()
	for d in DirAccess.get_directories_at(root):
		if not d.begins_with(".") and d != "Export" and d != "Brush":
			_rm_dir(root.path_join(d).path_join("timelapse"))
			DirAccess.remove_absolute(root.path_join(d))
	_rm_dir(CtPaths.cache_dir().path_join("timelapse"))
	var cd := CtPaths.system_dir().path_join("Canvas")
	for fn in DirAccess.get_files_at(cd):
		if fn.get_extension() == "HexDT":
			DirAccess.remove_absolute(cd.path_join(fn))
	for d in DirAccess.get_directories_at(cd):
		_rm_dir(cd.path_join(d))


static func rename(old_id: String, new_id: String) -> void:
	if _ram.has(old_id):
		_ram[new_id] = _ram[old_id]
		_ram.erase(old_id)
	_ix(old_id)
	_idx.erase(old_id)
	_idx.erase(new_id)
	if FileAccess.file_exists(CtPaths.hexdt_file(old_id)):
		DirAccess.rename_absolute(CtPaths.hexdt_file(old_id), CtPaths.hexdt_file(new_id))
	if DirAccess.dir_exists_absolute(CtPaths.artwork_dir(old_id)):
		DirAccess.rename_absolute(CtPaths.artwork_dir(old_id), CtPaths.artwork_dir(new_id))


static func _rm_dir(p: String) -> void:
	if not DirAccess.dir_exists_absolute(p):
		return
	for d in DirAccess.get_directories_at(p):
		_rm_dir(p.path_join(d))
	for f in DirAccess.get_files_at(p):
		DirAccess.remove_absolute(p.path_join(f))
	DirAccess.remove_absolute(p)
