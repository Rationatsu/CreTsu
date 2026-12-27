extends RefCounted

const IMG := ["png", "jpg", "jpeg", "webp"]
const ALL := ["png", "jpg", "jpeg", "webp", "gif", "mp4", "mov", "webm", "mkv"]
const PAGE := 30


static func _scan(dir: String, exts: Array, out: Array, depth := 0) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension().to_lower() in exts:
			var p := dir.path_join(f)
			out.append([FileAccess.get_modified_time(p), p])
	if depth < 3:
		for s in d.get_directories():
			if not s.begins_with("."):
				_scan(dir.path_join(s), exts, out, depth + 1)


static func open(host: Node, exts: Array, cb: Callable, other: Callable) -> void:
	var files: Array = []
	for kind in [OS.SYSTEM_DIR_DCIM, OS.SYSTEM_DIR_PICTURES, OS.SYSTEM_DIR_MOVIES, OS.SYSTEM_DIR_DOWNLOADS]:
		_scan(OS.get_system_dir(kind), exts, files)
	files.sort_custom(func(a, b): return a[0] > b[0])
	var layer := CanvasLayer.new()
	layer.layer = 100
	host.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color("#1b2229")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var v := VBoxContainer.new()
	var page := CtDialog._pad(v, 8, 6, 8, 6)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(page)
	var top := HBoxContainer.new()
	v.add_child(top)
	var x := Button.new()
	x.text = "←  Galeri"
	x.flat = true
	x.pressed.connect(layer.queue_free)
	top.add_child(x)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var o := Button.new()
	o.text = "File lain..."
	o.pressed.connect(func():
		layer.queue_free()
		other.call())
	top.add_child(o)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var grid := GridContainer.new()
	grid.columns = maxi(3, int(host.get_viewport().get_visible_rect().size.x / 130.0))
	list.add_child(grid)
	var more := Button.new()
	more.text = "Muat lagi" if not files.is_empty() else "Tidak ada media. Cek izin penyimpanan."
	list.add_child(more)
	var st := {"n": 0, "queue": [], "busy": false}
	var load_page := func():
		for i in range(st["n"], mini(st["n"] + PAGE, files.size())):
			var p: String = files[i][1]
			var b := Button.new()
			b.custom_minimum_size = Vector2(122, 92)
			b.expand_icon = true
			b.clip_text = true
			if not p.get_extension().to_lower() in IMG:
				b.text = p.get_file()
			b.pressed.connect(func():
				layer.queue_free()
				cb.call(p))
			grid.add_child(b)
			if b.text == "":
				st["queue"].append([b, p])
		st["n"] = mini(st["n"] + PAGE, files.size())
		more.visible = st["n"] < files.size() or files.is_empty()
		if st["busy"]:
			return
		st["busy"] = true
		while not st["queue"].is_empty() and is_instance_valid(layer):
			var job: Array = st["queue"].pop_front()
			var box := {}
			var path: String = job[1]
			var task := WorkerThreadPool.add_task(func():
				var im := Image.load_from_file(path)
				if im != null and not im.is_empty():
					var k := 160.0 / maxi(im.get_width(), im.get_height())
					im.resize(maxi(1, int(im.get_width() * k)), maxi(1, int(im.get_height() * k)))
					box["im"] = im)
			while not WorkerThreadPool.is_task_completed(task):
				await Engine.get_main_loop().process_frame
			WorkerThreadPool.wait_for_task_completion(task)
			if is_instance_valid(job[0]) and box.has("im"):
				job[0].icon = ImageTexture.create_from_image(box["im"])
		st["busy"] = false
	more.pressed.connect(load_page)
	load_page.call()
