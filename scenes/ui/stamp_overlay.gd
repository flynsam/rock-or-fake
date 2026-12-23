class_name StampOverlay
extends Control
## The decision: a big rubber stamp comes down and leaves its mark.

signal hit

var _t: float = -1.0
var _at: Vector2
var _colour: Color
var _word: String


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func play(word: String, colour: Color, at: Vector2) -> void:
	_word = word
	_colour = colour
	_at = at
	_t = 0.0
	set_process(true)


func clear() -> void:
	_t = -1.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	var before := _t
	_t += delta
	if before < 0.2 and _t >= 0.2:
		hit.emit()
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var f := UiTheme.heading_font()
	if _t >= 0.2:
		var fade := 1.0 - clampf((_t - 0.62) / 0.12, 0.0, 1.0)
		var w := f.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x
		draw_set_transform(_at, -0.14, Vector2.ONE * (1.0 + 0.12 * maxf(0.0, 1.0 - (_t - 0.2) / 0.1)))
		var box := Rect2(-w / 2 - 30, -66, w + 60, 132)
		draw_rect(box, Color(UiTheme.PAPER, 0.93 * fade))
		draw_rect(box, Color(_colour, fade), false, 11)
		draw_rect(box.grow(-15), Color(_colour, fade), false, 4)
		draw_string(f, Vector2(-w / 2, 33), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Color(_colour, fade))
	# The stamp itself: down fast, up slower.
	var up := 0.0
	if _t < 0.2:
		up = (1.0 - ease(_t / 0.2, 3.2)) * 620.0
	elif _t < 0.28:
		up = 0.0
	else:
		up = ease((_t - 0.28) / 0.35, 2.0) * 900.0
	if _t < 0.62:
		draw_set_transform(_at + Vector2(0, -up), -0.14)
		var dark := _colour.darkened(0.3)
		UiTheme.ink_poly(self, PackedVector2Array([Vector2(-38, -250), Vector2(38, -250), Vector2(30, -110), Vector2(-30, -110)]), Color("b8733f"), 6)
		UiTheme.ink_circle(self, Vector2(0, -262), 58, Color("d38f52"), 6)
		UiTheme.ink_poly(self, PackedVector2Array([Vector2(-150, -112), Vector2(150, -112), Vector2(178, -52), Vector2(-178, -52)]), _colour, 6)
		UiTheme.ink_poly(self, PackedVector2Array([Vector2(-184, -54), Vector2(184, -54), Vector2(184, 6), Vector2(-184, 6)]), dark, 6)
	draw_set_transform(Vector2.ZERO)
