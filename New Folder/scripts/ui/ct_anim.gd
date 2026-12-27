class_name CtAnim
extends RefCounted



static func hook(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		if not b.button_down.is_connected(_press.bind(b)):
			b.button_down.connect(_press.bind(b))
			b.button_up.connect(_release.bind(b))


static func _press(b: BaseButton) -> void:
	b.pivot_offset = b.size * 0.5
	b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.9, 0.07)


static func _release(b: BaseButton) -> void:
	b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(b, "scale", Vector2.ONE, 0.2)


static func fade_on_show(c: CanvasItem) -> void:
	c.visibility_changed.connect(func():
		if c.visible and c.is_inside_tree():
			c.modulate.a = 0.0
			c.create_tween().tween_property(c, "modulate:a", 1.0, 0.18))
