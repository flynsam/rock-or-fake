class_name RockMesh
extends RefCounted
## Builds the 3D rocks in code. Shape and colour depend ONLY on the public look,
## the visual variant and the condition, so a real specimen and its imitation
## are always the same model.

const OUTLINE := 0.03

## look id -> [dark, mid, light, glint amount, glint power, inner glow]
const PAINT := {
	&"clear_crystal_cluster": [Color("6f7fd6"), Color("a9c8f5"), Color("effaff"), 0.95, 18.0, 0.35],
	&"golden_nugget": [Color("b3601a"), Color("f0a827"), Color("ffe27a"), 1.0, 14.0, 0.0],
	&"black_glassy_chunk": [Color("1d1836"), Color("3b3168"), Color("7a6cc4"), 1.0, 9.0, 0.0],
	&"dark_metallic_lump": [Color("433f55"), Color("74728c"), Color("b9bccd"), 0.85, 10.0, 0.0],
	&"pale_rhomb": [Color("cf7f92"), Color("f6b9ae"), Color("ffeedd"), 0.7, 20.0, 0.3],
}
const FALLBACK := [Color("5f6f5a"), Color("93a884"), Color("d3e0b8"), 0.5, 16.0, 0.0]


static func material_for(look: StringName) -> ShaderMaterial:
	var p: Array = PAINT.get(look, FALLBACK)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rock.gdshader")
	m.set_shader_parameter("col_dark", p[0])
	m.set_shader_parameter("col_mid", p[1])
	m.set_shader_parameter("col_light", p[2])
	m.set_shader_parameter("glint_amount", p[3])
	m.set_shader_parameter("glint_power", p[4])
	m.set_shader_parameter("inner_glow", p[5])
	return m


static func colour_for(look: StringName) -> Color:
	return PAINT.get(look, FALLBACK)[1]


## {"body": ArrayMesh, "outline": ArrayMesh}: standing on y = 0, about 2 units tall.
static func build(look: StringName, variant: String, condition: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(variant + String(look))
	var parts: Array[PackedVector3Array] = []
	if condition <= 0.0:
		return _finish(_rubble(rng), false)
	match look:
		&"clear_crystal_cluster":
			parts = _crystals(rng)
		&"golden_nugget":
			parts = _cubes(rng)
		&"black_glassy_chunk":
			parts = [_cut_ball(rng, 1.0, 13, 0.62, 0.86, 2)]
		&"dark_metallic_lump":
			parts = _lumps(rng)
		&"pale_rhomb":
			parts = _rhombs(rng)
		_:
			parts = [_cut_ball(rng, 1.0, 8, 0.75, 0.95, 2)]
	_fit(parts)
	# Every step of damage knocks a flat chip off.
	for i in ceili((1.0 - condition) * 7.0):
		var n := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.1, 1.0), rng.randf_range(0.0, 1.0)).normalized()
		var keep := rng.randf_range(0.62, 0.74)
		for k in parts.size():
			parts[k] = _slice(parts[k], n, _reach(parts, n) * keep + 0.18)
	return _finish(parts, true)


# --- Shapes ------------------------------------------------------------------------

static func _crystals(rng: RandomNumberGenerator) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	out.append(_prism(Vector3(0, -0.1, 0), Vector3(rng.randf_range(-0.1, 0.1), 1, 0).normalized(), 0.36, 1.35, 0.5, rng))
	var count := 7
	for i in count:
		var a := TAU * i / count + rng.randf_range(-0.25, 0.25)
		var lean := rng.randf_range(0.45, 0.95)
		var dir := Vector3(cos(a) * lean, 1.0, sin(a) * lean).normalized()
		out.append(_prism(Vector3(cos(a), 0, sin(a)) * 0.22, dir, rng.randf_range(0.17, 0.27), rng.randf_range(0.55, 1.1), 0.32, rng))
	return out


static func _cubes(rng: RandomNumberGenerator) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	out.append(_box(Vector3(0.95, 0.9, 0.95), Basis.from_euler(Vector3(0.18, 0.5, 0.1)), Vector3.ZERO))
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)
		var s := rng.randf_range(0.42, 0.72)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0, TAU), rng.randf_range(-0.6, 0.6)))
		out.append(_box(Vector3(s, s, s), b, Vector3(cos(a) * 0.5, rng.randf_range(-0.25, 0.4), sin(a) * 0.5)))
	return out


static func _lumps(rng: RandomNumberGenerator) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = [_cut_ball(rng, 0.8, 5, 0.85, 0.95, 2)]
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var ball := _cut_ball(rng, rng.randf_range(0.36, 0.52), 4, 0.82, 0.95, 1)
		var at := Vector3(cos(a) * 0.62, rng.randf_range(-0.2, 0.42), sin(a) * 0.55)
		for k in ball.size():
			ball[k] += at
		out.append(ball)
	return out


static func _rhombs(rng: RandomNumberGenerator) -> Array[PackedVector3Array]:
	var skew := Basis(Vector3(1, 0, 0), Vector3(0.42, 0.92, 0.1), Vector3(0.12, 0, 1))
	var out: Array[PackedVector3Array] = []
	out.append(_box(Vector3(1.35, 0.95, 0.95), Basis(Vector3.UP, 0.35) * skew, Vector3.ZERO))
	out.append(_box(Vector3(0.6, 0.55, 0.55), Basis(Vector3.UP, rng.randf_range(0.6, 1.1)) * skew, Vector3(-0.6, -0.2, 0.42)))
	out.append(_box(Vector3(0.42, 0.42, 0.42), Basis(Vector3.UP, rng.randf_range(-0.4, 0.2)) * skew, Vector3(0.45, 0.52, 0.15)))
	return out


static func _rubble(rng: RandomNumberGenerator) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for i in 17:
		var r := rng.randf_range(0.1, 0.3)
		var piece := _cut_ball(rng, r, 7, 0.45, 0.8, 1)
		var a := rng.randf_range(0, TAU)
		var at := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 0.95
		at.y = r * 0.5 + maxf(0.0, 0.4 - at.length()) * 0.7
		for k in piece.size():
			piece[k] += at
		out.append(piece)
	return out


static func _prism(base: Vector3, dir: Vector3, radius: float, length: float, tip: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var side := dir.cross(Vector3.FORWARD).normalized()
	var up := dir.cross(side).normalized()
	var turn := rng.randf_range(0, TAU)
	var peak := base + dir * (length + tip) + side * rng.randf_range(-0.3, 0.3) * radius
	var out := PackedVector3Array()
	for i in 6:
		var a := turn + TAU * i / 6.0
		var b := turn + TAU * (i + 1) / 6.0
		var ra := (side * cos(a) + up * sin(a)) * radius
		var rb := (side * cos(b) + up * sin(b)) * radius
		var p0 := base + ra * 0.85
		var p1 := base + rb * 0.85
		var p2 := base + dir * length + ra
		var p3 := base + dir * length + rb
		out.append_array([p0, p1, p2, p1, p3, p2, p2, p3, peak, base, p0, p1])
	return out


static func _box(size: Vector3, basis: Basis, at: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			var q: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				q.append(basis * ((n + u * c.x + v * c.y) * size * 0.5) + at)
			out.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	return out


## A ball with flat facets sliced off it.
static func _cut_ball(rng: RandomNumberGenerator, radius: float, cuts: int, near: float, far: float, detail: int) -> PackedVector3Array:
	var tris := _icosahedron()
	for i in detail:
		tris = _split(tris)
	for i in tris.size():
		tris[i] = tris[i].normalized() * radius
	for i in cuts:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		tris = _slice(tris, n, radius * rng.randf_range(near, far))
	return tris


static func _icosahedron() -> PackedVector3Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var out := PackedVector3Array()
	for i: int in [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
			3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]:
		out.append(v[i].normalized())
	return out


static func _split(tris: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		var ab := ((a + b) / 2.0).normalized()
		var bc := ((b + c) / 2.0).normalized()
		var ca := ((c + a) / 2.0).normalized()
		out.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
	return out


## Presses everything beyond a plane flat onto it.
static func _slice(tris: PackedVector3Array, n: Vector3, d: float) -> PackedVector3Array:
	var out := tris.duplicate()
	for i in out.size():
		var over := out[i].dot(n) - d
		if over > 0.0:
			out[i] -= n * over
	return out


static func _reach(parts: Array[PackedVector3Array], n: Vector3) -> float:
	var best := 0.0
	for p in parts:
		for v in p:
			best = maxf(best, v.dot(n))
	return best


## Scales to a common size, centred, standing on the table.
static func _fit(parts: Array[PackedVector3Array]) -> void:
	var box := AABB(parts[0][0], Vector3.ZERO)
	for p in parts:
		for v in p:
			box = box.expand(v)
	var s := minf(1.75 / box.size.y, 2.1 / maxf(box.size.x, box.size.z))
	var c := box.get_center()
	for k in parts.size():
		var p := parts[k]
		for i in p.size():
			p[i] = Vector3(p[i].x - c.x, p[i].y - box.position.y, p[i].z - c.z) * s
		parts[k] = p


static func _finish(parts: Array[PackedVector3Array], _whole: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := SurfaceTool.new()
	line.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		var centre := Vector3.ZERO
		for v in p:
			centre += v
		centre /= maxi(1, p.size())
		var smooth := {}
		var faces: Array[PackedVector3Array] = []
		var normals := PackedVector3Array()
		for i in range(0, p.size(), 3):
			var a := p[i]
			var b := p[i + 1]
			var c := p[i + 2]
			var n := (b - a).cross(c - a)
			if n.length() < 0.00001:
				continue
			n = n.normalized()
			if n.dot((a + b + c) / 3.0 - centre) < 0.0:
				n = -n
			else: # Godot's front faces run clockwise.
				var swap := b
				b = c
				c = swap
			faces.append(PackedVector3Array([a, b, c]))
			normals.append(n)
			for v: Vector3 in [a, b, c]:
				var key := v.snappedf(0.002)
				var known: Array = smooth.get(key, [])
				var seen := false
				for m: Vector3 in known:
					seen = seen or m.dot(n) > 0.99
				if not seen:
					known.append(n)
				smooth[key] = known
		var shade := {}
		for i in faces.size():
			var key := normals[i].snappedf(0.05)
			if not shade.has(key):
				shade[key] = Color(rng.randf(), rng.randf(), 0.0)
			for v in faces[i]:
				body.set_normal(normals[i])
				body.set_color(shade[key])
				body.add_vertex(v)
				var push := Vector3.ZERO
				for m: Vector3 in smooth[v.snappedf(0.002)]:
					push += m
				line.add_vertex(v + push.normalized() * OUTLINE)
	return {"body": body.commit(), "outline": line.commit()}
