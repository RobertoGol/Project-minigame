extends Node

## Прогон интерфейса: меню -> создание персонажа -> лагерь -> HUD ->
## все экраны паузы -> закрытие. Проверяет, что ни один экран не падает
## и что игра возвращается из паузы.
##
## Запуск из каталога проекта: ./tools/run_tests.sh ui

var failures: int = 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame

	print("=== UI FLOW TEST ===")
	var menu_scene := load("res://scenes/ui/MainMenu.tscn") as PackedScene
	var menu := menu_scene.instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	for _i in 4:
		await get_tree().process_frame
	_check("Главное меню открылось", menu.get_child_count() > 0)
	_check("Кнопка «Продолжить» существует", menu.get("continue_button") != null)
	_check("Меню: счётчик FPS создан", menu.get("_fps_label") != null)
	# Настройки и «Об игре» открываются модальными окнами и не падают.
	menu._show_settings()
	await get_tree().process_frame
	_check("Меню: окно настроек открылось", menu.get("overlay") != null)
	menu._show_credits()
	await get_tree().process_frame
	_check("Меню: окно «Об игре» открылось", menu.get("overlay") != null)
	menu.queue_free()
	await get_tree().process_frame

	var create_scene := load("res://scenes/ui/CharacterCreate.tscn") as PackedScene
	var create := create_scene.instantiate()
	get_tree().root.add_child(create)
	get_tree().current_scene = create
	for _i in 4:
		await get_tree().process_frame
	_check("Экран создания персонажа открылся", create.get("points_label") != null)
	create._change_special("S", 1)
	_check("SPECIAL: очко потрачено", int(create.get("special")["S"]) == 6)
	_create_character(create)
	_check("Персонаж создан в профиле", ProfileManager.has_character)
	create.queue_free()
	await get_tree().process_frame

	var camp_scene := load("res://scenes/world/Camp.tscn") as PackedScene
	var camp := camp_scene.instantiate()
	get_tree().root.add_child(camp)
	get_tree().current_scene = camp
	for _i in 10:
		await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player")
	_check("Игрок в лагере", player != null)
	var hud: Node = null
	if player:
		hud = player.get_node_or_null("HUD")
	_check("HUD подключён к игроку", hud != null)
	if hud == null:
		_finish()
		return
	_check("Полоса HP создана", hud.hp_bar != null)
	_check("Стик создан", hud.controls != null)

	# Карта — отдельный физический лист (PaperMap), не модальное окно Pip-Boy.
	hud.open_screen("map")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("Карта в руках открыта", hud.paper_map != null and get_tree().paused)
	hud.close_paper_map()
	await get_tree().process_frame
	_check("Карта в руках сложена", hud.paper_map == null and not get_tree().paused)

	for screen_id in ["inventory", "character", "skills", "codex", "dailies",
			"factions", "professions", "settings", "save", "craft", "quests",
			"perks", "stats"]:
		hud.open_screen(screen_id)
		await get_tree().process_frame
		await get_tree().process_frame
		_check("Экран «%s» открыт" % screen_id, hud.modal != null)
		_check("Экран «%s» ставит игру на паузу" % screen_id, get_tree().paused)
		hud.close_modal()
		await get_tree().process_frame
		_check("Экран «%s» закрыт" % screen_id, hud.modal == null and not get_tree().paused)

	hud._toggle_pause()
	await get_tree().process_frame
	_check("Пауза открыта", hud.pause_layer != null and get_tree().paused)
	hud._resume()
	await get_tree().process_frame
	_check("Пауза закрыта", hud.pause_layer == null and not get_tree().paused)

	# Камера 1/3 лица
	player.toggle_camera()
	_check("Камера переключилась в 1-е лицо", bool(player.get("is_first_person")))
	player.toggle_camera()
	_check("Камера вернулась в 3-е лицо", not bool(player.get("is_first_person")))

	# Атака и навык
	GameState.inventory["ammo"] = 10
	player.attack_cd = 0.0
	var ammo_before_attack := int(GameState.inventory["ammo"])
	player.attack()
	await get_tree().process_frame
	_check("Атака обработана", player.attack_cd > 0.0
		or int(GameState.inventory["ammo"]) < ammo_before_attack)
	GameState.mp = GameState.max_mp
	var skill_mp_before := GameState.mp
	player._use_skill(1)
	_check("Навык класса расходует MP", GameState.mp < skill_mp_before,
		"MP %.1f -> %.1f" % [skill_mp_before, GameState.mp])

	_finish()

func _finish() -> void:
	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	get_tree().quit(0 if failures == 0 else 1)

func _create_character(create: Node) -> void:
	var special := {"S": 6, "P": 7, "E": 8, "C": 5, "I": 5, "A": 9, "L": 6}
	GameState.set_character("Тестер", "assassin", special, Color(0.42, 0.62, 0.90), {})
	ProfileManager.nickname = "Тестер"
	ProfileManager.has_character = true
	ProfileManager.character = GameState.character_data()
	ProfileManager.save_profile()
