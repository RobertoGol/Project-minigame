extends RefCounted

## Библиотека материалов на реальных текстурах (Акиба: кирпич, бетон, доски).
##
## 24 РАЗНЫЕ поверхности (дерево двух пород + дерево вывесок, вода, лёд, лава, камень двух
## типов, кирпич двух видов, металл двух видов, ткань двух видов, кожа,
## земля, песок, трава, бетон) — 128–256 px, всего ~500 КБ вместе с
## производными картами. Из них собирается библиотека 400+ материалов:
## поверхность × оттенок × масштаб UV. Новые файлы под каждый вариант не
## нужны — цвет и UV модулируются, то есть ноль лишнего веса в VRAM.
##
## Оптимизация:
##  * текстура грузится один раз и живёт в статическом кэше;
##  * материал кэшируется по ключу (имя|uv|tint|roughness) — сотни стен
##    и ящиков на сцене стоят единицы материалов и draw call'ов;
##  * на низкой графике (PerfDirector.quality_step >= 2) с материалов
##    снимаются нормали и шероховатость, остаётся только альбедо;
##  * анизотропия 2×, мипмапы, ETC2/ASTC на импорте.

const TILE_PATH := "res://assets/textures/%s_tile.jpg"
const ROUGH_PATH := "res://assets/textures/%s_tile_rough.jpg"
const NORMAL_PATH := "res://assets/textures/%s_normal.jpg"

## Насколько сильно читается рельеф: камень заметно, металл почти гладко.
const NORMAL_STRENGTH := {
	"cobble": 1.0, "slate": 1.0, "blockstone": 1.1, "brick": 0.9,
	"brick_red": 0.9, "concrete": 0.45, "planks": 0.6, "wood_dark": 0.55,
	"lightwood": 0.6, "shipwood": 0.9, "sand": 0.35, "grass": 0.3,
	"metal": 0.15, "plaid": 0.15, "canvas": 0.35, "leather": 0.5,
	"ice": 0.3, "water": 0.8, "lava": 0.9, "snow": 0.2,
	"paving": 0.45, "charred": 0.35, "signwood": 0.7, "wornpaint": 0.35,
}

## Базовые поверхности: файл тайла, запасной цвет, металличность.
const SURFACES := {
	"grass": {"file": "grass", "fallback": Color(0.27, 0.31, 0.22), "metallic": 0.0},
	"concrete": {"file": "concrete", "fallback": Color(0.42, 0.42, 0.40), "metallic": 0.0},
	"cobble": {"file": "cobble", "fallback": Color(0.36, 0.35, 0.33), "metallic": 0.0},
	"slate": {"file": "slate", "fallback": Color(0.30, 0.32, 0.34), "metallic": 0.0},
	"brick": {"file": "brick", "fallback": Color(0.45, 0.28, 0.20), "metallic": 0.0},
	"brick_red": {"file": "brick_red", "fallback": Color(0.52, 0.25, 0.18), "metallic": 0.0},
	"sand": {"file": "sand", "fallback": Color(0.50, 0.45, 0.34), "metallic": 0.0},
	"metal": {"file": "metal", "fallback": Color(0.62, 0.63, 0.65), "metallic": 0.75},
	"wood_dark": {"file": "wood_dark", "fallback": Color(0.36, 0.24, 0.14), "metallic": 0.0},
	"planks": {"file": "planks", "fallback": Color(0.52, 0.38, 0.22), "metallic": 0.0},
	"plaid": {"file": "plaid", "fallback": Color(0.55, 0.30, 0.28), "metallic": 0.0},
	"canvas": {"file": "canvas", "fallback": Color(0.28, 0.36, 0.52), "metallic": 0.0},
	# --- добавленные реально разные материалы ---
	"lightwood": {"file": "lightwood", "fallback": Color(0.72, 0.68, 0.62), "metallic": 0.0},
	"shipwood": {"file": "shipwood", "fallback": Color(0.30, 0.22, 0.16), "metallic": 0.0},
	"blockstone": {"file": "blockstone", "fallback": Color(0.55, 0.50, 0.45), "metallic": 0.0},
	"water": {"file": "water", "fallback": Color(0.18, 0.42, 0.48), "metallic": 0.0,
		"alpha": 0.62, "specular": 1.0, "transparent": true},
	"ice": {"file": "ice", "fallback": Color(0.62, 0.78, 0.86), "metallic": 0.0,
		"alpha": 0.75, "specular": 1.0, "transparent": true},
	"lava": {"file": "lava", "fallback": Color(0.95, 0.42, 0.10), "metallic": 0.0,
		"emission": Color(1.0, 0.45, 0.10), "emission_energy": 2.2},
	"leather": {"file": "leather", "fallback": Color(0.32, 0.22, 0.16), "metallic": 0.0,
		"normal_file": "leather_normal"},
	"snow": {"file": "snow", "fallback": Color(0.86, 0.89, 0.93), "metallic": 0.0},
	# Мощение площади (светлые плиты) и выжженный/тёмный металл для деталей.
	"paving": {"file": "paving", "fallback": Color(0.62, 0.62, 0.60), "metallic": 0.0},
	"charred": {"file": "charred", "fallback": Color(0.22, 0.21, 0.20), "metallic": 0.55},
	# Дерево дорожных вывесок (узкие вертикальные доски) и облупившаяся
	# эмаль — для указателей, киосков и парковых щитов.
	"signwood": {"file": "signwood", "fallback": Color(0.72, 0.63, 0.48), "metallic": 0.0},
	"wornpaint": {"file": "wornpaint", "fallback": Color(0.66, 0.62, 0.55), "metallic": 0.0},
}

## Палитра оттенков. Цвет-множитель к альбедо: один и тот же кирпич даёт
## красный, серый, выцветший и «моховой» варианты без новых файлов.
const PALETTE := {
	"natural": Color(1.00, 1.00, 1.00),
	"warm": Color(1.12, 1.00, 0.86),
	"cool": Color(0.88, 0.95, 1.06),
	"rust": Color(1.10, 0.78, 0.62),
	"moss": Color(0.80, 0.98, 0.76),
	"snow": Color(1.06, 1.08, 1.14),
	"charred": Color(0.52, 0.50, 0.48),
	"bleached": Color(1.18, 1.16, 1.10),
	"dust": Color(1.05, 0.97, 0.86),
	"forge": Color(0.72, 0.70, 0.72),
	"green": Color(0.86, 1.02, 0.84),
	"blue": Color(0.86, 0.92, 1.10),
	"red": Color(1.14, 0.84, 0.82),
	"ochre": Color(1.10, 0.96, 0.74),
	"ash": Color(0.86, 0.86, 0.88),
	"blood": Color(1.10, 0.72, 0.70),
	# Краски дорожных щитов: стрелочные, синий/зелёный/жёлтый/белый/красный.
	"sign_blue": Color(0.62, 0.74, 1.16),
	"sign_green": Color(0.70, 1.06, 0.78),
	"sign_yellow": Color(1.24, 1.06, 0.58),
	"sign_white": Color(1.16, 1.15, 1.08),
	"sign_red": Color(1.22, 0.68, 0.62),
}

## Масштабы повторения: мелкая деталь / обычная кладка / крупный план.
const UV_STEPS := [1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 8.0]

## Готовые комбинации (стиль -> поверхность + оттенок + масштаб + шероховатость).
## Их используют пропсы и постройки: "кирпич потемневший", "доски выцветшие".
const STYLES := {
	"camp_fence": ["wood_dark", "dust", 1.0, 0.9],
	"camp_planks": ["planks", "natural", 2.0, 0.9],
	"camp_planks_old": ["planks", "bleached", 3.0, 0.95],
	"camp_barrel": ["metal", "green", 1.5, 0.5],
	"camp_box": ["planks", "warm", 1.0, 0.9],
	"camp_pole": ["metal", "forge", 1.0, 0.5],
	"tent": ["canvas", "natural", 2.0, 0.95],
	"tent_blue": ["canvas", "blue", 2.0, 0.95],
	"tent_red": ["plaid", "red", 1.0, 0.95],
	"stone_cold": ["cobble", "cool", 2.0, 0.9],
	"stone_moss": ["cobble", "moss", 2.5, 0.92],
	"stone_ash": ["cobble", "ash", 1.5, 0.9],
	"ruin_floor": ["concrete", "natural", 2.0, 0.95],
	"ruin_floor_dirty": ["concrete", "dust", 3.0, 0.97],
	"ruin_wall": ["cobble", "natural", 2.0, 0.9],
	"ruin_brick": ["brick", "rust", 2.0, 0.92],
	"ruin_brick_old": ["brick_red", "bleached", 2.5, 0.94],
	"slate_roof": ["slate", "cool", 3.0, 0.8],
	"slate_wall": ["slate", "natural", 2.0, 0.88],
	"metal_plate": ["metal", "natural", 2.0, 0.45],
	"metal_rust": ["metal", "rust", 1.5, 0.6],
	"metal_snow": ["metal", "snow", 2.0, 0.45],
	"metal_gate": ["metal", "blue", 2.0, 0.42],
	"wood_floor": ["planks", "natural", 3.0, 0.85],
	"wood_charred": ["wood_dark", "charred", 2.0, 0.95],
	"ground_grass": ["grass", "natural", 24.0, 0.95],
	"ground_grass_dry": ["grass", "ochre", 24.0, 0.95],
	"ground_waste": ["cobble", "dust", 18.0, 0.95],
	"trail": ["sand", "dust", 12.0, 0.97],
	# --- новые материалы в антураже ---
	"pond_water": ["water", "natural", 6.0, 0.08],
	"pond_ice": ["ice", "cool", 4.0, 0.12],
	"lava_pool": ["lava", "natural", 3.0, 0.55],
	"light_wood": ["lightwood", "natural", 2.0, 0.8],
	"hull_wood": ["shipwood", "natural", 2.0, 0.85],
	"hull_wood_old": ["shipwood", "dust", 3.0, 0.92],
	"block_wall": ["blockstone", "natural", 2.0, 0.9],
	"block_wall_moss": ["blockstone", "moss", 2.5, 0.92],
	"leather_couch": ["leather", "rust", 2.0, 0.7],
	"leather_dark": ["leather", "charred", 1.5, 0.75],
	"snow_ground": ["snow", "natural", 10.0, 0.9],
	"plaza_paving": ["paving", "natural", 14.0, 0.9],
	"metal_charred": ["charred", "natural", 2.0, 0.6],
	"gate_brass": ["metal", "ochre", 2.0, 0.3],
	# --- вывески и указатели ---
	"sign_board": ["signwood", "natural", 1.0, 0.85],
	"sign_board_old": ["signwood", "bleached", 1.2, 0.92],
	"sign_post": ["wood_dark", "dust", 1.0, 0.95],
	"sign_blue": ["wornpaint", "sign_blue", 1.0, 0.7],
	"sign_green": ["wornpaint", "sign_green", 1.0, 0.7],
	"sign_yellow": ["wornpaint", "sign_yellow", 1.0, 0.7],
	"sign_white": ["wornpaint", "sign_white", 1.0, 0.7],
	"sign_red": ["wornpaint", "sign_red", 1.0, 0.7],
	"kiosk_paint": ["wornpaint", "sign_white", 2.0, 0.8],
	"kiosk_trim": ["wornpaint", "sign_red", 2.0, 0.8],
}

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _low_applied: bool = false

# ------------------------------------------------------------------ качество

static func _low_quality() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return _low_applied
	var perf := tree.root.get_node_or_null("PerfDirector")
	if perf == null:
		return _low_applied
	_low_applied = int(perf.quality_step) >= 2
	return _low_applied

## PerfDirector при смене шага: материалы общие, поэтому достаточно пройтись
## по кэшу — и все стены/ящики на сцене разом теряют или возвращают карты.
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
			sm.roughness_texture = null
			sm.normal_enabled = false
		else:
			sm.roughness_texture = _rough(surface)
			var nrm := _normal(surface)
			if nrm != null:
				sm.normal_enabled = true
				sm.normal_texture = nrm
				sm.normal_scale = float(NORMAL_STRENGTH.get(surface, 0.6))

# ------------------------------------------------------------------ текстуры

static func _load_cached(key: String, path: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_tex_cache[key] = tex
	return tex

static func texture(surface: String) -> Texture2D:
	var key := surface if SURFACES.has(surface) else "concrete"
	return _load_cached(key, TILE_PATH % String(SURFACES[key]["file"]))

static func _rough(surface: String) -> Texture2D:
	var file := String(SURFACES.get(surface, SURFACES["concrete"])["file"])
	return _load_cached("rough|" + surface, ROUGH_PATH % file)

static func _normal(surface: String) -> Texture2D:
	var data: Dictionary = SURFACES.get(surface, SURFACES["concrete"])
	# У части поверхностей своя детальная карта (кожа, металл, вода).
	var file := String(data.get("normal_file", data["file"]))
	return _load_cached("normal|" + surface, NORMAL_PATH % file)

# ------------------------------------------------------------------ материалы

## Базовый материал поверхности. uv — сколько раз тайл повторяется на грани,
## tint — цветовая модуляция (ржавчина, износ, загрязнённость).
static func material(surface: String, uv: float = 2.0, tint: Color = Color.WHITE,
		roughness: float = 0.85) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%.2f" % [surface, uv, tint.to_html(false), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var data: Dictionary = SURFACES.get(surface, SURFACES["concrete"])
	var mat := StandardMaterial3D.new()
	mat.roughness = roughness
	mat.metallic = float(data.get("metallic", 0.0))
	mat.metallic_specular = float(data.get("specular", 0.5))
	# Трипланар — только для металла: на нём не видно растяжения по UV.
	if surface == "metal":
		mat.uv1_triplanar = true
	# Вода и лёд: полупрозрачные, с сильным бликом. Светятся отдельно —
	# это дешевле, чем экранные отражения, которых на мобиле нет.
	if bool(data.get("transparent", false)):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1, 1, 1, float(data.get("alpha", 0.7)))
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if data.has("emission"):
		mat.emission_enabled = true
		mat.emission = data["emission"]
		mat.emission_energy_multiplier = float(data.get("emission_energy", 1.5))
	var tex := texture(surface)
	if tex == null:
		mat.albedo_color = data["fallback"]
	else:
		mat.albedo_texture = tex
		mat.albedo_color = tint
		if surface == "metal":
			mat.uv1_scale = Vector3(uv, uv, uv)
		elif surface == "signwood":
			# Доски стоят вертикально: тайл тянем по Y, чтобы швы шли вдоль
			# доски (иначе на вывеске «косые» полосы).
			mat.uv1_scale = Vector3(uv, uv * 0.5, 1.0)
		else:
			mat.uv1_scale = Vector3(uv, uv, 1.0)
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
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = mat
	return mat

## Материал по имени стиля из STYLES (см. выше). Неизвестный стиль — бетон.
static func style(style_name: String, uv_mul: float = 1.0) -> StandardMaterial3D:
	if not STYLES.has(style_name):
		return material("concrete", 2.0)
	var row: Array = STYLES[style_name]
	return material(String(row[0]), float(row[2]) * uv_mul,
		PALETTE.get(String(row[1]), Color.WHITE), float(row[3]))

## Вариант по палитре: material("brick", 2.0, palette("rust")).
static func palette(palette_name: String) -> Color:
	return PALETTE.get(palette_name, Color.WHITE)

## Случайный, но стабильный вариант поверхности — для разнообразия застройки.
## same seed -> same material, поэтому сцена не «мигает» между загрузками.
static func variant(surface: String, seed_value: int, uv: float = 2.0,
		roughness: float = 0.88) -> StandardMaterial3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var names: Array = PALETTE.keys()
	var pal: String = String(names[rng.randi_range(0, names.size() - 1)])
	var steps: int = UV_STEPS.size()
	var u := uv * float(UV_STEPS[rng.randi_range(0, steps - 1)]) / 2.0
	var tint: Color = PALETTE[pal]
	# Лёгкий сдвиг яркости, чтобы даже одинаковые оттенки не выглядели копией.
	var jitter := rng.randf_range(0.92, 1.08)
	tint = Color(tint.r * jitter, tint.g * jitter, tint.b * jitter)
	return material(surface, u, tint, roughness)

## Сколько всего различных материалов может выдать библиотека.
## Используется тестом и в «Об игре»: 24 поверхности × 16 оттенков × 7 UV.
static func library_size() -> int:
	return SURFACES.size() * PALETTE.size() * UV_STEPS.size()

## Ржавый/пыльный вариант без новых файлов.
static func weathered(surface: String, uv: float = 2.0, amount: float = 0.35) -> StandardMaterial3D:
	var base: Dictionary = SURFACES.get(surface, SURFACES["concrete"])
	var tint: Color = (base["fallback"] as Color).lightened(0.55).lerp(
		Color(0.45, 0.33, 0.24), amount)
	return material(surface, uv, tint)

static func clear_cache() -> void:
	_tex_cache.clear()
	_mat_cache.clear()
