class_name CtBattery
extends Node

const SOUND := "res://assets/sfx/snorcon-low-battery-charge-421814.mp3"
const LOW := 20
const SHOW_S := 3.0
static var instance: CtBattery
static var last_pct := -1
static var last_state := ""

var _layer: CanvasLayer
var _root: Control
var _card: PanelContainer
var _icon: Control
var _title: Label
var _sub: Label
var _sfx: AudioStreamPlayer
var _tw: Tween
var _level := 1.0
var _col := Color("34C759")
var _charged := true
var _low_shown := false
var _plug_shown := false
var _full_shown := false
var _kind := "battery"
var _last_alert := {}


func _ready() -> void:
	instance = self
	_build()
	_poll.call_deferred()
	var t := Timer.new()
	t.wait_time = 20.0
	t.autostart = true
	t.timeout.connect(_poll)
	add_child(t)


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child(_layer)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_root)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(320, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.12, 0.95)
	sb.set_corner_radius_all(22)
	sb.anti_aliasing = true
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	sb.content_margin_left = 16
	sb.content_margin_right = 20
	sb.content_margin_top = 11
	sb.content_margin_bottom = 11
	_card.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon = Control.new()
	_icon.custom_minimum_size = Vector2(42, 22)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	h.add_child(_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title = CtDialog.label("Low Battery", 15, Color.WHITE, true, false)
	_sub = CtDialog.label("", 12, Color(1, 1, 1, 0.6), false, false)
	for l in [_title, _sub]:
		(l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(l as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
		(l as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(l)
	h.add_child(v)
	_card.add_child(h)
	_card.visible = false
	_root.add_child(_card)
	_sfx = AudioStreamPlayer.new()
	var st := load(SOUND) as AudioStream
	if st == null and FileAccess.file_exists(SOUND):
		st = AudioStreamMP3.load_from_buffer(FileAccess.get_file_as_bytes(SOUND))
	_sfx.stream = st
	add_child(_sfx)


func _draw_icon() -> void:
	if _kind == "color":
		var sw := StyleBoxFlat.new()
		sw.bg_color = Color(_col, 1.0)
		sw.set_corner_radius_all(7)
		sw.set_border_width_all(2)
		sw.border_color = Color(1, 1, 1, 0.8)
		sw.anti_aliasing = true
		_icon.draw_style_box(sw, Rect2(0, 0, 42, 22))
		return
	if _kind != "battery":
		var c := Vector2(21, 11)
		_icon.draw_circle(c, 11.0, _col)
		var f := ThemeDB.fallback_font
		var g := "!" if _kind != "info" else "i"
		_icon.draw_string(f, Vector2(0, 17), g, HORIZONTAL_ALIGNMENT_CENTER, 42, 16, Color(1, 1, 1))
		return
	var body := StyleBoxFlat.new()
	body.bg_color = Color(0, 0, 0, 0)
	body.set_border_width_all(2)
	body.border_color = Color(1, 1, 1, 0.55)
	body.set_corner_radius_all(6)
	body.anti_aliasing = true
	_icon.draw_style_box(body, Rect2(0, 1, 37, 20))
	var fw := maxf(4.0, 31.0 * _level)
	var fill := StyleBoxFlat.new()
	fill.bg_color = _col
	fill.set_corner_radius_all(4)
	fill.anti_aliasing = true
	_icon.draw_style_box(fill, Rect2(3, 4, fw, 14))
	_icon.draw_rect(Rect2(39, 7, 3, 8), Color(1, 1, 1, 0.55))
	if _charged:
		_icon.draw_colored_polygon(PackedVector2Array([Vector2(20, 3), Vector2(13, 12), Vector2(18, 12), Vector2(16, 19), Vector2(24, 9), Vector2(19, 9)]), Color(0.1, 0.1, 0.1, 0.9))


var _poll_n := 0
var _jfilter = null


func _poll() -> void:
	if Input.get_mouse_button_mask() != 0:
		return
	_poll_n += 1
	if _poll_n % 3 == 1:
		_check_resources()
	match OS.get_name():
		"Android":
			var r := _read_android()
			if r.is_empty():
				r = _read_sysfs("/sys/class/power_supply/battery")
			_evaluate(r)
		"Windows":
			_poll_windows()
		"Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD":
			var r := {}
			for n in ["BAT0", "BAT1", "battery"]:
				r = _read_sysfs("/sys/class/power_supply/" + n)
				if not r.is_empty():
					break
			_evaluate(r)


func _evaluate(r: Dictionary) -> void:
	if r.is_empty():
		return
	var pct := int(r["pct"])
	var st := String(r["state"])
	last_pct = pct
	last_state = st
	CtPerf.set_battery(pct, st)
	if not bool(CtSettings.g("bat_notify")):
		return
	if st == "batt":
		_plug_shown = false
		_full_shown = false
		if pct >= 0 and pct <= LOW:
			if not _low_shown:
				_low_shown = true
				notify(false, pct)
		elif pct > LOW + 5:
			_low_shown = false
	else:
		_low_shown = false
		if st == "charging" and not _plug_shown:
			_plug_shown = true
			if pct < 100:
				_show("Charging", "%d%% - sedang mengisi daya" % pct, "battery", clampf(float(pct) / 100.0, 0.05, 1.0), Color("34C759"), true)
		var full := st == "full" or pct >= 100
		if full and not _full_shown:
			_full_shown = true
			notify(true, 100)
		elif not full and pct >= 0 and pct < 95:
			_full_shown = false


func _read_android() -> Dictionary:
	if not Engine.has_singleton("AndroidRuntime"):
		return {}
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	if act == null:
		return {}
	if _jfilter == null:
		var cls = JavaClassWrapper.wrap("android.content.IntentFilter")
		if cls != null:
			_jfilter = cls.call("IntentFilter", "android.intent.action.BATTERY_CHANGED")
	if _jfilter != null:
		var filter = _jfilter
		var intent = act.call("registerReceiver", null, filter)
		if intent != null:
			var level: int = intent.getIntExtra("level", -1)
			var scale: int = intent.getIntExtra("scale", 100)
			var status: int = intent.getIntExtra("status", -1)
			var plugged: int = intent.getIntExtra("plugged", 0)
			if level >= 0 and scale > 0:
				var pct := int(round(100.0 * level / scale))
				var state := "batt"
				if status == 5 or (plugged > 0 and pct >= 100):
					state = "full"
				elif status == 2 or status == 4 or plugged > 0:
					state = "charging"
				return {"pct": pct, "state": state}
	var bm = act.getSystemService("batterymanager")
	if bm != null:
		var cap: int = bm.getIntProperty(4)
		if cap > 0:
			var ch: bool = bm.isCharging()
			return {"pct": cap, "state": ("full" if ch and cap >= 100 else ("charging" if ch else "batt"))}
	return {}


func _read_sysfs(dir: String) -> Dictionary:
	var cap := FileAccess.open(dir + "/capacity", FileAccess.READ)
	var sta := FileAccess.open(dir + "/status", FileAccess.READ)
	if cap == null or sta == null:
		return {}
	var pct := int(cap.get_as_text().strip_edges())
	var s := sta.get_as_text().strip_edges().to_lower()
	var state := "batt"
	if s == "full":
		state = "full"
	elif s == "charging" or s == "not charging":
		state = "charging"
	return {"pct": pct, "state": state}


var _thr: Thread
var _win_busy := false


func _poll_windows() -> void:
	if _win_busy:
		return
	_win_busy = true
	_thr = Thread.new()
	_thr.start(func():
		var out := []
		OS.execute("powershell", ["-NoProfile", "-NonInteractive", "-Command",
			"$b=Get-CimInstance Win32_Battery | Select-Object -First 1; if($b){\"$($b.EstimatedChargeRemaining),$($b.BatteryStatus)\"}"], out, true)
		_win_done.call_deferred(out))


func _win_done(out: Array) -> void:
	_thr.wait_to_finish()
	_win_busy = false
	if out.is_empty():
		return
	var p := String(out[0]).strip_edges().split(",")
	if p.size() < 2 or not p[0].is_valid_int() or not p[1].is_valid_int():
		return
	var code := int(p[1])
	var state := "batt"
	if code == 3:
		state = "full"
	elif code == 2 or code >= 6 and code <= 9:
		state = "charging"
	_evaluate({"pct": int(p[0]), "state": state})


static func alert(title: String, sub: String, kind := "error") -> void:
	if instance != null and is_instance_valid(instance):
		instance._alert(title, sub, kind)


func _alert(title: String, sub: String, kind: String) -> void:
	var key := kind + title
	var now := Time.get_ticks_msec()
	if _last_alert.has(key) and now - int(_last_alert[key]) < 120000:
		return
	_last_alert[key] = now
	_show(title, sub, kind, 1.0, Color("FF9500") if kind in ["ram", "storage"] else (Color("0A84FF") if kind == "info" else Color("FF3B30")), false)


func _check_resources() -> void:
	var mi := OS.get_memory_info()
	var phys := float(mi.get("physical", -1))
	var avail := float(mi.get("available", mi.get("free", -1)))
	if phys > 0.0 and avail >= 0.0 and (avail / phys < 0.08 or avail < 250.0 * 1048576.0):
		_alert("RAM hampir penuh", "Tersisa %d MB. Tutup aplikasi lain atau kecilkan kanvas." % int(avail / 1048576.0), "ram")
	var d := DirAccess.open(CtPaths.root())
	if d != null:
		var left := d.get_space_left()
		if left > 0 and left < 300 * 1048576:
			_alert("Penyimpanan hampir penuh", "Tersisa %d MB. Karya bisa gagal tersimpan." % int(left / 1048576), "storage")


func test() -> void:
	notify(not _charged, 100 if not _charged else 15)


func notify(charged: bool, pct: int) -> void:
	_charged = charged
	_show("Charged" if charged else "Low Battery", "Battery is fully charged" if charged else "%d%% remaining" % pct,
		"battery", clampf(float(pct) / 100.0, 0.05, 1.0), Color("34C759") if charged else Color("FF3B30"), charged)


func notify_color(c: Color) -> void:
	_show("Color Copied", "#" + c.to_html(false).to_upper(), "color", 1.0, c, false, false)


func notify_info(title: String, sub: String) -> void:
	_show(title, sub, "info", 1.0, Color("0A84FF"), false, false)


func _show(title: String, sub: String, kind: String, level: float, col: Color, charged: bool, sound := true) -> void:
	_kind = kind
	_charged = charged
	_level = level
	_col = col
	_title.text = title
	_sub.text = sub
	_icon.queue_redraw()
	if sound and _sfx.stream != null:
		_sfx.play()
	if _tw:
		_tw.kill()
	_card.visible = true
	_card.modulate.a = 0.0
	_card.size = Vector2(320, 0)
	await get_tree().process_frame
	var vp := _root.size
	var rest := Vector2(vp.x - _card.size.x - 18.0, vp.y - _card.size.y - 22.0)
	var off := Vector2(vp.x + 10.0, rest.y)
	_card.position = off
	_tw = create_tween()
	_tw.tween_method(func(t: float):
		var k := CtMotion.menu_open(t)
		_card.position = off.lerp(rest, k)
		_card.modulate.a = clampf(t * 3.0, 0.0, 1.0), 0.0, 1.0, 0.4)
	_tw.tween_interval(SHOW_S - 0.7)
	_tw.tween_method(func(t: float):
		_card.position = rest.lerp(off, t * t)
		_card.modulate.a = 1.0 - t, 0.0, 1.0, 0.3)
	_tw.tween_callback(func(): _card.visible = false)
