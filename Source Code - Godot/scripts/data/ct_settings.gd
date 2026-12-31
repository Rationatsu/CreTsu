class_name CtSettings
extends RefCounted

const LEGACY := "user://settings.cfg"
const VERSION := "V 1.8.140 Release"
const VERSION_FILE := "res://Version/Thxg/file.txt"
const LICENSE_FILE := "res://LICENSES/ProCraft-MIT.txt"


static func _read_text(p: String) -> String:
	return FileAccess.get_file_as_string(p).strip_edges() if FileAccess.file_exists(p) else ""


static func version_info() -> String:
	var t := _read_text(VERSION_FILE)
	return t if t != "" else VERSION


static func version() -> String:
	return version_info().split("\n")[0].strip_edges()


static func license_text() -> String:
	var t := _read_text(LICENSE_FILE)
	return t if t != "" else "MIT License (ProCraft). Teks lengkap: LICENSES/ProCraft-MIT.txt"

const DEFAULTS := {
	"pressure": false, "pressure_off_74": false, "smoothing": 0.2, "hardness": 0.7,
	"fps_cap": 60, "smooth_zoom": true, "checker": true, "show_info": true, "home_list": false, "home_sort": 0,
	"brush_id": "", "qshape": true, "tap2_undo": true, "tap3_redo": true, "pinch_zoom": true, "rotate_view": true,
	"stab_mode": 1, "stab_curve": true, "stab_on": true, "music_mini": true, "music_dir": "", "music_vol": 0.8, "amb_vols": {}, "eq_bands": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "eq_on": true, "eq_bass": 0, "eq_clarity": 0, "eq_surround": 0, "eq_profile": "Flat", "eq_limiter": 0, "eq_tone": 50, "support_last": 0, "liq_mode": 0, "liq_str": 0.5, "grad_kind": 0, "grad_mode": 0, "grad_c2": Color(1, 1, 1, 1), "shape_kind": 0, "shape_fill": false, "txt_size": 96, "txt_space": 0.0, "txt_align": 0, "txt_font": "", "vid_res": 1, "vid_fps": 0, "vid_fmt": 0, "wm_on": true, "wm_pos": 3, "wm_size": 18, "ram_mb": 512, "cores": 4,
	"ui_scale": 1.0, "theme": "default", "lang": "auto",
	"user_name": "", "sig_enabled": true, "sig_x": 0.82, "sig_y": 0.9, "sig_w": 0.22,
	"color_history": [], "palettes": {},
	"sel_mode": 0, "toolbar_pos": 0,
	"tools_layout": 0, "dock_x": 0.5, "dock_y": 0.03, "ui_pct": 1.0,
	"ui_edit": false, "ui_float": false, "pos_side": [], "pos_layers": [], "pos_dock": [], "pos_fab": [], "pos_home": [],
	"ui_bucket": false, "ui_select": true, "ui_transform": false, "ui_anim": true, "ui_layers": true, "ui_side": true, "side_pos": 0, "side_size": 1.0,
	"bucket_tol": 0.25, "keymap": {},
	"export_mode": 1, "export_pictures": true, "export_auto_path": "", "export_last_path": "", "ui_auto": true, "def_canvas": 0,
	"ui_brush": true, "ui_erase": true, "ui_eyedrop": true, "ui_smudge": true, "ui_blur": false, "ui_filter": false,
	"rt_kind": 0, "rt_amount": 0.5, "rt_edge": 0.85, "rt_flow": 0.85, "ref_on": false,
	"tl_fps": 1, "tl_dur": 1, "tl_mode": 1, "tl_quality": 1, "tl_res": 0, "cache_mode": 0, "tl_enabled": true, "bat_notify": true,
	"pen_auto": true, "pen_eraser": true, "pen_palm": true, "pen_curve": 1.0,
	"perf_mode": 1, "gpu_brush": true, "stuffler": 0, "gpu_api": 0, "show_fps": false, "autosave_on": true, "autosave_sec": 300, "undo_limit": 30, "pad_pen": false, "pad_tilt": false, "pad_erase": false, "pad_type": 0, "pad_model": "", "pad_m_pressure": false, "pad_m_tilt": false, "pad_m_eraser": false, "pad_driver": "", "redo_limit": 30,
	"remind_on": true, "remind_name": "", "draw_total_sec": 0.0, "draw_day": "", "draw_day_sec": 0.0, "draw_warned_day": "", "ui_migrated_73": false,
}
static var v: Dictionary = DEFAULTS.duplicate(true)
static var _loaded := false
static var autosave_cb := Callable()


static func g(k: String) -> Variant:
	if not _loaded:
		load_all()
	return v[k]


static func load_all() -> void:
	_loaded = true
	var cf := ConfigFile.new()
	var path := CtPaths.settings_file()
	if cf.load(path) != OK:
		if cf.load(LEGACY) != OK:
			return
	for k in DEFAULTS:
		v[k] = cf.get_value("app", k, DEFAULTS[k])
	var uf := FileAccess.open(CtPaths.username_file(), FileAccess.READ)
	if uf != null:
		v["user_name"] = uf.get_as_text().strip_edges()
	if not bool(v["pressure_off_74"]):
		v["pressure"] = false
		v["pressure_off_74"] = true
		save_all()
	if not bool(v["ui_migrated_73"]):
		for k in ["ui_transform", "ui_bucket", "ui_blur", "ui_filter"]:
			v[k] = false
		v["ui_migrated_73"] = true
		save_all()


static func fmt_duration(sec: float) -> String:
	var t := int(sec)
	return "%d jam %d menit %d detik" % [t / 3600, (t % 3600) / 60, t % 60]


static func save_all() -> void:
	var cf := ConfigFile.new()
	for k in v:
		cf.set_value("app", k, v[k])
	cf.save(CtPaths.settings_file())


static func set_v(k: String, val: Variant) -> void:
	if not _loaded:
		load_all()
	v[k] = val
	save_all()
	if (k == "autosave_on" or k == "autosave_sec") and autosave_cb.is_valid():
		autosave_cb.call()
	if k == "user_name":
		var f := FileAccess.open(CtPaths.username_file(), FileAccess.WRITE)
		if f != null:
			f.store_string(String(val))


static func reset() -> void:
	var keep: String = String(g("user_name"))
	v = DEFAULTS.duplicate(true)
	v["user_name"] = keep
	save_all()


const ONB := "user://onboarded.flag"
const LAST_VER := "user://last_version.txt"


static func update_notice() -> bool:
	var prev := ""
	if FileAccess.file_exists(LAST_VER):
		prev = FileAccess.get_file_as_string(LAST_VER).strip_edges()
	if prev != VERSION:
		var f := FileAccess.open(LAST_VER, FileAccess.WRITE)
		if f != null:
			f.store_string(VERSION)
			f.close()
	if prev == VERSION:
		return false
	if prev == "":
		return onboarded()
	return true


static func onboarded() -> bool:
	return FileAccess.file_exists(ONB)


static func set_onboarded() -> void:
	var f := FileAccess.open(ONB, FileAccess.WRITE)
	if f != null:
		f.store_8(1)


static func restore_offline() -> bool:
	var has_name := false
	var uf := FileAccess.open(CtPaths.username_file(), FileAccess.READ)
	if uf != null:
		has_name = uf.get_as_text().strip_edges() != ""
	var found := has_name or FileAccess.file_exists(CtPaths.settings_file()) or not CtStore.list().is_empty()
	if found:
		_loaded = false
		load_all()
	return found


static func reload() -> void:
	_loaded = false
	load_all()


static func auto_scale() -> float:
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return 1.0
	var short_px := float(mini(win.x, win.y))
	if OS.has_feature("mobile"):
		var dpi := DisplayServer.screen_get_dpi()
		var f := clampf(float(dpi) / 280.0, 0.8, 2.2) if dpi > 0 else short_px / 540.0
		var scr := DisplayServer.screen_get_size()
		var split := win.x < scr.x * 0.95 or win.y < scr.y * 0.85
		return maxf(0.75 if split else 0.5, minf(f, short_px / 400.0))
	return clampf(minf(win.x / 1280.0, win.y / 720.0), 0.75, 2.0)


static func ui_factor() -> float:
	var base := auto_scale() if bool(g("ui_auto")) else 1.0
	return clampf(base * clampf(float(g("ui_pct")), 0.5, 2.0), 0.4, 3.5)


static func apply_scale() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var w := tree.root
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = Vector2i.ZERO
	var f := ui_factor()
	if absf(w.content_scale_factor - f) > 0.001:
		w.content_scale_factor = f


static func apply(canvas: DrawCanvas) -> void:
	if not _loaded:
		load_all()
	CtPerf.apply()
	apply_scale()
	if canvas == null:
		return
	canvas.brush_hardness = float(v["hardness"])
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if v["smooth_zoom"] else CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.queue_redraw()
