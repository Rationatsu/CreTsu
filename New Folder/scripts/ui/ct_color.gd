class_name CtColorPanel
extends VBoxContainer

signal color_changed(c: Color)

const HSV_GLSL := """
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
"""
static var DISC_SHADER := "shader_type canvas_item;\nuniform float hue = 0.0;\n" + HSV_GLSL + """
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = 0.012;
	vec4 col = vec4(0.0);
	if (r >= 0.80 && r <= 1.0) {
		float hh = fract(atan(-p.y, p.x) / 6.2831853);
		col = vec4(hsv2rgb(vec3(hh, 1.0, 1.0)), smoothstep(1.0, 1.0 - aa, r) * smoothstep(0.80, 0.80 + aa, r));
	} else if (r < 0.70) {
		vec2 q = p / 0.70;
		col = vec4(hsv2rgb(vec3(hue, q.x * 0.5 + 0.5, 0.5 - q.y * 0.5)), smoothstep(0.70, 0.70 - aa, r));
	}
	COLOR = col;
}
"""
static var SQUARE_SHADER := "shader_type canvas_item;\nuniform float hue = 0.0;\n" + HSV_GLSL + """
void fragment() {
	COLOR = vec4(hsv2rgb(vec3(hue, UV.x, 1.0 - UV.y)), 1.0);
}
"""
const BASICS := [
	"ffffff", "e1e1e1", "c6c6c6", "a5a5a5", "878787", "6c6c6c", "4f4f4f", "353535", "202020", "1c1c1c",
	"d9283e", "f46036", "f5b800", "7db317", "1b9a8a", "2c85ad", "2d4a9a", "6b3fa0", "c23a7f", "7a4b2a",
	"f2a5b0", "f8bb9e", "f8e08c", "c8e3a0", "9cd9d0", "a6cde2", "a3b2dc", "c5acdd", "e6a6c8", "c9a88d"]
const HARMONY := {
	"Komplementer": [0.5], "Split": [0.4167, 0.5833], "Analog": [-0.0833, 0.0833],
	"Triadik": [0.3333, 0.6667], "Tetradik": [0.25, 0.5, 0.75]}

var h := 0.08
var s := 0.0
var v := 0.0
var tab := 0
var disc_px := 300.0
var harmony_mode := "Komplementer"
var _content: VBoxContainer
var _hist_box: VBoxContainer
var _disc
var _square
var _sliders := {}
var _hex: LineEdit
var _hist_row: HBoxContainer
var _shader_cache := {}


class GradSlider extends Control:
	signal changed(val: float)
	signal released
	var value := 0.0
	var colors_fn: Callable
	var _drag := false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 30)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var x0 := 12.0
		var x1 := size.x - 12.0
		var cy := size.y * 0.5
		var n := 16
		for i in n:
			var t0 := float(i) / n
			var t1 := float(i + 1) / n
			var c0: Color = colors_fn.call(t0)
			var c1: Color = colors_fn.call(t1)
			var xa := lerpf(x0, x1, t0)
			var xb := lerpf(x0, x1, t1) + 0.5
			draw_polygon(PackedVector2Array([Vector2(xa, cy - 4), Vector2(xb, cy - 4), Vector2(xb, cy + 4), Vector2(xa, cy + 4)]),
				PackedColorArray([c0, c1, c1, c0]))
		var kx := lerpf(x0, x1, clampf(value, 0.0, 1.0))
		draw_circle(Vector2(kx, cy), 11.0, Color(0, 0, 0, 0.35))
		draw_circle(Vector2(kx, cy), 10.0, Color.WHITE)
		draw_circle(Vector2(kx, cy), 7.0, colors_fn.call(clampf(value, 0.0, 1.0)))

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if _drag:
				_set_from(mb.position.x)
			else:
				released.emit()
		var mm := e as InputEventMouseMotion
		if mm != null and _drag:
			_set_from(mm.position.x)

	func _set_from(x: float) -> void:
		value = clampf((x - 12.0) / maxf(1.0, size.x - 24.0), 0.0, 1.0)
		queue_redraw()
		changed.emit(value)


class Disc extends Control:
	signal changed(h: float, s: float, v: float)
	signal released
	var h := 0.0
	var s := 0.0
	var v := 0.0
	var harmony: Array = []
	var _mode := 0
	var _rect: ColorRect
	var _mat: ShaderMaterial

	func _init(shader_code: String) -> void:
		custom_minimum_size = Vector2(300, 300)
		_rect = ColorRect.new()
		_rect.show_behind_parent = true
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sh := Shader.new()
		sh.code = shader_code
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_rect.material = _mat
		add_child(_rect)

	func set_hsv(nh: float, ns: float, nv: float) -> void:
		h = nh
		s = ns
		v = nv
		_mat.set_shader_parameter("hue", h)
		queue_redraw()

	func _ring_pos(hh: float, rr := 0.9) -> Vector2:
		var c := size * 0.5
		var R := minf(size.x, size.y) * 0.5
		var a := hh * TAU
		return c + Vector2(cos(a), -sin(a)) * R * rr

	func _draw() -> void:
		var c := size * 0.5
		var R := minf(size.x, size.y) * 0.5
		var kp := _ring_pos(h)
		draw_circle(kp, 15.0, Color.WHITE)
		draw_circle(kp, 12.0, Color.from_hsv(h, 1.0, 1.0))
		for off in harmony:
			var hp := _ring_pos(fposmod(h + float(off), 1.0))
			draw_circle(hp, 9.0, Color.WHITE)
			draw_circle(hp, 6.5, Color.from_hsv(fposmod(h + float(off), 1.0), 1.0, 1.0))
		var sp := c + Vector2((s * 2.0 - 1.0), (1.0 - 2.0 * v)) * R * 0.70
		draw_circle(sp, 13.0, Color.WHITE)
		draw_circle(sp, 10.5, Color.from_hsv(h, s, v))
		draw_arc(sp, 13.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 1.5)

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var R := minf(size.x, size.y) * 0.5
				var rn := (mb.position - size * 0.5).length() / R
				_mode = 1 if rn >= 0.76 else 2
				_apply(mb.position)
			else:
				_mode = 0
				released.emit()
		var mm := e as InputEventMouseMotion
		if mm != null and _mode != 0:
			_apply(mm.position)

	func _apply(p: Vector2) -> void:
		var c := size * 0.5
		var R := minf(size.x, size.y) * 0.5
		var d := p - c
		if _mode == 1:
			h = fposmod(atan2(-d.y, d.x) / TAU, 1.0)
		else:
			var q := d / (R * 0.70)
			if q.length() > 1.0:
				q = q.normalized()
			s = clampf(q.x * 0.5 + 0.5, 0.0, 1.0)
			v = clampf(0.5 - q.y * 0.5, 0.0, 1.0)
		_mat.set_shader_parameter("hue", h)
		queue_redraw()
		changed.emit(h, s, v)


class Square extends Control:
	signal changed(s: float, v: float)
	signal released
	var h := 0.0
	var s := 0.0
	var v := 0.0
	var _drag := false
	var _mat: ShaderMaterial

	func _init(shader_code: String) -> void:
		custom_minimum_size = Vector2(300, 220)
		var r := ColorRect.new()
		r.show_behind_parent = true
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sh := Shader.new()
		sh.code = shader_code
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		r.material = _mat
		add_child(r)

	func set_hsv(nh: float, ns: float, nv: float) -> void:
		h = nh
		s = ns
		v = nv
		_mat.set_shader_parameter("hue", h)
		queue_redraw()

	func _draw() -> void:
		var p := Vector2(s * size.x, (1.0 - v) * size.y)
		draw_circle(p, 13.0, Color.WHITE)
		draw_circle(p, 10.5, Color.from_hsv(h, s, v))
		draw_arc(p, 13.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 1.5)

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if _drag:
				_apply(mb.position)
			else:
				released.emit()
		var mm := e as InputEventMouseMotion
		if mm != null and _drag:
			_apply(mm.position)

	func _apply(p: Vector2) -> void:
		s = clampf(p.x / maxf(1.0, size.x), 0.0, 1.0)
		v = clampf(1.0 - p.y / maxf(1.0, size.y), 0.0, 1.0)
		queue_redraw()
		changed.emit(s, v)


func _init() -> void:
	custom_minimum_size.x = 330
	add_theme_constant_override("separation", 8)


func setup(c: Color) -> void:
	h = c.h
	s = c.s
	v = c.v
	for ch in get_children():
		ch.queue_free()
	var head := HBoxContainer.new()
	var t := CtDialog.label("Warna", 22, CtTheme.TXT, true, false)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	add_child(head)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 8)
	add_child(_content)
	_hist_box = VBoxContainer.new()
	_hist_box.add_theme_constant_override("separation", 6)
	add_child(_hist_box)
	var seg := CtUi.segmented(["Disc", "Classic", "Harmony", "Value", "Palettes"], tab, func(i: int):
		tab = i
		_build_tab())
	add_child(seg)
	_build_tab()


func color() -> Color:
	return Color.from_hsv(h, s, v)


func _build_tab() -> void:
	for ch in _content.get_children():
		ch.queue_free()
	for ch in _hist_box.get_children():
		ch.queue_free()
	_sliders.clear()
	_disc = null
	_square = null
	_hex = null
	match tab:
		0:
			_disc = Disc.new(DISC_SHADER)
			_disc.custom_minimum_size = Vector2(disc_px, disc_px)
			_disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_disc.changed.connect(func(nh: float, ns: float, nv: float): _set_hsv(nh, ns, nv, "disc"))
			_disc.released.connect(_commit_history)
			_content.add_child(_disc)
			_history_and_basics()
		1:
			_square = Square.new(SQUARE_SHADER)
			_square.custom_minimum_size = Vector2(300, disc_px * 0.73)
			_square.changed.connect(func(ns: float, nv: float): _set_hsv(h, ns, nv, "sq"))
			_square.released.connect(_commit_history)
			_content.add_child(_square)
			_slider("h", func(t: float): return Color.from_hsv(t, 1, 1), func(t: float): _set_hsv(t, s, v, "h"))
			_slider("s", func(t: float): return Color.from_hsv(h, t, maxf(v, 0.35)), func(t: float): _set_hsv(h, t, v, "s"))
			_slider("b", func(t: float): return Color.from_hsv(h, s, t), func(t: float): _set_hsv(h, s, t, "b"))
			_history_and_basics()
		2:
			_disc = Disc.new(DISC_SHADER)
			_disc.custom_minimum_size = Vector2(disc_px, disc_px)
			_disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_disc.harmony = HARMONY[harmony_mode]
			_disc.changed.connect(func(nh: float, ns: float, nv: float):
				_set_hsv(nh, ns, nv, "disc")
				_rebuild_harmony_row())
			_disc.released.connect(_commit_history)
			_content.add_child(_disc)
			var names: Array = HARMONY.keys()
			_content.add_child(CtUi.segmented(names, names.find(harmony_mode), func(i: int):
				harmony_mode = names[i]
				_disc.harmony = HARMONY[harmony_mode]
				_disc.queue_redraw()
				_rebuild_harmony_row()))
			_hist_row = HBoxContainer.new()
			_hist_row.add_theme_constant_override("separation", 6)
			_content.add_child(_hist_row)
			_rebuild_harmony_row()
		3:
			var g := CtUi.group(_content)
			_value_row(g, "H", "h", 360, func(t: float): return Color.from_hsv(t, 1, 1), func(t: float): _set_hsv(t, s, v, "h"))
			_value_row(g, "S", "s", 100, func(t: float): return Color.from_hsv(h, t, maxf(v, 0.35)), func(t: float): _set_hsv(h, t, v, "s"))
			_value_row(g, "B", "b", 100, func(t: float): return Color.from_hsv(h, s, t), func(t: float): _set_hsv(h, s, t, "b"))
			var g2 := CtUi.group(_content)
			_value_row(g2, "R", "r", 255, func(t: float): return Color(t, color().g, color().b), func(t: float): _set_rgb(t, color().g, color().b, "r"))
			_value_row(g2, "G", "g", 255, func(t: float): return Color(color().r, t, color().b), func(t: float): _set_rgb(color().r, t, color().b, "g"))
			_value_row(g2, "B", "bl", 255, func(t: float): return Color(color().r, color().g, t), func(t: float): _set_rgb(color().r, color().g, t, "bl"))
			var hr := HBoxContainer.new()
			var hl := CtDialog.label("Hexadecimal", 16, CtTheme.TXT, false, false)
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hr.add_child(hl)
			_hex = LineEdit.new()
			_hex.custom_minimum_size.x = 110
			_hex.max_length = 7
			_hex.alignment = HORIZONTAL_ALIGNMENT_CENTER
			_hex.text_submitted.connect(func(tx: String):
				var c := Color.html(tx.strip_edges()) if Color.html_is_valid(tx.strip_edges()) else color()
				_set_hsv(c.h, c.s, c.v, "hex")
				_commit_history())
			hr.add_child(_hex)
			_content.add_child(CtDialog._pad(hr, 12, 2, 12, 2))
			_history_and_basics()
		4:
			_palettes_tab()
	_sync("")


func _slider(key: String, cf: Callable, on: Callable) -> void:
	var sl := GradSlider.new()
	sl.colors_fn = cf
	sl.changed.connect(on)
	sl.released.connect(_commit_history)
	_sliders[key] = sl
	_content.add_child(sl)


func _value_row(g: VBoxContainer, label: String, key: String, maxv: float, cf: Callable, on: Callable) -> void:
	var row := HBoxContainer.new()
	var l := CtDialog.label(label, 16, CtUi.DIM, false, false)
	l.custom_minimum_size.x = 22
	row.add_child(l)
	var sl := GradSlider.new()
	sl.colors_fn = cf
	var vl := CtDialog.label("0", 16, CtUi.DIM, false, false)
	vl.custom_minimum_size.x = 52
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sl.changed.connect(func(t: float):
		vl.text = str(int(round(t * maxv)))
		on.call(t))
	sl.released.connect(_commit_history)
	sl.set_meta("vl", vl)
	sl.set_meta("max", maxv)
	_sliders[key] = sl
	row.add_child(sl)
	row.add_child(vl)
	g.add_child(CtDialog._pad(row, 12, 4, 8, 4))


func _set_hsv(nh: float, ns: float, nv: float, source: String) -> void:
	h = nh
	s = ns
	v = nv
	_sync(source)
	color_changed.emit(color())


func _set_rgb(r: float, g: float, b: float, source: String) -> void:
	var c := Color(r, g, b)
	h = c.h if c.s > 0.001 else h
	s = c.s
	v = c.v
	_sync(source)
	color_changed.emit(color())


func _sync(source: String) -> void:
	var c := color()
	if _disc != null and source != "disc":
		_disc.set_hsv(h, s, v)
	elif _disc != null:
		_disc.h = h
		_disc.s = s
		_disc.v = v
	if _square != null:
		_square.set_hsv(h, s, v)
	var vals := {"h": h, "s": s, "b": v, "r": c.r, "g": c.g, "bl": c.b}
	for k in _sliders:
		var sl: GradSlider = _sliders[k]
		if k != source:
			sl.value = vals[k]
		sl.queue_redraw()
		if sl.has_meta("vl"):
			(sl.get_meta("vl") as Label).text = str(int(round(sl.value * float(sl.get_meta("max")))))
	if _hex != null and source != "hex":
		_hex.text = "#" + c.to_html(false).to_upper()


func _rebuild_harmony_row() -> void:
	if _hist_row == null:
		return
	for ch in _hist_row.get_children():
		ch.queue_free()
	var offs: Array = [0.0] + (HARMONY[harmony_mode] as Array)
	for o in offs:
		var c := Color.from_hsv(fposmod(h + float(o), 1.0), s, v)
		_hist_row.add_child(_swatch(c, 44, func():
			_set_hsv(c.h, c.s, c.v, "")
			_commit_history()))


func _swatch(c: Color, w: int, cb: Callable) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, 32)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", CtTheme.box(c, 6))
	CtUi.tap(p, cb)
	return p


func _history_and_basics() -> void:
	var hr := HBoxContainer.new()
	var hl := CtDialog.label("History", 16, CtTheme.fg(0.7), true, false)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(hl)
	var clr := Button.new()
	clr.text = "Clear"
	clr.focus_mode = Control.FOCUS_NONE
	clr.pressed.connect(func():
		CtSettings.set_v("color_history", [])
		_build_tab())
	hr.add_child(clr)
	_hist_box.add_child(hr)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var hist: Array = CtSettings.g("color_history")
	for i in 10:
		if i < hist.size():
			row.add_child(_swatch(Color.html(String(hist[i])), 28, _pick_cb(Color.html(String(hist[i])))))
		else:
			var e := PanelContainer.new()
			e.custom_minimum_size = Vector2(28, 32)
			e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			e.add_theme_stylebox_override("panel", CtTheme.box(CtTheme.fg(0.06), 6))
			row.add_child(e)
	_hist_box.add_child(row)
	_hist_box.add_child(CtDialog.label("Basics", 16, CtTheme.fg(0.7), true, false))
	_hist_box.add_child(_grid(BASICS))


func _grid(list: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 3)
	for hx in list:
		var c := Color.html(String(hx))
		g.add_child(_swatch(c, 28, _pick_cb(c)))
	return g


func _pick_cb(c: Color) -> Callable:
	return func():
		_set_hsv(c.h, c.s, c.v, "")
		_commit_history()


func _palettes_tab() -> void:
	var pal: Dictionary = CtSettings.g("palettes")
	if not pal.has("Favorit"):
		pal["Favorit"] = []
	var fav: Array = pal["Favorit"]
	_content.add_child(CtDialog.label("Favorit", 16, CtTheme.fg(0.7), true, false))
	if fav.is_empty():
		_content.add_child(CtDialog.label("Belum ada warna. Ketuk \"Tambah warna ini\".", 13, CtUi.DIM, false, false))
	else:
		_content.add_child(_grid(fav))
	var row := HBoxContainer.new()
	var add := Button.new()
	add.text = "+ Tambah warna ini"
	add.focus_mode = Control.FOCUS_NONE
	add.pressed.connect(func():
		var hx := color().to_html(false)
		if not fav.has(hx):
			fav.append(hx)
		pal["Favorit"] = fav
		CtSettings.set_v("palettes", pal)
		_build_tab())
	row.add_child(add)
	var clr := Button.new()
	clr.text = "Kosongkan"
	clr.focus_mode = Control.FOCUS_NONE
	clr.pressed.connect(func():
		pal["Favorit"] = []
		CtSettings.set_v("palettes", pal)
		_build_tab())
	row.add_child(clr)
	_content.add_child(row)
	_content.add_child(CtDialog.label("Basics", 16, CtTheme.fg(0.7), true, false))
	_content.add_child(_grid(BASICS))


func _commit_history() -> void:
	var hx := color().to_html(false)
	var hist: Array = (CtSettings.g("color_history") as Array).duplicate()
	hist.erase(hx)
	hist.push_front(hx)
	while hist.size() > 10:
		hist.pop_back()
	CtSettings.set_v("color_history", hist)


func commit() -> void:
	_commit_history()
