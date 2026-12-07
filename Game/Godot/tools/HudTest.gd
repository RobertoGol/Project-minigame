extends SceneTree

# Проверка внутриигровых экранов HUD: карта, инвентарь, навыки, персонаж,
# задания, настройки, пауза и горячие клавиши.
# Запуск: godot --headless --path . --script res://tools/HudTest.gd

var failures: int = 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _action(name: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/locations/Camp.tscn")
	var camp := packed.instantiate()
	root.add_child(camp)
	current_scene = camp
	for _i in 5:
		await process_frame

	var player := get_first_node_in_group("player")
	_check("Игрок найден", player != null)
	if player == null:
		quit(1)
		return
	var hud = player.get_node_or_null("HUD")
	_check("HUD найден", hud != null)
	if hud == null:
		quit(1)
		return

	print("=== HUD TEST ===")
	_check("Экраны изначально скрыты", not hud.screens_overlay.visible)
	_check("Подсказка управления содержит карту", String(hud.controls_label.text).contains("M — карта"))

	for screen_id in ["map", "inventory", "skills", "character", "quests", "settings"]:
		hud._open_screen(screen_id)
		await process_frame
		_check("Экран «%s» открыт" % screen_id,
			hud.screens_overlay.visible and hud.current_screen == screen_id)
		_check("Экран «%s» на паузе" % screen_id, paused)
		_check("Экран «%s» заполнен" % screen_id, hud.screen_body.get_child_count() > 0,
			"children=" + str(hud.screen_body.get_child_count()))
		_check("Экран «%s» имеет заголовок" % screen_id,
			String(hud.screen_title_label.text) != "")
		hud._close_screen()
		await process_frame
		_check("Экран «%s» закрыт" % screen_id,
			not hud.screens_overlay.visible and not paused)

	hud._unhandled_input(_action("open_map"))
	await process_frame
	_check("Горячая клавиша открывает карту", hud.screens_overlay.visible and hud.current_screen == "map")
	hud._unhandled_input(_action("pause"))
	await process_frame
	_check("Esc закрывает экран", not hud.screens_overlay.visible and not paused)

	hud._toggle_pause()
	await process_frame
	_check("Пауза открывается", hud.pause_overlay.visible and paused)
	hud._resume_game()
	await process_frame
	_check("Пауза закрывается", not hud.pause_overlay.visible and not paused)

	# Карта содержит динамический размер и легенду
	hud._open_screen("map")
	await process_frame
	var map_node = hud.screen_body.get_child(0)
	_check("Карта создана", map_node != null)
	if map_node:
		_check("Карта имеет высоту", map_node.custom_minimum_size.y >= 290.0,
			str(map_node.custom_minimum_size))
	hud._close_screen()
	await process_frame

	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	quit(0 if failures == 0 else 1)
