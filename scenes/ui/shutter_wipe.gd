class_name ShutterWipe
extends CanvasLayer
## Screen change: the stall's striped shutter rolls up off the new screen,
## then removes itself.

const SECONDS := 0.5

var _t: float = 0.0
var _cloth: Control


func _ready() -> void:
	layer = 50
	_cloth = Control.new()
	_cloth.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloth.draw.connect(_paint)
	add_child(_cloth)


func _process(delta: float) -> void:
	_t += minf(delta, 0.05) # building the new screen can take one long frame
	if _t >= SECONDS:
		queue_free()
	_cloth.queue_redraw()


func _paint() -> void:
	var s := _cloth.size
	paint_cloth(_cloth, s.x, (s.y + 60.0) * (1.0 - ease(clampf(_t / SECONDS, 0.0, 1.0), 2.4)))


## Striped cloth from the top edge down to `bottom`.
static func paint_cloth(ci: CanvasItem, width: float, bottom: float) -> void:
	var stripe := 80.0
	for i in int(width / stripe) + 1:
		var c := UiTheme.CORAL if i % 2 == 0 else UiTheme.PAPER
		var x := i * stripe
		ci.draw_circle(Vector2(x + stripe / 2, bottom - 40), stripe / 2, UiTheme.INK, true, -1, true)
		ci.draw_circle(Vector2(x + stripe / 2, bottom - 43), stripe / 2 - 2, c.darkened(0.07), true, -1, true)
		ci.draw_rect(Rect2(x, 0, stripe, maxf(0.0, bottom - 42)), c)
