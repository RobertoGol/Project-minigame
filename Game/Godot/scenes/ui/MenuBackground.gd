extends Control

var dust: Array[Vector2] = []
var dust_speed: Array[float] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 76
	for _i in 80:
		dust.append(Vector2(rng.randf(), rng.randf()))
		dust_speed.append(rng.randf_range(0.004, 0.02))

func _process(delta: float) -> void:
	for i in dust.size():
		dust[i].x += dust_speed[i] * delta
		dust[i].y -= dust_speed[i] * 0.35 * delta
		if dust[i].x > 1.0:
			dust[i].x -= 1.0
		if dust[i].y < 0.0:
			dust[i].y += 1.0
	queue_redraw()

func _draw() -> void:
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		return

	var horizon := s.y * 0.62
	var bands := 48
	for i in bands:
		var f := float(i) / float(bands - 1)
		var c := Color(0.05, 0.07, 0.09).lerp(Color(0.32, 0.29, 0.18), f)
		draw_rect(Rect2(0.0, horizon * float(i) / float(bands), s.x,
			horizon / float(bands) + 1.0), c)

	var sun := Vector2(s.x * 0.74, s.y * 0.28)
	draw_circle(sun, s.y * 0.16, Color(1.0, 0.68, 0.28, 0.045))
	draw_circle(sun, s.y * 0.10, Color(1.0, 0.72, 0.32, 0.08))
	draw_circle(sun, s.y * 0.055, Color(1.0, 0.82, 0.45, 0.28))
	draw_circle(sun, s.y * 0.030, Color(1.0, 0.90, 0.60, 0.55))

	var hill1 := PackedVector2Array([
		Vector2(0, horizon), Vector2(s.x * 0.10, horizon - s.y * 0.06),
		Vector2(s.x * 0.22, horizon - s.y * 0.02), Vector2(s.x * 0.36, horizon - s.y * 0.09),
		Vector2(s.x * 0.52, horizon - s.y * 0.03), Vector2(s.x * 0.68, horizon - s.y * 0.075),
		Vector2(s.x * 0.84, horizon - s.y * 0.02), Vector2(s.x, horizon - s.y * 0.05),
		Vector2(s.x, horizon)
	])
	draw_colored_polygon(hill1, Color(0.09, 0.11, 0.09))

	var hill2 := PackedVector2Array([
		Vector2(0, horizon), Vector2(s.x * 0.14, horizon - s.y * 0.025),
		Vector2(s.x * 0.30, horizon - s.y * 0.005), Vector2(s.x * 0.46, horizon - s.y * 0.035),
		Vector2(s.x * 0.64, horizon - s.y * 0.004), Vector2(s.x * 0.80, horizon - s.y * 0.03),
		Vector2(s.x, horizon - s.y * 0.01), Vector2(s.x, horizon)
	])
	draw_colored_polygon(hill2, Color(0.06, 0.08, 0.06))

	draw_rect(Rect2(0.0, horizon, s.x, s.y - horizon), Color(0.045, 0.062, 0.045))

	for i in 11:
		var x := s.x * float(i) / 10.0
		draw_line(Vector2(s.x * 0.5, horizon), Vector2(x, s.y), Color(0.11, 0.17, 0.10, 0.45), 1.0)
	for i in 9:
		var y := horizon + (s.y - horizon) * float(i) / 8.0
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(0.11, 0.17, 0.10, 0.28), 1.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7601
	for _i in 16:
		var w := rng.randf_range(s.x * 0.018, s.x * 0.055)
		var h := rng.randf_range(s.y * 0.04, s.y * 0.22)
		var x := rng.randf_range(0.0, s.x - w)
		var y := horizon - h
		draw_rect(Rect2(x, y, w, h), Color(0.055, 0.065, 0.055, 0.95))
		var flick := rng.randf()
		if flick > 0.55:
			draw_circle(Vector2(x + w * 0.5, y + h * 0.3), 1.6, Color(1.0, 0.7, 0.3, 0.35))

	for i in dust.size():
		var p := Vector2(dust[i].x * s.x, dust[i].y * horizon)
		draw_circle(p, 1.4, Color(1.0, 0.86, 0.55, 0.22))

	draw_rect(Rect2(0.0, 0.0, s.x, s.y * 0.06), Color(0.0, 0.0, 0.0, 0.45))
	draw_rect(Rect2(0.0, s.y * 0.94, s.x, s.y * 0.06), Color(0.0, 0.0, 0.0, 0.45))
	draw_rect(Rect2(0.0, 0.0, s.x * 0.05, s.y), Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(Rect2(s.x * 0.95, 0.0, s.x * 0.05, s.y), Color(0.0, 0.0, 0.0, 0.35))
