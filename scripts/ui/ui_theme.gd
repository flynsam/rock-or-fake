class_name UiTheme
extends RefCounted
## One cozy, slightly ridiculous workshop look for every screen (GDD §16.1):
## warm wood and paper colours, rounded panels, chunky readable buttons.

const BG := Color(0.16, 0.13, 0.12)
const PANEL := Color(0.24, 0.19, 0.16)
const PAPER := Color(0.93, 0.88, 0.76)
const WOOD := Color(0.45, 0.31, 0.2)
const WOOD_HOVER := Color(0.55, 0.39, 0.25)
const WOOD_PRESSED := Color(0.35, 0.24, 0.15)
const TEXT := Color(0.97, 0.94, 0.88)
const GOOD := Color(0.5, 0.95, 0.5)
const BAD := Color(1.0, 0.5, 0.45)
const GOLD := Color(1.0, 0.84, 0.35)


static func build(font_size: int = 22) -> Theme:
	var t := Theme.new()
	t.default_font_size = font_size
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(TEXT, 0.4))
	t.set_stylebox("normal", "Button", _box(WOOD, 10, 12, Color(0.3, 0.2, 0.12)))
	t.set_stylebox("hover", "Button", _box(WOOD_HOVER, 10, 12, GOLD.darkened(0.3)))
	t.set_stylebox("pressed", "Button", _box(WOOD_PRESSED, 10, 12, GOLD))
	t.set_stylebox("disabled", "Button", _box(Color(WOOD, 0.4), 10, 12, Color(0, 0, 0, 0)))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), 10, 12, GOLD))
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, 14, 20, Color(0.38, 0.28, 0.2)))
	t.set_stylebox("panel", "TabContainer", _box(PANEL, 10, 16, Color(0.38, 0.28, 0.2)))
	t.set_stylebox("fill", "ProgressBar", _box(GOLD.darkened(0.15), 6, 0))
	t.set_stylebox("background", "ProgressBar", _box(Color(0, 0, 0, 0.35), 6, 0))
	return t


static func _box(color: Color, radius: int, margin: int, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.set_border_width_all(2)
		s.border_color = border
	return s


## Full-screen background used by every screen.
static func background(parent: Control) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	return bg
