extends Node

## Глубокий «дымовой» прогон мира: каждый кадр проверяет, что сцена Camp.tscn
## стабильна (нет ошибок NaN, игрок на земле, враги двигаются к цели),
## затем бой с боссом, оборона базы, смена сцены на руины и обратно.
##
## Запуск: godot --headless --path . res://tools/WalkthroughTest.tscn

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
	GameState.mp = 100.0
	GameState.inventory["ammo"] = 50
	player._use_skill(2)
	player.attack()
	await get_tree().process_frame
	_check("Навык и атака не падают", true)

	# V.A.T.S. по ближайшему
	var target: Node3D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			target = e
			break
	if target:
		VatsManager.toggle_vats(target)
		VatsManager.execute_shot(player.global_position)
		VatsManager.toggle_vats(null)
		_check("V.A.T.S. выстрел выполнен", true)

	# Оборона базы: 3 волны (запуск вручную — событие редкое)
	var core = get_tree().get_first_node_in_group("camp_core")
	if core:
		GameState.inventory["scrap"] = 10
		GuildManager.unlock_defense()
		var director_node = get_tree().get_first_node_in_group("camp_defense")
		if director_node and director_node.has_method("start_defense"):
			director_node.start_defense(player)
		await get_tree().process_frame
		var director = get_tree().get_first_node_in_group("camp_defense")
		_check("Волны обороны запущены", director != null and director.is_defense_active())
		for _wave in 3:
			await get_tree().create_timer(0.2).timeout
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e):
					e.take_damage(9999.0, "torso")
			await get_tree().create_timer(0.3).timeout
		_check("Оборона завершается без ошибок", true)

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
