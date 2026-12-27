class_name CtPin
extends RefCounted

const R := 40.0
const LIFT := 84.0


static func draw(ci: CanvasItem, tip: Vector2, col: Color, top_limit := 0.0) -> void:
	var up := tip.y - LIFT - R - 6.0 >= top_limit
	var c := tip + Vector2(0.0, -LIFT if up else LIFT)
	var dir := 1.0 if up else -1.0
	var edge := Color(0.9, 0.9, 0.9, 1.0)
	ci.draw_circle(c + Vector2(0.0, 3.0), R + 2.0, Color(0, 0, 0, 0.2))
	ci.draw_colored_polygon(PackedVector2Array([tip, c + Vector2(-R * 0.86, dir * R * 0.5), c + Vector2(R * 0.86, dir * R * 0.5)]), edge)
	ci.draw_circle(c, R, edge)
	ci.draw_circle(c, R - 8.0, Color(col, 1.0))
	ci.draw_arc(tip, 8.0, 0.0, TAU, 24, Color(0, 0, 0, 0.85), 3.0)
	ci.draw_arc(tip, 8.0, 0.0, TAU, 24, Color.WHITE, 1.5)
