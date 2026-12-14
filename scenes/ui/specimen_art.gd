class_name SpecimenArt
extends Control
## Placeholder specimen illustration drawn in code (no final art yet, GDD
## §16.4). Shape and colour come ONLY from the public appearance id and
## visual variant, so real specimens and their imitations look identical.

var appearance_id: StringName = &""
var visual_variant: String = ""
var condition: float = 1.0
## Vertical offset of the specimen above its resting place (drop animation).
var lift: float = 0.0:
	set(value):
		lift = value
		queue_redraw()


func show_specimen(view: SpecimenView) -> void:
	if view == null:
		appearance_id = &""
		visual_variant = ""
		condition = 1.0
	else:
		appearance_id = view.appearance_id
		visual_variant = view.visual_variant
		condition = view.condition
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	# The table.
	draw_rect(Rect2(Vector2(0, size.y * 0.78), Vector2(size.x, size.y * 0.22)), Color(0.42, 0.29, 0.18))
	draw_rect(Rect2(Vector2(0, size.y * 0.78), Vector2(size.x, 6)), Color(0.55, 0.39, 0.25))
	if appearance_id == &"":
		draw_string(get_theme_default_font(), Vector2(c.x - 140, c.y), "The table is empty.", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, 0.6))
		return
	var hue := float(absi(hash(String(appearance_id))) % 360) / 360.0
	var base := Color.from_hsv(hue, 0.45, 0.85)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(visual_variant + String(appearance_id))
	var radius := minf(size.x, size.y) * 0.28
	var centre := Vector2(c.x, size.y * 0.78 - radius * 0.9 + lift)
	if condition <= 0.0:
		# Destroyed: a pile of fragments on the table.
		for i in 9:
			var p := Vector2(c.x + rng.randf_range(-radius, radius), size.y * 0.78 - rng.randf_range(6, radius * 0.35))
			var r := rng.randf_range(8, radius * 0.22)
			var shard := PackedVector2Array([p + Vector2(-r, 0), p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r * 0.4)])
			draw_colored_polygon(shard, base.darkened(rng.randf_range(0.0, 0.3)))
		return
	var points := PackedVector2Array()
	var count := 9
	for i in count:
		var a := TAU * i / count + rng.randf_range(-0.2, 0.2)
		var r := radius * rng.randf_range(0.7, 1.15)
		points.append(centre + Vector2(cos(a), sin(a) * 0.8) * r)
	draw_colored_polygon(points, base)
	# Facets.
	for i in range(0, count, 2):
		draw_line(centre, points[i], base.darkened(0.25), 2.0, true)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, base.darkened(0.45), 3.0, true)
	# Shine.
	draw_circle(centre + Vector2(-radius * 0.3, -radius * 0.3), radius * 0.12, Color(1, 1, 1, 0.55))
	# Cracks when damaged; more cracks the worse the condition.
	if condition < 1.0:
		var crack := centre
		for i in int((1.0 - condition) * 6) + 1:
			var next := crack + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30))
			draw_line(crack, next, Color(0.1, 0.1, 0.1), 2.0)
			crack = next
