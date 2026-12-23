class_name StallBackdrop
extends Control
## The flea market itself: sky, far stalls, bunting, awning and the felt table.
## The light follows the day: 0 morning, 1 afternoon, 2 closing time.

var time_of_day: int = 0:
	set(value):
		time_of_day = clampi(value, 0, 2)
		queue_redraw()
## Where the table starts, as a share of the height. 1 = no table.
var table_line: float = 0.56
## Height of the awning in pixels at the top.
var awning: float = 150.0
## 0 = flat calm, for screens with a lot of reading.
var liveliness: float = 1.0

const SKIES := [
	[Color("7fd0ea"), Color("ffe9c9")],
	[Color("58b7dd"), Color("ffd08a")],
	[Color("4a3b8f"), Color("ff9a76")],
]
const FAR := [Color("8fbfcf"), Color("c9986f"), Color("5a4490")]
const CLOTH := [Color("2f9d8a"), Color("1f7a70"), Color("28506e")]

var _t: float = 0.0
var _tick: float = 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	_tick += delta
	if _tick > 1.0 / 30.0: # the scenery only needs half the frames
		_tick = 0.0
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var sky: Array = SKIES[time_of_day]
	var line := h * table_line
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, line), Vector2(0, line)]),
		PackedColorArray([sky[0], sky[0], sky[1], sky[1]]))
	_sun(w, line)
	_far_stalls(w, line)
	if table_line < 1.0:
		_table(w, h, line)
	_bunting(w)
	if awning > 0.0:
		_awning(w)


func _sun(w: float, line: float) -> void:
	var at := Vector2(w * [0.26, 0.5, 0.74][time_of_day], line * [0.62, 0.42, 0.74][time_of_day])
	var c: Color = [Color("fff6d8"), Color("fff0b0"), Color("ffd9a0")][time_of_day]
	for i in 3:
		draw_circle(at, 70.0 + i * 34.0 + sin(_t * 0.7 + i) * 4.0, Color(c, 0.22), true, -1, true)
	draw_circle(at, 58, c, true, -1, true)


func _far_stalls(w: float, line: float) -> void:
	var far: Color = FAR[time_of_day]
	var x := -40.0
	var i := 0
	while x < w:
		var width := 170.0 + (i * 67) % 90
		var top := line - 120.0 - (i * 41) % 60
		var body := far.darkened(0.06 * (i % 3))
		draw_rect(Rect2(x + 10, top + 34, width - 20, line - top), body)
		var stripes := 6
		for s in stripes:
			var sw := width / stripes
			var c := body.lightened(0.28) if s % 2 == 0 else body.darkened(0.12)
			draw_colored_polygon(PackedVector2Array([Vector2(x + s * sw + 8, top), Vector2(x + (s + 1) * sw + (8 if s < stripes - 1 else -8), top), Vector2(x + (s + 1) * sw, top + 42), Vector2(x + s * sw, top + 42)]), c)
		# Somebody browsing.
		var bob := sin(_t * (1.0 + 0.2 * (i % 4)) + i) * 3.0 * liveliness
		var px := x + width * 0.5 + sin(_t * 0.25 + i * 1.7) * 30.0 * liveliness
		var person := body.darkened(0.28)
		draw_circle(Vector2(px, line - 74 + bob), 15, person, true, -1, true)
		draw_rect(Rect2(px - 19, line - 58 + bob, 38, 70), person)
		x += width + 24.0
		i += 1


func _table(w: float, h: float, line: float) -> void:
	var cloth: Color = CLOTH[time_of_day]
	draw_rect(Rect2(0, line, w, h - line), cloth)
	draw_polygon(PackedVector2Array([Vector2(0, line), Vector2(w, line), Vector2(w, line + 120), Vector2(0, line + 120)]),
		PackedColorArray([cloth.lightened(0.22), cloth.lightened(0.22), cloth, cloth]))
	draw_rect(Rect2(0, line - 5, w, 8), UiTheme.INK)
	# A stitched seam.
	var x := 6.0
	while x < w:
		draw_line(Vector2(x, line + 18), Vector2(x + 16, line + 18), Color(1, 1, 1, 0.3), 3)
		x += 30.0


func _bunting(w: float) -> void:
	var y := awning + 4.0
	var colours := [UiTheme.CORAL, UiTheme.SUN, UiTheme.PAPER, UiTheme.VIOLET, UiTheme.GREEN]
	var last := Vector2(-20, y)
	var n := int(w / 58.0) + 2
	for i in n:
		var u := fmod(i / 9.0, 1.0)
		var sag := 34.0 * 4.0 * u * (1.0 - u)
		var p := Vector2(i * 58.0, y + sag)
		draw_line(last, p, UiTheme.INK, 3, true)
		if time_of_day == 2:
			var glow := 0.75 + 0.25 * sin(_t * 3.0 + i * 1.3)
			draw_circle(p + Vector2(0, 12), 26, Color(1.0, 0.85, 0.45, 0.25 * glow), true, -1, true)
			UiTheme.ink_circle(self, p + Vector2(0, 11), 10, Color(1.0, 0.88, 0.5).lightened(0.3 * glow), 2.5)
		elif i % 9 != 0:
			var sway := sin(_t * 1.8 + i * 0.9) * 5.0 * liveliness
			UiTheme.ink_poly(self, PackedVector2Array([p + Vector2(-16, 1), p + Vector2(16, 1), p + Vector2(sway, 34)]), colours[i % 5], 2.5)
		last = p


func _awning(w: float) -> void:
	var stripe := 80.0
	var n := int(w / stripe) + 1
	for i in n:
		var c := UiTheme.CORAL if i % 2 == 0 else UiTheme.PAPER
		if time_of_day == 2:
			c = c.darkened(0.18).lerp(Color("8a5bb0"), 0.15)
		var x := i * stripe
		draw_rect(Rect2(x, 0, stripe, awning - 26), c)
		draw_circle(Vector2(x + stripe / 2, awning - 28), stripe / 2, UiTheme.INK, true, -1, true)
		draw_circle(Vector2(x + stripe / 2, awning - 31), stripe / 2 - 2, c.darkened(0.07), true, -1, true)
		draw_rect(Rect2(x, 0, stripe, awning - 30), c)
	draw_rect(Rect2(0, awning - 32, w, 4), Color(UiTheme.INK, 0.22))
