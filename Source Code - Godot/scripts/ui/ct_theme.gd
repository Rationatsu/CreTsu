class_name CtTheme
extends RefCounted

static var BAR := Color(0.110, 0.110, 0.110, 0.90)
static var PANEL := Color(0.149, 0.149, 0.149, 0.97)
static var ROW := Color(1, 1, 1, 0.05)
static var ROW_SEL := Color("0A84FF")
static var ROW_PICK := Color("2C5281")
static var ROW_OWNER := Color("2C5281")
static var INK := Color("C7C7C7")
static var INK_DIM := Color("808080")
static var MENU := Color(0.149, 0.149, 0.149, 0.97)
static var MENU_EDGE := Color(1, 1, 1, 0.0)
static var DANGER := Color("FF453A")
static var ACCENT := Color("0A84FF")
static var SWIPE := Color("3F3F3F")
static var TXT := Color.WHITE
static var SHEET := Color("1C1C1E")
static var CARD := Color("2B2B2D")
static var GROUP := Color("2C2C2E")
static var CANVAS_BG := Color(0.13, 0.13, 0.14)
static var GALLERY_BG := Color(0.125, 0.125, 0.125)
static var current := "dark"

const THEME_IDS := ["default", "light", "aquatic"]
const THEME_NAMES := ["Default (Gelap · Sistem)", "Terang", "Blue Aquatic Dark"]


static func fg(a: float) -> Color:
	return Color(TXT.r, TXT.g, TXT.b, a)


static func apply(id: String) -> void:
	var t := id
	if t == "default":
		t = "dark"
		if DisplayServer.is_dark_mode_supported() and not DisplayServer.is_dark_mode():
			t = "light"
	current = t
	match t:
		"light":
			BAR = Color(0.96, 0.96, 0.97, 0.94)
			PANEL = Color(0.97, 0.97, 0.98, 0.98)
			ROW = Color(0, 0, 0, 0.05)
			ROW_PICK = Color("BBD6FA")
			ROW_OWNER = Color("BBD6FA")
			INK = Color("3A3A3C")
			INK_DIM = Color("8E8E93")
			MENU = Color(0.97, 0.97, 0.98, 0.98)
			MENU_EDGE = Color(0, 0, 0, 0.0)
			ACCENT = Color("007AFF")
			ROW_SEL = Color("007AFF")
			SWIPE = Color("D1D1D6")
			TXT = Color("1C1C1E")
			SHEET = Color("F2F2F7")
			CARD = Color("FFFFFF")
			GROUP = Color("FFFFFF")
			CANVAS_BG = Color(0.86, 0.86, 0.88)
			GALLERY_BG = Color(0.93, 0.93, 0.95)
		"aquatic":
			BAR = Color(0.03, 0.12, 0.16, 0.92)
			PANEL = Color(0.04, 0.16, 0.21, 0.97)
			ROW = Color(0.6, 0.95, 1, 0.06)
			ROW_PICK = Color("12556B")
			ROW_OWNER = Color("12556B")
			INK = Color("B8E6EE")
			INK_DIM = Color("5F8E98")
			MENU = Color(0.04, 0.16, 0.21, 0.98)
			MENU_EDGE = Color(0, 0, 0, 0.0)
			ACCENT = Color("19C8DC")
			ROW_SEL = Color("0F8FA3")
			SWIPE = Color("1E4A57")
			TXT = Color("E8FBFF")
			SHEET = Color("08242D")
			CARD = Color("0E3541")
			GROUP = Color("0E3541")
			CANVAS_BG = Color(0.03, 0.10, 0.13)
			GALLERY_BG = Color(0.03, 0.11, 0.14)
		_:
			BAR = Color(0.110, 0.110, 0.110, 0.90)
			PANEL = Color(0.149, 0.149, 0.149, 0.97)
			ROW = CtTheme.fg(0.05)
			ROW_PICK = Color("2C5281")
			ROW_OWNER = Color("2C5281")
			INK = Color("C7C7C7")
			INK_DIM = Color("808080")
			MENU = Color(0.149, 0.149, 0.149, 0.97)
			MENU_EDGE = CtTheme.fg(0.0)
			ACCENT = Color("007AFF")
			ROW_SEL = Color("007AFF")
			SWIPE = Color("3F3F3F")
			TXT = Color.WHITE
			SHEET = Color("1C1C1E")
			CARD = Color("2B2B2D")
			GROUP = Color("2C2C2E")
			CANVAS_BG = Color(0.13, 0.13, 0.14)
			GALLERY_BG = Color(0.125, 0.125, 0.125)
	RenderingServer.set_default_clear_color(CANVAS_BG)
	CtMenu.PANEL = Color(MENU, 1.0)
	CtMenu.TEXT = TXT
	CtMenu.TEXT_DIM = fg(0.3)
	CtDialog.CARD = CARD
	CtDialog.LINE = fg(0.14)
	CtUi.GROUP = GROUP
	CtUi.SEP = fg(0.1)
	CtUi.DIM = fg(0.5)
	Gallery.BG = GALLERY_BG


static var _icons := {}
static var _circle: ImageTexture
static var _blank: ImageTexture


static func icon(icon_name: String) -> Texture2D:
	if not _icons.has(icon_name):
		_icons[icon_name] = load("res://assets/icons/%s.svg" % icon_name)
	return _icons[icon_name]


static func center_icon_btn(b: Button) -> void:
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.text = ""
	b.clip_text = true
	b.add_theme_constant_override("h_separation", 0)
	for st in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var sb: StyleBox = b.get_theme_stylebox(st) if not b.has_theme_stylebox_override(st) else b.get_theme_stylebox(st)
		if sb is StyleBoxFlat:
			sb = sb.duplicate()
			(sb as StyleBoxFlat).content_margin_left = 0
			(sb as StyleBoxFlat).content_margin_right = 0
			(sb as StyleBoxFlat).content_margin_top = 0
			(sb as StyleBoxFlat).content_margin_bottom = 0
			b.add_theme_stylebox_override(st, sb)


static func blank_icon() -> ImageTexture:
	if _blank == null:
		_blank = ImageTexture.create_from_image(Image.create(20, 20, false, Image.FORMAT_RGBA8))
	return _blank


static func box(c: Color, radius := 8, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.anti_aliasing = true
	return s


static func circle_tex() -> ImageTexture:
	if _circle == null:
		var d := 28
		var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
		for y in d:
			for x in d:
				var t := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(d / 2.0, d / 2.0))
				img.set_pixel(x, y, Color(1, 1, 1, clampf(d / 2.0 - t, 0.0, 1.0)))
		_circle = ImageTexture.create_from_image(img)
	return _circle


static func blend_code(blend_id: int) -> String:
	if blend_id == 0:
		return "N"
	var n: String = CtLayer.BLEND_NAMES[blend_id]
	if n in ["Darken", "Shade", "Lighten", "Subtract", "Divide", "Saturation"]:
		return n.substr(0, 2)
	var words := n.split(" ")
	if words.size() == 1:
		return n.substr(0, 1)
	return words[0].substr(0, 1) + words[1].substr(0, 1).to_lower()


static func make_theme() -> Theme:
	var t := Theme.new()
	var f := load("res://assets/fonts/Inter-Regular.ttf") as Font
	var fb := load("res://assets/fonts/Inter-SemiBold.ttf") as Font
	t.default_font = f
	t.default_font_size = 15
	t.set_font("font", "Button", fb)
	t.set_font_size("font_size", "Button", 15)
	t.set_color("font_color", "Label", INK)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		var col := INK
		if c == "font_hover_color" or c == "font_pressed_color": col = TXT
		if c == "font_disabled_color": col = INK_DIM
		t.set_color(c, "Button", col)
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		t.set_color(c, "Button", INK if c == "icon_normal_color" else TXT)
	t.set_color("icon_disabled_color", "Button", INK_DIM)
	t.set_stylebox("normal", "Button", box(CtTheme.fg(0.0), 10))
	t.set_stylebox("hover", "Button", box(CtTheme.fg(0.08), 10))
	t.set_stylebox("pressed", "Button", box(CtTheme.fg(0.16), 10))
	t.set_stylebox("disabled", "Button", box(CtTheme.fg(0.0), 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_constant("h_separation", "Button", 8)
	t.set_stylebox("panel", "PopupPanel", box(MENU, 16, MENU_EDGE, 1))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 14))
	t.set_stylebox("normal", "LineEdit", box(CtTheme.fg(0.08), 8))
	t.set_stylebox("focus", "LineEdit", box(CtTheme.fg(0.12), 8, ACCENT, 1))
	t.set_color("font_color", "LineEdit", TXT)
	t.set_stylebox("separator", "HSeparator", box(CtTheme.fg(0.1), 0))
	t.set_constant("separation", "HSeparator", 6)
	var track := box(CtTheme.fg(0.16), 6)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := box(CtTheme.fg(0.9), 6)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", circle_tex())
	t.set_icon("grabber_highlight", "HSlider", circle_tex())
	t.set_icon("grabber_disabled", "HSlider", circle_tex())
	var sb := box(CtTheme.fg(0.0), 3)
	t.set_stylebox("scroll", "VScrollBar", sb)
	t.set_stylebox("grabber", "VScrollBar", box(CtTheme.fg(0.18), 3))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(CtTheme.fg(0.3), 3))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(CtTheme.fg(0.4), 3))
	var sheet := box(SHEET, 20)
	sheet.content_margin_left = 12
	sheet.content_margin_right = 12
	sheet.content_margin_top = 12
	sheet.content_margin_bottom = 12
	sheet.shadow_color = Color(0, 0, 0, 0.35)
	sheet.shadow_size = 18
	for wn in ["Window", "AcceptDialog", "ConfirmationDialog", "FileDialog"]:
		t.set_stylebox("embedded_border", wn, sheet)
		t.set_stylebox("embedded_unfocused_border", wn, sheet)
		t.set_color("title_color", wn, TXT)
		t.set_font("title_font", wn, fb)
		t.set_constant("title_height", wn, 40)
	t.set_stylebox("panel", "PopupMenu", box(MENU, 14))
	t.set_stylebox("hover", "PopupMenu", box(CtTheme.fg(0.08), 8))
	t.set_color("font_color", "PopupMenu", TXT)
	t.set_color("font_hover_color", "PopupMenu", TXT)
	t.set_constant("v_separation", "PopupMenu", 10)
	t.set_stylebox("panel", "ItemList", box(GROUP, 12))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("selected", "ItemList", box(ACCENT, 8))
	t.set_stylebox("selected_focus", "ItemList", box(ACCENT, 8))
	t.set_stylebox("hovered", "ItemList", box(CtTheme.fg(0.08), 8))
	t.set_color("font_color", "ItemList", INK)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_stylebox("normal", "OptionButton", box(CtTheme.fg(0.08), 10))
	t.set_stylebox("hover", "OptionButton", box(CtTheme.fg(0.12), 10))
	t.set_stylebox("pressed", "OptionButton", box(CtTheme.fg(0.16), 10))
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	t.set_stylebox("normal", "LineEdit", box(CtTheme.fg(0.08), 10))
	t.set_stylebox("up_background", "SpinBox", box(CtTheme.fg(0.0), 6))
	t.set_stylebox("down_background", "SpinBox", box(CtTheme.fg(0.0), 6))
	t.set_stylebox("panel", "Tree", box(GROUP, 12))
	t.set_stylebox("selected", "Tree", box(ACCENT, 8))
	t.set_stylebox("selected_focus", "Tree", box(ACCENT, 8))
	return t
