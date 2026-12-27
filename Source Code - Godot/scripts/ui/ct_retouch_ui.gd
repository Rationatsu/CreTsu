class_name CtRetouchUi
extends RefCounted


static func open(main, smudge: bool, anchor: Control) -> void:
	var canvas: DrawCanvas = main.canvas
	var p := CtPopup.new()
	p.add_theme_stylebox_override("panel", CtMenu.light_box(22))
	var w := minf(360.0, main.size.x - 16.0)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = w
	v.add_theme_constant_override("separation", 8)
	var title := CtDialog.label("Smudge" if smudge else "Blur", 20, CtTheme.TXT, true, false)
	v.add_child(title)
	if not smudge:
		var kinds := CtUi.segmented(["Gaussian Blur (default)", "Blur Halus"], int(CtSettings.g("rt_kind")), func(i: int):
			CtSettings.set_v("rt_kind", i))
		v.add_child(kinds)
	var g := CtUi.group(v)
	CtUi.slider_row(g, "Ketebalan", 0.0, 1.0, 0.005, main.size_slider.value, func(x: float): return "%.1f px" % main._size_from(x), func(x: float):
		main.size_slider.value = x
		canvas.brush_size = main._size_from(x))
	CtUi.slider_row(g, "Opasitas" if smudge else "Kekuatan", 0.02, 1.0, 0.01, main.op_slider.value, func(x: float): return "%d%%" % int(x * 100.0), func(x: float):
		main.op_slider.value = x
		canvas.brush_opacity = maxf(0.02, x))
	if smudge:
		CtUi.slider_row(g, "Aliran warna", 0.2, 1.0, 0.01, float(CtSettings.g("rt_flow")), func(x: float): return "%d%%" % int(x * 100.0), func(x: float):
			CtSettings.set_v("rt_flow", x))
	else:
		CtUi.slider_row(g, "Tingkat blur", 0.05, 1.0, 0.01, float(CtSettings.g("rt_amount")), func(x: float): return "%d%%" % int(x * 100.0), func(x: float):
			CtSettings.set_v("rt_amount", x))
	CtUi.slider_row(g, "Ukuran area", 0.4, 1.0, 0.01, float(CtSettings.g("rt_edge")), func(x: float): return "%d%%" % int(x * 100.0), func(x: float):
		CtSettings.set_v("rt_edge", x))
	CtUi.button_row(g, "Kembalikan ke default", false, func():
		CtSettings.set_v("rt_kind", 0)
		CtSettings.set_v("rt_amount", 0.5)
		CtSettings.set_v("rt_edge", 0.85)
		CtSettings.set_v("rt_flow", 0.85)
		p.close()
		main._toast("Kembali ke default Gaussian Blur" if not smudge else "Smudge kembali ke default"))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 6
	sc.custom_minimum_size = Vector2(w, minf(430.0, main.size.y - anchor.get_global_rect().end.y - 24.0))
	sc.add_child(v)
	p.add_child(sc)
	main.add_child(p)
	p.popup_hide.connect(p.queue_free)
	p.popup(Rect2i(Vector2i(8, int(anchor.get_global_rect().end.y) + 8), Vector2i(0, 0)))
