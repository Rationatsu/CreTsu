class_name CtIncident
extends RefCounted

const LOCK := "user://session.lock"
static var hold := false


class IosBar extends Control:
	var value := 0.0:
		set(v):
			value = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(230, 5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var h := size.y
		var rad := int(h * 0.5)
		draw_style_box(CtTheme.box(Color(1, 1, 1, 0.22), rad), Rect2(Vector2.ZERO, size))
		if value > 0.0:
			draw_style_box(CtTheme.box(CtTheme.ACCENT, rad), Rect2(0.0, 0.0, maxf(h, size.x * value), h))


static func arm(id: String, doc_name: String) -> void:
	if id == "":
		return
	var f := FileAccess.open(LOCK, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"id": id, "name": doc_name, "t": int(Time.get_unix_time_from_system())}))
		f.close()


static func clear() -> void:
	if hold:
		return
	if FileAccess.file_exists(LOCK):
		DirAccess.remove_absolute(LOCK)


static func pending() -> Dictionary:
	if not FileAccess.file_exists(LOCK):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(LOCK))
	if d is Dictionary and String((d as Dictionary).get("id", "")) != "":
		return d
	clear()
	return {}


static func ask(host: Node, info: Dictionary, on_recover: Callable, on_cancel := Callable()) -> void:
	var nm := String(info.get("name", ""))
	var msg := "Aplikasi tiba-tiba tertutup / crash. Apakah kamu mau melanjutkannya?\n\nTapi sebelum melanjutkan, biarkan aku recover art kamu dulu ya!"
	if nm != "":
		msg += CtI18n.t("\n\nKarya: ") + nm
	var d := CtDialog._frame(host, "Incident report!", msg, null)
	CtDialog.buttons(d, [
		["Batal", func():
			clear()
			if on_cancel.is_valid():
				on_cancel.call()],
		["Recover", on_recover, "bold"],
	])


static func progress(host: Node, text: String) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 80
	host.get_tree().root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.5)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", CtTheme.box(CtDialog.CARD, 16))
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.add_child(CtDialog.label(text, 15, CtTheme.TXT, true))
	var bar := IosBar.new()
	v.add_child(bar)
	var pct := CtDialog.label("0%", 12, CtTheme.fg(0.55))
	v.add_child(pct)
	card.add_child(CtDialog._pad(v, 28, 22, 28, 20))
	return {"layer": layer, "back": back, "card": card, "bar": bar, "pct": pct, "tw": null}


static func set_progress(p: Dictionary, v: float) -> void:
	var bar: IosBar = p["bar"]
	if not is_instance_valid(bar):
		return
	if p["tw"] != null and (p["tw"] as Tween).is_valid():
		(p["tw"] as Tween).kill()
	var pct: Label = p["pct"]
	var tw := bar.create_tween()
	tw.tween_method(func(x: float):
		bar.value = x
		pct.text = "%d%%" % int(round(x * 100.0)), bar.value, v, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	p["tw"] = tw


static func finish(p: Dictionary) -> void:
	var layer: CanvasLayer = p["layer"]
	if not is_instance_valid(layer):
		return
	var card: Control = p["card"]
	var back: ColorRect = p["back"]
	var tw := card.create_tween()
	tw.tween_method(func(t: float):
		card.modulate.a = 1.0 - t
		back.color.a = 0.5 * (1.0 - t), 0.0, 1.0, 0.25)
	tw.tween_callback(layer.queue_free)
