class_name SpecimenArt
extends Control
## The specimen in 3D on a little turntable (GDD §16.4). Drag to spin it.
## Shape and colour come ONLY from the public look, the visual variant and the
## condition, so real specimens and their imitations look identical.
## Also plays the tool animations; damage shows at the moment the tool lands.

signal landed
signal tool_landed(tool_id: StringName, damaged: bool)

const TOOL_TIME := {&"hammer": 0.75, &"nail": 0.8, &"screwdriver": 0.8, &"blade": 0.8, &"magnifier": 1.25, &"uv_flashlight": 1.15, &"magnet": 0.95}
## When in the animation the tool does its thing (share of its time).
const HIT_AT := {&"hammer": 0.42, &"nail": 0.4, &"screwdriver": 0.4, &"blade": 0.4, &"magnifier": 0.3, &"uv_flashlight": 0.3, &"magnet": 0.45}

## Radius of the glass in the magnifier icon (100 x 100 box).
const LENS_RADIUS := 21.0

var appearance_id: StringName = &""
var visual_variant: String = ""
var condition: float = 1.0
## Height of the specimen above its resting place, in pixels (negative = up).
var lift: float = 0.0:
	set(value):
		lift = value
		_place()
## Small unmoving picture (auction lots, collection).
var still: bool = false
var show_turntable: bool = true
## Slow showroom spin (radians per second).
var idle_spin: float = 0.0
## Rays behind the rock after a good reveal (0..1).
var glory: float = 0.0
## The "made of plastic" sticker after a fake is exposed (0..1).
var sticker: float = 0.0
var sticker_text: String = "NOT A ROCK"
var empty_text: String = ""

var _view: SubViewport
var _pivot: Node3D
var _body: MeshInstance3D
var _outline: MeshInstance3D
var _stand: Node3D
var _shade: MeshInstance3D
var _camera: Camera3D
var _paint: ShaderMaterial
var _overlay: Control
var _built_key: String = ""
var _yaw: float = 0.5
var _pitch: float = 0.0
var _spin: float = 0.0
var _dragging: bool = false
var _wobble: float = 0.0
var _squash: float = 0.0
var _t: float = 0.0
# Tool animation
var _tool: StringName = &""
var _tool_t: float = 0.0
var _tool_hit: bool = true
var _tool_damaged: bool = false
var _waiting_condition: float = -1.0


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_DRAG if not still else Control.CURSOR_ARROW
	if still:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	_camera = Camera3D.new()
	_camera.fov = 26.0
	_view.add_child(_camera)
	_camera.look_at_from_position(Vector3(0, 2.55, 6.9), Vector3(0, 0.66 if show_turntable else 0.82, 0))
	if show_turntable:
		_stand = _make_stand()
		_view.add_child(_stand)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	_body = MeshInstance3D.new()
	_pivot.add_child(_body)
	_outline = MeshInstance3D.new()
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/outline.gdshader")
	_outline.material_override = ink
	_pivot.add_child(_outline)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	resized.connect(_fit_view)
	_fit_view()
	_rebuild()
	set_process(not still)


func show_specimen(view: SpecimenView) -> void:
	if view == null:
		show_look(&"", "", 1.0)
	else:
		show_look(view.appearance_id, view.visual_variant, view.condition)


func show_look(look: StringName, variant: String, new_condition: float = 1.0) -> void:
	var same := look == appearance_id and variant == visual_variant
	if same and not _tool_hit and new_condition < condition:
		_waiting_condition = new_condition # shown when the tool lands
		return
	if not same:
		_tool = &""
		_tool_hit = true
		_waiting_condition = -1.0
		glory = 0.0
		sticker = 0.0
	appearance_id = look
	visual_variant = variant
	condition = new_condition
	_rebuild()


## Where the rock sits, in this control's coordinates.
func rock_centre() -> Vector2:
	return Vector2(size.x / 2.0, size.y * (0.47 if show_turntable else 0.53))


func rock_colour() -> Color:
	return RockMesh.colour_for(appearance_id)


## Falls onto the turntable from `height` pixels up.
func drop(height: float = 460.0) -> void:
	_yaw = randf_range(-0.6, 0.9)
	_spin = randf_range(2.0, 5.0)
	lift = -height
	var tween := create_tween()
	tween.tween_property(self, "lift", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_squash = 1.0
		landed.emit())


func play_tool(tool_id: StringName, damaged: bool) -> void:
	_tool = tool_id
	_tool_t = 0.0
	_tool_hit = false
	_tool_damaged = damaged


func is_testing() -> bool:
	return not _tool_hit


## Skips to the end of a running tool animation.
func finish_tool() -> void:
	if not _tool_hit:
		_land_tool()
	_tool = &""


func bump(strength: float = 1.0) -> void:
	_wobble = strength
	_squash = maxf(_squash, strength * 0.6)


# --- Scene ---------------------------------------------------------------------------

func _make_stand() -> Node3D:
	var root := Node3D.new()
	for spec: Array in [[1.56, 0.13, -0.15, UiTheme.INK], [1.51, 0.1, -0.115, Color("b8733f")], [1.44, 0.02, -0.055, Color("e6a766")], [1.27, 0.012, -0.045, Color("d38f52")], [0.72, 0.006, -0.035, Color("a9683b")]]:
		var disc := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = spec[0]
		m.bottom_radius = spec[0]
		m.height = spec[1]
		m.radial_segments = 48
		disc.mesh = m
		disc.position.y = spec[2]
		var flat := StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.albedo_color = spec[3]
		disc.material_override = flat
		root.add_child(disc)
		_shade = disc # the last one is the rock's shadow
	return root


func _fit_view() -> void:
	var px := size * clampf(get_viewport_transform().get_scale().x, 1.0, 2.0) if is_inside_tree() else size
	_view.size = Vector2i(maxi(2, int(px.x)), maxi(2, int(px.y)))
	if still:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_place()


func _rebuild() -> void:
	if _body == null:
		return
	var has := appearance_id != &""
	_pivot.visible = has
	var key := "%s|%s|%d" % [appearance_id, visual_variant, ceili((1.0 - condition) * 7.0) if condition > 0.0 else 99]
	if has and key != _built_key:
		var built := RockMesh.build(appearance_id, visual_variant, condition)
		_body.mesh = built["body"]
		_outline.mesh = built["outline"]
		_paint = RockMesh.material_for(appearance_id)
		_body.material_override = _paint
	_built_key = key
	if _paint != null:
		_paint.set_shader_parameter("damage", clampf(1.0 - condition, 0.0, 0.8) if condition > 0.0 else 0.0)
	if still:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_place()
	queue_redraw()


func _place() -> void:
	if _pivot == null:
		return
	# At this camera about 3.1 units fill the height of the picture.
	_pivot.position.y = -lift * 3.1 / maxf(1.0, size.y)
	_pivot.rotation = Vector3(_pitch, _yaw, sin(_t * 34.0) * 0.12 * _wobble)
	var s := _squash * 0.16 * cos(_t * 22.0)
	_pivot.scale = Vector3(1.0 + s, 1.0 - s, 1.0 + s)
	if _stand != null:
		_stand.rotation.y = _yaw
		_shade.visible = appearance_id != &""
		_shade.scale = Vector3.ONE * clampf(1.0 + lift / 600.0, 0.3, 1.0)


func _process(delta: float) -> void:
	_t += delta
	if not _dragging:
		_yaw += (_spin + idle_spin) * delta
		_spin = move_toward(_spin, 0.0, delta * (2.0 + absf(_spin) * 2.2))
		_pitch = lerpf(_pitch, sin(_t * 0.9) * 0.02, minf(1.0, delta * 5.0))
	_wobble = move_toward(_wobble, 0.0, delta * 2.6)
	_squash = move_toward(_squash, 0.0, delta * 3.2)
	if _tool != &"":
		_tool_t += delta / float(TOOL_TIME.get(_tool, 0.8))
		if not _tool_hit and _tool_t >= float(HIT_AT.get(_tool, 0.4)):
			_land_tool()
		if _tool_t >= 1.0:
			_tool = &""
	var violet := _tool == &"uv_flashlight" and _tool_t > 0.2 and _tool_t < 0.88
	if _paint != null:
		_paint.set_shader_parameter("lamp", Color(0.62, 0.42, 1.0) if violet else Color.WHITE)
	_place()
	queue_redraw()
	_overlay.queue_redraw()


func _land_tool() -> void:
	_tool_hit = true
	if _waiting_condition >= 0.0:
		condition = _waiting_condition
		_waiting_condition = -1.0
		_rebuild()
	if _tool == &"hammer":
		bump(1.0)
	elif _tool_damaged:
		bump(0.7)
	tool_landed.emit(_tool, _tool_damaged)


func _gui_input(event: InputEvent) -> void:
	if still or appearance_id == &"":
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		var move := (event as InputEventMouseMotion).relative
		_yaw += move.x * 0.011
		_pitch = clampf(_pitch + move.y * 0.006, -0.5, 0.7)
		_spin = clampf(move.x * 0.35, -9.0, 9.0)


# --- Drawing -------------------------------------------------------------------------

func _draw() -> void:
	var c := rock_centre()
	if glory > 0.0:
		for i in 14:
			var a := TAU * i / 14.0 + _t * 0.25
			var r := size.length() * 0.62 * glory
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.11) * r, c + Vector2.from_angle(a + 0.11) * r]), Color(UiTheme.SUN, 0.55))
	if appearance_id != &"":
		# The shadow grows as the rock comes down.
		var near := clampf(1.0 + lift / 500.0, 0.25, 1.0)
		var foot := Vector2(size.x / 2.0, size.y * (0.86 if show_turntable else 0.83))
		if not show_turntable:
			draw_set_transform(foot, 0.0, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, size.y * 0.33 * near, Color(UiTheme.INK, 0.3), true, -1, true)
			draw_set_transform(Vector2.ZERO)
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, size), false)
	if appearance_id == &"" and not empty_text.is_empty():
		var f := UiTheme.heading_font()
		var w := f.get_string_size(empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(f, Vector2(c.x - w / 2.0, size.y * 0.36), empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiTheme.INK)


func _draw_overlay() -> void:
	if sticker > 0.0:
		_draw_sticker()
	if _tool != &"":
		_draw_tool()


func _draw_sticker() -> void:
	var f := UiTheme.heading_font()
	var px := int(clampf(size.y * 0.065, 14, 30))
	var w := f.get_string_size(sticker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 1.6
	_overlay.draw_set_transform(rock_centre() + Vector2(size.y * 0.04, size.y * 0.05), -0.16, Vector2.ONE * lerpf(2.4, 1.0, sticker))
	var box := Rect2(-w / 2, -px * 1.1, w, px * 2.2)
	_overlay.draw_rect(box.grow(4), Color(UiTheme.INK, sticker))
	_overlay.draw_rect(box, Color(UiTheme.SUN, sticker))
	_overlay.draw_string(f, Vector2(-w / 2 + px * 0.8, px * 0.36), sticker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(UiTheme.INK, sticker))
	_overlay.draw_set_transform(Vector2.ZERO)


## The tool swings, scrapes, hovers or shines, then leaves.
func _draw_tool() -> void:
	var t := _tool_t
	var c := rock_centre()
	var u := size.y / 100.0
	var scale_px := size.y * 0.0056
	var away := Vector2(60, -40) * u
	var into := clampf(t / 0.2, 0.0, 1.0)
	var out := clampf((t - 0.84) / 0.16, 0.0, 1.0)
	var a := minf(into * 2.0, 1.0 - out)
	var at := c
	var angle := 0.0
	var tip := Vector2(90, 10) # the working end in the icon's 100 x 100 box
	match _tool:
		&"hammer":
			# Raised over the right shoulder, slammed down, bounced off.
			var swing := 0.0
			if t < 0.3:
				swing = lerpf(0.4, 1.0, ease(t / 0.3, 0.4))
			elif t < 0.42:
				swing = lerpf(1.0, 0.0, ease((t - 0.3) / 0.12, 3.0))
			else:
				swing = 0.3 * sin(clampf((t - 0.42) / 0.4, 0, 1) * PI)
			tip = Vector2(20, 88)
			at = c + Vector2(44, 6) * u
			angle = -PI / 2.0 - 0.15 + swing * 1.25
		&"magnifier":
			var g := smoothstep(0.0, 1.0, clampf(t / 0.3, 0, 1))
			at = c + Vector2(cos(t * 7.0) * 12.0, sin(t * 9.0) * 8.0) * u + (1.0 - g) * away + out * away
			scale_px *= 1.6
			tip = Vector2(62, 38)
		&"uv_flashlight":
			at = c + Vector2(-46, 8) * u + (1.0 - into) * Vector2(-40, 20) * u
			angle = 0.62 + sin(t * 8.0) * 0.1
			var dir := Vector2.from_angle(angle - PI / 4.0)
			var side := dir.orthogonal()
			_overlay.draw_colored_polygon(PackedVector2Array([at + side * 5 * u, at - side * 5 * u, at + dir * 95 * u - side * 34 * u, at + dir * 95 * u + side * 34 * u]), Color(0.66, 0.4, 1.0, 0.34 * a))
		&"magnet":
			var g := ease(clampf(t / 0.45, 0, 1), 2.6)
			at = c + Vector2(22, -14) * u + (1.0 - g) * away + out * away + Vector2(sin(t * 60.0) * 1.2 * u if t > 0.45 else 0.0, 0)
			angle = PI
			tip = Vector2(72, 28)
		_:
			# Scrape down across the face, twice.
			var stroke := clampf((t - 0.2) / 0.62, 0.0, 1.0)
			var saw := absf(fmod(stroke * 2.0, 2.0) - 1.0)
			at = c + Vector2(lerpf(-12, 14, saw), lerpf(14, -12, saw)) * u + (1.0 - into) * Vector2(50, 40) * u + out * Vector2(50, 40) * u
			angle = PI + 0.3 + sin(t * 40.0) * 0.03
			if t > 0.2 and t < 0.82:
				for i in 3:
					var p := c + Vector2(lerpf(-12, 14, clampf(saw + i * 0.12, 0, 1)), lerpf(14, -12, clampf(saw + i * 0.12, 0, 1))) * u
					_overlay.draw_circle(p, (2.2 - i * 0.6) * u * 0.5, Color(1, 1, 1, 0.8), true, -1, true)
	_overlay.draw_set_transform_matrix(Transform2D(angle, Vector2(scale_px, scale_px), 0.0, at) * Transform2D(0.0, -tip))
	ToolIcon.paint(_overlay, _tool, a)
	_overlay.draw_set_transform(Vector2.ZERO)
	if _tool == &"magnifier":
		_draw_lens(at, LENS_RADIUS * scale_px, a)


## A round window that shows the rock at double size.
func _draw_lens(at: Vector2, r: float, a: float) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var d := Vector2.from_angle(TAU * i / 40.0) * r
		pts.append(at + d)
		uvs.append((at + d * 0.5) / size)
	_overlay.draw_circle(at, r, Color(0.88, 0.97, 1.0, a), true, -1, true)
	_overlay.draw_colored_polygon(pts, Color(1, 1, 1, a), uvs, _view.get_texture())
