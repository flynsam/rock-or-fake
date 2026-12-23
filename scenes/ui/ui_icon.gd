class_name UiIcon
extends Control
## Small drawn symbols for the top bar and cards.

var kind: StringName:
	set(value):
		kind = value
		queue_redraw()
## 0..1: how alive the icon is (flame height, chip shown or empty).
var level: float = 1.0:
	set(value):
		level = value
		queue_redraw()


static func create(icon: StringName, px: int = 40) -> UiIcon:
	var i := UiIcon.new()
	i.kind = icon
	i.custom_minimum_size = Vector2(px, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	var s := minf(size.x, size.y) / 40.0
	draw_set_transform((size - Vector2(40, 40) * s) / 2.0, 0.0, Vector2(s, s))
	paint(self, kind, level)


## Draws into a 40 x 40 box.
static func paint(ci: CanvasItem, icon: StringName, amount: float = 1.0) -> void:
	var c := Vector2(20, 20)
	match icon:
		&"coin":
			UiTheme.ink_circle(ci, c, 17, UiTheme.SUN)
			ci.draw_arc(c, 11, 0, TAU, 24, Color("d98a12"), 2.5, true)
			ci.draw_line(Vector2(20, 13), Vector2(20, 27), Color("d98a12"), 4, true)
		&"hourglass":
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(8, 7), Vector2(32, 7), Vector2(22, 20), Vector2(32, 33), Vector2(8, 33), Vector2(18, 20)]), Color("d8f3fa"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(13, 12), Vector2(27, 12), Vector2(20, 20)]), UiTheme.CORAL)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(12, 31), Vector2(28, 31), Vector2(20, 24)]), UiTheme.CORAL)
			UiTheme.ink_line(ci, Vector2(7, 6), Vector2(33, 6), Color("d39a63"), 4, 2)
			UiTheme.ink_line(ci, Vector2(7, 34), Vector2(33, 34), Color("d39a63"), 4, 2)
		&"box":
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(5, 14), Vector2(35, 14), Vector2(32, 35), Vector2(8, 35)]), UiTheme.CORK)
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(12, 14), Vector2(15, 5), Vector2(25, 4), Vector2(29, 14)]), Color("a9c8f5"))
			ci.draw_line(Vector2(6, 21), Vector2(34, 21), UiTheme.INK, 2, true)
		&"flask":
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(15, 5), Vector2(25, 5), Vector2(25, 16), Vector2(35, 34), Vector2(5, 34), Vector2(15, 16)]), Color("e6fbf3"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(12, 24), Vector2(28, 24), Vector2(32, 32), Vector2(8, 32)]), UiTheme.GREEN)
		&"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + TAU * i / 10.0
				pts.append(c + Vector2(cos(a), sin(a)) * (18.0 if i % 2 == 0 else 8.5))
			UiTheme.ink_poly(ci, pts, UiTheme.SUN)
		&"flame":
			var h := lerpf(0.55, 1.0, amount)
			var outer := UiTheme.CORAL if amount > 0.0 else UiTheme.STONE
			var pts := PackedVector2Array()
			for p: Vector2 in [Vector2(20, 2), Vector2(27, 11), Vector2(32, 16), Vector2(34, 26), Vector2(28, 36), Vector2(12, 36), Vector2(6, 26), Vector2(9, 17), Vector2(14, 19), Vector2(15, 10)]:
				pts.append(Vector2(20 + (p.x - 20) * lerpf(0.85, 1.0, h), 37 - (37 - p.y) * h))
			UiTheme.ink_poly(ci, pts, outer)
			if amount > 0.0:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(20, 37 - 20 * h), Vector2(26, 28), Vector2(24, 34), Vector2(16, 34), Vector2(14, 28)]), UiTheme.SUN)
		&"chip":
			var on := amount > 0.0
			UiTheme.ink_circle(ci, c, 17, UiTheme.VIOLET if on else Color(UiTheme.INK, 0.25))
			if on:
				for i in 6:
					ci.draw_arc(c, 13.5, TAU * i / 6.0, TAU * i / 6.0 + 0.45, 6, Color.WHITE, 5, true)
				ci.draw_circle(c, 9, Color.WHITE, true, -1, true)
				ci.draw_string(UiTheme.heading_font(), Vector2(11.5, 25.5), "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.INK)
		&"warning":
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(20, 4), Vector2(37, 34), Vector2(3, 34)]), UiTheme.SUN)
			ci.draw_line(Vector2(20, 14), Vector2(20, 24), UiTheme.INK, 4, true)
			ci.draw_circle(Vector2(20, 29), 2.4, UiTheme.INK, true, -1, true)
		&"lock":
			ci.draw_arc(Vector2(20, 18), 8, PI, TAU, 16, UiTheme.INK, 5, true)
			UiTheme.ink_poly(ci, PackedVector2Array([Vector2(8, 18), Vector2(32, 18), Vector2(32, 35), Vector2(8, 35)]), UiTheme.SUN)
			ci.draw_circle(Vector2(20, 26), 3, UiTheme.INK, true, -1, true)
