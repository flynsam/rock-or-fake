class_name ToolIcon
extends Control
## A tool drawn in code with the ink line (GDD §16.2 "Icon"). The same drawing
## is used small on the pegboard and large when the tool is swung at a rock.
## Unknown tools get a toolbox.

var tool_id: StringName = &""
var dimmed: bool = false


func _init(id: StringName = &"") -> void:
	tool_id = id
	custom_minimum_size = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	draw_set_transform((size - Vector2(s, s)) / 2.0, 0.0, Vector2(s, s) / 100.0)
	paint(self, tool_id, 0.35 if dimmed else 1.0)


## Draws a tool into a 100 x 100 box at the current transform. The working end
## (tip, hammer face, lens) points to the upper right.
static func paint(ci: CanvasItem, id: StringName, a: float = 1.0) -> void:
	var steel := Color(0.84, 0.87, 0.93, a)
	var shine := Color(1, 1, 1, 0.8 * a)
	var wood := Color(0.85, 0.56, 0.3, a)
	var red := Color(UiTheme.CORAL, a)
	var sun := Color(UiTheme.SUN, a)
	match id:
		&"nail":
			var rust := Color(0.78, 0.45, 0.28, a)
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(26, 62), Vector2(38, 74), Vector2(90, 10)]), rust)
			UiTheme.ink_line(ci, Vector2(18, 58), Vector2(42, 82), rust.darkened(0.15), 9)
			ci.draw_line(Vector2(38, 62), Vector2(72, 28), Color(1, 0.8, 0.6, 0.6 * a), 3, true)
		&"screwdriver":
			UiTheme.ink_line(ci, Vector2(48, 52), Vector2(82, 18), steel, 7)
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(76, 14), Vector2(86, 24), Vector2(95, 11), Vector2(89, 5)]), steel)
			UiTheme.ink_line(ci, Vector2(18, 82), Vector2(44, 56), red, 20)
			ci.draw_line(Vector2(18, 76), Vector2(38, 56), Color(1, 1, 1, 0.55 * a), 4, true)
		&"hammer":
			UiTheme.ink_line(ci, Vector2(20, 88), Vector2(58, 34), wood, 11)
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(34, 14), Vector2(48, 6), Vector2(86, 34), Vector2(94, 30), Vector2(98, 44), Vector2(84, 62), Vector2(74, 60), Vector2(74, 52)]), Color(0.52, 0.5, 0.64, a))
			ci.draw_line(Vector2(48, 13), Vector2(82, 39), shine, 4, true)
			UiTheme.ink_line(ci, Vector2(22, 85), Vector2(32, 71), red, 13)
		&"blade":
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(44, 44), Vector2(84, 6), Vector2(94, 10), Vector2(62, 62)]), steel)
			ci.draw_line(Vector2(56, 40), Vector2(84, 13), shine, 3, true)
			UiTheme.ink_line(ci, Vector2(18, 82), Vector2(48, 56), sun, 19)
			for i in 3:
				var p := Vector2(24, 77).lerp(Vector2(42, 61), i / 2.0)
				ci.draw_line(p + Vector2(-5, -6), p + Vector2(5, 6), Color(UiTheme.INK, 0.7 * a), 3, true)
		&"magnifier":
			UiTheme.ink_line(ci, Vector2(18, 84), Vector2(40, 60), wood, 13)
			UiTheme.ink_circle(ci, Vector2(62, 38), 32, sun)
			ci.draw_circle(Vector2(62, 38), 23, Color(UiTheme.INK, a), true, -1, true)
			ci.draw_circle(Vector2(62, 38), 20.5, Color(0.75, 0.93, 1.0, a), true, -1, true)
			ci.draw_arc(Vector2(62, 38), 14, PI * 1.05, PI * 1.45, 12, shine, 5, true)
		&"uv_flashlight":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(66, 20), Vector2(82, 36), Vector2(100, 30), Vector2(72, 0)]), Color(0.72, 0.45, 1.0, 0.75 * a))
			UiTheme.ink_line(ci, Vector2(18, 82), Vector2(54, 46), Color(0.36, 0.3, 0.5, a), 18)
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(44, 40), Vector2(62, 58), Vector2(84, 40), Vector2(62, 18)]), Color(UiTheme.VIOLET, a))
			ci.draw_line(Vector2(56, 24), Vector2(78, 46), Color(0.95, 0.85, 1.0, a), 5, true)
			UiTheme.ink_circle(ci, Vector2(35, 65), 6, sun, 2)
		&"magnet":
			for pass_i in 2:
				var w := 27.0 if pass_i == 0 else 21.0
				var c := Color(UiTheme.INK, a) if pass_i == 0 else red
				ci.draw_arc(Vector2(42, 58), 25, PI * 0.25, PI * 1.25, 28, c, w, true)
				var e := 3.0 if pass_i == 0 else 0.0
				var d := Vector2(1, -1).normalized()
				for p: Vector2 in [Vector2(42, 58) + Vector2(1, 1).normalized() * 25, Vector2(42, 58) + Vector2(-1, -1).normalized() * 25]:
					ci.draw_line(p - d * 2, p + d * (34 + e), c, w, true)
					if pass_i == 1:
						ci.draw_line(p + d * 20, p + d * 34, steel, w, true)
						ci.draw_line(p + d * 19, p + d * 21, Color(UiTheme.INK, a), w, true)
		_:
			UiTheme.ink_line(ci, Vector2(38, 26), Vector2(62, 26), Color(0.36, 0.3, 0.5, a), 6)
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(12, 38), Vector2(88, 38), Vector2(88, 80), Vector2(12, 80)]), red)
