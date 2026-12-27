class_name CtPad
extends RefCounted

const TYPES := ["Otomatis", "Drawing tablet", "Pen display", "Stylus tablet/HP", "Layar sentuh (jari)", "Mouse"]

const PRESETS := [
	["Wacom Cintiq", ["cintiq", "movink"], 2, 1.0, true, true, true, "wintab"],
	["Wacom", ["wacom", "intuos", "bamboo", "one by"], 1, 1.0, true, true, true, "wintab"],
	["Huion Kamvas", ["kamvas"], 2, 0.9, true, true, true, "winink"],
	["Huion", ["huion", "inspiroy", "giano"], 1, 0.9, true, true, true, "winink"],
	["XP-Pen Artist", ["artist", "innovator"], 2, 0.9, true, true, true, "winink"],
	["XP-Pen", ["xp-pen", "xppen", "xp pen", "deco", "star g"], 1, 0.9, true, true, true, "winink"],
	["Gaomon", ["gaomon"], 1, 0.9, true, true, true, "winink"],
	["Veikk", ["veikk"], 1, 0.9, true, true, true, "winink"],
	["Ugee", ["ugee"], 1, 0.9, true, true, true, "winink"],
	["Parblo", ["parblo"], 1, 0.9, true, true, true, "winink"],
	["Microsoft Surface", ["surface"], 3, 1.0, true, true, true, "winink"],
	["Samsung S Pen", ["s pen", "spen", "samsung", "galaxy tab", "galaxy note"], 3, 1.0, true, true, false, ""],
	["Apple Pencil", ["apple pencil", "ipad"], 3, 1.0, true, true, false, ""],
	["Huawei M-Pencil", ["huawei", "m-pencil", "matepad", "mediapad"], 3, 1.1, true, false, false, ""],
	["Xiaomi Smart Pen", ["xiaomi", "redmi pad", "mi pad", "smart pen"], 3, 1.1, true, false, false, ""],
	["Stylus HP/tablet", ["lenovo", "oppo", "vivo", "realme", "pencil", "stylus"], 3, 1.0, true, false, false, ""],
	["Stylus kapasitif (tanpa tekanan)", ["kapasitif", "capacitive", "universal"], 3, 1.0, false, false, false, ""],
]

static var last_preset := ""
static var _s_pen := false
static var _s_tilt := false
static var _s_eraser := false



static func note_pen(mm: InputEventMouseMotion) -> void:
	if not _s_pen:
		_s_pen = true
		if not bool(CtSettings.g("pad_pen")):
			CtSettings.set_v("pad_pen", true)
	if mm.tilt != Vector2.ZERO and not _s_tilt:
		_s_tilt = true
		if not bool(CtSettings.g("pad_tilt")):
			CtSettings.set_v("pad_tilt", true)
	if mm.pen_inverted and not _s_eraser:
		_s_eraser = true
		if not bool(CtSettings.g("pad_erase")):
			CtSettings.set_v("pad_erase", true)


static func touch_detected() -> bool:
	return DisplayServer.is_touchscreen_available()


static func pen_detected() -> bool:
	return _s_pen or bool(CtSettings.g("pad_pen"))


static func tilt_detected() -> bool:
	return _s_tilt or bool(CtSettings.g("pad_tilt"))


static func eraser_detected() -> bool:
	return _s_eraser or bool(CtSettings.g("pad_erase"))



static func manual_active() -> bool:
	return int(CtSettings.g("pad_type")) != 0


static func manual_pressure() -> bool:
	return manual_active() and bool(CtSettings.g("pad_m_pressure"))


static func manual_eraser() -> bool:
	return manual_active() and bool(CtSettings.g("pad_m_eraser"))


static func pressure_on() -> bool:
	return pen_detected() or manual_pressure()


static func eraser_on() -> bool:
	return eraser_detected() or manual_eraser()


static func type_name() -> String:
	return String(TYPES[clampi(int(CtSettings.g("pad_type")), 0, TYPES.size() - 1)])


static func auto_from_model(model: String) -> String:
	var m := model.strip_edges().to_lower()
	last_preset = ""
	if m == "":
		return ""
	for pr in PRESETS:
		for k in pr[1]:
			if m.contains(String(k)):
				CtSettings.set_v("pad_type", int(pr[2]))
				CtSettings.set_v("pad_m_pressure", bool(pr[4]))
				CtSettings.set_v("pad_m_tilt", bool(pr[5]))
				CtSettings.set_v("pad_m_eraser", bool(pr[6]))
				CtSettings.set_v("pen_curve", float(pr[3]))
				CtSettings.set_v("pen_eraser", bool(pr[6]))
				CtSettings.set_v("pen_auto", true)
				CtSettings.set_v("pen_palm", true)
				var drv := String(pr[7])
				if drv != "" and drivers().has(drv):
					CtSettings.set_v("pad_driver", drv)
					apply_driver()
				last_preset = String(pr[0])
				return last_preset
	return ""


static func sync_manual() -> void:
	if manual_active():
		CtSettings.set_v("pen_eraser", bool(CtSettings.g("pad_m_eraser")))
		CtSettings.set_v("pen_auto", true)



static func drivers() -> Array:
	var out: Array = []
	if DisplayServer.has_method("tablet_get_driver_count"):
		for i in DisplayServer.tablet_get_driver_count():
			out.append(DisplayServer.tablet_get_driver_name(i))
	return out


static func current_driver() -> String:
	if DisplayServer.has_method("tablet_get_current_driver"):
		return DisplayServer.tablet_get_current_driver()
	return ""


static func apply_driver() -> void:
	var drv := String(CtSettings.g("pad_driver"))
	if drv == "" or not DisplayServer.has_method("tablet_set_current_driver"):
		return
	if drivers().has(drv) and current_driver() != drv:
		DisplayServer.tablet_set_current_driver(drv)
