class_name CtPaths
extends RefCounted

static var _root := ""
static var _fallback := false
const ANDROID_ROOT := "/storage/emulated/0"


static func root() -> String:
	if _root != "":
		return _root
	var cands: Array[String] = []
	if OS.get_name() == "Android":
		cands.append("/storage/emulated/0/Documents/CreTsu")
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if docs != "":
		cands.append(docs.path_join("CreTsu"))
	cands.append(ProjectSettings.globalize_path("user://CreTsu"))
	for c in cands:
		if _writable(c):
			_root = c
			break
	_fallback = false
	if _root == "":
		_root = ProjectSettings.globalize_path("user://CreTsu")
		_fallback = OS.get_name() == "Android"
	ensure()
	return _root


static var asked_storage := false


static func has_all_files() -> bool:
	if OS.get_name() != "Android":
		return true
	for g in OS.get_granted_permissions():
		if str(g).ends_with("MANAGE_EXTERNAL_STORAGE"):
			return true
	return false


static func request_storage() -> void:
	if OS.get_name() != "Android":
		return
	var granted := OS.get_granted_permissions()
	var has_all := false
	for g in granted:
		if str(g).ends_with("MANAGE_EXTERNAL_STORAGE"):
			has_all = true
	if not has_all:
		OS.request_permission("android.permission.MANAGE_EXTERNAL_STORAGE")
	OS.request_permissions()


static func using_fallback() -> bool:
	root()
	return _fallback


static func reset() -> void:
	_root = ""
	_fallback = false


static func fallback_dir() -> String:
	return ProjectSettings.globalize_path("user://CreTsu")


static func copy_missing(from: String, to: String) -> void:
	var src := DirAccess.open(from)
	if src == null:
		return
	src.include_hidden = true
	DirAccess.make_dir_recursive_absolute(to)
	for f in src.get_files():
		var dst := to.path_join(f)
		if not FileAccess.file_exists(dst):
			DirAccess.copy_absolute(from.path_join(f), dst)
	for d in src.get_directories():
		copy_missing(from.path_join(d), to.path_join(d))


static func _writable(dir: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return false
	var probe := dir.path_join(".probe")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_8(1)
	f.close()
	DirAccess.remove_absolute(probe)
	return true


static func ensure() -> void:
	for d in [_root, export_dir(), system_dir(), signature_dir(), username_dir(), brushes_dir(), settings_dir(), palettes_dir(), cache_dir()]:
		DirAccess.make_dir_recursive_absolute(d)
	_migrate_brushes()


static func _migrate_brushes() -> void:
	var old := system_dir().path_join("Brushes")
	if not DirAccess.dir_exists_absolute(old):
		return
	for f in DirAccess.get_files_at(old):
		var dst := brushes_dir().path_join(f)
		if not FileAccess.file_exists(dst):
			DirAccess.rename_absolute(old.path_join(f), dst)
	DirAccess.remove_absolute(old)


static func system_dir() -> String:
	return root().path_join(".System")


static func export_dir() -> String:
	return root().path_join("Export")


static func signature_dir() -> String:
	return system_dir().path_join("Signature")


static func username_dir() -> String:
	return system_dir().path_join("UserName")


static func brushes_dir() -> String:
	return root().path_join("Brush")


static func cache_dir() -> String:
	return root().path_join(".Cache")


static func auto_export_dir() -> String:
	var p := String(CtSettings.g("export_auto_path")).strip_edges()
	var d := p if p != "" else export_dir()
	if d.begins_with("content://"):
		d = export_dir()
	DirAccess.make_dir_recursive_absolute(d)
	return d


static func settings_dir() -> String:
	return system_dir().path_join("Settings")


static func palettes_dir() -> String:
	return system_dir().path_join("Palettes")


static func settings_file() -> String:
	return settings_dir().path_join("settings.cfg")


static func signature_file() -> String:
	return signature_dir().path_join("signature.png")


static func username_file() -> String:
	return username_dir().path_join("username.txt")


static func artwork_dir(id: String) -> String:
	return root().path_join(safe(id))


static func canvas_dir(id: String) -> String:
	return system_dir().path_join("Canvas").path_join(safe(id))


static func hexdt_file(id: String) -> String:
	return system_dir().path_join("Canvas").path_join(safe(id) + ".HexDT")


static func timelapse_dir(id: String) -> String:
	return canvas_dir(id)


static func legacy_timelapse_dir(id: String) -> String:
	return artwork_dir(id).path_join("timelapse")


static func project_file(id: String) -> String:
	return root().path_join(id + ".retsu")


static func safe(s: String) -> String:
	var out := ""
	for ch in s:
		out += "_" if ch in "\\/:*?\"<>|" else ch
	out = out.strip_edges()
	return out if out != "" else "Karya"
