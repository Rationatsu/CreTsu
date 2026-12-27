class_name CtSupport
extends RefCounted

const WEEK := 604800


static func maybe_show(host: Node) -> void:
	var last := int(CtSettings.g("support_last"))
	var now := int(Time.get_unix_time_from_system())
	if last != 0 and now - last < WEEK:
		return
	show_dialog(host)


static func show_dialog(host: Node) -> void:
	CtSettings.set_v("support_last", int(Time.get_unix_time_from_system()))
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.z_index = 400
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(cc)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", CtMusicUi.sbox(Color(0.17, 0.17, 0.18, 0.97), 14))
	card.custom_minimum_size.x = 270
	cc.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	card.add_child(v)
	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 16)
	mg.add_theme_constant_override("margin_right", 16)
	mg.add_theme_constant_override("margin_top", 20)
	mg.add_theme_constant_override("margin_bottom", 18)
	v.add_child(mg)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	mg.add_child(tv)
	var t := Label.new()
	t.text = "Terimakasih telah memilih aplikasi ku :D"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 17)
	tv.add_child(t)
	var d := Label.new()
	d.text = "Tolong supportnya ya."
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_font_size_override("font_size", 13)
	d.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	tv.add_child(d)
	var blue := Color("0A84FF")
	v.add_child(_btn("SociaBuzz", blue, false, func():
		OS.shell_open(SettingsDialog.SOCIABUZZ_URL)
		ov.queue_free()))
	v.add_child(_btn("PayPal", blue, false, func():
		OS.shell_open(SettingsDialog.PAYPAL_URL)
		ov.queue_free()))
	v.add_child(_btn("Nanti saja", blue, true, func(): ov.queue_free()))
	host.get_tree().root.add_child(ov)
	ov.modulate.a = 0.0
	await host.get_tree().process_frame
	if not is_instance_valid(card):
		return
	card.pivot_offset = card.size / 2.0
	card.scale = Vector2(1.12, 1.12)
	var tw := ov.create_tween().set_parallel(true)
	tw.tween_property(ov, "modulate:a", 1.0, 0.18)
	tw.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


static func _btn(t: String, col: Color, bold: bool, cb: Callable) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.16)
	sep.custom_minimum_size.y = 1
	box.add_child(sep)
	var b := Button.new()
	b.text = t
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 46
	var pressed := CtMusicUi.sbox(Color(1, 1, 1, 0.12), 0)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover", CtMusicUi.sbox(Color.TRANSPARENT, 0))
	b.add_theme_font_size_override("font_size", 17)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, col)
	if bold:
		var f := SystemFont.new()
		f.font_weight = 700
		b.add_theme_font_override("font", f)
	b.pressed.connect(cb)
	box.add_child(b)
	return box
