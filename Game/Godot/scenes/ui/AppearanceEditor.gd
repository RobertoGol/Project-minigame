extends Control

# AppearanceEditor — редактор внешности в стиле Fallout 76 (RobCo).
# Пол, тело, лицо, волосы, макияж, тон кожи, готовые пресеты, случайный выбор.
# Используется при создании персонажа и для перередактирования в игре.
# Данные хранятся в словаре `appearance`; незадействованные пока в рендере поля
# сохраняются для дальнейшего применения.

const UiKit = preload("res://scenes/ui/UiKit.gd")

signal appearance_changed

# --- готовые пресеты лица (Fallout 76: по 15 человеческих + по 5 гулей на пол) ---
const FACE_PRESETS_HUMAN := 15
const FACE_PRESETS_GHOUL := 5

const SEX_OPTIONS := ["male", "female"]
const SEX_NAMES := {"male": "Мужской", "female": "Женский"}
const RACE_OPTIONS := ["human", "ghoul"]
const RACE_NAMES := {"human": "Человек", "ghoul": "Гуль (после ур. 50)"}

# слайдеры: key, подпись, min, max, step, default
const FACE_FIELDS := [
	["face_shape", "Форма лица", 0.0, 1.0, 0.01, 0.5],
	["forehead", "Лоб", 0.0, 1.0, 0.01, 0.5],
	["brow_height", "Высота бровей", 0.0, 1.0, 0.01, 0.5],
	["brow_thickness", "Толщина бровей", 0.0, 1.0, 0.01, 0.5],
	["brow_angle", "Угол бровей", 0.0, 1.0, 0.01, 0.5],
	["eye_size", "Размер глаз", 0.0, 1.0, 0.01, 0.5],
	["eye_shape", "Форма глаз", 0.0, 1.0, 0.01, 0.5],
	["eye_spacing", "Расстояние глаз", 0.0, 1.0, 0.01, 0.5],
	["eye_pupil", "Размер зрачка", 0.0, 1.0, 0.01, 0.5],
	["eye_squint", "Прищур / повеки", 0.0, 1.0, 0.01, 0.5],
	["cheekbones", "Скулы", 0.0, 1.0, 0.01, 0.5],
	["cheeks", "Щёки", 0.0, 1.0, 0.01, 0.5],
	["nose_bridge", "Нос: мост", 0.0, 1.0, 0.01, 0.5],
	["nose_tip", "Нос: кончик", 0.0, 1.0, 0.01, 0.5],
	["nose_width", "Нос: ширина ноздрей", 0.0, 1.0, 0.01, 0.5],
	["nose_angle", "Нос: угол", 0.0, 1.0, 0.01, 0.5],
	["jaw_width", "Челюсть: ширина", 0.0, 1.0, 0.01, 0.5],
	["jaw_height", "Челюсть: высота", 0.0, 1.0, 0.01, 0.5],
	["jaw_angle", "Челюсть: угол", 0.0, 1.0, 0.01, 0.5],
	["chin_width", "Подбородок: ширина", 0.0, 1.0, 0.01, 0.5],
	["chin_height", "Подбородок: высота", 0.0, 1.0, 0.01, 0.5],
	["chin_depth", "Подбородок: глубина", 0.0, 1.0, 0.01, 0.5],
	["chin_split", "Подбородок: щель", 0.0, 1.0, 0.01, 0.5],
	["lip_shape", "Губы: форма", 0.0, 1.0, 0.01, 0.5],
	["lip_upper", "Губы: верхняя", 0.0, 1.0, 0.01, 0.5],
	["lip_lower", "Губы: нижняя", 0.0, 1.0, 0.01, 0.5],
	["lip_width", "Губы: ширина", 0.0, 1.0, 0.01, 0.5],
	["ear_size", "Уши: размер", 0.0, 1.0, 0.01, 0.5],
]

const BODY_FIELDS := [
	["height", "Рост", 0.85, 1.15, 0.01, 1.0],
	["weight", "Вес / тучность", 0.0, 1.0, 0.01, 0.5],
	["muscle", "Мышцы", 0.0, 1.0, 0.01, 0.5],
	["shoulder_width", "Ширина плеч", 0.0, 1.0, 0.01, 0.5],
	["arm_length", "Длина рук", 0.85, 1.15, 0.01, 1.0],
	["leg_length", "Длина ног", 0.85, 1.15, 0.01, 1.0],
	["chest", "Грудь", 0.0, 1.0, 0.01, 0.5],
	["waist", "Талия / живот", 0.0, 1.0, 0.01, 0.5],
	["hips", "Бёдра / ягодицы", 0.0, 1.0, 0.01, 0.5],
]

const HAIR_STYLES := ["short", "buzz", "long", "ponytail", "bun", "bald", "spikes", "mohawk"]
const HAIR_STYLE_NAMES := {
	"short": "Короткие", "buzz": "Под машинку", "long": "Длинные",
	"ponytail": "Хвост", "bun": "Пучок", "bald": "Лысый",
	"spikes": "Шипы", "mohawk": "Ирокез",
}
const BEARD_STYLES := ["none", "stubble", "mustache", "goatee", "beard", "full"]
const BEARD_STYLE_NAMES := {
	"none": "Нет", "stubble": "Щетина", "mustache": "Усы",
	"goatee": "Козлиная бородка", "beard": "Борода", "full": "Полная",
}

const DEFAULT_APPEARANCE := {
	"sex": "male",
	"race": "human",
	"face_preset": 0,
	"skin_tone": Color(0.86, 0.68, 0.53),
	"eye_color": Color(0.30, 0.45, 0.35),
	"hair_style": "short",
	"hair_color": Color(0.13, 0.10, 0.08),
	"hairline": 0.5,
	"bald": 0.0,
	"beard_style": "none",
	"beard_color": Color(0.13, 0.10, 0.08),
	# макияж / war paint
	"makeup_eyes": 0.0,
	"makeup_lips": 0.0,
	"makeup_cheeks": 0.0,
	"makeup_forehead": 0.0,
	"war_paint": 0.0,
	"tattoo": 0.0,
	"scars": 0.0,
	"freckles": 0.0,
	# броня (цвет отдельно от внешности, но часть редактора)
	"armor_color": Color(0.33, 0.45, 0.31),
}

var appearance: Dictionary = {}
var slider_refs := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	appearance = default_appearance()
	_build()

func default_appearance() -> Dictionary:
	var d: Dictionary = DEFAULT_APPEARANCE.duplicate(true)
	# добавить все поля слайдеров
	for f in FACE_FIELDS:
		d[String(f[0])] = float(f[5])
	for f in BODY_FIELDS:
		d[String(f[0])] = float(f[5])
	return d

func get_appearance() -> Dictionary:
	return appearance.duplicate(true)

func set_appearance(data: Dictionary) -> void:
	var base := default_appearance()
	for k in data.keys():
		base[k] = data[k]
	appearance = base
	_restore_ui()

func _build() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(vbox)

	vbox.add_child(UiKit.make_label("FALLOUT-76 РЕДАКТОР ВНЕШНОСТИ", 14, Color(1.0, 0.78, 0.25)))

	# Пол / раса / пресет
	vbox.add_child(_cycle_row("sex", "Пол", SEX_OPTIONS, SEX_NAMES))
	vbox.add_child(_cycle_row("race", "Раса", RACE_OPTIONS, RACE_NAMES))
	vbox.add_child(_cycle_row("hair_style", "Причёска", HAIR_STYLES, HAIR_STYLE_NAMES))
	vbox.add_child(_cycle_row("beard_style", "Борода / усы", BEARD_STYLES, BEARD_STYLE_NAMES))
	vbox.add_child(_preset_row())

	vbox.add_child(_section("ЛИЦО"))
	for f in FACE_FIELDS:
		vbox.add_child(_slider_row(String(f[0]), String(f[1]), float(f[2]), float(f[3]), float(f[4]), float(f[5])))
	vbox.add_child(_color_row("eye_color", "Цвет глаз"))
	vbox.add_child(_slider_row("scars", "Шрамы", 0.0, 1.0, 0.01, 0.0))
	vbox.add_child(_slider_row("freckles", "Веснушки", 0.0, 1.0, 0.01, 0.0))

	vbox.add_child(_section("ТЕЛО"))
	for f in BODY_FIELDS:
		vbox.add_child(_slider_row(String(f[0]), String(f[1]), float(f[2]), float(f[3]), float(f[4]), float(f[5])))
	vbox.add_child(_color_row("skin_tone", "Тон кожи"))

	vbox.add_child(_section("ВОЛОСЫ"))
	vbox.add_child(_color_row("hair_color", "Цвет волос"))
	vbox.add_child(_color_row("beard_color", "Цвет бороды"))
	vbox.add_child(_slider_row("hairline", "Линия роста волос", 0.0, 1.0, 0.01, 0.5))
	vbox.add_child(_slider_row("bald", "Лысина", 0.0, 1.0, 0.01, 0.0))

	vbox.add_child(_section("МАКИЯЖ / РАСКРАСКА"))
	vbox.add_child(_slider_row("makeup_eyes", "Макияж глаз", 0.0, 1.0, 0.01, 0.0))
	vbox.add_child(_slider_row("makeup_lips", "Макияж губ", 0.0, 1.0, 0.01, 0.0))
	vbox.add_child(_slider_row("makeup_cheeks", "Румяна", 0.0, 1.0, 0.01, 0.0))
	vbox.add_child(_slider_row("makeup_forehead", "Макияж лба", 0.0, 1.0, 0.01, 0.0))
	vbox.add_child(_slider_row("war_paint", "War paint", 0.0, 1.0, 0.01, 0.0))
	vbox.add_child(_slider_row("tattoo", "Татуировки", 0.0, 1.0, 0.01, 0.0))

	vbox.add_child(_section("БРОНЯ"))
	vbox.add_child(_color_row("armor_color", "Цвет брони"))

	# случайно / сброс
	var row := HBoxContainer.new()
	var rnd := UiKit.make_button("СЛУЧАЙНО", Vector2(150, 34))
	rnd.pressed.connect(_randomize)
	row.add_child(rnd)
	var reset := UiKit.make_button("СБРОС", Vector2(150, 34))
	reset.pressed.connect(func() -> void: set_appearance(default_appearance()))
	row.add_child(reset)
	vbox.add_child(row)

func _section(title: String) -> Label:
	var l := UiKit.make_label(title, 13, Color(0.72, 0.80, 0.68))
	return l

func _cycle_row(key: String, label: String, options: Array, names: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := UiKit.make_label(label, 13, Color(0.86, 0.88, 0.82))
	name_label.custom_minimum_size.x = 150.0
	row.add_child(name_label)
	var value_label := UiKit.make_label("", 13, Color(1.0, 0.9, 0.55))
	value_label.custom_minimum_size.x = 140.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value_label)
	slider_refs[key + "_label"] = value_label
	var cycle_btn := UiKit.make_button("▶", Vector2(40, 30))
	cycle_btn.pressed.connect(func() -> void: _cycle(key, options, names, value_label))
	row.add_child(cycle_btn)
	_refresh_cycle(key, options, names, value_label)
	return row

func _cycle(key: String, options: Array, names: Dictionary, value_label: Label) -> void:
	var cur := String(appearance.get(key, options[0]))
	var idx := options.find(cur)
	idx = (idx + 1) % options.size()
	appearance[key] = String(options[idx])
	_refresh_cycle(key, options, names, value_label)
	emit_signal("appearance_changed", appearance.duplicate(true))

func _refresh_cycle(key: String, options: Array, names: Dictionary, value_label: Label) -> void:
	var cur := String(appearance.get(key, options[0]))
	value_label.text = String(names.get(cur, cur))

func _preset_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := UiKit.make_label("Готовое лицо", 13, Color(0.86, 0.88, 0.82))
	name_label.custom_minimum_size.x = 150.0
	row.add_child(name_label)
	var prev := UiKit.make_button("◀", Vector2(40, 30))
	prev.pressed.connect(func() -> void: _change_preset(-1))
	row.add_child(prev)
	var value_label := UiKit.make_label("1 / %d" % FACE_PRESETS_HUMAN, 13, Color(1.0, 0.9, 0.55))
	value_label.custom_minimum_size.x = 140.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slider_refs["face_preset_label"] = value_label
	row.add_child(value_label)
	var next := UiKit.make_button("▶", Vector2(40, 30))
	next.pressed.connect(func() -> void: _change_preset(1))
	row.add_child(next)
	return row

func _change_preset(delta: int) -> void:
	var max_presets := FACE_PRESETS_GHOUL if String(appearance.get("race", "human")) == "ghoul" else FACE_PRESETS_HUMAN
	var cur := int(appearance.get("face_preset", 0)) + delta
	cur = clampi(cur, 0, max_presets - 1)
	appearance["face_preset"] = cur
	var label: Label = slider_refs.get("face_preset_label")
	if label:
		label.text = "%d / %d" % [cur + 1, max_presets]
	emit_signal("appearance_changed", appearance.duplicate(true))

func _slider_row(key: String, label: String, min_v: float, max_v: float, step: float, value: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var header := HBoxContainer.new()
	var name_label := UiKit.make_label(label, 12, Color(0.86, 0.88, 0.82))
	header.add_child(name_label)
	var val_label := UiKit.make_label("", 11, Color(1.0, 0.9, 0.55))
	val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(val_label)
	box.add_child(header)
	var slider := UiKit.make_slider(min_v, max_v, step, appearance.get(key, value))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float) -> void: _set_slider(key, v, val_label))
	box.add_child(slider)
	slider_refs[key] = slider
	slider_refs[key + "_val"] = val_label
	val_label.text = "%.2f" % slider.value
	return box

func _set_slider(key: String, v: float, val_label: Label) -> void:
	appearance[key] = v
	val_label.text = "%.2f" % v
	emit_signal("appearance_changed", appearance.duplicate(true))

func _color_row(key: String, label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := UiKit.make_label(label, 13, Color(0.86, 0.88, 0.82))
	name_label.custom_minimum_size.x = 150.0
	row.add_child(name_label)
	var picker := ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(80, 30)
	var c: Color = appearance.get(key, Color.WHITE)
	if c is Color:
		picker.color = c
	picker.color_changed.connect(func(col: Color) -> void: _set_color(key, col))
	row.add_child(picker)
	slider_refs[key + "_picker"] = picker
	return row

func _set_color(key: String, col: Color) -> void:
	appearance[key] = col
	emit_signal("appearance_changed", appearance.duplicate(true))

func _randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var d := get_appearance()
	d["sex"] = SEX_OPTIONS[rng.randi() % SEX_OPTIONS.size()]
	d["face_preset"] = rng.randi() % FACE_PRESETS_HUMAN
	for f in FACE_FIELDS:
		d[String(f[0])] = rng.randf_range(float(f[2]), float(f[3]))
	for f in BODY_FIELDS:
		d[String(f[0])] = rng.randf_range(float(f[2]), float(f[3]))
	d["hair_style"] = HAIR_STYLES[rng.randi() % HAIR_STYLES.size()]
	d["beard_style"] = BEARD_STYLES[rng.randi() % BEARD_STYLES.size()]
	d["hair_color"] = Color.from_hsv(rng.randf(), rng.randf_range(0.0, 0.5), rng.randf_range(0.1, 0.9))
	d["skin_tone"] = Color.from_hsv(rng.randf_range(0.02, 0.12), rng.randf_range(0.1, 0.5), rng.randf_range(0.4, 0.95))
	d["eye_color"] = Color.from_hsv(rng.randf(), rng.randf_range(0.2, 0.9), rng.randf_range(0.3, 0.9))
	set_appearance(d)

func _restore_ui() -> void:
	for key in slider_refs.keys():
		if key.ends_with("_val") or key.ends_with("_label") or key.ends_with("_picker"):
			continue
		var node = slider_refs[key]
		if node is HSlider and appearance.has(key):
			node.value = float(appearance[key])
	# cycle labels
	if slider_refs.has("sex_label"):
		_refresh_cycle("sex", SEX_OPTIONS, SEX_NAMES, slider_refs["sex_label"])
	if slider_refs.has("race_label"):
		_refresh_cycle("race", RACE_OPTIONS, RACE_NAMES, slider_refs["race_label"])
	if slider_refs.has("hair_style_label"):
		_refresh_cycle("hair_style", HAIR_STYLES, HAIR_STYLE_NAMES, slider_refs["hair_style_label"])
	if slider_refs.has("beard_style_label"):
		_refresh_cycle("beard_style", BEARD_STYLES, BEARD_STYLE_NAMES, slider_refs["beard_style_label"])
	for key in ["eye_color", "skin_tone", "hair_color", "beard_color", "armor_color"]:
		var pk: String = key + "_picker"
		if slider_refs.has(pk) and appearance.has(key):
			var picker: ColorPickerButton = slider_refs[pk]
			var c = appearance[key]
			if c is Color:
				picker.color = c
	emit_signal("appearance_changed", appearance.duplicate(true))
