extends Control

## Бумажная карта в руках (как в Fallout 76), а не экран Pip-Boy.
##
## Рисуется целиком вручную: жёлтая бумага, пятна, сгибы, чернильные штрихи,
## от руки подписанные ориентиры, карандашные пометки игрока. Никакой
## мини-карты в HUD нет — карта только в руках, и это единственный
## навигационный экран.
##
## Производительность: статичные слои (бумага, сетка, подписи) рисуются
## в _draw, но перерисовка идёт 10 FPS и только когда карта видна.
## Пунктирная линия и «компас» — единственные анимированные элементы.

const WORLD_HALF := 48.0
const PAPER := Color(0.85, 0.78, 0.60)
const PAPER_DARK := Color(0.72, 0.63, 0.44)
const INK := Color(0.24, 0.19, 0.14, 0.85)
const INK_FADED := Color(0.34, 0.27, 0.19, 0.55)
const PENCIL := Color(0.30, 0.28, 0.26, 0.9)
const RED_PENCIL := Color(0.62, 0.18, 0.12, 0.85)

## Ориентиры, подписанные от руки (x, z, подпись).
const LANDMARKS := [
	[0.0, 0.0, "C.A.M.P."],
	[0.0, 24.0, "вход в руины"],
	[-24.0, -18.0, "разлом"],
	[19.0, -4.0, "караван"],
	[-38.0, 22.0, "мост через реку"],
	[34.0, 30.0, "вышка связи"],
	[-30.0, -34.0, "шахта 7"],
	[26.0, -30.0, "заброшенный городок"],
]

var pulse: float = 0.0
var _accum: float = 0.0
## Неровный край бумаги не пересчитывается каждый кадр — кэш в _ready.
var _edge_noise: PackedFloat32Array = PackedFloat32Array()
var _stains: Array = []

func _ready() -> void:
	custom_minimum_size = Vector2(980, 560)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_paper_cache()

func _build_paper_cache() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 76612
	for i in 64:
		_edge_noise.append(rng.randf_range(-0.004, 0.004))
	for i in 9:
		_stains.append(Vector3(rng.randf_range(0.08, 0.92), rng.randf_range(0.1, 0.9),
			rng.randf_range(0.02, 0.07)))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum < 0.1:
		return
	pulse += _accum
	_accum = 0.0
	queue_redraw()

# ---------------------------------------------------------------- проекция

func _paper_rect() -> Rect2:
	var margin := 14.0
	return Rect2(Vector2(margin, margin),
		Vector2(maxf(size.x - margin * 2.0, 10.0), maxf(size.y - margin * 2.0, 10.0)))

func _to_screen(p: Vector2) -> Vector2:
	var r := _paper_rect()
	return Vector2(
		r.position.x + (p.x + WORLD_HALF) / (WORLD_HALF * 2.0) * r.size.x,
		r.position.y + (p.y + WORLD_HALF) / (WORLD_HALF * 2.0) * r.size.y)

# ---------------------------------------------------------------- отрисовка

func _draw() -> void:
	if size.x < 20.0 or size.y < 20.0:
		return
	var r := _paper_rect()
	_draw_paper(r)
	_draw_grid(r)
	_draw_rivers(r)
	_draw_landmarks(r)
	_draw_dynamic_markers(r)
	_draw_compass(r)
	_draw_notes(r)

func _draw_paper(r: Rect2) -> void:
	# Тень под листом.
	draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.35))
	# Основной лист с неровным краем.
	var points := PackedVector2Array()
	var steps := _edge_noise.size()
	for i in steps:
		var t := float(i) / float(steps)
		# верх
		points.append(Vector2(r.position.x + r.size.x * t,
			r.position.y + _edge_noise[i] * r.size.y * 6.0))
	for i in steps:
		var t := float(i) / float(steps)
		# право
		points.append(Vector2(r.position.x + r.size.x + _edge_noise[i] * r.size.x * 6.0,
			r.position.y + r.size.y * t))
	for i in steps:
		var t := float(i) / float(steps)
		# низ
		points.append(Vector2(r.position.x + r.size.x * (1.0 - t),
			r.position.y + r.size.y + _edge_noise[i] * r.size.y * 6.0))
	for i in steps:
		var t := float(i) / float(steps)
		# лево
		points.append(Vector2(r.position.x + _edge_noise[i] * r.size.x * 6.0,
			r.position.y + r.size.y * (1.0 - t)))
	draw_colored_polygon(points, PAPER)
	# Лёгкая желтизна в центре и тёмные края — «старая бумага».
	draw_rect(r.grow(-1.0), PAPER_DARK, false, 3.0)
	# Пятна.
	for stain in _stains:
		var c := r.position + Vector2(stain.x * r.size.x, stain.y * r.size.y)
		draw_circle(c, stain.z * r.size.x, Color(0.62, 0.50, 0.30, 0.10))
	# Сгибы: две вертикали и одна горизонталь, как сложенный лист.
	for fold in [0.34, 0.67]:
		var x := r.position.x + r.size.x * fold
		draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + r.size.y),
			Color(0.55, 0.45, 0.30, 0.25), 2.0)
	var fy := r.position.y + r.size.y * 0.5
	draw_line(Vector2(r.position.x, fy), Vector2(r.position.x + r.size.x, fy),
		Color(0.55, 0.45, 0.30, 0.25), 2.0)

func _draw_grid(r: Rect2) -> void:
	# Чернильная сетка квадратов — «клетка» карты, но бледная.
	for i in 13:
		var t := float(i) / 12.0
		draw_line(Vector2(r.position.x + t * r.size.x, r.position.y),
			Vector2(r.position.x + t * r.size.x, r.position.y + r.size.y),
			Color(0.35, 0.30, 0.22, 0.10), 1.0)
		draw_line(Vector2(r.position.x, r.position.y + t * r.size.y),
			Vector2(r.position.x + r.size.x, r.position.y + t * r.size.y),
			Color(0.35, 0.30, 0.22, 0.10), 1.0)
	# Штриховка «лес» в углах — несколько коротких косых линий.
	for corner in [Vector2(0.05, 0.06), Vector2(0.78, 0.08), Vector2(0.06, 0.72),
			Vector2(0.8, 0.76)]:
		var base := r.position + Vector2(corner.x * r.size.x, corner.y * r.size.y)
		for i in 7:
			var off := Vector2(float(i % 4) * 13.0, float(i / 4) * 9.0)
			draw_line(base + off, base + off + Vector2(6, -9), INK_FADED, 1.5)

func _draw_rivers(r: Rect2) -> void:
	# Река — волнистая чернильная линия через карту.
	var pts := PackedVector2Array()
	for i in 26:
		var t := float(i) / 25.0
		var x := r.position.x + t * r.size.x
		var y := r.position.y + r.size.y * (0.72 - 0.22 * sin(t * PI * 1.6))
		pts.append(Vector2(x, y))
	draw_polyline(pts, Color(0.30, 0.42, 0.50, 0.55), 3.0)
	# Подпись реки «Аппалачия» вдоль линии.
	_draw_hand_text(Vector2(r.position.x + r.size.x * 0.42, r.position.y + r.size.y * 0.60),
		"р. Аппалачия", 15, Color(0.26, 0.38, 0.46, 0.75), -0.12)

func _draw_landmarks(r: Rect2) -> void:
	for lm in LANDMARKS:
		var gp := _to_screen(Vector2(float(lm[0]), float(lm[1])))
		# Кружок от руки + подпись.
		draw_arc(gp, 7.0, 0.0, TAU, 14, INK, 1.6)
		draw_circle(gp, 2.0, INK)
		_draw_hand_text(gp + Vector2(11, 5), String(lm[2]), 13, INK)
	# Заголовок листа.
	_draw_hand_text(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 30.0),
		"АППАЛАЧИЯ · сектор 76", 22, INK, 0.0)
	draw_line(Vector2(r.position.x + r.size.x * 0.28, r.position.y + 40.0),
		Vector2(r.position.x + r.size.x * 0.72, r.position.y + 40.0), INK, 2.0)
	# Масштаб.
	_draw_hand_text(Vector2(r.position.x + 24.0, r.position.y + r.size.y - 20.0),
		"|——| 100 м", 12, INK_FADED)

func _draw_dynamic_markers(r: Rect2) -> void:
	# Мутанты — крестики карандашом.
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var pos := _to_screen(Vector2(e.global_position.x, e.global_position.z))
		var boss: bool = bool(e.get("is_boss"))
		var s := 6.0 if boss else 4.0
		draw_line(pos - Vector2(s, s), pos + Vector2(s, s), RED_PENCIL, 2.0)
		draw_line(pos - Vector2(s, -s), pos + Vector2(s, -s), RED_PENCIL, 2.0)
		if boss:
			draw_arc(pos, 13.0 + sin(pulse * 2.4) * 3.0, 0.0, TAU, 18, RED_PENCIL, 2.0)

	# Транспорт — маленькие квадраты.
	for v in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(v):
			continue
		var script = v.get_script()
		var path := String(script.resource_path) if script else ""
		if not (path.ends_with("VehicleBase.gd") or path.ends_with("Heli.gd")):
			continue
		var pos := _to_screen(Vector2(v.global_position.x, v.global_position.z))
		draw_rect(Rect2(pos - Vector2(4, 4), Vector2(8, 8)), INK, false, 1.5)

	# Постройки C.A.M.P. — закрашенные квадратики.
	for entry in GameState.camp_objects:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var bp := _to_screen(Vector2(float(entry.get("x", 0)) * 4.0,
			float(entry.get("z", 0)) * 4.0))
		draw_rect(Rect2(bp - Vector2(3, 3), Vector2(6, 6)), INK)

	# Аномалии — заштрихованные кружки.
	for a in get_tree().get_nodes_in_group("anomaly"):
		if not is_instance_valid(a):
			continue
		var ap := _to_screen(Vector2(a.global_position.x, a.global_position.z))
		var radius := float(a.get("radius")) if a.get("radius") != null else 5.0
		var rpx := maxf(6.0, radius * 1.2)
		draw_arc(ap, rpx, 0.0, TAU, 16, Color(0.36, 0.42, 0.22, 0.7), 1.5)
		for i in 3:
			draw_line(ap + Vector2(-rpx * 0.5, -3.0 + float(i) * 3.0),
				ap + Vector2(rpx * 0.5, -3.0 + float(i) * 3.0),
				Color(0.36, 0.42, 0.22, 0.45), 1.0)

	# События мира — пометка карандашом с восклицательным знаком.
	for ev in get_tree().get_nodes_in_group("world_event"):
		if not is_instance_valid(ev):
			continue
		var ep := _to_screen(Vector2(ev.global_position.x, ev.global_position.z))
		var done: bool = bool(ev.get("finished"))
		var col := Color(0.30, 0.42, 0.26, 0.8) if done else RED_PENCIL
		draw_arc(ep, 9.0, 0.0, TAU, 14, col, 2.0)
		if not done:
			draw_line(ep + Vector2(0, -5), ep + Vector2(0, 2), col, 2.0)
			draw_circle(ep + Vector2(0, 6), 1.4, col)

	# Игрок — карандашная стрелка с штриховым следом.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and is_instance_valid(player):
		var pos := _to_screen(Vector2(player.global_position.x, player.global_position.z))
		var yaw := 0.0
		var pivot := player.get("pivot") as Node3D
		if pivot:
			yaw = pivot.rotation.y
		var dir := Vector2(sin(yaw), cos(yaw))
		var side := Vector2(-dir.y, dir.x)
		var tip := pos - dir * 11.0
		draw_colored_polygon(PackedVector2Array([
			tip, pos + side * 6.0, pos + dir * 3.0, pos - side * 6.0]), PENCIL)
		# Пунктирная линия «куда идёте» — единственная анимация.
		for i in 5:
			var t0 := 0.18 + float(i) * 0.12 + fmod(pulse * 0.25, 0.12)
			draw_line(pos - dir * (12.0 + t0 * 60.0),
				pos - dir * (12.0 + t0 * 60.0 + 6.0), PENCIL, 1.6)

func _draw_compass(r: Rect2) -> void:
	# Компас-роза в углу листа, нарисованный от руки.
	var c := Vector2(r.position.x + r.size.x - 62.0, r.position.y + 68.0)
	draw_arc(c, 26.0, 0.0, TAU, 24, INK_FADED, 1.5)
	for i in 4:
		var ang := float(i) * PI * 0.5 - PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(c, c + dir * 24.0, INK, 1.5)
		if i == 0:
			draw_colored_polygon(PackedVector2Array([
				c + dir * 30.0, c + dir.orthogonal() * 5.0 + dir * 20.0,
				c - dir.orthogonal() * 5.0 + dir * 20.0]), RED_PENCIL)
	_draw_hand_text(c + Vector2(0, -34), "С", 14, INK, 0.0)
	_draw_hand_text(c + Vector2(0, 46), "Ю", 14, INK, 0.0)

func _draw_notes(r: Rect2) -> void:
	# Ручные пометки игрока в углу — как записки на полях.
	var origin := Vector2(r.position.x + 22.0, r.position.y + r.size.y - 92.0)
	draw_line(origin + Vector2(0, -14), origin + Vector2(0, 78), INK_FADED, 1.5)
	_draw_hand_text(origin, "пометки:", 12, INK_FADED)
	_draw_hand_text(origin + Vector2(0, 18), "· крышки у торговца", 12, INK_FADED)
	_draw_hand_text(origin + Vector2(0, 34), "· артефакт в разломе", 12, INK_FADED)
	_draw_hand_text(origin + Vector2(0, 50), "· альфа-бегемот на юге", 12, INK_FADED)
	# Отметка «N» и дата.
	_draw_hand_text(Vector2(r.position.x + r.size.x - 190.0, r.position.y + r.size.y - 16.0),
		Time.get_date_string_from_system(), 11, INK_FADED)

## Подпись «от руки»: шрифт по умолчанию + лёгкий наклон и подчёркивание.
func _draw_hand_text(pos: Vector2, text: String, font_size: int, color: Color,
		tilt: float = -0.02) -> void:
	# Наклон имитируем сдвигом базовой линии на символ — дешёво и без шрифтов.
	var x := pos.x
	var y := pos.y
	for i in text.length():
		var ch := text.unicode_at(i)
		draw_char(ThemeDB.fallback_font, Vector2(x, y + sin(float(i) * 1.7) * 0.8),
			ch, font_size, color)
		x += ThemeDB.fallback_font.get_string_size(text.substr(i, 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		y += tilt * 1.4
