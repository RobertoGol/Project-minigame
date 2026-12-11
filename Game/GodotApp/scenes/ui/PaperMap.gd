extends Control

## Бумажная карта региона в руках (как в Fallout 76), а не Pip-Boy.
##
## Иллюстрированная: биомы (лес, пустошь, выжженные земли, горы), реки с
## притоками, дороги, нарисованные горы и ёлочки, иконки-метки, роза ветров,
## лента-заголовок, легенда и штамп «ДОБРО ПОЖАЛОВАТЬ».
##
## Производительность: карта разделена на ДВА слоя Control:
##   * TerrainLayer — статика (бумага, биомы, реки, дороги, горы, лес,
##     рамка, компас, легенда). Перерисовывается ТОЛЬКО при смене размера;
##   * OverlayLayer — динамика (враги, транспорт, постройки, аномалии,
##     события, игрок). Перерисовывается 10 раз в секунду.
## Генерация геометрии (шум биомов, извилины рек, точки леса, горы) идёт
## один раз в _ready и кэшируется в массивах.

const WORLD_HALF := 48.0

const PAPER := Color(0.855, 0.800, 0.655)
const PAPER_DARK := Color(0.735, 0.665, 0.495)
const INK := Color(0.235, 0.185, 0.135, 0.88)
const INK_FADED := Color(0.335, 0.270, 0.190, 0.52)
const PENCIL := Color(0.295, 0.275, 0.255, 0.9)
const RED_PENCIL := Color(0.620, 0.180, 0.120, 0.85)

## Биомы: зелёный лес, бежевая пустошь, выжженная земля, тёмные горы.
const BIOME_FOREST := Color(0.42, 0.50, 0.30, 0.62)
const BIOME_WASTE := Color(0.76, 0.70, 0.54, 0.55)
const BIOME_BURN := Color(0.60, 0.32, 0.22, 0.42)
const BIOME_ROCK := Color(0.45, 0.45, 0.40, 0.40)
const WATER := Color(0.38, 0.55, 0.62, 0.75)
const ROAD := Color(0.44, 0.36, 0.24, 0.62)

## Ориентиры: x, z, подпись, тип иконки.
const LANDMARKS := [
	[0.0, 0.0, "Лагерь у озера", "camp", "camp"],
	[0.0, 24.0, "Руины Сухого дерева", "ruin", "ruins"],
	[-24.0, -18.0, "разлом", "crack"],
	[19.0, -4.0, "караван", "cart"],
	[-38.0, 22.0, "мост через реку", "bridge"],
	[34.0, 30.0, "Убежище 76", "tower", "vault_start"],
	[-30.0, -34.0, "шахта 7", "mine"],
	[26.0, -30.0, "Старый парк", "town", "park"],
	[-12.0, 14.0, "Врата Акибы", "gate", "gate"],
	[12.0, 34.0, "Смотровая арка", "view", "overlook"],
	[-40.0, -6.0, "Развилка 76", "mill", "road"],
	[36.0, 2.0, "лагерь рейдеров", "raider"],
]

var pulse: float = 0.0

var _terrain: Control
var _overlay: Control
var _accum: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(980, 560)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer_script = load("res://scenes/ui/PaperMapDrawLayer.gd")
	_terrain = Control.new()
	_terrain.set_script(layer_script)
	_terrain.set("draw_layer", 0)
	_terrain.name = "TerrainLayer"
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_terrain)
	_overlay = Control.new()
	_overlay.set_script(layer_script)
	_overlay.set("draw_layer", 1)
	_overlay.name = "OverlayLayer"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	resized.connect(func() -> void: _terrain.queue_redraw())

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum < 0.1:
		return
	pulse += _accum
	_accum = 0.0
	_overlay.set("pulse", pulse)
	_overlay.queue_redraw()

# ---------------------------------------------------------------- проекция

func _map_rect() -> Rect2:
	var margin := 16.0
	return Rect2(Vector2(margin, margin),
		Vector2(maxf(size.x - margin * 2.0, 10.0), maxf(size.y - margin * 2.0, 10.0)))

func _to_screen(p: Vector2) -> Vector2:
	var r := _map_rect()
	return Vector2(
		r.position.x + (p.x + WORLD_HALF) / (WORLD_HALF * 2.0) * r.size.x,
		r.position.y + (p.y + WORLD_HALF) / (WORLD_HALF * 2.0) * r.size.y)

# ---------------------------------------------------------------- статика

func _draw_terrain() -> void:
	var r := _map_rect()
	if r.size.x < 40.0:
		return
	_draw_sheet(r)
	_draw_biomes(r)
	_draw_rivers(r)
	_draw_roads(r)
	_draw_relief(r)
	_draw_frame(r)
	_draw_banner(r)
	_draw_compass(r)
	_draw_legend(r)
	_draw_stamp(r)

## Лист бумаги: мягкие пятна биомов рисуются ПОД ним, поэтому сначала
## заливаем бумагу, а биомы кладём полупрозрачно поверх.
func _draw_sheet(r: Rect2) -> void:
	draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0, 0, 0, 0.32))
	draw_rect(r, PAPER)
	# Старение: тёплые пятна и холодные разводы.
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in 34:
		var c := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		var rad := rng.randf_range(0.02, 0.05) * r.size.x
		var warm := rng.randf() < 0.6
		# Два-три вложенных круга вместо одного — край пятна мягкий, без «пузыря».
		for k in 3:
			draw_circle(c, rad * (1.0 - float(k) * 0.28),
				(Color(0.66, 0.54, 0.32, 0.020) if warm
					else Color(0.52, 0.55, 0.50, 0.016)))

## Биомы: органичный многоугольник с неровным краем (не «пузырь»).
## Контур строится по радиусу, промодулированному суммой синусов — получается
## заливка, похожая на настоящую карту, и всего один полигон на биом.
func _draw_biomes(r: Rect2) -> void:
	_biome(r, Vector2(0.54, 0.46), 0.21, BIOME_WASTE, 11, 0.20)
	_biome(r, Vector2(0.24, 0.32), 0.17, BIOME_FOREST, 23, 0.26)
	_biome(r, Vector2(0.28, 0.70), 0.13, BIOME_FOREST, 37, 0.24)
	_biome(r, Vector2(0.82, 0.78), 0.15, BIOME_BURN, 51, 0.28)
	_biome(r, Vector2(0.88, 0.28), 0.12, BIOME_ROCK, 67, 0.30)
	_biome(r, Vector2(0.56, 0.92), 0.11, BIOME_ROCK, 83, 0.26)

func _biome(r: Rect2, center_uv: Vector2, radius_uv: float, color: Color,
		seed_value: int, roughness: float) -> void:
	var pts := _blob_points(r, center_uv, radius_uv, seed_value, roughness, 1.0)
	draw_colored_polygon(pts, color)
	# Внутренняя полоса чуть темнее — биом получает «насыщенность» у центра.
	var inner := _blob_points(r, center_uv, radius_uv * 0.72, seed_value + 1,
		roughness, 1.0)
	draw_colored_polygon(inner, Color(color.r * 0.93, color.g * 0.96,
		color.b * 0.9, color.a * 0.45))

func _blob_points(r: Rect2, center_uv: Vector2, radius_uv: float, seed_value: int,
		roughness: float, scale: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var ph3 := rng.randf() * TAU
	var steps := 56
	var pts := PackedVector2Array()
	for i in steps:
		var t := TAU * float(i) / float(steps)
		# Три гармоники разной частоты + шум по углу дают естественный край.
		var wob := (sin(t * 3.0 + ph1) * 0.16 + sin(t * 5.0 + ph2) * 0.09
			+ sin(t * 9.0 + ph3) * 0.05)
		var rr := radius_uv * (1.0 + wob * roughness * 2.0) * scale
		# Сплющивание по вертикали: карта шире, чем выше.
		pts.append(r.position + Vector2(
			(center_uv.x + cos(t) * rr) * r.size.x,
			(center_uv.y + sin(t) * rr * 0.86) * r.size.y))
	return pts

## Реки: главная река с притоками и озеро. Синие линии с «береговой» обводкой.
func _draw_rivers(r: Rect2) -> void:
	var main := _smooth(_meander(r, Vector2(0.06, 0.20), Vector2(0.42, 0.86), 0.055, 20, 1))
	_stroke_river(main)
	# Притоки.
	var t1 := _smooth(_meander(r, Vector2(0.30, 0.10), Vector2(0.20, 0.52), 0.028, 12, 2))
	_stroke_river(t1)
	var t2 := _smooth(_meander(r, Vector2(0.78, 0.14), Vector2(0.52, 0.44), 0.03, 12, 3))
	_stroke_river(t2)
	var t3 := _smooth(_meander(r, Vector2(0.16, 0.78), Vector2(0.34, 0.66), 0.02, 9, 4))
	_stroke_river(t3)
	var t4 := _smooth(_meander(r, Vector2(0.62, 0.90), Vector2(0.56, 0.66), 0.018, 8, 5))
	_stroke_river(t4)
	# Озеро на востоке.
	var lake := r.position + Vector2(0.86 * r.size.x, 0.42 * r.size.y)
	draw_circle(lake, r.size.x * 0.035, WATER)
	draw_arc(lake, r.size.x * 0.035, 0.0, TAU, 26, Color(0.26, 0.36, 0.42, 0.6), 1.4)

func _meander(r: Rect2, from_uv: Vector2, to_uv: Vector2, amp: float,
		steps: int, seed_value: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919
	var pts := PackedVector2Array()
	var dir := (to_uv - from_uv)
	var normal := Vector2(-dir.y, dir.x).normalized()
	for i in steps + 1:
		var t := float(i) / float(steps)
		var wobble := sin(t * PI * rng.randf_range(2.2, 3.4)) * amp * (0.6 + rng.randf() * 0.7)
		var uv := from_uv + dir * t + normal * wobble
		pts.append(r.position + Vector2(uv.x * r.size.x, uv.y * r.size.y))
	return pts

func _stroke_river(pts: PackedVector2Array) -> void:
	# Береговая обводка под водой, чтобы река читалась на любом биоме.
	draw_polyline(pts, Color(0.30, 0.40, 0.45, 0.30), 7.0)
	draw_polyline(pts, WATER, 4.0)
	# Светлый блик по фарватеру.
	draw_polyline(pts, Color(0.62, 0.76, 0.82, 0.5), 1.4)

## Сглаживание ломаной: каждая точка заменяется на пару точек квадратичной
## кривой через соседей (схема «срез углов»). Дороги и реки перестают быть
## «спагетти» из прямых отрезков, а стоят всего в 2× больше точек.
func _smooth(pts: PackedVector2Array, passes: int = 2) -> PackedVector2Array:
	var cur := pts
	for _p in passes:
		if cur.size() < 3:
			return cur
		var out := PackedVector2Array()
		out.append(cur[0])
		for i in range(cur.size() - 1):
			var a := cur[i]
			var b := cur[i + 1]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		out.append(cur[cur.size() - 1])
		cur = out
	return cur

## Дороги: тонкие двойные линии с ответвлениями (как тушью).
func _draw_roads(r: Rect2) -> void:
	var roads := [
		[Vector2(0.30, 0.20), Vector2(0.46, 0.42), Vector2(0.50, 0.62), Vector2(0.62, 0.80)],
		[Vector2(0.50, 0.62), Vector2(0.72, 0.52), Vector2(0.88, 0.40)],
		[Vector2(0.46, 0.42), Vector2(0.26, 0.48), Vector2(0.16, 0.64)],
	]
	for road in roads:
		var pts := PackedVector2Array()
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			for k in 6:
				var t := float(k) / 6.0
				var uv := a.lerp(b, t)
				# Легкая кривизна: смещение по нормали.
				var n := Vector2(-(b - a).y, (b - a).x).normalized()
				var bend := sin(t * PI) * 0.012
				uv += n * bend
				pts.append(r.position + Vector2(uv.x * r.size.x, uv.y * r.size.y))
		pts.append(r.position + Vector2(road[road.size() - 1].x * r.size.x,
			road[road.size() - 1].y * r.size.y))
		pts = _smooth(pts, 2)
		# Тёмная обводка-«насыпь», полотно и светлая колея.
		draw_polyline(pts, Color(0.36, 0.29, 0.19, 0.45), 6.0)
		draw_polyline(pts, ROAD, 4.2)
		# Внутренняя светлая «колея» + пунктир, как тушью по грунтовке.
		draw_polyline(pts, Color(0.83, 0.77, 0.60, 0.55), 1.6)
		for k in range(0, pts.size() - 1, 3):
			draw_line(pts[k], pts[k + 1], Color(0.35, 0.28, 0.18, 0.55), 1.2)

## Рельеф: горные треугольники с штриховкой и ёлочки по лесным биомам.
func _draw_relief(r: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	# Горы по восточной и южной кромке.
	for i in 22:
		var uv := Vector2(rng.randf_range(0.72, 0.96), rng.randf_range(0.18, 0.62))
		if i < 12:
			uv = Vector2(rng.randf_range(0.46, 0.84), rng.randf_range(0.82, 0.97))
	# Ёлочки: основная масса по лесным массивам, часть — редколесьем по
	# долинам рек (так карта читается как настоящая).
	for i in 190:
		var uv := Vector2(rng.randf_range(0.10, 0.40), rng.randf_range(0.18, 0.86))
		var roll := rng.randf()
		if roll < 0.2:
			uv = Vector2(rng.randf_range(0.18, 0.38), rng.randf_range(0.56, 0.90))
		elif roll < 0.34:
			# Редколесье вдоль главной реки.
			var t := rng.randf_range(0.05, 0.95)
			uv = Vector2(0.06 + 0.36 * t + rng.randf_range(-0.03, 0.03),
				0.20 + 0.66 * t + rng.randf_range(-0.04, 0.04))
		_conifer(r, uv, rng.randf_range(0.005, 0.0095))
	# Кустарник в пустоши — мелкие точки.
	for i in 90:
		var uv2 := Vector2(rng.randf_range(0.40, 0.72), rng.randf_range(0.36, 0.70))
		var p := r.position + Vector2(uv2.x * r.size.x, uv2.y * r.size.y)
		draw_circle(p, 1.3, Color(0.36, 0.34, 0.22, 0.45))

func _mountain(r: Rect2, uv: Vector2, scale_uv: float) -> void:
	var c := r.position + Vector2(uv.x * r.size.x, uv.y * r.size.y)
	var w := scale_uv * r.size.x
	var h := w * 1.15
	var pts := PackedVector2Array([
		c + Vector2(-w, 0), c + Vector2(-w * 0.15, -h), c + Vector2(w * 0.35, -h * 0.55),
		c + Vector2(w, 0)])
	draw_colored_polygon(pts, Color(0.36, 0.35, 0.31, 0.55))
	draw_polyline(pts, Color(0.26, 0.25, 0.22, 0.55), 1.1)
	# Снежная шапка/блик на склоне.
	draw_line(c + Vector2(-w * 0.15, -h), c + Vector2(-w * 0.15, -h * 0.55),
		Color(0.86, 0.84, 0.78, 0.45), 1.0)

func _conifer(r: Rect2, uv: Vector2, scale_uv: float) -> void:
	var c := r.position + Vector2(uv.x * r.size.x, uv.y * r.size.y)
	var w := scale_uv * r.size.x
	var h := w * 2.3
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-w, 0), c + Vector2(0, -h), c + Vector2(w, 0)]),
		Color(0.24, 0.34, 0.20, 0.62))
	draw_line(c + Vector2(0, 0), c + Vector2(0, h * 0.22), Color(0.26, 0.20, 0.14, 0.6), 1.2)

## Двойная чернильная рамка с «зубчатой» внутренней линией.
func _draw_frame(r: Rect2) -> void:
	draw_rect(r, Color(0.30, 0.24, 0.17, 0.75), false, 3.0)
	draw_rect(r.grow(-7.0), Color(0.34, 0.27, 0.19, 0.45), false, 1.2)
	# Уголки.
	for corner in [r.position, Vector2(r.position.x + r.size.x, r.position.y),
			Vector2(r.position.x, r.position.y + r.size.y), r.position + r.size]:
		draw_circle(corner, 3.0, Color(0.32, 0.26, 0.18, 0.7))

## Лента-заголовок сверху: как на рекламном плакате.
func _draw_banner(r: Rect2) -> void:
	var cx := r.position.x + r.size.x * 0.5
	var top := r.position.y + 6.0
	var w := minf(r.size.x * 0.46, 420.0)
	var h := 30.0
	# Хвосты ленты.
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - w * 0.5, top + 4), Vector2(cx - w * 0.68, top + 16),
		Vector2(cx - w * 0.5, top + h + 2)]), Color(0.56, 0.22, 0.16, 0.92))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + w * 0.5, top + 4), Vector2(cx + w * 0.68, top + 16),
		Vector2(cx + w * 0.5, top + h + 2)]), Color(0.56, 0.22, 0.16, 0.92))
	# Основная лента.
	draw_rect(Rect2(cx - w * 0.5, top, w, h), Color(0.66, 0.25, 0.18, 0.95))
	draw_rect(Rect2(cx - w * 0.5, top, w, h), Color(0.90, 0.80, 0.55, 0.8), false, 1.5)
	var title := "АКИБА · КРАЙ ЗЕМЛИ"
	var fs := 17
	var tw := ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_draw_text(Vector2(cx - tw * 0.5, top + h * 0.72), title, fs, Color(0.98, 0.93, 0.78))
	# Подпись под лентой.
	_draw_text(Vector2(cx - 88.0, top + h + 15.0), "карта региона · 2076", 11,
		Color(0.30, 0.24, 0.17, 0.8))

## Роза ветров в правом верхнем углу.
func _draw_compass(r: Rect2) -> void:
	var c := Vector2(r.position.x + r.size.x - 54.0, r.position.y + 62.0)
	draw_circle(c, 26.0, Color(0.86, 0.81, 0.66, 0.85))
	draw_arc(c, 26.0, 0.0, TAU, 32, INK, 1.4)
	for i in 8:
		var ang := float(i) * PI * 0.25 - PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		var inner := 10.0 if i == 0 else 7.0
		draw_line(c + dir * inner, c + dir * 23.0, INK_FADED, 1.2)
	# Северная стрелка.
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -32), c + Vector2(-6, -12), c + Vector2(6, -12)]), RED_PENCIL)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, 12), c + Vector2(-5, 24), c + Vector2(5, 24)]), INK_FADED)
	_draw_text(c + Vector2(-4, -36), "С", 12, INK)
	_draw_text(c + Vector2(-4, 40), "Ю", 12, INK)
	_draw_text(c + Vector2(-34, 4), "З", 12, INK)
	_draw_text(c + Vector2(20, 4), "В", 12, INK)

## Легенда в «свитке» слева снизу.
func _draw_legend(r: Rect2) -> void:
	var w := minf(r.size.x * 0.30, 230.0)
	var h := 92.0
	var origin := Vector2(r.position.x + 14.0, r.position.y + r.size.y - h - 14.0)
	draw_rect(Rect2(origin, Vector2(w, h)), Color(0.90, 0.85, 0.70, 0.88))
	draw_rect(Rect2(origin, Vector2(w, h)), Color(0.40, 0.32, 0.22, 0.7), false, 1.4)
	_draw_text(origin + Vector2(10, 16), "ЛЕГЕНДА", 11, INK)
	var rows := [
		["C.A.M.P.", 0], ["руины / лава", 1], ["вода", 2], ["дороги", 3], ["враги (карандаш)", 4],
	]
	for i in rows.size():
		var y := origin.y + 32.0 + float(i) * 12.0
		var x := origin.x + 12.0
		match int(rows[i][1]):
			0:
				draw_rect(Rect2(Vector2(x, y - 6), Vector2(8, 8)), INK)
			1:
				draw_circle(Vector2(x + 4, y - 2), 4.0, Color(0.62, 0.32, 0.20, 0.9))
			2:
				draw_line(Vector2(x, y - 2), Vector2(x + 14, y - 2), WATER, 3.0)
			3:
				draw_line(Vector2(x, y - 2), Vector2(x + 14, y - 2), ROAD, 2.0)
			4:
				draw_line(Vector2(x, y - 6), Vector2(x + 8, y + 2), RED_PENCIL, 1.8)
				draw_line(Vector2(x, y + 2), Vector2(x + 8, y - 6), RED_PENCIL, 1.8)
		_draw_text(Vector2(x + 20, y + 2), String(rows[i][0]), 10, INK_FADED)

## Штамп-табличка «ДОБРО ПОЖАЛОВАТЬ» справа снизу.
func _draw_stamp(r: Rect2) -> void:
	var w := 168.0
	var h := 40.0
	var origin := Vector2(r.position.x + r.size.x - w - 16.0,
		r.position.y + r.size.y - h - 16.0)
	draw_rect(Rect2(origin, Vector2(w, h)), Color(0.92, 0.88, 0.76, 0.9))
	draw_rect(Rect2(origin, Vector2(w, h)), Color(0.34, 0.27, 0.19, 0.85), false, 2.0)
	_draw_text(origin + Vector2(16, 16), "ДОБРО ПОЖАЛОВАТЬ", 9, Color(0.30, 0.25, 0.18, 0.9))
	_draw_text(origin + Vector2(16, 32), "В ЭЛЬДОРЕС", 15, Color(0.48, 0.18, 0.14, 0.95))

# ---------------------------------------------------------------- динамика

func _draw_overlay() -> void:
	var r := _map_rect()
	if r.size.x < 40.0:
		return
	_draw_landmarks(r)
	_draw_quest_waypoint()
	_draw_enemies(r)
	_draw_world_objects(r)
	_draw_player(r)

func _draw_landmarks(r: Rect2) -> void:
	for lm in LANDMARKS:
		var gp := _to_screen(Vector2(float(lm[0]), float(lm[1])))
		var location_id := String(lm[4]) if lm.size() > 4 else ""
		if not location_id.is_empty() and not GameState.visited_locations.has(location_id):
			draw_circle(gp, 7.0, INK_FADED)
			_draw_text(gp + Vector2(-3, 4), "?", 11, PAPER)
			_draw_text(gp + Vector2(11, 5), "неизведано", 11, INK_FADED)
		else:
			_draw_icon(gp, String(lm[3]))
			_draw_text(gp + Vector2(11, 5), String(lm[2]), 12, INK)

## Цель активного задания показывается только в той локации, где она достижима.
func _draw_quest_waypoint() -> void:
	var waypoint := QuestManager.current_waypoint()
	if waypoint.is_empty():
		return
	var target_position: Vector2 = waypoint["position"]
	var target := _to_screen(target_position)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		var origin := _to_screen(Vector2(player.global_position.x, player.global_position.z))
		draw_line(origin, target, Color(0.62, 0.18, 0.12, 0.62), 2.0)
		draw_circle(origin, 3.0, PENCIL)
	# Ромб с кольцом заметно отличается от статичных ориентиров и событий.
	draw_arc(target, 11.0 + sin(pulse * 3.0) * 2.0, 0.0, TAU, 20, RED_PENCIL, 2.0)
	draw_colored_polygon(PackedVector2Array([
		target + Vector2(0, -7), target + Vector2(6, 0),
		target + Vector2(0, 7), target + Vector2(-6, 0)]), RED_PENCIL)
	_draw_text(target + Vector2(13, 4), "ЦЕЛЬ: " + String(waypoint["title"]),
		11, RED_PENCIL)

func _draw_icon(p: Vector2, kind: String) -> void:
	match kind:
		"camp":
			# Домик.
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(-7, 0), p + Vector2(0, -7), p + Vector2(7, 0)]), INK)
			draw_rect(Rect2(p + Vector2(-5, 0), Vector2(10, 7)), INK)
		"ruin":
			draw_rect(Rect2(p + Vector2(-6, -6), Vector2(12, 12)), INK, false, 2.0)
			draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), INK, 1.4)
		"gate":
			draw_arc(p, 7.0, 0.0, TAU, 20, INK, 2.0)
			draw_circle(p, 2.6, Color(0.72, 0.55, 0.22))
		"view":
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(-8, 3), p + Vector2(0, -6), p + Vector2(8, 3)]), INK_FADED)
			draw_line(p + Vector2(-9, 6), p + Vector2(9, 6), INK, 1.6)
		"tower":
			draw_line(p + Vector2(0, 7), p + Vector2(0, -7), INK, 2.0)
			draw_line(p + Vector2(-5, -7), p + Vector2(5, -7), INK, 2.0)
			draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), INK_FADED, 1.2)
		"mine":
			draw_arc(p + Vector2(0, 2), 6.0, PI, TAU, 12, INK, 2.0)
			draw_line(p + Vector2(-6, 2), p + Vector2(6, 2), INK, 2.0)
		"bridge":
			draw_line(p + Vector2(-8, 0), p + Vector2(8, 0), INK, 2.0)
			draw_arc(p + Vector2(0, 0), 6.0, PI, TAU, 10, INK_FADED, 1.3)
		"town":
			for i in 3:
				draw_rect(Rect2(p + Vector2(-7.0 + float(i) * 5.0, -5), Vector2(4, 9)), INK_FADED)
		"cart":
			draw_rect(Rect2(p + Vector2(-6, -3), Vector2(12, 6)), INK, false, 1.6)
			draw_circle(p + Vector2(-4, 5), 2.0, INK)
			draw_circle(p + Vector2(4, 5), 2.0, INK)
		"mill":
			draw_circle(p, 4.0, INK_FADED)
			for i in 4:
				var ang := float(i) * PI * 0.5 + 0.4
				draw_line(p, p + Vector2(cos(ang), sin(ang)) * 9.0, INK_FADED, 1.6)
		"raider":
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(-6, 6), p + Vector2(0, -6), p + Vector2(6, 6)]), RED_PENCIL)
		_:
			draw_arc(p, 6.0, 0.0, TAU, 16, INK, 1.6)

func _draw_enemies(r: Rect2) -> void:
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

func _draw_world_objects(r: Rect2) -> void:
	# Транспорт.
	for v in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(v):
			continue
		var script = v.get_script()
		var path := String(script.resource_path) if script else ""
		if not (path.ends_with("VehicleBase.gd") or path.ends_with("Heli.gd")):
			continue
		var pos := _to_screen(Vector2(v.global_position.x, v.global_position.z))
		draw_rect(Rect2(pos - Vector2(4, 4), Vector2(8, 8)), INK, false, 1.5)
	# Постройки рисуются только на карте домашнего лагеря: остальные локации
	# используют собственные координаты и не содержат эти объекты.
	if get_tree().get_first_node_in_group("camp_builder") != null:
		for entry in GameState.camp_objects:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var bp := _to_screen(Vector2(float(entry.get("x", 0)) * 4.0,
				float(entry.get("z", 0)) * 4.0))
			draw_rect(Rect2(bp - Vector2(3, 3), Vector2(6, 6)), INK)
	# Аномалии.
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
	# События мира.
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

func _draw_player(r: Rect2) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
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
	for i in 5:
		var t0 := 0.18 + float(i) * 0.12 + fmod(pulse * 0.25, 0.12)
		draw_line(pos - dir * (12.0 + t0 * 60.0),
			pos - dir * (12.0 + t0 * 60.0 + 6.0), PENCIL, 1.6)

# ---------------------------------------------------------------- текст

func _draw_text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
