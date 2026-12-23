class_name Pebble
extends Control
## Your assistant: a pebble with googly eyes who says everything the game has
## to tell you. The eyes follow the mouse. Purely cosmetic: Pebble only repeats
## what the player already knows.

enum Mood { CALM, HAPPY, SHOCKED, SMUG, SAD }

var mood: Mood = Mood.CALM
var _t: float = 0.0
var _blink: float = 0.0
var _next_blink: float = 2.0
var _hop: float = 0.0
var _talk: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(150, 130)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func react(new_mood: Mood, talk_seconds: float = 0.9) -> void:
	mood = new_mood
	_talk = talk_seconds
	_hop = 1.0


func _process(delta: float) -> void:
	_t += delta
	_talk = maxf(0.0, _talk - delta)
	_hop = maxf(0.0, _hop - delta * 2.6)
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.14
		_next_blink = randf_range(1.6, 4.5)
	_blink = maxf(0.0, _blink - delta)
	queue_redraw()


func _draw() -> void:
	var foot := Vector2(size.x / 2.0, size.y - 8.0)
	var hop := absf(sin(_hop * PI * 2.0)) * 16.0 * _hop
	var squash := 1.0 + sin(_t * 2.2) * 0.018 + (0.05 * sin(_t * 26.0) if _talk > 0.0 else 0.0) - _hop * 0.04
	draw_set_transform(foot, 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 56, Color(UiTheme.INK, 0.3), true, -1, true)
	var at := foot - Vector2(0, hop)
	draw_set_transform(at, sin(_t * 1.3) * 0.02, Vector2(2.0 - squash, squash))
	var body := PackedVector2Array([Vector2(-52, 0), Vector2(-62, -30), Vector2(-50, -68), Vector2(-20, -92), Vector2(18, -95), Vector2(48, -74), Vector2(61, -38), Vector2(54, 0), Vector2(20, 5), Vector2(-20, 5)])
	UiTheme.ink_poly(self, body, Color("b7b0c9"), 5)
	draw_colored_polygon(PackedVector2Array([Vector2(-48, -66), Vector2(-20, -89), Vector2(17, -92), Vector2(44, -74), Vector2(4, -74)]), Color("ded9e8"))
	draw_colored_polygon(PackedVector2Array([Vector2(51, -2), Vector2(58, -38), Vector2(47, -70), Vector2(38, -30), Vector2(18, 2)]), Color("948bab"))
	for p: Vector2 in [Vector2(-38, -20), Vector2(-28, -12), Vector2(36, -58)]:
		draw_circle(p, 3.2, Color("948bab"), true, -1, true)
	# Eyes.
	var look := (get_global_mouse_position() - (get_global_transform() * (at + Vector2(0, -58)))).limit_length(260.0) / 260.0
	for s: float in [-1.0, 1.0]:
		var e := Vector2(22.0 * s, -57)
		var r := 19.0 if mood == Mood.SHOCKED else 16.0
		UiTheme.ink_circle(self, e, r, Color.WHITE, 3)
		if _blink > 0.0:
			draw_circle(e, r - 2.5, Color("b7b0c9"), true, -1, true)
			draw_line(e - Vector2(r - 3, 0), e + Vector2(r - 3, 0), UiTheme.INK, 4, true)
			continue
		draw_circle(e + look * (r - 8.0), 5.0 if mood == Mood.SHOCKED else 7.0, UiTheme.INK, true, -1, true)
		draw_circle(e + look * (r - 8.0) + Vector2(-2, -3), 2.2, Color.WHITE, true, -1, true)
		if mood == Mood.SMUG:
			draw_line(e + Vector2(-r, -7), e + Vector2(r, -7), UiTheme.INK, 5, true)
		elif mood == Mood.SAD:
			draw_line(e + Vector2(-r, -8 + 8 * s), e + Vector2(r, -8 - 8 * s) + Vector2(0, 0), UiTheme.INK, 4, true)
	# Mouth.
	var m := Vector2(0, -29)
	if _talk > 0.0 or mood == Mood.SHOCKED:
		var open := 6.0 + (absf(sin(_t * 17.0)) * 7.0 if _talk > 0.0 else 5.0)
		draw_set_transform_matrix(Transform2D(0.0, Vector2(1.3, open / 10.0), 0.0, at + m))
		draw_circle(Vector2.ZERO, 10, UiTheme.INK, true, -1, true)
		draw_circle(Vector2(0, 4), 6, UiTheme.CORAL, true, -1, true)
	elif mood == Mood.SAD:
		draw_arc(m + Vector2(0, 10), 12, PI * 1.2, PI * 1.8, 12, UiTheme.INK, 4, true)
	else:
		draw_arc(m + Vector2(0, -8), 14, PI * 0.2, PI * 0.8, 12, UiTheme.INK, 4, true)
