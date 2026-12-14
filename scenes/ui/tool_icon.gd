class_name ToolIcon
extends Control
## Placeholder tool icon drawn in code (GDD §16.2 "Icon"). Unknown tools get
## a generic toolbox.

var tool_id: StringName = &""
var dimmed: bool = false


func _init(id: StringName = &"") -> void:
	tool_id = id
	custom_minimum_size = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var a := 0.45 if dimmed else 1.0
	var metal := Color(0.78, 0.8, 0.84, a)
	var dark := Color(0.2, 0.18, 0.16, a)
	var wood := Color(0.62, 0.42, 0.24, a)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match tool_id:
		&"nail":
			draw_line(p.call(0.25, 0.8), p.call(0.75, 0.2), Color(0.6, 0.36, 0.2, a), s * 0.08)
			draw_line(p.call(0.66, 0.1), p.call(0.86, 0.3), Color(0.5, 0.3, 0.16, a), s * 0.12)
		&"screwdriver":
			draw_line(p.call(0.2, 0.8), p.call(0.45, 0.55), Color(0.85, 0.25, 0.2, a), s * 0.16)
			draw_line(p.call(0.45, 0.55), p.call(0.82, 0.18), metal, s * 0.06)
		&"hammer":
			draw_line(p.call(0.3, 0.85), p.call(0.55, 0.35), wood, s * 0.09)
			draw_colored_polygon(PackedVector2Array([p.call(0.35, 0.25), p.call(0.8, 0.45), p.call(0.7, 0.6), p.call(0.25, 0.4)]), dark)
		&"blade":
			draw_line(p.call(0.2, 0.8), p.call(0.42, 0.58), Color(0.95, 0.75, 0.2, a), s * 0.14)
			draw_colored_polygon(PackedVector2Array([p.call(0.42, 0.58), p.call(0.85, 0.15), p.call(0.55, 0.62)]), metal)
		&"magnifier":
			draw_arc(p.call(0.42, 0.42), s * 0.24, 0.0, TAU, 32, dark, s * 0.06)
			draw_circle(p.call(0.42, 0.42), s * 0.2, Color(0.7, 0.85, 1.0, 0.35 * a))
			draw_line(p.call(0.6, 0.6), p.call(0.85, 0.85), wood, s * 0.1)
		&"uv_flashlight":
			draw_rect(Rect2(p.call(0.15, 0.4), Vector2(s * 0.45, s * 0.2)), dark)
			draw_colored_polygon(PackedVector2Array([p.call(0.6, 0.4), p.call(0.9, 0.2), p.call(0.9, 0.8), p.call(0.6, 0.6)]), Color(0.65, 0.35, 1.0, 0.7 * a))
		&"magnet":
			draw_arc(p.call(0.5, 0.45), s * 0.25, PI, TAU, 24, Color(0.85, 0.2, 0.2, a), s * 0.14)
			draw_line(p.call(0.25, 0.45), p.call(0.25, 0.8), Color(0.85, 0.2, 0.2, a), s * 0.14)
			draw_line(p.call(0.75, 0.45), p.call(0.75, 0.8), Color(0.85, 0.2, 0.2, a), s * 0.14)
			draw_line(p.call(0.25, 0.7), p.call(0.25, 0.8), metal, s * 0.14)
			draw_line(p.call(0.75, 0.7), p.call(0.75, 0.8), metal, s * 0.14)
		_:
			draw_rect(Rect2(p.call(0.15, 0.35), Vector2(s * 0.7, s * 0.45)), Color(0.75, 0.2, 0.2, a))
			draw_rect(Rect2(p.call(0.38, 0.22), Vector2(s * 0.24, s * 0.14)), dark, false, s * 0.05)
