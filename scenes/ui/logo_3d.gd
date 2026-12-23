class_name Logo3D
extends Control
## The title as solid 3D letters: ROCK in stone, FAKE in gold paint, with the
## sticker still on.

## Chunky chiselled letters as convex pieces in a box one unit high,
## counter-clockwise. Drawn here because font outlines overlap themselves.
const STEM: Array = [0, 0, 0.28, 0, 0.28, 1, 0, 1]
const LETTERS := {
	"R": [STEM, [0.28, 0.76, 0.5, 0.76, 0.66, 1, 0.28, 1], [0.5, 0.76, 0.54, 0.7, 0.82, 0.66, 0.82, 0.86, 0.66, 1],
		[0.54, 0.7, 0.54, 0.62, 0.66, 0.38, 0.82, 0.52, 0.82, 0.66], [0.28, 0.38, 0.66, 0.38, 0.54, 0.62, 0.28, 0.62], [0.34, 0.39, 0.56, 0, 0.9, 0, 0.66, 0.39]],
	"K": [STEM, [0.28, 0.38, 0.5, 0.52, 0.88, 1, 0.54, 1, 0.28, 0.66], [0.36, 0.43, 0.6, 0, 0.94, 0, 0.56, 0.6]],
	"F": [STEM, [0.28, 0.74, 0.8, 0.74, 0.8, 1, 0.28, 1], [0.28, 0.36, 0.68, 0.36, 0.68, 0.6, 0.28, 0.6]],
	"E": [STEM, [0.28, 0.76, 0.8, 0.76, 0.8, 1, 0.28, 1], [0.28, 0.39, 0.68, 0.39, 0.68, 0.61, 0.28, 0.61], [0.28, 0, 0.8, 0, 0.8, 0.24, 0.28, 0.24]],
	"A": [[0, 0, 0.29, 0, 0.47, 0.7, 0.47, 1, 0.3, 1], [0.47, 0.7, 0.65, 0, 0.94, 0, 0.64, 1, 0.47, 1], [0.34, 0.19, 0.6, 0.19, 0.55, 0.39, 0.39, 0.39]],
}
const RING_OUT: Array = [0.26, 0, 0.64, 0, 0.9, 0.26, 0.9, 0.74, 0.64, 1, 0.26, 1, 0, 0.74, 0, 0.26]
const RING_IN: Array = [0.36, 0.27, 0.54, 0.27, 0.61, 0.36, 0.61, 0.64, 0.54, 0.73, 0.36, 0.73, 0.29, 0.64, 0.29, 0.36]

var _view: SubViewport
var _words: Array[Node3D] = []
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.1
	cam.position = Vector3(0, 0, 10)
	_view.add_child(cam)
	_word("ROCK", &"dark_metallic_lump", Vector3(-3.75, 0.3, 0), 0.13)
	_word("FAKE", &"golden_nugget", Vector3(3.7, -0.25, 0), -0.13)
	resized.connect(_fit)
	_fit()


func _word(text: String, look: StringName, at: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation = Vector3(-0.16, yaw, 0.05 if yaw > 0 else -0.06)
	_view.add_child(root)
	var mesh := _solid(text, 1.62, 0.7)
	# The ink outline is the same word, set out in a ring just behind.
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = UiTheme.INK
	for i in 12:
		var back := MeshInstance3D.new()
		back.mesh = mesh
		back.material_override = ink
		back.position = Vector3(cos(TAU * i / 12.0) * 0.085, sin(TAU * i / 12.0) * 0.085, -0.8)
		root.add_child(back)
	var paint := RockMesh.material_for(look)
	if look == &"dark_metallic_lump":
		paint.set_shader_parameter("col_dark", Color("7b7192"))
		paint.set_shader_parameter("col_mid", Color("c3bdd2"))
		paint.set_shader_parameter("col_light", Color("efeaf6"))
		paint.set_shader_parameter("damage", 0.32)
	else:
		paint.set_shader_parameter("col_mid", UiTheme.SUN)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	root.add_child(node)
	_words.append(root)


static func _pieces(letter: String) -> Array:
	if letter != "O" and letter != "C":
		return LETTERS[letter]
	var out := []
	for i in 8:
		if letter == "C" and i == 2:
			continue
		var a := i * 2
		var b := (i + 1) % 8 * 2
		out.append([RING_OUT[a], RING_OUT[a + 1], RING_OUT[b], RING_OUT[b + 1], RING_IN[b], RING_IN[b + 1], RING_IN[a], RING_IN[a + 1]])
	return out


## The word as one solid mesh, centred on the origin.
static func _solid(text: String, height: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0.5, 0.5, 0.5))
	var at := 0.0
	var wide := -0.08
	for letter in text:
		wide += _advance(letter)
	var half := Vector2(wide, 1.0) / 2.0
	var z := Vector3(0, 0, depth)
	for li in text.length():
		for piece: Array in _pieces(text[li]):
			var pts: Array[Vector3] = []
			for i in range(0, piece.size(), 2):
				var p := (Vector2(float(piece[i]) + at, float(piece[i + 1])) - half) * height
				pts.append(Vector3(p.x, p.y, depth / 2.0))
			st.set_normal(Vector3.BACK)
			for i in range(1, pts.size() - 1):
				for v: Vector3 in [pts[0], pts[i + 1], pts[i]]:
					st.add_vertex(v)
			for i in pts.size():
				var a := pts[i]
				var b := pts[(i + 1) % pts.size()]
				st.set_normal((b - a).cross(Vector3.BACK).normalized())
				for v: Vector3 in [a, b, b - z, a, b - z, a - z]:
					st.add_vertex(v)
		at += _advance(text[li])
	return st.commit()


## F is open at the bottom right, so the next letter tucks in.
static func _advance(letter: String) -> float:
	return 0.76 if letter == "F" else 1.0


func _fit() -> void:
	var px := size * clampf(get_viewport_transform().get_scale().x, 1.0, 2.0)
	_view.size = Vector2i(maxi(2, int(px.x)), maxi(2, int(px.y)))


func _process(delta: float) -> void:
	_t += delta
	for i in _words.size():
		_words[i].rotation.y = (0.16 if i == 0 else -0.16) + sin(_t * 0.8 + i * 2.0) * 0.09
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, size), false)
	var f := UiTheme.heading_font()
	draw_set_transform(size / 2.0, -0.08)
	UiTheme.ink_circle(self, Vector2.ZERO, 44, UiTheme.CORAL, 5)
	draw_string(f, Vector2(-23, 13), "OR", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, UiTheme.PAPER)
	draw_set_transform(Vector2(size.x * 0.865, size.y * 0.84 + sin(_t * 1.4) * 3.0), 0.12)
	draw_rect(Rect2(-74, -22, 148, 44), UiTheme.INK)
	draw_rect(Rect2(-70, -18, 140, 36), UiTheme.PAPER)
	draw_string(f, Vector2(-58, 7), "$4.99 PLASTIC", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiTheme.INK)
	draw_set_transform(Vector2.ZERO)
