class_name CtComposer
extends SubViewport

var doc := Vector2i(1080, 1080)
var tracks: Array = []
var _base: TextureRect
var _items := {}
var _video := {}


func setup(size_px: Vector2i, doc_size: Vector2i, layers: Array) -> void:
	size = size_px
	doc = doc_size
	tracks = layers
	disable_3d = true
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.size = Vector2(size_px)
	add_child(bg)
	_base = TextureRect.new()
	_base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_base.size = Vector2(size_px)
	add_child(_base)


static func decode(data: PackedByteArray) -> Texture2D:
	var im := Image.new()
	var err := im.load_png_from_buffer(data) if data.size() > 4 and data[0] == 0x89 else im.load_jpg_from_buffer(data)
	return ImageTexture.create_from_image(im) if err == OK else null


static func value(tr: Dictionary, t: int, key: String) -> float:
	var def: float = {"x": 0.5, "y": 0.5, "scale": 0.5, "opacity": 1.0, "rot": 0.0}[key]
	var keys: Array = tr.get("keys", [])
	if keys.is_empty():
		return float(tr.get(key, def))
	if t <= int(keys[0]["t"]):
		return float(keys[0][key])
	for i in range(1, keys.size()):
		var b: Dictionary = keys[i]
		if t <= int(b["t"]):
			var a: Dictionary = keys[i - 1]
			var f := float(t - int(a["t"])) / maxf(1.0, float(int(b["t"]) - int(a["t"])))
			return lerpf(float(a[key]), float(b[key]), smoothstep(0.0, 1.0, f))
	return float(keys.back()[key])


func show_at(t: int, base: Texture2D) -> void:
	_base.texture = base
	for tr: Dictionary in tracks:
		var id := int(tr["id"])
		var on: bool = tr.get("visible", true) and t >= int(tr["start"]) and t < int(tr["start"]) + int(tr["len"])
		if not _items.has(id):
			_items[id] = _make(tr)
			add_child(_items[id])
		var n: Control = _items[id]
		n.visible = on
		if not on:
			continue
		_place(n, tr, t - int(tr["start"]))
	for i in tracks.size():
		var node: Control = _items[int(tracks[i]["id"])]
		move_child(node, 2 + i)


func _make(tr: Dictionary) -> Control:
	match String(tr["type"]):
		"text":
			var l := Label.new()
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			return l
		"rect", "circle":
			var p := Panel.new()
			return p
		_:
			var r := TextureRect.new()
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			return r


func _place(n: Control, tr: Dictionary, local: int) -> void:
	var w := float(size.x)
	var scale_v := value(tr, local, "scale")
	var center := Vector2(value(tr, local, "x") * size.x, value(tr, local, "y") * size.y)
	var col := Color.html(String(tr.get("color", "ffffffff")))
	var box := Vector2(w, w) * scale_v
	match String(tr["type"]):
		"text":
			var l := n as Label
			l.text = String(tr.get("text", ""))
			l.add_theme_font_size_override("font_size", maxi(4, int(w * scale_v * 0.2)))
			l.add_theme_color_override("font_color", col)
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6) if col.get_luminance() > 0.5 else Color(1, 1, 1, 0.6))
			l.add_theme_constant_override("outline_size", maxi(1, int(w * scale_v * 0.012)))
			box = l.get_combined_minimum_size()
		"rect", "circle":
			var sb := StyleBoxFlat.new()
			sb.bg_color = col
			sb.set_corner_radius_all(int(box.x / 2.0) if tr["type"] == "circle" else 0)
			sb.corner_detail = 24
			(n as Panel).add_theme_stylebox_override("panel", sb)
		_:
			var tex: Texture2D = null
			if tr["type"] == "video":
				var frames: Array = tr["frames"]
				var i := clampi(local, 0, frames.size() - 1)
				var key := "%d:%d" % [int(tr["id"]), i]
				if not _video.has(key):
					if _video.size() > 8:
						_video.clear()
					var fr: Variant = frames[i]
					_video[key] = decode(FileAccess.get_file_as_bytes(fr) if fr is String else fr)
				tex = _video[key]
			else:
				if not _video.has(int(tr["id"])):
					_video[int(tr["id"])] = decode(tr["data"])
				tex = _video[int(tr["id"])]
			(n as TextureRect).texture = tex
			if tex != null:
				box = Vector2(box.x, box.x * tex.get_height() / maxf(1.0, tex.get_width()))
	n.size = box
	n.position = center - box / 2.0
	n.pivot_offset = box / 2.0
	n.rotation_degrees = value(tr, local, "rot")
	var a := value(tr, local, "opacity")
	var fi := int(tr.get("fade_in", 0))
	var fo := int(tr.get("fade_out", 0))
	if fi > 0:
		a *= clampf(float(local) / fi, 0.0, 1.0)
	if fo > 0:
		a *= clampf(float(int(tr["len"]) - 1 - local) / fo, 0.0, 1.0)
	n.modulate.a = a
