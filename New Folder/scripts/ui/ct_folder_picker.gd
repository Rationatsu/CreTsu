class_name CtFolderPicker
extends RefCounted


static func _start_dir(start: String) -> String:
	if OS.get_name() == "Android":
		return start if start != "" else CtPaths.ANDROID_ROOT
	if start != "" and DirAccess.dir_exists_absolute(start):
		return start
	var r := CtPaths.root()
	if DirAccess.dir_exists_absolute(r):
		return r
	return CtPaths.ANDROID_ROOT if OS.get_name() == "Android" else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)


static func _parent_of(dir: String) -> String:
	var d := dir.simplify_path()
	if d.length() > 1 and d.ends_with("/"):
		d = d.left(d.length() - 1)
	if OS.get_name() == "Android" and d == CtPaths.ANDROID_ROOT:
		return ""
	var p := d.get_base_dir()
	if p == d or d == "/" or (p.length() <= 2 and p.ends_with(":")):
		return ""
	return p


static func open(host: Node, start: String, on_pick: Callable, on_cancel := Callable(), title := "Pilih folder") -> void:
	if OS.get_name() == "Android":
		if not CtPaths.has_all_files() and not CtPaths.asked_storage:
			CtPaths.asked_storage = true
			CtPaths.request_storage()
		_open_builtin(host, start, on_pick, on_cancel, title)
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		_open_builtin(host, start, on_pick, on_cancel, title)
		return
	var fd := FileDialog.new()
	fd.use_native_dialog = true
	fd.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.title = title
	var sd := _start_dir(start)
	if sd != "" and OS.get_name() != "Android":
		fd.current_dir = sd
	var st := {"done": false}
	fd.dir_selected.connect(func(d: String):
		st["done"] = true
		on_pick.call(d)
		fd.queue_free())
	fd.canceled.connect(func():
		if not st["done"] and on_cancel.is_valid():
			on_cancel.call()
		fd.queue_free())
	host.add_child(fd)
	fd.popup_centered_ratio(0.8)


static func _open_builtin(host: Node, start: String, on_pick: Callable, on_cancel := Callable(), title := "Pilih folder") -> void:
	var vp := host.get_viewport().get_visible_rect().size
	var w := minf(520.0, vp.x - 24.0)
	var h := minf(540.0, vp.y - 24.0)
	var d := CtDialog.shell(host, CtTheme.box(CtDialog.CARD, 16), w)
	var card: PanelContainer = d["card"]
	card.custom_minimum_size = Vector2(w, h)
	var box: VBoxContainer = d["box"]
	var st := {"dir": _start_dir(start)}
	var top := VBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.add_child(CtDialog.label(title, 17, CtTheme.TXT, true))
	var path_lb := CtDialog.label("", 12, CtTheme.fg(0.6), false, false)
	path_lb.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	top.add_child(path_lb)
	box.add_child(CtDialog._pad(top, 16, 16, 16, 6))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	CtUi.scroller(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := CtDialog._pad(list, 12, 0, 12, 8)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pad)
	box.add_child(sc)
	var render := [Callable()]
	render[0] = func():
		var dir: String = st["dir"]
		path_lb.text = dir
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
		var g := CtUi.group(list)
		CtUi.button_row(g, "+  Folder baru", false, func():
			CtDialog.text_input(host, "Nama folder baru", "", func(nm: String):
				var n := CtPaths.safe(nm)
				var np := dir.path_join(n)
				if DirAccess.make_dir_recursive_absolute(np) == OK or DirAccess.dir_exists_absolute(np):
					st["dir"] = np
				(render[0] as Callable).call()))
		var up := _parent_of(dir)
		if up != "":
			CtUi.button_row(g, "‹  Folder atas", false, func():
				st["dir"] = up
				(render[0] as Callable).call())
		var names: Array = CtMusic.ls(dir)[1]
		names.sort_custom(func(a, b): return String(a).naturalnocasecmp_to(String(b)) < 0)
		for n in names:
			var nm := String(n)
			if nm.begins_with("."):
				continue
			var p := dir.path_join(nm)
			CtUi.button_row(g, nm, false, func():
				st["dir"] = p
				(render[0] as Callable).call())
		if names.is_empty():
			CtUi.info_row(g, "Tidak ada subfolder", "")
	(render[0] as Callable).call()
	var cancel_cb := func():
		if on_cancel.is_valid():
			on_cancel.call()
	CtDialog.buttons(d, [["Batal", cancel_cb], ["Pilih folder ini", func(): on_pick.call(String(st["dir"])), "bold"]])
