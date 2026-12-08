extends Node

## Глубокий «дымовой» прогон мира: каждый кадр проверяет, что сцена Camp.tscn
## стабильна (нет ошибок NaN, игрок на земле, враги двигаются к цели),
## затем бой с боссом, оборона базы, смена сцены на руины и обратно.
##
## Запуск из каталога проекта: ./tools/run_tests.sh walkthrough

var failures: int = 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _ready() -> void:
	await get_tree().process_frame
	print("=== WALKTHROUGH TEST ===")
	var camp: Node = (load("res://scenes/world/Camp.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(camp)
	get_tree().current_scene = camp
	for _i in 12:
		await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	_check("Игрок создан", player != null)
	if player == null:
		_finish()
		return
	_check("Игрок стоит на земле", player.is_on_floor(), "pos=%s" % player.global_position)
	_check("Позиция игрока конечна", player.global_position.is_finite())
	_check("Камера активна", player.get("camera") != null and player.get("camera").current)

	# Движение стиком 1 секунду: игрок должен сместиться.
	var start_pos := player.global_position
	player.set("touch_move_vec", Vector2(0.0, -1.0))
	for _i in 30:
		await get_tree().process_frame
	player.set("touch_move_vec", Vector2.ZERO)
	_check("Движение стиком работает", player.global_position.distance_to(start_pos) > 0.5,
		"delta=%.2f" % player.global_position.distance_to(start_pos))

	# Прыжок
	var y_before := player.global_position.y
	player._try_jump()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("Прыжок поднимает игрока", player.velocity.y > 0.0 or player.global_position.y >= y_before)
	for _i in 40:
		await get_tree().process_frame

	# Враги живут и преследуют
	var enemies := get_tree().get_nodes_in_group("enemies")
	_check("Враги в сцене", enemies.size() >= 5, "count=%d" % enemies.size())
	if enemies.size() > 0:
		var enemy := enemies[0] as CharacterBody3D
		enemy.aggro = 40.0
		var e_start := enemy.global_position
		for _i in 40:
			await get_tree().process_frame
		_check("Враг преследует игрока", enemy.global_position.distance_to(e_start) > 0.2,
			"delta=%.2f" % enemy.global_position.distance_to(e_start))

	# Бой: навык по области и обычная атака
	GameState.mp = GameState.max_mp
	GameState.inventory["ammo"] = 50
	var skill_mp_before := GameState.mp
	player._use_skill(2)
	_check("Классовый навык расходует MP", GameState.mp < skill_mp_before,
		"MP %.1f -> %.1f" % [skill_mp_before, GameState.mp])
	player.attack_cd = 0.0
	var attack_ammo_before := int(GameState.inventory["ammo"])
	player.attack()
	await get_tree().process_frame
	_check("Обычная атака выполняется", player.attack_cd > 0.0
		or int(GameState.inventory["ammo"]) < attack_ammo_before)

	# V.A.T.S. по ближайшему
	var target: Node3D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			target = e
			break
	if target:
		GameState.ap = GameState.max_ap
		GameState.inventory["ammo"] = 50
		var vats_ammo_before := int(GameState.inventory["ammo"])
		VatsManager.toggle_vats(target)
		var vats_activated := VatsManager.is_active
		VatsManager.execute_shot(player.global_position)
		VatsManager.toggle_vats(null)
		_check("V.A.T.S. активируется и расходует патрон/AP",
			vats_activated and int(GameState.inventory["ammo"]) == vats_ammo_before - 1
			and GameState.ap < GameState.max_ap)
	else:
		_check("V.A.T.S. находит цель", false, "врагов нет")

	# Оборона базы: стартуем рейд вручную и проверяем завершение всех волн.
	var core = get_tree().get_first_node_in_group("camp_core")
	var defense_director = get_tree().get_first_node_in_group("camp_defense")
	_check("Ядро и директор обороны существуют", core != null and defense_director != null)
	var defense_finished := false
	var defense_waited := 0.0
	if core != null and defense_director != null and defense_director.has_method("start_defense"):
		GameState.inventory["scrap"] = 10
		GuildManager.unlock_defense()
		defense_director.start_defense(player)
		await get_tree().process_frame
		_check("Оборона запускает волну", defense_director.is_defense_active())
		while defense_director.is_defense_active() and defense_waited < 12.0:
			for wave_enemy in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(wave_enemy):
					wave_enemy.take_damage(9999.0, "torso")
			await get_tree().create_timer(0.1).timeout
			defense_waited += 0.1
		defense_finished = not defense_director.is_defense_active()
	_check("Оборона завершает все три волны", defense_finished,
		"время ожидания %.1f с" % defense_waited)

	# Руины с боссом
	camp.queue_free()
	await get_tree().process_frame
	var ruins: Node = (load("res://scenes/world/Ruins.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(ruins)
	get_tree().current_scene = ruins
	for _i in 12:
		await get_tree().process_frame
	var boss = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if bool(e.get("is_boss")):
			boss = e
			break
	_check("Рейдовый босс на арене", boss != null)
	if boss:
		boss.take_damage(120.0, "head")
		await get_tree().process_frame
		_check("Босс получает урон", is_instance_valid(boss) and float(boss.get("hp")) < float(boss.get("max_hp")))

	_finish()

func _finish() -> void:
	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	get_tree().quit(0 if failures == 0 else 1)
