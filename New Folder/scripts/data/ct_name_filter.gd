class_name CtNameFilter
extends RefCounted

const BLOCKED := ["polly", "pollyvelvet", "pollypentrikov"]
const BLOCKED_RU := ["полли", "поли", "полливельвет", "поливельвет", "поллипентриков", "полипентриков"]

const MSG := "Oh Cool Name, But in our system, we do not allow access to that name in my application, sorry 💔"
const MSG_RU := "It's not available sorry :D"


static func _norm(s: String) -> String:
	var out := s.to_lower()
	for ch in [" ", "\t", "\r", "\n", "_", "-", ".", ",", "'", "\"", "’", "\u00a0", "\u200b", "\ufeff"]:
		out = out.replace(ch, "")
	return out


static func _has_cyrillic(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x0400 and c <= 0x052F:
			return true
	return false


static func reason(name: String) -> String:
	if BLOCKED.has(_norm(name)):
		return MSG
	if _has_cyrillic(name):
		return MSG_RU
	return ""


static func is_banned(name: String) -> bool:
	var n := _norm(name)
	return BLOCKED.has(n) or BLOCKED_RU.has(n)


static func tampered() -> bool:
	if is_banned(String(CtSettings.g("user_name"))):
		return true
	for dir: String in [CtPaths.system_dir(), CtPaths.username_dir()]:
		var names: Array = Array(DirAccess.get_directories_at(dir))
		names.append_array(Array(DirAccess.get_files_at(dir)))
		for f: String in names:
			if is_banned(f) or is_banned(f.get_basename()):
				return true
	for f: String in DirAccess.get_files_at(CtPaths.username_dir()):
		if f.get_extension().to_lower() == "txt":
			if is_banned(FileAccess.get_file_as_string(CtPaths.username_dir().path_join(f))):
				return true
	return false


static func ask(host: Node, title: String, init: String, on_ok: Callable, error := "") -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = 260
	var le := LineEdit.new()
	le.text = init
	le.custom_minimum_size = Vector2(240, 44)
	le.add_theme_stylebox_override("normal", CtTheme.box(CtTheme.fg(0.1), 10))
	le.add_theme_stylebox_override("focus", CtTheme.box(CtTheme.fg(0.14), 10, CtTheme.ACCENT, 1))
	v.add_child(le)
	if error != "":
		v.add_child(CtDialog.label(error, 13, CtTheme.DANGER, false, true))
	CtDialog.custom(host, title, v, "Simpan", func():
		var nm := le.text.strip_edges()
		var why := reason(nm)
		if why != "":
			CtNameFilter.ask(host, title, nm, on_ok, why)
		else:
			on_ok.call(nm))
	le.grab_focus.call_deferred()
	le.select_all.call_deferred()
