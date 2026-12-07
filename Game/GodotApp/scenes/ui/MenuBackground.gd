extends Control

## Анимированный фон главного меню: градиент, холмы, сетка и пылинки.
## Перерисовка ограничена 20 FPS — процессор телефона не греется в меню.

var dust: Array[Vector2] = []
var dust_speed: Array[float] = []
var rng := RandomNumberGenerator.new()
var _accum: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.seed = 76
	for i in 70:
		dust.append(Vector2(rng.randf(), rng.randf()))
		dust_speed.append(rng.randf_range(0.01, 0.05))

func _process(delta: float) -> void:
	_accum += delta
	if _accum < 0.05:
		return
	var step := _accum
	_accum = 0.0
	for i in dust.size():
		dust[i].x += dust_speed[i] * step
		dust[i].y -= dust_speed[i] * 0.4 * step
		if dust[i].x > 1.0:
			dust[i].x -= 1.0
		if dust[i].y < 0.0:
			dust[i].y += 1.0
	queue_redraw()

func _draw() -> void:
	var s := size
	if s.x < 10.0:
		return
	# Градиент неба: 24 полосы вместо 48.
	var bands := 24
	for i in bands:
		var t := float(i) / float(bands)
		var col := Color(0.10, 0.13, 0.11).lerp(Color(0.34, 0.30, 0.18), t)
		draw_rect(Rect2(0, s.y * t, s.x, s.y / float(bands) + 1.0), col)
	# Солнце
	draw_circle(Vector2(s.x * 0.74, s.y * 0.34), minf(s.x, s.y) * 0.10,
		Color(1.0, 0.74, 0.30, 0.30))
	draw_circle(Vector2(s.x * 0.74, s.y * 0.34), minf(s.x, s.y) * 0.055,
		Color(1.0, 0.86, 0.50, 0.55))
	# Холмы
	var hills := [
		[0.62, Color(0.16, 0.19, 0.15)],
		[0.72, Color(0.12, 0.15, 0.12)],
		[0.84, Color(0.08, 0.10, 0.08)],
	]
	for h in hills:
		var base_y: float = s.y * float(h[0])
		var points := PackedVector2Array()
		points.append(Vector2(0, s.y))
		var steps := 18
		for i in steps + 1:
			var x := s.x * float(i) / float(steps)
			var y := base_y - sin(float(i) * 0.9) * s.y * 0.035 \
				- cos(float(i) * 0.45) * s.y * 0.02
			points.append(Vector2(x, y))
		points.append(Vector2(s.x, s.y))
		draw_colored_polygon(points, h[1] as Color)
	# Пылинки
	for i in dust.size():
		var p := Vector2(dust[i].x * s.x, dust[i].y * s.y)
		draw_circle(p, 1.6 + dust_speed[i] * 20.0, Color(1.0, 0.85, 0.55, 0.20))
