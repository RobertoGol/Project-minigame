extends CanvasLayer

const REG := preload("res://core/Registry.gd")
const PaperMapScript := preload("res://scenes/ui/PaperMap.gd")

## Мобильный HUD: статус, компас, квест, лог, виртуальный стик и кнопки.
##
## Правила производительности:
##  * HUD обновляется по сигналу stats_updated, а не каждый кадр;
##  * _process работает на частоте 10 Гц (только текст компаса/подсказки);
##  * все экраны собираются по требованию и удаляются при закрытии.

const UiKit := preload("res://core/UiKit.gd")
const ControlsScript := preload("res://core/MobileControls.gd")
const WB := preload("res://core/WorldBuilder.gd")
const WorkbenchScript := preload("res://scenes/props/Workbench.gd")
const BuildableScript := preload("res://scenes/props/Buildable.gd")
const QuestGiverScript := preload("res://scenes/props/QuestGiver.gd")

var root: Control
var controls: Control
var player: Node3D

var hp_bar: ProgressBar
var mp_bar: ProgressBar
var ap_bar: ProgressBar
var rad_bar: ProgressBar
var status_text: Label
var xp_text: Label
var quest_label: Label
var gps_label: Label
var location_label: Label
var prompt_label: Label
var log_label: Label
var vats_panel: PanelContainer
var vats_label: Label
var fps_label: Label
var crosshair: Control
var target_panel: PanelContainer
var target_name_label: Label
var target_status_label: Label
var target_hp_bar: ProgressBar
var target_hp_fill: StyleBoxFlat
var squad_panel: PanelContainer
var squad_header: Label
var squad_box: VBoxContainer
var squad_rows: Dictionary = {}

var modal: Control = null
var paper_map: Control = null
var pause_layer: Control = null
var log_lines: Array[String] = []
var _ui_tick: float = 0.0
var _screens_visible: bool = false
var _weapon_world_filter: String = "wasteland"
var _squad_ids: Array[String] = []

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	root = Control.new()
	root.name = "HudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_status_panel()
	_build_squad_hud()
	_build_top_right()
	_build_prompt()
	_build_log()
	_build_crosshair()
	_build_touch_controls()
	_build_top_buttons()
	_build_target_hud()
	_build_fps()
	_fit_to_viewport()
	get_viewport().size_changed.connect(_fit_to_viewport)

	GameState.stats_updated.connect(_refresh_status)
	GameState.message_logged.connect(_on_log)
	GameState.player_hit.connect(_flash_damage)
	GameState.quest_updated.connect(_refresh_quest)
	GameState.level_up.connect(func(_lvl: int) -> void: AudioDirector.play("levelup"))
	GameState.player_died.connect(_on_player_died)
	QuestManager.quest_updated.connect(_refresh_quest)
	ProfileManager.settings_changed.connect(_fit_to_viewport)

	_refresh_status()
	_refresh_quest()
	call_deferred("_bind_player")

func _fit_to_viewport() -> void:
	var vs := get_viewport().get_visible_rect().size
	if controls and vs.x > 10.0:
		controls.size = vs
		controls._layout()
	# Масштаб HUD: на маленьких экранах интерфейс можно увеличить,
	# на планшетах — уменьшить. Меняется в настройках без перезагрузки.
	var scale_value := clampf(float(ProfileManager.settings.get("hud_scale", 1.0)), 0.8, 1.4)
	if root and not is_equal_approx(root.scale.x, scale_value):
		root.scale = Vector2(scale_value, scale_value)
		root.pivot_offset = Vector2.ZERO

func _bind_player() -> void:
	player = REG.node3d(get_tree(), "player")
	if player:
		player.set("touch_move_vec", Vector2.ZERO)
		if player.has_signal("camera_mode_changed"):
			player.camera_mode_changed.connect(_on_camera_mode)

# ---------------------------------------------------------------- статус

func _build_status_panel() -> void:
	var panel := UiKit.make_panel(Color(0.04, 0.05, 0.04, 0.74))
	panel.name = "StatusPanel"
	panel.position = Vector2(16, 14)
	panel.custom_minimum_size = Vector2(430, 0)
	root.add_child(panel)
	var box := UiKit.make_vbox(5)
	panel.add_child(box)
	var title := UiKit.make_label("АКИБА · КРАЙ ЗЕМЛИ", 14, UiKit.BORDER_GOLD)
	box.add_child(title)
	hp_bar = _bar(box, "HP", Color(0.92, 0.28, 0.28))
	mp_bar = _bar(box, "MP", Color(0.25, 0.55, 0.92))
	ap_bar = _bar(box, "AP", Color(0.95, 0.85, 0.25))
	rad_bar = _bar(box, "RAD", Color(0.55, 0.9, 0.1))
	status_text = UiKit.make_label("", 12, Color(0.82, 0.88, 0.82))
	box.add_child(status_text)
	xp_text = UiKit.make_label("", 12, Color(1.0, 0.86, 0.45))
	box.add_child(xp_text)

func _bar(parent: Node, title: String, color: Color) -> ProgressBar:
	var row := UiKit.make_hbox(8)
	parent.add_child(row)
	var label := UiKit.make_label(title, 12, color)
	label.custom_minimum_size.x = 44
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(250, 16)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.04, 0.03, 0.85)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	var value_label := UiKit.make_label("0/0", 12, Color(0.9, 0.9, 0.9))
	value_label.custom_minimum_size.x = 80
	row.add_child(value_label)
	bar.set_meta("value_label", value_label)
	return bar

func _set_bar(bar: ProgressBar, value: float, max_value: float) -> void:
	# Округляем до целых: Label/ProgressBar не перерисовываются на дробях.
	var rounded := roundf(value)
	bar.max_value = maxf(1.0, roundf(max_value))
	if is_equal_approx(bar.value, rounded):
		return
	bar.value = clampf(rounded, 0.0, bar.max_value)
	var l: Label = bar.get_meta("value_label")
	if l:
		l.text = "%d/%d" % [int(value), int(max_value)]

func _refresh_status() -> void:
	if hp_bar == null:
		return
	_set_bar(hp_bar, GameState.hp, GameState.effective_max_hp())
	_set_bar(mp_bar, GameState.mp, GameState.max_mp)
	_set_bar(ap_bar, GameState.ap, GameState.max_ap)
	_set_bar(rad_bar, GameState.rads, maxf(1.0, GameState.max_hp - 10.0))
	status_text.text = "ЕДА %d%%  ВОДА %d%%  ХЛАМ %d  КРЫШКИ %d" % [
		int(GameState.hunger), int(GameState.thirst),
		int(GameState.inventory.get("scrap", 0)), GameState.gold]
	xp_text.text = "%s  УР.%d  XP %d/%d  %s" % [
		GameState.player_name, GameState.level, GameState.xp, GameState.xp_to_next,
		GameState.profession]

func _make_hud_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(2)
	return style

func _build_squad_hud() -> void:
	squad_panel = UiKit.make_panel(Color(0.04, 0.05, 0.04, 0.78))
	squad_panel.name = "SquadHud2D"
	squad_panel.position = Vector2(16.0, 182.0)
	squad_panel.custom_minimum_size = Vector2(252.0, 0.0)
	squad_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(squad_panel)
	squad_box = UiKit.make_vbox(4)
	squad_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	squad_panel.add_child(squad_box)
	squad_header = UiKit.make_label("ОТРЯД", 11, UiKit.BORDER_GOLD)
	squad_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	squad_box.add_child(squad_header)
	_update_squad_hud()

func _update_squad_hud() -> void:
	if squad_box == null:
		return
	var entries: Array[Dictionary] = []
	var companion := REG.node(get_tree(), "companion")
	if companion != null and is_instance_valid(companion):
		entries.append({"id": "scribe", "node": companion, "name": "Писец"})
	for member in get_tree().get_nodes_in_group("ally"):
		if not is_instance_valid(member):
			continue
		var member_id := String(member.get("ally_id"))
		var member_name := String(member.call("_short_name")) \
			if member.has_method("_short_name") else member_id
		entries.append({"id": member_id, "node": member, "name": member_name})
	var ids: Array[String] = []
	for entry in entries:
		ids.append(String(entry["id"]))
	if ids != _squad_ids:
		for child in squad_box.get_children():
			if child != squad_header:
				child.queue_free()
		squad_rows.clear()
		_squad_ids = ids
		for entry in entries:
			var member_id := String(entry["id"])
			var row := UiKit.make_vbox(2)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			squad_box.add_child(row)
			var title := UiKit.make_label("", 10, UiKit.TEXT_MAIN)
			title.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(title)
			var ability := UiKit.make_label("", 9, UiKit.TEXT_DIM)
			ability.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ability)
			var cooldown_bar := ProgressBar.new()
			cooldown_bar.custom_minimum_size = Vector2(220.0, 3.0)
			cooldown_bar.max_value = 100.0
			cooldown_bar.show_percentage = false
			cooldown_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cooldown_bar.add_theme_stylebox_override("fill", _make_hud_bar_style(
				Color(0.95, 0.72, 0.38, 1.0)))
			cooldown_bar.add_theme_stylebox_override("background", _make_hud_bar_style(
				Color(0.08, 0.09, 0.08, 1.0)))
			row.add_child(cooldown_bar)
			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(220.0, 9.0)
			bar.max_value = 100.0
			bar.show_percentage = false
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(0.35, 0.82, 0.42)
			fill.set_corner_radius_all(3)
			var empty := StyleBoxFlat.new()
			empty.bg_color = Color(0.08, 0.09, 0.08)
			empty.set_corner_radius_all(3)
			bar.add_theme_stylebox_override("fill", fill)
			bar.add_theme_stylebox_override("background", empty)
			row.add_child(bar)
			squad_rows[member_id] = {
				"label": title, "ability": ability, "cooldown": cooldown_bar,
				"bar": bar, "fill": fill,
			}
	squad_panel.visible = not entries.is_empty()
	squad_header.text = "ОТРЯД · %d" % entries.size()
	var order_names := {"follow": "СЛЕДУЕТ", "hold": "ДЕРЖИТ ПОЗИЦИЮ",
		"passive": "ПАССИВНО"}
	for entry in entries:
		var member_id := String(entry["id"])
		var member: Node = entry["node"]
		var down := bool(member.get("down"))
		var riding := GameState.active_vehicle != null \
			and is_instance_valid(GameState.active_vehicle) and not bool(member.get("visible"))
		var hp := float(member.get("hp"))
		var max_hp := maxf(1.0, float(member.get("max_hp")))
		var order := GuildManager._squad_order(member_id)
		var row: Dictionary = squad_rows[member_id]
		var title: Label = row["label"]
		var ability: Label = row["ability"]
		var cooldown_bar: ProgressBar = row["cooldown"]
		var bar: ProgressBar = row["bar"]
		var fill: StyleBoxFlat = row["fill"]
		var member_status := "ПАЛ · НУЖЕН СТИМПАК" if down else (
			"В ТРАНСПОРТЕ · %d/%d HP" % [int(hp), int(max_hp)] if riding else
			"%d/%d HP · %s" % [int(hp), int(max_hp), String(order_names.get(order, "СЛЕДУЕТ"))])
		title.text = "%s · %s" % [String(entry["name"]), member_status]
		title.modulate = UiKit.TEXT_RED if down else UiKit.TEXT_MAIN
		var ability_status := String(member.call("squad_status_text")) \
			if member.has_method("squad_status_text") else ""
		ability.text = ability_status
		ability.visible = not down and not riding
		if down:
			ability.modulate = UiKit.TEXT_RED
		elif ability_status.contains("ПАССИВНЫЙ"):
			ability.modulate = UiKit.TEXT_BLUE
		elif ability_status.ends_with("ГОТОВО"):
			ability.modulate = UiKit.TEXT_GREEN
		else:
			ability.modulate = Color(0.95, 0.72, 0.38, 1.0)
		var cooldown_ratio := float(member.call("squad_ability_cooldown_ratio")) \
			if member.has_method("squad_ability_cooldown_ratio") else 0.0
		cooldown_bar.value = 100.0 * (1.0 - clampf(cooldown_ratio, 0.0, 1.0))
		cooldown_bar.visible = ability.visible and not ability_status.contains("ПАССИВНЫЙ")
		var cooldown_fill := cooldown_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if cooldown_fill:
			cooldown_fill.bg_color = UiKit.TEXT_GREEN if cooldown_ratio <= 0.0 \
				else Color(0.95, 0.72, 0.38, 1.0)
		bar.value = 0.0 if down else 100.0 * clampf(hp / max_hp, 0.0, 1.0)
		fill.bg_color = Color(0.85, 0.25, 0.22) if down else (
			Color(0.88, 0.64, 0.22) if hp / max_hp < 0.35 else Color(0.35, 0.82, 0.42))

# ---------------------------------------------------------------- верх справа

func _build_top_right() -> void:
	var panel := UiKit.make_panel(Color(0.04, 0.05, 0.04, 0.74))
	panel.name = "QuestPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -420.0
	panel.offset_right = -16.0
	panel.offset_top = 14.0
	root.add_child(panel)
	var box := UiKit.make_vbox(4)
	panel.add_child(box)
	gps_label = UiKit.make_label("", 12, Color(0.55, 0.85, 0.95))
	box.add_child(gps_label)
	location_label = UiKit.make_label("", 13, Color(0.82, 0.76, 0.54))
	box.add_child(location_label)
	box.add_child(UiKit.make_label("ЗАДАНИЕ", 12, UiKit.BORDER_GOLD))
	quest_label = UiKit.make_wrapped("", 13, Color(0.92, 0.95, 0.92))
	quest_label.custom_minimum_size.x = 360
	box.add_child(quest_label)

func _build_prompt() -> void:
	prompt_label = UiKit.make_label("[ДЕЙСТВИЕ] Взаимодействовать", 16, Color(1.0, 0.92, 0.55))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.anchor_left = 0.5
	prompt_label.anchor_right = 0.5
	prompt_label.anchor_top = 1.0
	prompt_label.anchor_bottom = 1.0
	prompt_label.offset_left = -240.0
	prompt_label.offset_right = 240.0
	prompt_label.offset_top = -196.0
	prompt_label.offset_bottom = -166.0
	prompt_label.add_theme_constant_override("outline_size", 4)
	prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	prompt_label.visible = false
	root.add_child(prompt_label)

	# V.A.T.S. панель
	vats_panel = UiKit.make_panel(Color(0.05, 0.10, 0.05, 0.92))
	vats_panel.anchor_left = 0.5
	vats_panel.anchor_right = 0.5
	vats_panel.anchor_top = 0.5
	vats_panel.anchor_bottom = 0.5
	vats_panel.offset_left = -260.0
	vats_panel.offset_right = 260.0
	vats_panel.offset_top = 120.0
	vats_panel.offset_bottom = 200.0
	vats_panel.visible = false
	root.add_child(vats_panel)
	vats_label = UiKit.make_label("", 15, Color(0.6, 1.0, 0.6))
	vats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vats_panel.add_child(vats_label)

func _build_log() -> void:
	log_label = UiKit.make_wrapped("", 13, Color(0.85, 0.95, 0.85))
	log_label.anchor_top = 1.0
	log_label.anchor_bottom = 1.0
	log_label.offset_left = 16.0
	log_label.offset_right = 660.0
	log_label.offset_top = -150.0
	log_label.offset_bottom = -22.0
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	root.add_child(log_label)

func _build_crosshair() -> void:
	crosshair = Control.new()
	crosshair.anchor_left = 0.5
	crosshair.anchor_right = 0.5
	crosshair.anchor_top = 0.5
	crosshair.anchor_bottom = 0.5
	crosshair.offset_left = -14.0
	crosshair.offset_right = 14.0
	crosshair.offset_top = -14.0
	crosshair.offset_bottom = 14.0
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(func() -> void:
		crosshair.draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.85, 0.4, 0.6))
		crosshair.draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 20, Color(1.0, 0.85, 0.4, 0.35), 1.5, true))
	root.add_child(crosshair)

func _build_target_hud() -> void:
	target_panel = UiKit.make_panel(Color(0.04, 0.05, 0.04, 0.86))
	target_panel.name = "TargetHud2D"
	target_panel.anchor_left = 0.5
	target_panel.anchor_right = 0.5
	target_panel.offset_left = -170.0
	target_panel.offset_right = 170.0
	target_panel.offset_top = 110.0
	target_panel.offset_bottom = 184.0
	target_panel.custom_minimum_size = Vector2(340.0, 0.0)
	target_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_panel.visible = false
	root.add_child(target_panel)
	var box := UiKit.make_vbox(3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_panel.add_child(box)
	target_name_label = UiKit.make_label("", 13, UiKit.BORDER_GOLD)
	target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(target_name_label)
	target_hp_bar = ProgressBar.new()
	target_hp_bar.custom_minimum_size = Vector2(300.0, 12.0)
	target_hp_bar.max_value = 100.0
	target_hp_bar.show_percentage = false
	target_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_hp_fill = StyleBoxFlat.new()
	target_hp_fill.bg_color = Color(0.85, 0.25, 0.22)
	target_hp_fill.set_corner_radius_all(4)
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color(0.08, 0.09, 0.08)
	empty.set_corner_radius_all(4)
	target_hp_bar.add_theme_stylebox_override("fill", target_hp_fill)
	target_hp_bar.add_theme_stylebox_override("background", empty)
	box.add_child(target_hp_bar)
	target_status_label = UiKit.make_label("", 10, UiKit.TEXT_MAIN)
	target_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(target_status_label)

func _update_target_hud() -> void:
	if target_panel == null or player == null or not is_instance_valid(player) \
			or _screens_visible or get_tree().paused or VatsManager.is_active \
			or not player.has_method("_find_target"):
		if target_panel:
			target_panel.visible = false
		return
	var target := player.call("_find_target") as Node3D
	if target == null or not is_instance_valid(target) or not target.is_in_group("enemies"):
		target_panel.visible = false
		return
	var max_hp := maxf(1.0, float(target.get("max_hp")))
	var hp := clampf(float(target.get("hp")), 0.0, max_hp)
	var enemy_id := String(target.get("enemy_id"))
	var names := {"scorched": "Опалённый", "hound": "Дикий гончий",
		"supermutant": "Супермутант", "behemoth": "Бегемот",
		"golem": "Голем", "griffin": "Грифон", "assassin": "Убийца"}
	var boss := bool(target.get("is_boss"))
	var distance := int(roundf(player.global_position.distance_to(target.global_position)))
	var taunt_status := " · ОТВЛЕЧЁН ТАНКОМ" \
		if float(target.get("_taunt_time")) > 0.0 else ""
	target_name_label.text = ("БОСС · " if boss else "ЦЕЛЬ · ") + \
		String(names.get(enemy_id, enemy_id.to_upper()))
	target_status_label.text = "HP %d / %d  ·  %d м%s" % [int(hp), int(max_hp), distance,
		taunt_status]
	target_hp_bar.value = 100.0 * hp / max_hp
	target_hp_fill.bg_color = Color(0.95, 0.68, 0.25) if boss else (
		Color(0.85, 0.25, 0.22) if hp / max_hp < 0.3 else Color(0.78, 0.38, 0.25))
	target_panel.visible = true

func _build_fps() -> void:
	fps_label = UiKit.make_label("", 11, Color(0.55, 0.85, 0.55))
	fps_label.anchor_left = 1.0
	fps_label.anchor_right = 1.0
	fps_label.offset_left = -120.0
	fps_label.offset_right = -16.0
	fps_label.offset_top = 132.0
	fps_label.visible = false
	root.add_child(fps_label)

# ---------------------------------------------------------------- сенсор

func _build_touch_controls() -> void:
	controls = ControlsScript.new()
	root.add_child(controls)
	controls.move_changed.connect(_on_move_changed)
	controls.look_dragged.connect(_on_look_dragged)
	_build_action_buttons()

func _build_action_buttons() -> void:
	var right := UiKit.make_vbox(10)
	right.name = "ActionColumn"
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_top = 1.0
	right.anchor_bottom = 1.0
	right.offset_left = -250.0
	right.offset_right = -24.0
	right.offset_bottom = -26.0
	right.offset_top = -320.0
	right.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(right)

	var row_main := UiKit.make_hbox(10)
	row_main.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(row_main)
	var fire := UiKit.make_round_button("ОГОНЬ", 104.0)
	fire.pressed.connect(_on_fire)
	row_main.add_child(fire)
	var col_small := UiKit.make_vbox(10)
	col_small.alignment = BoxContainer.ALIGNMENT_CENTER
	row_main.add_child(col_small)
	var vats := UiKit.make_round_button("V.A.T.S.", 82.0)
	vats.pressed.connect(_on_vats)
	col_small.add_child(vats)
	var jump := UiKit.make_round_button("ПРЫЖОК", 82.0)
	jump.pressed.connect(_on_jump)
	col_small.add_child(jump)

	var row_bottom := UiKit.make_hbox(10)
	row_bottom.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(row_bottom)
	var interact := UiKit.make_button("ДЕЙСТВИЕ", Vector2(150, 70))
	interact.add_theme_font_size_override("font_size", UiKit.fs(15))
	interact.pressed.connect(_on_interact)
	row_bottom.add_child(interact)
	var cam := UiKit.make_button("1/3 ЛИЦО", Vector2(120, 70))
	cam.add_theme_font_size_override("font_size", UiKit.fs(14))
	cam.pressed.connect(_on_camera)
	row_bottom.add_child(cam)
	var crouch := UiKit.make_button("СКРЫТ.", Vector2(110, 70))
	crouch.add_theme_font_size_override("font_size", UiKit.fs(14))
	crouch.pressed.connect(_on_crouch)
	row_bottom.add_child(crouch)

func _build_top_buttons() -> void:
	# Два ряда по 5 кнопок: на телефоне в landscape 9 кнопок в ряд не влезают.
	var column := UiKit.make_vbox(6)
	column.name = "TopBar"
	column.anchor_left = 0.5
	column.anchor_right = 0.5
	column.offset_left = -420.0
	column.offset_right = 420.0
	column.offset_top = 8.0
	root.add_child(column)
	var rows := [
		[
			["ПАУЗА", _toggle_pause],
			["КАРТА В РУКАХ", func() -> void: open_screen("map")],
			["ЗАДАНИЯ", func() -> void: open_screen("quests")],
			["СТРОЙКА", func() -> void: open_screen("build")],
			["ПЕРКИ", func() -> void: open_screen("perks")],
			["ГИЛЬДИЯ", func() -> void: open_screen("guild")],
			["НАПАРНИК", func() -> void: open_screen("companion")],
		],
		[
			["ПЕРСОНАЖ", func() -> void: open_screen("character")],
			["НАВЫКИ", func() -> void: open_screen("skills")],
			["КОДЕКС", func() -> void: open_screen("codex")],
			["ФРАКЦИИ", func() -> void: open_screen("factions")],
			["ПРОФЕССИЯ", func() -> void: open_screen("professions")],
			["ТОРГОВЕЦ", func() -> void: open_screen("trader")],
		],
	]
	for row_items in rows:
		var row := UiKit.make_hbox(6)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(row)
		for item in row_items:
			var b := UiKit.make_button(String(item[0]), Vector2(160, 42))
			b.add_theme_font_size_override("font_size", UiKit.fs(12))
			b.pressed.connect(item[1])
			row.add_child(b)

# ---------------------------------------------------------------- ввод с HUD

func _on_move_changed(vec: Vector2) -> void:
	if player == null:
		return
	player.set("touch_move_vec", vec)
	player.set("touch_sprint", controls.sprinting)

func _on_look_dragged(delta: Vector2) -> void:
	if player and player.has_method("rotate_look"):
		player.rotate_look(delta)

func _on_fire() -> void:
	if player and player.has_method("attack"):
		player.attack()

func _on_vats() -> void:
	if VatsManager.is_active:
		# Второе нажатие переключает часть тела, на «ногах» — выключает V.A.T.S.
		if VatsManager.selected_part != "legs":
			VatsManager.cycle_part()
		else:
			VatsManager.toggle_vats(null)
		return
	var target: Node3D = null
	if player and player.has_method("_find_target"):
		target = player._find_target()
	VatsManager.toggle_vats(target)
	if VatsManager.is_active:
		AudioDirector.play("ui")

func _on_jump() -> void:
	if player and player.has_method("_try_jump"):
		player._try_jump()

func _on_interact() -> void:
	if player and player.has_method("handle_interact"):
		player.handle_interact()

func _on_camera() -> void:
	if player and player.has_method("toggle_camera"):
		player.toggle_camera()

func _on_crouch() -> void:
	GameState.set_crouch(not GameState.is_crouching)
	if player and player.has_method("_set_crouch"):
		player._set_crouch(GameState.is_crouching)

func _on_camera_mode(first_person: bool) -> void:
	if crosshair:
		crosshair.modulate.a = 1.0 if first_person else 0.55

# ---------------------------------------------------------------- лог/подсказки

func _on_log(text: String) -> void:
	log_lines.append(text)
	while log_lines.size() > 4:
		log_lines.pop_front()
	log_label.text = "\n".join(PackedStringArray(log_lines))

func _on_player_died() -> void:
	AudioDirector.play("hurt")
	_on_log("Возрождение у лагеря...")

func _flash_damage() -> void:
	if bool(ProfileManager.settings.get("vibration", true)) and OS.has_feature("mobile"):
		Input.vibrate_handheld(90)
	var flash := ColorRect.new()
	flash.color = Color(0.7, 0.0, 0.0, 0.30)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	var tween := create_tween()
	tween.tween_property(flash, "color:a", 0.0, 0.35)
	tween.tween_callback(flash.queue_free)

func _refresh_quest() -> void:
	if quest_label == null:
		return
	var text := QuestManager.tracker_text()
	for raw_id in QuestGiverScript.NPCS:
		var npc_id := String(raw_id)
		var data: Dictionary = QuestGiverScript.NPCS[raw_id]
		var state := QuestManager._npc_quest_state(npc_id)
		if not bool(state.get("accepted", false)) or bool(state.get("claimed", false)):
			continue
		var amount := int(data["amount"])
		var progress := QuestManager._npc_quest_progress(npc_id, String(data["kind"]),
			amount, String(data.get("item", "")))
		var status := "ГОТОВО К СДАЧЕ" if progress >= amount else "%d / %d" % [progress, amount]
		text += "\n\nПОРУЧЕНИЕ · %s\n%s · %s" % [String(data["name"]),
			String(data["goal"]), status]
		break
	quest_label.text = text


func _process(delta: float) -> void:
	_ui_tick += delta
	if _ui_tick < 0.1:
		return
	_ui_tick = 0.0
	if fps_label:
		fps_label.visible = bool(ProfileManager.settings.get("show_fps", false))
		if fps_label.visible:
			fps_label.text = "%d FPS · шаг %d" % [Engine.get_frames_per_second(), PerfDirector.quality_step]
	_update_gps()
	_update_prompt()
	_update_vats()
	_update_squad_hud()
	_update_target_hud()
	_update_crosshair_visibility()
	_check_progress_notice()
	_check_carry()

static func compass_bearing_from_north(direction: Vector2) -> float:
	if direction.length_squared() < 0.000001:
		return 0.0
	return fposmod(rad_to_deg(atan2(direction.x, -direction.y)), 360.0)

static func compass_index_for_world_direction(direction: Vector2) -> int:
	return int(round(compass_bearing_from_north(direction) / 45.0)) % 8

func _update_gps() -> void:
	if player == null or not is_instance_valid(player):
		return
	var heading := Vector2(0.0, -1.0)
	var pivot := player.get("pivot") as Node3D
	if pivot:
		var forward := -pivot.global_transform.basis.z
		heading = Vector2(forward.x, forward.z)
	var yaw := compass_bearing_from_north(heading)
	var dirs := ["С", "СВ", "В", "ЮВ", "Ю", "ЮЗ", "З", "СЗ"]
	var idx := compass_index_for_world_direction(heading)
	var night := ""
	var director := REG.node(get_tree(), "camp_defense")
	if director and director.has_method("is_night") and director.is_night():
		night = "  • НОЧЬ"
	# Мини-карты нет: только строка-компас, как в F76 (карта — лист в руках).
	# Строку пересобираем, только если изменилось хоть одно поле — иначе
	# Label перерисовывался бы 10 раз в секунду на одном и том же тексте.
	var text := "КОМПАС %s (%d°)  •  %d,%d м%s  •  гильдия ур.%d  •  M — карта" % [
		dirs[idx], int(yaw), int(player.global_position.x), int(player.global_position.z),
		night, GuildManager.level]
	if location_label:
		var area_text := "РАЙОН: " + String(director.location_title()) \
			if director and director.has_method("location_title") else ""
		if location_label.text != area_text:
			location_label.text = area_text
	var quest := QuestManager.current_quest()
	var waypoint := QuestManager.current_waypoint()
	if not waypoint.is_empty():
		var target: Vector2 = waypoint["position"]
		var delta := target - Vector2(player.global_position.x, player.global_position.z)
		var distance := int(roundf(delta.length()))
		var quest_dir: String = String(dirs[compass_index_for_world_direction(delta)])
		text += "  •  ЦЕЛЬ %s %d м · %s" % [
			quest_dir, distance, String(waypoint["title"])]
	elif not quest.is_empty() and String(quest.get("zone", "")) != "":
		text += "  •  ЦЕЛЬ: %s" % QuestManager.zone_title(String(quest["zone"]))
	if text != gps_label.text:
		gps_label.text = text

## Подсказка [ДЕЙСТВИЕ]. Метка обновляется (и пересчитывается строка) только
## когда цель или её состояние реально изменились — иначе Label не трогаем,
## чтобы не дёргать перерисовку Control 10 раз в секунду.
var _prompt_target: Node = null
var _prompt_text: String = ""

func _update_prompt() -> void:
	if player == null or not is_instance_valid(player):
		return
	var target = player.get("interact_target")
	if GameState.active_vehicle != null:
		_set_prompt("[ДЕЙСТВИЕ] Выйти из транспорта", null)
		return
	if target and is_instance_valid(target):
		var dist: float = player.global_position.distance_to(target.global_position)
		if dist <= 3.6:
			_set_prompt("[ДЕЙСТВИЕ] " + _interact_label(target), target)
			prompt_label.visible = true
			return
	_set_prompt("", null)

func _set_prompt(text: String, target: Variant) -> void:
	if text == _prompt_text and target == _prompt_target:
		return
	_prompt_text = text
	_prompt_target = target
	prompt_label.text = text
	prompt_label.visible = text != ""

func _interact_label(node: Node) -> String:
	var label := "Взаимодействовать"
	if node.is_in_group("quest_giver"):
		label = _quest_giver_prompt(node)
	elif node.is_in_group("ally") or node.is_in_group("companion"):
		if bool(node.get("down")):
			label = "Поднять союзника · 1 стимпак"
		else:
			var member_name := "Писец"
			if node.has_method("_short_name"):
				member_name = String(node.call("_short_name"))
			label = "Поговорить · " + member_name
	else:
		var script = node.get_script()
		var path := String(script.resource_path) if script else ""
		if path.ends_with("Workbench.gd"):
			label = "Верстак — крафт"
		elif path.ends_with("LootItem.gd"):
			label = "Подобрать лут"
		elif path.ends_with("CampCore.gd"):
			label = "Запустить оборону C.A.M.P."
		elif path.ends_with("CampRestSpot.gd"):
			label = "Отдохнуть у костра"
		elif path.ends_with("VehicleBase.gd") or path.ends_with("Heli.gd"):
			label = "Сесть в «%s»" % String(node.get("vehicle_name"))
	return label

func _quest_giver_prompt(node: Node) -> String:
	var prompt := "Поговорить с жителем"
	var npc_id := String(node.get("npc_id"))
	var data: Dictionary = QuestGiverScript.NPCS.get(npc_id, {})
	if not data.is_empty():
		var state := QuestManager._npc_quest_state(npc_id)
		if bool(state.get("claimed", false)):
			prompt = "Поговорить · %s" % String(data["name"])
		elif not bool(state.get("accepted", false)):
			prompt = "Взять поручение · %s" % String(data["name"])
		else:
			var amount := int(data["amount"])
			var progress := QuestManager._npc_quest_progress(npc_id, String(data["kind"]),
				amount, String(data.get("item", "")))
			if progress >= amount:
				prompt = "Сдать поручение · %s" % String(data["name"])
			else:
				prompt = "Поручение %d/%d · %s" % [progress, amount, String(data["name"])]
	return prompt

func _update_vats() -> void:
	var active := VatsManager.is_active and is_instance_valid(VatsManager.selected_target)
	vats_panel.visible = active
	if not active:
		return
	var dist := 5.0
	if player:
		dist = player.global_position.distance_to(VatsManager.selected_target.global_position)
	var chance := VatsManager.calculate_hit_chance(dist, VatsManager.selected_part)
	vats_label.text = "V.A.T.S.  •  %s  •  ШАНС %d%%\nОГОНЬ — выстрел  •  повторное нажатие — смена части" % [
		String(VatsManager.selected_part).to_upper(), chance]

func _update_crosshair_visibility() -> void:
	if crosshair:
		crosshair.visible = not _screens_visible and not get_tree().paused

# ---------------------------------------------------------------- клавиатура

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if modal:
			close_modal()
		elif paper_map:
			# Esc на карте — сложить лист.
			close_paper_map()
		elif pause_layer:
			_resume()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if modal or paper_map:
		return
	if event.is_action_pressed("open_map"):
		open_screen("map")
	elif event.is_action_pressed("open_inventory"):
		open_screen("inventory")
	elif event.is_action_pressed("open_skills"):
		open_screen("skills")
	elif event.is_action_pressed("open_character"):
		open_screen("character")
	elif event.is_action_pressed("open_weapons"):
		open_screen("weapons")
	elif event.is_action_pressed("open_progress"):
		open_screen("progress")
	elif event.is_action_pressed("open_quests"):
		open_screen("quests")
	elif event.is_action_pressed("build_menu"):
		open_screen("build")
	elif event.is_action_pressed("companion_menu"):
		open_screen("companion")
	elif event.is_action_pressed("quick_save"):
		SaveManager.save_to_slot(0)
	elif event.is_action_pressed("quick_load"):
		SaveManager.load_from_slot(0)

# ---------------------------------------------------------------- модальные окна

func _open_modal(title: String) -> VBoxContainer:
	if modal:
		close_modal()
	if paper_map:
		close_paper_map()
	get_tree().paused = true
	_screens_visible = true
	modal = ColorRect.new()
	UiKit.style_overlay(modal)
	root.add_child(modal)
	var panel := UiKit.make_panel(Color(0.035, 0.045, 0.035, 0.99))
	panel.anchor_left = 0.03
	panel.anchor_right = 0.97
	panel.anchor_top = 0.05
	panel.anchor_bottom = 0.95
	modal.add_child(panel)
	var margin := UiKit.make_margin(18, 18, 14, 14)
	panel.add_child(margin)
	var outer := UiKit.make_vbox(8)
	margin.add_child(outer)
	var header := UiKit.make_hbox(10)
	outer.add_child(header)
	var title_label := UiKit.make_label(title, 22, UiKit.BORDER_GOLD)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close := UiKit.make_button("ЗАКРЫТЬ", Vector2(150, 48))
	close.pressed.connect(close_modal)
	header.add_child(close)
	outer.add_child(UiKit.make_separator())
	var scroll := UiKit.make_scroll()
	outer.add_child(scroll)
	var body := UiKit.make_vbox(8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	return body

func close_modal() -> void:
	if modal:
		modal.queue_free()
		modal = null
	_screens_visible = false
	get_tree().paused = false

func open_screen(screen_id: String) -> void:
	if pause_layer:
		_resume()
	# Карта — отдельный физический предмет: перед другим экраном её складывают.
	if paper_map and screen_id != "map":
		close_paper_map()
	match screen_id:
		"map": _screen_map()
		"inventory": _screen_inventory()
		"character": _screen_character()
		"skills": _screen_skills()
		"codex": _screen_codex()
		"factions": _screen_factions()
		"professions": _screen_professions()
		"settings": _screen_settings()
		"craft": open_craft(null)
		"save": _screen_save()
		"quests": _screen_quests()
		"perks": _screen_perks()
		"trader": _screen_trader()
		"stats": _screen_stats()
		"dailies": _screen_dailies()
		"guild": _screen_guild()
		"chronicle": _screen_chronicle()
		"weapons": _screen_weapons()
		"progress": _screen_progress()
		"rep_help": _screen_reputation_help()
		"build": open_build()
		"companion": _screen_companion()

## Карта — физический лист бумаги в руках (как в Fallout 76), не экран Pip-Boy.
## Открывается на весь экран, без зелёной рамки терминала.
func _screen_map() -> void:
	_open_paper_map()

func _open_paper_map() -> void:
	if paper_map:
		return
	get_tree().paused = true
	_screens_visible = true
	paper_map = Control.new()
	paper_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper_map.mouse_filter = Control.MOUSE_FILTER_STOP
	# Тусклый фон «вокруг рук», чтобы лист читался как предмет, а не UI.
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.04, 0.04, 0.03, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper_map.add_child(backdrop)
	var map := PaperMapScript.new()
	map.name = "PaperMap"
	map.anchor_left = 0.03
	map.anchor_right = 0.97
	map.anchor_top = 0.04
	map.anchor_bottom = 0.90
	paper_map.add_child(map)
	# Шесть действий не помещаются в одну строку на телефоне — сетка 3×2.
	var bar_host := CenterContainer.new()
	bar_host.anchor_left = 0.03
	bar_host.anchor_right = 0.97
	bar_host.anchor_top = 0.905
	bar_host.anchor_bottom = 0.98
	bar_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper_map.add_child(bar_host)
	# Центрируем блок: сверху сетка кнопок, под ней подпись-подсказка.
	var bar_col := VBoxContainer.new()
	bar_col.add_theme_constant_override("separation", 4)
	bar_col.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_host.add_child(bar_col)
	var bar := UiKit.make_grid(4, 8, 6)
	bar_col.add_child(bar)
	var map_quest := QuestManager.current_quest()
	var map_quest_zone := String(map_quest.get("zone", ""))
	var map_director := get_tree().get_first_node_in_group("camp_defense")
	var destination_differs := map_director == null \
		or String(map_director.get("profile")) != map_quest_zone
	var ruins_label := "К ЦЕЛИ: РУИНЫ" if map_quest_zone == "ruins" \
		and destination_differs else (
			"РАЗВЕДАТЬ РУИНЫ" if not GameState.visited_locations.has("ruins") else "ИДТИ В РУИНЫ")
	var vault_label := "К ЦЕЛИ: УБЕЖИЩЕ 76" if map_quest_zone == "vault_start" \
		and destination_differs else (
			"РАЗВЕДАТЬ УБЕЖИЩЕ" if not GameState.visited_locations.has("vault_start") else "УБЕЖИЩЕ 76")
	var camp_label := "К ЦЕЛИ: ЛАГЕРЬ" if map_quest_zone == "camp" \
		and destination_differs else (
			"РАЗВЕДАТЬ ЛАГЕРЬ" if not GameState.visited_locations.has("camp") else "В ЛАГЕРЬ")
	var camp := UiKit.make_button("СЛОЖИТЬ КАРТУ", Vector2(168, 46))
	camp.pressed.connect(close_paper_map)
	bar.add_child(camp)
	var ruins := UiKit.make_button(ruins_label, Vector2(168, 46))
	ruins.pressed.connect(func() -> void:
		close_paper_map()
		_travel("res://scenes/world/Ruins.tscn"))
	bar.add_child(ruins)
	var gate_label := "К ЦЕЛИ: ВРАТА" if map_quest_zone == "gate" \
		and destination_differs else (
			"РАЗВЕДАТЬ ВРАТА" if not GameState.visited_locations.has("gate") else "К ВРАТАМ")
	var gate := UiKit.make_button(gate_label, Vector2(168, 46))
	gate.pressed.connect(func() -> void:
		close_paper_map()
		_travel("res://scenes/world/Gate.tscn"))
	bar.add_child(gate)
	var overlook_label := "К ЦЕЛИ: ОБЗОР" if map_quest_zone == "overlook" \
		and destination_differs else (
			"РАЗВЕДАТЬ ОБЗОР" if not GameState.visited_locations.has("overlook") else "НА ОБЗОР")
	var overlook := UiKit.make_button(overlook_label, Vector2(168, 46))
	overlook.pressed.connect(func() -> void:
		close_paper_map()
		_travel("res://scenes/world/Overlook.tscn"))
	bar.add_child(overlook)
	var park_label := "К ЦЕЛИ: ПАРК" if map_quest_zone == "park" \
		and destination_differs else (
			"РАЗВЕДАТЬ ПАРК" if not GameState.visited_locations.has("park") else "К ПАРКУ")
	var park := UiKit.make_button(park_label, Vector2(168, 46))
	park.pressed.connect(func() -> void:
		close_paper_map()
		_travel("res://scenes/world/Park.tscn"))
	bar.add_child(park)
	var road_label := "К ЦЕЛИ: ТРАССА" if map_quest_zone == "road" \
		and destination_differs else (
			"РАЗВЕДАТЬ ТРАССУ" if not GameState.visited_locations.has("road") else "НА ТРАССУ")
	var road := UiKit.make_button(road_label, Vector2(168, 46))
	road.pressed.connect(func() -> void:
		close_paper_map()
		_travel("res://scenes/world/Road.tscn"))
	bar.add_child(road)
	var vault_start := UiKit.make_button(vault_label, Vector2(168, 46))
	vault_start.pressed.connect(func() -> void:
		close_paper_map()
		_travel("res://scenes/world/Vault76Start.tscn"))
	bar.add_child(vault_start)
	var back := UiKit.make_button(camp_label, Vector2(168, 46))
	back.pressed.connect(func() -> void:
		close_paper_map()
		_travel("res://scenes/world/Camp.tscn"))
	bar.add_child(back)
	var location_ids := ["camp", "ruins", "gate", "overlook", "park", "road", "vault_start"]
	var discovered_count := 0
	for location_id in location_ids:
		if GameState.visited_locations.has(location_id):
			discovered_count += 1
	var map_hint := "ОТКРЫТО РЕГИОНОВ: %d/%d  •  лист сложен вдвое — пометки карандашом уже ваши" % [
		discovered_count, location_ids.size()]
	var hint := UiKit.make_label(map_hint, 12, UiKit.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar_col.add_child(hint)
	root.add_child(paper_map)
	_toggle_player_map(true)

func _toggle_player_map(state: bool) -> void:
	var p := player
	if p == null:
		p = REG.node3d(get_tree(), "player")
	if p and p.has_method("set_held_map_visible"):
		p.set_held_map_visible(state)

func close_paper_map() -> void:
	if paper_map == null:
		return
	_toggle_player_map(false)
	if paper_map:
		paper_map.queue_free()
		paper_map = null
	_screens_visible = false
	get_tree().paused = false

## Выход из любого экрана: если открыта карта — складываем её.
func close_all_screens() -> void:
	close_paper_map()
	close_modal()

func _travel(path: String) -> void:
	close_modal()
	SaveManager.save_to_slot(0)
	GameState.log_msg("Переход...")
	get_tree().change_scene_to_file(path)

func _screen_inventory() -> void:
	var body := _open_modal("ИНВЕНТАРЬ")
	var names := {
		"scrap": "Хлам", "circuits": "Электроника", "water": "Вода",
		"food": "Консервы", "stimpak": "Стимпак", "radaway": "Радавейн",
		"ammo": "Патроны", "fusion_core": "Ядерный блок", "artifact": "Артефакт",
		"guild_stew": "Похлёбка гильдии", "nyanta_tea": "Чай Нянты",
		"mana_potion": "Зелье маны",
	}
	var grid := UiKit.make_grid(4, 12, 10)
	body.add_child(grid)
	for id in GameState.inventory.keys():
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		card.custom_minimum_size = Vector2(220, 92)
		grid.add_child(card)
		var box := UiKit.make_vbox(2)
		card.add_child(box)
		box.add_child(UiKit.make_label(String(names.get(id, id)), 15, UiKit.BORDER_GOLD))
		box.add_child(UiKit.make_label("x%d" % int(GameState.inventory[id]), 20, UiKit.TEXT_MAIN))
	var actions := UiKit.make_hbox(10)
	body.add_child(actions)
	var eat := UiKit.make_button("Съесть консервы", Vector2(260, 54))
	eat.pressed.connect(func() -> void:
		GameState.eat_food()
		close_modal()
		open_screen("inventory"))
	actions.add_child(eat)
	var drink := UiKit.make_button("Выпить воду", Vector2(260, 54))
	drink.pressed.connect(func() -> void:
		GameState.drink_water()
		close_modal()
		open_screen("inventory"))
	actions.add_child(drink)
	var stim := UiKit.make_button("Стимпак (+45 HP)", Vector2(260, 54))
	stim.pressed.connect(func() -> void:
		GameState.use_stimpak()
		close_modal()
		open_screen("inventory"))
	actions.add_child(stim)
	var rad := UiKit.make_button("Радавейн (-40 RAD)", Vector2(260, 54))
	rad.pressed.connect(func() -> void:
		GameState.use_radaway()
		close_modal()
		open_screen("inventory"))
	actions.add_child(rad)
	# Зелье маны теперь лежит в инвентаре и пьётся по кнопке (раньше эффект
	# выдавался прямо при крафте — предмет был бесполезен).
	var mana := UiKit.make_button("Зелье маны (+30 MP)", Vector2(260, 54))
	mana.disabled = int(GameState.inventory.get("mana_potion", 0)) <= 0
	mana.pressed.connect(func() -> void:
		GameState.use_mana_potion()
		close_modal()
		open_screen("inventory"))
	actions.add_child(mana)
	body.add_child(UiKit.make_hint("Вес: %d / %d кг%s" % [GameState.carry_load(),
		GameState.carry_limit(), "  •  ПЕРЕГРУЗ" if GameState.is_overloaded() else ""]))
	body.add_child(UiKit.make_hint("Крышки: %d  •  Оружие ур.%d  •  Броня ур.%d" % [
		GameState.gold, int(GameState.equipment.get("weapon_lvl", 1)),
		int(GameState.equipment.get("armor_lvl", 1))]))

func _screen_character() -> void:
	var body := _open_modal("ПЕРСОНАЖ")
	var row := UiKit.make_hbox(14)
	body.add_child(row)
	var info := UiKit.make_info_card("ПРОФИЛЬ", [
		["Имя", GameState.player_name],
		["Класс", GameState.main_class],
		["Подкласс", GameState.sub_class],
		["Профессия", GameState.profession],
		["Гильдия", GameState.guild_name],
		["Уровень", str(GameState.level)],
		["Крышки", str(GameState.gold)],
	])
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var stats := UiKit.make_info_card("ХАРАКТЕРИСТИКИ", [
		["HP", "%d / %d" % [int(GameState.hp), int(GameState.effective_max_hp())]],
		["MP", "%d / %d" % [int(GameState.mp), int(GameState.max_mp)]],
		["AP", "%d / %d" % [int(GameState.ap), int(GameState.max_ap)]],
		["RAD", "%d" % int(GameState.rads)],
		["Еда", "%d%%" % int(GameState.hunger)],
		["Вода", "%d%%" % int(GameState.thirst)],
	])
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stats)
	var special := UiKit.make_info_card("SPECIAL", [
		["Сила", str(GameState.special["S"])],
		["Восприятие", str(GameState.special["P"])],
		["Выносливость", str(GameState.special["E"])],
		["Харизма", str(GameState.special["C"])],
		["Интеллект", str(GameState.special["I"])],
		["Ловкость", str(GameState.special["A"])],
		["Удача", str(GameState.special["L"])],
	])
	special.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(special)

	var buttons := UiKit.make_hbox(10)
	body.add_child(buttons)
	var ext := UiKit.make_button("ВНЕШНОСТЬ", Vector2(220, 54))
	ext.pressed.connect(func() -> void:
		close_modal()
		get_tree().change_scene_to_file("res://scenes/ui/CharacterCreate.tscn"))
	buttons.add_child(ext)
	var sets := UiKit.make_button("НАСТРОЙКИ", Vector2(220, 54))
	sets.pressed.connect(func() -> void:
		close_modal()
		open_screen("settings"))
	buttons.add_child(sets)
	var save := UiKit.make_button("СОХРАНИТЬ", Vector2(220, 54))
	save.pressed.connect(func() -> void: SaveManager.save_to_slot(0))
	buttons.add_child(save)

func _screen_skills() -> void:
	var body := _open_modal("НАВЫКИ И СВЕРХНАВЫК")
	var data := GameState.get_class_data(GameState.main_class_id)
	body.add_child(UiKit.make_wrapped("%s — %s" % [String(data["name"]), String(data["desc"])],
		15, UiKit.TEXT_MAIN))
	var idx := 0
	for skill in GameState.get_skills():
		idx += 1
		var card := UiKit.make_panel(Color(0.05, 0.07, 0.06, 0.9))
		body.add_child(card)
		var row := UiKit.make_hbox(12)
		card.add_child(row)
		var col := UiKit.make_vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UiKit.make_label("%d. %s" % [idx, String(skill["name"])], 16, UiKit.BORDER_GOLD))
		col.add_child(UiKit.make_wrapped(String(skill["desc"]), 13, UiKit.TEXT_DIM))
		var use := UiKit.make_button("ПРИМЕНИТЬ", Vector2(190, 54))
		use.pressed.connect(func() -> void:
			if player and player.has_method("_use_skill"):
				player._use_skill(idx))
		row.add_child(use)
	var charge := ProgressBar.new()
	charge.max_value = 100.0
	charge.value = ProfessionManager.overskill_charge
	charge.custom_minimum_size = Vector2(400, 22)
	body.add_child(UiKit.make_label("Заряд Сверхнавыка: %d%%" % int(ProfessionManager.overskill_charge),
		14, UiKit.TEXT_BLUE))
	body.add_child(charge)
	body.add_child(UiKit.make_label(PerkManager.summary_line(), 14, UiKit.TEXT_DIM))
	var perks_btn := UiKit.make_button("ОТКРЫТЬ ПЕРКИ", Vector2(300, 54))
	perks_btn.pressed.connect(func() -> void: open_screen("perks"))
	body.add_child(perks_btn)

func _screen_perks() -> void:
	var body := _open_modal("ПЕРКИ (СИСТЕМА SPECIAL)")
	var used := GameState.equipped_perks.size()
	var slots_explanation: String = "2 очка. Надеть можно до %d карт, по одной на ветку. Эффекты " % [int(PerkManager.MAX_SLOTS)]
	body.add_child(UiKit.make_wrapped(
		"Карты открываются уровнем SPECIAL: каждая ветка даёт ячейку за каждые "
		+ slots_explanation
		+ "складываются: урон, броня, радиация, крафт, лут, торговля.",
		14, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_label("Надето %d / %d" % [used, PerkManager.MAX_SLOTS],
		16, UiKit.BORDER_GOLD))
	if used > 0:
		var equipped_row := UiKit.make_hbox(8)
		body.add_child(equipped_row)
		for id in GameState.equipped_perks:
			var chip := UiKit.make_button(String(PerkManager.PERKS[id]["name"]) + "  ✕",
				Vector2(240, 44))
			chip.add_theme_font_size_override("font_size", UiKit.fs(12))
			var id_copy: String = String(id)
			chip.pressed.connect(func() -> void:
				PerkManager.unequip(id_copy)
				open_screen("perks"))
			equipped_row.add_child(chip)

	for branch in PerkManager.BRANCHES.keys():
		var sp := int(GameState.special.get(branch, 1))
		body.add_child(UiKit.make_label("%s  (%d)  ячеек: %d" % [
			String(PerkManager.BRANCHES[branch]), sp, PerkManager.branch_slots(String(branch))],
			17, UiKit.TEXT_BLUE))
		var grid := UiKit.make_grid(2, 10, 8)
		body.add_child(grid)
		for id in PerkManager.perks_by_branch(String(branch)):
			var data: Dictionary = PerkManager.PERKS[id]
			var available := PerkManager.is_available(String(id))
			var equipped := PerkManager.is_equipped(String(id))
			var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.92) if available
				else Color(0.03, 0.03, 0.03, 0.7))
			card.custom_minimum_size = Vector2(430, 150)
			grid.add_child(card)
			var box := UiKit.make_vbox(4)
			card.add_child(box)
			var state := "НАДЕТ" if equipped else ("НУЖНО %d %s" % [int(data["level"]),
				String(branch)] if not available else "ДОСТУПЕН")
			var state_color := UiKit.TEXT_GREEN if equipped else (
				UiKit.TEXT_DIM if available else UiKit.TEXT_RED)
			var name_text := String(data["name"])
			if PerkManager.learned.has(String(id)):
				name_text += "  (модуль)"
			box.add_child(UiKit.make_label(name_text, 15,
				UiKit.TEXT_MAIN if available else UiKit.TEXT_DIM))
			box.add_child(UiKit.make_label(state, 12, state_color))
			box.add_child(UiKit.make_wrapped(String(data["desc"]), 12,
				UiKit.TEXT_DIM if available else UiKit.TEXT_DIM.darkened(0.3)))
			if available:
				var btn := UiKit.make_button("СНЯТЬ" if equipped else "НАДЕТЬ", Vector2(180, 44))
				btn.disabled = not equipped and not PerkManager.can_equip(String(id))
				var id_copy2: String = String(id)
				btn.pressed.connect(func() -> void:
					PerkManager.toggle(id_copy2)
					open_screen("perks"))
				box.add_child(btn)

func _screen_trader() -> void:
	var body := _open_modal("ТОРГОВЕЦ КАРАВАННОГО СОЮЗА")
	var trader := REG.node(get_tree(), "trader")
	if trader == null:
		body.add_child(UiKit.make_wrapped(
			"Торговец ждёт у машины-каравана в лагере. Вернитесь в лагерь по карте.",
			15, UiKit.TEXT_DIM))
		return
	var discount := int(PerkManager.bonus("trade") * 100.0)
	body.add_child(UiKit.make_label("Крышек у вас: %d%s" % [GameState.gold,
		"" if discount == 0 else "   (перк «Твёрдый торг»: -%d%%)" % discount],
		17, UiKit.BORDER_GOLD))
	body.add_child(UiKit.make_label("КУПИТЬ", 16, UiKit.TEXT_GREEN))
	var grid := UiKit.make_grid(2, 10, 8)
	body.add_child(grid)
	for id in trader.STOCK.keys():
		var data: Dictionary = trader.STOCK[id]
		var price: int = trader.buy_price(String(id))
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.92))
		card.custom_minimum_size = Vector2(430, 96)
		grid.add_child(card)
		var row := UiKit.make_hbox(10)
		card.add_child(row)
		var col := UiKit.make_vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UiKit.make_label(String(data["name"]), 15, UiKit.TEXT_MAIN))
		col.add_child(UiKit.make_label("%d крышек" % price, 13,
			UiKit.TEXT_GREEN if GameState.gold >= price else UiKit.TEXT_RED))
		var buy := UiKit.make_button("КУПИТЬ", Vector2(160, 48))
		buy.disabled = GameState.gold < price
		var id_copy: String = String(id)
		buy.pressed.connect(func() -> void:
			trader.buy(id_copy)
			open_screen("trader"))
		row.add_child(buy)

	body.add_child(UiKit.make_label("ПРОДАТЬ", 16, UiKit.BORDER_AMBER))
	var sell_grid := UiKit.make_grid(2, 10, 8)
	body.add_child(sell_grid)
	for id in trader.BUYBACK.keys():
		var have := int(GameState.inventory.get(String(id), 0))
		if have <= 0:
			continue
		var price: int = trader.sell_price(String(id))
		var card2 := UiKit.make_panel(Color(0.06, 0.05, 0.05, 0.92))
		card2.custom_minimum_size = Vector2(430, 88)
		sell_grid.add_child(card2)
		var row2 := UiKit.make_hbox(10)
		card2.add_child(row2)
		var col2 := UiKit.make_vbox(2)
		col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(col2)
		col2.add_child(UiKit.make_label("%s  (есть %d)" % [_item_name(String(id)), have],
			14, UiKit.TEXT_MAIN))
		col2.add_child(UiKit.make_label("+%d крышек" % price, 13, UiKit.TEXT_BLUE))
		var sell := UiKit.make_button("ПРОДАТЬ", Vector2(160, 48))
		var id_copy2: String = String(id)
		sell.pressed.connect(func() -> void:
			trader.sell(id_copy2)
			open_screen("trader"))
		row2.add_child(sell)
	var scrap_btn := UiKit.make_button("ПРОДАТЬ ВЕСЬ ХЛАМ", Vector2(300, 52))
	scrap_btn.pressed.connect(func() -> void:
		trader.sell_all_scrap()
		open_screen("trader"))
	body.add_child(scrap_btn)

func _screen_stats() -> void:
	var body := _open_modal("СТАТИСТИКА РЕЙДЕРА")
	body.add_child(UiKit.make_label("Достижения: %d из %d" % [
		StatsManager.completed_achievements(), StatsManager.achievements().size()],
		17, UiKit.BORDER_GOLD))
	for row in StatsManager.rows():
		var line := UiKit.make_hbox(10)
		body.add_child(line)
		var name_label := UiKit.make_label(String(row[0]), 14, UiKit.TEXT_DIM)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(UiKit.make_label(String(row[1]), 14, UiKit.TEXT_MAIN))
	body.add_child(UiKit.make_label("ДОСТИЖЕНИЯ", 16, UiKit.TEXT_BLUE))
	var grid := UiKit.make_grid(2, 10, 8)
	body.add_child(grid)
	for a in StatsManager.achievements():
		var done := bool(a["done"])
		var card := UiKit.make_panel(Color(0.06, 0.07, 0.05, 0.92) if done
			else Color(0.03, 0.03, 0.03, 0.7))
		card.custom_minimum_size = Vector2(430, 74)
		grid.add_child(card)
		var box := UiKit.make_vbox(2)
		card.add_child(box)
		box.add_child(UiKit.make_label(("✔  " if done else "·  ") + String(a["name"]), 15,
			UiKit.TEXT_GREEN if done else UiKit.TEXT_DIM))
		box.add_child(UiKit.make_wrapped(String(a["desc"]), 12,
			UiKit.TEXT_MAIN if done else UiKit.TEXT_DIM))

func _screen_quests() -> void:
	var body := _open_modal("КОНТРАКТЫ ГИЛЬДИИ")
	body.add_child(UiKit.make_wrapped(
		"Задания идут цепочкой: каждое выдаёт награды и репутацию, а затем "
		+ "открывает следующее. Выберите активный контракт, чтобы вести его по "
		+ "GPS и бумажной карте. Прогресс сохраняется в сейве.", 14, UiKit.TEXT_DIM))
	for id in QuestManager.all_ids():
		var quest: Dictionary = QuestManager.QUESTS[id]
		var done := QuestManager.is_completed(String(id))
		var active: bool = QuestManager.active.has(String(id))
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		body.add_child(card)
		var box := UiKit.make_vbox(4)
		card.add_child(box)
		var state := "ВЫПОЛНЕНО" if done else ("АКТИВНО" if active else "ЗАКРЫТО")
		var state_color := UiKit.TEXT_GREEN if done else (UiKit.BORDER_GOLD if active else UiKit.TEXT_DIM)
		var head := UiKit.make_hbox(10)
		box.add_child(head)
		head.add_child(UiKit.make_label("[%s]  %s" % [state, String(quest["title"])], 16,
			state_color))
		if active:
			var is_tracked: bool = String(QuestManager.current_quest().get("id", "")) == String(id)
			var track_button := UiKit.make_button(
				"ОТСЛЕЖИВАЕТСЯ" if is_tracked else "ОТСЛЕЖИВАТЬ", Vector2(170, 42))
			track_button.disabled = is_tracked
			var quest_id := String(id)
			track_button.pressed.connect(func() -> void:
				QuestManager.track(quest_id)
				open_screen("quests"))
			box.add_child(track_button)
		if active or done:
			head.add_child(UiKit.make_label("%d / %d" % [
				QuestManager.quest_progress(String(id)), int(quest["goal"])], 14, UiKit.TEXT_DIM))
		box.add_child(UiKit.make_wrapped(String(quest["desc"]), 13, UiKit.TEXT_MAIN))
		var reward: Dictionary = quest.get("reward", {})
		var parts: Array[String] = []
		for key in reward.keys():
			parts.append("%s +%d" % [String(key).to_upper(), int(reward[key])])
		var rep = quest.get("rep", [])
		if rep is Array and rep.size() == 2:
			parts.append("репутация +%d" % int(rep[1]))
		box.add_child(UiKit.make_label("Награда: " + ", ".join(PackedStringArray(parts)), 12,
			UiKit.TEXT_BLUE))
	_add_npc_quest_journal(body)

func _add_npc_quest_journal(body: VBoxContainer) -> void:
	body.add_child(UiKit.make_label("ПОРУЧЕНИЯ ЖИТЕЛЕЙ", 17, UiKit.BORDER_GOLD))
	for raw_id in QuestGiverScript.NPCS:
		var npc_id := String(raw_id)
		var data: Dictionary = QuestGiverScript.NPCS[raw_id]
		var state := QuestManager._npc_quest_state(npc_id)
		var accepted := bool(state.get("accepted", false))
		var claimed := bool(state.get("claimed", false))
		var amount := int(data["amount"])
		var kind := String(data["kind"])
		var progress := QuestManager._npc_quest_progress(npc_id, kind, amount,
			String(data.get("item", ""))) if accepted else 0
		var ready_to_claim := accepted and not claimed and progress >= amount
		var status := "ДОСТУПНО · поговорите с жителем"
		var color := UiKit.TEXT_DIM
		if claimed:
			status = "ВЫПОЛНЕНО"
			color = UiKit.TEXT_GREEN
		elif ready_to_claim:
			status = "ГОТОВО К СДАЧЕ · вернитесь к жителю"
			color = UiKit.BORDER_GOLD
		elif accepted:
			status = "В РАБОТЕ · %d / %d" % [progress, amount]
			color = UiKit.TEXT_BLUE
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		body.add_child(card)
		var box := UiKit.make_vbox(3)
		card.add_child(box)
		box.add_child(UiKit.make_label("%s · %s" % [String(data["name"]), status], 15, color))
		box.add_child(UiKit.make_wrapped(String(data["goal"]), 13, UiKit.TEXT_MAIN))

func open_build() -> void:
	var body := _open_modal("СТРОИТЕЛЬСТВО C.A.M.P.")
	var builder := REG.node(get_tree(), "camp_builder")
	if builder == null:
		body.add_child(UiKit.make_wrapped(
			"Строительство доступно только в лагере. Вернитесь в лагерь по карте.",
			15, UiKit.TEXT_RED))
		return
	body.add_child(UiKit.make_wrapped(
		"Шаг сетки — 4 м. Выберите постройку — появится призрак перед героем. "
		+ "Закройте окно и нажмите «ДЕЙСТВИЕ», чтобы поставить. Турель сама "
		+ "стреляет, очиститель даёт воду, прожектор светит ночью.", 14, UiKit.TEXT_DIM))
	var grid := UiKit.make_grid(2, 12, 10)
	body.add_child(grid)
	for kind in BuildableScript.KINDS.keys():
		var data: Dictionary = BuildableScript.KINDS[kind]
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		card.custom_minimum_size = Vector2(420, 150)
		grid.add_child(card)
		var box := UiKit.make_vbox(4)
		card.add_child(box)
		box.add_child(UiKit.make_label(String(data["name"]), 16, UiKit.BORDER_GOLD))
		box.add_child(UiKit.make_wrapped(String(data["desc"]), 12, UiKit.TEXT_DIM))
		var costs: Array[String] = []
		for cid in (data["cost"] as Dictionary).keys():
			costs.append("%s x%d" % [_item_name(String(cid)), int(data["cost"][cid])])
		box.add_child(UiKit.make_label("Нужно: " + ", ".join(PackedStringArray(costs)), 12,
			UiKit.TEXT_MAIN))
		var btn := UiKit.make_button("ВЫБРАТЬ И СТРОИТЬ", Vector2(300, 52))
		var kind_copy: String = String(kind)
		btn.pressed.connect(func() -> void:
			builder.enter_build_mode(kind_copy)
			close_modal())
		box.add_child(btn)
	body.add_child(UiKit.make_hint("Построек C.A.M.P.: %d" % builder.occupied_count()))
	var remove_row := UiKit.make_hbox(10)
	body.add_child(remove_row)
	var stop := UiKit.make_button("ВЫЙТИ ИЗ РЕЖИМА СТРОЙКИ", Vector2(360, 54))
	stop.pressed.connect(func() -> void:
		builder.exit_build_mode()
		close_modal())
	remove_row.add_child(stop)
	var core := REG.node(get_tree(), "camp_core")
	var can_repair := core != null and float(core.get("integrity")) < 100.0
	var repair_text := "ПОЧИНИТЬ C.A.M.P. (5 хлама)" if can_repair else "ЯДРО C.A.M.P. ИСПРАВНО"
	var repair := UiKit.make_button(repair_text, Vector2(360, 54))
	repair.disabled = not can_repair
	repair.pressed.connect(func() -> void:
		if is_instance_valid(core) and float(core.get("integrity")) < 100.0:
			if not GameState.take_item("scrap", 5):
				GameState.log_msg("Для ремонта нужно 5 хлама.")
			elif core.repair():
				GameState.log_msg("C.A.M.P. отремонтирован.")
			else:
				GameState.add_item("scrap", 5)
		close_modal())
	remove_row.add_child(repair)

func _screen_companion() -> void:
	var body := _open_modal("ОТРЯД И НАПАРНИКИ")
	body.add_child(UiKit.make_wrapped(
		"Отдавайте каждому бойцу приказ отдельно. «Держать» — атаковать только "
		+ "вблизи, не покидая позицию; «Пассивно» — следовать без нападения. "
		+ "Танк держит удар и отвлекает врагов, лекарь лечит раненых, поддержка "
		+ "замедляет цель. Павшего можно поднять стимпаком.", 14, UiKit.TEXT_DIM))
	var companion := REG.node(get_tree(), "companion")
	if companion:
		_add_squad_order_card(body, companion, "scribe", "Писец")
	for ally in get_tree().get_nodes_in_group("ally"):
		if not is_instance_valid(ally):
			continue
		var member_id := String(ally.get("ally_id"))
		_add_squad_order_card(body, ally, member_id, String(ally.call("_short_name")))
	if companion == null and get_tree().get_nodes_in_group("ally").is_empty():
		body.add_child(UiKit.make_wrapped(
			"Пока в отряде никого нет. Участники присоединяются по мере роста уровня гильдии.",
			15, UiKit.TEXT_DIM))

func _add_squad_order_card(body: VBoxContainer, member: Node, member_id: String,
		display_name: String) -> void:
	var down := bool(member.get("down"))
	var hp := int(member.get("hp"))
	var max_hp := int(member.get("max_hp"))
	var mode := GuildManager._squad_order(member_id)
	var mode_name := {"follow": "СЛЕДОВАТЬ", "hold": "ДЕРЖАТЬ", "passive": "ПАССИВНО"}
	var panel := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.92))
	body.add_child(panel)
	var box := UiKit.make_vbox(5)
	panel.add_child(box)
	var status := "ПАЛ" if down else "%d / %d HP" % [hp, max_hp]
	box.add_child(UiKit.make_label("%s · %s · приказ: %s" % [display_name, status,
		String(mode_name.get(mode, "СЛЕДОВАТЬ"))], 15,
		UiKit.TEXT_RED if down else UiKit.BORDER_GOLD))
	var row := UiKit.make_hbox(6)
	box.add_child(row)
	for order in GuildManager.SQUAD_ORDERS:
		var order_id := String(order)
		var button := UiKit.make_button(String(mode_name[order_id]), Vector2(112, 42))
		button.disabled = mode == order_id
		var member_copy := member_id
		button.pressed.connect(func() -> void:
			GuildManager.set_squad_order(member_copy, order_id)
			open_screen("companion"))
		row.add_child(button)
	if down:
		var revive := UiKit.make_button("ПОДНЯТЬ · 1 СТИМПАК", Vector2(260, 44))
		revive.disabled = int(GameState.inventory.get("stimpak", 0)) < 1
		revive.pressed.connect(func() -> void:
			if member.has_method("revive"):
				member.revive()
			elif member.has_method("revive_with_stimpak"):
				member.revive_with_stimpak()
			open_screen("companion"))
		box.add_child(revive)

func _item_name(id: String) -> String:
	var names := {"scrap": "хлам", "circuits": "электроника", "water": "вода",
		"food": "еда", "stimpak": "стимпак", "radaway": "радавейн", "ammo": "патроны",
		"fusion_core": "ядерный блок", "artifact": "артефакт",
		"guild_stew": "похлёбка гильдии", "nyanta_tea": "чай Нянты",
		"mana_potion": "зелье маны", "arrow": "стрелы", "planks": "доски"}
	return String(names.get(id, id))

func _screen_codex() -> void:
	var body := _open_modal("КОДЕКС МУТАНТОВ")
	body.add_child(UiKit.make_label("ТИПЫ УРОНА ОРУЖИЯ", 16, UiKit.TEXT_BLUE))
	body.add_child(UiKit.make_wrapped(
		"Посох — магия, лук — стрелы, карабин — пули, меч — тяжёлое, "
		+ "кукры — физика. Кодекс открывает бонус, когда вы убиваете врагов "
		+ "определённого вида — дальше эти бонусы работают сами.",
		13, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_label("Сейчас в руках: %s (%s)" % [
		WeaponManager.current_name(), WeaponManager.damage_type()], 14, UiKit.TEXT_GREEN))
	for id in CodexManager.ENTRIES.keys():
		var entry: Dictionary = CodexManager.ENTRIES[id]
		var known := CodexManager.unlocked.has(id)
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		body.add_child(card)
		var box := UiKit.make_vbox(3)
		card.add_child(box)
		box.add_child(UiKit.make_label("%s  %s" % [
			String(entry["name"]).to_upper(), "[ИЗУЧЕНО]" if known else "[%d/%d]" % [
				int(CodexManager.kills.get(id, 0)), int(entry["need"])]],
			15, UiKit.BORDER_GOLD if known else UiKit.TEXT_DIM))
		box.add_child(UiKit.make_wrapped(String(entry["desc"]), 13, UiKit.TEXT_MAIN))
		box.add_child(UiKit.make_label("Бонус: " + String(entry["bonus_text"]), 12,
			UiKit.TEXT_GREEN if known else UiKit.TEXT_DIM))
		# Подсказка по слабости прямо в карточке — игра не должна заставлять угадывать.
		var weak := _weakness_hint(String(id))
		if weak != "":
			box.add_child(UiKit.make_label("Слабость: " + weak, 12, UiKit.BORDER_AMBER))

## Слабости врагов для карточки Кодекса (те же множители, что в Enemy.gd).
func _weakness_hint(id: String) -> String:
	match id:
		"golem":
			return "магия ×1.6, физика ×0.8"
		"griffin":
			return "стрелы и пули ×1.4"
		"assassin":
			return "тяжёлое оружие и магия ×1.35"
		"scorched":
			return "огонь ×1.3"
		"hound":
			return "быстрый — держите дистанцию"
		"supermutant":
			return "медленный — бейте в голову"
		"behemoth":
			return "ударная волна — не стойте вплотную"
	return ""

func _screen_factions() -> void:
	var body := _open_modal("РЕПУТАЦИЯ ФРАКЦИЙ")
	var daily_row := UiKit.make_hbox(10)
	body.add_child(daily_row)
	var daily_btn := UiKit.make_button("ЕЖЕДНЕВНЫЕ ПОРУЧЕНИЯ", Vector2(320, 50))
	daily_btn.pressed.connect(func() -> void: open_screen("dailies"))
	daily_row.add_child(daily_btn)
	var help_btn := UiKit.make_button("КАК ПОВЫСИТЬ РАНГ", Vector2(280, 50))
	help_btn.pressed.connect(func() -> void: open_screen("rep_help"))
	daily_row.add_child(help_btn)
	for fid in FactionManager.FACTIONS.keys():
		var data: Dictionary = FactionManager.FACTIONS[fid]
		var rep_value := int(FactionManager.rep[fid])
		var card := UiKit.make_panel(Color(0.05, 0.07, 0.06, 0.94))
		body.add_child(card)
		var box := UiKit.make_vbox(4)
		card.add_child(box)
		box.add_child(UiKit.make_label("%s — %s (%d)" % [String(data["name"]).to_upper(),
			FactionManager.get_rank_title(fid), rep_value], 16, UiKit.BORDER_GOLD))
		box.add_child(UiKit.make_wrapped("Как повысить: " + String(data["how_to_earn"]), 13,
			UiKit.TEXT_DIM))
		var row := UiKit.make_hbox(10)
		box.add_child(row)
		box.add_child(UiKit.make_label("Бонус: " + String(data["rank1_bonus"]), 13,
			UiKit.TEXT_GREEN))
		for rank in [2, 3]:
			var key := "%s_rank%d" % [fid, rank]
			var claimed: bool = FactionManager.claimed_rewards.has(key)
			var can: bool = FactionManager.can_claim(fid, rank)
			var label := "ПОЛУЧЕНО" if claimed else ("ЗАБРАТЬ: " + String(data["rank2_reward_name"] if rank == 2 else data["rank3_perk"]))
			var btn := UiKit.make_button(label, Vector2(300, 50))
			btn.disabled = not can
			btn.pressed.connect(func() -> void:
				FactionManager.claim_reward(fid, rank)
				close_modal()
				open_screen("factions"))
			row.add_child(btn)

## Ежедневные поручения фракций — отдельная вкладка, чтобы не перегружать
## экран репутации.
## Проверка свободных очков развития при открытии HUD (без спама).
var _progress_notice_level: int = -1

## Ежесекундная проверка перегруза: не спамим лог, только один раз на переход.
var _overloaded: bool = false

func _check_carry() -> void:
	var over := GameState.is_overloaded()
	if over == _overloaded:
		return
	_overloaded = over
	if over:
		GameState.log_msg("Перегруз: %d/%d кг — скорость снижена." % [
			GameState.carry_load(), GameState.carry_limit()])
	else:
		GameState.log_msg("Вес в норме: %d/%d кг." % [
			GameState.carry_load(), GameState.carry_limit()])

func _check_progress_notice() -> void:
	if ProgressManager.points_left() <= 0:
		return
	if GameState.level == _progress_notice_level:
		return
	_progress_notice_level = GameState.level
	GameState.log_msg("Есть очки развития — экран РАЗВИТИЕ в паузе.")

func _screen_weapons() -> void:
	var body := _open_modal("ОРУЖИЕ И МОДИФИКАЦИИ")
	body.add_child(UiKit.make_label("В руках: %s · %s · урон %d" % [
		WeaponManager.current_name(), WeaponManager.current_archetype(), int(WeaponManager.damage())],
		18, UiKit.BORDER_GOLD))
	body.add_child(UiKit.make_wrapped(
		"Пустошь: огнестрел с точками крепления и легендарными эффектами. "
		+ "Элдер Тейл: оружие двенадцати классов, магия и кравт. "
		+ "Моды устанавливаются на выбранное оружие и сразу меняют параметры боя.",
		14, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_wrapped(
		"Кравт-сабклассы: Оружейник/Blacksmith, Swordsmith, Armorer, Artificer, "
		+ "Magical Artificer, Alchemist, Woodworker, Chef, Forager, Tailor и Mechanic. "
		+ "Уровень кравта повышается на верстаке.", 12, UiKit.TEXT_BLUE))
	_add_weapon_mod_bench(body)
	body.add_child(UiKit.make_separator())
	var catalog_tabs := UiKit.make_hbox(8)
	body.add_child(catalog_tabs)
	var wasteland_tab := UiKit.make_button("ПУСТОШЬ · ОРУЖИЕ", Vector2(260, 48))
	wasteland_tab.pressed.connect(func() -> void:
		_weapon_world_filter = "wasteland"
		open_screen("weapons"))
	catalog_tabs.add_child(wasteland_tab)
	var elder_tab := UiKit.make_button("ELDER TALE · КЛАССЫ", Vector2(260, 48))
	elder_tab.pressed.connect(func() -> void:
		_weapon_world_filter = "elder_tale"
		open_screen("weapons"))
	catalog_tabs.add_child(elder_tab)
	var catalog_title := "ПУСТОШЬ · ОГНЕСТРЕЛ И СНАРЯЖЕНИЕ" if _weapon_world_filter == "wasteland" \
		else "ЭЛДЕР ТЕЙЛ · КЛАССОВОЕ ОРУЖИЕ И КРАВТ"
	body.add_child(UiKit.make_section_header(catalog_title))
	_add_weapon_cards(body, _weapon_world_filter)

func _add_weapon_mod_bench(body: VBoxContainer) -> void:
	var data: Dictionary = WeaponManager.WEAPONS.get(WeaponManager.current, {})
	if data.is_empty(): return
	var panel := UiKit.make_panel(Color(0.07, 0.075, 0.055, 0.96))
	body.add_child(panel)
	var box := UiKit.make_vbox(5)
	panel.add_child(box)
	box.add_child(UiKit.make_label("ВЕРСТАК МОДОВ · %s" % WeaponManager.current_name(), 16, UiKit.BORDER_GOLD))
	var ammo_kind := WeaponManager.ammo_kind()
	if ammo_kind in ["ammo", "arrow"]:
		var ammo_row := UiKit.make_hbox(8)
		box.add_child(ammo_row)
		ammo_row.add_child(UiKit.make_label("Магазин %d/%d · запас %d%s" % [
			WeaponManager.ammo_in_magazine(), WeaponManager.magazine_capacity(),
			int(GameState.inventory.get(ammo_kind, 0)),
			" · перезарядка %.1f с" % WeaponManager.reload_remaining if WeaponManager.reload_remaining > 0.0 else ""],
			13, UiKit.TEXT_BLUE))
		var reload_button := UiKit.make_button("ПЕРЕЗАРЯДИТЬ", Vector2(190, 42))
		reload_button.disabled = WeaponManager.reload_remaining > 0.0 or int(GameState.inventory.get(ammo_kind, 0)) <= 0
		reload_button.pressed.connect(func() -> void:
			WeaponManager.reload()
			open_screen("weapons"))
		ammo_row.add_child(reload_button)
	var slots: Array = data.get("slots", [])
	if slots.is_empty():
		box.add_child(UiKit.make_label("У этого оружия нет слотов модификации.", 12, UiKit.TEXT_DIM))
	for slot_value in slots:
		var slot := String(slot_value)
		var slot_box := UiKit.make_vbox(3)
		box.add_child(slot_box)
		var slot_head := UiKit.make_hbox(5)
		slot_box.add_child(slot_head)
		var slot_copy := slot
		slot_head.add_child(UiKit.make_label("%s: %s" % [WeaponManager.SLOT_NAMES.get(slot, slot),
			WeaponManager.installed_mod_name(WeaponManager.current, slot)], 12, UiKit.TEXT_MAIN))
		var choices: Array[String] = []
		for mod_id in WeaponManager.MODS.keys():
			var mod: Dictionary = WeaponManager.MODS[mod_id]
			if String(mod["slot"]) == slot:
				choices.append(String(mod_id))
		if choices.is_empty(): continue
		var selector := OptionButton.new()
		selector.custom_minimum_size = Vector2(220, 40)
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var selected_idx := 0
		var installed_id := String(WeaponManager.current_mods().get(slot, ""))
		for i in choices.size():
			var mod: Dictionary = WeaponManager.MODS[choices[i]]
			selector.add_item(String(mod["name"]))
			selector.set_item_metadata(i, choices[i])
			if choices[i] == installed_id:
				selected_idx = i
			elif installed_id == "" and GameState.has_items(mod.get("cost", {})):
				selected_idx = i
		selector.select(selected_idx)
		slot_head.add_child(selector)
		var install_button := UiKit.make_button("УСТАНОВИТЬ", Vector2(150, 40))
		var selector_ref := selector
		var choices_ref := choices.duplicate()
		var current_mod_id := String(selector.get_item_metadata(selector.selected))
		var current_cost: Dictionary = WeaponManager.MODS[current_mod_id].get("cost", {})
		install_button.disabled = current_mod_id == installed_id or not GameState.has_items(current_cost)
		install_button.tooltip_text = "Материалы: " + _format_weapon_cost(current_cost)
		install_button.pressed.connect(func() -> void:
			WeaponManager.install_mod(String(choices_ref[selector_ref.selected]))
			open_screen("weapons"))
		selector.item_selected.connect(func(index: int) -> void:
			var chosen_id := String(choices_ref[index])
			var chosen_cost: Dictionary = WeaponManager.MODS[chosen_id].get("cost", {})
			install_button.disabled = chosen_id == installed_id or not GameState.has_items(chosen_cost)
			install_button.tooltip_text = "Материалы: " + _format_weapon_cost(chosen_cost))
		slot_head.add_child(install_button)
		var clear := UiKit.make_button("СНЯТЬ", Vector2(92, 40))
		clear.disabled = installed_id == ""
		clear.pressed.connect(func() -> void:
			WeaponManager.clear_mod(slot_copy)
			open_screen("weapons"))
		slot_head.add_child(clear)
	var effect_section := UiKit.make_vbox(4)
	box.add_child(effect_section)
	var legendary_id := String(WeaponManager.legendary_effects.get(WeaponManager.current, ""))
	if bool(data.get("legendary", false)):
		effect_section.add_child(UiKit.make_label("ЛЕГЕНДАРНЫЙ ЭФФЕКТ: %s" % String(
			WeaponManager.LEGENDARY.get(legendary_id, {}).get("name", "нет")), 12, UiKit.TEXT_BLUE))
		var effect_columns := 1 if get_viewport().get_visible_rect().size.x < 700.0 else 3
		var effect_grid := UiKit.make_grid(effect_columns, 5, 4)
		effect_section.add_child(effect_grid)
		for effect_id in WeaponManager.LEGENDARY.keys():
			var effect: Dictionary = WeaponManager.LEGENDARY[effect_id]
			var effect_copy := String(effect_id)
			var button := UiKit.make_button(String(effect["name"]), Vector2(190, 38))
			button.disabled = legendary_id == effect_copy or not GameState.has_items({"artifact": 1})
			button.tooltip_text = String(effect["desc"])
			button.pressed.connect(func() -> void:
				WeaponManager.set_legendary(effect_copy)
				open_screen("weapons"))
			effect_grid.add_child(button)
	else:
		effect_section.add_child(UiKit.make_label("Легендарный слот откроется на редком оружии.", 12, UiKit.TEXT_DIM))

func _format_weapon_cost(cost: Dictionary) -> String:
	var labels: Array[String] = []
	for id in cost:
		labels.append("%s ×%d" % [_item_name(String(id)), int(cost[id])])
	return ", ".join(PackedStringArray(labels)) if not labels.is_empty() else "бесплатно"

func _add_weapon_cards(body: VBoxContainer, world_id: String) -> void:
	var columns := 1 if get_viewport().get_visible_rect().size.x < 900.0 else 2
	var grid := UiKit.make_grid(columns, 10, 8)
	body.add_child(grid)
	for id in WeaponManager.WEAPONS.keys():
		var data: Dictionary = WeaponManager.WEAPONS[id]
		if String(data.get("world", "elder_tale")) != world_id: continue
		var weapon_id := String(id)
		var owned := WeaponManager.has_weapon(weapon_id)
		var equipped := weapon_id == WeaponManager.current
		var card := UiKit.make_panel(Color(0.06, 0.07, 0.05, 0.94) if equipped else Color(0.045, 0.05, 0.045, 0.9))
		card.custom_minimum_size = Vector2(280, 180)
		grid.add_child(card)
		var box := UiKit.make_vbox(3)
		card.add_child(box)
		box.add_child(UiKit.make_label(("▸ " if equipped else "") + String(data["name"]), 15,
			UiKit.BORDER_GOLD if equipped else UiKit.TEXT_MAIN))
		box.add_child(UiKit.make_wrapped(String(data.get("desc", "")), 12, UiKit.TEXT_DIM))
		box.add_child(UiKit.make_label("T%d · %s · урон %d · скорость %.2f · дальность %d м" % [
			int(data.get("tier", 1)), String(data.get("damage_type", "physical")),
			int(WeaponManager.damage() if equipped else float(data.get("dmg", 0))),
			float(data.get("rate", 1.0)), int(data.get("range", 0))], 12, UiKit.TEXT_BLUE))
		var cost: Dictionary = data.get("cost", {})
		if owned:
			if not equipped:
				var equip_button := UiKit.make_button("ВЗЯТЬ", Vector2(160, 40))
				equip_button.pressed.connect(func() -> void:
					WeaponManager.equip(weapon_id)
					open_screen("weapons"))
				box.add_child(equip_button)
			else:
				box.add_child(UiKit.make_label("в руках · модификации выше", 12, UiKit.TEXT_GREEN))
		else:
			box.add_child(UiKit.make_label("Кравт: " + _format_weapon_cost(cost), 12, UiKit.TEXT_MAIN))
			var craft_data: Dictionary = data.get("craft", {})
			if not craft_data.is_empty():
				box.add_child(UiKit.make_label("Уровень кравта %d · рецепт %s ×%d" % [
					int(craft_data.get("level", 1)), _item_name(String(craft_data.get("item", "scrap"))),
					int(craft_data.get("count", 0))], 11, UiKit.TEXT_DIM))
			var craft_button := UiKit.make_button("ИЗГОТОВИТЬ", Vector2(180, 40))
			craft_button.disabled = not WeaponManager.can_craft(weapon_id)
			craft_button.pressed.connect(func() -> void:
				WeaponManager.buy(weapon_id)
				open_screen("weapons"))
			box.add_child(craft_button)

## Древо развития: очки уровня вкладываются в постоянные бонусы.
## Опыт и очки не тратятся автоматически — решение всегда за игроком.
func _screen_progress() -> void:
	var body := _open_modal("РАЗВИТИЕ")
	body.add_child(UiKit.make_label("Очки развития: %d из %d" % [
		ProgressManager.points_left(), ProgressManager.points_total()], 18,
		UiKit.BORDER_GOLD if ProgressManager.points_left() > 0 else UiKit.TEXT_DIM))
	body.add_child(UiKit.make_wrapped(
		"Каждый новый уровень даёт очко. Вложите его в живучесть, урон, "
		+ "выносливость или удачу на добыче — бонусы постоянные и не сгорают.",
		14, UiKit.TEXT_DIM))
	var grid := UiKit.make_grid(2, 10, 8)
	body.add_child(grid)
	for id in ProgressManager.NODES.keys():
		var data: Dictionary = ProgressManager.NODES[id]
		var lvl := ProgressManager.level_of(String(id))
		var maxlvl := int(data["max"])
		var card := UiKit.make_panel(Color(0.045, 0.05, 0.045, 0.9))
		card.custom_minimum_size = Vector2(430, 132)
		grid.add_child(card)
		var box := UiKit.make_vbox(4)
		card.add_child(box)
		var pips := ""
		for i in range(maxlvl):
			pips += "■" if i < lvl else "□"
		box.add_child(UiKit.make_label("%s  %s" % [String(data["name"]), pips], 15,
			UiKit.TEXT_GREEN if lvl >= maxlvl else UiKit.TEXT_MAIN))
		box.add_child(UiKit.make_wrapped(String(data["desc"]), 12, UiKit.TEXT_DIM))
		if lvl < maxlvl:
			var btn := UiKit.make_button("ВЛОЖИТЬ ОЧКО", Vector2(220, 44))
			btn.disabled = not ProgressManager.can_upgrade(String(id))
			var id_copy: String = String(id)
			btn.pressed.connect(func() -> void:
				ProgressManager.upgrade(id_copy)
				open_screen("progress"))
			box.add_child(btn)
		else:
			box.add_child(UiKit.make_label("максимум", 12, UiKit.BORDER_GOLD))

func _screen_chronicle() -> void:
	var body := _open_modal("ЖУРНАЛ ПРИКЛЮЧЕНИЙ")
	body.add_child(UiKit.make_label(ChronicleManager.chapter_progress(), 17, UiKit.BORDER_GOLD))
	body.add_child(UiKit.make_wrapped(
		"Каждое важное событие записывается сюда. Главы открываются, когда "
		+ "собраны все их вехи, и дают опыт гильдии и награды.", 14, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_label("ГЛАВЫ", 16, UiKit.TEXT_BLUE))
	for id in ChronicleManager.CHAPTERS.keys():
		var chapter: Dictionary = ChronicleManager.CHAPTERS[id]
		var opened: bool = ChronicleManager.chapters.has(String(id))
		var row := UiKit.make_hbox(10)
		body.add_child(row)
		var mark := "✔ " if opened else "· "
		var title := UiKit.make_label(mark + String(chapter["title"]), 15,
			UiKit.TEXT_GREEN if opened else UiKit.TEXT_DIM)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		if not opened:
			var need: Array = chapter["needs"]
			row.add_child(UiKit.make_label("нужно: %d вех" % need.size(), 12, UiKit.TEXT_DIM))
	var scroll_body := UiKit.make_vbox(4)
	body.add_child(scroll_body)
	scroll_body.add_child(UiKit.make_label("ПОСЛЕДНИЕ ЗАПИСИ", 16, UiKit.BORDER_AMBER))
	var recent: Array = ChronicleManager.recent(14)
	if recent.is_empty():
		scroll_body.add_child(UiKit.make_label("Журнал пока пуст — начните с первого боя.",
			13, UiKit.TEXT_DIM))
	for entry in recent:
		scroll_body.add_child(UiKit.make_label("%s  ·  %s" % [String(entry.get("day", "")),
			String(entry.get("text", ""))], 13, UiKit.TEXT_MAIN))

func _screen_guild() -> void:
	var body := _open_modal("ГИЛЬДИЯ «%s»" % GuildManager.guild_name.to_upper())
	body.add_child(UiKit.make_label(GuildManager.summary_line(), 17, UiKit.BORDER_GOLD))
	var bar := ProgressBar.new()
	bar.max_value = maxf(1.0, float(GuildManager.xp_to_next()))
	bar.value = float(GuildManager.xp)
	bar.custom_minimum_size = Vector2(500, 20)
	bar.show_percentage = true
	body.add_child(bar)
	body.add_child(UiKit.make_wrapped(
		"Опыт гильдии дают контракты, рейды и поручения. Уровень открывает "
		+ "участников и места в отряде; здания дают постоянные бонусы.",
		14, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_label("Казна гильдии: %d крышек · доход %d/сбор" % [
		GuildManager.gold, GuildManager.daily_income()], 14, UiKit.TEXT_BLUE))
	var gold_row := UiKit.make_hbox(10)
	body.add_child(gold_row)
	var dep := UiKit.make_button("ВНЕСТИ 100", Vector2(200, 48))
	dep.pressed.connect(func() -> void:
		GuildManager.deposit(100)
		open_screen("guild"))
	gold_row.add_child(dep)
	var wd := UiKit.make_button("СНЯТЬ 100", Vector2(200, 48))
	wd.pressed.connect(func() -> void:
		GuildManager.withdraw(100)
		open_screen("guild"))
	gold_row.add_child(wd)
	var inc := UiKit.make_button("СОБРАТЬ ДОХОД", Vector2(240, 48))
	inc.pressed.connect(func() -> void:
		GuildManager.collect_income()
		open_screen("guild"))
	gold_row.add_child(inc)

	body.add_child(UiKit.make_label("УЧАСТНИКИ  %d / %d" % [GuildManager.members.size(),
		GuildManager.population_slots()], 16, UiKit.TEXT_GREEN))
	for m in GuildManager.MEMBERS:
		var joined := GuildManager.has_member(String(m["id"]))
		var row := UiKit.make_hbox(10)
		body.add_child(row)
		row.add_child(UiKit.make_label(("✔ " if joined else "✖ ") + String(m["name"]), 14,
			UiKit.TEXT_MAIN if joined else UiKit.TEXT_DIM))
		row.add_child(UiKit.make_label("%s · %s" % [String(m["role"]), String(m["class"])], 13,
			UiKit.TEXT_DIM))
		var perk := UiKit.make_label(String(m["perk"]) if joined
			else "вступит на уровне %d" % int(m["join_level"]), 13,
			UiKit.TEXT_GREEN if joined else UiKit.TEXT_DIM)
		perk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(perk)

	body.add_child(UiKit.make_label("ЗДАНИЯ ГИЛЬДИИ", 16, UiKit.BORDER_AMBER))
	var grid := UiKit.make_grid(2, 10, 8)
	body.add_child(grid)
	for bid in GuildManager.BUILDINGS.keys():
		var data: Dictionary = GuildManager.BUILDINGS[bid]
		var built := GuildManager.has_building(String(bid))
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.92) if built
			else Color(0.04, 0.04, 0.04, 0.85))
		card.custom_minimum_size = Vector2(430, 130)
		grid.add_child(card)
		var box := UiKit.make_vbox(3)
		card.add_child(box)
		box.add_child(UiKit.make_label(("✔ " if built else "") + String(data["name"]), 15,
			UiKit.TEXT_GREEN if built else UiKit.TEXT_MAIN))
		box.add_child(UiKit.make_wrapped(String(data["effect"]), 12, UiKit.TEXT_DIM))
		if built:
			box.add_child(UiKit.make_label("построено", 12, UiKit.TEXT_GREEN))
		else:
			var costs: Array[String] = []
			for cid in (data["cost"] as Dictionary).keys():
				costs.append("%s x%d" % [_item_name(String(cid)), int(data["cost"][cid])])
			box.add_child(UiKit.make_label(", ".join(PackedStringArray(costs)), 12,
				UiKit.TEXT_MAIN))
			var btn := UiKit.make_button("ПОСТРОИТЬ", Vector2(200, 44))
			btn.disabled = not GuildManager.can_build(String(bid))
			var bid_copy: String = String(bid)
			btn.pressed.connect(func() -> void:
				GuildManager.build(bid_copy)
				open_screen("guild"))
			box.add_child(btn)
	# Рейд — редкое событие. В начале кампании он закрыт, потом — раз в 30 минут.
	var raid_ready := GuildManager.defense_ready()
	var raid_label := "НАЧАТЬ РЕЙД «ОБОРОНА АКИБЫ»" if raid_ready \
		else "РЕЙД: " + GuildManager.cooldown_text().to_upper()
	var raid_btn := UiKit.make_button(raid_label, Vector2(560, 56))
	raid_btn.disabled = not raid_ready
	raid_btn.pressed.connect(func() -> void:
		var raid := get_tree().get_first_node_in_group("raid")
		if raid and raid.has_method("start"):
			if raid.start():
				close_modal()
				open_screen("stats")
		else:
			GameState.log_msg("Рейд проводится в лагере гильдии."))
	body.add_child(raid_btn)
	if not raid_ready:
		body.add_child(UiKit.make_wrapped(
			"Оборона — редкое событие: она открывается по сюжету (2-й уровень "
			+ "гильдии или контракт «Держать строй»), а между рейдами проходит "
			+ "не меньше 30 минут. Автоматически она не начинается.", 13,
			UiKit.TEXT_DIM))

func _screen_dailies() -> void:
	var body := _open_modal("ЕЖЕДНЕВНЫЕ ПОРУЧЕНИЯ")
	FactionManager.ensure_daily()
	body.add_child(UiKit.make_wrapped(
		"Три поручения на сегодня, выбираются по дате. Прогресс копится сам, "
		+ "награда забирается здесь. Каждое даёт 25 репутации своей фракции.",
		14, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_label("Сегодня: %s" % FactionManager.daily_day,
		15, UiKit.BORDER_GOLD))
	for task in FactionManager.active_dailies():
		var id := String(task["id"])
		var progress := int(FactionManager.daily_progress.get(id, 0))
		var need := int(task["need"])
		var claimed := FactionManager.daily_done(id)
		var ready := FactionManager.daily_ready(id)
		var card := UiKit.make_panel(Color(0.05, 0.07, 0.06, 0.94))
		body.add_child(card)
		var row := UiKit.make_hbox(12)
		card.add_child(row)
		var col := UiKit.make_vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var faction_name := String(FactionManager.FACTIONS[String(task["faction"])]["name"])
		col.add_child(UiKit.make_label(String(task["title"]), 16, UiKit.BORDER_GOLD))
		col.add_child(UiKit.make_label("%s · %d / %d%s" % [faction_name, progress, need,
			"  · ВЫПОЛНЕНО" if claimed else ("  · ГОТОВО" if ready else "")], 13,
			UiKit.TEXT_GREEN if ready and not claimed else UiKit.TEXT_DIM))
		var reward: Dictionary = task["reward"]
		var parts: Array[String] = []
		for key in reward.keys():
			parts.append("%s +%d" % [_item_name(String(key)).to_upper(), int(reward[key])])
		col.add_child(UiKit.make_label("Награда: " + ", ".join(PackedStringArray(parts)),
			12, UiKit.TEXT_BLUE))
		var btn := UiKit.make_button("ПОЛУЧЕНО" if claimed else "ЗАБРАТЬ", Vector2(200, 50))
		btn.disabled = claimed or not ready
		btn.pressed.connect(func() -> void:
			FactionManager.claim_daily(id)
			open_screen("dailies"))
		row.add_child(btn)

func _screen_reputation_help() -> void:
	var body := _open_modal("КАК РАСТЁТ РЕПУТАЦИЯ")
	body.add_child(UiKit.make_label("Ранги: " + ", ".join(PackedStringArray(
		FactionManager.RANK_TITLES.map(func(t): return String(t)))), 15, UiKit.BORDER_GOLD))
	body.add_child(UiKit.make_wrapped(
		"Пороги: 0 — чужак, 50 — знакомый, 150 — друг, 300 — союзник.", 14, UiKit.TEXT_DIM))
	for fid in FactionManager.FACTIONS.keys():
		var data: Dictionary = FactionManager.FACTIONS[fid]
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		body.add_child(card)
		var box := UiKit.make_vbox(3)
		card.add_child(box)
		box.add_child(UiKit.make_label(String(data["name"]), 15, UiKit.TEXT_MAIN))
		box.add_child(UiKit.make_wrapped("Как получить: " + String(data["how_to_earn"]), 12,
			UiKit.TEXT_DIM))
		box.add_child(UiKit.make_wrapped("Ранг 1: " + String(data["rank1_bonus"]), 12,
			UiKit.TEXT_GREEN))

func _screen_professions() -> void:
	var body := _open_modal("ПРОФЕССИИ И СПЕЦИАЛИЗАЦИИ")
	for pid in ProfessionManager.TREE.keys():
		var data: Dictionary = ProfessionManager.TREE[pid]
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		body.add_child(card)
		var box := UiKit.make_vbox(4)
		card.add_child(box)
		box.add_child(UiKit.make_label(String(data["name"]), 16, UiKit.BORDER_GOLD))
		box.add_child(UiKit.make_wrapped(String(data["desc"]), 13, UiKit.TEXT_DIM))
		var row := UiKit.make_hbox(10)
		box.add_child(row)
		for sid in (data["specs"] as Dictionary).keys():
			var spec: Dictionary = data["specs"][sid]
			var active: bool = ProfessionManager.profession == pid and ProfessionManager.spec == sid
			var btn := UiKit.make_button(("✔ " if active else "") + String(spec["name"]), Vector2(300, 52))
			btn.disabled = active
			btn.pressed.connect(func() -> void:
				ProfessionManager.set_profession(pid, sid)
				close_modal()
				open_screen("professions"))
			row.add_child(btn)
			row.add_child(UiKit.make_wrapped(String(spec["text"]), 12, UiKit.TEXT_GREEN))

func open_craft(workbench: Node) -> void:
	var body := _open_modal("ВЕРСТАК C.A.M.P.")
	body.add_child(UiKit.make_hint("Крафт доступен у верстака. Нажмите рецепт, чтобы создать предмет."))
	var grid := UiKit.make_grid(3, 12, 10)
	body.add_child(grid)
	for rid in WorkbenchScript.RECIPES.keys():
		var recipe: Dictionary = WorkbenchScript.RECIPES[rid]
		var cost_parts: Array[String] = []
		for cid in (recipe["cost"] as Dictionary).keys():
			cost_parts.append("%s x%d" % [String(cid), int(recipe["cost"][cid])])
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		card.custom_minimum_size = Vector2(300, 130)
		grid.add_child(card)
		var box := UiKit.make_vbox(4)
		card.add_child(box)
		box.add_child(UiKit.make_label(String(recipe["name"]), 16, UiKit.BORDER_GOLD))
		box.add_child(UiKit.make_wrapped(", ".join(PackedStringArray(cost_parts)), 12, UiKit.TEXT_DIM))
		var craft_btn := UiKit.make_button("СОЗДАТЬ", Vector2(260, 48))
		var rid_copy: String = String(rid)
		craft_btn.pressed.connect(func() -> void:
			var bench = workbench
			if bench == null:
				bench = get_tree().get_first_node_in_group("interactable")
			if bench and bench.has_method("craft"):
				bench.craft(rid_copy)
			else:
				_offline_craft(rid_copy)
			close_modal()
			open_craft(workbench))
		box.add_child(craft_btn)
	var upgrades := UiKit.make_hbox(12)
	body.add_child(upgrades)
	var wb := UiKit.make_button("УЛУЧШИТЬ ОРУЖИЕ", Vector2(300, 56))
	wb.pressed.connect(func() -> void:
		_upgrade_gear(workbench, "weapon"))
	upgrades.add_child(wb)
	var ab := UiKit.make_button("УЛУЧШИТЬ БРОНЮ", Vector2(300, 56))
	ab.pressed.connect(func() -> void:
		_upgrade_gear(workbench, "armor"))
	upgrades.add_child(ab)
	var cb := UiKit.make_button("УЛУЧШИТЬ КРАВТ · УР. %d" % int(GameState.equipment.get("craft_level", 1)), Vector2(300, 56))
	cb.disabled = int(GameState.equipment.get("craft_level", 1)) >= 10
	cb.pressed.connect(func() -> void:
		_upgrade_gear(workbench, "craft"))
	upgrades.add_child(cb)
	var recycle := UiKit.make_button("ПЕРЕПЛАВИТЬ МУСОР", Vector2(300, 56))
	recycle.pressed.connect(func() -> void:
		var bench = workbench
		if bench == null:
			bench = get_tree().get_first_node_in_group("interactable")
		if bench and bench.has_method("recycle_junk"):
			bench.recycle_junk()
		close_modal()
		open_craft(workbench))
	upgrades.add_child(recycle)

func _upgrade_gear(workbench: Node, kind: String) -> void:
	var bench = workbench
	if bench == null:
		for node in get_tree().get_nodes_in_group("interactable"):
			if node.has_method("upgrade_gear"):
				bench = node
				break
	if bench and bench.has_method("upgrade_gear"):
		bench.upgrade_gear(kind)
	close_modal()
	open_craft(workbench)

func _offline_craft(rid: String) -> void:
	var recipe: Dictionary = WorkbenchScript.RECIPES.get(rid, {})
	if recipe.is_empty():
		return
	if GameState.spend_items(recipe["cost"]):
		for id in (recipe["give"] as Dictionary).keys():
			GameState.add_item(id, int(recipe["give"][id]))
		GameState.log_msg("Создано: %s." % String(recipe["name"]))

func _screen_settings() -> void:
	var body := _open_modal("НАСТРОЙКИ")
	_add_slider(body, "Общая громкость", "master", 0.0, 1.0, 0.05)
	_add_slider(body, "Музыка", "music", 0.0, 1.0, 0.05)
	_add_check(body, "Процедурная музыка включена", "music_on")
	_add_slider(body, "Звуки", "sfx", 0.0, 1.0, 0.05)
	_add_slider(body, "Чувствительность", "sensitivity", 0.3, 3.0, 0.1)
	_add_check(body, "Показывать FPS", "show_fps")
	_add_check(body, "Стик слева/снизу: левша", "lefty")
	_add_check(body, "Автонаведение огня", "auto_aim")
	_add_check(body, "Вибрация при уроне", "vibration")
	_add_check(body, "LOD теней (экономия GPU)", "shadow_lod")
	_add_option(body, "Графика", "quality", ["АВТО", "ВЫСОКАЯ", "СРЕДНЯЯ", "НИЗКАЯ"])
	_add_option(body, "Потолок FPS", "fps_limit", ["60 (плавно)", "30 (батарея)", "БЕЗ ПРЕДЕЛА"],
		[60, 30, 0])
	_add_option(body, "Разрешение 3D", "render_scale", ["100%", "85%", "70%", "50%"],
		[100, 85, 70, 50])
	_add_slider(body, "Масштаб HUD", "hud_scale", 0.8, 1.4, 0.1)
	var diff_row := UiKit.make_hbox(12)
	body.add_child(diff_row)
	var diff_label := UiKit.make_label("Сложность: %s" % DifficultyManager.label(), 14,
		UiKit.TEXT_MAIN)
	diff_label.custom_minimum_size.x = 320
	diff_row.add_child(diff_label)
	var diff_btn := UiKit.make_button("СМЕНИТЬ", Vector2(240, 46))
	diff_btn.pressed.connect(func() -> void:
		DifficultyManager.cycle()
		open_screen("settings"))
	diff_row.add_child(diff_btn)
	body.add_child(UiKit.make_wrapped(String(DifficultyManager.data()["desc"]), 12, UiKit.TEXT_DIM))
	body.add_child(UiKit.make_hint("Дата и время сохранения: %s" % Time.get_datetime_string_from_system()))
	var row := UiKit.make_hbox(10)
	body.add_child(row)
	var save := UiKit.make_button("СОХРАНИТЬ (слот 0)", Vector2(300, 54))
	save.pressed.connect(func() -> void: SaveManager.save_to_slot(0))
	row.add_child(save)
	var load_btn := UiKit.make_button("ЗАГРУЗИТЬ (слот 0)", Vector2(300, 54))
	load_btn.pressed.connect(func() -> void: SaveManager.load_from_slot(0))
	row.add_child(load_btn)
	var menu := UiKit.make_button("В ГЛАВНОЕ МЕНЮ", Vector2(300, 54))
	menu.pressed.connect(func() -> void:
		close_modal()
		SaveManager.save_to_slot(0)
		get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn"))
	row.add_child(menu)

func _screen_save() -> void:
	var body := _open_modal("СОХРАНЕНИЯ")
	for slot in range(SaveManager.MAX_SLOTS):
		var meta := SaveManager.slot_meta(slot)
		var card := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.9))
		body.add_child(card)
		var row := UiKit.make_hbox(12)
		card.add_child(row)
		var info := UiKit.make_vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UiKit.make_label("Слот %d%s" % [slot, " (авто)" if slot == 0 else ""],
			15, UiKit.BORDER_GOLD))
		info.add_child(UiKit.make_label(
			"пусто" if meta.is_empty() else "%s · ур.%d · %s" % [
				String(meta.get("nickname", "")), int(meta.get("level", 1)),
				String(meta.get("saved_at", ""))], 12, UiKit.TEXT_DIM))
		var s := UiKit.make_button("СОХРАНИТЬ", Vector2(180, 50))
		var slot_copy := slot
		s.pressed.connect(func() -> void: SaveManager.save_to_slot(slot_copy))
		row.add_child(s)
		var l := UiKit.make_button("ЗАГРУЗИТЬ", Vector2(180, 50))
		l.disabled = meta.is_empty()
		l.pressed.connect(func() -> void: SaveManager.load_from_slot(slot_copy))
		row.add_child(l)

func _add_slider(parent: Node, title: String, key: String, min_v: float, max_v: float, step: float) -> void:
	var row := UiKit.make_hbox(12)
	parent.add_child(row)
	var label := UiKit.make_label(title, 14, UiKit.TEXT_MAIN)
	label.custom_minimum_size.x = 320
	row.add_child(label)
	var slider := UiKit.make_slider(min_v, max_v, step, float(ProfileManager.settings.get(key, 1.0)))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void:
		ProfileManager.set_setting(key, value))
	row.add_child(slider)

## Кнопка-переключатель для списка значений (как дискретный слайдер).
## Если передан raw_values — в настройку пишется именно значение из него,
## а подпись берётся из values (например «30 (батарея)» -> 30).
func _add_option(parent: Node, title: String, key: String, values: Array,
		raw_values: Array = []) -> void:
	var row := UiKit.make_hbox(12)
	parent.add_child(row)
	var label := UiKit.make_label(title, 14, UiKit.TEXT_MAIN)
	label.custom_minimum_size.x = 320
	row.add_child(label)
	var raw: Array = raw_values if raw_values.size() == values.size() else []
	var current: int = int(ProfileManager.settings.get(key, 0))
	var idx := 0
	if raw.is_empty():
		idx = clampi(current, 0, values.size() - 1)
	else:
		idx = maxi(0, raw.find(current))
	var btn := UiKit.make_button(String(values[idx]), Vector2(240, 46))
	btn.pressed.connect(func() -> void:
		var next := (idx + 1) % values.size()
		idx = next
		ProfileManager.set_setting(key, int(raw[next]) if not raw.is_empty() else next)
		btn.text = String(values[next]))
	row.add_child(btn)
	row.add_child(UiKit.make_label("нажмите, чтобы сменить", 11, UiKit.TEXT_DIM))

func _add_check(parent: Node, title: String, key: String) -> void:
	var check := UiKit.make_check(title, bool(ProfileManager.settings.get(key, false)))
	check.toggled.connect(func(pressed: bool) -> void:
		ProfileManager.set_setting(key, pressed))
	parent.add_child(check)

# ---------------------------------------------------------------- пауза

func _toggle_pause() -> void:
	if pause_layer:
		_resume()
		return
	get_tree().paused = true
	_screens_visible = true
	pause_layer = ColorRect.new()
	UiKit.style_overlay(pause_layer)
	root.add_child(pause_layer)
	var panel := UiKit.make_panel(Color(0.05, 0.06, 0.05, 0.97))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = -330.0
	panel.offset_bottom = 330.0
	pause_layer.add_child(panel)
	var margin := UiKit.make_margin(20, 20, 16, 16)
	panel.add_child(margin)
	var box := UiKit.make_vbox(8)
	margin.add_child(box)
	box.add_child(UiKit.make_title("ПАУЗА", 30))
	box.add_child(UiKit.make_label("%s · %s · ур.%d" % [GameState.player_name,
		GameState.main_class, GameState.level], 14, UiKit.TEXT_DIM))
	box.add_child(UiKit.make_separator())
	var scroll := UiKit.make_scroll()
	box.add_child(scroll)
	var buttons := UiKit.make_vbox(6)
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(buttons)
	var entries := [
		["ПРОДОЛЖИТЬ", _resume],
		["КАРТА", func() -> void: _from_pause("map")],
		["ИНВЕНТАРЬ", func() -> void: _from_pause("inventory")],
		["ПЕРСОНАЖ", func() -> void: _from_pause("character")],
		["НАВЫКИ", func() -> void: _from_pause("skills")],
		["КОДЕКС", func() -> void: _from_pause("codex")],
		["ФРАКЦИИ", func() -> void: _from_pause("factions")],
		["ПРОФЕССИИ", func() -> void: _from_pause("professions")],
		["ЗАДАНИЯ", func() -> void: _from_pause("quests")],
		["СТРОЙКА C.A.M.P.", func() -> void: _from_pause("build")],
		["НАПАРНИК", func() -> void: _from_pause("companion")],
		["ПЕРКИ", func() -> void: _from_pause("perks")],
		["ТОРГОВЕЦ", func() -> void: _from_pause("trader")],
		["ГИЛЬДИЯ", func() -> void: _from_pause("guild")],
		["ОРУЖИЕ", func() -> void: _from_pause("weapons")],
		["РАЗВИТИЕ", func() -> void: _from_pause("progress")],
		["ЖУРНАЛ", func() -> void: _from_pause("chronicle")],
		["СТАТИСТИКА", func() -> void: _from_pause("stats")],
		["ПОРУЧЕНИЯ", func() -> void: _from_pause("dailies")],
		["КРАФТ", func() -> void: _from_pause("craft")],
		["СОХРАНЕНИЯ", func() -> void: _from_pause("save")],
		["НАСТРОЙКИ", func() -> void: _from_pause("settings")],
		["В ГЛАВНОЕ МЕНЮ", _to_menu],
	]
	for item in entries:
		var b := UiKit.make_button(String(item[0]), Vector2(420, 52))
		b.add_theme_font_size_override("font_size", UiKit.fs(15))
		b.pressed.connect(item[1])
		buttons.add_child(b)

func _from_pause(screen_id: String) -> void:
	_resume()
	open_screen(screen_id)

func _resume() -> void:
	if pause_layer:
		pause_layer.queue_free()
		pause_layer = null
	_screens_visible = false
	get_tree().paused = false

func _to_menu() -> void:
	_resume()
	SaveManager.save_to_slot(0)
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
