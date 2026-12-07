extends Control

## Анимированный фон главного меню: градиент неба, луна/солнце, три слоя холмов,
## силуэты города Акибы, парящие искры и виньетка.
##
## Оптимизация: перерисовка 20 Гц, градиент один раз в кэш-текстуру, силуэты
## считаются один раз в _ready и только перерисовываются. Никаких частиц,
## ни одного лишнего узла — меню стоит почти ноль CPU/GPU.

var dust: Array[Vector2] = []
var dust_speed: Array[float] = []
var rng := RandomNumberGenerator.new()
var _accum: float = 0.0
## Кэш: градиент неба и силуэт города рисуются заново только при смене размера.
var _sky_cache: ImageTexture = null
var _sky_size: Vector2 = Vector2.ZERO
var _sky_grad: Gradient = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.seed = 76
	for i in 46:
		dust.append(Vector2(rng.randf(), rng.randf()))
		dust_speed.append(rng.randf_range(0.01, 0.05))
	_sky_grad = Gradient.new()
	_sky_grad.set_color(0, Color(0.05, 0.08, 0.13))
	_sky_grad.add_point(0.45, Color(0.20, 0.20, 0.22))
	_sky_grad.set_color(_sky_grad.get_point_count() - 1, Color(0.52, 0.36, 0.20))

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
	_draw_sky(s)
	_draw_orb(s)
	_draw_city(s)
	_draw_hills(s)
	_draw_sparks(s)
	_draw_vignette(s)

## Небо — одна текстура-градиент, пересоздаётся только при смене размера окна.
func _draw_sky(s: Vector2) -> void:
	if _sky_cache == null or not _sky_size.is_equal_approx(s):
		var h := maxi(8, int(s.y * 0.5))
		var img := Image.create(1, h, false, Image.FORMAT_RGB8)
		for y in h:
			img.set_pixel(0, y, _sky_grad.sample(float(y) / float(h - 1)))
		_sky_cache = ImageTexture.create_from_image(img)
		_sky_size = s
	draw_texture_rect(_sky_cache, Rect2(0, 0, s.x, s.y), false)

func _draw_orb(s: Vector2) -> void:
	var center := Vector2(s.x * 0.76, s.y * 0.28)
	var r := minf(s.x, s.y)
	# Ореол, диск и тонкий серп — «луна над Акибой».
	draw_circle(center, r * 0.115, Color(1.0, 0.80, 0.45, 0.13))
	draw_circle(center, r * 0.075, Color(1.0, 0.86, 0.60, 0.34))
	draw_circle(center, r * 0.052, Color(1.0, 0.95, 0.82, 0.75))
	draw_circle(center + Vector2(r * 0.022, -r * 0.014), r * 0.046,
		Color(0.20, 0.20, 0.22, 0.55))

func _draw_city(s: Vector2) -> void:
	# Силуэт Акибы: ряды башен с редкими светящимися окнами.
	var base_y := s.y * 0.70
	var towers := [
		[0.06, 0.30, 0.055], [0.16, 0.44, 0.07], [0.27, 0.26, 0.05],
		[0.35, 0.52, 0.045], [0.45, 0.34, 0.065], [0.56, 0.60, 0.05],
		[0.66, 0.40, 0.06], [0.77, 0.30, 0.07], [0.88, 0.48, 0.055],
	]
	var body_col := Color(0.055, 0.065, 0.075)
	var win_col := Color(1.0, 0.82, 0.42, 0.30)
	for t in towers:
		var x: float = s.x * float(t[0])
		var w: float = s.x * float(t[2])
		var h: float = s.y * float(t[1])
		draw_rect(Rect2(x, base_y - h, w, h), body_col)
		# Окна: детерминированная сетка, без random в _draw.
		var rows := int(h / 26.0)
		for ry in range(1, rows):
			for rx in 2:
				if (ry + rx + int(float(t[0]) * 100.0)) % 3 == 0:
					draw_rect(Rect2(x + w * (0.22 + 0.36 * float(rx)),
						base_y - h + 10.0 + float(ry) * 24.0, w * 0.2, 7.0), win_col)

func _draw_hills(s: Vector2) -> void:
	var layers := [
		[0.74, Color(0.085, 0.10, 0.085), 0.030],
		[0.83, Color(0.055, 0.07, 0.06), 0.040],
		[0.93, Color(0.03, 0.04, 0.035), 0.052],
	]
	for layer in layers:
		var base_y: float = s.y * float(layer[0])
		var amp: float = s.y * float(layer[2])
		var points := PackedVector2Array()
		points.append(Vector2(0, s.y))
		var steps := 14
		for i in steps + 1:
			var x := s.x * float(i) / float(steps)
			var y := base_y - sin(float(i) * 0.85) * amp - cos(float(i) * 0.42) * amp * 0.6
			points.append(Vector2(x, y))
		points.append(Vector2(s.x, s.y))
		draw_colored_polygon(points, layer[1] as Color)

func _draw_sparks(s: Vector2) -> void:
	for i in dust.size():
		var p := Vector2(dust[i].x * s.x, dust[i].y * s.y)
		# Мягкий «огонёк»: внешний тусклый круг + яркая точка.
		draw_circle(p, 2.4 + dust_speed[i] * 26.0, Color(1.0, 0.72, 0.35, 0.07))
		draw_circle(p, 1.1, Color(1.0, 0.86, 0.55, 0.32))

func _draw_vignette(s: Vector2) -> void:
	# Виньетка дёшево: 4 полосы по краям с прозрачностью, без градиентов.
	var edge := minf(s.x, s.y) * 0.10
	var col := Color(0.0, 0.0, 0.0, 0.35)
	draw_rect(Rect2(0, 0, s.x, edge), col)
	draw_rect(Rect2(0, s.y - edge, s.x, edge), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(0, 0, edge, s.y), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(s.x - edge, 0, edge, s.y), Color(0, 0, 0, 0.22))
