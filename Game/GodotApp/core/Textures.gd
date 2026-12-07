extends RefCounted

## Материалы на реальных текстурах (лог-горизонт-Акиба: кирпич, бетон, доски).
##
## Изначально всё было цветными примитивами без карт. Теперь есть 9 тайлов
## 256×256 (JPEG, 3–23 КБ) + производные карты шероховатости и нормалей.
##
## Бесшовность: исходные фото не стыковались сами с собой, поэтому каждый
## тайл собран способом «сдвиг на полпериода + смешивание в полосе у краёв»
## (см. assets/textures/CREDITS.md) — при повторе швов нет.
##
## Оптимизация:
##  * текстура грузится один раз и живёт в статическом кэше;
##  * материал тоже кэшируется по ключу (имя|uv|x2|tint) — на сцене сотни
##    объектов, а различных материалов единицы;
##  * на низкой графике (PerfDirector.quality_step >= 2) карты шероховатости
##    не подключаются вовсе — экономия и памяти, и заполнения;
##  * анизотропия 2×, мипмапы включены: издалека тайл не «шумит».

const TILE_PATH := "res://assets/textures/%s_tile.jpg"
const ROUGH_PATH := "res://assets/textures/%s_tile_rough.jpg"
const NORMAL_PATH := "res://assets/textures/%s_normal.jpg"

## Насколько сильно рельеф читается. Металл почти гладкий, камень — заметно.
const NORMAL_STRENGTH := {
	"cobble": 1.0, "brick": 0.9, "brick_red": 0.9, "concrete": 0.45,
	"planks": 0.6, "wood_dark": 0.55, "sand": 0.35, "grass": 0.3, "metal": 0.15,
}

## Быстрый доступ: тип поверхности -> имя файла и базовый цвет-заменитель.
const SURFACES := {
	"grass": {"file": "grass", "fallback": Color(0.27, 0.31, 0.22), "metallic": 0.0},
	"concrete": {"file": "concrete", "fallback": Color(0.42, 0.42, 0.40), "metallic": 0.0},
	"cobble": {"file": "cobble", "fallback": Color(0.36, 0.35, 0.33), "metallic": 0.0},
	"brick": {"file": "brick", "fallback": Color(0.45, 0.28, 0.20), "metallic": 0.0},
	"brick_red": {"file": "brick_red", "fallback": Color(0.52, 0.25, 0.18), "metallic": 0.0},
	"sand": {"file": "sand", "fallback": Color(0.50, 0.45, 0.34), "metallic": 0.0},
	"metal": {"file": "metal", "fallback": Color(0.62, 0.63, 0.65), "metallic": 0.75},
	"wood_dark": {"file": "wood_dark", "fallback": Color(0.36, 0.24, 0.14), "metallic": 0.0},
	"planks": {"file": "planks", "fallback": Color(0.52, 0.38, 0.22), "metallic": 0.0},
}

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
## Последнее известное состояние «низкой графики» — чтобы не перебирать
## кэш материалов каждый раз, когда материал запрашивают.
static var _low_applied: bool = false

## Низкая графика: без карты шероховатости. Проверяется лениво и дёшево.
static func _low_quality() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return _low_applied
	var perf := tree.root.get_node_or_null("PerfDirector")
	if perf == null:
		return _low_applied
	_low_applied = int(perf.quality_step) >= 2
	return _low_applied

## Вызывается PerfDirector при смене шага качества: материалы общие,
## поэтому достаточно снять карту шероховатости — и все стены/ящики
## на сцене разом её потеряют (или вернут).
static func apply_quality(step: int) -> void:
	var low := step >= 2
	if low == _low_applied:
		return
	_low_applied = low
	for key in _mat_cache:
		var mat = _mat_cache[key]
		if mat == null or not (mat is StandardMaterial3D):
			continue
		var sm := mat as StandardMaterial3D
		var surface := String(key).get_slice("|", 0)
		if low:
			# Минимум: только альбедо. Нормали — самая дорогая часть материала.
			sm.roughness_texture = null
			sm.normal_enabled = false
		else:
			var rough := _rough(surface)
			if rough != null:
				sm.roughness_texture = rough
			var nrm := _normal(surface)
			if nrm != null:
				sm.normal_enabled = true
				sm.normal_texture = nrm
				sm.normal_scale = float(NORMAL_STRENGTH.get(surface, 0.6))

static func texture(surface: String) -> Texture2D:
	var key := surface if SURFACES.has(surface) else "concrete"
	if _tex_cache.has(key):
		return _tex_cache[key]
	var file := String(SURFACES[key]["file"])
	var path := TILE_PATH % file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		_tex_cache[key] = null
		return null
	_tex_cache[key] = tex
	return tex

static func _normal(surface: String) -> Texture2D:
	var key := "normal|" + surface
	if _tex_cache.has(key):
		return _tex_cache[key]
	var file := String(SURFACES.get(surface, SURFACES["concrete"])["file"])
	var path := NORMAL_PATH % file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_tex_cache[key] = tex
	return tex

static func _rough(surface: String) -> Texture2D:
	var key := "rough|" + surface
	if _tex_cache.has(key):
		return _tex_cache[key]
	var file := String(SURFACES.get(surface, SURFACES["concrete"])["file"])
	var path := ROUGH_PATH % file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_tex_cache[key] = tex
	return tex

## Материал поверхности. uv — сколько раз тайл повторяется на грани,
## tint — цветовая модуляция (ржавчина, износ, «загрязнённость»).
static func material(surface: String, uv: float = 2.0, tint: Color = Color.WHITE,
		roughness: float = 0.85) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%.2f" % [surface, uv, tint.to_html(false), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var data: Dictionary = SURFACES.get(surface, SURFACES["concrete"])
	var mat := StandardMaterial3D.new()
	mat.roughness = roughness
	mat.metallic = float(data.get("metallic", 0.0))
	mat.metallic_specular = 0.5
	# Трипланар — только для металла: на нём не видно растяжения по UV.
	if surface == "metal":
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = false
	var tex := texture(surface)
	if tex == null:
		mat.albedo_color = data["fallback"]
	else:
		mat.albedo_texture = tex
		mat.albedo_color = tint
		mat.uv1_scale = Vector3(uv, uv, 1.0)
		# Трипланар сам масштабирует UV — вторые тайлы не нужны.
		if surface == "metal":
			mat.uv1_scale = Vector3(uv, uv, uv)
		if not _low_quality():
			var rough := _rough(surface)
			if rough != null:
				mat.roughness_texture = rough
				mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
			var nrm := _normal(surface)
			if nrm != null:
				mat.normal_enabled = true
				mat.normal_texture = nrm
				mat.normal_scale = float(NORMAL_STRENGTH.get(surface, 0.6))
	# Анизотропия 2× и мипмапы: 256-px тайл на дистанции не «рябит».
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

## Вариант с лёгким смещением цвета — ржавые/пыльные копии без новых файлов.
static func weathered(surface: String, uv: float = 2.0, amount: float = 0.35) -> StandardMaterial3D:
	var base: Dictionary = SURFACES.get(surface, SURFACES["concrete"])
	var tint: Color = (base["fallback"] as Color).lightened(0.55).lerp(
		Color(0.45, 0.33, 0.24), amount)
	return material(surface, uv, tint)

## Сброс кэша (например, после смены настроек графики).
static func clear_cache() -> void:
	_tex_cache.clear()
	_mat_cache.clear()
