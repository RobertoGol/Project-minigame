extends SceneTree

# Проверка игрового цикла: урон, лут, крафт, V.A.T.S., транспорт, выживание,
# опыт/уровни, использование стимпака и радавейна.
# Запуск: godot --headless --path . --script res://tools/GameplayTest.gd

var failures: int = 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _initialize() -> void:
	var gs = root.get_node_or_null("GameState")
	var sm = root.get_node_or_null("SurvivalManager")
	var vats = root.get_node_or_null("VatsManager")

	var packed: PackedScene = load("res://scenes/locations/Camp.tscn")
	var camp := packed.instantiate()
	root.add_child(camp)
	current_scene = camp
	await process_frame
	await process_frame
	await process_frame

	var player := get_first_node_in_group("player") as Node3D
	var enemies := get_nodes_in_group("enemies")
	var loots: Array = []
	var workbenches: Array = []
	var vehicles: Array = []
	for n in get_nodes_in_group("interactable"):
		var scr = n.get_script()
		var path := String(scr.resource_path) if scr else ""
		if path.ends_with("LootItem.gd"):
			loots.append(n)
		elif path.ends_with("Workbench.gd"):
			workbenches.append(n)
		elif path.ends_with("VehicleBase.gd"):
			vehicles.append(n)

	print("=== GAMEPLAY TEST ===")
	_check("Игрок существует", player != null)
	_check("Враги заспавнены (>=3)", enemies.size() >= 3, "count=" + str(enemies.size()))
	_check("Лут заспавнен", loots.size() >= 2, "count=" + str(loots.size()))
	_check("Верстак заспавнен", workbenches.size() >= 1)
	_check("Транспорт заспавнен (4)", vehicles.size() >= 4, "count=" + str(vehicles.size()))
	_check("Задание зарегистрировало врагов", gs.enemies_total >= 3, "total=" + str(gs.enemies_total))

	# --- урон и смерть врага
	if enemies.size() > 0:
		var enemy: Node = enemies[0]
		var scrap_before: int = gs.inventory["scrap"]
		var xp_before: int = gs.xp
		enemy.take_damage(1000.0, "torso")
		await process_frame
		_check("Враг убит и убран", not is_instance_valid(enemy))
		_check("Хлам за убийство начислен", gs.inventory["scrap"] > scrap_before,
			"was=%d now=%d" % [scrap_before, gs.inventory["scrap"]])
		_check("Опыт за убийство начислен", gs.xp > xp_before or gs.level > 1,
			"xp=%d lvl=%d" % [gs.xp, gs.level])
		_check("Счётчик задания вырос", gs.enemies_defeated >= 1,
			"defeated=" + str(gs.enemies_defeated))

	# --- подбор лута
	if loots.size() > 0:
		var loot: Node3D = loots[0]
		var scrap_before: int = gs.inventory["scrap"]
		var ammo_before: int = gs.inventory["ammo"]
		loot.interact(player)
		await process_frame
		_check("Лут поднят (хлам)", gs.inventory["scrap"] > scrap_before)
		_check("Лут поднят (патроны)", gs.inventory["ammo"] > ammo_before)

	# --- крафт на верстаке
	if workbenches.size() > 0:
		gs.inventory["scrap"] = 20
		var stim_before: int = gs.inventory["stimpak"]
		var ammo_before: int = gs.inventory["ammo"]
		workbenches[0].interact(player)
		_check("Крафт списал хлам (20 -> 15)", gs.inventory["scrap"] == 15,
			"scrap=" + str(gs.inventory["scrap"]))
		_check("Крафт дал стимпак", gs.inventory["stimpak"] == stim_before + 1)
		_check("Крафт дал патроны", gs.inventory["ammo"] == ammo_before + 15)

	# --- V.A.T.S.
	gs.ap = 100.0
	gs.inventory["ammo"] = 40
	var target := enemies[0] if enemies.size() > 0 else null
	if is_instance_valid(target):
		vats.toggle_vats(target as Node3D)
		_check("V.A.T.S. включён", vats.is_active)
		vats.cycle_part()
		_check("Часть тела переключена", vats.selected_part != "torso")
		var ammo_before: int = gs.inventory["ammo"]
		vats.execute_shot(player.global_position)
		_check("V.A.T.S. потратил патрон", gs.inventory["ammo"] == ammo_before - 1,
			"ammo=" + str(gs.inventory["ammo"]))
		vats.toggle_vats(null)
		_check("V.A.T.S. выключен", not vats.is_active)

	# --- лечение и радиация
	gs.hp = 10.0
	gs.inventory["stimpak"] = 2
	gs.use_stimpak()
	_check("Стимпак лечит", gs.hp > 10.0, "hp=" + str(gs.hp))
	_check("Стимпак израсходован", gs.inventory["stimpak"] == 1)
	gs.rads = 50.0
	gs.inventory["radaway"] = 1
	gs.use_radaway()
	_check("Радавейн снимает радиацию", gs.rads < 50.0, "rads=" + str(gs.rads))

	# --- опыт и уровень
	var lvl_before: int = gs.level
	gs.add_xp(gs.xp_to_next)
	_check("Повышение уровня работает", gs.level == lvl_before + 1,
		"lvl=%d" % gs.level)

	# --- транспорт
	if vehicles.size() > 0:
		var veh: Node3D = vehicles[0]
		veh.interact(player)
		_check("Игрок сел в транспорт", gs.active_vehicle == veh)
		_check("Игрок скрыт в транспорте", not player.visible)
		player._handle_interact()
		_check("Игрок вышел из транспорта", gs.active_vehicle == null)
		_check("Игрок снова видим", player.visible)

	# --- выживание
	var hunger_before: float = gs.hunger
	sm._process(1.0)
	_check("Голод убывает", gs.hunger < hunger_before,
		"%.2f -> %.2f" % [hunger_before, gs.hunger])

	# --- сохранение и загрузка
	gs.level = 3
	gs.hp = 42.0
	gs.inventory["scrap"] = 77
	gs.save_game()
	gs.level = 1
	gs.hp = 1.0
	gs.inventory["scrap"] = 0
	var loaded: bool = gs.load_game()
	_check("Сохранение/загрузка работает",
		loaded and gs.level == 3 and int(gs.inventory["scrap"]) == 77 and gs.hp == 42.0,
		"lvl=%d scrap=%d hp=%.0f" % [gs.level, int(gs.inventory["scrap"]), gs.hp])

	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	quit(0 if failures == 0 else 1)
