extends Control

## Создание персонажа: имя, класс (10 классов Log Horizon),
## 49 очков SPECIAL и палитра брони. Все элементы — под палец (>= 52 px).

const UiKit := preload("res://core/UiKit.gd")

const SPECIAL_KEYS := ["S", "P", "E", "C", "I", "A", "L"]
const SPECIAL_NAMES := {
	"S": "Сила", "P": "Восприятие", "E": "Выносливость", "C": "Харизма",
	"I": "Интеллект", "A": "Ловкость", "L": "Удача",
}
const COLORS := [
	Color(0.33, 0.45, 0.31), Color(0.42, 0.62, 0.90), Color(0.62, 0.30, 0.80),
	Color(0.85, 0.55, 0.25), Color(0.55, 0.75, 0.95), Color(0.90, 0.80, 0.40),
]
const MAX_POINTS := 49

var special: Dictionary = {"S": 5, "P": 5, "E": 5, "C": 5, "I": 5, "A": 5, "L": 5}
var class_id: String = "guardian"
var color: Color = COLORS[0]
var points_left: int = 0

var name_edit: LineEdit
var points_label: Label
var desc_label: Label
var class_box: VBoxContainer
var special_rows: Dictionary = {}
var preview: Control
var selected_buttons: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build()
	_refresh_points()
	_select_class("guardian")

func _build() -> void:
	var margin := UiKit.make_margin(18, 18, 12, 12)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var root_box := UiKit.make_vbox(8)
	margin.add_child(root_box)

	var header := UiKit.make_hbox(12)
	root_box.add_child(header)
	var title := UiKit.make_label("СОЗДАНИЕ ПЕРСОНАЖА", 26, UiKit.BORDER_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := UiKit.make_button("НАЗАД", Vector2(150, 50))
	back.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn"))
	header.add_child(back)

	var columns := UiKit.make_hbox(12)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(columns)

	# --- классы
	var class_panel := UiKit.make_panel(Color(0.05, 0.07, 0.06, 0.9))
	class_panel.custom_minimum_size = Vector2(430, 0)
	class_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(class_panel)
	var class_scroll := UiKit.make_scroll()
	class_panel.add_child(class_scroll)
	class_box = UiKit.make_vbox(6)
	class_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	class_scroll.add_child(class_box)
	for cid in GameState.CLASS_DATA.keys():
		var data: Dictionary = GameState.CLASS_DATA[cid]
		var row := UiKit.make_hbox(8)
		class_box.add_child(row)
		var swatch := ColorRect.new()
		swatch.color = data["color"]
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var btn := UiKit.make_button("%s — %s" % [String(data["name"]), String(data["role"])],
			Vector2(360, 52))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cid_copy: String = String(cid)
		btn.pressed.connect(func() -> void: _select_class(cid_copy))
		row.add_child(btn)
		selected_buttons[cid] = btn

	# --- SPECIAL
	var special_panel := UiKit.make_panel(Color(0.05, 0.07, 0.06, 0.9))
	special_panel.custom_minimum_size = Vector2(470, 0)
	special_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(special_panel)
	var sbox := UiKit.make_vbox(6)
	special_panel.add_child(sbox)
	name_edit = UiKit.make_line_edit("Имя персонажа", Vector2(420, 52))
	name_edit.text = ProfileManager.nickname if ProfileManager.nickname != "" else "Странник"
	sbox.add_child(name_edit)
	points_label = UiKit.make_label("", 15, UiKit.BORDER_GOLD)
	sbox.add_child(points_label)
	for key in SPECIAL_KEYS:
		var row := UiKit.make_hbox(8)
		sbox.add_child(row)
		var label := UiKit.make_label(String(SPECIAL_NAMES[key]), 14, UiKit.TEXT_MAIN)
		label.custom_minimum_size.x = 130
		row.add_child(label)
		var minus := UiKit.make_button("-", Vector2(58, 48))
		row.add_child(minus)
		var value := UiKit.make_label("5", 20, UiKit.BORDER_GOLD)
		value.custom_minimum_size.x = 46
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(value)
		var plus := UiKit.make_button("+", Vector2(58, 48))
		row.add_child(plus)
		var key_copy: String = String(key)
		minus.pressed.connect(func() -> void: _change_special(key_copy, -1))
		plus.pressed.connect(func() -> void: _change_special(key_copy, 1))
		special_rows[key] = value

	# --- предпросмотр
	var preview_panel := UiKit.make_panel(Color(0.05, 0.07, 0.06, 0.9))
	preview_panel.custom_minimum_size = Vector2(420, 0)
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(preview_panel)
	var pbox := UiKit.make_vbox(8)
	preview_panel.add_child(pbox)
	pbox.add_child(UiKit.make_section_header("ВНЕШНИЙ ВИД"))
	var color_row := UiKit.make_hbox(8)
	pbox.add_child(color_row)
	for c in COLORS:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(46, 46)
		btn.add_theme_stylebox_override("normal", UiKit.button_style(c, Color(0, 0, 0, 0), 23))
		btn.add_theme_stylebox_override("pressed", UiKit.button_style(c.lightened(0.2), Color(1, 1, 1, 0.8), 23))
		var c_copy: Color = c
		btn.pressed.connect(func() -> void: _select_color(c_copy))
		color_row.add_child(btn)

	preview = Control.new()
	preview.name = "Preview"
	preview.custom_minimum_size = Vector2(360, 260)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.draw.connect(_draw_preview)
	pbox.add_child(preview)

	desc_label = UiKit.make_wrapped("", 13, UiKit.TEXT_DIM)
	pbox.add_child(desc_label)

	# --- футер
	var footer := UiKit.make_hbox(12)
	root_box.add_child(footer)
	var reset := UiKit.make_button("СБРОСИТЬ SPECIAL", Vector2(260, 56))
	reset.pressed.connect(func() -> void:
		for key in SPECIAL_KEYS:
			special[key] = 5
			(special_rows[key] as Label).text = "5"
		_refresh_points())
	footer.add_child(reset)
	# Выбор сложности прямо при создании персонажа (меняется и в настройках).
	var diff_btn := UiKit.make_button("СЛОЖНОСТЬ: %s" % String(DifficultyManager.data()["name"]),
		Vector2(340, 56))
	diff_btn.pressed.connect(func() -> void:
		DifficultyManager.cycle()
		diff_btn.text = "СЛОЖНОСТЬ: %s" % String(DifficultyManager.data()["name"]))
	footer.add_child(diff_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var start := UiKit.make_button("НАЧАТЬ ИГРУ", Vector2(320, 60))
	start.add_theme_font_size_override("font_size", UiKit.fs(19))
	start.pressed.connect(_start_game)
	footer.add_child(start)

func _draw_preview() -> void:
	var s := preview.size
	var cx := s.x * 0.5
	var base_y := s.y * 0.82
	preview.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.04, 0.03, 0.6))
	var body_col := color
	# Торс
	preview.draw_rect(Rect2(Vector2(cx - 42, base_y - 170), Vector2(84, 100)), body_col)
	# Голова
	preview.draw_circle(Vector2(cx, base_y - 200), 32.0, Color(0.86, 0.68, 0.53))
	# Ноги
	preview.draw_rect(Rect2(Vector2(cx - 34, base_y - 70), Vector2(28, 70)), body_col.darkened(0.2))
	preview.draw_rect(Rect2(Vector2(cx + 6, base_y - 70), Vector2(28, 70)), body_col.darkened(0.2))
	# Руки
	preview.draw_rect(Rect2(Vector2(cx - 66, base_y - 165), Vector2(20, 84)), body_col.darkened(0.15))
	preview.draw_rect(Rect2(Vector2(cx + 46, base_y - 165), Vector2(20, 84)), body_col.darkened(0.15))
	# Рюкзак C.A.M.P.
	preview.draw_rect(Rect2(Vector2(cx + 30, base_y - 160), Vector2(22, 60)), Color(0.32, 0.26, 0.18))
	var cdata: Dictionary = GameState.get_class_data(class_id)
	preview.draw_string(ThemeDB.fallback_font, Vector2(16, 28), String(cdata["name"]),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.BORDER_GOLD)

func _select_class(id: String) -> void:
	class_id = id
	var data: Dictionary = GameState.get_class_data(id)
	var skills: Array = data["skills"]
	var skill_lines: Array[String] = []
	for skill in skills:
		skill_lines.append("• %s — %s" % [String(skill["name"]), String(skill["desc"])])
	desc_label.text = "%s\n%s\n\nНавыки:\n%s" % [String(data["role"]), String(data["desc"]),
		"\n".join(PackedStringArray(skill_lines))]
	for cid in selected_buttons.keys():
		var btn: Button = selected_buttons[cid]
		btn.add_theme_color_override("font_color",
			UiKit.BORDER_GOLD if cid == id else Color(0.93, 0.91, 0.84))
	if preview:
		preview.queue_redraw()

func _select_color(c: Color) -> void:
	color = c
	if preview:
		preview.queue_redraw()

func _change_special(key: String, delta: int) -> void:
	var value := int(special[key]) + delta
	if value < 1 or value > 12:
		return
	if delta > 0 and points_left <= 0:
		return
	special[key] = value
	(special_rows[key] as Label).text = str(value)
	_refresh_points()

func _refresh_points() -> void:
	var used := 0
	for key in SPECIAL_KEYS:
		used += int(special[key]) - 5
	points_left = MAX_POINTS - used
	points_label.text = "Очки SPECIAL: осталось %d из %d" % [points_left, MAX_POINTS]

func _start_game() -> void:
	var nick := name_edit.text
	GameState.set_character(nick, class_id, special, color, {})
	ProfileManager.nickname = GameState.player_name
	ProfileManager.has_character = true
	ProfileManager.character = GameState.character_data()
	ProfileManager.save_profile()
	SaveManager.save_to_slot(0)
	GameState.log_msg("Добро пожаловать в Акибу, %s! Сложность: %s." % [
		GameState.player_name, String(DifficultyManager.data()["name"])])
	get_tree().change_scene_to_file("res://scenes/world/Vault76Start.tscn")
