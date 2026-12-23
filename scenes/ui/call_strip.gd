class_name CallStrip
extends Control
## Every call of a run as a row of little tiles, in order.

var marks: Array[CallMark] = []


func show_marks(list: Array[CallMark]) -> void:
	marks = list
	visible = not marks.is_empty()
	custom_minimum_size = Vector2(0, 34 * ceili(marks.size() / 24.0))
	tooltip_text = "Green: right. Red: certified a fake. Yellow: threw away a real one. Diamond: Double Down."
	queue_redraw()


func _draw() -> void:
	for i in marks.size():
		var m := marks[i]
		var at := Vector2(2 + (i % 24) * 34, 2 + (i / 24) * 34)
		var c := UiTheme.GREEN if m.outcome == GameEnums.Outcome.CORRECT_ROCK or m.outcome == GameEnums.Outcome.CORRECT_FAKE \
			else (UiTheme.RED if m.outcome == GameEnums.Outcome.FALSE_CERTIFY else UiTheme.SUN)
		UiTheme.ink_poly(self, PackedVector2Array([at, at + Vector2(27, 0), at + Vector2(27, 27), at + Vector2(0, 27)]), c, 2.5)
		if m.doubled:
			var o := at + Vector2(13.5, 13.5)
			draw_colored_polygon(PackedVector2Array([o + Vector2(0, -9), o + Vector2(8, 0), o + Vector2(0, 9), o + Vector2(-8, 0)]), Color.WHITE)
