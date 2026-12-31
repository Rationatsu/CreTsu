class_name CtPerf
extends RefCounted

const NAMES := ["Rendah", "Sedang", "Maksimal"]
const LOW_BATT := 20

static var batt_pct := 100
static var charging := true
static var _applied := -1
static var _tier := -1


static func tier() -> int:
	if _tier < 0:
		var mb := int(OS.get_memory_info().get("physical", 0)) / 1048576
		if mb > 0 and mb <= 2200:
			_tier = 2
		elif CtRenderer.is_low_end():
			_tier = 1
		else:
			_tier = 0
	return _tier


static func chosen() -> int:
	return clampi(int(CtSettings.g("perf_mode")), 0, 2)


static func level() -> int:
	if batt_pct <= LOW_BATT and not charging:
		return 0
	return chosen()


static func limited_by_battery() -> bool:
	return level() == 0 and chosen() > 0


static func flush_ms() -> int:
	return [66, 33, 16][level()]


static func set_battery(pct: int, state: String) -> void:
	batt_pct = pct
	charging = state != "batt"
	apply()


static func fps_cap() -> int:
	var c := int(CtSettings.g("fps_cap"))
	return c if c in [0, 30, 60, 120] else 60


static func apply() -> void:
	var lv := level()
	var cap := fps_cap()
	var key := lv * 1000 + cap
	if key == _applied:
		return
	_applied = key
	var target := cap
	if lv == 0 and (cap == 0 or cap > 30):
		target = 30
	Engine.max_fps = target
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if target == 0 else DisplayServer.VSYNC_ENABLED)


static func ram_mb() -> int:
	return clampi(int(CtSettings.g("ram_mb")), 128, 4096)


static func cache_bytes() -> int:
	return maxi(10, ram_mb() / 25) * 1048576


static func cores() -> int:
	return clampi(int(CtSettings.g("cores")), 1, 8)


static func restart(tree: SceneTree) -> void:
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var act = Engine.get_singleton("AndroidRuntime").getActivity()
		if act != null:
			var it = act.getPackageManager().getLaunchIntentForPackage(act.getPackageName())
			if it != null:
				it.addFlags(0x10008000)
				act.startActivity(it)
	else:
		OS.set_restart_on_exit(true)
	tree.quit()
