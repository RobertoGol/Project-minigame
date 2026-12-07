extends Control

# Экран сборки билдов SPECIAL в стиле Fallout 76.
# 7 колонок характеристик S/P/E/C/I/A/L, под каждой — перк-карты.
# Игрок экипирует перки, тратя очки SPECIAL (всего 49 до 50 уровня).

const UiKit = preload("res://scenes/ui/UiKit.gd")
const PerkCardScn = preload("res://scenes/ui/PerkCard.tscn")

const STAT_KEYS := ["S", "P", "E", "C", "I", "A", "L"]
const STAT_NAMES := {
	"S": "СИЛА", "P": "ВОСПРИЯТИЕ", "E": "ВЫНОСЛИВОСТЬ",
	"C": "ХАРИЗМА", "I": "ИНТЕЛЛЕКТ", "A": "ЛОВКОСТЬ", "L": "УДАЧА"
}
const SPECIAL_COLORS := {
	"S": Color(0.42, 0.52, 0.42),
	"P": Color(0.62, 0.42, 0.22),
	"E": Color(0.52, 0.52, 0.52),
	"C": Color(0.42, 0.42, 0.62),
	"I": Color(0.62, 0.42, 0.62),
	"A": Color(0.62, 0.52, 0.22),
	"L": Color(0.52, 0.32, 0.52)
}

# Всего очков SPECIAL для распределения (как в Fo76: 49 до 50 ур.)
const TOTAL_SPECIAL := 49

# База перков Fo76 (заглушки, реальные названия и эффекты)
const PERK_DB := {
	"S": [
		{"id": "gladiator_1", "name": "Gladiator I", "rank": 1, "cost": 1,
			"desc": "Ближний бой наносит на 10 % больше урона."},
		{"id": "gladiator_2", "name": "Gladiator II", "rank": 2, "cost": 2,
			"desc": "Ближний бой наносит на 20 % больше урона."},
		{"id": "sledge_shooter_1", "name": "Sledge Shooter I", "rank": 1, "cost": 1,
			"desc": "Урон от тяжёлого оружия увеличен на 10 %."},
		{"id": "pack_rat_1", "name": "Pack Rat I", "rank": 1, "cost": 1,
			"desc": "Вес хлама уменьшен на 50 %."},
		{"id": "basher_1", "name": "Basher I", "rank": 1, "cost": 1,
			"desc": "Урон в 올랐다 на 10 % при использовании дубинки."},
	],
	"P": [
		{"id": "locksmith_1", "name": "Locksmith I", "rank": 1, "cost": 1,
			"desc": "Взлом замков упрощён."},
		{"id": "rifleman_1", "name": "Rifleman I", "rank": 1, "cost": 1,
			"desc": "Урон от винтовок увеличен на 10 %."},
		{"id": "awareness_1", "name": "Awareness I", "rank": 2, "cost": 2,
			"desc": "Вы видите уровень близлежащих врагов."},
		{"id": "pickpocket_1", "name": "Pickpocket I", "rank": 1, "cost": 1,
			"desc": "Шанс украсть у неосмотрительных врагов."},
	],
	"E": [
		{"id": "iron_lungs_1", "name": "Iron Lungs I", "rank": 1, "cost": 1,
			"desc": "Вы можете дышать под водой дольше."},
		{"id": "lead_belly_1", "name": "Lead Belly I", "rank": 1, "cost": 1,
			"desc": "Меньше радиации от пищи и воды."},
		{"id": "toughness_1", "name": "Toughness I", "rank": 2, "cost": 2,
			"desc": "+2 к сопротивлению физическому урону."},
		{"id": "rad_resistant_1", "name": "Rad Resistant I", "rank": 1, "cost": 1,
			"desc": "Сопротивление радиации увеличено на 50 %."},
	],
	"C": [
		{"id": "inspirational_1", "name": "Inspirational I", "rank": 1, "cost": 1,
			"desc": "Улучшает эффективность союзников в бою."},
		{"id": "collective_courage_1", "name": "Collective Courage I", "rank": 2, "cost": 2,
			"desc": "Спутники получают на 30 % меньше урона."},
		{"id": "lone_wanderer_1", "name": "Lone Wanderer I", "rank": 2, "cost": 2,
			"desc": "Бонус к урону и переносу веса, если вы одни."},
		{"id": "barter_1", "name": "Barter I", "rank": 1, "cost": 1,
			"desc": "Лучшие цены у торговцев."},
	],
	"I": [
		{"id": "hacker_1", "name": "Hacker I", "rank": 1, "cost": 1,
			"desc": "Взлом терминалов упрощён."},
		{"id": "medic_1", "name": "Medic I", "rank": 1, "cost": 1,
			"desc": "Стимпаки восстанавливают на 20 % больше HP."},
		{"id": "chemist_1", "name": "Chemist I", "rank": 2, "cost": 2,
			"desc": "Эффект химии длится на 50 % дольше."},
		{"id": "science_perk_1", "name": "Science! I", "rank": 1, "cost": 1,
			"desc": "Доступ к рецептам высокотехнологичного крафта."},
	],
	"A": [
		{"id": "sneak_1", "name": "Sneak I", "rank": 1, "cost": 1,
			"desc": "Вы сложнее обнаруживаетесь в режиме скрытности."},
		{"id": "action_boy_1", "name": "Action Boy/Girl I", "rank": 2, "cost": 2,
			"desc": "AP восстанавливается на 25 % быстрее."},
		{"id": "light_step_1", "name": "Light Step I", "rank": 1, "cost": 1,
			"desc": "Мины не срабатывают на вас."},
		{"id": "blitz_1", "name": "Blitz I", "rank": 1, "cost": 1,
			"desc": "Дальность прыжка в V.A.T.S. увеличена."},
	],
	"L": [
		{"id": "bloody_mess_1", "name": "Bloody Mess I", "rank": 1, "cost": 1,
			"desc": "Враги умирают более эффектно."},
		{"id": "ricochet_1", "name": "Ricochet I", "rank": 2, "cost": 2,
			"desc": "Шанс отразить пулю обратно во врага."},
		{"id": "cap_collector_1", "name": "Cap Collector I", "rank": 2, "cost": 2,
			"desc": "Вы получаете больше крышек у торговцев."},
		{"id": "better_criticals_1", "name": "Better Criticals I", "rank": 1, "cost": 1,
			"desc": "Критические удары наносят больше урона."},
	],
}

var root_panel: PanelContainer
var special_label: Label
var used_label: Label
var remaining_label: Label
var stat_labels: Dictionary = {}   # special_key -> Label (текущее значение)
var perk_cards: Array = []          # все созданные карточки
var equipped_perks: Dictionary = {} # perk_id -> true
var stat_values: Dictionary = {}    # special_key -> int (текущее очки характеристики)

var on_done: Callable

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var panel := UiKit.make_panel(Color(0.03, 0.04, 0.03, 0.98))
	panel.name = "SpecialPanel"
	panel.anchor_left = 0.02
	panel.anchor_right = 0.98
	panel.anchor_top = 0.02
	panel.anchor_bottom = 0.98
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.04, 0.03, 0.98)
	bg.set_corner_radius_all(10)
	bg.border_color = UiKit.COLOR_BORDER_AMBER
	bg.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", bg)
	add_child(panel)
	root_panel = panel

	var margin := UiKit.make_margin(14, 14, 12, 12)
	panel.add_child(margin)

	var vbox := UiKit.make_vbox(10)
	margin.add_child(vbox)

	# Заголовок
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var title := UiKit.make_title("SPECIAL — БИЛДЫ ПЕРКОВ", 26)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.85))
	header.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var close := UiKit.make_button("ЗАКРЫТЬ  [Esc]", Vector2(180, 38))
	close.add_theme_font_size_override("font_size", 14)
	close.pressed.connect(func() -> void:
		if on_done != null:
			on_done.call())
	header.add_child(close)

	# Статистика SPECIAL
	var stats_row := UiKit.make_hbox(16)
	vbox.add_child(stats_row)

	var stat_panel := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.92))
	stat_panel.custom_minimum_size = Vector2(320, 60)
	stats_row.add_child(stat_panel)

	var stat_box := UiKit.make_hbox(12)
	stat_panel.add_child(stat_box)

	var total_icon := Label.new()
	total_icon.text = "SPECIAL"
	total_icon.add_theme_font_size_override("font_size", 16)
	total_icon.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	total_icon.add_theme_constant_override("outline_size", 3)
	total_icon.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.85))
	stat_box.add_child(total_icon)

	special_label = Label.new()
	special_label.text = "%d / %d" % [TOTAL_SPECIAL, TOTAL_SPECIAL]
	special_label.add_theme_font_size_override("font_size", 16)
	special_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	stat_box.add_child(special_label)

	used_label = Label.new()
	used_label.text = "Использовано: 0"
	used_label.add_theme_font_size_override("font_size", 13)
	used_label.add_theme_color_override("font_color", Color(0.95, 0.45, 0.45))
	stat_box.add_child(used_label)

	remaining_label = Label.new()
	remaining_label.text = "Осталось: 49"
	remaining_label.add_theme_font_size_override("font_size", 13)
	remaining_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.55))
	stat_box.add_child(remaining_label)

	var hint := UiKit.make_hint("Кликните на карточку перка, чтобы экипировать/снять. Сумма очков SPECIAL не может превышать 49.")
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.offset_left = 12.0
	hint.offset_right = -12.0
	hint.offset_top = 68.0
	hint.offset_bottom = 84.0
	panel.add_child(hint)

	# Сетка характеристик
	var scroll := UiKit.make_scroll()
	vbox.add_child(scroll)

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)

	for key in STAT_KEYS:
		var column := _build_stat_column(key)
		grid.add_child(column)

	# Кнопка готово
	var done_row := UiKit.make_hbox(10)
	vbox.add_child(done_row)

	var done_spacer := Control.new()
	done_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_row.add_child(done_spacer)

	var done_btn := UiKit.make_button("СОХРАНИТЬ БИЛД", Vector2(240, 40))
	done_btn.add_theme_font_size_override("font_size", 15)
	done_btn.pressed.connect(_on_done)
	done_row.add_child(done_btn)

func _build_stat_column(special_key: String) -> PanelContainer:
	var column := UiKit.make_panel(Color(0.04, 0.05, 0.04, 0.92))
	column.custom_minimum_size = Vector2(200, 420)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.04, 0.92)
	bg.set_corner_radius_all(8)
	bg.border_color = SPECIAL_COLORS.get(special_key, Color(0.5, 0.5, 0.5))
	bg.set_border_width_all(1)
	column.add_theme_stylebox_override("panel", bg)

	var vbox := UiKit.make_vbox(8)
	column.add_child(vbox)

	# Заголовок характеристики
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var icon := Label.new()
	icon.text = special_key
	icon.add_theme_font_size_override("font_size", 22)
	icon.add_theme_color_override("font_color", SPECIAL_COLORS.get(special_key, Color(1,1,1)))
	icon.add_theme_constant_override("outline_size", 3)
	icon.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	header.add_child(icon)

	var name := Label.new()
	name.text = STAT_NAMES.get(special_key, special_key)
	name.add_theme_font_size_override("font_size", 15)
	name.add_theme_color_override("font_color", Color(0.92, 0.94, 0.88))
	header.add_child(name)

	var stat_val := Label.new()
	stat_val.text = "1"
	stat_val.add_theme_font_size_override("font_size", 14)
	stat_val.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	stat_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stat_val.custom_minimum_size.x = 24
	header.add_child(stat_val)
	stat_labels[special_key] = stat_val

	vbox.add_child(UiKit.make_separator())

	# Карточки перков под характеристикой
	var perks: Array = PERK_DB.get(special_key, [])
	var cards_box := UiKit.make_vbox(6)
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(cards_box)

	for p in perks:
		var card: Button = PerkCardScn.instantiate() as Button
		card.set_data(p["id"], p["name"], special_key, p["rank"], p["cost"], p["desc"],
			equipped_perks.has(p["id"]))
		card.perk_toggled.connect(_on_perk_toggled.bind(p["id"], p["special_key"], p["cost"], card))
		cards_box.add_child(card)
		perk_cards.append(card)

	return column

func _on_perk_toggled(perk_id: String, special_key: String, cost: int, card: Button) -> void:
	var currently_equipped := equipped_perks.has(perk_id)
	var used := _count_used_special()

	if not currently_equipped:
		# Пытаемся экипировать
		if used + cost > TOTAL_SPECIAL:
			return  # не хватает очков
		equipped_perks[perk_id] = true
		card.equipped = true
	else:
		equipped_perks.erase(perk_id)
		card.equipped = false

	card._update_visual()
	_refresh()

func _count_used_special() -> int:
	var used := 0
	for pid in equipped_perks.keys():
		# ищем перк в БД
		for key in STAT_KEYS:
			for p in PERK_DB.get(key, []):
				if p["id"] == pid:
					used += p["cost"]
					break
	return used

func _refresh() -> void:
	var used := _count_used_special()
	var remaining := TOTAL_SPECIAL - used

	special_label.text = "%d / %d" % [TOTAL_SPECIAL, TOTAL_SPECIAL]
	used_label.text = "Использовано: %d" % used
	remaining_label.text = "Осталось: %d" % remaining

	if used_label:
		used_label.add_theme_color_override("font_color",
			Color(0.95, 0.45, 0.45) if remaining < 0 else Color(0.95, 0.85, 0.45))
	if remaining_label:
		remaining_label.add_theme_color_override("font_color",
			Color(0.55, 0.95, 0.55) if remaining >= 0 else Color(0.95, 0.45, 0.45))

	# Обновляем цифры характеристик (базовые 1 + бонусы от перков? пока просто 1)
	for key in STAT_KEYS:
		if stat_labels.has(key):
			stat_labels[key].text = "1"

func _on_done() -> void:
	# Сохраняем билд в GameState (как выбранные перки)
	var perk_ids := []
	for pid in equipped_perks.keys():
		perk_ids.append(pid)
	GameState.equipped_perks = perk_ids.duplicate()
	emit_signal("build_saved", perk_ids.duplicate())
	if on_done != null:
		on_done.call()

func get_equipped_perks() -> Array:
	var ids := []
	for pid in equipped_perks.keys():
		ids.append(pid)
	return ids.duplicate()

func set_equipped_perks(ids: Array) -> void:
	equipped_perks = {}
	for pid in ids:
		equipped_perks[pid] = true
	# обновить визуал карточек
	for card in perk_cards:
		card.equipped = equipped_perks.has(card.perk_id)
		card._update_visual()
	_refresh()

# Сигнал сохранения билда
signal build_saved(perk_ids: Array)
