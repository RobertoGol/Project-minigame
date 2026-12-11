extends Node

## Проверка игрового цикла на реальной сцене Camp.tscn:
## враги, лут, крафт, V.A.T.S., лечение, выживание, транспорт, оборона базы,
## сохранение/загрузка.
##
## Запуск из каталога проекта: ./tools/run_tests.sh gameplay

var failures: int = 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _ready() -> void:
	var watchdog := get_tree().create_timer(30.0)
	watchdog.timeout.connect(_on_test_timeout)
	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/world/Camp.tscn")
	var camp := packed.instantiate()
	get_tree().root.add_child(camp)
	get_tree().current_scene = camp
	for _i in 8:
		await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var enemies := get_tree().get_nodes_in_group("enemies")
	var loots: Array = []
	var benches: Array = []
	var vehicles: Array = []
	for n in get_tree().get_nodes_in_group("interactable"):
		var path := _script_path(n)
		if path.ends_with("LootItem.gd"):
			loots.append(n)
		elif path.ends_with("Workbench.gd"):
			benches.append(n)
		elif path.ends_with("VehicleBase.gd") or path.ends_with("Heli.gd"):
			vehicles.append(n)

	print("=== GAMEPLAY TEST (Акиба: Край земли) ===")
	_check("Игрок существует", player != null)
	_check("Враги заспавнены (>=5)", enemies.size() >= 5, "count=%d" % enemies.size())
	_check("Лут заспавнен", loots.size() >= 5, "count=%d" % loots.size())
	_check("Верстак заспавнен", benches.size() >= 1)
	_check("Транспорт заспавнен (машина + вертолёт)", vehicles.size() >= 2, "count=%d" % vehicles.size())
	_check("Задание зарегистрировало врагов", GameState.enemies_total >= 5,
		"total=%d" % GameState.enemies_total)

	# --- урон и смерть
	# Отдельная цель вне радиуса союзников: исключаем случай, когда напарники
	# успевают выбрать/убить первый элемент группы до прямого вызова теста.
	print("[GameplayTest] stage=loading probe script; enemy_group_count=%d" % get_tree().get_nodes_in_group("enemies").size())
	var enemy_script: Script = load("res://scenes/enemies/Enemy.gd")
	print("[GameplayTest] probe script loaded=%s" % str(enemy_script != null))
	if enemy_script != null:
		print("[GameplayTest] probe can_instantiate=%s base=%s" % [
			str(enemy_script.can_instantiate()), enemy_script.get_instance_base_type()])
	var enemy: Node3D = enemy_script.new() as Node3D
	print("[GameplayTest] probe instance created=%s" % str(enemy != null))
	enemy.set("enemy_id", "scorched")
	enemy.add_to_group("gameplay_test_trace")
	enemy.name = "GameplayKillProbe"
	enemy.position = Vector3(40.0, 0.2, 40.0)
	print("[GameplayTest] adding probe to camp")
	camp.add_child(enemy)
	print("[GameplayTest] probe added; awaiting frame")
	await get_tree().process_frame
	print("[GameplayTest] probe frame resumed")
	print("[GameplayTest] probe=%s name=%s trace=%s hp=%.1f" % [
		String(enemy.get_script().resource_path), String(enemy.name),
		str(enemy.is_in_group("gameplay_test_trace")),
		float(enemy.get("hp"))])
	var scrap_before := int(GameState.inventory["scrap"])
	var xp_before := GameState.xp
	var defeats_before := GameState.enemies_defeated
	enemy.take_damage(1000.0, "head")
	await get_tree().process_frame
	_check("Враг убит и удалён", not is_instance_valid(enemy),
		"hp=%s queued=%s" % [str(enemy.get("hp")) if is_instance_valid(enemy) else "freed",
			str(enemy.is_queued_for_deletion()) if is_instance_valid(enemy) else "false"])
	_check("Хлам за убийство", int(GameState.inventory["scrap"]) > scrap_before)
	_check("Опыт за убийство", GameState.xp > xp_before)
	_check("Счётчик задания вырос", GameState.enemies_defeated > defeats_before)

	# --- лут
	if loots.size() > 0:
		var loot: Node3D = loots[0]
		var scrap := int(GameState.inventory["scrap"])
		var ammo := int(GameState.inventory["ammo"])
		loot.interact(player)
		await get_tree().process_frame
		_check("Лут: хлам", int(GameState.inventory["scrap"]) > scrap)
		_check("Лут: патроны", int(GameState.inventory["ammo"]) > ammo)

	# --- крафт
	if benches.size() > 0:
		var bench: Node = benches[0]
		GameState.inventory["scrap"] = 30
		GameState.inventory["circuits"] = 10
		var stim := int(GameState.inventory["stimpak"])
		_check("Крафт стимпака", bench.craft("stimpak") and int(GameState.inventory["stimpak"]) == stim + 1)
		var wlvl := int(GameState.equipment["weapon_lvl"])
		_check("Улучшение оружия", bench.upgrade_gear("weapon")
			and int(GameState.equipment["weapon_lvl"]) == wlvl + 1)

	# --- V.A.T.S.
	GameState.ap = 100.0
	GameState.inventory["ammo"] = 40
	var target: Node3D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			target = e
			break
	if target:
		VatsManager.toggle_vats(target)
		_check("V.A.T.S. включён", VatsManager.is_active)
		VatsManager.cycle_part()
		_check("Часть тела переключена", VatsManager.selected_part != "torso")
		var ammo_before := int(GameState.inventory["ammo"])
		VatsManager.execute_shot(player.global_position)
		_check("V.A.T.S. потратил патрон", int(GameState.inventory["ammo"]) == ammo_before - 1)
		VatsManager.toggle_vats(null)

	# --- лечение / радиация
	GameState.hp = 10.0
	GameState.inventory["stimpak"] = 2
	GameState.use_stimpak()
	_check("Стимпак лечит", GameState.hp > 10.0, "hp=%.0f" % GameState.hp)
	GameState.rads = 50.0
	GameState.inventory["radaway"] = 1
	GameState.use_radaway()
	_check("Радавейн снимает радиацию", GameState.rads < 50.0)

	# --- радиация режет максимум HP (Fallout 76)
	GameState.rads = 40.0
	_check("Радиация снижает максимум HP",
		GameState.effective_max_hp() < GameState.max_hp)

	# --- выживание (тик раз в секунду)
	var hunger := GameState.hunger
	SurvivalManager._tick()
	_check("Голод убывает за тик", GameState.hunger < hunger)

	# --- транспорт
	if vehicles.size() > 0:
		var veh: Node3D = vehicles[0]
		veh.interact(player)
		_check("Игрок сел в транспорт", GameState.active_vehicle == veh)
		_check("Модель игрока скрыта", not player.get("visual").visible)
		player.handle_interact()
		_check("Игрок вышел из транспорта", GameState.active_vehicle == null)

	# --- оборона базы (редкое событие: запускается вручную, не с ядра)
	var core = get_tree().get_first_node_in_group("camp_core")
	_check("Ядро C.A.M.P. существует", core != null)
	var director = get_tree().get_first_node_in_group("camp_defense")
	_check("Директор лагеря существует", director != null)
	if director:
		# В начале игры оборона закрыта — это проверяем отдельно.
		_check("Оборона в начале игры закрыта", GuildManager.defense_locked())
		GuildManager.unlock_defense()
		director.start_defense(player)
		_check("Оборона лагеря запущена вручную",
			director != null and director.is_defense_active())

	# --- сохранение / загрузка
	GameState.level = 4
	GameState.hp = 42.0
	GameState.inventory["scrap"] = 77
	SaveManager.save_to_slot(1)
	GameState.level = 1
	GameState.hp = 1.0
	GameState.inventory["scrap"] = 0
	var ok := SaveManager.load_from_slot(1)
	_check("Сохранение/загрузка слота", ok and GameState.level == 4
		and int(GameState.inventory["scrap"]) == 77, "lvl=%d scrap=%d" % [
			GameState.level, int(GameState.inventory["scrap"])])

	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	get_tree().quit(0 if failures == 0 else 1)

func _on_test_timeout() -> void:
	print("=== RESULT: FAIL (GameplayTest timed out after 30 seconds) ===")
	get_tree().quit(2)

func _script_path(node: Node) -> String:
	var script = node.get_script()
	if script == null:
		return ""
	return String(script.resource_path)
