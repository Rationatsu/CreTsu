class_name CtBrushes
extends RefCounted

const DIR := "res://assets/brushes/"
const CREATION := "Creation"
static var _list: Array = []
static var _custom: Array = []
static var _custom_loaded := false
static var _thumbs := {}

const EXTRA := {
	"fx": true, "outline": false, "outline_w": 0.15,
	"st_thick": 1.0, "en_thick": 1.0, "st_op": 1.0, "en_op": 1.0, "st_dur": 1.0, "en_dur": 1.0,
	"force_fade": false, "cff": false, "cff_start": 0.4, "cff_end": 0.4,
	"blur_deg": 0.0, "st_blur": 0.0, "mid_blur": 0.0, "en_blur": 0.0, "j_blur": 0.0,
	"pat_op": 1.0, "op_sat": true, "dec_op": false, "init_angle": 0.0, "aspect": 0.0, "aa": true, "dot": 0.0,
	"add_op": false, "const_op": true, "sp_lt3": true, "max_sp30": true,
	"j_pos": 0.0, "j_pos_v": false, "j_spacing": 0.0, "j_angle": 0.0, "j_hue": 0.0, "j_sat": 0.0, "j_bright": 0.0, "j_cpp": false,
	"abs_ps": false, "ps": 0.05, "pdens": 5, "pdev": 0.0, "ang_center": false, "j_thick_pp": false,
	"pc_size": 1.0, "pc_op": 1.0, "vec_layer": false, "no_pred": false}


static func _builtin() -> Array:
	if not _list.is_empty():
		return _list
	var f := FileAccess.open(DIR + "brushes.json", FileAccess.READ)
	if f == null:
		return _list
	var arr = JSON.parse_string(f.get_as_text())
	if arr is Array:
		_list = arr
	return _list


static func custom() -> Array:
	if not _custom_loaded:
		reload_custom()
	return _custom


static func reload_custom() -> void:
	_custom_loaded = true
	_custom = []
	var d := DirAccess.open(CtPaths.brushes_dir())
	if d == null:
		return
	for fn in d.get_files():
		if fn.get_extension().to_lower() != "json":
			continue
		var f := FileAccess.open(CtPaths.brushes_dir().path_join(fn), FileAccess.READ)
		if f == null:
			continue
		var v = JSON.parse_string(f.get_as_text())
		if v is Dictionary:
			var b: Dictionary = v
			b["set"] = CREATION
			b["custom"] = true
			_custom.append(b)
	_custom.sort_custom(func(a, b): return String(a["name"]) < String(b["name"]))


static func list() -> Array:
	return (_builtin() + custom()).filter(func(b): return not locked(b))


static func sets() -> Array:
	var s: Array = []
	for b in list():
		if not s.has(b["set"]):
			s.append(b["set"])
	if s.has("Primary"):
		s.erase("Primary")
		s.push_front("Primary")
	return s


static func locked(b: Dictionary) -> bool:
	return bool(b.get("lock", false)) and not CtTrial.allowed()


static func in_set(set_name: String) -> Array:
	return list().filter(func(b): return b["set"] == set_name)


static func thumb(b: Dictionary) -> Texture2D:
	var id: String = b["id"]
	if not _thumbs.has(id):
		_thumbs[id] = preview(b, 260, 60)
	return _thumbs[id]


static func by_id(id: String) -> Dictionary:
	for b in list():
		if b["id"] == id:
			if locked(b):
				return {}
			if not b.has("shape"):
				b["shape"] = _load_shape(b)
			return b
	return {}


static func _load_shape(b: Dictionary) -> Array:
	var frames: Array = []
	if b.get("custom", false):
		if bool(b.get("round", false)):
			return frames
		var png := String(b.get("shape_png", ""))
		if png != "":
			var im := Image.load_from_file(CtPaths.brushes_dir().path_join(png))
			if im != null and not im.is_empty():
				im.convert(Image.FORMAT_RGBA8)
				var nf := int(b.get("frames", 1))
				if nf > 1 and im.get_width() == im.get_height() * nf:
					var fh := im.get_height()
					for k in nf:
						frames.append(im.get_region(Rect2i(k * fh, 0, fh, fh)))
					return frames
				frames.append(im)
				return frames
		var base := String(b.get("base", ""))
		if base != "":
			for bb in _builtin():
				if bb["id"] == base:
					return _load_shape(bb)
		return frames
	var n := int(b["frames"])
	if n > 0:
		var sheet := (load(DIR + "%s/shape.png" % b["id"]) as Texture2D).get_image()
		sheet.convert(Image.FORMAT_RGBA8)
		var h := sheet.get_height()
		for k in n:
			frames.append(sheet.get_region(Rect2i(k * h, 0, h, h)))
	return frames


static func new_from(base: Dictionary) -> Dictionary:
	var d := {
		"id": "c%d%03d" % [int(Time.get_unix_time_from_system()), randi() % 1000],
		"name": "Kuas baru", "frames": 0, "spacing": 0.1, "p_size": 0.5, "p_opacity": 0.3, "smooth": 0.0,
		"follow": false, "hardness": 0.7, "flow": 1.0, "j_size": 0.0, "j_op": 0.0, "scatter": 0.0,
		"min_px": 1, "max_px": 200, "paint_size": 0.15, "paint_op": 1.0, "base": "", "round": true}
	for k in EXTRA:
		d[k] = EXTRA[k]
	if not base.is_empty():
		for k in ["frames", "spacing", "p_size", "p_opacity", "smooth", "follow", "hardness", "flow", "j_size", "j_op", "scatter", "min_px", "max_px", "paint_size", "paint_op"] + EXTRA.keys():
			if base.has(k) and k != "fx":
				d[k] = base[k]
		d["name"] = String(base["name"]) + " Kustom"
		d["base"] = base["id"] if not base.get("custom", false) else String(base.get("base", ""))
		d["shape_png"] = base.get("shape_png", "")
		d["round"] = bool(base.get("round", false)) if base.get("custom", false) else int(base["frames"]) == 0
	return d


const MARK := "By CreTsu App - It's Not Procreate!"
static var _seq := 0


static func new_id() -> String:
	_seq += 1
	return "c%d%03d%d" % [int(Time.get_unix_time_from_system()), randi() % 1000, _seq]


static func export_text(b: Dictionary) -> String:
	var src := by_id(String(b["id"]))
	if src.is_empty():
		src = b
	var d := src.duplicate()
	var frames: Array = d.get("shape", [])
	for k in ["shape", "set", "custom", "shape_png", "id", "ibis_raw"]:
		d.erase(k)
	if frames.is_empty():
		d["round"] = true
		d["frames"] = 0
	else:
		var h: int = (frames[0] as Image).get_height()
		var sheet := Image.create(h * frames.size(), h, false, Image.FORMAT_RGBA8)
		for i in frames.size():
			sheet.blit_rect(frames[i], Rect2i(0, 0, h, h), Vector2i(i * h, 0))
		d["frames"] = frames.size()
		d["round"] = false
		d["shape_b64"] = Marshalls.raw_to_base64(sheet.save_png_to_buffer())
	return MARK + "\n" + JSON.stringify(d, "\t")


static func export_file(b: Dictionary) -> String:
	var bytes := export_text(b).to_utf8_buffer()
	return CtIO.write_export(bytes, String(b["name"]), "brush")


static func import_text(txt: String) -> Dictionary:
	var i := txt.find("{")
	if i < 0:
		return {"count": 0, "error": "Format .brush tidak dikenali."}
	var v = JSON.parse_string(txt.substr(i))
	if not (v is Dictionary) or not (v as Dictionary).has("name"):
		return {"count": 0, "error": "Isi file .brush rusak."}
	var d := new_from({})
	for k in (v as Dictionary):
		d[k] = v[k]
	d["id"] = new_id()
	d["base"] = ""
	d.erase("set")
	d.erase("custom")
	d.erase("shape")
	var b64 := String(d.get("shape_b64", ""))
	d.erase("shape_b64")
	if b64 != "":
		var im := Image.new()
		if im.load_png_from_buffer(Marshalls.base64_to_raw(b64)) == OK:
			CtPaths.ensure()
			var fn := "%s.png" % d["id"]
			im.save_png(CtPaths.brushes_dir().path_join(fn))
			d["shape_png"] = fn
			d["round"] = false
		else:
			d["round"] = true
	else:
		d["round"] = true
	save_custom(d)
	return {"count": 1, "error": ""}


static func save_custom(b: Dictionary) -> void:
	CtPaths.ensure()
	var d := b.duplicate()
	for k in ["shape", "set", "custom"]:
		d.erase(k)
	var f := FileAccess.open(CtPaths.brushes_dir().path_join("%s.json" % d["id"]), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()
	_thumbs.erase(d["id"])
	reload_custom()


static func delete_custom(id: String) -> void:
	for ext in ["json", "png"]:
		var p := CtPaths.brushes_dir().path_join("%s.%s" % [id, ext])
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	_thumbs.erase(id)
	reload_custom()


static func import_shape(id: String, path: String) -> String:
	var im := Image.load_from_file(path)
	if im == null or im.is_empty():
		return ""
	im.convert(Image.FORMAT_RGBA8)
	var d := im.get_data()
	var has_alpha := false
	for i in range(3, d.size(), 4):
		if d[i] < 250:
			has_alpha = true
			break
	var lum_sum := 0.0
	if not has_alpha:
		for i in range(0, d.size(), 4):
			lum_sum += maxi(d[i], maxi(d[i + 1], d[i + 2]))
	var dark_bg := not has_alpha and lum_sum / maxf(1.0, d.size() / 4.0) < 110.0
	for i in range(0, d.size(), 4):
		if not has_alpha:
			var lv := maxi(d[i], maxi(d[i + 1], d[i + 2]))
			d[i + 3] = lv if dark_bg else 255 - lv
		d[i] = 255
		d[i + 1] = 255
		d[i + 2] = 255
	im = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)
	var m := maxi(im.get_width(), im.get_height())
	var sq := Image.create(m, m, false, Image.FORMAT_RGBA8)
	sq.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i((m - im.get_width()) / 2, (m - im.get_height()) / 2))
	sq.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	CtPaths.ensure()
	var fn := "%s.png" % id
	sq.save_png(CtPaths.brushes_dir().path_join(fn))
	return fn


static var _grain_px := {}


static func _grain_data(name: String) -> Dictionary:
	if _grain_px.has(name):
		return _grain_px[name]
	var out := {}
	var tex := load("res://assets/brushes/grains/%s.png" % name) as Texture2D
	if tex != null:
		var im := tex.get_image()
		im.convert(Image.FORMAT_L8)
		im.resize(512, 512, Image.INTERPOLATE_BILINEAR)
		im.convert(Image.FORMAT_RGBA8)
		out = {"w": 512, "h": 512, "d": im.get_data()}
	_grain_px[name] = out
	return out


static func preview(b: Dictionary, w := 300, h := 88) -> ImageTexture:
	var shape: Array = b["shape"] if b.has("shape") else _load_shape(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ol := bool(b.get("outline", false))
	var real_d := lerpf(float(b.get("min_px", 1)), float(b.get("max_px", 200)), clampf(float(b.get("paint_size", 0.15)), 0.0, 1.0))
	var base_d := clampf(lerpf(4.0, h * 0.8, clampf(float(b.get("paint_size", 0.15)), 0.0, 1.0)), 4.0, h * 0.8)
	var k := base_d / maxf(1.0, real_d)
	var hb := float(b.get("hardness", 0.7))
	if hb < 0.0:
		hb = 0.7
	hb *= 1.0 - clampf(float(b.get("blur_deg", 0.0)), 0.0, 1.0) * 0.9
	var sp := maxf(1.0, base_d * float(b.get("spacing", 0.1)))
	var ps := clampf(float(b.get("p_size", 0.5)), 0.0, 1.0)
	var po := clampf(float(b.get("p_opacity", 0.3)), 0.0, 1.0)
	var op0 := clampf(float(b.get("paint_op", 1.0)), 0.0, 1.0) * float(b.get("flow", 1.0)) * float(b.get("pat_op", 1.0))
	var js := float(b.get("j_size", 0.0))
	var jo := float(b.get("j_op", 0.0))
	var sc := float(b.get("scatter", 0.0))
	var jp := float(b.get("j_pos", 0.0))
	var st_t := float(b.get("st_thick", 1.0))
	var st_o := float(b.get("st_op", 1.0))
	var fl := maxf(4.0, float(b.get("st_dur", 1.0)) * base_d * 6.0)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_b := Image.create(w, h, false, Image.FORMAT_RGBA8) if ol else null
	var cache := {}
	var x0 := w * 0.07
	var x := x0
	var guard := 0
	while x < w * 0.93 and guard < 1200:
		guard += 1
		var t := (x - x0) / (w * 0.86)
		var p := sin(t * PI)
		var fade := clampf((x - x0) / fl, 0.0, 1.0)
		var dd := base_d * lerpf(1.0 - ps * 0.8, 1.0, p) * (1.0 - js * rng.randf()) * lerpf(st_t, 1.0, fade)
		var op := lerpf(1.0 - po * 0.7, 1.0, p) * op0 * (1.0 - jo * rng.randf()) * lerpf(st_o, 1.0, fade)
		var d := maxi(2, int(dd))
		var oq := snappedf(clampf(op, 0.0, 1.0), 0.05)
		var rot := deg_to_rad(float(b.get("init_angle", 0.0)))
		var asp := float(b.get("aspect", 0.0))
		var fi := 0
		if not shape.is_empty():
			var tang := atan2(cos(t * TAU) * TAU * h * 0.22, w * 0.86)
			if shape.size() > 1:
				fi = int(round(wrapf(tang, 0.0, TAU) / TAU * shape.size())) % shape.size()
			elif bool(b.get("follow", false)):
				rot += tang
			var ja := float(b.get("j_angle", 0.0))
			if ja > 0.0:
				rot += rng.randf() * ja * TAU
			rot = snappedf(rot, PI / 12.0)
		else:
			rot = 0.0
			asp = 0.0
		var key := "%d|%.2f|%.2f|%.2f|%d" % [d, oq, rot, asp, fi]
		if not cache.has(key):
			cache[key] = _ink_stamp(shape, d, oq, hb, rot, asp, fi)
		var y := h * 0.5 + sin(t * TAU) * h * 0.22 + (rng.randf() - 0.5) * sc * base_d + (rng.randf() - 0.5) * jp * base_d
		var pos := Vector2i(int(x - d * 0.5), int(y - d * 0.5))
		var st: Image = cache[key]
		img.blend_rect(st, Rect2i(Vector2i.ZERO, st.get_size()), pos)
		if ol:
			var tr := maxf(1.5, d * float(b.get("outline_w", 0.15)))
			var di := maxi(2, int(d - 2.0 * tr))
			if d - 2.0 * tr >= 2.0:
				var kb := "b%d|%.2f" % [di, oq]
				if not cache.has(kb):
					cache[kb] = _ink_stamp([], di, 1.0, 0.98)
				var sb: Image = cache[kb]
				img_b.blend_rect(sb, Rect2i(Vector2i.ZERO, sb.get_size()), pos + Vector2i((d - di) / 2, (d - di) / 2))
		x += sp
	var data := img.get_data()
	if ol:
		var bd := img_b.get_data()
		for i in w * h:
			data[i * 4 + 3] = int(data[i * 4 + 3] * (255 - bd[i * 4 + 3]) / 255.0)
	var gname := String(b.get("grain", ""))
	if gname != "":
		var g := _grain_data(gname)
		if not g.is_empty():
			var gd: PackedByteArray = g["d"]
			var gw: int = g["w"]
			var gh: int = g["h"]
			var tp := float(clampi(int(512.0 * float(b.get("grain_scale", 1.0))), 16, 2048))
			var depth := float(b.get("grain_depth", 1.0))
			var br := float(b.get("grain_bright", 0.0))
			var ct := 1.0 + float(b.get("grain_contrast", 0.0)) * 2.0
			var inv := bool(b.get("grain_inv", false))
			var inv_k := 1.0 / k
			var offs := [0.25, 0.75]
			for yy in h:
				for xx in w:
					var o := (yy * w + xx) * 4 + 3
					if data[o] == 0:
						continue
					var acc := 0.0
					for oy in offs:
						var gy := int(fposmod((yy + oy) * inv_k / tp, 1.0) * gh)
						for ox in offs:
							var gx := int(fposmod((xx + ox) * inv_k / tp, 1.0) * gw)
							var v := gd[(gy * gw + gx) * 4] / 255.0
							if inv:
								v = 1.0 - v
							acc += lerpf(1.0, clampf((v - 0.5) * ct + 0.5 + br, 0.0, 1.0), depth)
					data[o] = int(data[o] * acc * 0.25)
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data))


static func _ink_stamp(shape: Array, d: int, op: float, hard: float, rot := 0.0, asp := 0.0, fi := 0) -> Image:
	var out := PackedByteArray()
	out.resize(d * d * 4)
	if shape.is_empty():
		var r := d * 0.5
		for yy in d:
			for xx in d:
				var t := Vector2(xx + 0.5, yy + 0.5).distance_to(Vector2(r, r)) / r
				var hh := clampf(hard, 0.0, 0.98)
				var a := 0.0 if t >= 1.0 else (1.0 if t <= hh else (1.0 - t) / (1.0 - hh))
				var o := (yy * d + xx) * 4
				out[o] = 255
				out[o + 1] = 255
				out[o + 2] = 255
				out[o + 3] = int(clampf(a * op, 0.0, 1.0) * 255.0)
	else:
		var src: Image
		if (absf(rot) > 0.01 or absf(asp) > 0.01) and d <= 256:
			src = xform(shape[fi % shape.size()] as Image, d, rot, asp)
		else:
			src = (shape[fi % shape.size()] as Image).duplicate() as Image
			src.resize(d, d, Image.INTERPOLATE_BILINEAR)
		var sd := src.get_data()
		for i in d * d:
			var o := i * 4
			out[o] = 255
			out[o + 1] = 255
			out[o + 2] = 255
			out[o + 3] = int(sd[o + 3] * op)
	return Image.create_from_data(d, d, false, Image.FORMAT_RGBA8, out)


static func xform(src: Image, d: int, ang: float, asp: float) -> Image:
	var s := src.duplicate() as Image
	s.convert(Image.FORMAT_RGBA8)
	s.resize(d, d, Image.INTERPOLATE_BILINEAR)
	if absf(ang) < 0.01 and absf(asp) < 0.01:
		return s
	var sd := s.get_data()
	var od := PackedByteArray()
	od.resize(d * d * 4)
	od.fill(255)
	var c := (d - 1) * 0.5
	var ca := cos(ang)
	var sa := sin(ang)
	var kx := maxf(0.15, 1.0 - maxf(asp, 0.0))
	var ky := maxf(0.15, 1.0 + minf(asp, 0.0))
	for y in d:
		for x in d:
			var dx := x - c
			var dy := y - c
			var u := int(round((ca * dx + sa * dy) / kx + c))
			var v := int(round((-sa * dx + ca * dy) / ky + c))
			var a := 0
			if u >= 0 and v >= 0 and u < d and v < d:
				a = sd[(v * d + u) * 4 + 3]
			od[(y * d + x) * 4 + 3] = a
	return Image.create_from_data(d, d, false, Image.FORMAT_RGBA8, od)
