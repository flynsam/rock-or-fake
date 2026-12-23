class_name UiTheme
extends RefCounted
## The look of the whole game (GDD §16.1: absurd, quirky, cozy): a sunny flea
## market drawn with a thick plum ink line. Things are paper, felt, cork and
## painted wood; buttons are chunky blocks that sink when pressed.

const INK := Color("2b2142")
const INK_SOFT := Color("6a5d80")
const PAPER := Color("fff6e3")
const PAPER_DIM := Color("f0e0c4")
const FELT := Color("1f7a70")
const FELT_DARK := Color("155b55")
const CORK := Color("d39a63")
const PEG := Color("3f7f9c")
const CORAL := Color("f2604a")
const SUN := Color("ffc233")
const SKY := Color("8fd6e8")
const GREEN := Color("37b26c")
const RED := Color("e5484d")
const VIOLET := Color("7a5cd6")
const STONE := Color("c9c3d6")
## Money and verdict colours for text on paper.
const GOOD := Color("15803f")
const BAD := Color("c32c36")
## The same for text on dark or busy ground.
const GOOD_BRIGHT := Color("8df5ab")
const BAD_BRIGHT := Color("ff9d92")

static var _heading: FontVariation


static func heading_font() -> Font:
	if _heading == null:
		_heading = FontVariation.new()
		_heading.base_font = ThemeDB.fallback_font
		_heading.variation_embolden = 0.85
	return _heading


static func build(font_size: int = 22) -> Theme:
	var t := Theme.new()
	t.default_font_size = font_size
	t.set_color("font_color", "Label", INK)
	t.set_font("font", "Button", heading_font())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.45))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", block(PAPER, state))
	t.set_stylebox("panel", "PanelContainer", sheet(PAPER))
	t.set_stylebox("panel", "TabContainer", sheet(PAPER))
	t.set_stylebox("tab_selected", "TabContainer", _tab(PAPER))
	t.set_stylebox("tab_unselected", "TabContainer", _tab(STONE))
	t.set_stylebox("tab_hovered", "TabContainer", _tab(PAPER_DIM))
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_color("font_unselected_color", "TabContainer", INK_SOFT)
	t.set_color("font_hovered_color", "TabContainer", INK)
	t.set_font("font", "TabContainer", heading_font())
	t.set_stylebox("fill", "ProgressBar", _bar(SUN))
	t.set_stylebox("background", "ProgressBar", _bar(Color("4a3d6b")))
	t.set_stylebox("panel", "TooltipPanel", sheet(PAPER, 10))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("scroll", "VScrollBar", _grip(Color(INK, 0.15)))
	t.set_stylebox("grabber", "VScrollBar", _grip(Color(INK, 0.5)))
	t.set_stylebox("grabber_highlight", "VScrollBar", _grip(INK))
	t.set_stylebox("grabber_pressed", "VScrollBar", _grip(INK))
	return t


## A chunky painted block, for buttons.
static func block(colour: Color, state: String = "normal", radius: int = 12, margin: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.border_color = INK
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.content_margin_top = margin - 5
	s.content_margin_bottom = margin - 5
	s.shadow_color = INK
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 5)
	match state:
		"hover":
			s.bg_color = colour.lightened(0.25)
		"pressed", "hover_pressed":
			s.bg_color = colour.darkened(0.08)
			s.shadow_offset = Vector2.ZERO
			s.expand_margin_top = -4.0
			s.expand_margin_bottom = 4.0
			s.content_margin_top += 4
			s.content_margin_bottom -= 4
		"disabled":
			s.bg_color = colour.lerp(Color("b9b2c4"), 0.75)
			s.border_color = Color(INK, 0.45)
			s.shadow_color = Color(INK, 0.45)
			s.shadow_offset = Vector2(0, 2)
		"focus":
			s.draw_center = false
			s.border_color = VIOLET
			s.shadow_size = 0
			s.set_expand_margin_all(4)
	return s


## Paints one button in its own colour.
static func paint(b: Button, colour: Color, text_colour: Color = INK) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, block(colour, state))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, text_colour)


## A sheet of something flat with an ink edge.
static func sheet(colour: Color, margin: int = 22, radius: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.border_color = INK
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(INK, 0.35)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 6)
	return s


static func panel(colour: Color, margin: int = 22, radius: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sheet(colour, margin, radius))
	return p


static func label(parent: Node, text: String, size: int = 0, colour: Color = INK, bold: bool = false, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if colour != INK:
		l.add_theme_color_override("font_color", colour)
	if bold:
		l.add_theme_font_override("font", heading_font())
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


static func button(parent: Node, text: String, action: Callable, colour: Color = PAPER, height: int = 56) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	paint(b, colour, INK)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func margins(parent: Control, px: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, px)
	parent.add_child(m)
	return m


static func spacer(parent: Node) -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func _bar(colour: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.border_color = INK
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	return s


static func _grip(colour: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.set_corner_radius_all(4)
	s.content_margin_left = 4
	s.content_margin_right = 4
	return s


static func _tab(colour: Color) -> StyleBoxFlat:
	var s := sheet(colour, 12, 10)
	s.corner_radius_bottom_left = 0
	s.corner_radius_bottom_right = 0
	s.shadow_size = 0
	s.content_margin_left = 24
	s.content_margin_right = 24
	return s


# --- Drawing with the ink line -------------------------------------------------------

static func ink_poly(ci: CanvasItem, points: PackedVector2Array, fill: Color, width: float = 3.0) -> void:
	ci.draw_colored_polygon(points, fill)
	var loop := points.duplicate()
	loop.append(points[0])
	loop.append(points[1])
	ci.draw_polyline(loop, Color(INK, fill.a), width, true)


static func ink_circle(ci: CanvasItem, at: Vector2, r: float, fill: Color, width: float = 3.0) -> void:
	ci.draw_circle(at, r, Color(INK, fill.a), true, -1.0, true)
	ci.draw_circle(at, maxf(0.5, r - width), fill, true, -1.0, true)


## A thick stroke with an ink edge (tool handles, wires).
static func ink_line(ci: CanvasItem, a: Vector2, b: Vector2, fill: Color, width: float, edge: float = 3.0) -> void:
	var d := (b - a).normalized() * edge
	ci.draw_line(a - d, b + d, Color(INK, fill.a), width + edge * 2.0, true)
	ci.draw_line(a, b, fill, width, true)
