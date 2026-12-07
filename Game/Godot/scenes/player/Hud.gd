extends CanvasLayer

# HUD в духе Fallout 76 + Log Horizon:
# полосы HP/MP/AP/RAD, уровень/опыт, задание, подсказки взаимодействия,
# V.A.T.S., карта, инвентарь, навыки, персонаж, задания и настройки.
# Экраны паузы оформлены как Pip-Boy: 4 раздела STATS / ITEM / DATA / RADIO.

const UiKit = preload("res://scenes/ui/UiKit.gd")
const WorldMapScript = preload("res://scenes/ui/WorldMap.gd")
const SpecialBuildScreenScn = preload("res://scenes/ui/SpecialBuildScreen.tscn")

var root: Control
var hp_bar: ProgressBar
var mp_bar: ProgressBar
var ap_bar: ProgressBar
var rad_bar: ProgressBar
var survival_label: Label
var progress_label: Label
var inventory_label: Label
var quest_label: Label
var stealth_label: Label
var prompt_label: Label
var controls_label: Label
var vats_panel: PanelContainer
var vats_label: Label
var vats_tint: ColorRect
var damage_tint: ColorRect
var log_label: Label
var pause_overlay: ColorRect
var screens_overlay: ColorRect
var screen_title_label: Label
var screen_body: VBoxContainer
var current_screen: String = ""
var fps_label: Label

var log_lines: Array[String] = []

var tab_stats: Button
var tab_item: Button
var tab_data: Button
var tab_radio: Button
var tabs: HBoxContainer
var special_build_screen: Control

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	root = Control.new()
	root.name = "HudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	vats_tint = ColorRect.new()
	vats_tint.name = "VatsTint"
	vats_tint.color = Color(0.1, 1.0, 0.1, 0.07)
	vats_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vats_tint.visible = false
	root.add_child(vats_tint)

	damage_tint = ColorRect.new()
	damage_tint.name = "DamageTint"
	damage_tint.color = Color(0.7, 0.0, 0.0, 0.0)
	damage_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(damage_tint)

	_build_left_panel()
	_build_quest_panel()
	_build_center_labels()
	_build_vats_panel()
	_build_log()
	_build_controls()

	GameState.stats_updated.connect(_refresh)
	GameState.stealth_changed.connect(_on_stealth)
	GameState.message_logged.connect(_on_log)
	GameState.player_hit.connect(_on_player_hit)
	GameState.quest_updated.connect(_refresh_quest)

	UiKit.ignore_mouse(root)
	_refresh()
	_refresh_quest()
	_build_pause_menu()
	_build_screens()
	_build_fps()

func _build_left_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "StatusPanel"
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(430, 220)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.04, 0.92)
	bg.set_corner_radius_all(8)
	bg.border_color = UiKit.COLOR_BORDER_AMBER
	bg.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", bg)
	root.add_child(panel)

	var margin := UiKit.make_margin(14, 14, 12, 12)
	panel.add_child(margin)

	var vbox := UiKit.make_vbox(6)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "VAULT 76  ×  LOG HORIZON"
	title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.85))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title)

	hp_bar = _add_bar(vbox, "HP", Color(0.92, 0.28, 0.28))
	mp_bar = _add_bar(vbox, "MP", Color(0.25, 0.55, 0.92))
	ap_bar = _add_bar(vbox, "AP", Color(0.95, 0.85, 0.25))
	rad_bar = _add_bar(vbox, "RAD", Color(0.55, 0.9, 0.1))

	survival_label = Label.new()
	survival_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.82))
	survival_label.add_theme_font_size_override("font_size", 13)
	survival_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(survival_label)

	progress_label = Label.new()
	progress_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	progress_label.add_theme_font_size_override("font_size", 13)
	progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(progress_label)

	inventory_label = Label.new()
	inventory_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	inventory_label.add_theme_font_size_override("font_size", 12)
	inventory_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(inventory_label)

func _add_bar(parent: Node, title: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 44
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(240, 18)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.04, 0.9)
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)

	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)

	row.add_child(bar)

	var value_label := Label.new()
	value_label.text = "0/0"
	value_label.custom_minimum_size.x = 86
	value_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	value_label.add_theme_font_size_override("font_size", 12)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value_label)

	bar.set_meta("value_label", value_label)
	return bar

func _build_quest_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "QuestPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -340.0
	panel.offset_right = -18.0
	panel.offset_top = 18.0
	panel.offset_bottom = 110.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.04, 0.92)
	bg.set_corner_radius_all(8)
	bg.border_color = UiKit.COLOR_BORDER_AMBER
	bg.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", bg)
	root.add_child(panel)

	var margin := UiKit.make_margin(14, 14, 10, 10)
	panel.add_child(margin)

	var vbox := UiKit.make_vbox(4)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "ЗАДАНИЕ"
	title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.85))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title)

	quest_label = Label.new()
	quest_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.92))
	quest_label.add_theme_font_size_override("font_size", 13)
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.custom_minimum_size.x = 296
	quest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(quest_label)

func _build_center_labels() -> void:
	stealth_label = Label.new()
	stealth_label.name = "StealthLabel"
	stealth_label.text = "[ СКРЫТ ]"
	stealth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stealth_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.45))
	stealth_label.add_theme_font_size_override("font_size", 18)
	stealth_label.add_theme_constant_override("outline_size", 4)
	stealth_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	stealth_label.visible = false
	stealth_label.anchor_left = 0.5
	stealth_label.anchor_right = 0.5
	stealth_label.offset_left = -150.0
	stealth_label.offset_right = 150.0
	stealth_label.offset_top = 22.0
	stealth_label.offset_bottom = 52.0
	root.add_child(stealth_label)

	prompt_label = Label.new()
	prompt_label.name = "PromptLabel"
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	prompt_label.add_theme_font_size_override("font_size", 16)
	prompt_label.add_theme_constant_override("outline_size", 3)
	prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	prompt_label.anchor_left = 0.5
	prompt_label.anchor_right = 0.5
	prompt_label.anchor_top = 1.0
	prompt_label.anchor_bottom = 1.0
	prompt_label.offset_left = -260.0
	prompt_label.offset_right = 260.0
	prompt_label.offset_top = -168.0
	prompt_label.offset_bottom = -138.0
	prompt_label.visible = false
	root.add_child(prompt_label)

func _build_vats_panel() -> void:
	vats_panel = PanelContainer.new()
	vats_panel.name = "VatsPanel"
	vats_panel.anchor_left = 0.5
	vats_panel.anchor_right = 0.5
	vats_panel.anchor_top = 1.0
	vats_panel.anchor_bottom = 1.0
	vats_panel.offset_left = -280.0
	vats_panel.offset_right = 280.0
	vats_panel.offset_top = -140.0
	vats_panel.offset_bottom = -74.0
	vats_panel.visible = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.05, 0.95)
	bg.set_corner_radius_all(6)
	bg.border_color = Color(0.55, 0.95, 0.55)
	bg.set_border_width_all(1)
	vats_panel.add_theme_stylebox_override("panel", bg)
	root.add_child(vats_panel)

	var margin := UiKit.make_margin(12, 12, 8, 8)
	vats_panel.add_child(margin)

	vats_label = Label.new()
	vats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vats_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))
	vats_label.add_theme_font_size_override("font_size", 14)
	vats_label.add_theme_constant_override("outline_size", 3)
	vats_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	margin.add_child(vats_label)

func _build_log() -> void:
	log_label = Label.new()
	log_label.name = "MessageLog"
	log_label.anchor_left = 0.0
	log_label.anchor_right = 0.0
	log_label.anchor_top = 1.0
	log_label.anchor_bottom = 1.0
	log_label.offset_left = 18.0
	log_label.offset_right = 640.0
	log_label.offset_top = -130.0
	log_label.offset_bottom = -18.0
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85))
	log_label.add_theme_font_size_override("font_size", 13)
	root.add_child(log_label)

func _build_controls() -> void:
	controls_label = Label.new()
	controls_label.name = "Controls"
	controls_label.text = "WASD — движение   Shift — бег   Ctrl/C — присесть   Space — прыжок   ЛКМ — атака\nTAB/V — V.A.T.S.   1/2 — навыки   F — взаимодействие   H — стимпак   R — радавейн\nM — карта   I — инвентарь   K — навыки   P — персонаж   J — задания   F1 — помощь\nEsc — пауза   Колесо — зум   ПКМ — поворот камеры"
	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	controls_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	controls_label.anchor_left = 1.0
	controls_label.anchor_right = 1.0
	controls_label.anchor_top = 1.0
	controls_label.anchor_bottom = 1.0
	controls_label.offset_left = -580.0
	controls_label.offset_right = -18.0
	controls_label.offset_top = -110.0
	controls_label.offset_bottom = -12.0
	controls_label.add_theme_color_override("font_color", Color(0.8, 0.86, 0.8, 0.75))
	controls_label.add_theme_font_size_override("font_size", 11)
	root.add_child(controls_label)

func _refresh() -> void:
	_set_bar(hp_bar, GameState.hp, GameState.effective_max_hp())
	_set_bar(mp_bar, GameState.mp, GameState.max_mp)
	_set_bar(ap_bar, GameState.ap, GameState.max_ap)
	_set_bar(rad_bar, GameState.rads, 100.0)
	if survival_label:
		survival_label.text = "ЕДА %d%%   ВОДА %d%%   КЛАСС: %s" % [
			int(GameState.hunger), int(GameState.thirst), GameState.main_class
		]
	if progress_label:
		progress_label.text = "%s   УР. %d   XP %d/%d" % [
			GameState.player_name, GameState.level, GameState.xp, GameState.xp_to_next
		]
	if inventory_label:
		inventory_label.text = "ХЛАМ %d   ПАТРОНЫ %d   СТИМ %d   РАДАВЭЙН %d" % [
			GameState.inventory["scrap"], GameState.inventory["ammo"],
			GameState.inventory["stimpak"], GameState.inventory["radaway"]
		]

func _refresh_quest() -> void:
	if not quest_label:
		return
	if GameState.enemies_total <= 0:
		quest_label.text = GameState.quest_title
	elif GameState.enemies_defeated >= GameState.enemies_total:
		quest_label.text = "%s\nВЫПОЛНЕНО: %d/%d" % [
			GameState.quest_title, GameState.enemies_defeated, GameState.enemies_total
		]
	else:
		quest_label.text = "%s\nУбито: %d/%d" % [
			GameState.quest_title, GameState.enemies_defeated, GameState.enemies_total
		]

func _set_bar(bar: ProgressBar, value: float, max_value: float) -> void:
	bar.max_value = maxf(1.0, max_value)
	bar.value = clampf(value, 0.0, bar.max_value)
	var value_label: Label = bar.get_meta("value_label")
	if value_label:
		value_label.text = "%d/%d" % [int(value), int(max_value)]

func _process(_delta: float) -> void:
	_refresh()

	if fps_label:
		var show_fps := bool(ProfileManager.settings.get("show_fps", false))
		fps_label.visible = show_fps
		if show_fps:
			fps_label.text = "%d FPS" % Engine.get_frames_per_second()

	var active: bool = VatsManager.is_active and is_instance_valid(VatsManager.selected_target)
	vats_panel.visible = active
	vats_tint.visible = VatsManager.is_active

	if active:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var dist := 5.0
		if player:
			dist = player.global_position.distance_to(VatsManager.selected_target.global_position)
		var chance := VatsManager.calculate_hit_chance(dist, VatsManager.selected_part)
		vats_label.text = "V.A.T.S.  •  %s  •  ШАНС %d%%\nЛКМ — выстрел   •   3 — сменить часть   •   TAB — выход" % [
			VatsManager.selected_part.to_upper(), chance
		]

	_update_prompt()

func _update_prompt() -> void:
	var text := ""
	if GameState.active_vehicle != null:
		text = "[F] Выйти из транспорта"
	else:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player:
			var nearest: Node3D = null
			var best := 3.5
			for node in get_tree().get_nodes_in_group("interactable"):
				if not is_instance_valid(node):
					continue
				var d: float = player.global_position.distance_to(node.global_position)
				if d < best:
					best = d
					nearest = node
			if nearest:
				text = "[F] " + _interact_label(nearest)
	prompt_label.visible = text != ""
	if text != "":
		prompt_label.text = text

func _interact_label(node: Node) -> String:
	var path := ""
	var scr = node.get_script()
	if scr:
		path = String(scr.resource_path)
	if path.ends_with("Workbench.gd"):
		return "Верстак C.A.M.P. — крафт (5 хлама)"
	if path.ends_with("LootItem.gd"):
		return "Подобрать лут"
	if path.ends_with("VehicleBase.gd"):
		return "Сесть в " + String(node.name)
	return "Взаимодействовать"

func _on_stealth(is_crouching: bool) -> void:
	stealth_label.visible = is_crouching

func _on_player_hit() -> void:
	damage_tint.color = Color(0.7, 0.0, 0.0, 0.34)
	var tween := create_tween()
	tween.tween_property(damage_tint, "color:a", 0.0, 0.45)

func _on_log(text: String) -> void:
	log_lines.append(text)
	while log_lines.size() > 5:
		log_lines.pop_front()
	log_label.text = "\n".join(PackedStringArray(log_lines))

# ------------------------------------------------------------
# ПАУЗА (FO76-стиль)
# ------------------------------------------------------------
func _build_pause_menu() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.color = Color(0.02, 0.03, 0.02, 0.82)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.visible = false
	root.add_child(pause_overlay)

	var panel := PanelContainer.new()
	panel.name = "PausePanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = -300.0
	panel.offset_bottom = 300.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.05, 0.96)
	bg.set_corner_radius_all(10)
	bg.border_color = UiKit.COLOR_BORDER_AMBER
	bg.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", bg)
	pause_overlay.add_child(panel)

	var margin := UiKit.make_margin(22, 22, 18, 18)
	panel.add_child(margin)

	var vbox := UiKit.make_vbox(10)
	margin.add_child(vbox)

	var title := UiKit.make_title("ПАУЗА", 28)
	vbox.add_child(title)

	var sub := UiKit.make_label("%s • %s • ур. %d" % [
		GameState.player_name, GameState.main_class, GameState.level
	], 13, Color(0.76, 0.82, 0.74))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	vbox.add_child(UiKit.make_separator())

	var scroll := UiKit.make_scroll()
	vbox.add_child(scroll)

	var buttons := UiKit.make_vbox(6)
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(buttons)

	buttons.add_child(_pause_button("ПРОДОЛЖИТЬ", _resume_game))
	buttons.add_child(_pause_button("КАРТА  [M]", func() -> void: _open_screen("map")))
	buttons.add_child(_pause_button("ИНВЕНТАРЬ  [I]", func() -> void: _open_screen("inventory")))
	buttons.add_child(_pause_button("НАВЫКИ  [K]", func() -> void: _open_screen("skills")))
	buttons.add_child(_pause_button("СПЕЦ. НАВЫКИ", func() -> void: _open_special_build()))
	buttons.add_child(_pause_button("ПЕРСОНАЖ  [P]", func() -> void: _open_screen("character")))
	buttons.add_child(_pause_button("ЗАДАНИЯ  [J]", func() -> void: _open_screen("quests")))
	buttons.add_child(_pause_button("ВНЕШНОСТЬ", func() -> void: _open_appearance()))
	buttons.add_child(_pause_button("НАСТРОЙКИ", func() -> void: _open_screen("settings")))
	buttons.add_child(_pause_button("СОХРАНИТЬ  [F5]", _save_from_menu))
	buttons.add_child(_pause_button("ЗАГРУЗИТЬ  [F9]", _load_from_menu))
	buttons.add_child(_pause_button("В ГЛАВНОЕ МЕНЮ", _return_to_menu))
	buttons.add_child(_pause_button("ВЫЙТИ ИЗ ИГРЫ", _quit_from_menu))

func _pause_button(text: String, callback: Callable) -> Button:
	var button := UiKit.make_button(text, Vector2(400, 38))
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(callback)
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	return button

# ------------------------------------------------------------
# ЭКРАНЫ ПАУЗЫ (Pip-Boy 4 раздела: STATS / ITEM / DATA / RADIO)
# ------------------------------------------------------------
func _build_screens() -> void:
	screens_overlay = ColorRect.new()
	screens_overlay.name = "ScreensOverlay"
	UiKit.style_overlay(screens_overlay)
	screens_overlay.visible = false
	screens_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(screens_overlay)

	var panel := UiKit.make_panel(Color(0.035, 0.045, 0.035, 0.98))
	panel.anchor_left = 0.04
	panel.anchor_right = 0.96
	panel.anchor_top = 0.04
	panel.anchor_bottom = 0.96
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.035, 0.045, 0.035, 0.98)
	bg.set_corner_radius_all(10)
	bg.border_color = UiKit.COLOR_BORDER_AMBER
	bg.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", bg)
	screens_overlay.add_child(panel)

	var margin := UiKit.make_margin(18, 18, 14, 14)
	panel.add_child(margin)

	var vbox := UiKit.make_vbox(10)
	margin.add_child(vbox)

	# Заголовок + табы
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	screen_title_label = UiKit.make_label("", 22, Color(1.0, 0.78, 0.25))
	header.add_child(screen_title_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var close := UiKit.make_button("ЗАКРЫТЬ  [Esc]", Vector2(180, 38))
	close.add_theme_font_size_override("font_size", 14)
	close.pressed.connect(_close_screen)
	close.process_mode = Node.PROCESS_MODE_ALWAYS
	header.add_child(close)

	vbox.add_child(UiKit.make_separator())

	# Pip-Boy табы: STATS / ITEM / DATA / RADIO
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vbox.add_child(tabs)

	tab_stats = UiKit.make_tab_button("STATS", true)
	tab_stats.pressed.connect(func() -> void:
		_switch_tab("stats")
		_clear_screen()
		_populate_stats_tab())
	tabs.add_child(tab_stats)

	tab_item = UiKit.make_tab_button("ITEM", false)
	tab_item.pressed.connect(func() -> void:
		_switch_tab("item")
		_clear_screen()
		_populate_inventory_tab())
	tabs.add_child(tab_item)

	tab_data = UiKit.make_tab_button("DATA", false)
	tab_data.pressed.connect(func() -> void:
		_switch_tab("data")
		_clear_screen()
		_populate_quests_tab())
	tabs.add_child(tab_data)

	tab_radio = UiKit.make_tab_button("RADIO", false)
	tab_radio.pressed.connect(func() -> void:
		_switch_tab("radio")
		_clear_screen()
		_populate_settings_tab())
	tabs.add_child(tab_radio)

	vbox.add_child(UiKit.make_separator())

	var scroll := UiKit.make_scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	screen_body = VBoxContainer.new()
	screen_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_body.add_theme_constant_override("separation", 8)
	scroll.add_child(screen_body)

func _switch_tab(tab_id: String) -> void:
	# Только меняет визуальное состояние таб-кнопок. Заполнение тела экрана
	# делает вызывающий код (_open_screen или обработчик нажатия таба).
	var tab_upper := tab_id.to_upper()
	for btn in [tab_stats, tab_item, tab_data, tab_radio]:
		var active: bool = btn.text == tab_upper
		if active:
			btn.add_theme_color_override("font_color", UiKit.COLOR_BORDER_GOLD)
		else:
			btn.add_theme_color_override("font_color", UiKit.COLOR_TEXT_DIM)
		if active:
			btn.add_theme_stylebox_override("normal", UiKit.button_style(UiKit.COLOR_BORDER_GOLD, UiKit.COLOR_BORDER_GOLD, 4))
			btn.add_theme_color_override("font_color", Color(0.04, 0.05, 0.04, 1.0))
		else:
			btn.add_theme_stylebox_override("normal", UiKit.button_style(Color(0.06, 0.07, 0.06, 0.9), UiKit.COLOR_BORDER_AMBER, 4))

func _clear_screen() -> void:
	for child in screen_body.get_children():
		child.queue_free()

func _open_screen(screen_id: String) -> void:
	current_screen = screen_id
	pause_overlay.visible = false
	screens_overlay.visible = true
	get_tree().paused = true
	_clear_screen()

	# Карта — полноэкранный вид, табы скрыты
	if screen_id == "map":
		tabs.visible = false
		_populate_map()
		return

	tabs.visible = true
	# Активируем подходящий таб по умолчанию
	match screen_id:
		"inventory":
			_switch_tab("item")
			_populate_inventory_tab()
		"skills":
			_switch_tab("data")
			_populate_skills()
		"character":
			_switch_tab("stats")
			_populate_character()
		"quests":
			_switch_tab("data")
			_populate_quests_tab()
		"settings":
			_switch_tab("radio")
			_populate_settings_tab()
		_:
			screen_title_label.text = "МЕНЮ"
			_switch_tab("stats")
			_populate_stats_tab()

func _close_screen() -> void:
	screens_overlay.visible = false
	current_screen = ""
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _add_body_label(text: String, size: int = 14, color: Color = Color(0.86, 0.90, 0.84)) -> Label:
	var label := UiKit.make_label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_body.add_child(label)
	return label

func _add_body_button(text: String, callback: Callable, width: float = 320.0) -> Button:
	var button := UiKit.make_button(text, Vector2(width, 38))
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(callback)
	screen_body.add_child(button)
	return button

# --- Таб STATS: charakter + SPECIAL ---
func _populate_stats_tab() -> void:
	screen_title_label.text = "ПЕРСОНАЖ — STATS"
	_add_body_label(GameState.player_name, 26, Color(1.0, 0.82, 0.35))
	_add_body_label("%s • %s" % [GameState.main_class, GameState.sub_class], 16, Color(0.82, 0.90, 0.80))
	_add_body_label("Гильдия: %s (ур. %d)   •   Профессия: %s   •   Крышки: %d" % [
		GameState.guild_name, GameState.guild_level, GameState.profession, GameState.gold
	], 13, Color(0.74, 0.82, 0.70))
	_add_body_label("Уровень %d   •   XP %d/%d" % [GameState.level, GameState.xp, GameState.xp_to_next],
		14, Color(0.90, 0.86, 0.55))
	_add_body_label("HP %d/%d    MP %d/%d    AP %d/%d    RAD %d/100" % [
		int(GameState.hp), int(GameState.effective_max_hp()),
		int(GameState.mp), int(GameState.max_mp),
		int(GameState.ap), int(GameState.max_ap), int(GameState.rads)
	], 14, Color(0.86, 0.90, 0.84))

	_add_body_label("SPECIAL", 16, Color(1.0, 0.78, 0.25))
	var names := {
		"S": "Сила", "P": "Восприятие", "E": "Выносливость", "C": "Харизма",
		"I": "Интеллект", "A": "Ловкость", "L": "Удача"
	}
	var grid := UiKit.make_grid(2, 40, 4)
	for key in ["S", "P", "E", "C", "I", "A", "L"]:
		grid.add_child(UiKit.make_label("%s: %d" % [String(names[key]), int(GameState.special[key])],
			14, Color(0.86, 0.90, 0.82)))
	screen_body.add_child(grid)

	_add_body_label("Комплект: %s. Классовые навыки смотрите во вкладке «Навыки»." % GameState.sub_class,
		12, Color(0.70, 0.78, 0.68))

# --- Таб ITEM: инвентарь ---
func _populate_inventory_tab() -> void:
	screen_title_label.text = "ИНВЕНТАРЬ — ITEM"
	_add_body_label("ХЛАМ: %d     ПАТРОНЫ: %d     КРЫШКИ: %d" % [
		int(GameState.inventory["scrap"]), int(GameState.inventory["ammo"]), GameState.gold
	], 15, Color(0.86, 0.90, 0.72))

	var stim_row := HBoxContainer.new()
	stim_row.add_theme_constant_override("separation", 12)
	var stim_label := UiKit.make_label("Стимпак  ×%d" % int(GameState.inventory["stimpak"]), 15)
	stim_label.custom_minimum_size.x = 240.0
	stim_row.add_child(stim_label)
	var stim_btn := UiKit.make_button("ИСПОЛЬЗОВАТЬ", Vector2(200, 36))
	stim_btn.pressed.connect(func() -> void:
		GameState.use_stimpak()
		_clear_screen()
		_populate_inventory_tab())
	stim_row.add_child(stim_btn)
	screen_body.add_child(stim_row)

	var rad_row := HBoxContainer.new()
	rad_row.add_theme_constant_override("separation", 12)
	var rad_label := UiKit.make_label("Радавейн  ×%d" % int(GameState.inventory["radaway"]), 15)
	rad_label.custom_minimum_size.x = 240.0
	rad_row.add_child(rad_label)
	var rad_btn := UiKit.make_button("ИСПОЛЬЗОВАТЬ", Vector2(200, 36))
	rad_btn.pressed.connect(func() -> void:
		GameState.use_radaway()
		_clear_screen()
		_populate_inventory_tab())
	rad_row.add_child(rad_btn)
	screen_body.add_child(rad_row)

	_add_body_label("Хлам — материал для крафта на верстаке C.A.M.P. (5 хлама → стимпак + патроны).",
		12, Color(0.70, 0.78, 0.68))
	_add_body_label("Патроны расходуются при выстрелах в V.A.T.S. Стимпаки и радавейн можно использовать на клавишах H и R.",
		12, Color(0.70, 0.78, 0.68))

# --- Таб DATA: задания / навыки / персонаж ---
func _populate_quests_tab() -> void:
	screen_title_label.text = "ДАННЫЕ — DATA"
	_add_body_label("АКТИВНЫЕ ЗАДАНИЯ", 16, Color(1.0, 0.78, 0.25))
	_add_body_label("%s — убито %d/%d" % [
		GameState.quest_title, GameState.enemies_defeated, maxi(1, GameState.enemies_total)
	], 15, Color(0.90, 0.92, 0.84))
	for q in GameState.quests:
		var state := "ВЫПОЛНЕНО" if bool(q.get("done", false)) else "АКТИВНО"
		_add_body_label("%s — %s\n%s" % [String(q.get("title", "")), state, String(q.get("desc", ""))],
			13, Color(0.80, 0.86, 0.76))

	_add_body_label("ГИЛЬДЕЙСКИЕ КОНТРАКТЫ", 16, Color(1.0, 0.78, 0.25))
	_add_body_label("• Зачистить руины и найти древние артефакты.\n• Собрать 50 хлама для C.A.M.P.\n• Победить 10 противников без смерти.",
		13, Color(0.72, 0.80, 0.70))

# --- Настройки (DATA/RADIO общий экран) ---
func _populate_settings_tab() -> void:
	screen_title_label.text = "НАСТРОЙКИ — RADIO"
	_add_setting_slider("Общая громкость", "master", 0.0, 1.0, 0.05)
	_add_setting_slider("Музыка", "music", 0.0, 1.0, 0.05)
	_add_setting_slider("Звуки", "sfx", 0.0, 1.0, 0.05)
	_add_setting_slider("Чувствительность мыши", "sensitivity", 0.2, 4.0, 0.1)
	_add_setting_check("Полноэкранный режим", "fullscreen")
	_add_setting_check("Показывать FPS", "show_fps")
	_add_body_label("Настройки сохраняются автоматически в user://settings.json.", 12, Color(0.70, 0.78, 0.68))

# --- Карта ---
func _populate_map() -> void:
	screen_title_label.text = "КАРТА АППАЛАЧИИ"
	var map := WorldMapScript.new()
	map.custom_minimum_size.y = clampf(screens_overlay.size.y * 0.55, 300.0, 620.0)
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_body.add_child(map)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	screen_body.add_child(row)

	var camp := UiKit.make_button("БЫСТРОЕ ПУТЕШЕСТВИЕ: ЛАГЕРЬ", Vector2(380, 40))
	camp.pressed.connect(_travel_to.bind("res://scenes/locations/Camp.tscn"))
	row.add_child(camp)

	var ruins := UiKit.make_button("БЫСТРОЕ ПУТЕШЕСТВИЕ: РУИНЫ", Vector2(380, 40))
	ruins.pressed.connect(_travel_to.bind("res://scenes/locations/Ruins.tscn"))
	row.add_child(ruins)

	_add_body_label("Карта показывает игрока, врагов, транспорт, верстак и лут. Быстрое путешествие сохраняет состояние персонажа.",
		12, Color(0.70, 0.78, 0.68))

# --- Навыки ---
func _populate_skills() -> void:
	screen_title_label.text = "НАВЫКИ — " + GameState.main_class
	var data := GameState.get_class_data(GameState.main_class_id)
	_add_body_label("Роль: %s" % String(data["role"]), 14, Color(0.72, 0.86, 0.70))
	_add_body_label(String(data["desc"]), 13, Color(0.80, 0.84, 0.78))

	var skills: Array = data["skills"]
	for i in skills.size():
		var skill: Dictionary = skills[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var text := "%d) %s   •   %d MP\n%s" % [
			i + 1, String(skill["name"]), int(float(skill["cost"])), String(skill["desc"])
		]
		var label := UiKit.make_label(text, 14, Color(0.90, 0.92, 0.86))
		label.custom_minimum_size.x = 700.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var button := UiKit.make_button("ПРИМЕНИТЬ", Vector2(170, 40))
		button.pressed.connect(_use_skill_slot.bind(i + 1))
		row.add_child(button)
		screen_body.add_child(row)

	_add_body_label("В бою навыки 1 и 2 активируются клавишами 1 и 2. Навык тратит MP.",
		12, Color(0.70, 0.78, 0.68))

# --- Персонаж (полный экран, не таб) ---
func _populate_character() -> void:
	screen_title_label.text = "ПЕРСОНАЖ"
	_add_body_label(GameState.player_name, 26, Color(1.0, 0.82, 0.35))
	_add_body_label("%s • %s" % [GameState.main_class, GameState.sub_class], 16, Color(0.82, 0.90, 0.80))
	_add_body_label("Гильдия: %s (ур. %d)   •   Профессия: %s   •   Крышки: %d" % [
		GameState.guild_name, GameState.guild_level, GameState.profession, GameState.gold
	], 13, Color(0.74, 0.82, 0.70))
	_add_body_label("Уровень %d   •   XP %d/%d" % [GameState.level, GameState.xp, GameState.xp_to_next],
		14, Color(0.90, 0.86, 0.55))
	_add_body_label("HP %d/%d    MP %d/%d    AP %d/%d    RAD %d/100" % [
		int(GameState.hp), int(GameState.effective_max_hp()),
		int(GameState.mp), int(GameState.max_mp),
		int(GameState.ap), int(GameState.max_ap), int(GameState.rads)
	], 14, Color(0.86, 0.90, 0.84))

	_add_body_label("SPECIAL", 16, Color(1.0, 0.78, 0.25))
	var names := {
		"S": "Сила", "P": "Восприятие", "E": "Выносливость", "C": "Харизма",
		"I": "Интеллект", "A": "Ловкость", "L": "Удача"
	}
	var grid := UiKit.make_grid(2, 40, 4)
	for key in ["S", "P", "E", "C", "I", "A", "L"]:
		grid.add_child(UiKit.make_label("%s: %d" % [String(names[key]), int(GameState.special[key])],
			14, Color(0.86, 0.90, 0.82)))
	screen_body.add_child(grid)

	_add_body_label("Комплект: %s. Классовые навыки смотрите во вкладке «Навыки»." % GameState.sub_class,
		12, Color(0.70, 0.78, 0.68))

func _add_setting_slider(title: String, key: String, min_v: float, max_v: float, step: float) -> void:
	_add_body_label(title, 14, Color(0.82, 0.86, 0.78))
	var slider := UiKit.make_slider(min_v, max_v, step, float(ProfileManager.settings.get(key, 0.5)))
	slider.value_changed.connect(_on_screen_setting_changed.bind(key))
	screen_body.add_child(slider)

func _add_setting_check(title: String, key: String) -> void:
	var check := UiKit.make_check(title, bool(ProfileManager.settings.get(key, false)))
	check.toggled.connect(_on_screen_check.bind(key))
	screen_body.add_child(check)

func _on_screen_setting_changed(value: float, key: String) -> void:
	ProfileManager.set_setting(key, value)

func _on_screen_check(pressed: bool, key: String) -> void:
	ProfileManager.set_setting(key, pressed)

# ------------------------------------------------------------
# ВНЕШНОСТЬ (Change Appearance) — вызов редактора из CharacterCreate
# ------------------------------------------------------------
func _open_appearance() -> void:
	# Переходим в редактор персонажа (там уже есть AppearanceEditor)
	get_tree().paused = false
	screens_overlay.visible = false
	pause_overlay.visible = false
	get_tree().change_scene_to_file("res://scenes/ui/CharacterCreate.tscn")

# ------------------------------------------------------------
# ЭКРАН СПЕЦИАЛЬНЫХ НАВЫКОВ SPECIAL (ビルд перков Fo76)
# ------------------------------------------------------------
func _open_special_build() -> void:
	if special_build_screen != null and is_instance_valid(special_build_screen):
		special_build_screen.queue_free()
	special_build_screen = SpecialBuildScreenScn.instantiate() as Control
	special_build_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	special_build_screen.name = "SpecialBuildScreen"
	root.add_child(special_build_screen)
	var scr = special_build_screen.get_script()
	if scr and scr.has_method("set_equipped_perks"):
		scr.set_equipped_perks(GameState.equipped_perks)
	if scr and scr.has_method("build_saved"):
		scr.build_saved.connect(_on_special_build_saved)
	scr.on_done = _close_special_build.bind()
	pause_overlay.visible = false
	screens_overlay.visible = false
	get_tree().paused = true

func _close_special_build() -> void:
	if special_build_screen != null and is_instance_valid(special_build_screen):
		special_build_screen.queue_free()
	special_build_screen = null
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_special_build_saved(perk_ids: Array) -> void:
	GameState.equipped_perks = perk_ids.duplicate()
	GameState.save_game()
	_close_special_build()
	GameState.log_msg("Билд SPECIAL сохранён: %d перков." % perk_ids.size())

func _use_skill_slot(slot: int) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("_use_skill"):
		player._use_skill(slot)
	_clear_screen()
	_populate_skills()

func _travel_to(path: String) -> void:
	get_tree().paused = false
	GameState.save_game()
	get_tree().change_scene_to_file(path)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if screens_overlay.visible:
			_close_screen()
		elif pause_overlay.visible:
			_resume_game()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if screens_overlay.visible:
		return

	if special_build_screen != null and is_instance_valid(special_build_screen):
		if event.is_action_pressed("pause"):
			_close_special_build()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("open_map"):
		_open_screen("map")
	elif event.is_action_pressed("open_inventory"):
		_open_screen("inventory")
	elif event.is_action_pressed("open_skills"):
		_open_screen("skills")
	elif event.is_action_pressed("open_character"):
		_open_screen("character")
	elif event.is_action_pressed("open_quests"):
		_open_screen("quests")
	elif event.is_action_pressed("toggle_help"):
		controls_label.visible = not controls_label.visible
	elif event.is_action_pressed("quick_save"):
		GameState.save_game()
	elif event.is_action_pressed("quick_load"):
		if GameState.load_game():
			_refresh()
			_refresh_quest()

func _toggle_pause() -> void:
	var now_paused := not get_tree().paused
	get_tree().paused = now_paused
	screens_overlay.visible = false
	pause_overlay.visible = now_paused
	if not now_paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _resume_game() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	screens_overlay.visible = false
	current_screen = ""
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _save_from_menu() -> void:
	GameState.save_game()

func _load_from_menu() -> void:
	if GameState.load_game():
		_refresh()
		_refresh_quest()

func _return_to_menu() -> void:
	get_tree().paused = false
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")

func _quit_from_menu() -> void:
	get_tree().paused = false
	GameState.save_game()
	get_tree().quit()

func _build_fps() -> void:
	fps_label = UiKit.make_label("", 12, Color(0.55, 0.85, 0.55))
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.anchor_left = 1.0
	fps_label.anchor_right = 1.0
	fps_label.offset_left = -150.0
	fps_label.offset_right = -20.0
	fps_label.offset_top = 106.0
	fps_label.offset_bottom = 128.0
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fps_label)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.save_game()
