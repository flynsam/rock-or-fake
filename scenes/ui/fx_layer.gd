class_name FxLayer
extends Control
## Coins, shards, sparks, dust and confetti, drawn on top of a screen.

class Bit:
	extends RefCounted
	var kind: StringName
	var pos: Vector2
	var vel: Vector2
	var spin: float
	var angle: float
	var size: float
	var colour: Color
	var age: float = 0.0
	var life: float = 1.0
	var gravity: float = 1500.0
	## Coins fly here at the end of their life (Vector2.INF = just fall).
	var home := Vector2.INF
	var start: Vector2

var _bits: Array[Bit] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


func burst(kind: StringName, at: Vector2, count: int, colour: Color = Color.WHITE, power: float = 520.0, home: Vector2 = Vector2.INF) -> void:
	for i in count:
		var b := Bit.new()
		b.kind = kind
		b.pos = at
		b.start = at
		var a := randf_range(-PI, 0.0) if kind != &"spark" else randf_range(0, TAU)
		b.vel = Vector2(cos(a), sin(a)) * power * randf_range(0.35, 1.0)
		b.spin = randf_range(-12, 12)
		b.angle = randf_range(0, TAU)
		b.life = randf_range(0.6, 1.0)
		b.colour = colour.lightened(randf_range(0.0, 0.3)).darkened(randf_range(0.0, 0.15))
		b.home = home
		match kind:
			&"shard":
				b.size = randf_range(6, 17)
			&"coin":
				b.size = randf_range(13, 17)
				b.life = randf_range(0.75, 1.15)
				b.gravity = 900.0
			&"confetti":
				b.size = randf_range(7, 13)
				b.life = randf_range(1.6, 2.8)
				b.gravity = 620.0
				b.colour = [UiTheme.CORAL, UiTheme.SUN, UiTheme.GREEN, UiTheme.VIOLET, UiTheme.SKY].pick_random()
			&"dust":
				b.size = randf_range(12, 30)
				b.life = randf_range(0.35, 0.7)
				b.gravity = -60.0
				b.vel.y *= 0.3
			_:
				b.size = randf_range(5, 11)
				b.life = randf_range(0.3, 0.6)
				b.gravity = 0.0
		_bits.append(b)
	set_process(true)


func active() -> int:
	return _bits.size()


func _process(delta: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		b.age += delta
		if b.age >= b.life:
			_bits.remove_at(i)
			continue
		b.vel.y += b.gravity * delta
		if b.kind != &"shard":
			b.vel *= pow(0.25 if b.kind == &"confetti" else 0.12, delta)
		b.pos += b.vel * delta
		b.angle += b.spin * delta
	queue_redraw()
	if _bits.is_empty():
		set_process(false)


func _draw() -> void:
	for b in _bits:
		var t := b.age / b.life
		var p := b.pos
		if b.home != Vector2.INF and t > 0.45:
			var u := ease((t - 0.45) / 0.55, 2.4)
			p = p.lerp(b.home, u)
		match b.kind:
			&"coin":
				draw_set_transform(p, 0.0, Vector2(maxf(0.15, absf(cos(b.angle))), 1.0))
				UiTheme.ink_circle(self, Vector2.ZERO, b.size, UiTheme.SUN)
				draw_circle(Vector2.ZERO, b.size * 0.45, Color("d98a12"), false, 2.5, true)
			&"shard":
				draw_set_transform(p, b.angle, Vector2.ONE * (1.0 if t < 0.7 else (1.0 - t) / 0.3))
				UiTheme.ink_poly(self, PackedVector2Array([Vector2(-b.size, b.size * 0.4), Vector2(0, -b.size), Vector2(b.size * 0.9, b.size * 0.5)]), b.colour, 2.5)
			&"confetti":
				draw_set_transform(p, b.angle, Vector2(1.0, maxf(0.1, absf(sin(b.angle * 1.7)))))
				draw_rect(Rect2(-b.size / 2, -b.size / 2, b.size, b.size * 0.6), Color(b.colour, minf(1.0, (1.0 - t) * 4.0)))
			&"dust":
				draw_set_transform(p)
				draw_circle(Vector2.ZERO, b.size * (0.5 + t), Color(1, 0.96, 0.86, 0.7 * (1.0 - t)), true, -1, true)
			_:
				draw_set_transform(p, b.angle)
				var s := b.size * (1.0 - t)
				draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 1.8), Vector2(s * 0.45, 0), Vector2(0, s * 1.8), Vector2(-s * 0.45, 0)]), b.colour)
				draw_colored_polygon(PackedVector2Array([Vector2(-s * 1.8, 0), Vector2(0, s * 0.45), Vector2(s * 1.8, 0), Vector2(0, -s * 0.45)]), b.colour)
	draw_set_transform(Vector2.ZERO)


## A line of text that floats up and fades.
func float_text(text: String, at: Vector2, colour: Color, font_size: int = 40) -> void:
	var l := UiTheme.label(self, text, font_size, colour, true)
	l.add_theme_color_override("font_outline_color", UiTheme.INK)
	l.add_theme_constant_override("outline_size", 12)
	l.reset_size()
	l.position = at - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2(0.4, 0.4)
	var tween := l.create_tween()
	tween.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "position:y", l.position.y - 70.0, 1.1).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.75)
	tween.tween_callback(l.queue_free)
