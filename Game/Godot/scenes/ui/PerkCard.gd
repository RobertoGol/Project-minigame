extends Button

# Визуальная карточка перка Fallout 76 (SPECIAL build).
# Используется на экране билдов SPECIAL: 7 колонок S/P/E/C/I/A/L,
# каждая характеристика — свои перк-карты с рангами 1★–3★.

signal perk_toggled(perk_id: String, equipped: bool)

# Данные перка
var perk_id: String = ""
var perk_name: String = ""
var special_key: String = "S"        # какая характеристика требуется
var rank: int = 1                    # 1, 2 или 3
var cost: int = 1                    # сколько очков SPECIAL тратит
var description: String = ""
var equipped: bool = false

# Цвета характеристик Fo76
const SPECIAL_COLORS := {
	"S": Color(0.42, 0.52, 0.42),   # Strength — зелёный
	"P": Color(0.62, 0.42, 0.22),   # Perception — коричневый
	"E": Color(0.52, 0.52, 0.52),   # Endurance — серый
	"C": Color(0.42, 0.42, 0.62),   # Charisma — синий
	"I": Color(0.62, 0.42, 0.62),   # Intelligence — фиолетовый
	"A": Color(0.62, 0.52, 0.22),   # Agility — оранжевый
	"L": Color(0.52, 0.32, 0.52),   # Luck — пурпурный
}

var rank_stars: Label
var perk_label: Label
var desc_label: Label
var cost_label: Label
var icon_label: Label

func _ready() -> void:
	pressed.connect(_on_pressed)
	_update_visual()

func set_data(perk_id: String, perk_name: String, special_key: String,
		rank: int, cost: int, description: String, equipped: bool = false) -> void:
	self.perk_id = perk_id
	self.perk_name = perk_name
	self.special_key = special_key
	self.rank = rank
	self.cost = cost
	self.description = description
	self.equipped = equipped
	_update_visual()

func _update_visual() -> void:
	var color: Color = SPECIAL_COLORS.get(special_key, Color(0.5, 0.5, 0.5))

	# Фон карточки в зависимости от состояния
	var bg_style := StyleBoxFlat.new()
	if equipped:
		bg_style.bg_color = Color(0.18, 0.14, 0.08, 0.95)
		bg_style.border_color = Color(1.0, 0.78, 0.25, 1.0)  # золото — экипировано
	else:
		bg_style.bg_color = Color(0.08, 0.09, 0.08, 0.92)
		bg_style.border_color = color
	bg_style.set_border_width_all(1)
	bg_style.set_corner_radius_all(6)
	add_theme_stylebox_override("normal", bg_style)

	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = Color(0.14, 0.12, 0.08, 0.97)
	hover_style.border_color = Color(1.0, 0.88, 0.45, 1.0)
	hover_style.set_border_width_all(1)
	hover_style.set_corner_radius_all(6)
	add_theme_stylebox_override("hover", hover_style)

	custom_minimum_size = Vector2(150, 200)

	# Иконка характеристики (буква S/P/E/...)
	if not icon_label:
		icon_label = Label.new()
		icon_label.add_theme_font_size_override("font_size", 24)
		icon_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
		icon_label.anchor_left = 0.5
		icon_label.anchor_right = 0.5
		icon_label.offset_left = -20.0
		icon_label.offset_right = 20.0
		icon_label.offset_top = 10.0
		icon_label.offset_bottom = 40.0
		add_child(icon_label)
	icon_label.text = special_key

	# Название перка
	if not perk_label:
		perk_label = Label.new()
		perk_label.add_theme_font_size_override("font_size", 14)
		perk_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
		perk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		perk_label.anchor_left = 0.0
		perk_label.anchor_right = 1.0
		perk_label.offset_left = 6.0
		perk_label.offset_right = -6.0
		perk_label.offset_top = 46.0
		perk_label.offset_bottom = 66.0
		add_child(perk_label)
	perk_label.text = perk_name

	# Звёзды ранга
	if not rank_stars:
		rank_stars = Label.new()
		rank_stars.add_theme_font_size_override("font_size", 16)
		rank_stars.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
		rank_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank_stars.anchor_left = 0.0
		rank_stars.anchor_right = 1.0
		rank_stars.offset_left = 6.0
		rank_stars.offset_right = -6.0
		rank_stars.offset_top = 66.0
		rank_stars.offset_bottom = 86.0
		add_child(rank_stars)
	var stars: String = ""
	for i in range(rank):
		stars += "★"
	for i in range(3 - rank):
		stars += "☆"
	rank_stars.text = stars

	# Стоимость SPECIAL
	if not cost_label:
		cost_label = Label.new()
		cost_label.add_theme_font_size_override("font_size", 12)
		cost_label.add_theme_color_override("font_color", Color(0.72, 0.80, 0.68))
		cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_label.anchor_left = 0.0
		cost_label.anchor_right = 1.0
		cost_label.offset_left = 6.0
		cost_label.offset_right = -6.0
		cost_label.offset_top = 86.0
		cost_label.offset_bottom = 102.0
		add_child(cost_label)
	cost_label.text = "SPECIAL %d" % cost

	# Описание
	if not desc_label:
		desc_label = Label.new()
		desc_label.add_theme_font_size_override("font_size", 11)
		desc_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.74))
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_label.anchor_left = 0.0
		desc_label.anchor_right = 1.0
		desc_label.offset_left = 6.0
		desc_label.offset_right = -6.0
		desc_label.offset_top = 106.0
		desc_label.offset_bottom = 190.0
		add_child(desc_label)
	desc_label.text = description

	# Обновляем текст кнопки (для доступности)
	text = perk_name

func _on_pressed() -> void:
	equipped = not equipped
	_update_visual()
	perk_toggled.emit(perk_id, equipped)

func is_equipped() -> bool:
	return equipped
