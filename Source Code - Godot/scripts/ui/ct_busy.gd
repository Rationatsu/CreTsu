class_name CtBusy
extends CanvasLayer

var _spin: Control


static func open(host: Node, text: String) -> CtBusy:
	var b := CtBusy.new()
	b.layer = 120
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(center)
	var card := PanelContainer.new()
	var sb := CtTheme.box(CtTheme.SHEET, 18)
	sb.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	var spin := Spinner.new()
	spin.custom_minimum_size = Vector2(44, 44)
	spin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(spin)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 180
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", CtTheme.TXT)
	v.add_child(l)
	host.get_tree().root.add_child(b)
	return b


static func close(b: CtBusy) -> void:
	if b != null and is_instance_valid(b):
		b.queue_free()


static func run(host: Node, work: Callable, text := "") -> void:
	var card: CtBusy = CtBusy.open(host, text) if text != "" else null
	if OS.has_feature("web"):
		await host.get_tree().process_frame
		work.call()
	else:
		var id := WorkerThreadPool.add_task(work)
		while not WorkerThreadPool.is_task_completed(id):
			await host.get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(id)
	close(card)


class Spinner:
	extends Control
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var step := int(_t * 12.0)
		for i in 12:
			var dir := Vector2.UP.rotated(TAU * i / 12.0)
			var age := posmod(step - i, 12)
			draw_line(c + dir * 10.0, c + dir * 19.0, Color(CtTheme.TXT, 1.0 - age * 0.07), 3.0, true)
