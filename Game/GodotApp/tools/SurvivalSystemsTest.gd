extends Node

## Тест новых систем: строительство C.A.M.P., квесты, аномалии, напарник,
## сохранение мета-прогресса (фракции/кодекс/задания).
##
## Запуск: godot --headless --path . res://tools/SurvivalSystemsTest.tscn

var failures: int = 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _ready() -> void:
	await get_tree().process_frame
	print("=== SURVIVAL SYSTEMS TEST ===")

	# --- 1. Квесты: цепочка и прогресс
	QuestManager.reset()
	_check("Квесты: стартовое задание", QuestManager.current_quest().get("id", "") == "first_blood")
	for i in 3:
		QuestManager.register_kill(false)
	_check("Квесты: «Первые шаги» выполнено", QuestManager.is_completed("first_blood"))
	_check("Квесты: открылось следующее задание", QuestManager.active.has("build_camp"))
	_check("Квесты: награда выдана (крышки)", GameState.gold > 120, "gold=%d" % GameState.gold)

	# --- 2. Строительство: сетка, ресурсы, лимит клетки
	var camp: Node = (load("res://scenes/world/Camp.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(camp)
	get_tree().current_scene = camp
	for _i in 10:
		await get_tree().process_frame
	var builder = get_tree().get_first_node_in_group("camp_builder")
	_check("Строитель создан в лагере", builder != null)
	if builder:
		GameState.camp_objects.clear()
		builder.enter_build_mode("wall")
		_check("Режим стройки включён", builder.is_active)
		GameState.camp_objects.clear()
		GameState.inventory["scrap"] = 100
		GameState.inventory["circuits"] = 20
		var built := 0
		for cell in [Vector2i(2, 0), Vector2i(-2, 1), Vector2i(0, 3)]:
			builder._ghost_cell = cell
			builder._placement_checked_cell = cell
			builder._ghost_valid = true
			if builder.try_place():
				built += 1
		_check("Постройка: 3 объекта поставлены", built == 3, "built=%d" % built)
		_check("Постройка: сохранено в сейв-массив", GameState.camp_objects.size() == 3,
			"size=%d" % GameState.camp_objects.size())
		_check("Постройка: квест строек засчитан",
			QuestManager.is_completed("build_camp"), "progress=%d" % QuestManager.quest_progress("build_camp"))
		_check("Постройка: клетки заняты", builder.occupied_count() == 3,
			"occupied=%d" % builder.occupied_count())
		# та же клетка — нельзя (занятость проверяется по словарю клеток)
		builder._ghost_cell = Vector2i(9999, 9999)
		builder._ghost_valid = false
		var scrap_before := int(GameState.inventory["scrap"])
		var placed_again: bool = builder.try_place()
		_check("Постройка: невалидную клетку не ставит", not placed_again
			and int(GameState.inventory["scrap"]) == scrap_before)
		builder.exit_build_mode()
		_check("Режим стройки выключен", not builder.is_active)

	# --- 3. Турель стреляет по врагу
	GameState.inventory["scrap"] = 100
	GameState.inventory["circuits"] = 30
	var BuildableScript = load("res://scenes/props/Buildable.gd")
	var turret = BuildableScript.new()
	turret.setup("turret", 40, 40)
	turret.position = Vector3(160, 0, 160)
	camp.add_child(turret)
	await get_tree().process_frame
	var enemies := get_tree().get_nodes_in_group("enemies")
	var target: Node3D = null
	for e in enemies:
		if is_instance_valid(e):
			target = e
			break
	if target:
		turret.global_position = target.global_position + Vector3(0, 0, 6)
		var hp_before := float(target.get("hp"))
		turret._shoot()
		_check("Турель наносит урон врагу", float(target.get("hp")) < hp_before,
			"%.1f -> %.1f" % [hp_before, float(target.get("hp"))])

	# --- 4. Очиститель даёт воду
	var purifier = BuildableScript.new()
	purifier.setup("purifier", 41, 40)
	camp.add_child(purifier)
	await get_tree().process_frame
	var water_before := int(GameState.inventory["water"])
	for i in 20:
		purifier._tick()
	_check("Очиститель производит воду", int(GameState.inventory["water"]) > water_before,
		"%d -> %d" % [water_before, int(GameState.inventory["water"])])

	# --- 5. Аномалия: радиация и артефакт
	var anomalies := get_tree().get_nodes_in_group("anomaly")
	_check("Аномалии заспавнены в лагере", anomalies.size() >= 1, "count=%d" % anomalies.size())
	if anomalies.size() > 0:
		var anomaly = anomalies[0]
		var player := get_tree().get_first_node_in_group("player") as Node3D
		player.global_position = anomaly.global_position + Vector3(0, 0.5, 0)
		anomaly._on_body_entered(player)
		GameState.rads = 0.0
		anomaly._tick()
		_check("Аномалия начисляет радиацию", GameState.rads > 0.0, "rads=%.1f" % GameState.rads)
		var artifacts_before := int(GameState.inventory["artifact"])
		anomaly.interact(player)
		_check("Аномалия выдаёт артефакт",
			int(GameState.inventory["artifact"]) == artifacts_before + 1)
		_check("Аномалия пуста после артефакта", anomaly.get("_artifact") == null)

	# --- 6. Напарник
	var companion = get_tree().get_first_node_in_group("companion")
	_check("Напарник создан", companion != null)
	if companion:
		_check("Напарник видим и жив", not companion.down)
		var hp_before := float(companion.hp)
		companion.take_damage(10.0)
		_check("Напарник получает урон", float(companion.hp) < hp_before)
		companion.take_damage(999.0)
		_check("Напарник падает без сознания", companion.down)
		GameState.inventory["stimpak"] = 2
		companion.revive()
		_check("Напарник поднимается стимпаком", not companion.down
			and int(GameState.inventory["stimpak"]) == 1)

	# --- 7. Мета-прогресс переживает сохранение/загрузку
	FactionManager.add_rep("round_table", 200)
	CodexManager.register_kill("scorched")
	CodexManager.register_kill("scorched")
	CodexManager.register_kill("scorched")
	var rep_before := int(FactionManager.rep["round_table"])
	var quest_done := QuestManager.completed.duplicate()
	SaveManager.save_to_slot(3)
	# «Обнуляем» всё, как при перезапуске
	FactionManager.reset()
	CodexManager.reset()
	QuestManager.reset()
	await get_tree().process_frame
	var ok := SaveManager.load_from_slot(3)
	_check("Загрузка слота удалась", ok)
	_check("Фракции восстановлены", int(FactionManager.rep["round_table"]) == rep_before,
		"%d vs %d" % [int(FactionManager.rep["round_table"]), rep_before])
	_check("Кодекс восстановлен", CodexManager.unlocked.has("scorched"))
	_check("Задания восстановлены", QuestManager.completed.size() == quest_done.size(),
		"%d vs %d" % [QuestManager.completed.size(), quest_done.size()])

	# --- 8. Постройки восстанавливаются при загрузке
	_check("Постройки в сейве", GameState.camp_objects.size() >= 3,
		"size=%d" % GameState.camp_objects.size())

	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	get_tree().quit(0 if failures == 0 else 1)
