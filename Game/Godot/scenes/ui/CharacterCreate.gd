extends Control

const UiKit = preload("res://scenes/ui/UiKit.gd")
const MenuBg = preload("res://scenes/ui/MenuBackground.gd")
const AppearanceEditorScr = preload("res://scenes/ui/AppearanceEditor.gd")

const TOTAL_EXTRA := 49
const STAT_MIN := 1
const STAT_MAX := 15
const STAT_KEYS := ["S", "P", "E", "C", "I", "A", "L"]
const STAT_NAMES := {
	"S": "Сила", "P": "Восприятие", "E": "Выносливость", "C": "Харизма",
	"I": "Интеллект", "A": "Ловкость", "L": "Удача"
}
const PRESETS := {
	"guardian": {"S": 10, "P": 5, "E": 15, "C": 4, "I": 5, "A": 10, "L": 7},
	"assassin": {"S": 7, "P": 12, "E": 6, "C": 4, "I": 6, "A": 15, "L": 6},
	"cleric": {"S": 4, "P": 7, "E": 8, "C": 11, "I": 15, "A": 7, "L": 4},
	"sorcerer": {"S": 3, "P": 8, "E": 5, "C": 5, "I": 15, "A": 8, "L": 12},
	"bard": {"S": 4, "P": 7, "E": 6, "C": 15, "I": 9, "A": 10, "L": 5},
	"druid": {"S": 6, "P": 8, "E": 12, "C": 9, "I": 11, "A": 7, "L": 3},
	"monk": {"S": 12, "P": 9, "E": 9, "C": 4, "I": 5, "A": 12, "L": 5},
	"samurai": {"S": 13, "P": 8, "E": 10, "C": 4, "I": 5, "A": 12, "L": 4},
	"summoner": {"S": 3, "P": 9, "E": 6, "C": 7, "I": 15, "A": 7, "L": 9},
	"alchemist": {"S": 4, "P": 9, "E": 8, "C": 6, "I": 15, "A": 7, "L": 7}
}

var selected_class: String = "guardian"
var specials := {"S": 1, "P": 1, "E": 1, "C": 1, "I": 1, "A": 1, "L": 1}
var selected_color := Color(0.33, 0.45, 0.31)

var stat_value_labels := {}
var class_buttons := {}
var color_buttons: Array[Button] = []
var appearance_editor: Control
var appearance_overlay: ColorRect
var remaining_label: Label
var name_edit: LineEdit
var class_name_label: Label
var class_role_label: Label
var class_desc_label: Label
var skills_label: Label
var stats_label: Label
var error_label: Label

var COLORS := [
	Color(0.33, 0.45, 0.31),
	Color(0.45, 0.36, 0.25),
	Color(0.30, 0.38, 0.50),
	Color(0.52, 0.28, 0.26),
	Color(0.40, 0.30, 0.48),
	Color(0.55, 0.52, 0.42)
]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_header()
	_build_content()
	_build_footer()
	name_edit.text = ProfileManager.nickname if ProfileManager.nickname != "" else "Странник"
	_apply_preset(selected_class)
	_build_appearance_overlay()
	_refresh()

func _build_background() -> void:
	var bg := MenuBg.new()
	bg.name = "Background"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

func _build_header() -> void:
	var header := VBoxContainer.new()
	header.anchor_left = 0.0
	header.anchor_right = 1.0
	header.offset_top = 14.0
	header.offset_bottom = 96.0
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 2)
	add_child(header)

	var title := UiKit.make_title("СОЗДАНИЕ ПЕРСОНАЖА", 34)
	header.add_child(title)
	var sub := UiKit.make_label("Выберите класс, распределите SPECIAL и настройте внешний вид", 14,
		Color(0.72, 0.80, 0.68))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(sub)

func _build_content() -> void:
	var content := HBoxContainer.new()
	content.name = "Content"
	content.anchor_left = 0.025
	content.anchor_right = 0.975
	content.anchor_top = 0.145
	content.anchor_bottom = 0.79
	content.add_theme_constant_override("separation", 12)
	add_child(content)

	var left_panel := UiKit.make_panel(Color(0.05, 0.07, 0.05, 0.9))
	left_panel.custom_minimum_size.x = 280.0
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(left_panel)
	_build_class_panel(left_panel)
	# (внешность доступна через кнопку в футере)

	var center_panel := UiKit.make_panel(Color(0.05, 0.07, 0.05, 0.9))
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(center_panel)
	_build_special_panel(center_panel)

	var right_panel := UiKit.make_panel(Color(0.05, 0.07, 0.05, 0.9))
	right_panel.custom_minimum_size.x = 320.0
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(right_panel)
	_build_summary_panel(right_panel)

func _build_class_panel(parent: PanelContainer) -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	parent.add_child(vbox)
	vbox.add_child(UiKit.make_label("КЛАСС ПЕРСОНАЖА", 16, Color(1.0, 0.78, 0.25)))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 400.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)

	for key in GameState.CLASS_DATA.keys():
		var data: Dictionary = GameState.CLASS_DATA[key]
		var button := UiKit.make_button(String(data["name"]), Vector2(250, 38))
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_select_class.bind(String(key)))
		list.add_child(button)
		class_buttons[String(key)] = button

func _build_special_panel(parent: PanelContainer) -> void:
	var vbox := _scroll_wrap(parent)
	vbox.add_theme_constant_override("separation", 5)

	vbox.add_child(UiKit.make_label("SPECIAL", 16, Color(1.0, 0.78, 0.25)))
	remaining_label = UiKit.make_label("", 13, Color(0.72, 0.92, 0.62))
	vbox.add_child(remaining_label)

	for key in STAT_KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_label := UiKit.make_label(String(STAT_NAMES[key]), 14, Color(0.86, 0.88, 0.82))
		name_label.custom_minimum_size.x = 128.0
		row.add_child(name_label)

		var minus := UiKit.make_button("−", Vector2(34, 30))
		minus.add_theme_font_size_override("font_size", 18)
		minus.pressed.connect(_change_stat.bind(String(key), -1))
		row.add_child(minus)

		var value := UiKit.make_label("1", 16, Color(1.0, 0.9, 0.55))
		value.custom_minimum_size.x = 40.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(value)
		stat_value_labels[String(key)] = value

		var plus := UiKit.make_button("+", Vector2(34, 30))
		plus.add_theme_font_size_override("font_size", 18)
		plus.pressed.connect(_change_stat.bind(String(key), 1))
		row.add_child(plus)

		vbox.add_child(row)

	vbox.add_child(UiKit.make_separator())

	var name_label := UiKit.make_label("ИМЯ ПЕРСОНАЖА", 13, Color(0.72, 0.80, 0.68))
	vbox.add_child(name_label)
	name_edit = UiKit.make_line_edit("Странник", Vector2(300, 38))
	vbox.add_child(name_edit)

	vbox.add_child(UiKit.make_label("ЦВЕТ БРОНИ", 13, Color(0.72, 0.80, 0.68)))
	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 8)
	vbox.add_child(color_row)
	for i in COLORS.size():
		var color: Color = COLORS[i]
		var button := UiKit.make_button("", Vector2(36, 36))
		button.add_theme_stylebox_override("normal", UiKit.panel_style(color, color.lightened(0.35), 4))
		button.add_theme_stylebox_override("hover", UiKit.panel_style(color.lightened(0.15), Color(1.0, 0.85, 0.4), 4))
		button.pressed.connect(_select_color.bind(color))
		color_row.add_child(button)
		color_buttons.append(button)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	var random_button := UiKit.make_button("СЛУЧАЙНО", Vector2(146, 34))
	random_button.add_theme_font_size_override("font_size", 13)
	random_button.pressed.connect(_randomize_stats)
	action_row.add_child(random_button)
	var reset_button := UiKit.make_button("СБРОС", Vector2(146, 34))
	reset_button.add_theme_font_size_override("font_size", 13)
	reset_button.pressed.connect(_reset_stats)
	action_row.add_child(reset_button)
	vbox.add_child(action_row)

func _build_summary_panel(parent: PanelContainer) -> void:
	var vbox := _scroll_wrap(parent)
	vbox.add_theme_constant_override("separation", 6)

	vbox.add_child(UiKit.make_label("СВОДКА", 16, Color(1.0, 0.78, 0.25)))
	class_name_label = UiKit.make_label("", 20, Color(0.92, 0.95, 0.88))
	vbox.add_child(class_name_label)
	class_role_label = UiKit.make_label("", 13, Color(0.68, 0.86, 0.72))
	vbox.add_child(class_role_label)
	class_desc_label = UiKit.make_label("", 13, Color(0.80, 0.84, 0.78))
	class_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	class_desc_label.custom_minimum_size.x = 290.0
	vbox.add_child(class_desc_label)

	vbox.add_child(UiKit.make_separator())
	vbox.add_child(UiKit.make_label("НАВЫКИ", 13, Color(0.72, 0.80, 0.68)))
	skills_label = UiKit.make_label("", 13, Color(0.88, 0.90, 0.84))
	skills_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skills_label.custom_minimum_size.x = 290.0
	vbox.add_child(skills_label)

	vbox.add_child(UiKit.make_separator())
	vbox.add_child(UiKit.make_label("ПРОИЗВОДНЫЕ", 13, Color(0.72, 0.80, 0.68)))
	stats_label = UiKit.make_label("", 14, Color(0.92, 0.90, 0.72))
	stats_label.custom_minimum_size.x = 290.0
	vbox.add_child(stats_label)

	vbox.add_child(UiKit.make_separator())
	vbox.add_child(UiKit.make_label("ГИЛЬДИЯ: Одинокие странники", 12, Color(0.66, 0.74, 0.64)))
	vbox.add_child(UiKit.make_label("Профессия: определяется классом", 12, Color(0.66, 0.74, 0.64)))

func _build_footer() -> void:
	error_label = UiKit.make_label("", 14, Color(1.0, 0.55, 0.45))
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.anchor_left = 0.0
	error_label.anchor_right = 1.0
	error_label.anchor_top = 1.0
	error_label.anchor_bottom = 1.0
	error_label.offset_top = -112.0
	error_label.offset_bottom = -86.0
	add_child(error_label)

	var footer := HBoxContainer.new()
	footer.anchor_left = 0.0
	footer.anchor_right = 1.0
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_top = -78.0
	footer.offset_bottom = -18.0
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 16)
	add_child(footer)

	var back := UiKit.make_button("НАЗАД", Vector2(240, 46))
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn"))
	footer.add_child(back)

	var appearance_button := UiKit.make_button("ВНЕШНОСТЬ (FO76)", Vector2(240, 46))
	appearance_button.pressed.connect(_open_appearance)
	footer.add_child(appearance_button)

	var start := UiKit.make_button("НАЧАТЬ ИГРУ", Vector2(300, 46))
	start.pressed.connect(_start_game)
	footer.add_child(start)

func _build_appearance_overlay() -> void:
	appearance_overlay = ColorRect.new()
	appearance_overlay.name = "AppearanceOverlay"
	UiKit.style_overlay(appearance_overlay)
	appearance_overlay.visible = false
	add_child(appearance_overlay)

	var panel := UiKit.make_panel(Color(0.05, 0.07, 0.05, 0.98))
	panel.anchor_left = 0.08
	panel.anchor_right = 0.92
	panel.anchor_top = 0.06
	panel.anchor_bottom = 0.92
	appearance_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_child(UiKit.make_title("ВНЕШНОСТЬ", 24))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := UiKit.make_button("ГОТОВО", Vector2(160, 40))
	close.pressed.connect(_close_appearance)
	header.add_child(close)
	vbox.add_child(header)
	vbox.add_child(UiKit.make_separator())

	appearance_editor = AppearanceEditorScr.new()
	appearance_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	appearance_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(appearance_editor)

func _open_appearance() -> void:
	if appearance_overlay != null:
		appearance_overlay.visible = true

func _close_appearance() -> void:
	if appearance_overlay != null:
		appearance_overlay.visible = false
	# синхронизируем цвет брони
	if appearance_editor != null and appearance_editor.has_method("get_appearance"):
		var app: Dictionary = appearance_editor.get_appearance()
		var ac = app.get("armor_color", null)
		if ac is Color:
			selected_color = ac
	_refresh()

func _scroll_wrap(parent: PanelContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)
	return vbox

func _select_class(key: String) -> void:
	selected_class = key
	_apply_preset(key)
	_refresh()

func _apply_preset(key: String) -> void:
	var preset: Dictionary = PRESETS.get(key, PRESETS["guardian"])
	specials = preset.duplicate()
	for stat_key in specials.keys():
		specials[stat_key] = int(specials[stat_key])

func _change_stat(key: String, delta: int) -> void:
	var current := int(specials[key])
	var next := current + delta
	if next < STAT_MIN or next > STAT_MAX:
		return
	if delta > 0 and _remaining_points() <= 0:
		return
	specials[key] = next
	_refresh()

func _remaining_points() -> int:
	var used := 0
	for key in STAT_KEYS:
		used += int(specials[key]) - STAT_MIN
	return TOTAL_EXTRA - used

func _randomize_stats() -> void:
	for key in STAT_KEYS:
		specials[key] = STAT_MIN
	var left := TOTAL_EXTRA
	var guard := 0
	while left > 0 and guard < 5000:
		guard += 1
		var key: String = STAT_KEYS[randi() % STAT_KEYS.size()]
		if int(specials[key]) < STAT_MAX:
			specials[key] = int(specials[key]) + 1
			left -= 1
	if left > 0:
		for key in STAT_KEYS:
			while left > 0 and int(specials[key]) < STAT_MAX:
				specials[key] = int(specials[key]) + 1
				left -= 1
	_refresh()

func _reset_stats() -> void:
	for key in STAT_KEYS:
		specials[key] = STAT_MIN
	_refresh()

func _select_color(color: Color) -> void:
	selected_color = color
	for i in color_buttons.size():
		color_buttons[i].modulate = Color(1, 1, 1) if COLORS[i] == color else Color(0.55, 0.55, 0.55)

func _refresh() -> void:
	var remaining := _remaining_points()
	if remaining_label:
		remaining_label.text = "Осталось очков: %d / %d" % [remaining, TOTAL_EXTRA]
	for key in STAT_KEYS:
		if stat_value_labels.has(key):
			stat_value_labels[key].text = str(int(specials[key]))

	for key in class_buttons.keys():
		var button: Button = class_buttons[key]
		button.modulate = Color(1.0, 1.0, 0.55) if key == selected_class else Color(1, 1, 1)

	var data := GameState.get_class_data(selected_class)
	class_name_label.text = String(data["name"])
	class_role_label.text = String(data["role"])
	class_desc_label.text = String(data["desc"])

	var skill_text := ""
	var skills: Array = data["skills"]
	for i in skills.size():
		var skill: Dictionary = skills[i]
		skill_text += "%d) %s  (%d MP)\n    %s\n" % [
			i + 1, String(skill["name"]), int(float(skill["cost"])), String(skill["desc"])
		]
	skills_label.text = skill_text.strip_edges()

	var max_hp := 80.0 + float(specials["E"]) * 10.0
	var max_ap := 70.0 + float(specials["A"]) * 10.0
	var max_mp := 50.0 + float(specials["I"]) * 10.0
	stats_label.text = "HP: %d\nAP: %d\nMP: %d\nОпыт: 0 / 100" % [
		int(max_hp), int(max_ap), int(max_mp)
	]

func _start_game() -> void:
	if _remaining_points() != 0:
		error_label.text = "Распределите все очки SPECIAL."
		return
	var nick := name_edit.text.strip_edges()
	if nick == "":
		nick = "Странник"
	var appearance := {}
	if appearance_editor != null and appearance_editor.has_method("get_appearance"):
		appearance = appearance_editor.get_appearance()
		var ac = appearance.get("armor_color", null)
		if ac is Color:
			selected_color = ac
	ProfileManager.create_character(nick, selected_class, specials, selected_color, appearance)
	get_tree().change_scene_to_file("res://scenes/locations/Camp.tscn")

