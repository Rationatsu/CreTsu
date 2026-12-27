class_name CtMusicUi
extends RefCounted

const BG := Color("1C1C1E")
const CARD := Color("2C2C2E")
const RED := Color("FA2D48")
const DIM := Color("8E8E93")


static func sbox(c: Color, r: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(r)
	sb.anti_aliasing = true
	return sb


static func fit(f: Font, t: String, sz: int, maxw: float) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= maxw:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > maxw:
		t = t.left(t.length() - 1)
	return t + "…"


static func icon(c: CanvasItem, kind: String, ctr: Vector2, s: float, col: Color) -> void:
	match kind:
		"play":
			c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-0.35, -0.5) * s, ctr + Vector2(0.5, 0) * s, ctr + Vector2(-0.35, 0.5) * s]), col)
		"pause":
			c.draw_rect(Rect2(ctr + Vector2(-0.4, -0.5) * s, Vector2(0.28, 1.0) * s), col)
			c.draw_rect(Rect2(ctr + Vector2(0.12, -0.5) * s, Vector2(0.28, 1.0) * s), col)
		"next":
			c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-0.5, -0.5) * s, ctr + Vector2(0.25, 0) * s, ctr + Vector2(-0.5, 0.5) * s]), col)
			c.draw_rect(Rect2(ctr + Vector2(0.3, -0.5) * s, Vector2(0.15, 1.0) * s), col)
		"prev":
			c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(0.5, -0.5) * s, ctr + Vector2(-0.25, 0) * s, ctr + Vector2(0.5, 0.5) * s]), col)
			c.draw_rect(Rect2(ctr + Vector2(-0.45, -0.5) * s, Vector2(0.15, 1.0) * s), col)
		"ff":
			for dx in [-0.45, 0.05]:
				c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(dx, -0.45) * s, ctr + Vector2(dx + 0.45, 0) * s, ctr + Vector2(dx, 0.45) * s]), col)
		"rw":
			for dx in [0.45, -0.05]:
				c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(dx, -0.45) * s, ctr + Vector2(dx - 0.45, 0) * s, ctr + Vector2(dx, 0.45) * s]), col)
		"back":
			var w := maxf(2.0, s * 0.1)
			c.draw_line(ctr + Vector2(0.5, 0) * s, ctr + Vector2(-0.5, 0) * s, col, w, true)
			c.draw_line(ctr + Vector2(-0.5, 0) * s, ctr + Vector2(-0.15, -0.35) * s, col, w, true)
			c.draw_line(ctr + Vector2(-0.5, 0) * s, ctr + Vector2(-0.15, 0.35) * s, col, w, true)
		"list":
			for i in 3:
				var y := (-0.3 + 0.3 * i) * s
				c.draw_line(ctr + Vector2(-0.1, y), ctr + Vector2(0.5 * s, y), col, maxf(2.0, s * 0.09), true)
				c.draw_circle(ctr + Vector2(-0.4 * s, y), s * 0.06, col)
		"folder":
			c.draw_rect(Rect2(ctr + Vector2(-0.5, -0.3) * s, Vector2(1.0, 0.7) * s), col, false, maxf(2.0, s * 0.09))
			c.draw_line(ctr + Vector2(-0.5, -0.3) * s, ctr + Vector2(-0.5, -0.45) * s, col, maxf(2.0, s * 0.09))
			c.draw_line(ctr + Vector2(-0.5, -0.45) * s, ctr + Vector2(-0.1, -0.45) * s, col, maxf(2.0, s * 0.09))
		"eq":
			for i in 3:
				var x := (-0.35 + 0.35 * i) * s
				c.draw_line(ctr + Vector2(x, -0.5 * s), ctr + Vector2(x, 0.5 * s), col, maxf(2.0, s * 0.08), true)
				c.draw_circle(ctr + Vector2(x, (0.25 - 0.25 * i) * s), s * 0.12, col)
		"shuffle":
			var w2 := maxf(1.6, s * 0.09)
			c.draw_polyline(PackedVector2Array([ctr + Vector2(-0.5, -0.3) * s, ctr + Vector2(-0.1, -0.3) * s, ctr + Vector2(0.15, 0.3) * s, ctr + Vector2(0.45, 0.3) * s]), col, w2, true)
			c.draw_polyline(PackedVector2Array([ctr + Vector2(-0.5, 0.3) * s, ctr + Vector2(-0.1, 0.3) * s, ctr + Vector2(0.15, -0.3) * s, ctr + Vector2(0.45, -0.3) * s]), col, w2, true)
		"repeat":
			var w3 := maxf(1.6, s * 0.09)
			c.draw_rect(Rect2(ctr + Vector2(-0.45, -0.28) * s, Vector2(0.9, 0.56) * s), col, false, w3)
			c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(0.3, -0.45) * s, ctr + Vector2(0.52, -0.28) * s, ctr + Vector2(0.3, -0.1) * s]), col)
		"repeat1":
			var w7 := maxf(1.6, s * 0.09)
			c.draw_rect(Rect2(ctr + Vector2(-0.45, -0.28) * s, Vector2(0.9, 0.56) * s), col, false, w7)
			c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(0.3, -0.45) * s, ctr + Vector2(0.52, -0.28) * s, ctr + Vector2(0.3, -0.1) * s]), col)
			c.draw_line(ctr + Vector2(0, -0.12) * s, ctr + Vector2(0, 0.14) * s, col, w7, true)
		"timer":
			var w6 := maxf(1.6, s * 0.09)
			c.draw_arc(ctr + Vector2(0, 0.06) * s, 0.42 * s, 0.0, TAU, 28, col, w6, true)
			c.draw_line(ctr + Vector2(0, 0.06) * s, ctr + Vector2(0, -0.2) * s, col, w6, true)
			c.draw_line(ctr + Vector2(0, 0.06) * s, ctr + Vector2(0.18, 0.16) * s, col, w6, true)
			c.draw_line(ctr + Vector2(-0.12, -0.5) * s, ctr + Vector2(0.12, -0.5) * s, col, w6, true)
		"volume":
			c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-0.5, -0.15) * s, ctr + Vector2(-0.25, -0.15) * s, ctr + Vector2(0.0, -0.4) * s, ctr + Vector2(0.0, 0.4) * s, ctr + Vector2(-0.25, 0.15) * s, ctr + Vector2(-0.5, 0.15) * s]), col)
			c.draw_arc(ctr + Vector2(0.0, 0.0), 0.3 * s, -0.8, 0.8, 10, col, maxf(1.6, s * 0.08), true)
			c.draw_arc(ctr + Vector2(0.0, 0.0), 0.5 * s, -0.8, 0.8, 10, col, maxf(1.6, s * 0.08), true)
		"mute":
			c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-0.5, -0.15) * s, ctr + Vector2(-0.25, -0.15) * s, ctr + Vector2(0.0, -0.4) * s, ctr + Vector2(0.0, 0.4) * s, ctr + Vector2(-0.25, 0.15) * s, ctr + Vector2(-0.5, 0.15) * s]), col)
			c.draw_line(ctr + Vector2(0.15, -0.25) * s, ctr + Vector2(0.5, 0.25) * s, col, maxf(1.6, s * 0.09), true)
			c.draw_line(ctr + Vector2(0.15, 0.25) * s, ctr + Vector2(0.5, -0.25) * s, col, maxf(1.6, s * 0.09), true)
		"down":
			var w5 := maxf(2.5, s * 0.12)
			c.draw_polyline(PackedVector2Array([ctr + Vector2(-0.5, -0.15) * s, ctr + Vector2(0, 0.2) * s, ctr + Vector2(0.5, -0.15) * s]), col, w5, true)
		"note":
			var w4 := maxf(2.0, s * 0.1)
			c.draw_circle(ctr + Vector2(-0.18, 0.32) * s, s * 0.2, col)
			c.draw_line(ctr + Vector2(0.0, 0.3) * s, ctr + Vector2(0.0, -0.5) * s, col, w4, true)
			c.draw_polyline(PackedVector2Array([ctr + Vector2(0.0, -0.5) * s, ctr + Vector2(0.35, -0.38) * s, ctr + Vector2(0.4, -0.1) * s]), col, w4, true)
		"bars":
			for i in 3:
				var h: float = float([0.5, 0.9, 0.65][i]) * s
				c.draw_rect(Rect2(ctr + Vector2(-0.4 + 0.3 * i, 0.45) * s - Vector2(0, h), Vector2(0.18 * s, h)), col)


static func lbl(t: String, sz: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = al
	l.clip_text = true
	return l


static func pill(t: String, col: Color, cb: Callable, h := 44.0) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := sbox(CARD, 12)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, col)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.pressed.connect(cb)
	return b


static func fmt_t(sec: float) -> String:
	var t := int(sec)
	return "%d:%02d" % [t / 60, t % 60]


class IBtn extends Control:
	var kind := "play"
	var col := Color.WHITE
	var cb: Callable
	var ratio := 0.5
	var _down := false

	func _init(k: String, c: Color, size_px: float, on_tap: Callable) -> void:
		kind = k
		col = c
		cb = on_tap
		custom_minimum_size = Vector2(size_px, size_px)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down = true
			elif _down:
				_down = false
				if Rect2(Vector2.ZERO, size).grow(10).has_point(mb.position) and cb.is_valid():
					cb.call()
			accept_event()

	func _draw() -> void:
		CtMusicUi.icon(self, kind, size / 2.0, minf(size.x, size.y) * ratio, col)


class MiniBar extends Control:
	var m: CtMusic
	var W := 340.0
	var _down := -1.0

	func _init(music: CtMusic) -> void:
		m = music
		mouse_filter = Control.MOUSE_FILTER_STOP

	func total_size(vw: float) -> Vector2:
		W = clampf(vw - 24.0, 260.0, 380.0)
		return Vector2(W, 60.0)

	var _sig := -1

	func _process(_dt: float) -> void:
		var sg := int(m.pos() * 2.0) * 1000 + (Time.get_ticks_msec() / 83) % 52 * 10 + (1 if m.playing() else 0)
		if m.cover_s != null:
			sg = int(m.pos() * 2.0) * 10 + (1 if m.playing() else 0)
		if sg != _sig:
			_sig = sg
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down = mb.position.x
			elif _down >= 0.0:
				var x := mb.position.x
				_down = -1.0
				if x > W - 44.0:
					m.next()
				elif x > W - 92.0:
					m.toggle()
				else:
					m.open_page()
			accept_event()

	func _draw() -> void:
		var h := 60.0
		var bg := CtMusicUi.sbox(Color(0.17, 0.17, 0.18, 0.97), 18)
		bg.shadow_color = Color(0, 0, 0, 0.4)
		bg.shadow_size = 10
		draw_style_box(bg, Rect2(0, 0, W, h))
		var art := Rect2(10, 10, 40, 40)
		draw_style_box(CtMusicUi.sbox(Color("3A3A3C"), 9), art)
		if m.cover_s != null:
			draw_texture_rect(m.cover_s, art, false)
		elif m.sheet() != null:
			draw_texture_rect_region(m.sheet(), art, m.frame_rect())
		else:
			CtMusicUi.icon(self, "note", art.get_center(), 20.0, Color("8E8E93"))
		var f := ThemeDB.fallback_font
		var mw := W - 62.0 - 100.0
		draw_string(f, Vector2(62, 27), CtMusicUi.fit(f, m.title(), 15, mw), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		var dir := String(CtSettings.g("music_dir"))
		draw_string(f, Vector2(62, 45), CtMusicUi.fit(f, dir.get_file() if dir != "" else "Musik", 12, mw), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CtMusicUi.DIM)
		CtMusicUi.icon(self, "pause" if m.playing() else "play", Vector2(W - 68, 30), 22.0, Color.WHITE)
		CtMusicUi.icon(self, "ff", Vector2(W - 28, 30), 22.0, Color.WHITE)
		var d := m.player.stream.get_length() if m.player.stream != null else 0.0
		if d > 0.0:
			var fr := clampf(m.pos() / d, 0.0, 1.0)
			draw_line(Vector2(18, h - 3), Vector2(18 + (W - 36) * fr, h - 3), Color(1, 1, 1, 0.55), 2.0, true)


class Art extends Control:
	var m: CtMusic
	var _k := 0.86
	var _fi := -2

	func _init(music: CtMusic) -> void:
		m = music
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(120, 120)
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			var tk := 1.0 if m.playing() else 0.86
			var nk := lerpf(_k, tk, minf(1.0, dt * 8.0))
			var fi := (Time.get_ticks_msec() / 83) % 52 if m.cover == null else -1
			if absf(nk - _k) > 0.0005 or fi != _fi:
				_k = nk
				_fi = fi
				queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y) * _k
		var r := Rect2((size - Vector2(s, s)) / 2.0, Vector2(s, s))
		var sb := CtMusicUi.sbox(Color("3A3A3C"), 16)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = int(22.0 * _k)
		sb.shadow_offset = Vector2(0, 8)
		draw_style_box(sb, r)
		if m.cover != null:
			draw_texture_rect(m.cover, r, false)
		elif m.sheet() != null:
			draw_texture_rect_region(m.sheet(), r, m.frame_rect())
		else:
			CtMusicUi.icon(self, "note", r.get_center() + Vector2(-s * 0.03, 0), s * 0.36, Color("636366"))


class Scrub extends Control:
	var m: CtMusic
	var vol := false
	var _drag := false

	func _init(music: CtMusic, is_vol: bool) -> void:
		m = music
		vol = is_vol
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size.y = 34.0 if is_vol else 44.0

	func _bar() -> Rect2:
		if vol:
			return Rect2(28, size.y / 2.0 - 2.0, size.x - 56.0, 4.0)
		return Rect2(0, 10, size.x, 4.0)

	func _dur() -> float:
		return m.player.stream.get_length() if m.player.stream != null else 0.0

	func _frac() -> float:
		if vol:
			return clampf(float(CtSettings.g("music_vol")), 0.0, 1.0)
		var d := _dur()
		return clampf(m.pos() / d, 0.0, 1.0) if d > 0.0 else 0.0

	func _apply(x: float) -> void:
		var r := _bar()
		var f := clampf((x - r.position.x) / r.size.x, 0.0, 1.0)
		if vol:
			m.set_volume(f)
		elif m.player.stream != null:
			m.seek_to(f * _dur())

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if mb.pressed:
				_apply(mb.position.x)
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			_apply((e as InputEventMouseMotion).position.x)
			accept_event()

	var _sg := -1.0

	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			var sg := _frac() * 1000.0 + (1.0 if _drag else 0.0) + (m.pos() if not vol else 0.0) * 0.001
			if absf(sg - _sg) > 0.0001:
				_sg = sg
				queue_redraw()

	func _draw() -> void:
		var r := _bar()
		var h := 8.0 if _drag else 4.0
		var rr := Rect2(r.position.x, r.position.y + 2.0 - h / 2.0, r.size.x, h)
		draw_style_box(CtMusicUi.sbox(Color(1, 1, 1, 0.25), 4), rr)
		var f := _frac()
		if f > 0.0:
			draw_style_box(CtMusicUi.sbox(Color(1, 1, 1, 0.9), 4), Rect2(rr.position, Vector2(rr.size.x * f, h)))
		var fnt := ThemeDB.fallback_font
		if vol:
			var cy := size.y / 2.0
			CtMusicUi.icon(self, "mute" if f < 0.01 else "volume", Vector2(10, cy), 14.0, CtMusicUi.DIM)
			CtMusicUi.icon(self, "volume", Vector2(size.x - 10, cy), 14.0, CtMusicUi.DIM)
		else:
			var d := _dur()
			var pos := m.pos()
			draw_string(fnt, Vector2(0, 36), CtMusicUi.fmt_t(pos), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CtMusicUi.DIM)
			draw_string(fnt, Vector2(0, 36), "-" + CtMusicUi.fmt_t(maxf(d - pos, 0.0)), HORIZONTAL_ALIGNMENT_RIGHT, size.x, 12, CtMusicUi.DIM)


class TrackRow extends Control:
	var text := ""
	var on := false

	func _init(t: String, active: bool) -> void:
		text = t
		on = active
		custom_minimum_size.y = 50
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, size.y / 2.0 + 5.0), CtMusicUi.fit(f, text, 16, size.x), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CtMusicUi.RED if on else Color.WHITE)
		draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), Color(1, 1, 1, 0.08), 1.0)


class Page extends Control:
	var m: CtMusic
	var _body: Control
	var _mode := 0
	var _title: Label
	var _pp: IBtn
	var _seg: HBoxContainer
	var _tl: Label
	var _land := false
	var _amb_sig := ""
	var _amb_sub: Label
	var _cat_built := -1

	func _init(music: CtMusic) -> void:
		m = music
		m.ambient.changed.connect(_on_amb_changed)
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var vp := music.get_viewport().get_visible_rect().size
		_land = vp.x > vp.y * 1.15
		var bg := ColorRect.new()
		bg.color = CtMusicUi.BG
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var mg := MarginContainer.new()
		mg.set_anchors_preset(Control.PRESET_FULL_RECT)
		for sd in ["left", "right"]:
			mg.add_theme_constant_override("margin_" + sd, 28 if _land else 24)
		mg.add_theme_constant_override("margin_top", 10 if _land else 28)
		mg.add_theme_constant_override("margin_bottom", 10 if _land else 20)
		add_child(mg)
		var root := VBoxContainer.new()
		root.add_theme_constant_override("separation", 6 if _land else 10)
		mg.add_child(root)
		var top := HBoxContainer.new()
		top.add_child(IBtn.new("down", Color.WHITE, 44, func(): queue_free()))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(sp)
		var segp := PanelContainer.new()
		segp.add_theme_stylebox_override("panel", CtMusicUi.sbox(CtMusicUi.CARD, 10))
		_seg = HBoxContainer.new()
		_seg.add_theme_constant_override("separation", 2)
		segp.add_child(_seg)
		top.add_child(segp)
		var sp2 := Control.new()
		sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(sp2)
		var ph := Control.new()
		ph.custom_minimum_size = Vector2(44, 44)
		top.add_child(ph)
		root.add_child(top)
		_body = VBoxContainer.new()
		_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		(_body as VBoxContainer).add_theme_constant_override("separation", 8)
		root.add_child(_body)
		rebuild()

	func _seg_btn(t: String, on: bool, cb: Callable) -> Button:
		var b := Button.new()
		b.text = t
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(88, 34)
		var sel := CtMusicUi.sbox(Color("636366") if on else Color.TRANSPARENT, 8)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sel)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE)
		b.pressed.connect(cb)
		return b

	func _lbl(t: String, sz: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", sz)
		l.add_theme_color_override("font_color", col)
		l.horizontal_alignment = al
		l.clip_text = true
		return l

	func _pill(t: String, cb: Callable) -> Button:
		var b := Button.new()
		b.text = t
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := CtMusicUi.sbox(CtMusicUi.CARD, 12)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, CtMusicUi.RED)
		b.pressed.connect(cb)
		return b

	func _row(text: String, on: bool, list: VBoxContainer, cb: Callable) -> void:
		var r := TrackRow.new(text, on)
		CtUi.tap(r, cb)
		list.add_child(r)

	func _scroll_list() -> VBoxContainer:
		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		CtUi.scroller(sc)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var l := VBoxContainer.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(l)
		_body.add_child(sc)
		return l

	func rebuild() -> void:
		for c in _seg.get_children():
			c.queue_free()
		_seg.add_child(_seg_btn("Musik", _mode < 2, func():
			_mode = 0
			rebuild()))
		if CtPremium.is_premium_active():
			_seg.add_child(_seg_btn("Ambient", _mode >= 2, func():
				_mode = 2
				rebuild()))
		for c in _body.get_children():
			c.queue_free()
		_title = null
		_pp = null
		_tl = null
		_amb_sub = null
		match _mode:
			0: _build_player()
			1: _build_playlist()
			2: _build_ambient()
			3: _build_download()

	func _controls() -> VBoxContainer:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4 if _land else 8)
		_title = _lbl(m.title(), 22, Color.WHITE)
		col.add_child(_title)
		var dir := String(CtSettings.g("music_dir"))
		col.add_child(_lbl(dir.get_file() if dir != "" else "Pilih folder musik (ikon folder)", 15, CtMusicUi.DIM))
		col.add_child(Scrub.new(m, false))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 28)
		var pv := IBtn.new("rw", Color.WHITE, 56, func(): m.prev())
		pv.ratio = 0.55
		row.add_child(pv)
		_pp = IBtn.new("pause" if m.playing() else "play", Color.WHITE, 72, func(): m.toggle())
		_pp.ratio = 0.55
		row.add_child(_pp)
		var nx := IBtn.new("ff", Color.WHITE, 56, func(): m.next())
		nx.ratio = 0.55
		row.add_child(nx)
		col.add_child(row)
		col.add_child(Scrub.new(m, true))
		var bot := HBoxContainer.new()
		bot.alignment = BoxContainer.ALIGNMENT_CENTER
		bot.add_theme_constant_override("separation", 14)
		bot.add_child(IBtn.new("shuffle", CtMusicUi.RED if m.shuffle else CtMusicUi.DIM, 38, func():
			m.shuffle = not m.shuffle
			rebuild()))
		bot.add_child(IBtn.new("repeat1" if m.loop_mode == 2 else "repeat", CtMusicUi.RED if m.loop_mode > 0 else CtMusicUi.DIM, 38, func():
			m.cycle_loop()
			rebuild()))
		bot.add_child(IBtn.new("timer", CtMusicUi.RED if m.sleep_min > 0 else CtMusicUi.DIM, 38, func():
			m.cycle_sleep()
			rebuild()))
		bot.add_child(IBtn.new("list", CtMusicUi.DIM, 38, func():
			_mode = 1
			rebuild()))
		bot.add_child(IBtn.new("folder", CtMusicUi.DIM, 38, func(): m.import_folder(func(): rebuild())))
		bot.add_child(IBtn.new("eq", CtMusicUi.DIM, 38, func(): m.open_eq()))
		col.add_child(bot)
		_tl = _lbl("", 13, CtMusicUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		_tl.visible = false
		col.add_child(_tl)
		return col

	func _build_player() -> void:
		if _land:
			var h := HBoxContainer.new()
			h.size_flags_vertical = Control.SIZE_EXPAND_FILL
			h.add_theme_constant_override("separation", 28)
			var art := Art.new(m)
			art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(art)
			var c := _controls()
			c.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_child(c)
			_body.add_child(h)
		else:
			_body.add_child(Art.new(m))
			_body.add_child(_controls())

	func _build_playlist() -> void:
		var dir := String(CtSettings.g("music_dir"))
		_body.add_child(_lbl(dir.get_file() if dir != "" else "Playlist", 28, Color.WHITE))
		_body.add_child(_lbl("%d lagu" % m.tracks.size(), 14, CtMusicUi.DIM))
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 10)
		br.add_child(_pill("Putar", func():
			m.shuffle = false
			m.play_index(0)
			_mode = 0
			rebuild()))
		br.add_child(_pill("Acak", func():
			m.shuffle = true
			m.play_index(randi() % maxi(m.tracks.size(), 1))
			_mode = 0
			rebuild()))
		br.add_child(_pill("Folder", func(): m.import_folder(func(): rebuild())))
		_body.add_child(br)
		var l := _scroll_list()
		if m.tracks.is_empty():
			l.add_child(_lbl("Belum ada lagu. Tekan Folder untuk memilih folder musik.", 14, CtMusicUi.DIM))
		for i in m.tracks.size():
			var k2 := i
			_row(String(m.tracks[i]).get_file().get_basename(), i == m.idx, l, func():
				m.play_index(k2)
				_mode = 0
				rebuild())

	func _gate() -> bool:
		if CtAmbient.premium():
			return true
		CtDialog.confirm(self, "Fitur Premium", "Ambient hanya untuk pengguna Premium. Buka halaman Premium sekarang?", "Buka Premium", func(): CtPremium.open(self))
		return false

	func _sig_of(inst: Array) -> String:
		var parts: PackedStringArray = []
		for it in inst:
			parts.append(String(it["rel"]))
		return "|".join(parts)

	func _on_amb_changed() -> void:
		if _mode == 2 and _amb_sig != _sig_of(CtAmbient.installed()):
			rebuild()
		elif _mode == 3 and _cat_built != m.ambient.catalog_state:
			rebuild()

	func _wrap(t: String) -> Label:
		var l := _lbl(t, 14, CtMusicUi.DIM)
		l.clip_text = false
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return l

	func _build_ambient() -> void:
		var inst: Array = CtAmbient.installed()
		_amb_sig = _sig_of(inst)
		_body.add_child(_lbl("Ambient", 28, Color.WHITE))
		_amb_sub = _lbl("", 14, CtMusicUi.DIM)
		_body.add_child(_amb_sub)
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 10)
		br.add_child(_pill("Unduh dari GitHub", func():
			if _gate():
				_mode = 3
				rebuild()))
		if m.ambient.active_count() > 0:
			br.add_child(_pill("Matikan semua", func():
				m.ambient.stop_all()
				rebuild()))
		_body.add_child(br)
		var sr := HBoxContainer.new()
		sr.add_theme_constant_override("separation", 10)
		sr.add_child(_pill("Sesi 25m", func(): m.ambient.start_session(25)))
		sr.add_child(_pill("Sesi 50m", func(): m.ambient.start_session(50)))
		sr.add_child(_pill("Stop sesi", func(): m.ambient.start_session(0)))
		_body.add_child(sr)
		if not CtAmbient.premium():
			_body.add_child(_wrap("Ambient khusus Premium. Aktifkan Premium untuk mengunduh dan memutar ambience."))
		var l := _scroll_list()
		l.add_theme_constant_override("separation", 8)
		if inst.is_empty():
			l.add_child(_wrap("Belum ada ambience. Ketuk \"Unduh dari GitHub\", lalu ambience yang diunduh langsung muncul di sini."))
		var cat := ""
		var grid: GridContainer = null
		for it in inst:
			if String(it["cat"]) != cat:
				cat = String(it["cat"])
				l.add_child(_lbl(CtAmbient.cat_name(cat).to_upper(), 12, CtMusicUi.DIM))
				grid = GridContainer.new()
				grid.columns = 3 if _land else 2
				grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid.add_theme_constant_override("h_separation", 8)
				grid.add_theme_constant_override("v_separation", 8)
				l.add_child(grid)
			var item: Dictionary = it
			grid.add_child(AmbCard.new(m.ambient, item, func():
				if _gate():
					_open_sheet(item)))

	func _open_sheet(item: Dictionary) -> void:
		for c in get_children():
			if c is AmbSheet:
				c.queue_free()
		add_child(AmbSheet.new(m, item, self))

	func _build_download() -> void:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.add_child(IBtn.new("back", Color.WHITE, 40, func():
			_mode = 2
			rebuild()))
		top.add_child(_lbl("Unduh Ambient", 24, Color.WHITE))
		_body.add_child(top)
		m.ambient.fetch_catalog()
		_cat_built = m.ambient.catalog_state
		if m.ambient.catalog_state < 2:
			_body.add_child(_wrap("Memuat daftar dari GitHub..."))
			return
		var cat_list: Array = m.ambient.catalog
		var have := 0
		var missing: Array = []
		for e in cat_list:
			if m.ambient.is_installed(String(e["rel"])):
				have += 1
			else:
				missing.append(e["rel"])
		_body.add_child(_wrap("%d ambience, %d terpasang.%s" % [cat_list.size(), have, CtI18n.t("(daftar cadangan, GitHub tidak terjangkau)") if m.ambient.catalog_state == 3 else ""]))
		var ba := _pill("Unduh semua yang belum (%d)" % missing.size(), func(): m.ambient.download_many(missing))
		ba.disabled = missing.is_empty()
		_body.add_child(ba)
		var l := _scroll_list()
		l.add_theme_constant_override("separation", 6)
		var cat := ""
		for e in cat_list:
			if String(e["cat"]) != cat:
				cat = String(e["cat"])
				var hd := HBoxContainer.new()
				var hl := _lbl(CtAmbient.cat_name(cat).to_upper(), 12, CtMusicUi.DIM)
				hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				hd.add_child(hl)
				var rels: Array = []
				for x in cat_list:
					if String(x["cat"]) == cat:
						rels.append(x["rel"])
				var hb := Button.new()
				hb.text = "Unduh kategori"
				hb.flat = true
				hb.focus_mode = Control.FOCUS_NONE
				hb.add_theme_color_override("font_color", CtMusicUi.RED)
				hb.pressed.connect(func(): m.ambient.download_many(rels))
				hd.add_child(hb)
				l.add_child(hd)
			l.add_child(DlRow.new(m.ambient, e))

	func _process(_dt: float) -> void:
		if _tl != null and is_instance_valid(_tl):
			_tl.visible = m.sleep_left > 0.0
			if _tl.visible:
				_tl.text = "Timer tidur  %d:%02d" % [int(m.sleep_left) / 60, int(m.sleep_left) % 60]
		if _amb_sub != null and is_instance_valid(_amb_sub):
			var t := "%d aktif" % m.ambient.active_count()
			if m.ambient.session_left > 0.0:
				t += " · sesi %d:%02d" % [int(m.ambient.session_left) / 60, int(m.ambient.session_left) % 60]
			if _amb_sub.text != t:
				_amb_sub.text = t
		if _mode == 0 and _title != null and is_instance_valid(_title):
			_title.text = m.title()
			if _pp != null and is_instance_valid(_pp):
				var k := "pause" if m.playing() else "play"
				if _pp.kind != k:
					_pp.kind = k
					_pp.queue_redraw()


const PUR := Color("8B5CF6")


class Toggle extends Control:
	var get_on: Callable
	var on_tap: Callable

	func _init(g: Callable, t: Callable) -> void:
		get_on = g
		on_tap = t
		custom_minimum_size = Vector2(51, 31)
		mouse_filter = Control.MOUSE_FILTER_STOP

	var _on := -1

	func _process(_dt: float) -> void:
		var o := 1 if bool(get_on.call()) else 0
		if o != _on:
			_on = o
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if not mb.pressed:
				on_tap.call()
			accept_event()

	func _draw() -> void:
		var on: bool = get_on.call()
		draw_style_box(CtMusicUi.sbox(CtMusicUi.PUR if on else Color("39393D"), 16), Rect2(0, 0, 51, 31))
		draw_circle(Vector2(35.5 if on else 15.5, 15.5), 13.0, Color.WHITE)


class EqBand extends Control:
	var m: CtMusic
	var i := 0
	var _drag := false

	func _init(music: CtMusic, idx: int) -> void:
		m = music
		i = idx
		custom_minimum_size = Vector2(20, 200)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _y(v: float) -> float:
		return lerpf(size.y - 26.0, 26.0, (v + 12.0) / 24.0)

	func _from_y(y: float) -> void:
		var v := clampf(lerpf(12.0, -12.0, (y - 26.0) / (size.y - 52.0)), -12.0, 12.0)
		m.set_band(i, snappedf(v, 0.5))

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if mb.pressed:
				_from_y(mb.position.y)
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			_from_y((e as InputEventMouseMotion).position.y)
			accept_event()

	var _v := 99.0

	func _process(_dt: float) -> void:
		var nv := float(m.eq_bands()[i])
		if nv != _v:
			_v = nv
			queue_redraw()

	func _draw() -> void:
		var v := float(m.eq_bands()[i])
		var cx := size.x / 2.0
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, 12), "%+.1f" % v, HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, CtMusicUi.DIM)
		var hz: int = CtMusic.BANDS[i]
		draw_string(f, Vector2(0, size.y - 6), ("%dk" % (hz / 1000)) if hz >= 1000 else str(hz), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, CtMusicUi.DIM)
		draw_style_box(CtMusicUi.sbox(Color(1, 1, 1, 0.12), 2), Rect2(cx - 1.5, 26, 3, size.y - 52))
		var y := _y(v)
		draw_style_box(CtMusicUi.sbox(CtMusicUi.PUR, 2), Rect2(cx - 1.5, y, 3, size.y - 26.0 - y))
		draw_circle(Vector2(cx, y), 7.0, CtMusicUi.PUR)
		draw_circle(Vector2(cx, y), 4.0, Color.WHITE)


class PSlider extends Control:
	var get_f: Callable
	var set_f: Callable
	var _drag := false
	var col := Color("8B5CF6")
	var rel_cb := Callable()
	var vertical := false

	func _val(p: Vector2) -> float:
		if vertical:
			return clampf((size.y - 8.0 - p.y) / (size.y - 16.0), 0.0, 1.0)
		return clampf(p.x / size.x, 0.0, 1.0)

	func _init(g: Callable, s: Callable) -> void:
		get_f = g
		set_f = s
		custom_minimum_size.y = 28
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if mb.pressed:
				set_f.call(_val(mb.position))
			elif rel_cb.is_valid():
				rel_cb.call()
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			set_f.call(_val((e as InputEventMouseMotion).position))
			accept_event()

	var _v := -1.0

	func _process(_dt: float) -> void:
		var nv := float(get_f.call())
		if nv != _v:
			_v = nv
			queue_redraw()

	func _draw() -> void:
		var f: float = clampf(float(get_f.call()), 0.0, 1.0)
		var cy := size.y / 2.0
		if vertical:
			var cx := size.x / 2.0
			var py := lerpf(size.y - 8.0, 8.0, f)
			draw_style_box(CtMusicUi.sbox(Color(1, 1, 1, 0.12), 2), Rect2(cx - 1.5, 8, 3, size.y - 16.0))
			draw_style_box(CtMusicUi.sbox(col, 2), Rect2(cx - 1.5, py, 3, size.y - 8.0 - py))
			draw_circle(Vector2(cx, py), 7.0, col)
			draw_circle(Vector2(cx, py), 4.0, Color.WHITE)
			return
		draw_style_box(CtMusicUi.sbox(Color(1, 1, 1, 0.12), 2), Rect2(0, cy - 2, size.x, 4))
		draw_style_box(CtMusicUi.sbox(col, 2), Rect2(0, cy - 2, size.x * f, 4))
		draw_circle(Vector2(clampf(size.x * f, 7.0, size.x - 7.0), cy), 7.0, col)
		draw_circle(Vector2(clampf(size.x * f, 7.0, size.x - 7.0), cy), 4.0, Color.WHITE)


class FxKnob extends Control:
	var m: CtMusic
	var key := ""
	var centered := false
	var _drag := false

	func _init(music: CtMusic, k: String, c := false) -> void:
		m = music
		key = k
		centered = c
		custom_minimum_size = Vector2(60, 62)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _r() -> float:
		return minf(size.x / 2.0 - 8.0, 38.0)

	func _from_x(x: float) -> void:
		var r := _r()
		var v := clampf((x - (size.x / 2.0 - r)) / (2.0 * r), 0.0, 1.0)
		CtSettings.set_v(key, int(round(v * 20.0)) * 5)
		m.apply_eq()

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if mb.pressed:
				_from_x(mb.position.x)
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			_from_x((e as InputEventMouseMotion).position.x)
			accept_event()

	var _v := -1.0

	func _process(_dt: float) -> void:
		var nv := float(CtSettings.g(key))
		if nv != _v:
			_v = nv
			queue_redraw()

	func _draw() -> void:
		var v := float(CtSettings.g(key)) / 100.0
		var r := _r()
		var c := Vector2(size.x / 2.0, r + 6.0)
		draw_arc(c, r, PI, TAU, 40, Color(1, 1, 1, 0.12), 4.0, true)
		if v > 0.0:
			draw_arc(c, r, PI, PI + PI * v, 40, CtMusicUi.PUR, 4.0, true)
			draw_circle(c + Vector2.from_angle(PI + PI * v) * r, 5.0, CtMusicUi.PUR)
		var t := "+%d%%" % int(v * 100.0) if v > 0.0 else "0%"
		if centered:
			t = "%+d" % int((v - 0.5) * 200.0) if absf(v - 0.5) > 0.001 else "0"
		draw_string(ThemeDB.fallback_font, Vector2(0, c.y + 2), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color.WHITE if (v > 0.0 and not centered) or (centered and absf(v - 0.5) > 0.001) else CtMusicUi.DIM)


class EqPage extends Control:
	var m: CtMusic
	var _prof: Label
	var _list: VBoxContainer

	func _init(music: CtMusic) -> void:
		m = music
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var bg := ColorRect.new()
		bg.color = CtMusicUi.BG
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var sc := ScrollContainer.new()
		sc.set_anchors_preset(Control.PRESET_FULL_RECT)
		CtUi.scroller(sc)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(sc)
		var mg := MarginContainer.new()
		mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mg.add_theme_constant_override("margin_left", 16)
		mg.add_theme_constant_override("margin_right", 16)
		mg.add_theme_constant_override("margin_top", 24)
		mg.add_theme_constant_override("margin_bottom", 28)
		sc.add_child(mg)
		var root := VBoxContainer.new()
		root.add_theme_constant_override("separation", 12)
		mg.add_child(root)
		var top := HBoxContainer.new()
		top.add_child(IBtn.new("down", Color.WHITE, 44, func(): queue_free()))
		var tt := _lbl("Sound Tuner", 17, Color.WHITE)
		tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(tt)
		var ph := Control.new()
		ph.custom_minimum_size = Vector2(44, 44)
		top.add_child(ph)
		root.add_child(top)
		var row := HBoxContainer.new()
		var el := _lbl("Equalizer", 15, Color.WHITE)
		el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(el)
		row.add_child(Toggle.new(func(): return bool(CtSettings.g("eq_on")), func():
			CtSettings.set_v("eq_on", not bool(CtSettings.g("eq_on")))
			m.apply_eq()))
		root.add_child(row)
		var pc := _card()
		var pv := VBoxContainer.new()
		pc.add_child(pv)
		var ph2 := HBoxContainer.new()
		var pl := _lbl("Sound Profile", 13, Color.WHITE)
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ph2.add_child(pl)
		_prof = _lbl("", 13, CtMusicUi.DIM)
		ph2.add_child(_prof)
		pv.add_child(ph2)
		_list = VBoxContainer.new()
		_list.visible = false
		pv.add_child(_list)
		for n in CtMusic.PRESETS.keys():
			var nm: String = n
			var b := Button.new()
			b.text = nm
			b.flat = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size.y = 40
			for k in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(k, CtMusicUi.PUR)
			b.pressed.connect(func():
				var arr: Array = CtMusic.PRESETS[nm].duplicate()
				CtSettings.set_v("eq_bands", arr)
				CtSettings.set_v("eq_profile", nm)
				m.apply_eq()
				_list.visible = false)
			_list.add_child(b)
		pc.gui_input.connect(func(e: InputEvent):
			var mb := e as InputEventMouseButton
			if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
				_list.visible = not _list.visible)
		root.add_child(pc)
		var bc := _card()
		var bh := HBoxContainer.new()
		bh.add_theme_constant_override("separation", 0)
		for i in 10:
			bh.add_child(EqBand.new(m, i))
		bc.add_child(bh)
		root.add_child(bc)
		var vc := _card()
		var vv := VBoxContainer.new()
		vv.add_child(_lbl("Volume", 14, Color.WHITE))
		vv.add_child(PSlider.new(func(): return float(CtSettings.g("music_vol")), func(x): m.set_volume(x)))
		vc.add_child(vv)
		root.add_child(vc)
		var fr := HBoxContainer.new()
		fr.add_theme_constant_override("separation", 10)
		var fr2 := HBoxContainer.new()
		fr2.add_theme_constant_override("separation", 10)
		for fx in [["Bass Enhancer", "eq_bass", false, 0], ["Clarity Boost", "eq_clarity", false, 0], ["3D Surround", "eq_surround", false, 0], ["Limiter", "eq_limiter", false, 1], ["Tone", "eq_tone", true, 1]]:
			var key: String = fx[1]
			var cen: bool = fx[2]
			var fc := _card()
			fc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var fv := VBoxContainer.new()
			fv.add_theme_constant_override("separation", 6)
			fv.add_child(FxKnob.new(m, key, cen))
			var tg := Toggle.new(func(): return (int(CtSettings.g(key)) != 50) if cen else (int(CtSettings.g(key)) > 0), func():
				if cen:
					CtSettings.set_v(key, 50 if int(CtSettings.g(key)) != 50 else 75)
				else:
					CtSettings.set_v(key, 0 if int(CtSettings.g(key)) > 0 else 50)
				m.apply_eq())
			tg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			fv.add_child(tg)
			var nl := _lbl(String(fx[0]), 11, Color.WHITE)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			fv.add_child(nl)
			fc.add_child(fv)
			(fr if int(fx[3]) == 0 else fr2).add_child(fc)
		root.add_child(fr)
		root.add_child(fr2)

	func _card() -> PanelContainer:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", CtMusicUi.sbox(CtMusicUi.CARD, 14))
		pc.mouse_filter = Control.MOUSE_FILTER_STOP
		return pc

	func _lbl(t: String, sz: int, col: Color) -> Label:
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", sz)
		l.add_theme_color_override("font_color", col)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return l

	func _process(_dt: float) -> void:
		var t := String(CtSettings.g("eq_profile")) + "  ⌄"
		if _prof.text != t:
			_prof.text = t


class AmbCard extends Control:
	var a: CtAmbient
	var it: Dictionary
	var _sig := -1

	func _init(amb: CtAmbient, item: Dictionary, cb: Callable) -> void:
		a = amb
		it = item
		custom_minimum_size = Vector2(0, 66)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CtUi.tap(self, cb)

	func _process(_dt: float) -> void:
		if not is_visible_in_tree():
			return
		var sg := (1000 if a.is_on(String(it["path"])) else 0) + int(a.volume_of(String(it["path"])) * 100.0)
		if sg != _sig:
			_sig = sg
			queue_redraw()

	func _draw() -> void:
		var path := String(it["path"])
		var on := a.is_on(path)
		var sb := CtMusicUi.sbox(Color(CtMusicUi.RED, 0.16) if on else CtMusicUi.CARD, 16)
		if on:
			sb.set_border_width_all(2)
			sb.border_color = CtMusicUi.RED
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		CtMusicUi.icon(self, "volume" if on else "bars", Vector2(26, size.y / 2.0), 20.0, CtMusicUi.RED if on else CtMusicUi.DIM)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(48, size.y / 2.0 - 2.0), CtMusicUi.fit(f, String(it["name"]), 15, size.x - 58.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		var sub := "Aktif · %d%%" % int(a.volume_of(path) * 100.0) if on else "Mati"
		draw_string(f, Vector2(48, size.y / 2.0 + 16.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CtMusicUi.RED if on else CtMusicUi.DIM)


class AmbSheet extends Control:
	var m: CtMusic
	var it: Dictionary
	var _pct: Label

	func _init(music: CtMusic, item: Dictionary, page: Control) -> void:
		m = music
		it = item
		var path := String(item["path"])
		z_index = 5
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.55)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
		CtUi.tap(dim, func(): queue_free())
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cc)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", CtMusicUi.sbox(CtMusicUi.CARD, 22))
		card.custom_minimum_size.x = minf(420.0, music.get_viewport().get_visible_rect().size.x - 32.0)
		cc.add_child(card)
		var mg := MarginContainer.new()
		for sd in ["left", "right", "top", "bottom"]:
			mg.add_theme_constant_override("margin_" + sd, 20)
		card.add_child(mg)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 14)
		mg.add_child(v)
		v.add_child(CtMusicUi.lbl(String(item["name"]), 22, Color.WHITE))
		v.add_child(CtMusicUi.lbl(CtAmbient.cat_name(String(item["cat"])), 13, CtMusicUi.DIM))
		var r1 := HBoxContainer.new()
		var l1 := CtMusicUi.lbl("Aktif", 16, Color.WHITE)
		l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r1.add_child(l1)
		r1.add_child(Toggle.new(func(): return m.ambient.is_on(path), func():
			if CtAmbient.premium():
				m.ambient.toggle(path)))
		v.add_child(r1)
		var r2 := HBoxContainer.new()
		var l2 := CtMusicUi.lbl("Volume", 16, Color.WHITE)
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(l2)
		_pct = CtMusicUi.lbl("", 14, CtMusicUi.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		_pct.custom_minimum_size.x = 48
		r2.add_child(_pct)
		v.add_child(r2)
		var sl := PSlider.new(func(): return m.ambient.volume_of(path), func(x: float): m.ambient.set_volume(path, x))
		sl.vertical = true
		sl.custom_minimum_size = Vector2(60, 160)
		sl.rel_cb = func(): m.ambient.save_volumes()
		v.add_child(sl)
		var r3 := HBoxContainer.new()
		r3.add_theme_constant_override("separation", 10)
		r3.add_child(CtMusicUi.pill("Hapus", CtMusicUi.RED, func():
			CtDialog.confirm(page, "Hapus ambience?", "%s akan dihapus dari perangkat. Bisa diunduh lagi dari GitHub." % String(item["name"]), "Hapus", func():
				m.ambient.remove(String(item["rel"]))
				queue_free(), true)))
		r3.add_child(CtMusicUi.pill("Tutup", Color.WHITE, func(): queue_free()))
		v.add_child(r3)

	func _process(_dt: float) -> void:
		var t := "%d%%" % int(m.ambient.volume_of(String(it["path"])) * 100.0)
		if _pct != null and _pct.text != t:
			_pct.text = t


class DlRow extends HBoxContainer:
	var a: CtAmbient
	var e: Dictionary
	var _b: Button
	var _key := -1

	func _init(amb: CtAmbient, entry: Dictionary) -> void:
		a = amb
		e = entry
		add_theme_constant_override("separation", 10)
		custom_minimum_size.y = 46
		var n := CtMusicUi.lbl(String(entry["name"]), 15, Color.WHITE)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(n)
		var kb := int(entry["size"]) / 1024
		var sz := CtMusicUi.lbl(("%.1f MB" % (kb / 1024.0)) if kb >= 1024 else "%d KB" % kb, 12, CtMusicUi.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		sz.custom_minimum_size.x = 56
		sz.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(sz)
		_b = CtMusicUi.pill("Unduh", CtMusicUi.RED, func(): a.download(String(e["rel"])), 38.0)
		_b.size_flags_horizontal = Control.SIZE_SHRINK_END
		_b.custom_minimum_size.x = 104
		add_child(_b)

	func _process(_dt: float) -> void:
		var rel := String(e["rel"])
		var st := a.dl_state(rel)
		var pr := a.dl_progress(rel) if st == 1 else -1.0
		var k := st * 1000 + int(pr * 100.0) + 1
		if k == _key:
			return
		_key = k
		_b.disabled = st == 1 or st == 2
		_b.text = ["Unduh", "Antre..." if pr < 0.0 else "%d%%" % int(pr * 100.0), "Terpasang", "Coba lagi"][st]
